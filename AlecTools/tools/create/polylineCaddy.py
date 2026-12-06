"""Create - Polyline command line (tools/create/polyline.ms): a bar at the bottom middle of the active viewport, docked
again when the active viewport or the layout changes. History line, prompt with option chips and the Point menu (also Z, at the mouse),
the input box (it keeps the keyboard, taken back after viewport clicks), the mouse in the UCS; a words line under it; 2D / 2.5D / 3D, Ortho, Polar, the UCS (World, Face, 3 points) and the drawing
plane (Top, Front, Left) as in the create caddies (lib/AlecTools_createCaddy.py), help, OK, Cancel."""

from pymxs import runtime as rt
from PySide6 import QtCore, QtGui, QtWidgets

import AlecTools_caddy
import AlecTools_createCaddy

# what the input box takes: numbers, , @ < / and the words; a key letter on an empty box acts at once (self.keys)
INPUT_TEXT = r"[0-9.,@</+\-a-zA-Z]*"
TYPE_ROOM = 300  # px added to the buttons' width, for the input box
SEND_KEYS = (QtCore.Qt.Key_Return, QtCore.Qt.Key_Enter, QtCore.Qt.Key_Space)
# (text, MAXScript name, tip)
MODES = [
    ("2D", "twoD", "Points on the drawing plane; a snap off the plane is ignored, a typed point is put on it"),
    ("2.5D", "twoFiveD", "Snaps catch 3D objects, the point is projected onto the drawing plane"),
    ("3D", "threeD", "Snaps keep their height, a typed x,y,z is used as it is; off a snap the mouse moves on the drawing plane"),
]
# (text, command letter sent to AlecPolyline_send, tip, points it needs, its key or "")
OPTIONS = [
    ("Close", "c", "C: back to the start point and finish (from the 3rd point on)", 3, "C"),
    ("Length", "l", "The last segment continued: a number or a click gives the length", 2, ""),
    ("Undo", "u", "U: take the last point back (down to the start point)", 2, "U"),
]
# the Point menu at the mouse
MENU_KEY = "Z"
# the point options of this menu group go into a Filters submenu and show as one name in the words line
FILTER_GROUP = 3
FILTER_SHORT = ".xyz"
# a pick's prompt: AlecPolyline_sub: text ({0}: the point or line asked, {v}: the fraction, {f} / {F}: the filter)
PICK_PROMPTS = {
    "face": "Plane from a face: click it",
    "mid": "Mid: click point {0} of 2",
    "base": "From: click the base point",
    "bbox": "BBox center: click an object",
    "para": "Parallel: click an edge or a straight spline segment",
    "fraction": "Fraction {v}: click point {0} of 2",
    "int": "Intersection: line {0} of 2: click an edge, or 2 points",
    "ext": "Extension: click an edge or a straight spline segment, near the end it goes on from",
    "filter": "Filter .{f}: click point {0} of 2 ({F} from the 1st, the rest from the 2nd)",
}
# the UCS buttons: AlecTools_ucsKind: key sent; the UCS picks are these kinds
UCS_KEYS = {"world": "W", "face": "E", "three": "S"}
# keys that go to the next one: Ortho / Polar / free, the drawing plane, the mode
HELD_KEY = "R"
PLANE_KEY = "T"
MODE_KEY = "D"
POLAR_STEPS = [5, 15, 30, 45, 90]
HELP = "\n".join([
    "Points: a click (snaps: S), or typed + Enter or Space:",
    "    10 = 10 toward the mouse; 10,15 = in the drawing plane (Front: the UCS's X and Z); 10,15,5 = in the UCS;",
    "    @10,15 or @10,15,5 = the same from the last point;",
    "    @10<45 = 10 at 45° from the last point (from the plane's X, counterclockwise); 10<45 = from the UCS origin.",
    "    The start point: a click or coordinates.",
    "    <45 = the next point held at 45°: a number or a click gives how far.",
    "Keys act at once, no Enter, while the box is empty (the blue letter on each button); once something is typed, letters go into the box:",
    "Close: C, from the 3rd point. Undo: U, the last point back. Z: the Point menu at the mouse.",
    "Length (button): the last segment continued by a number or a click.",
    "Point options: type the word + Enter or Space, or pick it in the Point menu (Point button or Z):",
    "    m = Mid: the next point halfway between 2 clicks.   f = From: click a base point, then @x,y or @d<a from it.",
    "    bb = BBox: the center of a clicked object's bounds.",
    "    p = Perpendicular: the next segment at 90° to the last, the mouse picks the side, a number or a click the length.",
    "    pa = Parallel: click an edge or a straight spline segment, the next segment runs along it.",
    "    fr = Fraction: a value (0.25 or 1/3), then 2 clicks: the point at that fraction from the 1st.",
    "    i = Intersection: 2 lines, each an edge or 2 clicks (a snap is a point); where they meet in the drawing plane.",
    "    x = Extension: click an edge near one end; the next point on its line past that end, a number or a click the length.",
    "    .x .y .z .xy .xz .yz = filters (menu: Filters): the named UCS coordinates from a 1st click, the rest from a 2nd.",
    "    Words button: the words line under the bar shown or hidden.",
    "Ortho: the mouse held to the plane's X or Y. Polar: near a multiple of the step (its menu) the mouse clicks onto it,",
    "    a dotted ray and its length < angle show it. A snap wins over both; a typed number goes along them.",
    "    R: Ortho, Polar, free in turn.",
    "UCS: W World, E Face (click it), S 3 points (origin, X, a point of the plane).",
    "Plane: T, Top, Front, Left of the UCS (its XY, XZ, YZ) in turn, through the last point; the UCS and its axes stay.",
    "    The UCS and plane of Box and Cylinder too. A new UCS or plane keeps the points drawn.",
    "2D / 2.5D / 3D: D in turn; as Max's snap modes (the tooltips say how each takes snaps).",
    "Right click = Enter: sends what is typed; on an empty box it leaves a pick or a held option, else finishes.",
    "OK, Enter on an empty box: finish. Cancel, Esc, the macro again: nothing is made.",
])


