-- Dimension build: a dimension is one Editable Poly rebuilt from its custom attribute (never edited by hand).
-- Its transform is the plane, Z the normal; its points are plane-local. Linear: origin P1, X along the dimension. Angle: origin
-- the vertex, X along side 1. Radius and diameter: origin the center. Baseline (ordinate: level marks, baseline: stacked lines):
-- origin the 0 point, X along the measure, every further point measured from it.
-- Styles live as JSON in the attribute of one frozen Point helper ("Dimension Settings"), found by its attribute; a merge that brings
-- another one combines them (lib/dimensionMerge.ms).
-- A dimension keeps the style it was last built with (resolved), so it still rebuilds when the style or the helper is gone.
-- Everything goes on the "Dimensions" layer; the material is a shared emissive OpenPBR per color.

global AlecDimension_def = attributes "AlecDimension" version:1 attribID:#(0x5a1e7d01, 0x2c4b9e33)
(
	parameters main
	(
		dimKind type:#string default:"linear"        -- linear, angle, radius, diameter, ordinate, baseline
		styleName type:#string default:"Standard"
		pts type:#point3Tab tabSizeVariable:true     -- linear: P1, P2; angle: vertex, side 1, side 2; radius: center, leader point;
		                                             --   ordinate, baseline: the 0 point, then the measured points
		offset type:#float default:0.0               -- linear: Y of the dimension line; angle: arc radius; radius: center to text;
		                                             --   ordinate: Y of the base line; baseline: Y of the first line
		direction type:#integer default:1            -- linear: 1 aligned, 2 X, 3 Y (the plane's axes); angle: which of the 4
		overrides type:#string default:"{}"          -- JSON of the style values this dimension overrides
		overridesOn type:#stringTab tabSizeVariable:true  -- unused, kept so files made before them still load (also the 3 below)
		lineMult type:#float default:1.0
		endMult type:#float default:1.0
		textMult type:#float default:1.0
		textOverride type:#string default:""         -- "" = the value; "<>" in it = the value
		prefix type:#string default:""
		suffix type:#string default:""
		textRotate type:#float default:0.0           -- degrees, in the plane about the text's center
		textFlip type:#boolean default:false         -- read from the other side of the line
		textTilt type:#float default:0.0             -- degrees, about the dimension line
		resolved type:#string default:""             -- JSON of the style of the last build
	)
)

