# Lights

- `Arnold_Light`: `useColor`, `usePreset`, `useKelvin`, `useTexmap` are independent booleans for a script (setting one does not clear the others), and it has no `excludeList`. A new one made by a script starts with the values of the last one made in the session (`useKelvin` and `color` were seen), not with its defaults. Deleting the target of one with `targeted` on deletes the light too.
- `VRayLight`: `sizeLength`/`sizeWidth` are full sizes, `size0`/`size1` half sizes on a Plane (`size0` is the radius on a Disc or Sphere). `multiplier` set before `normalizeColor` did not read back as set; set `normalizeColor` first. In Temperature mode its `color` reads as that temperature, at once after `color_temperature` changes (3200 K: 255 175.7 76.5, 6500 K: white).
- `VRayLight` mesh: setting `mesh_source` keeps the source node, even with `mesh_replaceOnPick` on. A node used as `mesh_source` cannot be linked to that light ("Cannot link: would create dependency loop").
- `targetSpot()` and `VRaySun()` made by a script have `target` undefined.
- A light's Shadows On checkbox is `node.baseObject.castShadows` (macro recorder); `node.castShadows` is the Object Properties flag of the node.
- Arnold GPU vs V-Ray GPU renders (exposure control off): with Normalize off, a Quad, Disc or Point of gain G and a VRayLight in Default units with multiplier G match within a few percent, no factor of 2. Normalize on a Quad divides by its area in square scene units (cm) and matches. An Arnold Point or Spot with radius 0 and Normalize off renders nothing.
- Arnold's spot `aspect_ratio` 0.5 comes out wide along world X where Max's `aspect` 0.5 comes out tall along Y. An Arnold cylinder's axis lies along its local Y, not Z (seen by the user in the viewport against a Cylinder).
