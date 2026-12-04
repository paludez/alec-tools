# Splines

- `Rectangle` (`width` along X, `length` along Y, `cornerRadius`, `steps`) and `Circle` (`radius`, `steps`) made by a script are pivoted at their center, with `steps` 6 and not renderable; setting `pivot` keeps the class (2026-11-29).
- `cornerRadius` is not limited: more than half the shorter side crosses the outline over itself and grows it (radius 15 on 40 x 20 is 26.5 high); a negative one draws as 0. `steps` takes -1 and 150. A negative or zero `width` / `radius` gives a degenerate shape.
- `numKnots` on a `Rectangle` raises "Spline operation on non-spline"; read a copy after `convertToSplineShape`.
- `getKnotPoint` / `getInVec` / `getOutVec` on a SplineShape node inside `in coordsys world` give world points (a node moved 5 up gave z 5). `addKnot s 1 #corner #line p` makes the segment from that knot a `#line` segment (`getSegmentType`), straight up to a `#smooth` knot after it (2026-11-30, `tests/createCylinder_test.ms`).
