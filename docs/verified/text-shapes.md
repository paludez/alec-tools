# Text shapes

Checked 2026-11-30.

- `text` (`classOf` is `text`): `text`, `font`, `size` (default 100), `kerning`, `leading`, `italic`, `underline`, `alignment`, `steps` (default 6). It has no width scale (scale the verts along X).
- Made by a script it lies in world XY, `pos` on the baseline of the first line, the line centered on it in X. `size` is the line height, not the cap height (Arial: "H" is 0.641 of it).
- A line break is CR (`bit.intAsChar 13`), also in CRLF; LF alone draws a box. Lines are `size + leading` apart. `alignment`: 1 left (default), 2 center, 3 right.
- An unknown font leaves `font` reading what it was; "Arial Narrow" and "Bahnschrift" (a variable font), both installed, also read back "Arial" and draw Arial. "Arial Bold", "Arial Italic", "Calibri Bold", "Segoe UI Semibold" work as names. Compare `font` after setting it.
- `convertToPoly` of a text gives filled faces facing +Z, one face per glyph outline, holes included (checked against the even-odd area of the splines: digits, punctuation, Ø ⌀ ° ± ² and letters in Arial, Arial Bold, Calibri, Verdana, Tahoma, Times New Roman, Consolas, Segoe UI). Such a face keeps its holes when copied with `polyop.createPolygon` from `polyop.getFaceVerts` or with `polyop.attach`.

### TextPlus

- `TextPlus` is a GeometryClass: `size` (as `text`), `hscale` / `vscale` (percent), `tracking` (kerning), `leading`, `extrudeamount`, `capType`. `alignment`: 0 left, 1 center (default), 2 right. LF breaks a line (CR alone does not).
- `SetPlaintextString` keeps the current font; `SetFont` before or after it does not change that text. Set the font with `SetCharacter i code font 1 0` per character (1-based) or by editing the font name in `GetRTFString` and `SetRTFString`. `SetFont` after `ResetString()` and before `AppendString` appends with style 4, a wider (bold) text. Arial Narrow and Bahnschrift work this way.
- Made by a script: `size` 25, `alignment` 1; the first line's baseline is at y 0, centered on x 0, the next lines go down by `size + leading` (2026-11-30).
- `SetPlaintextString` takes the font of the last `SetCharacter` call (also of an earlier TextPlus), so set the font of every character after it. `SetCharacter` on the LF of a text raised nothing. `GetRTFString` and `GetPlaintextString` want one argument.
- Flat (`extrudeamount` 0) it is a closed shell 0.001 thick: `convertToPoly` gives one polygon per glyph on top (holes included), one at the bottom, and side quads. Deleting all but the faces facing +Z leaves the flat letters at z 0.001. With `extrudeamount` it is a closed solid. `capType` 3 removes both caps.
- Top face areas matched the `text` shape within 3 % (same characters as above) in Arial, Arial Narrow, Calibri, Verdana, Tahoma, Times New Roman, Consolas, Segoe UI. Bahnschrift gives no cap for some glyphs (3, c, G, M, ²).
- Fewer triangles than `text` in Arial ("HHHH": 176 with both caps, 1152 for `text`); create + `convertToPoly` of a 15 character string ~17 ms, `text` ~10 ms.
