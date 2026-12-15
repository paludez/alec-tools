-- Points given AutoCAD style, shared by the command-line tools (Polyline): typed input read and turned into a world point, the
-- mouse on the drawing plane, 2D / 2.5D / 3D, Ortho, Polar and a held direction (<a, L, a tool's own like Polyline's p).
--   Typed: 10 (that far toward the mouse), 10,15 absolute in the drawing plane, 10,15,5 absolute in the UCS, @10,15[,5] the same
--   from the last point, @10<45 relative polar (degrees from the plane's X, counterclockwise), 10<45 polar from the UCS origin,
--   <45 an angle lock.
-- The state of the one tool running lives in AlecTools_pt (one tool at a time); the tool sets it up with its name (for the
-- remembered settings), its command keys and words, and the functions it is called back with (see AlecTools_PointState).
-- The picks, the drawing and what the command line calls: typedPointOptions.ms.
-- Named to load after planeUcs.ms (lib/ucs) and settings.ms.

struct AlecTools_PointSettings (mode = #twoFiveD, ortho = false, polar = false, polarStep = 45, showWords = true)  -- kept for this scene

struct AlecTools_PointState
(
	name = "",               -- the tool's, for its remembered settings
	commands = #(),          -- command keys: #(letter, command)
	words = #(),             -- point options: #(word, command, short name, menu name, menu group); no word starts with a command key
	addFn = undefined,       -- fn p: the point taken; "" when taken, else why not
	commandFn = undefined,   -- fn cmd word: a command or word sent; "" when done, else why not (the tool's own, the rest to AlecTools_ptCommand)
	finishFn = undefined,    -- fn: Enter on an empty box, right click with nothing held
	cancelFn = undefined,    -- fn: Esc
	trackFn = undefined,     -- fn: the mouse's point (cursor) just found, for a tool's live preview; undefined for none
	parseFn = undefined,     -- fn t: a tool's own reading of typed text t (no command) as AlecTools_ptParse gives it, or undefined
	                         -- for the shared one (Transform Bar: an angle, a factor)
	overlayFn = undefined,   -- fn ov: a tool's own drawing added to the overlay (AlecTools_Overlay), or undefined
	options = AlecTools_PointSettings(),
	points = #(),            -- the points so far (world)
	cursor = undefined,      -- the mouse's point (world), or the typed one while it is shown
	typed = undefined,       -- the point the text being typed gives, shown in place of the mouse's until a send or a click
	snap = undefined,        -- the snap that gave it, for the mark
	mouse = undefined,       -- #(viewPoint, worldPoint, snapped) of the last move
	sub = undefined,         -- a pick: #face, #three (the UCS), #mid, #fraction, #bbox, #int, #filter, #pp, #ac, #av, #fc (the next
	                         -- point), #base (a base), #para, #ext (a line)
	factor = 0.5,            -- m, fr: where between the 2 clicks the point lands
	fractionAsked = false,   -- fr: the value is typed next
	intLines = #(),          -- i: the lines picked so far, #(a, b) world
	filter = "",             -- .x ...: the UCS coordinates the 1st click gives ("x", "xy" ...)
	subPoints = #(),         -- the pick's points clicked so far
	faceLines = #(),         -- F: the edges of the face under the mouse
	last = "",               -- the last input taken, for the history line
	hoverLine = undefined,   -- i, pa, x, pp: the edge or spline segment a click would take
	hoverPoint = undefined,  -- bb, fc: the center of the object or face under the mouse
	lockDir = undefined,     -- <45, p, pa: the direction the next point goes along (world, unit), either way
	lockText = "",           -- its name in the prompt
	fromBase = undefined,    -- f: the base point the next typed point is taken from
	lengthAsked = false,     -- L: the next point continues the last segment
	ray = undefined,         -- #(origin, direction): the held direction, drawn dotted
	overlay = undefined,
	running = false          -- the command line is open
)

global AlecTools_pt = AlecTools_PointState()
global AlecTools_ptPolarCatch = 4.0        -- degrees: Polar catches a step this near (half the step at most)
global AlecTools_ptDegree = bit.intAsChar 176  -- the degree sign, kept out of the file's text

global AlecTools_ptUcsCommands = #(#("e", #face), #("n", #three), #("w", #world))  -- the UCS keys every tool has (the command bar's UCS buttons)

-- the point options every tool has: #(word, command, short name, menu name, menu group); a tool's command keys must not start a
-- word. Group 3: the filters
global AlecTools_ptWords = #(#("m", #mid, "Mid", "Midpoint between 2 points", 1), #("f", #base, "From", "From a base point", 1),
	#("bb", #bbox, "BBox", "BBox center", 1), #("fr", #fraction, "Fraction", "Fraction between 2 points", 1),
	#("i", #int, "Int", "Intersection of 2 lines", 1), #("ac", #ac, "Arc ctr", "Circle center by 3+ points", 1),
	#("av", #av, "Avg", "Average of points", 1), #("fc", #fc, "Face ctr", "Center of a face", 1),
	#("pa", #para, "Para", "Parallel", 2), #("x", #ext, "Ext", "Extension of a line", 2),
	#("pp", #pp, "Perp to", "Perpendicular onto a line", 2), #(".x", #filter, ".x", "X from the 1st point", 3),
	#(".y", #filter, ".y", "Y from the 1st point", 3), #(".z", #filter, ".z", "Z from the 1st point", 3),
	#(".xy", #filter, ".xy", "XY from the 1st point", 3), #(".xz", #filter, ".xz", "XZ from the 1st point", 3),
	#(".yz", #filter, ".yz", "YZ from the 1st point", 3))

-- typed input

-- text as a number, or undefined: digits and one point, a sign only in front
fn AlecTools_ptNumber t =
(
	t = trimLeft (trimRight t)
	local ok = t.count > 0
	for i = 1 to t.count while ok do
		ok = (findString "0123456789." t[i]) != undefined or (i == 1 and (findString "+-" t[i]) != undefined)
	if ok then t as float else undefined
)

-- d<a: #(#polar or #absPolar, [distance, angle])
fn AlecTools_ptParsePolar t rel =
(
	local v = for p in (filterString t "<" splitEmptyTokens:true) collect AlecTools_ptNumber p
	if v.count != 2 or (findItem v undefined) > 0 then #(#bad, "Polar: distance<angle")
	else #((if rel then #polar else #absPolar), [v[1], v[2]])
)

-- x,y or x,y,z: #(#point or #relative, [x, y, z], how many typed), z 0 when not typed
fn AlecTools_ptParseCoords t rel =
(
	local v = for p in (filterString t "," splitEmptyTokens:true) collect AlecTools_ptNumber p
	if v.count < 2 or v.count > 3 or (findItem v undefined) > 0 then #(#bad, "Coordinates: x,y or x,y,z")
	else #((if rel then #relative else #point), [v[1], v[2], (if v.count == 3 then v[3] else 0)], v.count)
)

-- typed text read as #(kind, value): #distance d, #point / #relative [x, y, z] (and the count typed), #polar / #absPolar [distance, angle],
-- #angle a (<a), #command name word, #bad reason; the tool's parseFn reads it first
fn AlecTools_ptParse text =
(
	local t = toLower (trimLeft (trimRight text))
	local command = for c in AlecTools_pt.commands + AlecTools_ptUcsCommands + AlecTools_pt.words where c[1] == t collect c[2]
	local own = if command.count == 0 and AlecTools_pt.parseFn != undefined then AlecTools_pt.parseFn t else undefined
	local rel = t.count > 0 and t[1] == "@"
	if rel do t = substring t 2 -1
	if command.count > 0 then #(#command, command[1], t)
	else if own != undefined then own
	else if not rel and t.count > 1 and t[1] == "<" then
	(
		local a = AlecTools_ptNumber (substring t 2 -1)
		if a == undefined then #(#bad, "Angle lock: <angle") else #(#angle, a)
	)
	else if (findString t "<") != undefined then AlecTools_ptParsePolar t rel
	else if (findString t ",") != undefined then AlecTools_ptParseCoords t rel
	else
	(
		local d = AlecTools_ptNumber t
		if rel or d == undefined then #(#bad, "Not a point: " + text) else #(#distance, d)
	)
)

-- fr: text as 0.25 or 1/3, else undefined
fn AlecTools_ptFractionValue text =
(
	local v = for p in (filterString (trimLeft (trimRight text)) "/" splitEmptyTokens:true) collect AlecTools_ptNumber p
	if v.count == 1 then v[1]
	else if v.count == 2 and (findItem v undefined) == 0 and v[2] != 0 then v[1] / v[2]
	else undefined
)

-- the drawing plane's direction at angle a (degrees from its X, counterclockwise)
fn AlecTools_ptPolarDir a =
(
	local p = AlecTools_ucsDrawFrame()
	p.row1 * (cos a) + p.row2 * (sin a)
)

-- typed offset v as a world vector: 2 numbers in the drawing plane, 3 in the UCS
fn AlecTools_ptOffset v count plane =
	if count == 2 then plane.row1 * v.x + plane.row2 * v.y
	else AlecTools_ucs.row1 * v.x + AlecTools_ucs.row2 * v.y + AlecTools_ucs.row3 * v.z

-- p onto plane; keep: as it is
fn AlecTools_ptOnPlane p plane keep = if keep then p else AlecTools_ucsOntoPlane p plane

-- the world point of a parsed input from the last point (undefined before the start point) and the mouse's point; a number goes
-- along dir when a direction is held. A String says why there is none
fn AlecTools_ptResolve parsed last cursor mode dir:undefined =
(
	local kind = parsed[1]
	local v = parsed[2]
	local count = if parsed.count > 2 then parsed[3] else 3
	local plane = AlecTools_ucsDrawFrame through:last
	local keep = mode == #threeD and count == 3
	if last == undefined and (findItem #(#distance, #relative, #polar) kind) > 0 then "The start point: a click or x,y"
	else case kind of
	(
		#point: AlecTools_ptOnPlane (AlecTools_ucs.row4 + AlecTools_ptOffset v count plane) plane keep
		#relative: AlecTools_ptOnPlane (last + AlecTools_ptOffset v count plane) plane keep
		#polar: last + (AlecTools_ptPolarDir v[2]) * v[1]
		#absPolar: AlecTools_ptOnPlane (AlecTools_ucs.row4 + (AlecTools_ptPolarDir v[2]) * v[1]) plane false
		#distance: (
			local d = if dir != undefined then dir else if cursor == undefined then [0, 0, 0] else cursor - last
			if length d < AlecTools_tiny then "Move the mouse to show the direction" else last + (normalize d) * v
		)
		default: v
	)
)

-- #(the point the mouse gives in mode, the snap used for it or undefined), on the drawing plane through the last point. 2D: a snap
-- off the plane ignored; 2.5D: a snap projected onto it; 3D: a snap as it is
fn AlecTools_ptCursorAt viewPt worldPt snapped mode last =
(
	local plane = AlecTools_ucsDrawFrame through:last
	if snapped and mode == #twoD and abs (dot (worldPt - plane.row4) plane.row3) >= AlecTools_tiny do snapped = false
	if snapped and mode == #threeD then #(worldPt, worldPt)
	else #(AlecTools_ucsPlanePoint plane viewPt worldPt snapped, (if snapped then worldPt else undefined))
)

fn AlecTools_ptLastPoint = if AlecTools_pt.points.count == 0 then undefined else AlecTools_pt.points[AlecTools_pt.points.count]

-- where the next point is measured from: f's base, else the last point
fn AlecTools_ptHoldFrom = if AlecTools_pt.fromBase != undefined then AlecTools_pt.fromBase else AlecTools_ptLastPoint()

-- the angle of d in the drawing plane, degrees from its X, counterclockwise
fn AlecTools_ptAngle d =
(
	local p = AlecTools_ucsDrawFrame()
	atan2 (dot d p.row2) (dot d p.row1)
)

-- a multiple of step nearest angle a (degrees)
fn AlecTools_ptNearStep a step = (floor (a / step + 0.5)) * step

-- the direction the next point is held to (world, unit) or undefined; d: from the last point to the mouse, or undefined.
-- L: the last segment's; <a, p, pa: the held one, to the mouse's side; Ortho: the plane's X or Y nearer the mouse; Polar: a step
-- near the mouse's angle
fn AlecTools_ptHeldDir d =
(
	local o = AlecTools_pt.options
	local pts = AlecTools_pt.points
	local a = if d == undefined or length d < AlecTools_tiny then undefined else AlecTools_ptAngle d
	local dir = AlecTools_pt.lockDir
	if AlecTools_pt.lengthAsked then normalize (pts[pts.count] - pts[pts.count - 1])
	else if dir != undefined then (if d != undefined and dot d dir < 0 then -dir else dir)
	else if a == undefined then undefined
	else if o.ortho then AlecTools_ptPolarDir (AlecTools_ptNearStep a 90)
	else if o.polar and abs (a - AlecTools_ptNearStep a o.polarStep) <= amin AlecTools_ptPolarCatch (o.polarStep / 2.0) then
		AlecTools_ptPolarDir (AlecTools_ptNearStep a o.polarStep)
	else undefined
)

-- the mouse's point p held from last: #(point, the dotted ray's direction or undefined). Ortho and Polar give way to a snap, L and
-- <a, p, pa take it onto their line; L goes forward by the distance to p. Ortho draws no ray
fn AlecTools_ptHold p snap last =
(
	local d = p - last
	local dir = AlecTools_ptHeldDir d
	local fixed = AlecTools_pt.lengthAsked or AlecTools_pt.lockDir != undefined
	if dir == undefined or (snap != undefined and not fixed) then #(p, undefined)
	else #(last + dir * (if AlecTools_pt.lengthAsked then length d else dot d dir), (if AlecTools_pt.options.ortho and not fixed then undefined else dir))
)

-- m, fr: the point at the factor from a toward b
fn AlecTools_ptBetween a b = a + (b - a) * AlecTools_pt.factor

-- i: where the lines a1 b1 and a2 b2 meet, both laid onto the drawing plane through the last point; a String says why not
fn AlecTools_ptMeet a1 b1 a2 b2 =
(
	local plane = AlecTools_ucsDrawFrame through:(AlecTools_ptLastPoint())
	local n = plane.row3
	a1 = AlecTools_ptOnPlane a1 plane false
	a2 = AlecTools_ptOnPlane a2 plane false
	local d1 = (AlecTools_ptOnPlane b1 plane false) - a1
	local d2 = (AlecTools_ptOnPlane b2 plane false) - a2
	if length d1 < AlecTools_tiny or length d2 < AlecTools_tiny then "A line is across the drawing plane"
	else
	(
		local s = dot (cross d1 d2) n
		if abs s < 1e-6 * (length d1) * (length d2) then "The lines are parallel"
		else a1 + d1 * ((dot (cross (a2 - a1) d2) n) / s)
	)
)

-- .x ...: the filter's UCS coordinates from a, the rest from b, onto the drawing plane through the last point (3D: as it is)
fn AlecTools_ptFiltered a b =
(
	local u = AlecTools_ucs
	local ia = a * (inverse u)
	local ib = b * (inverse u)
	local f = AlecTools_pt.filter
	local m = [(if (findString f "x") != undefined then ia.x else ib.x), (if (findString f "y") != undefined then ia.y else ib.y), \
		(if (findString f "z") != undefined then ia.z else ib.z)]
	AlecTools_ptOnPlane (m * u) (AlecTools_ucsDrawFrame through:(AlecTools_ptLastPoint())) (AlecTools_pt.options.mode == #threeD)
)

-- what the prompt asks for while fr waits for its value or L, <a, p, pa, x or f holds the next point, else ""
fn AlecTools_ptAsked =
	if AlecTools_pt.fractionAsked then "Fraction: a value (0.25 or 1/3):"
	else if AlecTools_pt.lengthAsked then "Length of the line (a number or a click):"
	else if AlecTools_pt.lockDir != undefined then AlecTools_pt.lockText + " (a number or a click):"
	else if AlecTools_pt.fromBase != undefined then "From: the point from the base (@x,y or @d<a):"
	else ""

-- L, <a, p, pa, x, f, fr's value let go
fn AlecTools_ptUnhold =
(
	AlecTools_pt.fractionAsked = false
	AlecTools_pt.lockDir = undefined
	AlecTools_pt.lockText = ""
	AlecTools_pt.lengthAsked = false
	AlecTools_pt.fromBase = undefined
)

-- the next point held along dir (world, unit), either way; name for the prompt
fn AlecTools_ptHoldDir dir name =
(
	AlecTools_ptUnhold()
	AlecTools_pt.lockDir = dir
	AlecTools_pt.lockText = name
	""
)

-- <a: the next point held at angle a; "" when taken, else why not
fn AlecTools_ptLock a =
	if AlecTools_pt.points.count == 0 then "The start point: a click or x,y"
	else AlecTools_ptHoldDir (AlecTools_ptPolarDir a) ("Point at <" + (a as string) + AlecTools_ptDegree)

-- the item after now in items, the first after the last
fn AlecTools_ptAfter items now = items[(mod (findItem items now) items.count) + 1]
