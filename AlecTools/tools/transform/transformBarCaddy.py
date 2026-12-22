"""Transform - Move / Rotate / Scale by Points command line (tools/transform/transformBar.ms): the shared command bar
(lib/AlecTools_commandBar.py) with the mode chips (Move, Rotate, Scale), Copy (lit while on), Reference (Rotate,
Scale: on from the start), Pivot (Scale with Reference, at any step), the help, OK and Cancel."""

from pymxs import runtime as rt

import AlecTools_caddy
import AlecTools_commandBar

# (text, command letter sent to AlecTools_ptSend, tip, points it needs, its key or "")
OPTIONS = [
    ("Copy", "c", "C: on, what you move is a copy: the selection stays where it was, the copy goes to the second point "
     "and is selected; off, the selection moves", 0, "C"),
    ("Reference", "k", "K: Rotate: the old angle by 2 points, then the new one. Scale (on from the start): the length to "
     "change by 2 points, then the length it becomes by 2 points or typed, about the pivot; off: a plain factor", 0, "K"),
    ("Pivot", "j", "J, at any step: the next click is the pivot the scaling is done about (shown with its X / Y / Z axes); "
     "without it: the 1st point", 0, "J"),
]
# the modes: (text, command letter, tip), in AlecTransformBar_mode's order
MODES = [
    ("Move", "v", "V: Move, the base kept"),
    ("Rotate", "o", "O: Rotate about the base, around the drawing plane's normal, the base kept"),
    ("Scale", "l", "L: Scale (uniform) about the base, the base kept"),
]
HELP = "\n".join([
    "The selected objects follow the mouse from a base point (one undo). Move V, Rotate O, Scale L: the mode, the base kept",
    "(the mode buttons, or another mode's macro; the macro of the mode you are in closes the bar).",
    "Move: to a second point. Rotate: about the base, around the drawing plane's normal: a typed angle (45, counterclockwise)",
    "    or a click (its angle from the plane's X). Scale: uniform about the base: a typed factor (2, 0.5, 1/3) or a click",
    "    (its distance from the base in system units: 1 unit away = factor 1), once K turned Reference off.",
    "Scale starts with Reference on: click 2 points = the length to change (it stays drawn with its value), then 2 points",
    "    (or type a number) = the length it becomes. Scaled about the pivot (its X / Y / Z axes): the 1st point, or J at any step, then a",
    "    click. With the pivot given first, the length to change may be typed. The Reference's points snap to the selection too.",
    "Rotate, K Reference: 2 points give the old angle, then the new one typed or by a point.",
    "Points: a click (snaps: S; what moves is not snapped to), or typed + Enter or Space:",
    "    the base: 10,15 = in the drawing plane (Front: the UCS's X and Z); 10,15,5 = in the UCS;",
    "    the second point: @10,15 or @10,15,5 = that far from the base; @10<45 = 10 at 45° (from the plane's X,",
    "    counterclockwise); 10 = 10 toward the mouse; <45 = held at 45°, a number or a click gives how far.",
    "    While you type, the objects already go to the typed point; Enter takes it.",
    "Keys act at once, no Enter, while the box is empty (the blue letter on each button); once something is typed, letters go into the box:",
    "Copy: C, on or off: what you move is a copy, the selection stays where it was; at the second point the copy is made and selected.",
    "Z: the Point menu at the mouse.",
    "Point options: type the word + Enter or Space, or pick it in the Point menu (Point button or Z):",
    "    m = Mid: halfway between 2 clicks.   f = From: click a base point, then @x,y or @d<a from it.",
    "    bb = BBox: the center of a clicked object's bounds.",
    "    ac = Arc center: 3 or more clicks on a circle (snaps), Enter or right click: its center.",
    "    av = Average: clicks (snaps), Enter or right click: their average.   fc = Face center: click a polygon.",
    "    fr = Fraction: a value (0.25 or 1/3), then 2 clicks: the point at that fraction from the 1st.",
    "    A line (i, pa, x, pp): click an edge or a straight spline segment, or 2 points (a snapped click or one off any edge is a point).",
    "    i = Intersection: 2 lines; where they meet in the drawing plane.",
    "    pa = Parallel: Move goes along the line (a number or a click: how far), Rotate turns by its angle (the mouse's side",
    "    picks which way). Not in Scale.",
    "    x = Extension: the point on the line past the end nearer the click (2 points: past the 2nd), a number or a click the length.",
    "    pp = Perpendicular to: the foot of the perpendicular from the base onto the line.",
    "    .x .y .z .xy .xz .yz = filters (menu: Filters): the named UCS coordinates from a 1st click, the rest from a 2nd.",
    "    Words button: the words line under the bar shown or hidden.",
    "Ortho: the mouse held to the plane's X or Y. Polar: near a multiple of the step (its menu) the mouse clicks onto it.",
    "    A snap wins over both; a typed number goes along them. R: Ortho, Polar, free in turn.",
    "UCS: W World, E Face (click it), N 3 points (origin, X, a point of the plane).",
    "Plane: T, Top, Front, Left of the UCS in turn, through the base point.",
    "2D / 2.5D / 3D: D in turn; as Max's snap modes (the tooltips say how each takes snaps).",
    "Right click = Enter: sends what is typed; on an empty box it leaves a pick or a held option, else ends.",
    "OK, Enter on an empty box: done. Cancel, Esc, the macro again: the selection back where it was.",
])


class TransformBarCaddy(AlecTools_commandBar.CommandBar):
    OPTIONS = OPTIONS
    CHOICES = MODES
    HELP = HELP
    OK_TIP = "Done: a move with no second point puts the selection back (Enter or right click on an empty box)"
    CANCEL_TIP = "Cancel: the selection back where it was, no copy (Esc)"

    def __init__(self):
        super().__init__("Transform Bar")

    def build(self):
        super().build()
        for b in self.options:
            b.setCheckable(True)
        self.copy, self.reference, self.pivot = self.options

    def show_state(self, *state):
        super().show_state(*state)
        mode = str(rt.AlecTransformBar_mode).lstrip("#").lower()
        for (text, _, _), b in zip(MODES, self.choices):
            b.setChecked(text.lower() == mode)
        self.copy.setChecked(bool(rt.AlecTransformBar_copy))
        self.reference.setChecked(bool(rt.AlecTransformBar_ref))
        self.pivot.setChecked(bool(rt.AlecTransformBar_pivotAsked))
        if mode == "move":
            self.reference.setVisible(False)
        if not rt.AlecTransformBar_newBy2():
            self.pivot.setVisible(False)

    def next_prompt(self, count):
        return str(rt.AlecTransformBar_prompt())

    def live_text(self, count, length, angle):
        return str(rt.AlecTransformBar_readout())

    def ok(self):
        rt.AlecTransformBar_finish()

    def closed(self):
        rt.AlecTransformBar_end()


AlecTools_caddy.show(TransformBarCaddy())
