"""Caddy of the create tools (lib/shapes.ms). A tool's file (tools/create*Caddy.py) has one subclass of CreateCaddy per type, with
that type's size and segment boxes, its toggle chips and its help, and shows the one of the type in use: changing the type opens
that one in its place. Holds the keyboard: a text box keeps the focus, taken back after viewport clicks. Every chip has a key
(bold) or is a type (E: the next one); show_state lights the ones in use and greys what does not apply yet. No OK / Cancel.
Reloaded by lib/common.ms at every load, after AlecTools_caddy.
"""

from pymxs import runtime as rt
from PySide6 import QtCore, QtGui, QtWidgets

import AlecTools_caddy

SIZE_TEXT = r"[0-9.,+*/() -]*"
SEGS_TEXT = r"[0-9]*"
FIELD_WIDTH = 56
CHIP_PAD = "1px 3px"
AXIS_KEYS = [QtCore.Qt.Key_X, QtCore.Qt.Key_Y, QtCore.Qt.Key_Z]
# rows of chips every create tool has: (label, [(key, text, tip, MAXScript call)]); the last row gets the tool's W / E
ROWS = [
    ("Align", [
        ("X", "", "2 clicks: the X axis runs along them (Alt+X: measure)", lambda: rt.AlecTools_createPickAxis(1)),
        ("Y", "", "2 clicks: the Y axis runs along them (Alt+Y: measure)", lambda: rt.AlecTools_createPickAxis(2)),
        ("Z", "", "2 clicks: the Z axis runs along them (Alt+Z: measure)", lambda: rt.AlecTools_createPickAxis(3)),
    ]),
]
AUTO_CHIP = ("A", "auto", "Before the origin: the base on the face under the mouse", lambda: rt.AlecTools_createToggleAutoGrid())
# the UCS, shared by the create tools and Polyline (lib/ucs/planeUcs.ms): (key, text, AlecTools_ucsKind, tip)
UCS_KINDS = [
    ("R", "world", "world", "The UCS back to World"),
    ("F", "face", "face", "The UCS on a face: click it"),
    ("D", "3 points", "three", "The UCS from 3 clicks: the origin, X, a point of the plane"),
]
# the drawing plane in the UCS: (text, AlecTools_ucsPlane)
PLANE_KINDS = [("Top", "top"), ("Front", "front"), ("Left", "left")]
PLANE_TIP = "The drawing plane in the UCS, as Max's views: Top its XY, Front its XZ, Left its YZ. The UCS stays."
ORIGIN_CHIPS = [
    ("Q", "move", "After the origin: click the new origin", lambda: rt.AlecTools_createMoveA()),
    ("M", "mid", "2 clicks: the origin in the middle of them", lambda: rt.AlecTools_createPickMid()),
    ("I", "intersect", "4 clicks, 2 lines: the origin where they cross", lambda: rt.AlecTools_createPickCross()),
]
DIAMETER_CHIP = ("O", "diameter", "The size box is the diameter (D) instead of the radius (R)",
                 lambda: rt.AlecTools_createToggleDiameter())
# a round shape's base modes: (chip, MAXScript name, tip); T cycles them
BASE_MODES = [
    ("Center", "center", "Click the center, then the radius"),
    ("2P", "twoP", "Click the 2 ends of a diameter"),
    ("3P", "threeP", "Click 3 points of the circle; it lies in their plane"),
    ("TTR", "ttr", "Tangent to 2 lines (an edge, a straight spline segment, or 2 clicks); the radius from the mouse or typed"),
    ("TTT", "ttt", "Tangent to 3 lines (an edge, a straight spline segment, or 2 clicks)"),
]
TOGGLE_CALLS = {"W": lambda: rt.AlecTools_createToggleEven(), "H": lambda: rt.AlecTools_createToggleHalf(),
                "T": lambda: rt.AlecTools_createToggleCenter()}
