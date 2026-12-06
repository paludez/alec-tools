"""Create Box caddies, one per type (tools/create/createBox.ms), on the shared create caddy (lib/AlecTools_createCaddy.py)."""

import AlecTools_createCaddy

CENTER = ("T", "center", "The first click is the middle of the base")
SQUARE = ("W", "square", "Y follows X")
PIVOT_PLACES = "a corner, an edge middle or the middle of the base."
BOX_PLACES = "    a corner, an edge middle or a middle, at the bottom, the middle height or the top."


class BoxTool(AlecTools_createCaddy.CreateCaddy):
    SECTION = "CreateBox"
    TITLE = "Create Box"
    TYPES = ["Box", "Plane", "Rectangle"]


class Box(BoxTool):
    TYPE = "Box"
    SIZES = [("X", "x"), ("Y", "y"), ("Z", "z")]
    SEGS = [("X", "x", 1, 1), ("Y", "y", 1, 1), ("Z", "z", 1, 1)]
    SEGS_GLOBAL = "AlecCreateBox_segs"
    TOGGLES = [("W", "cube", "Y and Z follow X"), CENTER]
    HEIGHT_FIELD = 2
    HELP = AlecTools_createCaddy.help_text([
        "Click: the origin, the opposite corner, the height (snaps: S).",
        "Size: typed negative = toward the minus side. Alt+X / Y / Z: 2 clicks, their distance.",
        "W: cube, Y and Z follow X. T: the first click is the middle of the base.",
        "Pivot (from the origin on): B base, C center, V pick:",
        BOX_PLACES,
    ])


class Plane(BoxTool):
    TYPE = "Plane"
    FLAT = True
    SIZES = [("X", "x"), ("Y", "y")]
    SEGS = [("X", "x", 1, 1), ("Y", "y", 1, 1)]
    SEGS_GLOBAL = "AlecCreateBox_segs"
    TOGGLES = [SQUARE, CENTER]
    MEASURE_AXES = 2
    HELP = AlecTools_createCaddy.help_text([
        "Click: the origin, the opposite corner (snaps: S).",
        "Size: typed negative = toward the minus side. Alt+X / Y: 2 clicks, their distance.",
        "W: square, Y follows X. T: the first click is the middle.",
        "Pivot (from the origin on): C center, V pick " + PIVOT_PLACES,
    ])


class Rectangle(AlecTools_createCaddy.Spline, BoxTool):
    TYPE = "Rectangle"
    SIZES = [("X", "x"), ("Y", "y"), ("Rad", "teal")]
    SEGS = [("N", "all", 6, 0)]
    SEGS_GLOBAL = "AlecCreateRectangle_segs"
    TOGGLES = [SQUARE, CENTER]
    DEFINED_FIELD = 2
    HELP = AlecTools_createCaddy.help_text([
        "Click: the origin, the opposite corner (snaps: S); then Rad takes the keys.",
        "Size: X, Y, Rad the corner radius (at most half a side, kept for the next one). Steps: 0 to 100.",
        "Alt+X / Y / Z: 2 clicks, their distance is X, Y, Rad. W: square, Y follows X. T: the first click is the middle.",
        "Pivot (from the origin on): C center, V pick a corner, an edge middle or the center.",
    ])


AlecTools_createCaddy.show_type([Box, Plane, Rectangle])
