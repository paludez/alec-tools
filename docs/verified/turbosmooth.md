# TurboSmooth

- One iteration is plain Catmull-Clark (checked to 1e-4 cm on a jittered box, plane, cylinder with 7-gon caps, and an L of quads + a triangle, 2026-12-11):
  face point = average of the face's corners (n-gons and triangles too); interior edge point = (2 ends + 2 face points) / 4;
  interior vertex of valence n = (Q + 2R + (n - 3) v) / n, Q = average of its face points, R = average of its edge midpoints.
- Open borders: border edge point = midpoint; a border vertex in one face only (a plane's corner) stays where it is; any other
  border vertex = (prev + 6 v + next) / 8 along the border.
- Properties: `iterations`, `useRenderIterations`, `renderIterations`, `isolineDisplay`, `explicitNormals`, `smoothResult`, `sepByMats`,
  `sepBySmGroups`, `update`; no smoothness value (that is MeshSmooth). The defaults above (sepBy* false) give the rules.
- Poly timings (Max 2027): reading 25k faces with `polyop.getFaceVerts` in a loop 78 ms, `getFaceMatID` + `getFaceSmoothGroup` 125 ms;
  `polyop.setVert node #{1..n} positions` for 6400 verts 3 ms; building 6241 quads with `polyop.createPolygon` 822 ms (too slow for a preview).
  `polyop.createVert` takes one point, not an array.