def chip(text, tip, slot, checkable=False):
    b = QtWidgets.QPushButton(text)
    b.setToolTip(tip)
    b.setFocusPolicy(QtCore.Qt.NoFocus)
    b.setCheckable(checkable)
    b.clicked.connect(lambda c: slot())
    return b


# text as rich text with key (its first place in it, any case) bold, underlined, in color
def marked(text, key, color):
    i = text.lower().find(key.lower())
    n = len(key)
    return '{}<span style="color: {}; font-weight: bold; text-decoration: underline;">{}</span>{}'.format(
        text[:i], color, text[i:i + n], text[i + n:])


# the point options as AlecPolyline_words has them: (word, short name, menu name, menu group)
def words():
    return [(str(w[0]), str(w[2]), str(w[3]), int(w[4])) for w in rt.AlecPolyline_words]


# a menu popped up above its button
def popup_above(menu, button):
    menu.popup(button.mapToGlobal(QtCore.QPoint(0, -menu.sizeHint().height())))


# a chip whose key letter (the first one in its text) is bold, underlined, colored; texts: all it may show (the
# widest sets its size), the first shown
class KeyChip(QtWidgets.QPushButton):
    def __init__(self, texts, key, tip, slot, checkable=False):
        super().__init__()
        self.key = key
        self.setToolTip(tip)
        self.setFocusPolicy(QtCore.Qt.NoFocus)
        self.setCheckable(checkable)
        self.clicked.connect(lambda c: slot())
        self.label = QtWidgets.QLabel("")
        self.label.setAttribute(QtCore.Qt.WA_TransparentForMouseEvents)
        self.label.setAlignment(QtCore.Qt.AlignCenter)
        layout = QtWidgets.QHBoxLayout(self)
        layout.setContentsMargins(7, 2, 7, 2)
        layout.addWidget(self.label)
        size = QtCore.QSize()
        for text in texts:
            self.set_text(text)
            size = size.expandedTo(self.label.sizeHint())
        self.setMinimumSize(size + QtCore.QSize(14, 4))
        self.set_text(texts[0])
        self.toggled.connect(lambda on: self.recolor())

    def set_text(self, text):
        self.text = text
        self.recolor()

    # the label as the button's own text would be: lit, plain, disabled; the key letter blue, black on a lit button
    def recolor(self):
        key = "disabled" if not self.isEnabled() else "value" if self.isChecked() else "text"
        self.label.setStyleSheet("color: {};".format(AlecTools_caddy.COLORS[key]))
        letter = "disabled" if not self.isEnabled() else "dark_text" if self.isChecked() else "accent"
        self.label.setText(marked(self.text, self.key, AlecTools_caddy.COLORS[letter]))

    def changeEvent(self, event):
        super().changeEvent(event)
        if event.type() == QtCore.QEvent.EnabledChange:
            self.recolor()


