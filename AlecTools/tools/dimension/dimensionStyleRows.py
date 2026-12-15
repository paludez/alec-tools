"""The style values of the dimensions as caddy rows, shared by the dimension caddy (overrides on a dimension) and the Settings caddy
(the values of a style).
"""

from PySide6 import QtCore, QtGui, QtWidgets

import AlecTools_caddy

# the style values: (key, label, kind, extra, commands that use it, column); kind: float (extra = (decimals, minimum)),
# bool, choice (extra = [(label, value)]), font, text, color; column: GEOMETRY or TEXT
ALL = ("linear", "angle", "radius", "baseline")
LINES = ("linear", "angle", "baseline")
LENGTHS = ("linear", "radius", "baseline")
GEOMETRY = "Geometry"
TEXT = "Text"
STYLE_ROWS = [
    ("scale", "Scale", "float", (2, 0.01), ALL, GEOMETRY),
    ("lineThick", "Line thickness", "float", (2, 0.001), ALL, GEOMETRY),
    ("endType", "Ends", "choice", [("Arrow", "arrow"), ("Tick", "tick"), ("Dot", "dot"), ("None", "none")], ALL, GEOMETRY),
    ("endSize", "End size", "float", (2, 0.01), ALL, GEOMETRY),
    ("endThick", "Tick thickness", "float", (2, 0.001), ALL, GEOMETRY),
    ("extOffset", "Ext. offset", "float", (2, 0.0), LINES, GEOMETRY),
    ("extBeyond", "Ext. beyond", "float", (2, 0.0), LINES, GEOMETRY),
    ("hideExt1", "Hide ext. 1", "bool", None, LINES, GEOMETRY),
    ("hideExt2", "Hide ext. 2", "bool", None, LINES, GEOMETRY),
    ("lineBeyond", "Line beyond", "float", (2, 0.0), LINES, GEOMETRY),
    ("depth", "Depth", "float", (2, 0.0), ALL, GEOMETRY),
    ("lift", "Lift", "float", (2, 0.0), ALL, GEOMETRY),
    ("color", "Color", "color", None, ALL, GEOMETRY),
    ("font", "Font", "font", None, ALL, TEXT),
    ("textHeight", "Text height", "float", (2, 0.01), ALL, TEXT),
    ("textPos", "Text position", "choice", [("Above", "above"), ("Below", "below"), ("Centered", "centered")], ALL, TEXT),
    ("textGap", "Text gap", "float", (2, 0.0), ALL, TEXT),
    ("widthScale", "Width %", "float", (1, 1.0), ALL, TEXT),
    ("kerning", "Kerning", "float", (2, -1000.0), ALL, TEXT),
    ("units", "Units", "choice", [("Max", "max"), ("mm", "mm"), ("cm", "cm"), ("m", "m")], LENGTHS, TEXT),
    ("unitSuffix", "Unit after", "bool", None, LENGTHS, TEXT),
    ("unitGap", "Unit gap", "float", (2, 0.0), LENGTHS, TEXT),
    ("decimals", "Decimals", "float", (0, 0.0), LENGTHS, TEXT),
    ("angleDecimals", "Angle decimals", "float", (0, 0.0), ("angle",), TEXT),
    ("prefixR", "Radius prefix", "text", None, ("radius",), TEXT),
    ("prefixD", "Diameter prefix", "text", None, ("radius",), TEXT),
]

SWATCH_SIZE = QtCore.QSize(40, 18)
EDITOR_MIN = 80  # px, the narrowest a value box or the font list gets

EXTRA_STYLE = """
QPlainTextEdit, QComboBox {{ background: {chip}; color: {value}; border: none; border-radius: 3px; padding: 1px 4px; }}
QComboBox QAbstractItemView {{ background: {chip}; color: {value}; selection-background-color: {accent}; }}
""".format(**AlecTools_caddy.COLORS)


# an editor as wide as its column (set by the chips), never wider than EDITOR_MIN asks for
def fill_column(widget):
    widget.setMinimumWidth(EDITOR_MIN)
    widget.setSizePolicy(QtWidgets.QSizePolicy.Ignored, widget.sizePolicy().verticalPolicy())
    return widget


# the name of a style value; a right click runs on_right (None: nothing)
class RowName(QtWidgets.QLabel):
    def __init__(self, label, on_right):
        super().__init__(label)
        self.on_right = on_right

    def mousePressEvent(self, event):
        if event.button() == QtCore.Qt.RightButton and self.on_right is not None:
            self.on_right()
        else:
            super().mousePressEvent(event)


