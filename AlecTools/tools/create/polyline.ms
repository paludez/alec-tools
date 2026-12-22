-- Create - Polyline: AutoCAD's PLINE in Max. A command line along the bottom of the active viewport (polylineCaddy.py) and the mouse
-- build one Editable Spline of straight segments, made once at the end in one undo.
--   Points: a click (snaps: S), or typed + Enter / Space: 10 (that far toward the mouse), 10,15 absolute in the drawing plane
--   (Front: the UCS's X and Z), 10,15,5 absolute in the UCS, @10,15[,5] the same from the last point, @10<45 relative polar
--   (degrees from the plane's X, counterclockwise), 10<45 polar from the UCS origin.
--   The start point: a click or coordinates. <45 + Enter: angle lock (the next point at 45 degrees, a number or a click gives how far).
--   Length button: the last segment continued by a number or a click. Keys, at once on an empty box: C close (from the 3rd point),
--   U undo a point (back to the start point), W UCS world, E UCS from a face, N UCS from 3 points, T the drawing plane Top, Front,
--   Left of the UCS in turn, through the last point, R Ortho, Polar, free in turn, D 2D, 2.5D, 3D in turn, Z the Point menu.
--   Point options, typed words + Enter (AlecPolyline_words): m halfway between 2 clicks, f From a base point (then @x,y or @d<a),
--   bb the center of an object's bounds, p perpendicular to the last segment, pa parallel to a line (an edge, a straight spline
--   segment or 2 points, as for i, x, pp), pp the foot of the perpendicular onto a line, ac a circle's center by 3+ clicks, av the
--   average of clicks (both: Enter or right click), fc the center of a clicked face,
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
-- The UCS and the drawing plane are the create tools' (lib/ucs/planeUcs.ms). The typed points, the point options, the drawing and
-- what the command line calls are shared (lib/typedPoint.ms, lib/typedPointOptions.ms, state in AlecTools_pt); this file holds the
-- line and its commands (C, L, U, p); the viewport tool is lib/typedPointTool.ms.

AlecTools_closeCaddy()

-- command keys: #(letter, command)
global AlecPolyline_commands = #(#("c", #close), #("l", #length), #("u", #undo))
-- point options: the shared ones (lib/typedPoint.ms) and p, before pa
global AlecPolyline_words = AlecTools_ptWords + #()
insertItem #("p", #perp, "Perp", "Perpendicular", 2) AlecPolyline_words ((for i = 1 to AlecPolyline_words.count where AlecPolyline_words[i][2] == #para collect i)[1])

global AlecPolyline_frame = undefined      -- the object's pivot: the drawing plane at the start point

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

-- Esc, Cancel: nothing made
fn AlecPolyline_cancel =
(
	AlecTools_pt.running = false
	AlecTools_closeCaddy()
)

-- finish: the line made (2 points at least, one undo) and selected; the command line closes
fn AlecPolyline_finish closed:false =
(
	if AlecTools_pt.points.count >= 2 do
		undo "Create - Polyline" on select (AlecPolyline_build AlecTools_pt.points AlecPolyline_frame closed)
	AlecPolyline_cancel()
)

-- p added; "" when taken, else why not. The start point sets the object's frame
fn AlecPolyline_add p =
(
	local last = AlecTools_ptLastPoint()
	if last != undefined and distance p last < AlecTools_tiny then "The same point as the last"
	else
	(
		if last == undefined do AlecPolyline_frame = AlecTools_ucsDrawFrame through:p
		append AlecTools_pt.points p
		AlecTools_ptUnhold()
		""
	)
)

-- p: the next segment at 90 degrees to the last, in the drawing plane; "" when taken, else why not
fn AlecPolyline_perp =
(
	local pts = AlecTools_pt.points
	if pts.count < 2 then "Perpendicular: after a segment"
	else
	(
		local last = pts[pts.count]
		local d = cross (AlecTools_ucsDrawFrame through:last).row3 (normalize (last - pts[pts.count - 1]))
		if length d < AlecTools_tiny then "Perpendicular: the last segment is across the drawing plane"
		else AlecTools_ptHoldDir (normalize d) "Perpendicular"
	)
)

-- Polyline's commands, the rest shared; "" when done, else why not; word: as typed (the filters)
fn AlecPolyline_command cmd word = case cmd of
(
	#close: if AlecTools_pt.points.count < 3 then "Close: from the 3rd point on" else (AlecPolyline_finish closed:true; "")
	#undo: if AlecTools_pt.points.count < 2 then "Nothing to undo" else (deleteItem AlecTools_pt.points AlecTools_pt.points.count; AlecTools_ptUnhold(); "")
	#length: if AlecTools_pt.points.count < 2 then "Length: after a segment" else (AlecTools_ptUnhold(); AlecTools_pt.lengthAsked = true; "")
	#perp: AlecPolyline_perp()
	default: AlecTools_ptCommand cmd word
)


-- a new line, no points yet: the shared state set up for Polyline
fn AlecPolyline_reset =
(
	AlecTools_pt = AlecTools_PointState name:"Polyline" commands:AlecPolyline_commands words:AlecPolyline_words \
		addFn:AlecPolyline_add commandFn:AlecPolyline_command finishFn:AlecPolyline_finish cancelFn:AlecPolyline_cancel
	AlecTools_pt.options = AlecTools_recallSettings "Polyline" (AlecTools_PointSettings())
	AlecPolyline_frame = undefined
	AlecTools_ptLeaveSub()
)

fn AlecPolyline_run =
(
	AlecTools_closeCaddy()
	AlecPolyline_reset()
	AlecTools_ucsSetPlane #top
	AlecTools_ptRun "create/polylineCaddy.py"
)