global AlecDimension_settingsDef = attributes "AlecDimensionSettings" version:1 attribID:#(0x5a1e7d02, 0x2c4b9e34)
(
	parameters main (alecDimStyles type:#string default:"{}")  -- JSON: style name -> values
)

global AlecDimension_layer = "Dimensions"
global AlecDimension_endTypes = #("arrow", "tick", "dot", "none")

-- JSON (objects of strings, numbers, booleans and objects)

global AlecDimension_jsonPairs, AlecDimension_jsonReadValue  -- called before they are defined (nested objects)

fn AlecDimension_jsonString s =
(
	local r = "\""
	for i = 1 to s.count do r += case s[i] of
	(
		"\"": "\\\""
		"\\": "\\\\"
		"\n": "\\n"
		default: s[i]
	)
	r + "\""
)

fn AlecDimension_toJson v = case classOf v of
(
	Dictionary: "{" + (AlecDimension_jsonPairs v) + "}"
	String: AlecDimension_jsonString v
	BooleanClass: if v then "true" else "false"
	default: (v as float) as string  -- a number from Python is a double, written "1.0d0"
)

-- the "key": value pairs of a dictionary, keys sorted, comma separated
fn AlecDimension_jsonPairs d =
(
	local keys = sort (for k in d.keys collect k)
	local r = ""
	for k in keys do r += (if r == "" then "" else ", ") + (AlecDimension_jsonString k) + ": " + (AlecDimension_toJson d[k])
	r
)

struct AlecDimension_JsonReader (s, i = 1)

fn AlecDimension_jsonSkip r = while r.i <= r.s.count and findString " \t\r\n" r.s[r.i] != undefined do r.i += 1

fn AlecDimension_jsonReadString r =
(
	local out = ""
	r.i += 1
	while r.s[r.i] != "\"" do
	(
		local c = r.s[r.i]
		if c == "\\" do (r.i += 1; c = if r.s[r.i] == "n" then "\n" else r.s[r.i])
		out += c
		r.i += 1
	)
	r.i += 1
	out
)

fn AlecDimension_jsonReadObject r =
(
	local d = Dictionary #string
	r.i += 1
	AlecDimension_jsonSkip r
	while r.s[r.i] != "}" do
	(
		local k = AlecDimension_jsonReadString r
		AlecDimension_jsonSkip r
		r.i += 1  -- the colon
		d[k] = AlecDimension_jsonReadValue r
		AlecDimension_jsonSkip r
		if r.s[r.i] == "," do (r.i += 1; AlecDimension_jsonSkip r)
	)
	r.i += 1
	d
)

fn AlecDimension_jsonReadValue r =
(
	AlecDimension_jsonSkip r
	local c = r.s[r.i]
	if c == "{" then AlecDimension_jsonReadObject r
	else if c == "\"" then AlecDimension_jsonReadString r
	else if c == "t" then (r.i += 4; true)
	else if c == "f" then (r.i += 5; false)
	else
	(
		local start = r.i
		while r.i <= r.s.count and findString "+-.eE0123456789" r.s[r.i] != undefined do r.i += 1
		(substring r.s start (r.i - start)) as float
	)
)

-- the dictionary in a JSON text; an empty one for ""
fn AlecDimension_fromJson s = if s == "" then Dictionary #string else AlecDimension_jsonReadValue (AlecDimension_JsonReader s:s)

-- styles

-- the built-in "Standard" style, sized for 30-60 cm objects; lengths in system units (cm), the text height is TextPlus size (line height)
fn AlecDimension_standard =
(
	local d = Dictionary #string
	d["extOffset"] = 0.5        -- DIMEXO: gap from the measured point to the extension line
	d["extBeyond"] = 1.0        -- DIMEXE: extension line past the dimension line
	d["hideExt1"] = false
	d["hideExt2"] = false
	d["lineBeyond"] = 0.0       -- DIMDLE: dimension line past the extension lines (ticks only)
	d["endType"] = "tick"       -- arrow, tick, dot, none
	d["endSize"] = 1.2          -- DIMASZ
	d["textGap"] = 0.6          -- DIMGAP
	d["textPos"] = "above"      -- above, below, centered (the line is broken around the text)
	d["font"] = "Arial"
	d["textHeight"] = 2.0
	d["widthScale"] = 100.0     -- percent
	d["kerning"] = 0.0
	d["lineThick"] = 0.08
	d["endThick"] = 0.25
	d["scale"] = 1.0            -- global multiplier
	d["depth"] = 0.0            -- 0 = flat
	d["lift"] = 0.05            -- raised off its plane, so it does not z-fight with the surface it lies on
	d["units"] = "max"          -- max (Max's display units), mm, cm, m
	d["unitSuffix"] = true      -- the unit after a length
	d["unitGap"] = 0.4          -- from the number to the unit, between their outlines
	d["decimals"] = 1.0
	d["angleDecimals"] = 1.0
	d["prefixR"] = "R"
	d["prefixD"] = bit.intAsChar 216  -- Ø
	d["color"] = "#FFFFFF"
	d
)

-- a with the values of b on top (a new dictionary)
fn AlecDimension_merge a b =
(
	local d = Dictionary #string
	for k in a.keys do d[k] = a[k]
	for k in b.keys do d[k] = b[k]
	d
)

-- the styles a new scene starts with (Dimension - Styles, Save as default); a test points it elsewhere
global AlecDimension_defaultsFile
if AlecDimension_defaultsFile == undefined do AlecDimension_defaultsFile = getDir #userScripts + "/AlecTools.dimstyles.json"

-- the styles of the defaults file, Standard among them (the built-in one when the file has none)
fn AlecDimension_defaultStyles =
(
	local styles = Dictionary #string
	if doesFileExist AlecDimension_defaultsFile do
	(
		local saved = AlecDimension_fromJson ((dotNetClass "System.IO.File").ReadAllText AlecDimension_defaultsFile)
		for k in saved.keys where classOf saved[k] == Dictionary do styles[k] = saved[k]
	)
	if not hasDictValue styles "Standard" do styles["Standard"] = AlecDimension_standard()
	styles
)

fn AlecDimension_settingsHelpers = for h in helpers where isProperty h #alecDimStyles collect h

-- one settings helper: the styles of the others go into the kept one (its own win on a name both have), the others are deleted.
-- merged: helpers that came in by a merge; a helper that was in the scene before is kept first
fn AlecDimension_combineHelpers merged =
(
	local all = AlecDimension_settingsHelpers()
	if all.count > 1 do
	(
		local own = for h in all where findItem merged h == 0 collect h
		local kept = if own.count > 0 then own[1] else all[1]
		local styles = AlecDimension_fromJson kept.alecDimStyles
		for h in all where h != kept do
		(
			local more = AlecDimension_fromJson h.alecDimStyles
			for k in more.keys where not hasDictValue styles k do styles[k] = more[k]
		)
		kept.alecDimStyles = AlecDimension_toJson styles
		delete (for h in all where h != kept collect h)
	)
)

-- the Point helper that holds the styles; made (with the default styles) when there is none and make is true
fn AlecDimension_settingsNode make:true =
(
	local found = AlecDimension_settingsHelpers()
	if found.count > 1 do
	(
		AlecDimension_combineHelpers #()
		found = AlecDimension_settingsHelpers()
	)
	if found.count > 0 then found[1]
	else if make do
	(
		local h = Point name:"Dimension Settings" size:10 box:true cross:false
		custAttributes.add h AlecDimension_settingsDef
		h.alecDimStyles = AlecDimension_toJson (AlecDimension_defaultStyles())
		h.renderable = false
		(AlecTools_layerNamed AlecDimension_layer).addNode h
		h.isFrozen = true
		h
	)
)

-- the named styles of the scene (the default ones while it has no helper)
fn AlecDimension_styles =
(
	local h = AlecDimension_settingsNode make:false
	if h == undefined then AlecDimension_defaultStyles() else AlecDimension_fromJson h.alecDimStyles
)

-- the names of the scene's styles, sorted; Standard is always one of them
fn AlecDimension_styleNames =
(
	local names = for k in (AlecDimension_styles()).keys collect k
	if findItem names "Standard" == 0 do append names "Standard"
	sort names
)

-- the base style of a dimension: its style in the helper, else the one of its last build, else Standard; on top of Standard
fn AlecDimension_baseStyle ca =
(
	local styles = AlecDimension_styles()
	local found = if hasDictValue styles ca.styleName then styles[ca.styleName] else AlecDimension_fromJson ca.resolved
	AlecDimension_merge (AlecDimension_standard()) found
)

-- the sizes used by a build: style value x scale
struct AlecDimension_Lengths (exo, exe, dle, lineT, endSize, endT, height, gap, unitGap, depth)

fn AlecDimension_sizes st =
(
	local g = st["scale"]
	AlecDimension_Lengths exo:(st["extOffset"] * g) exe:(st["extBeyond"] * g) dle:(st["lineBeyond"] * g) lineT:(st["lineThick"] * g) \
		endSize:(st["endSize"] * g) endT:(st["endThick"] * g) height:(st["textHeight"] * g) gap:(st["textGap"] * g) unitGap:(st["unitGap"] * g) depth:(st["depth"] * g)
)

-- text

-- an angle in degrees with the style's decimals
fn AlecDimension_formatAngle a st = formattedPrint a format:("." + ((st["angleDecimals"] as integer) as string) + "f") + bit.intAsChar 176

-- the unit of a style's lengths: its own, or Max's display unit for "max" (cm when Max does not show metric units)
fn AlecDimension_unitName st =
(
	if st["units"] != "max" then st["units"]
	else if units.DisplayType != #metric then "cm"
	else case units.MetricType of
	(
		#millimeters: "mm"
		#meters: "m"
		#kilometers: "km"
		default: "cm"
	)
)

global AlecDimension_unitMark = bit.intAsChar 0xE000  -- stands for the unit gap in a text (a private use character)

-- a length (system units) in the style's unit and decimals, the unit mark and the unit after it when the style says so
fn AlecDimension_formatLength len st =
(
	local u = AlecDimension_unitName st
	local v = len / (units.decodeValue ("1" + u))
	formattedPrint v format:("." + ((st["decimals"] as integer) as string) + "f") + (if st["unitSuffix"] then AlecDimension_unitMark + u else "")
)

-- the text shown: the override with "<>" as the value (or the value), between prefix and suffix
fn AlecDimension_text ca value =
(
	local body = if trimLeft ca.textOverride == "" then value else substituteString ca.textOverride "<>" value
	ca.prefix + body + ca.suffix
)

-- the upright axes #(x, y, z) of a plane of the unit normal n: world Z up for a plane that is not flat, world X / Y for a flat one
fn AlecDimension_planeAxes n =
(
	local x = if abs n.z > 0.999 then normalize ([1, 0, 0] - n * n.x) else normalize (cross [0, 0, 1] n)
	#(x, cross n x, n)
)

-- +1 when the plane's X reads left to right (or bottom to top) from the plane's upright side, else -1
fn AlecDimension_readSign tm =
(
	local axes = AlecDimension_planeAxes (normalize tm.row3)
	local x = normalize tm.row1
	local a = dot x axes[1]
	if a > 0.001 then 1 else if a < -0.001 then -1 else if dot x axes[2] > 0 then 1 else -1
)

-- the faces of a poly that do not face +Z
fn AlecDimension_facesNotUp p = (for f = 1 to polyop.getNumFaces p where (polyop.getFaceNormal p f).z < 0.5 collect f) as bitArray

-- a flat (or extruded) Editable Poly of the text, in its own space (TextPlus: baseline of the first line at y 0, centered on x)
fn AlecDimension_textPiece s st sz =
(
	local t = TextPlus size:sz.height alignment:1 hscale:st["widthScale"] tracking:st["kerning"] extrudeamount:sz.depth
	t.SetPlaintextString s
	for i = 1 to s.count do t.SetCharacter i (bit.charAsInt s[i]) st["font"] 1 0
	convertToPoly t
	if sz.depth <= 0 do polyop.deleteFaces t (AlecDimension_facesNotUp t)
	t
)

-- the nodes attached to the first one, which is given back
fn AlecDimension_attachAll nodes =
(
	for i = 2 to nodes.count do polyop.attach nodes[1] nodes[i]
	nodes[1]
)

-- one line of text, the unit gap where its unit marks are
fn AlecDimension_textLine s st sz =
(
	local pieces = for p in filterString s AlecDimension_unitMark where trimLeft p != "" collect AlecDimension_textPiece p st sz
	for i = 2 to pieces.count do
	(
		local right = (nodeGetBoundingBox pieces[i - 1] (matrix3 1))[2].x
		local left = (nodeGetBoundingBox pieces[i] (matrix3 1))[1].x
		pieces[i].pos = [right + sz.unitGap - left, 0, 0]
	)
	AlecDimension_attachAll pieces
)

-- the text, as AlecDimension_textPiece; with a unit mark each line is made apart, centered under the first one
fn AlecDimension_textNode s st sz =
(
	if findString s AlecDimension_unitMark == undefined then AlecDimension_textPiece s st sz
	else
	(
		local rows = filterString s "
" splitEmptyTokens:true
		local made = #()
		local mid = undefined
		for i = 1 to rows.count where trimLeft rows[i] != "" do
		(
			local n = AlecDimension_textLine rows[i] st sz
			local b = nodeGetBoundingBox n (matrix3 1)
			local c = (b[1].x + b[2].x) / 2
			if mid == undefined do mid = c
			n.pos = [mid - c, (1 - i) * sz.height, 0]
			append made n
		)
		AlecDimension_attachAll made
	)
)

-- where the text goes, dimension-local: the matrix from the text's own space. cx, lineY: the middle of the dimension line;
-- b: the text's bounds in its own space
fn AlecDimension_textFrame tm ca st sz cx lineY b =
(
	local sgn = AlecDimension_readSign tm
	if ca.textFlip do sgn = -sgn
	local centered = st["textPos"] == "centered"
	local below = st["textPos"] == "below"
	local w = b[2] - b[1]
	-- the text's own y 0: its middle, its top (below the line) or its bottom (above it)
	local base = if centered then (b[1].y + b[2].y) / 2 else if below then b[2].y else b[1].y
	local shift = transMatrix (-[(b[1].x + b[2].x) / 2, base, 0])
	local away = sz.lineT / 2 + sz.gap
	local lineLocal = if centered then 0 else if below then away else -away  -- the line's y in the text frame
	local center = [0, (if centered then 0 else if below then -w.y / 2 else w.y / 2), 0]
	local spin = (transMatrix (-center)) * (rotateZMatrix ca.textRotate) * (transMatrix center)
	local tilt = (transMatrix [0, -lineLocal, 0]) * (rotateXMatrix ca.textTilt) * (transMatrix [0, lineLocal, 0])
	local place = matrix3 [sgn, 0, 0] [0, sgn, 0] [0, 0, 1] [cx, lineY - sgn * lineLocal, 0]
	shift * spin * tilt * place
)

-- geometry (dimension-local, flat on Z 0, faces toward +Z)

fn AlecDimension_addPoly node points =
(
	if (cross (points[2] - points[1]) (points[3] - points[1])).z < 0 do points = for i = points.count to 1 by -1 collect points[i]
	local ids = in coordsys local (for p in points collect polyop.createVert node p)
	polyop.createPolygon node ids
)

-- a strip of width w along a -> b
fn AlecDimension_addStrip node a b w =
(
	if distance a b > AlecTools_tiny do
	(
		local side = (normalize (cross [0, 0, 1] (b - a))) * (w / 2)
		AlecDimension_addPoly node #(a - side, b - side, b + side, a + side)
	)
)

fn AlecDimension_circlePoints c r = for i = 0 to 15 collect c + r * [cos (i * 22.5), sin (i * 22.5), 0]

-- an end at p; dir is the way an arrow points
fn AlecDimension_addEnd node kind p dir sz =
(
	case kind of
	(
		"arrow":
		(
			local back = p - dir * sz.endSize
			local side = (cross [0, 0, 1] dir) * (sz.endSize / 6)
			AlecDimension_addPoly node #(p, back + side, back - side)
		)
		"tick":
		(
			local d = (normalize (dir + cross [0, 0, 1] dir)) * (sz.endSize / 2)  -- 45 degrees to the line
			AlecDimension_addStrip node (p - d) (p + d) sz.endT
		)
		"dot": AlecDimension_addPoly node (AlecDimension_circlePoints p (sz.endSize / 4))
	)
)

-- the linear dimension: extension lines, dimension line, ends; gives the text's frame and node
fn AlecDimension_buildLinear node ca st sz =
(
	local p1 = ca.pts[1]
	local p2 = ca.pts[2]
	local y = ca.offset
	local hide = #(st["hideExt1"], st["hideExt2"])
	for k = 1 to 2 where not hide[k] do
	(
		local p = ca.pts[k]
		local side = if y >= p.y then 1 else -1
		if abs (y - p.y) > sz.exo do AlecDimension_addStrip node [p.x, p.y + side * sz.exo, 0] [p.x, y + side * sz.exe, 0] sz.lineT
	)
	local xa = amin p1.x p2.x
	local xb = amax p1.x p2.x
	local kind = st["endType"]
	local outside = kind == "arrow" and xb - xa < 2.5 * sz.endSize
	local beyond = if kind == "tick" then sz.dle else if outside then 2 * sz.endSize else 0
	local t = AlecDimension_textNode (AlecDimension_text ca (AlecDimension_formatLength (xb - xa) st)) st sz
	local b = nodeGetBoundingBox t (matrix3 1)
	local cx = (xa + xb) / 2
	local x0 = xa - beyond
	local x1 = xb + beyond
	if st["textPos"] == "centered" then
	(
		local half = (b[2].x - b[1].x) / 2 + sz.gap
		AlecDimension_addStrip node [x0, y, 0] [amax x0 (cx - half), y, 0] sz.lineT
		AlecDimension_addStrip node [amin x1 (cx + half), y, 0] [x1, y, 0] sz.lineT
	)
	else AlecDimension_addStrip node [x0, y, 0] [x1, y, 0] sz.lineT
	local inward = if outside then 1 else -1  -- the way the arrow at xa points
	AlecDimension_addEnd node kind [xa, y, 0] [inward, 0, 0] sz
	AlecDimension_addEnd node kind [xb, y, 0] [-inward, 0, 0] sz
	#(t, AlecDimension_textFrame node.transform ca st sz cx y b)
)

-- the text on a line through p (local) along the unit vector along, at lineY off it: #(text node, its dimension-local matrix)
fn AlecDimension_textOn node ca st sz text p along lineY:0.0 =
(
	local b = nodeGetBoundingBox text (matrix3 1)
	local line = matrix3 along (cross [0, 0, 1] along) [0, 0, 1] p
	#(text, (AlecDimension_textFrame (line * node.transform) ca st sz 0 lineY b) * line)
)

fn AlecDimension_textWidth text =
(
	local b = nodeGetBoundingBox text (matrix3 1)
	b[2].x - b[1].x
)

-- angle

fn AlecDimension_dirAt a = [cos a, sin a, 0]

-- which of the 4 angles of the sides u, v holds p: 1 inside, 2 outside (reflex; p opposite the inside), 3 beside it with side 1
-- extended backwards, 4 with side 2 extended
fn AlecDimension_sector u v p =
(
	local det = u.x * v.y - u.y * v.x
	local a = (p.x * v.y - p.y * v.x) / det
	local b = (u.x * p.y - u.y * p.x) / det
	if a >= 0 then (if b >= 0 then 1 else 4) else (if b >= 0 then 3 else 2)
)

-- the arc of angle which between the sides u, v, counterclockwise: #(start angle, sweep, start end, last end), an end being
-- #(direction, side 1 or 2, true when it is the side itself and not its backward extension)
fn AlecDimension_angleArc u v which =
(
	local a = #((normalize u), 1, true)
	local b = #((normalize v), 2, true)
	if which == 3 do a = #(-a[1], 1, false)
	if which == 4 do b = #(-b[1], 2, false)
	if (cross a[1] b[1]).z < 0 do swap a b
	local sweep = AlecTools_angleBetween a[1] b[1]
	if which == 2 do
	(
		swap a b
		sweep = 360 - sweep
	)
	#(atan2 a[1].y a[1].x, sweep, a, b)
)

-- linear, angle, radius or baseline: radius and diameter are one group, ordinate and baseline another
fn AlecDimension_group kind = case kind of
(
	"linear": #linear
	"angle": #angle
	"ordinate": #baseline
	"baseline": #baseline
	default: #radius
)

-- the direction (dimension-local) of the line the text of a dimension sits on: the dimension line, the arc's tangent at its middle
-- (its Y away from the vertex), the leader
fn AlecDimension_textAlong kind pts direction = case (AlecDimension_group kind) of
(
	#angle:
	(
		local arc = AlecDimension_angleArc pts[2] pts[3] direction
		local m = AlecDimension_dirAt (arc[1] + arc[2] / 2)
		[m.y, -m.x, 0]
	)
	#radius: normalize pts[2]
	default: [1, 0, 0]
)

-- a strip of width w along the arc of radius r from angle a0 to a1
fn AlecDimension_addArcStrip node r a0 a1 w =
(
	if a1 - a0 > 0.001 do
	(
		local n = amax 1 ((ceil ((a1 - a0) / 5.0)) as integer)
		for i = 1 to n do
		(
			local u = AlecDimension_dirAt (a0 + (a1 - a0) * (i - 1) / n)
			local v = AlecDimension_dirAt (a0 + (a1 - a0) * i / n)
			AlecDimension_addPoly node #(u * (r - w / 2), u * (r + w / 2), v * (r + w / 2), v * (r - w / 2))
		)
	)
)

-- the end of the arc at angle a; inward: +1 or -1, the way along the arc an arrow's tail goes from its tip
fn AlecDimension_addArcEnd node kind r a inward sz =
(
	local p = (AlecDimension_dirAt a) * r
	local along = (cross [0, 0, 1] (AlecDimension_dirAt a)) * -inward
	-- an arrow's tail lies on the arc
	if kind == "arrow" do along = normalize (p - (AlecDimension_dirAt (a + inward * (radToDeg (sz.endSize / r)))) * r)
	AlecDimension_addEnd node kind p along sz
)

-- the angle dimension: extension lines, arc, ends; gives the text's frame and node
fn AlecDimension_buildAngle node ca st sz =
(
	local r = ca.offset
	local arc = AlecDimension_angleArc ca.pts[2] ca.pts[3] ca.direction
	local a0 = arc[1]
	local a1 = arc[1] + arc[2]
	local hide = #(st["hideExt1"], st["hideExt2"])
	for e in #(arc[3], arc[4]) where not hide[e[2]] do
	(
		local reach = if e[3] then length ca.pts[e[2] + 1] else 0.0  -- the side itself reaches its point
		if r > reach + sz.exo do AlecDimension_addStrip node (e[1] * (reach + sz.exo)) (e[1] * (r + sz.exe)) sz.lineT
	)
	local t = AlecDimension_textNode (AlecDimension_text ca (AlecDimension_formatAngle arc[2] st)) st sz
	local w = AlecDimension_textWidth t
	local kind = st["endType"]
	local outside = kind == "arrow" and r * (degToRad arc[2]) < 2.5 * sz.endSize
	local beyond = radToDeg ((if kind == "tick" then sz.dle else if outside then 2 * sz.endSize else 0) / r)
	local mid = a0 + arc[2] / 2
	local along = AlecDimension_textAlong ca.dimKind ca.pts ca.direction
	local m = [-along.y, along.x, 0]
	local lineY = 0.0
	if st["textPos"] == "centered" then
	(
		local half = radToDeg ((w / 2 + sz.gap) / r)
		AlecDimension_addArcStrip node r (a0 - beyond) (mid - half) sz.lineT
		AlecDimension_addArcStrip node r (mid + half) (a1 + beyond) sz.lineT
	)
	else
	(
		AlecDimension_addArcStrip node r (a0 - beyond) (a1 + beyond) sz.lineT
		-- text on the vertex side of the arc moves in by how far the arc bends over its width
		local line = matrix3 along m [0, 0, 1] (m * r)
		local sgn = AlecDimension_readSign (line * node.transform)
		if ca.textFlip do sgn = -sgn
		if sgn < 0 do lineY = -(r - sqrt (amax 0.0 (r * r - (w / 2) * (w / 2))))
	)
	local inward = if outside then -1 else 1
	AlecDimension_addArcEnd node kind r a0 inward sz
	AlecDimension_addArcEnd node kind r a1 -inward sz
	AlecDimension_textOn node ca st sz t (m * r) along lineY:lineY
)

-- radius and diameter: the line from the center (or across), or a leader outside the circle, with the text at offset from the center
fn AlecDimension_buildRadius node ca st sz =
(
	local radius = length ca.pts[2]
	local d = AlecDimension_textAlong ca.dimKind ca.pts ca.direction
	local across = ca.dimKind == "diameter"
	local value = if across then st["prefixD"] + (AlecDimension_formatLength (2 * radius) st) 		else st["prefixR"] + (AlecDimension_formatLength radius st)
	local t = AlecDimension_textNode (AlecDimension_text ca value) st sz
	local w = AlecDimension_textWidth t
	local centered = st["textPos"] == "centered"
	local kind = st["endType"]
	local cx = ca.offset
	if cx > radius then
	(
		-- text above the line: the line goes on under it to its far end
		local far = if centered then cx else cx + w + 2 * sz.gap
		if kind == "arrow" do far = amax far (radius + 2 * sz.endSize)
		AlecDimension_addStrip node (d * radius) (d * far) sz.lineT
		AlecDimension_addEnd node kind (d * radius) -d sz
		cx += sz.gap + w / 2
	)
	else
	(
		local x0 = if across then -radius else 0.0
		if centered then
		(
			local half = w / 2 + sz.gap
			AlecDimension_addStrip node (d * x0) (d * (amax x0 (cx - half))) sz.lineT
			AlecDimension_addStrip node (d * (amin radius (cx + half))) (d * radius) sz.lineT
		)
		else AlecDimension_addStrip node (d * x0) (d * radius) sz.lineT
		AlecDimension_addEnd node kind (d * radius) d sz
		if across do AlecDimension_addEnd node kind (-d * radius) -d sz
	)
	AlecDimension_textOn node ca st sz t (d * cx) d
)

-- baseline

-- what one line of a stacked baseline reads from its dimension: the points from 0 to one point, its line, the text settings
struct AlecDimension_Piece (pts, offset, textOverride, prefix, suffix, textRotate, textFlip, textTilt)

-- a level mark: a triangle with its point at p (local), opening toward side (+1 / -1 in Y); filled for the 0 point
fn AlecDimension_addLevelMark node p side filled sz =
(
	local h = sz.endSize
	local a = [p.x - 0.6 * h, p.y + side * h, 0]
	local b = [p.x + 0.6 * h, p.y + side * h, 0]
	if filled then AlecDimension_addPoly node #(p, a, b)
	else for e in #(#(p, a), #(a, b), #(b, p)) do AlecDimension_addStrip node e[1] e[2] sz.lineT
)

-- a level's value: signed, the 0 point as plus-minus 0
fn AlecDimension_levelText x st =
	(if abs x < AlecTools_tiny then bit.intAsChar 177 else if x > 0 then "+" else "-") + AlecDimension_formatLength (abs x) st

-- the side of the points the lines are on: +1 or -1 in Y
fn AlecDimension_lineSide ca = if ca.offset >= ca.pts[1].y then 1 else -1

-- the space from a level mark's point to its text
fn AlecDimension_markReach sz = 0.6 * sz.endSize + sz.gap

-- one point of an ordinate: its extension line, its level mark (filled for 0) and its text; gives #(text node, matrix)
fn AlecDimension_ordinatePoint node ca st sz p filled =
(
	local y = ca.offset
	local side = AlecDimension_lineSide ca
	if abs (y - p.y) > sz.exo do AlecDimension_addStrip node [p.x, p.y + side * sz.exo, 0] [p.x, y, 0] sz.lineT
	AlecDimension_addLevelMark node [p.x, y, 0] side filled sz
	local t = AlecDimension_textNode (AlecDimension_text ca (AlecDimension_levelText p.x st)) st sz
	AlecDimension_textOn node ca st sz t [p.x + (AlecDimension_markReach sz) + (AlecDimension_textWidth t) / 2, y, 0] [1, 0, 0]
)

-- ordinate: one base line, a level mark and the signed distance from 0 at every point; gives #(text node, matrix) per point
fn AlecDimension_buildOrdinate node ca st sz =
(
	local xs = for p in ca.pts collect p.x
	local reach = AlecDimension_markReach sz
	AlecDimension_addStrip node [(amin xs) - reach, ca.offset, 0] [(amax xs) + reach, ca.offset, 0] sz.lineT
	for k = 1 to ca.pts.count collect AlecDimension_ordinatePoint node ca st sz ca.pts[k] (k == 1)
)

-- the space between the lines of a stacked baseline
fn AlecDimension_stackStep sz = sz.height + 2 * sz.gap + sz.exe

fn AlecDimension_byDistance a b = if abs a.x < abs b.x then -1 else if abs a.x > abs b.x then 1 else 0

-- line k of a stacked baseline in style st: a linear dimension from 0 to p, k - 1 steps out. Gives #(text node, matrix)
fn AlecDimension_stackLine node ca st sz p k =
(
	local piece = AlecDimension_Piece pts:#(ca.pts[1], p) offset:(ca.offset + (AlecDimension_lineSide ca) * (k - 1) * (AlecDimension_stackStep sz)) 		textOverride:ca.textOverride prefix:ca.prefix suffix:ca.suffix textRotate:ca.textRotate textFlip:ca.textFlip textTilt:ca.textTilt
	AlecDimension_buildLinear node piece st sz
)

-- stacked: a linear dimension from 0 to every point, the nearest on the first line, each further one a step out; the 0 point's
-- extension line ends in a level mark; gives #(text node, matrix) per point
fn AlecDimension_buildBaseline node ca st sz =
(
	local others = for i = 2 to ca.pts.count collect ca.pts[i]
	qsort others AlecDimension_byDistance
	local n = others.count
	local side = AlecDimension_lineSide ca
	AlecDimension_addLevelMark node [ca.pts[1].x, ca.offset + side * ((n - 1) * (AlecDimension_stackStep sz) + sz.exe), 0] side true sz
	-- only the last line draws the 0 point's extension line
	local hide = Dictionary #string
	hide["hideExt1"] = true
	local hidden = AlecDimension_merge st hide
	for k = 1 to n collect AlecDimension_stackLine node ca (if k == n then st else hidden) sz others[k] k
)

-- material

-- the viewport wire color of a style: a bright hue picked from its name, the same for every dimension of that style
fn AlecDimension_styleWireColor name =
(
	local h = 0
	for i = 1 to name.count do h = mod (h * 31 + bit.charAsInt name[i]) 9973
	local c = color 255 0 0
	c.hue = mod (h * 97) 256
	c.saturation = 200
	c.value = 230
	c
)

-- a swatch color (sRGB) in the rendering space (OCIO modes), 0-255
fn AlecDimension_renderColor c =
(
	if not (matchPattern (ColorPipelineMgr.mode as string) pattern:"OCIO*") then c
	else
	(
		local v = ColorPipelineMgr.ConvertColor [c.r / 255.0, c.g / 255.0, c.b / 255.0, 1] "sRGB" targetColorSpace:ColorPipelineMgr.RenderingColorSpace
		color (v.x * 255) (v.y * 255) (v.z * 255)
	)
)

-- the shared material of a color: OpenPBR, no base, no specular, emission of the color at luminance 1000 (set by the user)
fn AlecDimension_material hex =
(
	local nm = "Alec Dimension " + (toUpper (substring hex 2 6))
	local found = for m in sceneMaterials where m.name == nm and classOf m == OpenPBR_Material collect m
	if found.count > 0 then found[1]
	else
	(
		local m = OpenPBR_Material name:nm
		m.base_weight = 0
		m.base_color = white
		m.specular_weight = 0
		m.emission_weight = 1
		m.emission_luminance = 1000
		m.emission_color = AlecDimension_renderColor (AlecTools_hexColor hex)
		m
	)
)

-- build

-- the dimension attribute of a node (undefined when it is not a dimension)
fn AlecDimension_data node = if classOf node.baseObject == Editable_Poly then custAttributes.get node.baseObject AlecDimension_def

-- empties the dimension's poly and fills it again from its attribute; keeps the style used as resolved.
-- helper: false for a preview, which makes no settings helper; base: the style values to build with instead of its style's;
-- over: the overrides (JSON) to build with instead of its own
fn AlecDimension_build node helper:true base:undefined over:undefined =
(
	local ca = AlecDimension_data node
	if base == undefined do base = AlecDimension_baseStyle ca
	if over == undefined do over = ca.overrides
	local st = AlecDimension_merge base (AlecDimension_fromJson over)
	local sz = AlecDimension_sizes st
	local n = polyop.getNumVerts node
	if n > 0 do polyop.deleteVerts node #{1..n}
	local texts = case ca.dimKind of
	(
		"linear": #(AlecDimension_buildLinear node ca st sz)
		"angle": #(AlecDimension_buildAngle node ca st sz)
		"ordinate": AlecDimension_buildOrdinate node ca st sz
		"baseline": AlecDimension_buildBaseline node ca st sz
		default: #(AlecDimension_buildRadius node ca st sz)
	)
	if sz.depth > 0 do
	(
		addModifier node (Shell innerAmount:0 outerAmount:sz.depth)
		convertToPoly node
	)
	for t in texts do
	(
		t[1].transform = t[2] * node.transform
		polyop.attach node t[1]
	)
	if st["lift"] != 0 do polyop.moveVert node #all [0, 0, st["lift"]]
	ca.resolved = AlecDimension_toJson base
	if helper do AlecDimension_settingsNode()
	node.material = AlecDimension_material st["color"]
	node.wirecolor = AlecDimension_styleWireColor ca.styleName
	-- seen by the camera only: no shadows cast or received, not in reflections or refractions
	node.castShadows = false
	node.receiveShadows = false
	node.secondaryVisibility = false
	(AlecTools_layerNamed AlecDimension_layer).addNode node
	node
)

-- a new dimension of a kind on the plane frame (no scale), from its plane-local points
fn AlecDimension_create kind frame points offset:0.0 direction:1 styleName:"Standard" helper:true =
(
	local node = convertToPoly (mesh vertices:#() faces:#())
	node.name = uniqueName "Dimension"
	node.transform = frame
	custAttributes.add node.baseObject AlecDimension_def
	local ca = AlecDimension_data node
	ca.dimKind = kind
	ca.styleName = styleName
	ca.pts = points
	ca.offset = offset
	ca.direction = direction
	AlecDimension_build node helper:helper
)

-- style copy: the scene's styles copied for a caddy to change (Dimension - Styles; Save to style and New style from this of the edit
-- caddy). styles: name -> values (on top of Standard); origin: name -> its name in the scene ("" for a new one); before: the scene's
-- styles; shown: the dimensions built with the copy (unrecorded); nodes, names: dimensions given a style of the copy, their
-- overrides cleared
struct AlecDimension_StyleCopy (styles, origin, before, shown, nodes, names)

fn AlecDimension_dimensions = for n in objects where AlecDimension_data n != undefined collect n

fn AlecDimension_selectedDimensions = for n in selection where AlecDimension_data n != undefined collect n

-- the copy made again from the scene's styles, no dimension given a style
fn AlecDimension_styleCopyReset c =
(
	c.styles = Dictionary #string
	c.origin = Dictionary #string
	for k in c.before.keys do
	(
		c.styles[k] = AlecDimension_merge c.before[k] (Dictionary #string)
		c.origin[k] = k
	)
	c.nodes = #()
	c.names = #()
)

fn AlecDimension_styleCopyOpen =
(
	local scene = AlecDimension_styles()
	if not hasDictValue scene "Standard" do scene["Standard"] = AlecDimension_standard()
	local c = AlecDimension_StyleCopy before:(Dictionary #string) shown:#()
	for k in scene.keys do c.before[k] = AlecDimension_merge (AlecDimension_standard()) scene[k]
	AlecDimension_styleCopyReset c
	c
)

fn AlecDimension_styleCopyNames c = sort (for k in c.styles.keys collect k)

-- the scene name a style called name takes: its own when the scene had it and no style of the copy holds it now, else none
fn AlecDimension_styleCopyFreshOrigin c name =
(
	local taken = for k in c.origin.keys where c.origin[k] == name collect k
	if hasDictValue c.before name and taken.count == 0 then name else ""
)

-- a new style called name with the values given
fn AlecDimension_styleCopyAdd c name values =
(
	c.origin[name] = AlecDimension_styleCopyFreshOrigin c name
	c.styles[name] = AlecDimension_merge values (Dictionary #string)
)

fn AlecDimension_styleCopyRename c old new =
(
	c.styles[new] = c.styles[old]
	c.origin[new] = c.origin[old]
	removeDictValue c.styles old
	removeDictValue c.origin old
	for i = 1 to c.names.count where c.names[i] == old do c.names[i] = new
)

-- a style deleted: its dimensions go to Standard
fn AlecDimension_styleCopyDelete c name =
(
	removeDictValue c.styles name
	removeDictValue c.origin name
	for i = 1 to c.names.count where c.names[i] == name do c.names[i] = "Standard"
)

-- the style of the copy a scene dimension has: the one given to it, else its style or its new name, Standard when it was deleted;
-- undefined when its style is not one of the scene's
fn AlecDimension_styleCopyStyleFor c node =
(
	local i = findItem c.nodes node
	if i > 0 then c.names[i] else
	(
		local was = (AlecDimension_data node).styleName
		local found = for k in c.origin.keys where c.origin[k] == was collect k
		if found.count > 0 then found[1] else if hasDictValue c.before was then "Standard"
	)
)

-- the scene's dimensions of a style of the copy
fn AlecDimension_styleCopyUsers c name = for n in AlecDimension_dimensions() where AlecDimension_styleCopyStyleFor c n == name collect n

-- dimensions given a style of the copy, their overrides cleared
fn AlecDimension_styleCopyAssign c nodes name =
(
	for n in nodes do
	(
		local i = findItem c.nodes n
		if i == 0 then
		(
			append c.nodes n
			append c.names name
		)
		else c.names[i] = name
	)
)

-- the overrides (JSON) a dimension has under the copy
fn AlecDimension_styleCopyOverrides c node =
(
	if findItem c.nodes node > 0 then "{}" else (AlecDimension_data node).overrides
)

-- the dimensions of the copy's styles called names rebuilt with the copy, unrecorded; skip: left alone
fn AlecDimension_styleCopyPreview c names skip:#() =
(
	with undo off for n in AlecDimension_dimensions() where findItem skip n == 0 do
	(
		local name = AlecDimension_styleCopyStyleFor c n
		if name != undefined and findItem names name > 0 do
		(
			appendIfUnique c.shown n
			AlecDimension_build n helper:false base:c.styles[name] over:(AlecDimension_styleCopyOverrides c n)
		)
	)
	redrawViews()
)

-- the dimensions built with the copy back as the scene has them, unrecorded
fn AlecDimension_styleCopyRestore c =
(
	with undo off for n in c.shown where isValidNode n do AlecDimension_build n helper:false
	c.shown = #()
	redrawViews()
)

-- the copy into the helper, inside the caller's undo (restored first, so an undo brings back what was there before): a dimension
-- given a style, or whose style was renamed, deleted or changed, is rebuilt; skip: left alone
fn AlecDimension_styleCopyWrite c skip:#() =
(
	(AlecDimension_settingsNode()).alecDimStyles = AlecDimension_toJson c.styles
	for n in AlecDimension_dimensions() where findItem skip n == 0 do
	(
		local ca = AlecDimension_data n
		local was = ca.styleName
		local now = AlecDimension_styleCopyStyleFor c n
		local i = findItem c.nodes n
		if now != undefined and (i > 0 or now != was or AlecDimension_toJson c.styles[now] != AlecDimension_toJson c.before[was]) do
		(
			ca.styleName = now
			if i > 0 do ca.overrides = "{}"
			AlecDimension_build n
		)
	)
)
