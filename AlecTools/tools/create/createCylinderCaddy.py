"""Create Cylinder caddies, one per type (tools/create/createCylinder.ms), on the shared create caddy (lib/AlecTools_createCaddy.py)."""

import AlecTools_createCaddy

BASE_LINES = [
    "Base (T cycles it): Center the center, then the radius; 2P the 2 ends of a diameter;",
    "    3P 3 points of the circle, which lies in their plane.",
    "    TTR tangent to 2 lines, the radius from the mouse or typed; TTT tangent to 3 lines.",
    "    A line: the edge or straight spline segment under the mouse (white), else 2 clicks;",
    "    the circle lies in the UCS plane through the first line, the mouse picks which one.",
    "    Pivot once the circle is set.",
    "O: the size box is the diameter (D) instead of the radius (R).",
]


class CylinderTool(AlecTools_createCaddy.CreateCaddy):
    SECTION = "CreateCylinder"
    TYPES = ["Cylinder", "Sphere", "Circle"]
    DIAMETER = True


class Cylinder(CylinderTool):
    TYPE = "Cylinder"
    SIZES = [("R", "x"), ("H", "z")]
    SEGS = [("H", "z", 1, 1), ("Cap", "all", 1, 1), ("Sides", "all", 24, 3)]
    SEGS_GLOBAL = "AlecCreateCylinder_segs"
    TOGGLES = [("W", "h = d", "The height follows the diameter")]
    HEIGHT_FIELD = 1
    HELP = AlecTools_createCaddy.help_text([
        "Click: the base (see Base), the height (snaps: S).",
        "Size: R radius (D with O), H height (typed negative: down).",
        "Segs: H height, Cap, Sides (3 or more).",
    ] + BASE_LINES + [
        "Alt+X / Y: 2 clicks, their distance is R (D with O). Alt+Z: 2 clicks, the height.",
        "W: the height follows the diameter.",
        "Pivot (from the center on): B base, C center, V pick: on the base, the middle or the top,",
        "    the center or a point of the circle on the X or Y axis.",
    ])


class Sphere(CylinderTool):
    TYPE = "Sphere"
    SIZES = [("R", "x")]
    SEGS = [("N", "all", 32, 4)]
    SEGS_GLOBAL = "AlecCreateSphere_segs"
    TOGGLES = [("H", "Half","A hemisphere"), ("U", "Quad", "A quad sphere: a cube pushed round, even faces (Editable Poly)")]
    OWN_TOGGLES = {"U": ("AlecCreateSphere_toggleQuad", "AlecCreateSphere_quad")}
    HELP = AlecTools_createCaddy.help_text([
        "Click: the pivot point, the radius (snaps: S); 2P / 3P: the circle, its middle is the pivot point.",
        "Size: R radius (D with O). Segs: N segments around (4 or more).",
    ] + BASE_LINES + [
        "Alt+X / Y / Z: 2 clicks, their distance is R (D with O).",
        "Pivot: always on the origin; the sphere is placed around it. B bottom (on the plane), C center,",
        "    V pick the middle of a side of its cube or the center. The hatched circle lies on the plane.",
        "H: a hemisphere.",
        "U: a quad sphere (kept for the session): a cube with N / 4 segments a side pushed round, quads of near",
        "    equal size, an Editable Poly. A quad hemisphere is open at the bottom.",
    ])


class Circle(AlecTools_createCaddy.Spline, CylinderTool):
    TYPE = "Circle"
    SIZES = [("R", "x")]
    SEGS = [("N", "all", 6, 0)]
    SEGS_GLOBAL = "AlecCreateCircle_segs"
    HELP = AlecTools_createCaddy.help_text([
        "Click: the circle (see Base), snaps: S.",
        "Size: R radius (D with O). Steps: 0 to 100.",
    ] + BASE_LINES + [
        "Alt+X / Y / Z: 2 clicks, their distance is R (D with O).",
        "Pivot (from the center on): C center, V pick the center or a point on the X or Y axis.",
    ])


AlecTools_createCaddy.show_type([Cylinder, Sphere, Circle])
