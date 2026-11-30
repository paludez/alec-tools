"""The style values of the dimensions as caddy rows, shared by the dimension caddy (overrides on a dimension) and the Settings caddy
(the values of a style).
"""

from PySide6 import QtGui, QtWidgets

import AlecTools_caddy

# the style values: (key, label, kind, extra, commands that use it); kind: float (extra = (decimals, minimum)),
# bool, choice (extra = [(label, value)]), font, text, color
ALL = ("linear", "angle", "radius")
LINES = ("linear", "angle")
LENGTHS = ("linear", "radius")
STYLE_ROWS = [
    ("scale", "Scale", "float", (2, 0.01), ALL),
    ("lineThick", "Line thickness", "float", (2, 0.001), ALL),
    ("endType", "Ends", "choice", [("Arrow", "arrow"), ("Tick", "tick"), ("Dot", "dot"), ("None", "none")], ALL),
    ("endSize", "End size", "float", (2, 0.01), ALL),
    ("endThick", "End thickness", "float", (2, 0.001), ALL),
    ("extOffset", "Ext. offset", "float", (2, 0.0), LINES),
    ("extBeyond", "Ext. beyond", "float", (2, 0.0), LINES),
    ("hideExt1", "Hide ext. 1", "bool", None, LINES),
    ("hideExt2", "Hide ext. 2", "bool", None, LINES),
    ("lineBeyond", "Line beyond", "float", (2, 0.0), LINES),
    ("textPos", "Text position", "choice", [("Above", "above"), ("Centered", "centered")], ALL),
    ("textGap", "Text gap", "float", (2, 0.0), ALL),
    ("font", "Font", "font", None, ALL),
    ("textHeight", "Text height", "float", (2, 0.01), ALL),
    ("widthScale", "Width %", "float", (1, 1.0), ALL),
    ("kerning", "Kerning", "float", (2, -1000.0), ALL),
    ("leading", "Leading", "float", (2, -1000.0), ALL),
    ("units", "Units", "choice", [("mm", "mm"), ("cm", "cm"), ("m", "m")], LENGTHS),
    ("decimals", "Decimals", "float", (0, 0.0), LENGTHS),
    ("angleDecimals", "Angle decimals", "float", (0, 0.0), ("angle",)),
    ("prefixR", "Radius prefix", "text", None, ("radius",)),
    ("prefixD", "Diameter prefix", "text", None, ("radius",)),
    ("depth", "Depth", "float", (2, 0.0), ALL),
    ("color", "Color", "color", None, ALL),
]

EXTRA_STYLE = """
QPlainTextEdit, QComboBox {{ background: {chip}; color: {value}; border: none; border-radius: 3px; padding: 1px 4px; }}
QComboBox QAbstractItemView {{ background: {chip}; color: {value}; selection-background-color: {accent}; }}
""".format(**AlecTools_caddy.COLORS)


# one style value: its name and its editor. on_change(key, enabled, value) runs after a change; overridable: the name is a button,
# pressed = this value overrides the style (enabled is its state), else a plain label (enabled is always True)
class StyleRow:
    def __init__(self, caddy, key, label, kind, extra, on_change, overridable):
        self.caddy, self.key, self.kind, self.extra, self.on_change = caddy, key, kind, extra, on_change
        self.value = None
        if overridable:
            self.name = QtWidgets.QPushButton(label)
            self.name.setCheckable(True)
            self.name.setToolTip("Pressed: this value overrides the style")
            self.name.clicked.connect(lambda c: self.send(c, self.value))
        else:
            self.name = QtWidgets.QLabel(label)
        self.editor = getattr(self, "make_" + kind)()

    def make_float(self):
        decimals, minimum = self.extra
        self.field = AlecTools_caddy.ValueField(0.0, decimals, minimum, lambda: self.send(True, float(self.field.value)),
                                                lambda: self.send(False, self.value))
        self.field.setFixedWidth(80)
        self.caddy.value_fields.append(self.field)
        return self.field

    def make_bool(self):
        self.toggle = QtWidgets.QPushButton()
        self.toggle.setCheckable(True)
        self.toggle.clicked.connect(lambda c: self.send(True, c))
        return self.toggle

    def make_choice(self):
        holder = QtWidgets.QWidget()
        row = QtWidgets.QHBoxLayout(holder)
        row.setContentsMargins(0, 0, 0, 0)
        row.setSpacing(AlecTools_caddy.CHIP_GAP)
        self.chips = {}
        for text, value in self.extra:
            chip = QtWidgets.QPushButton(text)
            chip.setCheckable(True)
            chip.clicked.connect(lambda c, v=value: self.send(True, v))
            row.addWidget(chip)
            self.chips[value] = chip
        return holder

    def make_font(self):
        self.combo = QtWidgets.QComboBox()
        self.combo.addItems(QtGui.QFontDatabase.families())
        self.combo.setMaximumWidth(170)
        self.combo.textActivated.connect(lambda text: self.send(True, text))
        return self.combo

    def make_text(self):
        self.line = QtWidgets.QLineEdit()
        self.line.setFixedWidth(80)
        self.line.textEdited.connect(lambda text: self.send(True, text))
        return self.line

    def make_color(self):
        self.swatch = QtWidgets.QPushButton()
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
        if isinstance(self.name, QtWidgets.QPushButton):
            self.name.setChecked(on)
        if self.kind == "float":
            self.field.show_value(value)
        elif self.kind == "bool":
            self.toggle.setChecked(value)
            self.toggle.setText("Yes" if value else "No")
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
            self.swatch.setText(value)
            text = "#000000" if QtGui.QColor(value).lightness() > 128 else "#ffffff"
            self.swatch.setStyleSheet("background: {}; color: {};".format(value, text))


# the rows of the style values a command uses (all of them for None) in 2 columns: (holder widget, rows)
def style_grid(caddy, command, on_change, overridable):
    holder = QtWidgets.QWidget()
    grid = QtWidgets.QGridLayout(holder)
    grid.setContentsMargins(0, 0, 0, 0)
    grid.setHorizontalSpacing(6)
    grid.setVerticalSpacing(3)
    rows = []
    specs = [spec[:4] for spec in STYLE_ROWS if command is None or command in spec[4]]
    height = (len(specs) + 1) // 2
    for i, spec in enumerate(specs):
        row = StyleRow(caddy, *spec, on_change, overridable)
        column = i // height * 2
        grid.addWidget(row.name, i % height, column)
        grid.addWidget(row.editor, i % height, column + 1)
        rows.append(row)
    return holder, rows


# a combo box of the scene's style names (AlecDimension_styleNames) with current chosen; on_change(name) runs when one is chosen
def style_combo(names, current, on_change):
    combo = QtWidgets.QComboBox()
    combo.addItems(names)
    combo.setCurrentText(current)
    combo.setToolTip("The style: Dimension - Settings makes and changes styles")
    combo.textActivated.connect(on_change)
    return combo
