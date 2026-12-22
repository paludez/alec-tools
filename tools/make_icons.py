"""Draws our own icons in the style of Max's: icons/<Macro>.svg, 24 x 24 grid.

Run: .tools/python/python.exe tools/make_icons.py
"""
from math import cos, pi, radians, sin
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "icons"

GRAY, TEAL, ORANGE, DARK = "#d0d0d0", "#47c0c0", "#ffb620", "#383838"  # Max's own, DARK is the thin edge


# ---- shapes: every one is a path with Max's thin dark edge ----

def shape(d, color, extra=""):
    """A filled path over its own dark edge."""
    return (f'<path d="{d}" fill="{DARK}" stroke="{DARK}" stroke-width="1"{extra}/>'
            f'<path d="{d}" fill="{color}"{extra}/>')


def poly(points, color):
    return shape("M" + " L".join(f"{x:g} {y:g}" for x, y in points) + " Z", color)


def rect(x, y, w, h, color):
    return poly([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], color)


def dot(x, y, r, color):
    return shape(f"M{x - r:g} {y:g} a{r:g} {r:g} 0 1 0 {2 * r:g} 0 a{r:g} {r:g} 0 1 0 {-2 * r:g} 0 Z", color)


def ring(x, y, rx, ry, w, color):
    """An ellipse with a hole, w thick."""
    def oval(a, b):
        return f"M{x - a:g} {y:g} a{a:g} {b:g} 0 1 0 {2 * a:g} 0 a{a:g} {b:g} 0 1 0 {-2 * a:g} 0 Z"
    return shape(oval(rx, ry) + " " + oval(rx - w, ry - w), color, ' fill-rule="evenodd"')


def lines(d, color, w=1.5):
    """Lines with no fill, over their dark edge."""
    return "".join(f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{t:g}" stroke-linejoin="round"/>'
                   for c, t in ((DARK, w + 1), (color, w)))


def cut(d):
    """A dark detail inside a shape."""
    return f'<path d="{d}" fill="{DARK}"/>'


def placed(part, x, y, scale):
    return f'<g transform="translate({x:g} {y:g}) scale({scale:g})">{part}</g>'


# ---- pieces shared by more icons ----

def move_cross():
    """Max's Move: four arrows, full grid."""
    arm, points = [(10.5, 13.5), (5.5, 13.5), (5.5, 17), (.5, 12), (5.5, 7), (5.5, 10.5)], []
    for _ in range(4):
        points += arm
        arm = [(24 - y, x) for x, y in arm]
    return poly(points, GRAY)


def turn_arrow():
    """Max's RotateCW: a ring open at the top right, ending in an arrow."""
    return shape("M22 13.5 A10 10 0 1 1 12 3.5 L12 .5 L17 5.5 L12 10.5 L12 7.5 A6 6 0 1 0 18 13.5 Z", GRAY)


def dashed_frame(color):
    """Max's dashed square, full grid."""
    dashes = ""
    for at in (.5, 5.5, 10.5, 15.5, 20.5):
        dashes += rect(at, .5, 3, 2, color) + rect(at, 21.5, 3, 2, color)
        dashes += rect(.5, at, 2, 3, color) + rect(21.5, at, 2, 3, color)
    return dashes


def scale_box():
    """Max's UniformScale."""
    corner = poly([(9.5, 8.5), (15.5, 8.5), (15.5, 14.5), (13.5, 14.5), (13.5, 10.5), (9.5, 10.5)], TEAL)
    return dashed_frame(TEAL) + rect(.5, 13.5, 10, 10, GRAY) + corner


def two_points(x1=3.5, y1=20.5, x2=20.5, y2=3.5):
    return dot(x1, y1, 2.5, TEAL) + dot(x2, y2, 2.5, TEAL)


def typed(part):
    """The part smaller, with a box that holds a text cursor."""
    return (placed(part, 0, 0, .8) + rect(10, 15, 13, 8, TEAL)
            + cut("M12 17 h3 v1 h-1 v2 h1 v1 h-3 v-1 h1 v-2 h-1 Z"))