NEW_CHIP = ("N", "new", "Defined: make it and start a new one", lambda: rt.AlecTools_createAndNext())
# Ctrl keys handed to Max (the caddy holds the keyboard from one object to the next)
UNDO_COMMANDS = {QtCore.Qt.Key_Z: "max undo", QtCore.Qt.Key_Y: "max redo"}
VK_TAB = 0x09
# keyboard check interval
KEEP_MS = 60
# help lines every create tool has: on its boxes, on its picks
HELP_DRAG = "    Middle drag on a box: up / down changes it, left / right picks the step (starts at 1)."
HELP_PICKS = [
    "Align X / Y / Z: 2 clicks, that UCS axis runs along them.",
    "UCS: A auto (before the origin, on the face under the mouse); R world, F a face, D 3 points.",
    "Plane: Top, Front, Left of the UCS (its XY, XZ, YZ); the UCS and its axes stay.",
    "    The UCS and the segments are kept until Max closes or Alec Tools reloads.",
    "Origin: Q move it (after the origin), M the middle of 2 clicks, I where 2 lines cross (4 clicks).",
    "    Before the origin M and I set it, after it they move it.",
    "    A pick click off a snap lands on the object's plane.",
]


# the Max window has the keyboard and no mouse button is down: a caddy that holds the keyboard (create, Polyline) may take it back
def max_has_keys():
    down = AlecTools_caddy.button_down(AlecTools_caddy.VK_LBUTTON) or AlecTools_caddy.button_down(AlecTools_caddy.VK_RBUTTON)
    return QtWidgets.QApplication.activeWindow() == AlecTools_caddy.GetQMaxMainWindow() and not down


def help_text(own):
    return "\n".join(own + [
        "Type: E the next one, at any step.",
        "Size: typed sizes hold (+ - * / work). Tab: next box. Enter: next step.",
        "    Alt+D: the size boxes, one after another.",
        HELP_DRAG,
        "    Right click on a box: a size follows the mouse again, segments back to the default.",
    ] + HELP_PICKS + [
        "A picked pivot (B, C, V) is the origin too: the object stays, sizes grow from it.",
        "Defined: right click or Enter = make it and end, N = make it and start a new one (not while a size is 0).",
        "    A left click does nothing.",
        "Right click (not on a box): leave a pick; before the sizes are set, cancel.",
        "Esc or the shortcut again: cancel. Ctrl+Z / Ctrl+Y: undo / redo.",
    ])


# a chip of a row (the look of add_choice, as in BBox): its text with the key in bold caps; lit by show_state, not by the click
class Chip(QtWidgets.QPushButton):
    def __init__(self, key, text):
        super().__init__()
        self.setCheckable(True)
        self.setFocusPolicy(QtCore.Qt.NoFocus)
        self.label = QtWidgets.QLabel("{} <b>{}</b>".format(text, key) if text else "<b>{}</b>".format(key))
        self.label.setAttribute(QtCore.Qt.WA_TransparentForMouseEvents)
        self.label.setAlignment(QtCore.Qt.AlignCenter)
        layout = QtWidgets.QHBoxLayout(self)
        layout.setContentsMargins(7, 2, 7, 2)
        layout.addWidget(self.label)
        self.setMinimumSize(self.label.sizeHint() + QtCore.QSize(14, 4))
        self.shown = None

    # called on every mouse move: the style is set only when the state changes
    def display(self, on, enabled):
        if (on, enabled) == self.shown:
            return
        self.shown = (on, enabled)
        AlecTools_caddy.set_quietly(self, self.setChecked, on)
        self.setEnabled(enabled)
        key = "disabled" if not enabled else "value" if on else "text"
        self.label.setStyleSheet("color: {};".format(AlecTools_caddy.COLORS[key]))


# which UCS and plane buttons are lit: {AlecTools_ucsKind or AlecTools_ucsPlane: bool}; picking: the UCS pick running ("face",
# "three" or ""), lit instead of the UCS in use
def ucs_lit(picking):
    ucs = str(rt.AlecTools_ucsKind).lstrip("#").lower()
    plane = str(rt.AlecTools_ucsPlane).lstrip("#").lower()
    lit = dict((kind, kind == (picking or ucs)) for key, text, kind, tip in UCS_KINDS)
    lit.update((kind, kind == plane) for text, kind in PLANE_KINDS)
    return lit


