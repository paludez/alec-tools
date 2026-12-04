# Building a poly

- An empty Editable Poly: `convertToPoly (mesh vertices:#() faces:#())` (`Editable_Poly()` is "Not creatable"). `polyop.createVert` / `createPolygon` inside `in coordsys local` work in the node's own space; a polygon counterclockwise seen from +Z faces +Z; a concave one is fine. 600 quads take ~35 ms.
- `polyop.deleteVerts node #{1..n}` empties a poly and keeps its custom attribute (with n = 0 the range raises "vertex index out of range"). `node.mesh = m` raises "Mesh operation on non-mesh" on an Editable Poly.
- `polyop.attach target source` deletes the source node and keeps its triangulation (world space).
- With a Shell modifier the node is an `Editable_mesh` (`polyop` fails on it); `convertToPoly` collapses it to a closed Editable Poly, `collapseStack` to an Editable Mesh. Both keep the custom attribute. `polyop.extrudeFaces` leaves the back open.
- One `undo on` block holding an attribute change, a rebuild, Shell and `convertToPoly` is undone and redone whole by `max undo` / `max redo`.