class PolylineCaddy(AlecTools_caddy.Caddy):
    KEY_TOGGLES = True
    OWN_KEYS = "".join(o[4] for o in OPTIONS) + "".join(UCS_KEYS.values()) + HELD_KEY + PLANE_KEY + MODE_KEY + MENU_KEY

    def __init__(self):
        self.view = None
        self.layout_seen = None
        super().__init__("Polyline", "Polyline", "", "", bare=True)

    def build(self):
        self.history = QtWidgets.QLabel("")
        self.error = QtWidgets.QLabel("")
        self.error.setStyleSheet("color: {};".format(AlecTools_caddy.COLORS["error"]))
        top = QtWidgets.QHBoxLayout()
        top.addWidget(self.history)
        top.addStretch()
        top.addWidget(self.error)
        self.body.addLayout(top)

        self.prompt = QtWidgets.QLabel("")
        # key letter: what it runs
        self.keys = {}
        self.options = []
        for text, letter, tip, fewest, key in OPTIONS:
            run = lambda k=letter: self.command(k)
            if key:
                self.keys[key] = run
            self.options.append(KeyChip([text], key, tip, run) if key else chip(text, tip, run))
        self.point_menu = QtWidgets.QMenu(self)
        group = None
        filters = None
        for word, short, name, in_group in words():
            if group is not None and in_group != group:
                self.point_menu.addSeparator()
            group = in_group
            if in_group == FILTER_GROUP and filters is None:
                filters = self.point_menu.addMenu("Filters")
            menu = filters if in_group == FILTER_GROUP else self.point_menu
            menu.addAction("{}\t{}".format(name, word)).triggered.connect(lambda c=False, w=word: self.command(w))
        self.point = chip("Point ▾", "The point options, each with its word to type (Z: this menu at the mouse)", self.open_point_menu)
        self.keys[MENU_KEY] = lambda: self.point_menu.popup(QtGui.QCursor.pos())
        self.input = QtWidgets.QLineEdit()
        self.input.setValidator(QtGui.QRegularExpressionValidator(QtCore.QRegularExpression(INPUT_TEXT)))
        self.input.textEdited.connect(lambda t: self.mark_bad(""))
        self.input.installEventFilter(self)
        self.cursor = QtWidgets.QLabel("")
        self.cursor.setMinimumWidth(160)
        self.cursor.setAlignment(QtCore.Qt.AlignRight | QtCore.Qt.AlignVCenter)
        line = QtWidgets.QHBoxLayout()
        line.setSpacing(AlecTools_caddy.CHIP_GAP)
        line.addWidget(self.prompt)
        for b in self.options + [self.point]:
            line.addWidget(b)
        line.addSpacing(6)
        line.addWidget(self.input, 1)
        line.addWidget(self.cursor)
        self.body.addLayout(line)

        buttons = QtWidgets.QHBoxLayout()
        buttons.setSpacing(AlecTools_caddy.CHIP_GAP)
        self.keys[MODE_KEY] = lambda: rt.AlecPolyline_nextMode()
        # MAXScript name: its button
        self.modes = {}
        for text, name, tip in MODES:
            self.modes[name] = KeyChip([text], MODE_KEY, tip + "\nD: the next mode", lambda n=name: rt.AlecPolyline_setMode(rt.Name(n)),
                                       checkable=True)
            buttons.addWidget(self.modes[name])
        buttons.addSpacing(12)
        self.ortho = KeyChip(["Ortho"], HELD_KEY, "The mouse held to the drawing plane's X or Y, whichever is nearer (a snap wins). "
                             "R: Ortho, Polar, free in turn", lambda: rt.AlecPolyline_setOrtho(self.ortho.isChecked()), checkable=True)
        self.polar = KeyChip(["Polar"], HELD_KEY, "Near a multiple of the step the mouse clicks onto it: a dotted ray (a snap wins). "
                             "R: Ortho, Polar, free in turn", lambda: rt.AlecPolyline_setPolar(self.polar.isChecked()), checkable=True)
        self.keys[HELD_KEY] = lambda: rt.AlecPolyline_nextHeld()
        self.step = chip("", "The Polar step", self.open_steps)
        self.step_menu = QtWidgets.QMenu(self)
        for step in POLAR_STEPS:
            self.step_menu.addAction("{}°".format(step)).triggered.connect(lambda c=False, step=step: rt.AlecPolyline_setPolarStep(step))
        for b in (self.ortho, self.polar, self.step):
            buttons.addWidget(b)
        self.show_held()
        buttons.addSpacing(12)
        self.ucs = {}
        for letter, text, kind, tip in AlecTools_createCaddy.UCS_KINDS:
            key = UCS_KEYS[kind]
            self.keys[key] = lambda k=key: self.command(k)
            self.ucs[kind] = KeyChip([text.capitalize()], key, tip, self.keys[key], checkable=True)
            buttons.addWidget(self.ucs[kind])
        buttons.addSpacing(12)
        self.keys[PLANE_KEY] = lambda: rt.AlecPolyline_nextPlane()
        self.plane = KeyChip(["Plane " + text for text, kind in AlecTools_createCaddy.PLANE_KINDS], PLANE_KEY,
                             AlecTools_createCaddy.PLANE_TIP + "\nT or a click: Top, Front, Left in turn", self.keys[PLANE_KEY])
        buttons.addWidget(self.plane)
        self.show_ucs("")
        buttons.addStretch()
        self.words_button = chip("Words", "The words line under the bar: shown or hidden", self.toggle_words, checkable=True)
        buttons.addWidget(self.words_button)
        icon = self.help_icon(HELP)
        if icon is not None:
            buttons.addWidget(icon)
        buttons.addWidget(self.band_button("ok", "✓", "Finish: make the line (Enter or right click on an empty box)", self.ok))
        buttons.addWidget(self.band_button("cancel", "✕", "Cancel: nothing is made (Esc)", self.cancel))
        self.body.addLayout(buttons)

        shown_words = [(short, word) for word, short, name, group in words() if group != FILTER_GROUP] + [(FILTER_SHORT, ".")]
        self.words_line = QtWidgets.QLabel("   ".join(marked(short, word, AlecTools_caddy.COLORS["accent"]) for short, word in shown_words))
        self.body.addWidget(self.words_line)
        shown = bool(rt.AlecPolyline_options.showWords)
        self.words_button.setChecked(shown)
        self.words_line.setVisible(shown)

    # the step menu, above the button
    def open_steps(self):
        popup_above(self.step_menu, self.step)

    # the Point menu, above its button
    def open_point_menu(self):
        popup_above(self.point_menu, self.point)

    # the Words button: the words line shown or hidden, the bar docked again
    def toggle_words(self):
        shown = self.words_button.isChecked()
        rt.AlecPolyline_setShowWords(shown)
        self.words_line.setVisible(shown)
        self.dock()

    # the UCS and plane buttons as they are; picking: the UCS pick running ("face", "three" or "")
    def show_ucs(self, picking):
        lit = AlecTools_createCaddy.ucs_lit(picking)
        for kind, b in self.ucs.items():
            b.setChecked(lit[kind])
        plane = str(rt.AlecTools_ucsPlane).lstrip("#").lower()
        self.plane.set_text("Plane " + next(text for text, kind in AlecTools_createCaddy.PLANE_KINDS if kind == plane))

    # the mode, Ortho, Polar and the step as the tool has them
    def show_held(self):
        o = rt.AlecPolyline_options
        mode = str(o.mode).lstrip("#").lower()
        for name, b in self.modes.items():
            b.setChecked(name.lower() == mode)
        self.ortho.setChecked(o.ortho)
        self.polar.setChecked(o.polar)
        self.step.setText("{}° ▾".format(int(o.polarStep)))

    # the text to the tool; a bad one stays in the box, red, with the reason
    def send(self, text):
        why = rt.AlecPolyline_send(text)
        if not self.isVisible():
            return
        if why:
            self.mark_bad(why)
            return
        self.input.clear()

    # from the tool, a right click: the typed input sent as Enter would; False when the box is empty
    def enter_typed(self):
        text = self.input.text()
        if not text.strip():
            return False
        self.send(text)
        return True

    def mark_bad(self, why):
        self.error.setText(why)
        self.input.setStyleSheet("QLineEdit {{ background: {}; }}".format(AlecTools_caddy.COLORS["error"]) if why else "")

    # a command key: what is typed stays in the box
    def command(self, key):
        why = rt.AlecPolyline_send(key.lower())
        if self.isVisible():
            self.error.setText(why)

    # Enter, Space: send; a letter of keys on an empty box: at once, else it is typed
    def eventFilter(self, watched, event):
        if watched is not self.input or event.type() != QtCore.QEvent.KeyPress:
            return False
        char = event.text().upper()
        plain = bool(char) and not (event.modifiers() & (QtCore.Qt.ControlModifier | QtCore.Qt.AltModifier))
        if event.key() in SEND_KEYS:
            self.send(self.input.text())
        elif plain and char in self.keys and not self.input.text():
            if not event.isAutoRepeat():
                self.keys[char]()
        else:
            return False
        return True

    # from the tool: what show_state shows
    def show_state(self, sub, picked, count, length, angle, last, cursor, asked):
        if sub == "three":
            prompt = "Plane from 3 points: click point {} of 3 (origin, X, a point of the plane)".format(picked + 1)
        elif sub:
            f = str(rt.AlecPolyline_filter)
            prompt = PICK_PROMPTS[sub].format(picked + 1, v="{:g}".format(rt.AlecPolyline_factor), f=f, F=f.upper())
        else:
            prompt = asked or ("Next point or" if count else "Start point:")
        self.prompt.setText(prompt)
        self.show_ucs(sub if sub in UCS_KEYS else "")
        for b, option in zip(self.options, OPTIONS):
            fewest = option[3]
            b.setVisible(bool(count) and not sub and not asked)
            b.setEnabled(count >= fewest)
        self.point.setVisible(not sub and not asked)
        live = "Segment {} = {}  < {:.1f}°".format(count, length, angle) if length else ""
        self.history.setText("   |   ".join(t for t in (live, "last: " + last if last else "") if t))
        self.show_held()
        self.cursor.setText("" if cursor is None else "{:.2f}, {:.2f}, {:.2f}".format(cursor.x, cursor.y, cursor.z))

    # the bar at the bottom middle of the active viewport: as wide as its buttons need plus room to type, at most the viewport
    def dock(self):
        self.view = AlecTools_caddy.view_rect()
        self.setFixedWidth(min(self.view.width(), self.natural_width))
        self.adjustSize()
        self.move(self.view.center().x() - self.width() // 2, self.view.bottom() + 1 - self.height())

    # what moves the active viewport: which one, the layout, its size, the Max window
    def layout_now(self):
        return (rt.viewport.activeViewport, str(rt.viewport.getLayout()), str(rt.getViewSize()), str(rt.getMAXWindowPos()),
                str(rt.getMAXWindowSize()))

    # timer: docked again when the viewport moved; the keyboard taken back from Max while the mouse is over the viewport
    def keep_keys(self):
        now = self.layout_now()
        if now != self.layout_seen:
            self.layout_seen = now
            self.dock()
        if AlecTools_createCaddy.max_has_keys() and self.view.contains(QtGui.QCursor.pos()):
            self.activateWindow()
            self.input.setFocus()

    # from the tool after a click
    def take_keys(self):
        self.view = AlecTools_caddy.view_rect()

    # from lib click_caddy: a click on the input box while the tool holds the mouse
    def field_clicked(self, line):
        self.activateWindow()
        line.setFocus()

    def showEvent(self, event):
        super().showEvent(event)
        self.natural_width = self.sizeHint().width() + TYPE_ROOM
        self.layout_seen = self.layout_now()
        self.dock()
        self.keep_timer = QtCore.QTimer(self)
        self.keep_timer.timeout.connect(self.keep_keys)
        self.keep_timer.start(AlecTools_createCaddy.KEEP_MS)
        self.activateWindow()
        self.input.setFocus()

    # docked: no drag; a right click as in the viewport
    def mousePressEvent(self, event):
        if event.button() == QtCore.Qt.RightButton:
            rt.AlecPolyline_rightClick()

    def ok(self):
        rt.AlecPolyline_finish()

    def closed(self):
        rt.AlecPolyline_end()


AlecTools_caddy.show(PolylineCaddy())