def converted(part):
    """The part with the orange action arrow over its lower right."""
    return part + poly([(10, 17), (16, 17), (16, 14), (23, 19), (16, 23.5), (16, 21), (10, 21)], ORANGE)


def dimension(x1, x2, y, head=5, half=4):
    """A dimension line with an arrow at each end."""
    return poly([(x1, y), (x1 + head, y - half), (x1 + head, y - 1), (x2 - head, y - 1), (x2 - head, y - half),
                 (x2, y), (x2 - head, y + half), (x2 - head, y + 1), (x1 + head, y + 1), (x1 + head, y + half)], TEAL)


def angle_dimension(x, y, r, start, end, head=17, half=3.5):
    """The same on an arc, angles in degrees."""
    def at(radius, degrees):
        return x + radius * cos(radians(degrees)), y - radius * sin(radians(degrees))
    steps = [start + head + (end - start - 2 * head) * i / 8 for i in range(9)]
    outer = [at(r + 1, a) for a in steps]
    inner = [at(r - 1, a) for a in reversed(steps)]
    return poly([at(r, start), at(r + half, start + head)] + outer + [at(r + half, end - head), at(r, end),
                 at(r - half, end - head)] + inner + [at(r - half, start + head)], TEAL)


def checker_ball(x, y, r, cell):
    """Max's material ball. A check cut by the edge keeps only the points inside the circle."""
    checks = ""
    for i in range(-4, 4):
        for j in range(-4, 4):
            if (i + j) % 2:
                continue
            fine = [k / 8 for k in range(8)]
            edge = ([(i + k, j) for k in fine] + [(i + 1, j + k) for k in fine]
                    + [(i + 1 - k, j + 1) for k in fine] + [(i, j + 1 - k) for k in fine])
            inside = []
            for u, v in edge:
                length = max((u * u + v * v) ** .5 * cell / r, 1)
                inside.append((x + u * cell / length, y + v * cell / length))
            if min(u * u + v * v for u, v in edge) ** .5 * cell < r - .5:
                checks += cut("M" + " L".join(f"{u:.2f} {v:.2f}" for u, v in inside) + " Z")
    return dot(x, y, r, GRAY) + checks


def picture():
    return (rect(1, 2, 19, 16, GRAY) + cut("M3 4 h15 v12 h-15 Z")
            + poly([(4, 15.5), (8.5, 8), (11, 12), (13, 10), (17, 15.5)], GRAY) + dot(14, 7, 1.7, TEAL))


def bulb():
    return (shape("M7 15.5 C7 12.5 3 11.5 3 7.5 A6.5 6.5 0 0 1 16 7.5 C16 11.5 12 12.5 12 15.5 Z", GRAY)
            + rect(7, 16.5, 5, 2, TEAL) + rect(8, 19.5, 3, 2, TEAL))


def cube():
    return (poly([(10, 1), (19, 5), (10, 9), (1, 5)], TEAL) + poly([(1, 6), (9.5, 10), (9.5, 20), (1, 16)], GRAY)
            + poly([(19, 6), (10.5, 10), (10.5, 20), (19, 16)], GRAY))


def wire_box():
    return lines("M12 1.5 L21.5 6.5 V17.5 L12 22.5 L2.5 17.5 V6.5 Z M2.5 6.5 L12 11.5 L21.5 6.5 M12 11.5 V22.5", TEAL)


def bounding_box():
    """Max's BoundingBox: a ball between the back and the front edges of its cage."""
    return lines("M12 12 V1.5 M12 12 L2.5 17.5 M12 12 L21.5 17.5", TEAL, 1) + dot(12, 12, 6, GRAY) + wire_box()


def ruler(y):
    ticks = "".join(f"M{x:g} {y:g} h1 v{3 if i % 2 else 2} h-1 Z " for i, x in enumerate(range(3, 21, 2)))
    return rect(1, y, 21, 6, TEAL) + cut(ticks)


def gear(x, y, r):
    points = []
    for i in range(8):
        for degrees, radius in ((-13, r - 2.5), (-9, r), (9, r), (13, r - 2.5)):
            a = i * pi / 4 + radians(degrees)
            points.append((x + radius * cos(a), y + radius * sin(a)))
    return poly(points, GRAY) + dot(x, y, r * .38, DARK)


