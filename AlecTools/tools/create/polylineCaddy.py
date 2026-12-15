"""Create - Polyline command line (tools/create/polyline.ms): the shared command bar (lib/AlecTools_commandBar.py) with Close,
Length, Undo, the help, OK and Cancel of the line."""

from pymxs import runtime as rt

import AlecTools_caddy
import AlecTools_commandBar

# (text, command letter sent to AlecTools_ptSend, tip, points it needs, its key or "")
OPTIONS = [
    ("Close", "c", "C: back to the start point and finish (from the 3rd point on)", 3, "C"),
    ("Length", "l", "The last segment continued: a number or a click gives the length", 2, ""),
    ("Undo", "u", "U: take the last point back (down to the start point)", 2, "U"),
]
HELP = "\n".join([
    "Points: a click (snaps: S), or typed + Enter or Space:",
    "    10 = 10 toward the mouse; 10,15 = in the drawing plane (Front: the UCS's X and Z); 10,15,5 = in the UCS;",
    "    @10,15 or @10,15,5 = the same from the last point;",
    "    @10<45 = 10 at 45° from the last point (from the plane's X, counterclockwise); 10<45 = from the UCS origin.",
    "    The start point: a click or coordinates. While you type, the live segment goes to the typed point.",
    "    <45 = the next point held at 45°: a number or a click gives how far.",
    "Keys act at once, no Enter, while the box is empty (the blue letter on each button); once something is typed, letters go into the box:",
    "Close: C, from the 3rd point. Undo: U, the last point back. Z: the Point menu at the mouse.",
    "Length (button): the last segment continued by a number or a click.",
    "Point options: type the word + Enter or Space, or pick it in the Point menu (Point button or Z):",
    "    m = Mid: the next point halfway between 2 clicks.   f = From: click a base point, then @x,y or @d<a from it.",
    "    bb = BBox: the center of a clicked object's bounds.",
    "    p = Perpendicular: the next segment at 90° to the last, the mouse picks the side, a number or a click the length.",
    "    ac = Arc center: 3 or more clicks on a circle (snaps), Enter or right click: its center.",
    "    av = Average: clicks (snaps), Enter or right click: their average.   fc = Face center: click a polygon.",
    "    fr = Fraction: a value (0.25 or 1/3), then 2 clicks: the point at that fraction from the 1st.",
    "    A line (i, pa, x, pp): click an edge or a straight spline segment, or 2 points (a snapped click or one off any edge is a point).",
    "    i = Intersection: 2 lines; where they meet in the drawing plane.",
    "    pa = Parallel: the next segment runs along the line.",
    "    x = Extension: the next point on the line past the end nearer the click (2 points: past the 2nd), a number or a click the length.",
    "    pp = Perpendicular to: the next point is the foot of the perpendicular from the last point onto the line.",
    "    .x .y .z .xy .xz .yz = filters (menu: Filters): the named UCS coordinates from a 1st click, the rest from a 2nd.",
    "    Words button: the words line under the bar shown or hidden.",
    "Ortho: the mouse held to the plane's X or Y. Polar: near a multiple of the step (its menu) the mouse clicks onto it,",
    "    a dotted ray and its length < angle show it. A snap wins over both; a typed number goes along them.",
    "    R: Ortho, Polar, free in turn.",
    "UCS: W World, E Face (click it), N 3 points (origin, X, a point of the plane).",
    "Plane: T, Top, Front, Left of the UCS (its XY, XZ, YZ) in turn, through the last point; the UCS and its axes stay.",
    "    The UCS and plane of Box and Cylinder too. A new UCS or plane keeps the points drawn.",
    "2D / 2.5D / 3D: D in turn; as Max's snap modes (the tooltips say how each takes snaps).",
    "Right click = Enter: sends what is typed; on an empty box it leaves a pick or a held option, else finishes.",
    "OK, Enter on an empty box: finish. Cancel, Esc, the macro again: nothing is made.",
])


class PolylineCaddy(AlecTools_commandBar.CommandBar):
    OPTIONS = OPTIONS
    HELP = HELP
    FIRST_PROMPT = "Start point:"
    NEXT_PROMPT = "Next point or"
    LIVE = "Segment {count} = {length}  < {angle:.1f}°"
    OK_TIP = "Finish: make the line (Enter or right click on an empty box)"
    CANCEL_TIP = "Cancel: nothing is made (Esc)"

    def __init__(self):
        super().__init__("Polyline")

    def ok(self):
        rt.AlecPolyline_finish()

    def closed(self):
        rt.AlecTools_ptEnd()


AlecTools_caddy.show(PolylineCaddy())

