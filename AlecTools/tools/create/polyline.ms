-- Create - Polyline: AutoCAD's PLINE in Max. A command line along the bottom of the active viewport (polylineCaddy.py) and the mouse
-- build one Editable Spline of straight segments, made once at the end in one undo.
--   Points: a click (snaps: S), or typed + Enter / Space: 10 (that far toward the mouse), 10,15 absolute in the drawing plane
--   (Front: the UCS's X and Z), 10,15,5 absolute in the UCS, @10,15[,5] the same from the last point, @10<45 relative polar
--   (degrees from the plane's X, counterclockwise), 10<45 polar from the UCS origin.
--   The start point: a click or coordinates. <45 + Enter: angle lock (the next point at 45 degrees, a number or a click gives how far).
--   Length button: the last segment continued by a number or a click. Keys, at once on an empty box: C close (from the 3rd point),
--   U undo a point (back to the start point), W UCS world, E UCS from a face, S UCS from 3 points, T the drawing plane Top, Front,
--   Left of the UCS in turn, through the last point, R Ortho, Polar, free in turn, D 2D, 2.5D, 3D in turn, Z the Point menu.
--   Point options, typed words + Enter (AlecPolyline_words): m halfway between 2 clicks, f From a base point (then @x,y or @d<a),
--   bb the center of an object's bounds, p perpendicular to the last segment, pa parallel to a clicked edge or spline segment,
--   fr a value (0.25, 1/3) then 2 clicks: the point at that fraction from the 1st, i where 2 lines meet in the drawing plane (an edge
--   or 2 clicks each), x on the extension of a clicked edge (a number or a click), .x .y .z .xy .xz .yz the named UCS coordinates
--   from a 1st click, the rest from a 2nd.
--   Right click = Enter; with nothing typed it leaves a pick or a held option. Empty Enter / Space, OK: finish (2 points at least
--   make a line). Esc, Cancel, the macro again: nothing.
--   The drawing plane goes through the last point (the start point: through the UCS origin).
--   2D: points on the drawing plane, a snap off it ignored. 2.5D: a snap projected onto the plane. 3D: a snap as it is, a typed
--   point off the plane kept.
--   Ortho: the mouse held to the plane's X or Y. Polar: near a multiple of the step the mouse clicks onto it, a dotted ray and a label.
--   A snap wins over both; a typed number follows them.
-- The UCS and the drawing plane are the create tools' (lib/ucs/planeUcs.ms). As in lib/shapes.ms the tool starts again after every click: a running tool holds
-- the mouse after its first click, the command line would get none.

AlecTools_closeCaddy()

struct AlecPolyline_Settings (mode = #twoFiveD, ortho = false, polar = false, polarStep = 45, showWords = true)  -- kept for this scene

-- command keys: #(letter, command)
global AlecPolyline_commands = #(#("c", #close), #("l", #length), #("u", #undo), #("e", #face), #("s", #three), #("w", #world))
-- point options: #(word, command, short name, menu name, menu group); no word starts with a command key. Group 3: the filters
global AlecPolyline_words = #(#("m", #mid, "Mid", "Midpoint between 2 points", 1), #("f", #base, "From", "From a base point", 1),
	#("bb", #bbox, "BBox", "BBox center", 1), #("fr", #fraction, "Fraction", "Fraction between 2 points", 1),
	#("i", #int, "Int", "Intersection of 2 lines", 1), #("p", #perp, "Perp", "Perpendicular", 2), #("pa", #para, "Para", "Parallel", 2),
	#("x", #ext, "Ext", "Extension of an edge", 2), #(".x", #filter, ".x", "X from the 1st point", 3),
	#(".y", #filter, ".y", "Y from the 1st point", 3), #(".z", #filter, ".z", "Z from the 1st point", 3),
	#(".xy", #filter, ".xy", "XY from the 1st point", 3), #(".xz", #filter, ".xz", "XZ from the 1st point", 3),
	#(".yz", #filter, ".yz", "YZ from the 1st point", 3))

global AlecPolyline_options = AlecPolyline_Settings()
global AlecPolyline_points = #()           -- the points so far (world)
global AlecPolyline_frame = undefined      -- the object's pivot: the drawing plane at the start point
global AlecPolyline_cursor = undefined     -- the mouse's point (world)
global AlecPolyline_snap = undefined       -- the snap that gave it, for the mark
global AlecPolyline_mouse = undefined      -- #(viewPoint, worldPoint, snapped) of the last move
global AlecPolyline_sub = undefined        -- a pick: #face, #three (the UCS), #mid, #fraction, #bbox, #int, #filter (the next point),
                                           -- #base (a base), #para, #ext (a line)
global AlecPolyline_factor = 0.5           -- m, fr: where between the 2 clicks the point lands
global AlecPolyline_fractionAsked = false  -- fr: the value is typed next
global AlecPolyline_intLines = #()         -- i: the lines picked so far, #(a, b) world
global AlecPolyline_filter = ""            -- .x ...: the UCS coordinates the 1st click gives ("x", "xy" ...)
global AlecPolyline_subPoints = #()        -- D: the points clicked so far
global AlecPolyline_faceLines = #()        -- F: the edges of the face under the mouse
global AlecPolyline_last = ""              -- the last input taken, for the history line
global AlecPolyline_hoverLine = undefined  -- pa: the edge or spline segment under the mouse
global AlecPolyline_hoverPoint = undefined -- bb: the center of the object under the mouse
global AlecPolyline_lockDir = undefined    -- <45, p, pa: the direction the next point goes along (world, unit), either way
global AlecPolyline_lockText = ""          -- its name in the prompt
global AlecPolyline_fromBase = undefined   -- f: the base point the next typed point is taken from
global AlecPolyline_lengthAsked = false     -- L: the next point continues the last segment
global AlecPolyline_ray = undefined         -- #(origin, direction): the held direction, drawn dotted
global AlecPolyline_polarCatch = 4.0        -- degrees: Polar catches a step this near (half the step at most)
global AlecPolyline_degree = bit.intAsChar 176  -- the degree sign, kept out of the file's text
global AlecPolyline_overlay = undefined
global AlecPolyline_running = false        -- the command line is open
global AlecPolyline_toolOn = false         -- startTool running
global AlecPolyline_inToolClick = false    -- during the tool's own click (it returns #stop itself)
global AlecPolyline_restart = false        -- the tool ended on a click: start it again

-- typed input

-- text as a number, or undefined: digits and one point, a sign only in front
fn AlecPolyline_number t =
(
	t = trimLeft (trimRight t)
	local ok = t.count > 0
	for i = 1 to t.count while ok do
		ok = (findString "0123456789." t[i]) != undefined or (i == 1 and (findString "+-" t[i]) != undefined)
	if ok then t as float else undefined
)

-- d<a: #(#polar or #absPolar, [distance, angle])
fn AlecPolyline_parsePolar t rel =
(
	local v = for p in (filterString t "<" splitEmptyTokens:true) collect AlecPolyline_number p
	if v.count != 2 or (findItem v undefined) > 0 then #(#bad, "Polar: distance<angle")
	else #((if rel then #polar else #absPolar), [v[1], v[2]])
)

-- x,y or x,y,z: #(#point or #relative, [x, y, z], how many typed), z 0 when not typed
fn AlecPolyline_parseCoords t rel =
(
	local v = for p in (filterString t "," splitEmptyTokens:true) collect AlecPolyline_number p
	if v.count < 2 or v.count > 3 or (findItem v undefined) > 0 then #(#bad, "Coordinates: x,y or x,y,z")
	else #((if rel then #relative else #point), [v[1], v[2], (if v.count == 3 then v[3] else 0)], v.count)
)

-- typed text read as #(kind, value): #distance d, #point / #relative [x, y, z] (and the count typed), #polar / #absPolar [distance, angle],
-- #angle a (<a), #command name word, #bad reason
fn AlecPolyline_parse text =
(
	local t = toLower (trimLeft (trimRight text))
	local command = for c in AlecPolyline_commands + AlecPolyline_words where c[1] == t collect c[2]
	local rel = t.count > 0 and t[1] == "@"
	if rel do t = substring t 2 -1
	if command.count > 0 then #(#command, command[1], t)
	else if not rel and t.count > 1 and t[1] == "<" then
	(
		local a = AlecPolyline_number (substring t 2 -1)
		if a == undefined then #(#bad, "Angle lock: <angle") else #(#angle, a)
	)
	else if (findString t "<") != undefined then AlecPolyline_parsePolar t rel
	else if (findString t ",") != undefined then AlecPolyline_parseCoords t rel
	else
	(
		local d = AlecPolyline_number t
		if rel or d == undefined then #(#bad, "Not a point: " + text) else #(#distance, d)
	)
)

-- fr: text as 0.25 or 1/3, else undefined
fn AlecPolyline_fractionValue text =
(
	local v = for p in (filterString (trimLeft (trimRight text)) "/" splitEmptyTokens:true) collect AlecPolyline_number p
	if v.count == 1 then v[1]
	else if v.count == 2 and (findItem v undefined) == 0 and v[2] != 0 then v[1] / v[2]
	else undefined
)

-- the drawing plane's direction at angle a (degrees from its X, counterclockwise)
fn AlecPolyline_polarDir a =
(
	local p = AlecTools_ucsDrawFrame()
	p.row1 * (cos a) + p.row2 * (sin a)
)

-- typed offset v as a world vector: 2 numbers in the drawing plane, 3 in the UCS
fn AlecPolyline_offset v count plane =
	if count == 2 then plane.row1 * v.x + plane.row2 * v.y
	else AlecTools_ucs.row1 * v.x + AlecTools_ucs.row2 * v.y + AlecTools_ucs.row3 * v.z

-- p onto plane; keep: as it is
fn AlecPolyline_onPlane p plane keep = if keep then p else AlecTools_ucsOntoPlane p plane

-- the world point of a parsed input from the last point (undefined before the start point) and the mouse's point; a number goes
-- along dir when a direction is held. A String says why there is none
fn AlecPolyline_resolve parsed last cursor mode dir:undefined =
(
	local kind = parsed[1]
	local v = parsed[2]
	local count = if parsed.count > 2 then parsed[3] else 3
	local plane = AlecTools_ucsDrawFrame through:last
	local keep = mode == #threeD and count == 3
	if last == undefined and (findItem #(#distance, #relative, #polar) kind) > 0 then "The start point: a click or x,y"
	else case kind of
	(
		#point: AlecPolyline_onPlane (AlecTools_ucs.row4 + AlecPolyline_offset v count plane) plane keep
		#relative: AlecPolyline_onPlane (last + AlecPolyline_offset v count plane) plane keep
		#polar: last + (AlecPolyline_polarDir v[2]) * v[1]
		#absPolar: AlecPolyline_onPlane (AlecTools_ucs.row4 + (AlecPolyline_polarDir v[2]) * v[1]) plane false
		#distance: (
			local d = if dir != undefined then dir else if cursor == undefined then [0, 0, 0] else cursor - last
			if length d < AlecTools_tiny then "Move the mouse to show the direction" else last + (normalize d) * v
		)
		default: v
	)
)

-- the mouse

-- #(the point the mouse gives in mode, the snap used for it or undefined), on the drawing plane through the last point. 2D: a snap
-- off the plane ignored; 2.5D: a snap projected onto it; 3D: a snap as it is
fn AlecPolyline_cursorAt viewPt worldPt snapped mode last =
(
	local plane = AlecTools_ucsDrawFrame through:last
	if snapped and mode == #twoD and abs (dot (worldPt - plane.row4) plane.row3) >= AlecTools_tiny do snapped = false
	if snapped and mode == #threeD then #(worldPt, worldPt)
	else #(AlecTools_ucsPlanePoint plane viewPt worldPt snapped, (if snapped then worldPt else undefined))
)

fn AlecPolyline_lastPoint = if AlecPolyline_points.count == 0 then undefined else AlecPolyline_points[AlecPolyline_points.count]

-- where the next point is measured from: f's base, else the last point
fn AlecPolyline_holdFrom = if AlecPolyline_fromBase != undefined then AlecPolyline_fromBase else AlecPolyline_lastPoint()

-- the angle of d in the drawing plane, degrees from its X, counterclockwise
fn AlecPolyline_angle d =
(
	local p = AlecTools_ucsDrawFrame()
	atan2 (dot d p.row2) (dot d p.row1)
)

-- a multiple of step nearest angle a (degrees)
fn AlecPolyline_nearStep a step = (floor (a / step + 0.5)) * step

-- the direction the next point is held to (world, unit) or undefined; d: from the last point to the mouse, or undefined.
-- L: the last segment's; <a, p, pa: the held one, to the mouse's side; Ortho: the plane's X or Y nearer the mouse; Polar: a step
-- near the mouse's angle
fn AlecPolyline_heldDir d =
(
	local o = AlecPolyline_options
	local pts = AlecPolyline_points
	local a = if d == undefined or length d < AlecTools_tiny then undefined else AlecPolyline_angle d
	local dir = AlecPolyline_lockDir
	if AlecPolyline_lengthAsked then normalize (pts[pts.count] - pts[pts.count - 1])
	else if dir != undefined then (if d != undefined and dot d dir < 0 then -dir else dir)
	else if a == undefined then undefined
	else if o.ortho then AlecPolyline_polarDir (AlecPolyline_nearStep a 90)
	else if o.polar and abs (a - AlecPolyline_nearStep a o.polarStep) <= amin AlecPolyline_polarCatch (o.polarStep / 2.0) then
		AlecPolyline_polarDir (AlecPolyline_nearStep a o.polarStep)
	else undefined
)

-- the mouse's point p held from last: #(point, the dotted ray's direction or undefined). Ortho and Polar give way to a snap, L and
-- <a, p, pa take it onto their line; L goes forward by the distance to p. Ortho draws no ray
fn AlecPolyline_hold p snap last =
(
	local d = p - last
	local dir = AlecPolyline_heldDir d
	local fixed = AlecPolyline_lengthAsked or AlecPolyline_lockDir != undefined
	if dir == undefined or (snap != undefined and not fixed) then #(p, undefined)
	else #(last + dir * (if AlecPolyline_lengthAsked then length d else dot d dir), (if AlecPolyline_options.ortho and not fixed then undefined else dir))
)

-- m, fr: the point at the factor from a toward b
fn AlecPolyline_between a b = a + (b - a) * AlecPolyline_factor

-- i: where the lines a1 b1 and a2 b2 meet, both laid onto the drawing plane through the last point; a String says why not
fn AlecPolyline_meet a1 b1 a2 b2 =
(
	local plane = AlecTools_ucsDrawFrame through:(AlecPolyline_lastPoint())
	local n = plane.row3
	a1 = AlecPolyline_onPlane a1 plane false
	a2 = AlecPolyline_onPlane a2 plane false
	local d1 = (AlecPolyline_onPlane b1 plane false) - a1
	local d2 = (AlecPolyline_onPlane b2 plane false) - a2
	if length d1 < AlecTools_tiny or length d2 < AlecTools_tiny then "A line is across the drawing plane"
	else
	(
		local s = dot (cross d1 d2) n
		if abs s < 1e-6 * (length d1) * (length d2) then "The lines are parallel"
		else a1 + d1 * ((dot (cross (a2 - a1) d2) n) / s)
	)
)

-- .x ...: the filter's UCS coordinates from a, the rest from b, onto the drawing plane through the last point (3D: as it is)
fn AlecPolyline_filtered a b =
(
	local u = AlecTools_ucs
	local ia = a * (inverse u)
	local ib = b * (inverse u)
	local f = AlecPolyline_filter
	local m = [(if (findString f "x") != undefined then ia.x else ib.x), (if (findString f "y") != undefined then ia.y else ib.y), \
		(if (findString f "z") != undefined then ia.z else ib.z)]
	AlecPolyline_onPlane (m * u) (AlecTools_ucsDrawFrame through:(AlecPolyline_lastPoint())) (AlecPolyline_options.mode == #threeD)
)

-- the drawing: the segments so far, the live one with its length, the points; a D pick's points, an F pick's face
fn AlecPolyline_buildOverlay =
(
	local ov = AlecTools_Overlay()
	local pts = AlecPolyline_points
	local last = AlecPolyline_lastPoint()
	local c = AlecPolyline_cursor
	for i = 2 to pts.count do append ov.lines #(pts[i - 1], pts[i], AlecTools_drawColor)
	join ov.points pts
	if AlecPolyline_sub == undefined and last != undefined and c != undefined do
	(
		append ov.lines #(last, c)
		AlecTools_addDistanceLabel ov last c
		if AlecPolyline_ray != undefined do
			append ov.labels #(c, units.formatValue (distance last c) + " < " + (formattedPrint (AlecPolyline_angle AlecPolyline_ray[2]) format:".1f") + AlecPolyline_degree, [12, 12, 0])
	)
	if (AlecPolyline_sub == #mid or AlecPolyline_sub == #fraction) and c != undefined do
	(
		local ends = AlecPolyline_subPoints + #(c)
		local mid = AlecPolyline_between ends[1] ends[ends.count]
		AlecTools_addPickPath ov ends white
		for p in ends do append ov.points #(p, white)
		append ov.points mid
		if last != undefined do append ov.lines #(last, mid)
	)
	if AlecPolyline_sub == #base and c != undefined do append ov.points #(c, white)
	if AlecPolyline_sub == #int and c != undefined do
	(
		for l in AlecPolyline_intLines do append ov.lines #(l[1], l[2], white)
		for p in AlecPolyline_subPoints do (append ov.points #(p, white); AlecTools_addPickPath ov #(p, c) white)
	)
	if AlecPolyline_sub == #filter and c != undefined and AlecPolyline_subPoints.count > 0 do
	(
		local p = AlecPolyline_filtered AlecPolyline_subPoints[1] c
		AlecTools_addPickPath ov #(AlecPolyline_subPoints[1], c) white
		append ov.points #(AlecPolyline_subPoints[1], white)
		append ov.points p
		if last != undefined do append ov.lines #(last, p)
	)
	if AlecPolyline_fromBase != undefined and c != undefined do
	(
		append ov.points #(AlecPolyline_fromBase, white)
		AlecTools_addPickPath ov #(AlecPolyline_fromBase, c) white
	)
	if AlecPolyline_sub == #bbox and AlecPolyline_hoverPoint != undefined do
	(
		append ov.points AlecPolyline_hoverPoint
		if last != undefined do append ov.lines #(last, AlecPolyline_hoverPoint)
	)
	if AlecPolyline_sub == #three and c != undefined do
	(
		AlecTools_addPickPath ov (AlecPolyline_subPoints + #(c)) white
		for p in AlecPolyline_subPoints do append ov.points #(p, white)
	)
	ov.outline = AlecPolyline_faceLines + (if AlecPolyline_hoverLine == undefined then #() else #(AlecPolyline_hoverLine))
	ov.snap = AlecPolyline_snap
	AlecPolyline_overlay = ov
)

-- the held direction from o, dotted to past the view's edge; drawn now, in the redraw callback
fn AlecPolyline_drawRay o dir =
(
	local a = gw.hTransPoint o
	local b = gw.hTransPoint (o + dir * (gw.getVPWorldWidth o))
	local s = [b.x - a.x, b.y - a.y, 0]
	if length s > 0.01 do
	(
		s = normalize s
		gw.setColor #line AlecTools_typedColor
		for i = 0 to 400 do gw.hPolyline #(a + s * (i * 10), a + s * (i * 10 + 5)) false
	)
)

-- the drawing plane's grid around the mouse (not during a UCS pick), the overlay, the ray, the UCS's axes
fn AlecPolyline_draw = if AlecPolyline_overlay != undefined do
(
	if AlecPolyline_sub == undefined or (findItem #(#mid, #fraction, #base, #int, #filter) AlecPolyline_sub) > 0 do
	(
		local plane = AlecTools_ucsDrawFrame through:(AlecPolyline_lastPoint())
		AlecTools_drawPlaneGrid plane (if AlecPolyline_cursor != undefined then AlecPolyline_cursor else plane.row4)
	)
	AlecTools_drawOverlay AlecPolyline_overlay
	gw.setTransform (matrix3 1)
	if AlecPolyline_ray != undefined do AlecPolyline_drawRay AlecPolyline_ray[1] AlecPolyline_ray[2]
	AlecTools_drawFrame AlecTools_ucs
	gw.enlargeUpdateRect #whole
	gw.updateScreen()
)

-- what the prompt asks for while fr waits for its value or L, <a, p, pa, x or f holds the next point, else ""
fn AlecPolyline_asked =
	if AlecPolyline_fractionAsked then "Fraction: a value (0.25 or 1/3):"
	else if AlecPolyline_lengthAsked then "Length of the line (a number or a click):"
	else if AlecPolyline_lockDir != undefined then AlecPolyline_lockText + " (a number or a click):"
	else if AlecPolyline_fromBase != undefined then "From: the point from the base (@x,y or @d<a):"
	else ""

-- the command line's state: the pick, the points, the live segment, the last input, the mouse in the UCS, what is asked
fn AlecPolyline_show =
(
	local last = AlecPolyline_lastPoint()
	local c = AlecPolyline_cursor
	local d = if last != undefined and c != undefined and AlecPolyline_sub == undefined then c - last else undefined
	local sub = if AlecPolyline_sub == undefined then "" else toLower (AlecPolyline_sub as string)
	local picked = if AlecPolyline_sub == #int then AlecPolyline_intLines.count else AlecPolyline_subPoints.count
	(python.import "AlecTools_caddy").tell_open "show_state" sub picked AlecPolyline_points.count \
		(if d == undefined then "" else units.formatValue (length d)) (if d == undefined then 0.0 else AlecPolyline_angle d) \
		AlecPolyline_last (if c == undefined then undefined else c * (inverse AlecTools_ucs)) (AlecPolyline_asked())
	redrawViews()
)

-- bb: the center of node's bounds in its own axes, onto the drawing plane through the last point (3D: as it is)
fn AlecPolyline_bboxPoint node =
(
	local frame = AlecTools_localFrame node
	local c = (AlecTools_boundsCenter (AlecTools_bounds #(node) frame)) * frame
	AlecPolyline_onPlane c (AlecTools_ucsDrawFrame through:(AlecPolyline_lastPoint())) (AlecPolyline_options.mode == #threeD)
)

-- i: a click takes the edge under the mouse unless it snapped or a line's 1st point is down
fn AlecPolyline_intEdgeAt viewPt snapped =
	if snapped or AlecPolyline_subPoints.count > 0 then undefined else AlecTools_lineAt viewPt AlecTools_linePickPixels

-- what a pick shows under the mouse: E the face, pa, x, i the line, bb the center
fn AlecPolyline_hover viewPt = case AlecPolyline_sub of
(
	#face: AlecPolyline_faceLines = AlecTools_hitOutline (AlecTools_surfaceAt viewPt) viewPt
	#para: AlecPolyline_hoverLine = AlecTools_lineAt viewPt AlecTools_linePickPixels
	#ext: AlecPolyline_hoverLine = AlecTools_lineAt viewPt AlecTools_linePickPixels
	#int: AlecPolyline_hoverLine = AlecPolyline_intEdgeAt viewPt AlecPolyline_mouse[3]
	#bbox: (
		local node = AlecTools_objectAt viewPt
		AlecPolyline_hoverPoint = if node == undefined then undefined else AlecPolyline_bboxPoint node
	)
	default: ()
)

fn AlecPolyline_track viewPt worldPt snapped =
(
	AlecPolyline_mouse = #(viewPt, worldPt, snapped)
	local c = AlecPolyline_cursorAt viewPt worldPt snapped AlecPolyline_options.mode (AlecPolyline_lastPoint())
	local base = AlecPolyline_holdFrom()
	AlecPolyline_ray = undefined
	if base != undefined and AlecPolyline_sub == undefined do
	(
		local h = AlecPolyline_hold c[1] c[2] base
		c[1] = h[1]
		if h[2] != undefined do AlecPolyline_ray = #(base, h[2])
	)
	AlecPolyline_cursor = c[1]
	AlecPolyline_snap = c[2]
	if AlecPolyline_sub != undefined and AlecTools_hoverMoved viewPt do AlecPolyline_hover viewPt
	AlecPolyline_buildOverlay()
)

-- update at the last mouse position
fn AlecPolyline_retrack =
(
	local m = AlecPolyline_mouse
	if m != undefined then AlecPolyline_track m[1] m[2] m[3] else AlecPolyline_buildOverlay()
	AlecPolyline_show()
)

-- the line

-- the Editable Spline through points (world), pivot on frame, closed or open
fn AlecPolyline_build points frame closed =
(
	local s = SplineShape name:(uniqueName "Polyline")
	s.transform = frame
	addNewSpline s
	in coordsys world (for p in points do addKnot s 1 #corner #line p)
	if closed do close s 1
	updateShape s
	s
)

-- finish: the line made (2 points at least, one undo) and selected; the command line closes
fn AlecPolyline_finish closed:false =
(
	if AlecPolyline_points.count >= 2 do
		undo "Polyline" on select (AlecPolyline_build AlecPolyline_points AlecPolyline_frame closed)
	AlecPolyline_running = false
	AlecTools_closeCaddy()
)

-- Esc, Cancel: nothing made
fn AlecPolyline_cancel =
(
	AlecPolyline_running = false
	AlecTools_closeCaddy()
)

-- L, <a, p, pa, x, f, fr's value let go
fn AlecPolyline_unhold =
(
	AlecPolyline_fractionAsked = false
	AlecPolyline_lockDir = undefined
	AlecPolyline_lockText = ""
	AlecPolyline_lengthAsked = false
	AlecPolyline_fromBase = undefined
)

-- the next point held along dir (world, unit), either way; name for the prompt
fn AlecPolyline_holdDir dir name =
(
	AlecPolyline_unhold()
	AlecPolyline_lockDir = dir
	AlecPolyline_lockText = name
	""
)

-- p added; "" when taken, else why not. The start point sets the object's frame
fn AlecPolyline_add p =
(
	local last = AlecPolyline_lastPoint()
	if last != undefined and distance p last < AlecTools_tiny then "The same point as the last"
	else
	(
		if last == undefined do AlecPolyline_frame = AlecTools_ucsDrawFrame through:p
		append AlecPolyline_points p
		AlecPolyline_unhold()
		""
	)
)

-- the picks

-- out of a pick, snaps back after E, pa or x turned them off
fn AlecPolyline_leaveSub =
(
	AlecTools_snapsBack()
	AlecPolyline_sub = undefined
	AlecPolyline_subPoints = #()
	AlecPolyline_intLines = #()
	AlecPolyline_factor = 0.5
	AlecPolyline_filter = ""
	AlecPolyline_faceLines = #()
	AlecPolyline_hoverLine = undefined
	AlecPolyline_hoverPoint = undefined
)

fn AlecPolyline_startSub kind =
(
	AlecPolyline_leaveSub()
	AlecPolyline_sub = kind
	if (findItem #(#face, #para, #ext) kind) > 0 do AlecTools_snapsOff()
	""
)

-- D: a point; the 3rd sets the UCS
fn AlecPolyline_pickThree p =
(
	local pts = AlecPolyline_subPoints
	local n = pts.count
	if n > 0 and distance p pts[n] < AlecTools_tiny then AlecTools_hint "The same point as the last"
	else if n < 2 then append AlecPolyline_subPoints p
	else
	(
		local m = AlecTools_threePointFrame pts[1] pts[2] p
		if m == undefined then AlecTools_hint "The 3 points are on one line" else (AlecTools_ucsSet m #three; AlecPolyline_leaveSub())
	)
)

-- the end of a pick: out of it, pt added, named in the history line as name
fn AlecPolyline_addFromPick pt name =
(
	AlecPolyline_leaveSub()
	local why = AlecPolyline_add pt
	if why == "" then AlecPolyline_last = name else AlecTools_hint why
)

-- m, fr: a point as the mode gives it; the 2nd adds the point at the factor between the two (m: halfway)
fn AlecPolyline_pickMid p =
(
	local pts = AlecPolyline_subPoints
	if pts.count == 0 then append AlecPolyline_subPoints p
	else if distance p pts[1] < AlecTools_tiny then AlecTools_hint "The same point as the first"
	else
	(
		local name = if AlecPolyline_sub == #mid then "mid" else "fraction"
		AlecPolyline_addFromPick (AlecPolyline_between pts[1] p) name
	)
)

-- fr: the value typed ("" when taken, else why not); the 2 clicks come next
fn AlecPolyline_setFraction text =
(
	local f = AlecPolyline_fractionValue text
	if f == undefined then "Fraction: a number (0.25) or a/b (1/3)"
	else
	(
		AlecPolyline_unhold()
		AlecPolyline_startSub #fraction
		AlecPolyline_factor = f
		""
	)
)

-- i: a click is a line's point (a snap, the 2nd point of a line, or off any edge) or the edge under the mouse; the 2nd line meets
-- the 1st at the next point
fn AlecPolyline_pickInt viewPt p snapped =
(
	local l = AlecPolyline_intEdgeAt viewPt snapped
	local pts = AlecPolyline_subPoints
	if l == undefined do
	(
		if pts.count == 0 then append AlecPolyline_subPoints p
		else if distance p pts[1] < AlecTools_tiny then AlecTools_hint "The same point as the first"
		else (l = #(pts[1], p); AlecPolyline_subPoints = #())
	)
	if l != undefined do append AlecPolyline_intLines l
	local lines = AlecPolyline_intLines
	if lines.count == 2 do
	(
		local pt = AlecPolyline_meet lines[1][1] lines[1][2] lines[2][1] lines[2][2]
		if isKindOf pt String then (AlecTools_hint pt; deleteItem AlecPolyline_intLines 2)
		else AlecPolyline_addFromPick pt "int"
	)
)

-- x: the next point held on the line a b past its end nearer to viewPt, laid onto the drawing plane (3D: as it is); "" when
-- taken, else why not
fn AlecPolyline_extFrom a b viewPt =
(
	local ends = if AlecTools_screenDistance viewPt b b > AlecTools_screenDistance viewPt a a then #(b, a) else #(a, b)
	local plane = AlecTools_ucsDrawFrame through:(AlecPolyline_lastPoint())
	local keep = AlecPolyline_options.mode == #threeD
	a = AlecPolyline_onPlane ends[1] plane keep
	b = AlecPolyline_onPlane ends[2] plane keep
	if distance a b < AlecTools_tiny then "The edge is across the drawing plane"
	else
	(
		AlecPolyline_leaveSub()
		AlecPolyline_holdDir (normalize (b - a)) "Extension"
		AlecPolyline_fromBase = b
		""
	)
)

fn AlecPolyline_pickExt viewPt =
(
	local l = AlecTools_lineAt viewPt AlecTools_linePickPixels
	local why = if l == undefined then "No edge or straight spline segment there" else AlecPolyline_extFrom l[1] l[2] viewPt
	if why != "" do AlecTools_hint why
)

-- .x ...: the 1st click gives the filter's coordinates, the 2nd the rest of the next point
fn AlecPolyline_pickFilter p =
(
	if AlecPolyline_subPoints.count == 0 then append AlecPolyline_subPoints p
	else AlecPolyline_addFromPick (AlecPolyline_filtered AlecPolyline_subPoints[1] p) ("." + AlecPolyline_filter)
)

-- f: p is the base the next typed point is taken from
fn AlecPolyline_pickFrom p =
(
	AlecPolyline_leaveSub()
	AlecPolyline_unhold()
	AlecPolyline_fromBase = p
)

-- bb: the center of the object under viewPt is the next point
fn AlecPolyline_pickBBox viewPt =
(
	local node = AlecTools_objectAt viewPt
	if node == undefined then AlecTools_hint "No object there"
	else AlecPolyline_addFromPick (AlecPolyline_bboxPoint node) "bbox"
)

-- pa: the next segment held parallel to the line a b, laid onto the drawing plane (3D: as it is); "" when taken, else why not
fn AlecPolyline_paraTo a b =
(
	local n = (AlecTools_ucsDrawFrame()).row3
	local d = normalize (b - a)
	if AlecPolyline_options.mode != #threeD do d -= n * (dot d n)
	if length d < AlecTools_tiny then "The line is across the drawing plane"
	else (AlecPolyline_leaveSub(); AlecPolyline_holdDir (normalize d) "Parallel")
)

fn AlecPolyline_pickPara viewPt =
(
	local l = AlecTools_lineAt viewPt AlecTools_linePickPixels
	local why = if l == undefined then "No edge or straight spline segment there" else AlecPolyline_paraTo l[1] l[2]
	if why != "" do AlecTools_hint why
)

-- p: the next segment at 90 degrees to the last, in the drawing plane; "" when taken, else why not
fn AlecPolyline_perp =
(
	local pts = AlecPolyline_points
	if pts.count < 2 then "Perpendicular: after a segment"
	else
	(
		local last = pts[pts.count]
		local d = cross (AlecTools_ucsDrawFrame through:last).row3 (normalize (last - pts[pts.count - 1]))
		if length d < AlecTools_tiny then "Perpendicular: the last segment is across the drawing plane"
		else AlecPolyline_holdDir (normalize d) "Perpendicular"
	)
)

-- F: the face under viewPt sets the UCS
fn AlecPolyline_pickFace viewPt =
(
	local hit = AlecTools_surfaceAt viewPt
	if hit == undefined then AlecTools_hint "No face there" else (AlecTools_ucsSet (AlecTools_ucsFaceFrame hit) #face; AlecPolyline_leaveSub())
)

-- R, the World button: the UCS back to World; the points stay
fn AlecPolyline_setWorld =
(
	AlecPolyline_leaveSub()
	AlecTools_ucsSet (matrix3 1) #world
	if AlecPolyline_running do AlecPolyline_retrack()
	""
)

-- the Top, Front, Left buttons: the drawing plane in the UCS (#top #front #left); the points stay
fn AlecPolyline_setPlane kind =
(
	AlecTools_ucsSetPlane kind
	if AlecPolyline_running do AlecPolyline_retrack()
)

-- <a: the next point held at angle a; "" when taken, else why not
fn AlecPolyline_lock a =
	if AlecPolyline_points.count == 0 then "The start point: a click or x,y"
	else AlecPolyline_holdDir (AlecPolyline_polarDir a) ("Point at <" + (a as string) + AlecPolyline_degree)

-- "" when done, else why not; word: as typed (the filters)
fn AlecPolyline_command cmd word = case cmd of
(
	#fraction: (AlecPolyline_leaveSub(); AlecPolyline_unhold(); AlecPolyline_fractionAsked = true; "")
	#filter: (AlecPolyline_startSub cmd; AlecPolyline_filter = substring word 2 -1; "")
	#close: if AlecPolyline_points.count < 3 then "Close: from the 3rd point on" else (AlecPolyline_finish closed:true; "")
	#undo: if AlecPolyline_points.count < 2 then "Nothing to undo" else (deleteItem AlecPolyline_points AlecPolyline_points.count; AlecPolyline_unhold(); "")
	#length: if AlecPolyline_points.count < 2 then "Length: after a segment" else (AlecPolyline_unhold(); AlecPolyline_lengthAsked = true; "")
	#world: AlecPolyline_setWorld()
	#perp: AlecPolyline_perp()
	#para: if AlecPolyline_points.count == 0 then "Parallel: after the start point" else AlecPolyline_startSub cmd
	#base: (AlecPolyline_unhold(); AlecPolyline_startSub cmd)
	default: AlecPolyline_startSub cmd
)

-- called by the command line

-- text sent (Enter, Space, an option clicked): "" when taken, else why not. Empty: finish
fn AlecPolyline_send text =
(
	local parsed = AlecPolyline_parse text
	local shown = if AlecPolyline_fromBase != undefined and AlecPolyline_lockDir == undefined and parsed[1] != #command then "from " + text else text
	local why = if (trimLeft text) == "" then (AlecPolyline_finish(); "")
		else if parsed[1] == #command then AlecPolyline_command parsed[2] parsed[3]
		else if AlecPolyline_sub != undefined then "Finish or right click the pick first"
		else if AlecPolyline_fractionAsked then AlecPolyline_setFraction text
		else if parsed[1] == #angle then AlecPolyline_lock parsed[2]
		else if AlecPolyline_lengthAsked and parsed[1] != #distance then "Length: a number or a click"
		else
		(
			local base = AlecPolyline_holdFrom()
			local c = AlecPolyline_cursor
			local dir = if base == undefined then undefined else AlecPolyline_heldDir (if c == undefined then undefined else c - base)
			local p = AlecPolyline_resolve parsed base c AlecPolyline_options.mode dir:dir
			if isKindOf p String then p else AlecPolyline_add p
		)
	if why == "" do AlecPolyline_last = shown
	if AlecPolyline_running do AlecPolyline_retrack()
	why
)

-- 2D, 2.5D or 3D (#twoD, #twoFiveD, #threeD)
fn AlecPolyline_setMode mode =
(
	AlecPolyline_options.mode = mode
	AlecTools_rememberSettings "Polyline" AlecPolyline_options
	AlecPolyline_retrack()
)

-- Ortho, Polar on or off (one turns the other off); the Polar step (degrees) turns Polar on
fn AlecPolyline_setOrtho state =
(
	AlecPolyline_options.ortho = state
	if state do AlecPolyline_options.polar = false
	AlecTools_rememberSettings "Polyline" AlecPolyline_options
	AlecPolyline_retrack()
)

fn AlecPolyline_setPolar state =
(
	AlecPolyline_options.polar = state
	if state do AlecPolyline_options.ortho = false
	AlecTools_rememberSettings "Polyline" AlecPolyline_options
	AlecPolyline_retrack()
)

-- the item after now in items, the first after the last
fn AlecPolyline_after items now = items[(mod (findItem items now) items.count) + 1]

-- D: 2D, 2.5D, 3D in turn
fn AlecPolyline_nextMode = AlecPolyline_setMode (AlecPolyline_after #(#twoD, #twoFiveD, #threeD) AlecPolyline_options.mode)

-- T: the drawing plane Top, Front, Left in turn
fn AlecPolyline_nextPlane = AlecPolyline_setPlane (AlecPolyline_after #(#top, #front, #left) AlecTools_ucsPlane)

-- R: Ortho, then Polar, then free
fn AlecPolyline_nextHeld =
	if AlecPolyline_options.ortho then AlecPolyline_setPolar true
	else if AlecPolyline_options.polar then AlecPolyline_setPolar false
	else AlecPolyline_setOrtho true

-- the Words button: the words line under the bar shown or hidden
fn AlecPolyline_setShowWords state =
(
	AlecPolyline_options.showWords = state
	AlecTools_rememberSettings "Polyline" AlecPolyline_options
)

fn AlecPolyline_setPolarStep step =
(
	AlecPolyline_options.polarStep = step
	AlecPolyline_setPolar true
)

-- right click (on the bar or in a viewport) is Enter, as in AutoCAD: the typed input sent; with none, out of a pick or a held
-- option (L, <a, p, pa, x, f, fr), else finish. Max ends a running tool the same way for Esc, which cancels
fn AlecPolyline_rightClick =
(
	local caddy = python.import "AlecTools_caddy"
	if caddy.key_down caddy.VK_ESCAPE then AlecPolyline_cancel()
	else if (caddy.tell_open "enter_typed") == true then ()
	else if AlecPolyline_sub != undefined or AlecPolyline_asked() != "" then (AlecPolyline_leaveSub(); AlecPolyline_unhold(); AlecPolyline_retrack())
	else AlecPolyline_finish()
)

-- the command line closed: stop the tool
fn AlecPolyline_end =
(
	AlecPolyline_running = false
	if AlecPolyline_toolOn and not AlecPolyline_inToolClick do AlecTools_stopTool()
)

-- the tool

fn AlecPolyline_move viewPt worldPt snapped =
(
	AlecPolyline_track viewPt worldPt snapped
	AlecPolyline_show()
)

fn AlecPolyline_click viewPt worldPt snapped =
(
	AlecPolyline_track viewPt worldPt snapped
	case AlecPolyline_sub of
	(
		#face: AlecPolyline_pickFace viewPt
		#mid: AlecPolyline_pickMid AlecPolyline_cursor
		#fraction: AlecPolyline_pickMid AlecPolyline_cursor
		#base: AlecPolyline_pickFrom AlecPolyline_cursor
		#bbox: AlecPolyline_pickBBox viewPt
		#para: AlecPolyline_pickPara viewPt
		#ext: AlecPolyline_pickExt viewPt
		#int: AlecPolyline_pickInt viewPt AlecPolyline_cursor snapped
		#filter: AlecPolyline_pickFilter AlecPolyline_cursor
		#three: AlecPolyline_pickThree (if snapped then worldPt else AlecTools_ucsPlanePoint (AlecTools_ucsDrawFrame through:(AlecPolyline_lastPoint())) viewPt worldPt false)
		default: (
			local why = AlecPolyline_add AlecPolyline_cursor
			if why != "" do AlecTools_hint why
		)
	)
	if AlecPolyline_running do AlecPolyline_retrack()
)

fn AlecPolyline_toolClick viewPt worldPt snapped =
(
	AlecPolyline_inToolClick = true
	try (AlecPolyline_click viewPt worldPt snapped)
	catch (AlecPolyline_inToolClick = false; throw())
	AlecPolyline_inToolClick = false
	if AlecPolyline_running do (python.import "AlecTools_caddy").tell_open "take_keys"
)

tool AlecPolyline_tool
(
	on start do
	(
		AlecPolyline_toolOn = true
		AlecTools_beginOverlayTool AlecPolyline_draw undefined
		AlecPolyline_retrack()
	)
	on freeMove do if not (AlecTools_overCaddy()) do AlecTools_atCursor AlecPolyline_move worldPoint
	on mouseMove clickno do if not (AlecTools_overCaddy()) do AlecTools_atCursor AlecPolyline_move worldPoint
	-- first click comes twice (press, release): skip the release
	on mousePoint clickno do if clickno != 2 do
	(
		if AlecTools_caddyClick() == undefined do AlecTools_atCursor AlecPolyline_toolClick worldPoint
		AlecPolyline_restart = AlecPolyline_running
		#stop
	)
	on stop do
	(
		AlecPolyline_toolOn = false
		AlecTools_caddyStopAsked = false
		AlecTools_endOverlayTool()
	)
)

-- the tool, started again after each click until the command line closes; it starts once the mouse buttons are up
fn AlecPolyline_loop =
(
	local caddy = python.import "AlecTools_caddy"
	while AlecPolyline_running do
	(
		while (caddy.button_down caddy.VK_LBUTTON) or (caddy.button_down caddy.VK_RBUTTON) do sleep 0.01
		AlecPolyline_restart = false
		startTool AlecPolyline_tool snap:#3D prompt:"Polyline"
		if AlecPolyline_running and not AlecPolyline_restart do AlecPolyline_rightClick()
	)
)

-- a new line, no points yet
fn AlecPolyline_reset =
(
	AlecPolyline_options = AlecTools_recallSettings "Polyline" (AlecPolyline_Settings())
	AlecPolyline_points = #()
	AlecPolyline_frame = undefined
	AlecPolyline_cursor = undefined
	AlecPolyline_snap = undefined
	AlecPolyline_mouse = undefined
	AlecPolyline_last = ""
	AlecPolyline_ray = undefined
	AlecPolyline_unhold()
	AlecPolyline_leaveSub()
)

fn AlecPolyline_run =
(
	AlecTools_closeCaddy()
	AlecPolyline_reset()
	AlecTools_ucsSetPlane #top
	AlecTools_runPython "create/polylineCaddy.py"
	AlecPolyline_running = true
	-- Max's snap marker is hidden while the tool runs: it draws its own
	AlecTools_withSnaps AlecPolyline_loop ownMark:true
	AlecTools_freePick()
	AlecPolyline_leaveSub()
	AlecPolyline_overlay = undefined
)