# a size or segments box: middle drag = the ladder (lib/AlecTools_caddy.py), right click = reset (reset_field)
class BoxField(AlecTools_caddy.LadderMouse, QtWidgets.QLineEdit):
    spec = {}

    def __init__(self, caddy, i):
        super().__init__()
        self.caddy = caddy
        self.index = i
        self.start = 0.0
        self.pixels = AlecTools_caddy.toolbar_setting("ladderPixels", AlecTools_caddy.LADDER_PIXELS)
        self.drag = AlecTools_caddy.LadderDrag(self, self, [1])

    def is_segs(self):
        return self.index >= len(self.caddy.SIZES)

    # what the box holds: typed, else the grey live value
    def current(self):
        try:
            return AlecTools_caddy.evaluate(self.text()) if self.text().strip() else float(self.placeholderText() or 0)
        except (SyntaxError, ValueError, ZeroDivisionError):
            return 0.0

    def right_clicked(self):
        self.caddy.reset_field(self.index)

    def drag_start(self):
        self.caddy.field_clicked(self)
        self.start = self.current()

    # segments within their range; a size may go below 0 (the minus side)
    def drag_value(self, delta):
        return self.caddy.segs_in_range(self.index, int(round(self.start + delta))) if self.is_segs() else self.start + delta

    def drag_text(self, axes, delta):
        return "{:g}".format(self.drag_value(delta))

    def drag_preview(self, axes, delta):
        self.setText(self.drag_text(axes, delta))

    def drag_end(self, axes, delta):
        pass