# one style value: its name and its editor. on_change(key, enabled, value) runs after a change (enabled: True); overridable:
# the name is orange while the value overrides the style, a right click on it sends enabled False (back to the style)
class StyleRow:
    def __init__(self, caddy, key, label, kind, extra, on_change, overridable):
        self.caddy, self.key, self.kind, self.extra, self.on_change = caddy, key, kind, extra, on_change
        self.value = None
        self.on = None
        self.name = RowName(label, (lambda: self.send(False, self.value)) if overridable else None)
        if overridable:
            self.name.setToolTip("Orange: overrides the style. Right click: follow the style again")
        self.editor = getattr(self, "make_" + kind)()

    def make_float(self):
        decimals, minimum = self.extra
        self.field = AlecTools_caddy.ValueField(0.0, decimals, minimum, lambda: self.send(True, float(self.field.value)),
                                                lambda: self.send(False, self.value))
        self.caddy.value_fields.append(self.field)
        return fill_column(self.field)

    def make_bool(self):
        self.toggle = AlecTools_caddy.switch("", False)
        self.toggle.clicked.connect(lambda c: self.send(True, c))
        return self.toggle

    def make_choice(self):
        holder = QtWidgets.QWidget()
        self.chips = {}
        for text, value in self.extra:
            chip = QtWidgets.QPushButton(text)
            chip.setCheckable(True)
            chip.clicked.connect(lambda c, v=value: self.send(True, v))
            self.chips[value] = chip
        grid = AlecTools_caddy.chip_grid(list(self.chips.values()), len(self.chips))
        grid.setContentsMargins(0, 0, 0, 0)
        holder.setLayout(grid)
        return holder

    def make_font(self):
        self.combo = QtWidgets.QComboBox()
        self.combo.addItems(QtGui.QFontDatabase.families())
        self.combo.textActivated.connect(lambda text: self.send(True, text))
        return fill_column(self.combo)

    def make_text(self):
        self.line = QtWidgets.QLineEdit()
        self.line.textEdited.connect(lambda text: self.send(True, text))
        return fill_column(self.line)

    # a small swatch of the color; its hex value is the tooltip
    def make_color(self):
        self.swatch = QtWidgets.QPushButton()
        self.swatch.setFixedSize(SWATCH_SIZE)
        self.swatch.clicked.connect(lambda c: self.pick_color())
        return self.swatch

    def pick_color(self):
        color = QtWidgets.QColorDialog.getColor(QtGui.QColor(self.value), self.caddy, "Dimension color")
        if color.isValid():
            self.send(True, color.name().upper())

    def send(self, enabled, value):
        self.on_change(self.key, enabled, value)

    def show(self, value, on=False):
        self.value = value
        if on != self.on:
            self.on = on
            self.name.setStyleSheet("color: {};".format(AlecTools_caddy.COLORS["typed"]) if on else "")
        if self.kind == "float":
            self.field.show_value(value)
        elif self.kind == "bool":
            self.toggle.setChecked(value)
        elif self.kind == "choice":
            for chip_value, chip in self.chips.items():
                chip.setChecked(chip_value == value)
        elif self.kind == "text":
            # not while it is being typed in: setting it would move the cursor to the end
            if self.line.text() != value:
                self.line.setText(value)
        elif self.kind == "font":
            AlecTools_caddy.set_quietly(self.combo, self.combo.setCurrentText, value)
        else:
            self.swatch.setToolTip("{}: click to change it".format(value))
            self.swatch.setStyleSheet("background: {}; border: 1px solid {};".format(value, AlecTools_caddy.COLORS["border"]))


# a thin line across (vertical: up and down), the color of the caddy's border
def separator(vertical=False):
    line = QtWidgets.QFrame()
    line.setFrameShape(QtWidgets.QFrame.VLine if vertical else QtWidgets.QFrame.HLine)
    line.setStyleSheet("color: {border}; background: {border};".format(**AlecTools_caddy.COLORS))
    if vertical:
        line.setFixedWidth(1)
    else:
        line.setFixedHeight(1)
    return line


# the rows of the style values a command uses (all of them for None): Geometry on the left, Text on the right, each under its
# heading, a line between them: (holder widget, rows)
def style_grid(caddy, command, on_change, overridable):
    holder = QtWidgets.QWidget()
    grid = QtWidgets.QGridLayout(holder)
    grid.setContentsMargins(0, 0, 0, 0)
    grid.setHorizontalSpacing(6)
    grid.setVerticalSpacing(3)
    rows = []
    for c, column in enumerate((GEOMETRY, TEXT)):
        heading = QtWidgets.QLabel(column)
        heading.setObjectName("section")
        grid.addWidget(heading, 0, c * 3, 1, 2)
        specs = [spec[:4] for spec in STYLE_ROWS if spec[5] == column and (command is None or command in spec[4])]
        for i, spec in enumerate(specs):
            row = StyleRow(caddy, *spec, on_change, overridable)
            grid.addWidget(row.name, i + 1, c * 3)
            if row.kind == "color":
                grid.addWidget(row.editor, i + 1, c * 3 + 1, QtCore.Qt.AlignLeft | QtCore.Qt.AlignVCenter)
            else:
                grid.addWidget(row.editor, i + 1, c * 3 + 1)
            rows.append(row)
        grid.setColumnStretch(c * 3 + 1, 1)
    grid.addWidget(separator(True), 0, 2, grid.rowCount(), 1)
    grid.setRowStretch(grid.rowCount(), 1)
    return holder, rows


# the values on the rows (on: the keys that are overridden); the tick thickness only counts for ticks
def show_values(rows, values, on=()):
    for row in rows:
        row.show(values[row.key], row.key in on)
        if row.key == "endThick":
            row.editor.setEnabled(values["endType"] == "tick")


# a new style name typed in a dialog: None when cancelled, empty or one of names (then say(text) tells it, when given)
def ask_name(parent, title, start, names, say=None):
    name, ok = QtWidgets.QInputDialog.getText(parent, title, "Style name:", text=start)
    name = name.strip()
    if not ok or not name:
        return None
    if name in names:
        if say:
            say('"{}" exists already'.format(name))
        return None
    return name


# a combo box of the scene's style names (AlecDimension_styleNames) with current chosen; on_change(name) runs when one is chosen
def style_combo(names, current, on_change):
    combo = QtWidgets.QComboBox()
    combo.addItems(names)
    combo.setCurrentText(current)
    combo.setToolTip("The style: Dimension - Styles makes and changes styles")
    combo.textActivated.connect(on_change)
    return combo