def eye_off():
    return (shape("M.5 9 Q10 -1 19.5 9 Q10 19 .5 9 Z", GRAY) + dot(10, 9, 3.5, DARK) + dot(10, 9, 1.5, GRAY)
            + poly([(3, .5), (5, .5), (17, 17.5), (15, 17.5)], GRAY))


def icon_grid():
    return "".join(rect(1 + 8 * i, 1 + 8 * j, 6, 6, TEAL if (i, j) == (1, 1) else GRAY)
                   for i in range(3) for j in range(3))


ICONS = {
    "Grab": typed(move_cross()),
    "Rotate": typed(turn_arrow()),
    "Scale": typed(scale_box()),
    "MoveBar": move_cross() + two_points(),
    "RotateBar": turn_arrow() + two_points(12, 13.5),
    "ScaleBar": scale_box() + two_points(),
    "UniversalConverter": converted(checker_ball(10, 10, 9, 3.6)),
    "MapConverter": converted(picture()),
    "LightConverter": converted(bulb()),
    "UsdMaterialX": converted(cube()),
    "DimensionLinear": rect(1, 3, 2, 18, GRAY) + rect(21, 3, 2, 18, GRAY) + dimension(4, 20, 12),
    "CreateBox": wire_box(),
    "CreateCylinder": lines("M4 5 V19 A8 3.5 0 0 0 20 19 V5 M4 5 A8 3.5 0 0 0 20 5 A8 3.5 0 0 0 4 5 Z", TEAL),
    "CreatePolyline": lines("M3 3 L21 21", TEAL) + rect(1, 1, 4, 4, TEAL) + rect(19, 19, 4, 4, TEAL),
    "DimensionBaseline": ('<g transform="rotate(-90 12 12)">'
                          + rect(1, 1, 2, 22, GRAY) + rect(14, 1, 2, 10, GRAY) + rect(21, 1, 2, 22, GRAY)
                          + dimension(4, 13, 6, 3.5, 3.5) + dimension(4, 20, 17, 3.5, 3.5) + "</g>"),
    "DimensionAngle": (rect(1, 21, 22, 2, GRAY) + poly([(1, 20), (11, .5), (13.2, .5), (3.2, 20)], GRAY)
                       + angle_dimension(2, 20, 15.5, 2, 57)),
    "DimensionRadius": (ring(12, 12, 11, 11, 2, GRAY) + dot(12, 12, 2, TEAL)
                        + '<g transform="translate(12 12) rotate(-45)">'
                        + poly([(1, -1), (4, -1), (4, -3.5), (9, 0), (4, 3.5), (4, 1), (1, 1)], TEAL) + "</g>"),
    "MeasureBBox": placed(bounding_box(), 3, 0, .74) + ruler(17.5),
    "OverlaySettings": (poly([(2, 23), (8, 14), (11, 14), (4, 23)], GRAY) + dot(3.5, 21, 2.5, GRAY)
                        + rect(4, 1, 19, 15, TEAL)
                        + '<path d="M8.5 14 L12.3 3 h2.4 L18.5 14 h-2.3 l-.8 -2.6 h-3.8 l-.8 2.6 Z M12.2 9.5 h2.6 l-1.3 -4 Z"'
                        + f' fill="{DARK}" fill-rule="evenodd"/>'),
    "MaxSettings": gear(10, 10, 9.5) + poly([(11, 17), (13, 15), (16, 18), (21.5, 12.5), (23.5, 14.5), (16, 22)], TEAL),
    "IconBrowser": icon_grid(),
    "SmartHideUnselected": eye_off() + rect(14, 14, 9, 9, TEAL),
    "TimelineStartZero": ring(12, 12, 7, 8.5, 3.5, TEAL),
}


def main():
    OUT.mkdir(exist_ok=True)
    for name, body in ICONS.items():
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">{body}</svg>\n'
        (OUT / f"{name}.svg").write_text(svg, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