class CreateCaddy(AlecTools_caddy.Caddy):
    KEY_TOGGLES = True
    # set by a subclass
    SECTION = ""
    TITLE = ""
    # the tool's types, and the one this caddy is of
    TYPES = []
    TYPE = ""
    # size boxes and segment boxes: (letter, axis color key of AlecTools_caddy.AXIS_COLORS); segments also (..., default, fewest)
    SIZES = []
    SEGS = []
    # the MAXScript global holding the type's segments
    SEGS_GLOBAL = ""
    # the segments row's name, what its boxes count and the most they take (a typo of 99999 would hang Max when the object is made)
    SEGS_LABEL = "Segs"
    SEGS_WORD = "segments"
    SEGS_MAX = 200
    # no height: pivot C / V, the center being the base's
    FLAT = False
    # Alt+X, Y, Z measure the first MEASURE_AXES of them
    MEASURE_AXES = 3
    # its toggle chips: (key, text, tip)
    TOGGLES = []
    # a round shape: the Base row (T cycles it) and the O chip (the first size box is R or D)
    DIAMETER = False
    # the size box that takes the keys at the height step, and once the object is defined (None: they stay where they are)
    HEIGHT_FIELD = None
    DEFINED_FIELD = None
    HELP = ""

    def __init__(self):
        self.current = 0
        self.lines = []
        self.letters = []
        self.chips = {}
        self.calls = {}
        self.view = None
        self.tab_was_down = True
        self.step = "corner"
        # another type's caddy takes its place: closing does not end the tool
        self.replaced = False
        self.OWN_KEYS = "XYZAFDRBCVQMIENT" + "".join(t[0] for t in self.toggle_chips())
        super().__init__(self.SECTION, self.TITLE, "", "", buttons=False)

    # a text box; only the caddy moves the focus
    def field(self, i, pattern):
        line = BoxField(self, i)
        line.setFixedWidth(FIELD_WIDTH)
        line.setFocusPolicy(QtCore.Qt.NoFocus)
        line.setValidator(QtGui.QRegularExpressionValidator(QtCore.QRegularExpression(pattern), line))
        line.setContextMenuPolicy(QtCore.Qt.NoContextMenu)
        line.installEventFilter(self)
        line.textChanged.connect(lambda text: self.changed(i, text))
        return line

    # boxes with letters in the axis colors, like Move's (tools/transform/typeTransformCaddy.py)
    def field_row(self, label, boxes, pattern, suffix):
        row = QtWidgets.QHBoxLayout()
        row.setSpacing(4)
        for box in boxes:
            letter = QtWidgets.QLabel(box[0])
            letter.setAlignment(QtCore.Qt.AlignCenter)
            letter.setSizePolicy(QtWidgets.QSizePolicy.Fixed, QtWidgets.QSizePolicy.Fixed)
            self.letters.append((letter, AlecTools_caddy.AXIS_COLORS[box[1]]))
            self.lines.append(self.field(len(self.lines), pattern))
            row.addWidget(letter)
            row.addWidget(self.lines[-1])
        row.addWidget(QtWidgets.QLabel(suffix))
        self.add_row(label, row)

    def chip_row(self, label, items):
        grid = QtWidgets.QGridLayout()
        grid.setSpacing(AlecTools_caddy.CHIP_GAP)
        for i, (key, text, tip, call) in enumerate(items):
            b = Chip(key, text)
            b.setToolTip(tip)
            b.clicked.connect(lambda c, call=call: self.run(call))
            grid.addWidget(b, 0, i)
            self.chips[key] = b
            self.calls[key] = call
        self.add_row(label, grid)
        return grid

    # the UCS row (A, R, F, D) and the Plane row (Top, Front, Left)
    def ucs_rows(self):
        calls = {"world": lambda: rt.AlecTools_createResetUcs(), "face": lambda: rt.AlecTools_createPickFace(),
                 "three": lambda: rt.AlecTools_createPickThree()}
        self.chip_row("UCS", [AUTO_CHIP] + [(key, text, tip, calls[kind]) for key, text, kind, tip in UCS_KINDS])
        self.chip_row("Plane", [(text, "", PLANE_TIP, lambda kind=kind: rt.AlecTools_createSetPlane(rt.Name(kind)))
                                for text, kind in PLANE_KINDS])

    def run(self, call):
        call()
        rt.AlecTools_createShow()

    def segs(self):
        return getattr(rt, self.SEGS_GLOBAL)

    def build(self):
        self.chip_row("Type <b>E</b>", [(name, "", "", lambda name=name: rt.AlecTools_createSetType(name)) for name in self.TYPES])
        self.calls["E"] = lambda: rt.AlecTools_createNextType()
        if self.DIAMETER:
            self.chip_row("Base <b>T</b>", [(chip, "", tip, lambda mode=mode: rt.AlecTools_createSetBase(rt.Name(mode)))
                                            for chip, mode, tip in BASE_MODES])
            self.calls["T"] = lambda: rt.AlecTools_createNextBase()
        self.field_row("Size", self.SIZES, SIZE_TEXT, AlecTools_caddy.unit_suffix().strip())
        self.field_row(self.SEGS_LABEL, self.SEGS, SEGS_TEXT, "")
        for i, n in zip(range(len(self.SIZES), len(self.lines)), self.segs()):
            AlecTools_caddy.set_quietly(self.lines[i], self.lines[i].setText, str(n))
        # the sizes typed under another type
        for i, value in zip(range(len(self.SIZES)), list(rt.AlecTools_createTyped or [])):
            if value is not None:
                self.set_size(i, value)
        for label, items in ROWS:
            self.chip_row(label, items)
        self.ucs_rows()
        self.chip_row("Pivot", self.pivot_chips())
        self.chip_row("Origin", ORIGIN_CHIPS)
        self.chip_row("", self.toggle_chips() + [NEW_CHIP])
        if self.MEASURE_AXES < 3:
            self.chips["Z"].setToolTip("2 clicks: the Z axis runs along them")
        self.add_result()
        self.add_help(self.HELP)
        self.show_state([0] * len(self.SIZES), "corner", "", 1, 1)

    def toggle_chips(self):
        return [(key, text, tip, TOGGLE_CALLS[key]) for key, text, tip in self.TOGGLES] + ([DIAMETER_CHIP] if self.DIAMETER else [])

    def pivot_chips(self):
        base = [] if self.FLAT else [("B", "base", "Pivot at the middle of the base", lambda: rt.AlecTools_createSetPivot(1))]
        return base + [
            ("C", "center", "Pivot at the middle", lambda: rt.AlecTools_createSetPivot(1 if self.FLAT else 2)),
            ("V", "pick", "Click one of the pivot places", lambda: rt.AlecTools_createSetPivot(3)),
        ]

    # from the tool: live sizes as grey text, the chips in use lit, what does not apply yet greyed
    # (sub: the pick running, axis: its axis 1-3, pivot: 1 base, 2 center, 3 picked)
    def show_state(self, values, step, sub, axis, pivot):
        for line, value in zip(self.lines[:len(self.SIZES)], list(values)):
            line.setPlaceholderText("{:g}".format(round(value, 3)))
        for field, name in ((self.HEIGHT_FIELD, "height"), (self.DEFINED_FIELD, "defined")):
            if step == name and self.step != name and field is not None:
                self.go_to(field)
        self.step = step
        diameter = self.DIAMETER and bool(rt.AlecTools_createOptions.diameter)
        centered = not self.DIAMETER and bool(rt.AlecTools_createOptions.centered)
        if self.DIAMETER:
            self.letters[0][0].setText("D" if diameter else "R")
        base = str(rt.AlecTools_createOptions.baseMode).lstrip("#").lower()
        lit = {"A": bool(rt.AlecTools_createOptions.autoGrid),
               "Q": sub == "movea", "M": sub == "mid", "I": sub == "cross", "T": centered, "O": diameter,
               "W": bool(rt.AlecTools_createEven), "H": bool(rt.AlecTools_createHalf), "N": False,
               "B": pivot == 1 and sub != "pivot", "C": pivot == (1 if self.FLAT else 2) and sub != "pivot",
               "V": sub == "pivot" or pivot == 3}
        for i, key in enumerate("XYZ"):
            lit[key] = sub == "axis" and axis == i + 1
        ucs = ucs_lit(sub if sub in ("face", "three") else "")
        for key, text, kind, tip in UCS_KINDS:
            lit[key] = ucs[kind]
        for text, kind in PLANE_KINDS:
            lit[text] = ucs[kind]
        for name in self.TYPES:
            lit[name] = name == self.TYPE
        for chip, mode, tip in BASE_MODES:
            lit[chip] = base == mode.lower()
        placed = step != "corner"
        enabled = {"A": step == "corner", "Q": placed, "B": placed, "C": placed, "V": placed, "N": step == "defined"}
        for key, b in self.chips.items():
            b.display(lit[key], enabled.get(key, True))

    # the letter of the box being typed in is filled with its color while the caddy has the keyboard
    def show_current(self):
        active = self.isActiveWindow()
        for i, (letter, color) in enumerate(self.letters):
            look = "background: {}; color: {};".format(color, AlecTools_caddy.COLORS["value"]) if active and i == self.current else \
                "background: transparent; color: {};".format(color)
            letter.setStyleSheet(look + " font-weight: bold; border-radius: 3px; padding: {};".format(CHIP_PAD))

    def changeEvent(self, event):
        super().changeEvent(event)
        if event.type() == QtCore.QEvent.ActivationChange and self.lines:
            self.show_current()

    # the next box in direction step (1 or -1)
    def next_box(self, step):
        return (self.current + step) % len(self.lines)

    # Alt+D: from a size box the next size box, from a segments box the first one
    def next_size_box(self):
        return (self.current + 1) % len(self.SIZES) if self.current < len(self.SIZES) else 0

    # the segments box being left shows the number used
    def settle(self):
        i = self.current
        text = self.lines[i].text()
        if i >= len(self.SIZES) and text and int(text) != self.segs_in_range(i, int(text)):
            AlecTools_caddy.set_quietly(self.lines[i], self.lines[i].setText, str(self.segs_in_range(i, int(text))))

    def go_to(self, i):
        self.settle()
        self.current = i
        self.lines[i].setFocus()
        self.lines[i].selectAll()
        self.show_current()

    def segs_default(self, i):
        return self.SEGS[i - len(self.SIZES)][2]

    def segs_in_range(self, i, n):
        return max(self.SEGS[i - len(self.SIZES)][3], min(self.SEGS_MAX, n))

    # right click on box i: a size follows the mouse again, segments go back to the default
    def reset_field(self, i):
        self.go_to(i)
        self.lines[i].setText("" if i < len(self.SIZES) else str(self.segs_default(i)))

    # from the tool after a right click over the caddy: True when it was on a box (reset), so the tool goes on
    def right_click_at(self):
        widget = QtWidgets.QApplication.widgetAt(QtGui.QCursor.pos())
        if widget not in self.lines:
            return False
        widget.right_clicked()
        return True

    # from lib click_caddy: a click on a text box while the tool holds the mouse
    def field_clicked(self, line):
        self.activateWindow()
        self.go_to(self.lines.index(line))

    # unreadable text = no size; segments: an empty box is the default, a number out of range is used at the nearest end of it
    # (shown when the box is left: a 1 typed on the way to 12 is no mistake)
    def changed(self, i, text):
        n = len(self.SIZES)
        if i >= n:
            wanted = int(text) if text else self.segs_default(i)
            used = self.segs_in_range(i, wanted)
            if wanted > self.SEGS_MAX:
                AlecTools_caddy.show_hint("{} {}: {} to {}".format(self.SEGS[i - n][0], self.SEGS_WORD, self.SEGS[i - n][3], self.SEGS_MAX))
            rt.AlecTools_createSetSegs(i - n + 1, used)
            return
        try:
            value = AlecTools_caddy.evaluate(text) if text.strip() else None
        except (SyntaxError, ValueError, ZeroDivisionError):
            value = None
        rt.AlecTools_createType(i + 1, value)

    # command keys; the rest is typed
    def eventFilter(self, watched, event):
        if event.type() not in (QtCore.QEvent.ShortcutOverride, QtCore.QEvent.KeyPress):
            return False
        alt = event.modifiers() == QtCore.Qt.AltModifier
        size_jump = alt and event.key() == QtCore.Qt.Key_D
        measure = alt and event.key() in AXIS_KEYS[:self.MEASURE_AXES]
        # Alt+D, X, Y, Z are claimed here: a Max shortcut on the same keys would take them
        if event.type() == QtCore.QEvent.ShortcutOverride:
            if not (size_jump or measure):
                return False
            event.accept()
            return True
        char = event.text().upper()
        plain = bool(char) and not (event.modifiers() & (QtCore.Qt.ControlModifier | QtCore.Qt.AltModifier))
        if event.key() in (QtCore.Qt.Key_Return, QtCore.Qt.Key_Enter):
            self.settle()
            rt.AlecTools_createEnter()
        elif event.key() == QtCore.Qt.Key_Tab:
            self.go_to(self.next_box(1))
        elif event.key() == QtCore.Qt.Key_Backtab:
            self.go_to(self.next_box(-1))
        elif event.modifiers() == QtCore.Qt.ControlModifier and event.key() in UNDO_COMMANDS:
            rt.execute(UNDO_COMMANDS[event.key()])
        elif size_jump:
            self.go_to(self.next_size_box())
        elif measure:
            rt.AlecTools_createMeasure(AXIS_KEYS.index(event.key()) + 1)
        elif plain and char in self.calls:
            self.run(self.calls[char])
        else:
            return False
        return True

    # from the tool: measured size box i (from 0)
    def set_size(self, i, value):
        AlecTools_caddy.set_quietly(self.lines[i], self.lines[i].setText, "{:g}".format(round(value, 3)))

    # from the tool after a click: watch that viewport (keep_keys takes the keyboard back)
    def take_keys(self):
        self.view = AlecTools_caddy.view_rect()

    def grab_keys(self, first=False):
        self.activateWindow()
        if first:
            self.go_to(0)
        else:
            self.lines[self.current].setFocus()
            self.show_current()

    # timer: take the keyboard back from Max while the mouse is over the viewport; Tab goes to the first box
    def keep_keys(self):
        tab = AlecTools_caddy.button_down(VK_TAB)
        fresh_tab = tab and not self.tab_was_down
        self.tab_was_down = tab
        if not max_has_keys():
            return
        if fresh_tab or (self.view is not None and self.view.contains(QtGui.QCursor.pos())):
            self.grab_keys(first=fresh_tab)

    def showEvent(self, event):
        super().showEvent(event)
        self.view = AlecTools_caddy.view_rect()
        self.keep_timer = QtCore.QTimer(self)
        self.keep_timer.timeout.connect(self.keep_keys)
        self.keep_timer.start(KEEP_MS)
        self.activateWindow()
        self.go_to(self.current)

    # from the tool, for the next object: size box i (from 0) follows the mouse again
    def clear_size(self, i):
        AlecTools_caddy.set_quietly(self.lines[i], self.lines[i].setText, "")

    # a right click on the caddy, off its boxes: as in the viewport
    def mousePressEvent(self, event):
        if event.button() != QtCore.Qt.RightButton:
            super().mousePressEvent(event)
            return
        rt.AlecTools_createRightClick()
        if rt.AlecTools_createRunning:
            rt.AlecTools_createShow()

    # from the tool before it opens another type's caddy
    def let_go(self):
        self.replaced = True

    def closed(self):
        if not self.replaced:
            rt.AlecTools_createEnd()


# a spline type: flat, its segments are interpolation steps
class Spline:
    FLAT = True
    SEGS_LABEL = "Steps"
    SEGS_WORD = "steps"
    SEGS_MAX = 100


# shows the caddy of the type in use, out of a tool's caddies
def show_type(caddies):
    AlecTools_caddy.show(next(c for c in caddies if c.TYPE == rt.AlecTools_createShape.name)())
