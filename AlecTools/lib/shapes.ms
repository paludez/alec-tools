-- Create tools (tools/create/createBox.ms: Box, Plane, Rectangle; tools/create/createCylinder.ms: Cylinder, Sphere, Circle): one parametric
-- object built as a live state that every key and caddy action edits. A tool gives the shape structs of its types; the clicks, UCS,
-- picks, pivot, types and the tool are here.
--   UCS (kept for this Max session, shared by the tools): F a face, D 3 points, R world. Align X / Y / Z: 2 clicks set that axis.
--   Steps: origin A, the base, the height when the shape needs one; then the object is defined and still editable. Q moves the origin.
--   Origin also from picks: M the middle of 2 clicks, I the intersection of 2 lines (4 clicks); after A they move it.
--   Typed sizes hold and can be changed at any step (typed negative: the minus side); Alt+X / Y / Z = 2 clicks, their distance.
--   E: the next type, at any step (the last one of each tool is kept until Alec Tools reloads). W: the even toggle, H: half (a sphere).
--   A height step skipped by W, by a flat type or by a typed height comes back when it is needed again.
--   T: a round shape's base mode, cycled: Center (A, the radius), 2P (A and the base click are the ends of a diameter), 3P (the
--   circle through A and 2 more clicks, in their plane), TTR / TTT (tangent to 2 lines with a radius from the mouse or typed, or
--   to 3 lines; in the UCS plane through the first line; a line is an edge or a straight spline segment near the mouse, else
--   2 clicks); a rectangular one's center mode (A is the middle).
--   O: a round shape's first size box is the diameter (D) instead of the radius (R), in every base mode.
--   A AutoGrid (before the origin): the base on the face under the mouse. Pick points not on a snap lie on the object's plane.
--   Pivot (from A on): B base center, C center, V pick one of the shape's places; as a fraction of the shape's box (its corners).
--   A picked pivot is the origin too: A moves to it, the object stays, sizes grow from it.
--   Defined: right click or Enter = make it and end; N = make it and start the next one (typed sizes clear except the shape's
--   keptSizes). A left click does nothing. Not with a size of 0.
--   Right click: leave a sub-mode, before the object is defined cancel. Esc: cancel, also in a sub-mode.
-- A shape struct has: name (its type), caddy (its .py), baseText (the prompt of the base step), sizeCount (size boxes), shared (how
--   many of them mean the same in the tool's other types), held (its typed sizes while another type is on), keptSizes, flat (no
--   height; its pivot center is the base's), hasDiameter (a round shape: its sizeNow gives the radius in x, through
--   AlecTools_createRadius; it has the base modes and R / D) and
--   sizeNow() (from the globals clicked, typed, even, half), fromBase p (clicked from a point of the base plane), baseOk s,
--   sizeOk s (every size above 0), needsHeight(), heightAnchor s (not on a flat shape: the point the height is read above),
--   corners s (two opposite corners of its box, in the frame), pivotFracs(), segs() (its segments array), measured i d (Alt+axis i
--   measured d: #(size index, value)), fieldValues s (the caddy's live sizes), overlay ov s f (its drawing), make s (the object,
--   in the frame), signedAxes (1 on the axes whose size has a side: there a picked far end becomes the near one).
-- Named to load after overlay.ms, nodes.ms and settings.ms: a function here compiled before them called an undefined AlecTools_Overlay.

-- kept for this scene
struct AlecTools_CreateSettings (autoGrid = false, diameter = false, centered = false, baseMode = #center)
global AlecTools_createBaseModes = #(#center, #twoP, #threeP, #ttr, #ttt)
global AlecTools_createLinePixels = 15         -- TTR / TTT: an edge or spline segment this near the mouse is picked
global AlecTools_createOptions = AlecTools_CreateSettings()

-- kept for the session
global AlecTools_createUcs = matrix3 1

-- the type each tool used last, by the name of its first type
global AlecTools_createLastType = Dictionary #string

-- the state
global AlecTools_createShapes = undefined      -- the shapes of the tool running, one per type
global AlecTools_createShape = undefined       -- the shape of the type in use
global AlecTools_createStep = #corner          -- #corner (no A), #base (A), #height (A, base), #defined
global AlecTools_createFrame = undefined       -- UCS axes in rows 1-3, A in row4
global AlecTools_createShift = [0, 0, 0]       -- 2P, base step: the shape's center from A, in the frame
global AlecTools_createBasePoints = #()        -- 3P, base step: the points clicked after A (world)
global AlecTools_createCircle = undefined      -- 3P, TTR, TTT, base step: #(center, radius, normal) for the mouse
global AlecTools_createLines = #()             -- TTR / TTT: the lines picked, #(a, b) each (world)
global AlecTools_createLinePoint = undefined   -- TTR / TTT: the first point of a line of 2 clicks
global AlecTools_createHoverLine = undefined   -- TTR / TTT: the edge or spline segment under the mouse
global AlecTools_createClicked = [0, 0, 0]     -- from the mouse and clicks: x, y on the base, z the height
global AlecTools_createTyped = #()             -- typed sizes, one per size box, undefined = mouse
global AlecTools_createPivot = [0.5, 0.5, 0]   -- pivot as a fraction of the shape's box
global AlecTools_createByPivot = false         -- the pivot was picked: it is the origin too
global AlecTools_createEven = false            -- W
global AlecTools_createHalf = false            -- H

-- sub-mode: undefined, #axis, #measure, #mid (2 clicks), #three (3 clicks), #cross (4 clicks), #face, #moveA, #pivot (1 click)
global AlecTools_createSub = undefined
global AlecTools_createSubAxis = 1             -- 1 X, 2 Y, 3 Z
global AlecTools_createSubPoints = #()         -- points clicked so far
global AlecTools_createHoverPivot = undefined  -- pivot fraction under the mouse
global AlecTools_createFaceHit = undefined     -- the surface under the mouse at the last move that cast a ray
global AlecTools_createSnapsWere = undefined   -- snaps before a pick turned them off

global AlecTools_createMouse = undefined       -- #(viewPoint, worldPoint, snapped)
global AlecTools_createHoverFrame = undefined  -- frame shown at the mouse (before A, picking a face)
global AlecTools_createOverlay = undefined
global AlecTools_createRunning = false         -- caddy open
global AlecTools_createToolOn = false          -- startTool running
global AlecTools_createInToolClick = false     -- during the tool's own click (it returns #stop itself)
-- every click ends the tool and starts it again: a running tool holds the mouse after its first click, the caddy would get none
global AlecTools_createRestart = false
global AlecTools_createLooping = false         -- AlecTools_createRun is running a tool
global AlecTools_createNext = undefined        -- #(shapes, type) to start once the running tool ends (a create macro was run)

-- math

-- v made perpendicular to n, normalized; undefined if v is along n
fn AlecTools_createOrth v n =
(
	local p = v - n * (dot v n)
	if length p < AlecTools_tiny then undefined else normalize p
)

-- axes with axis i set to d; the others turn as little as possible, right-handed
fn AlecTools_createWithAxis axes i d =
(
	d = normalize d
	local x = axes[1]
	local y = axes[2]
	local z = axes[3]
	case i of
	(
		1: (
			x = d
			z = AlecTools_createOrth z x
			if z == undefined then (y = AlecTools_createOrth y x; z = cross x y) else y = cross z x
		)
		2: (
			y = d
			z = AlecTools_createOrth z y
			if z == undefined then (x = AlecTools_createOrth x y; z = cross x y) else x = cross y z
		)
		3: (
			z = d
			x = AlecTools_createOrth x z
			if x == undefined then (y = AlecTools_createOrth y z; x = cross y z) else y = cross z x
		)
	)
	#(x, y, z)
)

fn AlecTools_createAxesOf m = #(m.row1, m.row2, m.row3)

fn AlecTools_createFrameOf axes origin = matrix3 axes[1] axes[2] axes[3] origin

-- typed size: negative as typed, else on the mouse's side
fn AlecTools_createSigned typed live = if typed == undefined then live else if typed < 0 or live >= 0 then typed else -typed

fn AlecTools_createSizeNow = AlecTools_createShape.sizeNow()

-- the first size box is the diameter (O), on a shape that has it
fn AlecTools_createByDiameter = AlecTools_createShape.hasDiameter and AlecTools_createOptions.diameter

-- the base mode: #center, #twoP, #threeP on a round shape, else #center
fn AlecTools_createBaseMode = if AlecTools_createShape.hasDiameter then AlecTools_createOptions.baseMode else #center

-- 2P clicking: not from a picked origin (that one gives the diameter from the side)
fn AlecTools_createByTwoP = AlecTools_createBaseMode() == #twoP and not AlecTools_createByPivot

fn AlecTools_createByThreeP = AlecTools_createBaseMode() == #threeP

-- TTR or TTT: the base from lines
fn AlecTools_createByTangent = findItem #(#ttr, #ttt) (AlecTools_createBaseMode()) > 0

fn AlecTools_createLinesNeeded = if AlecTools_createBaseMode() == #ttt then 3 else 2

-- the base step's circle comes from the mouse alone (3P, TTR, TTT)
fn AlecTools_createByCircle = AlecTools_createByThreeP() or AlecTools_createByTangent()

-- a round shape's radius: the first size box typed (a diameter in diameter mode), else live
fn AlecTools_createRadius live =
(
	local t = AlecTools_createTyped[1]
	if t == undefined then live else (abs t) / (if AlecTools_createByDiameter() then 2.0 else 1.0)
)

-- what the first size box of a round shape shows for radius r
fn AlecTools_createRadiusShown r = if AlecTools_createByDiameter() then 2 * r else r

-- the origin set by a pick: A when it is not set yet (on the UCS's axes), else A moved there. TTR / TTT start from lines, not A
fn AlecTools_createSetOrigin p =
(
	if AlecTools_createStep == #corner and AlecTools_createByTangent() then AlecTools_hint "TTR / TTT: click the lines"
	else if AlecTools_createStep == #corner then
	(
		AlecTools_createFrame = AlecTools_createFrameOf (AlecTools_createAxesOf AlecTools_createUcs) p
		AlecTools_createClicked = [0, 0, 0]
		AlecTools_createStep = #base
	)
	else AlecTools_createFrame = AlecTools_createFrameOf (AlecTools_createAxesOf AlecTools_createFrame) p
)

-- the middle of the closest points of the lines p1 p2 and p3 p4, undefined when they are parallel
fn AlecTools_createCrossing p1 p2 p3 p4 =
(
	local c = AlecTools_closestOnLines p1 p2 p3 p4
	if c == undefined then undefined else (c[1] + c[2]) / 2
)

-- the point of pivot fraction frac, in the frame
fn AlecTools_createPivotAt frac s =
(
	local c = AlecTools_createShape.corners s
	c[1] + frac * (c[2] - c[1])
)

-- the frame the shape is drawn and made in: moved so a picked pivot is on A, else to the center while a diameter is being clicked;
-- while 3P points are clicked, on their circle (the axes turned onto its plane)
fn AlecTools_createBody =
(
	local c = AlecTools_createCircle
	if c != undefined then AlecTools_createFrameOf (AlecTools_createWithAxis (AlecTools_createAxesOf AlecTools_createFrame) 3 c[3]) c[1]
	else
	(
		local shift = AlecTools_createShift
		if AlecTools_createByPivot do shift = -(AlecTools_createPivotAt AlecTools_createPivot (AlecTools_createSizeNow()))
		AlecTools_createFrameOf (AlecTools_createAxesOf AlecTools_createFrame) (shift * AlecTools_createFrame)
	)
)

-- no 2P, 3P, TTR or TTT base left half clicked
fn AlecTools_createClearBase =
(
	AlecTools_createShift = [0, 0, 0]
	AlecTools_createBasePoints = #()
	AlecTools_createCircle = undefined
	AlecTools_createLines = #()
	AlecTools_createLinePoint = undefined
	AlecTools_createHoverLine = undefined
)

-- the diameter or the 3P circle clicked so far becomes the frame: A at the center (a picked origin stays)
fn AlecTools_createSettle = if not AlecTools_createByPivot do
(
	AlecTools_createFrame = AlecTools_createBody()
	AlecTools_createClearBase()
)

-- 3P, base step: the circle through A, the points clicked and p, its normal on the side of the frame's Z; with only A, the
-- circle whose diameter is A p, in the frame's plane
fn AlecTools_createThreePCircle p =
(
	local a = AlecTools_createFrame.row4
	local pts = #(a) + AlecTools_createBasePoints + #(p)
	local z = AlecTools_createFrame.row3
	if pts.count == 2 then (if distance a p < AlecTools_tiny then undefined else #((a + p) / 2, (distance a p) / 2, z))
	else
	(
		local c = AlecTools_circle3P pts[1] pts[2] pts[3]
		if c != undefined and dot c[3] z < 0 do c[3] = -c[3]
		c
	)
)

-- TTR / TTT, base step: the circle tangent to the lines picked (seen in the frame's plane) chosen by p; TTR with a typed radius
fn AlecTools_createTangentCircle p =
(
	local f = AlecTools_createFrame
	local inv = inverse f
	local eqs = #()
	for l in AlecTools_createLines do append eqs (AlecTools_lineEq (l[1] * inv) (l[2] * inv))
	if findItem eqs undefined > 0 then undefined
	else
	(
		local m = p * inv
		local c = if eqs.count == 3 then AlecTools_circleTanThree eqs[1] eqs[2] eqs[3] m
			else AlecTools_circleTanTwo eqs[1] eqs[2] m (if AlecTools_createTyped[1] == undefined then undefined else AlecTools_createRadius 0)
		if c == undefined then undefined else #(c[1] * f, c[2], f.row3)
	)
)

-- 1 base center, 2 center, 3 other
fn AlecTools_createPivotKind frac = if frac == [0.5, 0.5, 0] then 1 else if frac == [0.5, 0.5, 0.5] then 2 else 3

-- the shape's object in the frame, pivot at AlecTools_createPivot
fn AlecTools_createMake frame s =
(
	local n = AlecTools_createShape.make s
	n.transform = n.transform * frame
	local p = (AlecTools_createPivotAt AlecTools_createPivot s) * frame
	if distance n.pivot p > AlecTools_tiny do n.pivot = p
	n
)

-- where the mouse is

-- the mouse on the frame's XY plane: snapped point projected, else the ray hit
fn AlecTools_createPlanePoint frame viewPt worldPt snapped =
(
	local n = frame.row3
	local o = frame.row4
	local onto = worldPt - n * (dot (worldPt - o) n)
	if snapped then onto
	else
	(
		local r = mapScreenToWorldRay viewPt
		local den = dot r.dir n
		local t = if abs den < 1e-6 then -1 else (dot (o - r.pos) n) / den
		if t <= 0 then onto else r.pos + r.dir * t
	)
)

-- height for the mouse: snapped point, else ray closest to the line up from the shape's anchor
fn AlecTools_createHeightAt frame s viewPt worldPt snapped =
(
	local n = frame.row3
	local o = frame.row4
	if snapped then dot (worldPt - o) n
	else
	(
		local r = mapScreenToWorldRay viewPt
		local up = (AlecTools_createShape.heightAnchor s) * frame
		local c = AlecTools_closestOnLines up (up + n) r.pos (r.pos + r.dir)
		if c == undefined then undefined else dot (c[1] - o) n
	)
)

-- the face under viewPt as a frame (UCS axes turned onto its normal, origin at the hit), or undefined. The ray is cast again only
-- once the mouse moved 2 pixels (AlecTools_hoverMoved)
fn AlecTools_createFaceFrame viewPt =
(
	if AlecTools_hoverMoved viewPt do AlecTools_createFaceHit = AlecTools_surfaceAt viewPt
	local hit = AlecTools_createFaceHit
	if hit == undefined then undefined
	else AlecTools_createFrameOf (AlecTools_createWithAxis (AlecTools_createAxesOf AlecTools_createUcs) 3 hit[2].dir) hit[2].pos
)

-- the plane of the object (the UCS before the origin)
fn AlecTools_createPlane = if AlecTools_createFrame != undefined then AlecTools_createFrame else AlecTools_createUcs

-- a point of a pick: a snapped point as it is, else on the object's plane
fn AlecTools_createPickAt viewPt worldPt snapped =
	if snapped then worldPt else AlecTools_createPlanePoint (AlecTools_createPlane()) viewPt worldPt false

-- frame for A at the mouse on plane's axes: a snapped point as it is, else on plane; with AutoGrid on the face under the mouse
fn AlecTools_createCornerFrame viewPt worldPt snapped plane =
(
	local face = if AlecTools_createOptions.autoGrid then AlecTools_createFaceFrame viewPt else undefined
	local axes = AlecTools_createAxesOf (if face != undefined then face else plane)
	local corner = if snapped then worldPt else if face != undefined then face.row4 else AlecTools_createPlanePoint plane viewPt worldPt false
	AlecTools_createFrameOf axes corner
)

-- the pivot place nearest to viewPt on screen
fn AlecTools_createNearestPivot viewPt =
(
	local s = AlecTools_createSizeNow()
	local best = undefined
	local bestDist = 1e30
	local body = AlecTools_createBody()
	gw.setTransform (matrix3 1)
	for f in AlecTools_createShape.pivotFracs() do
	(
		-- wTransPoint: the mouse's pixels (Y from the top); hTransPoint counts Y from the bottom
		local q = gw.wTransPoint ((AlecTools_createPivotAt f s) * body)
		local d = distance [q.x, q.y] viewPt
		if d < bestDist do (best = f; bestDist = d)
	)
	best
)

-- the drawing, used by the shapes (the drawing itself is in lib/overlay.ms)

-- the size label of size box i at p (world)
fn AlecTools_createLabel ov p name value i = AlecTools_addSizeLabel ov p name value (AlecTools_createTyped[i] != undefined)

-- the label of a round shape's radius r at p: R, or D in diameter mode
fn AlecTools_createRadiusLabel ov p r =
	AlecTools_createLabel ov p (if AlecTools_createByDiameter() then "D" else "R") (AlecTools_createRadiusShown r) 1

-- the pivot, or the pivot places (the one under the mouse in red) while picking
fn AlecTools_createPivotOverlay ov s =
(
	local f = AlecTools_createBody()
	if AlecTools_createSub == #pivot then
	(
		-- a plain loop: "for ... collect" with a function parameter inside raises "Bad free thunk"
		local fracs = AlecTools_createShape.pivotFracs()
		local places = #()
		for p in fracs do append places ((AlecTools_createPivotAt p s) * f)
		AlecTools_addPivotPlaces ov places (findItem fracs AlecTools_createHoverPivot)
	)
	else AlecTools_addPivot ov ((AlecTools_createPivotAt AlecTools_createPivot s) * f)
)

-- the points of a pick and the mouse, joined (the 2 lines of an intersection apart); the distance measured, the origin found
fn AlecTools_createPickOverlay ov =
(
	local m = AlecTools_createMouse
	local points = AlecTools_createSubPoints + (if m != undefined then #(AlecTools_createPickAt m[1] m[2] m[3]) else #())
	local sub = AlecTools_createSub
	local col = if sub == #axis or sub == #measure then AlecTools_axisColors[AlecTools_createSubAxis] else yellow
	AlecTools_addPickPath ov points col gapAt:(if sub == #cross then 3 else 0)
	if sub == #measure and points.count == 2 do AlecTools_addDistanceLabel ov points[1] points[2]
	local found = if sub == #mid and points.count == 2 then (points[1] + points[2]) / 2
		else if sub == #cross and points.count == 4 then AlecTools_createCrossing points[1] points[2] points[3] points[4] else undefined
	if found != undefined do AlecTools_addFoundPoint ov found
)

-- TTR / TTT: the lines picked, the one under the mouse, a line of 2 clicks being clicked
fn AlecTools_createLinesOverlay ov =
(
	for l in AlecTools_createLines do append ov.lines #(l[1], l[2], AlecTools_drawColor)
	if AlecTools_createHoverLine != undefined do append ov.lines #(AlecTools_createHoverLine[1], AlecTools_createHoverLine[2], white)
	local a = AlecTools_createLinePoint
	local m = AlecTools_createMouse
	if a != undefined do
	(
		append ov.points #(a, AlecTools_drawColor)
		if m != undefined do append ov.lines #(a, AlecTools_createPickAt m[1] m[2] m[3], yellow)
	)
)

fn AlecTools_createBuildOverlay =
(
	local ov = AlecTools_Overlay()
	if AlecTools_createStep != #corner do
	(
		local s = AlecTools_createSizeNow()
		AlecTools_createShape.overlay ov s (AlecTools_createBody())
		AlecTools_createPivotOverlay ov s
		if AlecTools_createStep == #base and AlecTools_createByThreeP() do
			for p in #(AlecTools_createFrame.row4) + AlecTools_createBasePoints do append ov.points #(p, AlecTools_drawColor)
	)
	if AlecTools_createByTangent() do AlecTools_createLinesOverlay ov
	if AlecTools_createSubPoints.count > 0 do AlecTools_createPickOverlay ov
	if AlecTools_createSub == #moveA and AlecTools_createHoverFrame != undefined do
		append ov.lines #(AlecTools_createFrame.row4, AlecTools_createHoverFrame.row4, white)
	local mp = AlecTools_createMouse
	if mp != undefined and mp[3] == true do ov.snap = mp[2]
	ov
)

-- the frame at the mouse while it matters, else the object's
fn AlecTools_createShownFrame = if AlecTools_createHoverFrame != undefined then AlecTools_createHoverFrame else AlecTools_createFrame

-- the overlay (its snap square too), then the axes and a square at the origin
fn AlecTools_createDraw =
(
	if AlecTools_createOverlay != undefined do
	(
		AlecTools_drawOverlay AlecTools_createOverlay
		gw.setTransform (matrix3 1)
		local m = AlecTools_createShownFrame()
		if m != undefined do AlecTools_drawFrame m
		gw.enlargeUpdateRect #whole
		gw.updateScreen()
	)
)

fn AlecTools_createStepPrompt =
(
	local head = "Create " + AlecTools_createShape.name + ": "
	local pivot = if AlecTools_createShape.flat then "C / V = pivot" else "B / C / V = pivot"
	case AlecTools_createStep of
	(
		#corner: if AlecTools_createByTangent() then head + (toUpper (AlecTools_createBaseMode() as string)) + ", " + \
				(if AlecTools_createLinePoint != undefined then "click the line's second point | right click = drop its first point"
				else "click line " + (AlecTools_createLines.count + 1) as string + " of " + (AlecTools_createLinesNeeded()) as string + \
					": an edge or straight spline segment (white), or 2 points | right click = cancel")
			else head + "click the origin | AutoGrid " + (if AlecTools_createOptions.autoGrid then "on" else "off") + " | right click = cancel"
		#base: (
			local text = if AlecTools_createBaseMode() == #ttr then "TTR, move to the circle you want (R from the mouse, or typed), click"
				else if AlecTools_createBaseMode() == #ttt then "TTT, move into the circle you want, click"
				else if AlecTools_createByThreeP() then "3P, click point " + (AlecTools_createBasePoints.count + 2) as string + " of 3"
				else if AlecTools_createByTwoP() then "click the other end of the diameter" else AlecTools_createShape.baseText
			head + text + ", or Enter | " + pivot + " | right click = cancel"
		)
		#height: head + "click the height, or Enter | " + pivot + " | right click = cancel"
		default: head + "edit, then right click or Enter = make it | N = make it and start a new one | Esc = cancel"
	)
)

fn AlecTools_createPrompt =
(
	local head = "Create " + AlecTools_createShape.name + ": "
	local axisName = #("X", "Y", "Z")[AlecTools_createSubAxis]
	local measured = if AlecTools_createSubAxis == 3 and AlecTools_createShape.name == "Rectangle" then "Rad" else axisName
	local point = (AlecTools_createSubPoints.count + 1) as string
	case AlecTools_createSub of
	(
		#axis: head + axisName + " axis, click point " + point + " of 2 | right click = back"
		#measure: head + "measure " + measured + ", click point " + point + " of 2 | right click = back"
		#three: head + "UCS, click point " + point + " of 3 (origin, X, plane) | right click = back"
		#mid: head + "origin in the middle, click point " + point + " of 2 | right click = back"
		#cross: head + "origin at the intersection, click point " + point + " of 4 (2 lines) | right click = back"
		#face: head + "UCS, click a face | right click = back"
		#moveA: head + "click the new origin | right click = back"
		#pivot: head + "click the pivot | right click = back"
		default: AlecTools_createStepPrompt()
	)
)

-- the caddy's state: live sizes, step, sub-mode, pivot kind (1 base, 2 center, 3 picked)
fn AlecTools_createShow =
(
	AlecTools_createOverlay = AlecTools_createBuildOverlay()
	local text = AlecTools_createPrompt()
	replacePrompt text
	local caddy = python.import "AlecTools_caddy"
	local head = (filterString text "|")[1]
	caddy.show_result head
	-- toLower: a name as string keeps the spelling Max met first (#mid gave "Mid")
	local sub = if AlecTools_createSub == undefined then "" else toLower (AlecTools_createSub as string)
	caddy.tell_open "show_state" (AlecTools_createShape.fieldValues (AlecTools_createSizeNow())) (toLower (AlecTools_createStep as string)) sub \
		AlecTools_createSubAxis (AlecTools_createPivotKind AlecTools_createPivot)
	redrawViews()
)

-- the state changes

fn AlecTools_createReset =
(
	AlecTools_createStep = #corner
	AlecTools_createFrame = undefined
	AlecTools_createClearBase()
	AlecTools_createClicked = [0, 0, 0]
	AlecTools_createTyped = for i = 1 to AlecTools_createShape.sizeCount collect undefined
	AlecTools_createPivot = [0.5, 0.5, 0]
	AlecTools_createByPivot = false
	AlecTools_createEven = false
	AlecTools_createHalf = false
	AlecTools_createSub = undefined
	AlecTools_createSubPoints = #()
	AlecTools_createSnapsWere = undefined
	AlecTools_createMouse = undefined
	AlecTools_createHoverFrame = undefined
	AlecTools_createHoverPivot = undefined
	AlecTools_createFaceHit = undefined
)

-- out of a sub-mode, snaps back after a pick that turned them off
fn AlecTools_createLeaveSub =
(
	if AlecTools_createSnapsWere != undefined do snapMode.active = AlecTools_createSnapsWere
	AlecTools_createSnapsWere = undefined
	AlecTools_createSub = undefined
	AlecTools_createSubPoints = #()
)

-- a new UCS; the object takes its axes and keeps A
fn AlecTools_createSetUcs m =
(
	AlecTools_createUcs = m
	if AlecTools_createFrame != undefined do
		AlecTools_createFrame = AlecTools_createFrameOf (AlecTools_createAxesOf m) AlecTools_createFrame.row4
)

-- back to the origin step for the next object; the type, pivot and toggles stay
fn AlecTools_createNextObject =
(
	AlecTools_createStep = #corner
	AlecTools_createFrame = undefined
	AlecTools_createClearBase()
	AlecTools_createClicked = [0, 0, 0]
	local caddy = python.import "AlecTools_caddy"
	local kept = AlecTools_createShape.keptSizes
	for s in AlecTools_createShapes do s.held = #()
	for i = 1 to AlecTools_createShape.sizeCount where findItem kept i == 0 do
	(
		AlecTools_createTyped[i] = undefined
		caddy.tell_open "clear_size" (i - 1)
	)
)

-- the object is made (one undo), selected; the tool ends, or goes on with the next one (goOn). Not with a size of 0
fn AlecTools_createCommit goOn:false =
(
	local s = AlecTools_createSizeNow()
	if not (AlecTools_createShape.sizeOk s) then AlecTools_hint "A size is 0: type it or move the mouse"
	else
	(
		-- the label as a variable: a parenthesized expression there is read as the on / off
		local label = "Create " + AlecTools_createShape.name
		undo label on select (AlecTools_createMake (AlecTools_createBody()) s)
		if goOn then AlecTools_createNextObject()
		else
		(
			AlecTools_createRunning = false
			AlecTools_closeCaddy()
		)
	)
)

-- the next step: the base fixed (straight to defined when the shape needs no height), the height fixed, or the object made
fn AlecTools_createAdvance =
(
	local s = AlecTools_createSizeNow()
	case AlecTools_createStep of
	(
		#base: if AlecTools_createByThreeP() and AlecTools_createBasePoints.count == 0 then AlecTools_hint "3P: click 3 points"
			else if AlecTools_createByThreeP() and AlecTools_createCircle == undefined then AlecTools_hint "The 3 points are on one line"
			else if AlecTools_createByTangent() and AlecTools_createCircle == undefined then AlecTools_hint "No circle touches the lines there"
			else if not (AlecTools_createShape.baseOk s) then AlecTools_hint "The base has no size yet" else (
			AlecTools_createSettle()
			AlecTools_createStep = if AlecTools_createShape.needsHeight() then #height else #defined
		)
		#height: if not (AlecTools_createShape.sizeOk s) then AlecTools_hint "The height is 0: move up, snap or type it" else AlecTools_createStep = #defined
		#defined: AlecTools_createCommit()
		default: ()
	)
)

-- update for the mouse outside a sub-mode
fn AlecTools_createTrackStep viewPt worldPt snapped = case AlecTools_createStep of
(
	#corner: (
		AlecTools_createHoverFrame = AlecTools_createCornerFrame viewPt worldPt snapped AlecTools_createUcs
		AlecTools_createHoverLine = if AlecTools_createByTangent() and AlecTools_createLinePoint == undefined then
			AlecTools_lineAt viewPt AlecTools_createLinePixels else undefined
	)
	#base: (
		local w = AlecTools_createPlanePoint AlecTools_createFrame viewPt worldPt snapped
		local p = w * (inverse AlecTools_createFrame)
		p.z = 0
		if AlecTools_createByTangent() then
		(
			AlecTools_createCircle = AlecTools_createTangentCircle w
			AlecTools_createClicked = [(if AlecTools_createCircle == undefined then 0 else AlecTools_createCircle[2]), 0, 0]
		)
		else if AlecTools_createByThreeP() then
		(
			-- the radius of the circle through the points and the mouse (a snapped point as it is, else on the plane)
			AlecTools_createCircle = AlecTools_createThreePCircle (AlecTools_createPickAt viewPt worldPt snapped)
			AlecTools_createClicked = [(if AlecTools_createCircle == undefined then 0 else AlecTools_createCircle[2]), 0, 0]
		)
		else if AlecTools_createByTwoP() then
		(
			-- the center halfway to the mouse, or a typed radius away toward it
			AlecTools_createClicked = AlecTools_createShape.fromBase (p / 2)
			local dir = if length p < AlecTools_tiny then [1, 0, 0] else normalize p
			AlecTools_createShift = dir * (AlecTools_createSizeNow()).x
		)
		else
		(
			-- no shift left over from diameter mode turned off in this step
			AlecTools_createClicked = AlecTools_createShape.fromBase p
			AlecTools_createShift = [0, 0, 0]
		)
	)
	#height: (
		local body = AlecTools_createBody()
		local h = AlecTools_createHeightAt body (AlecTools_createSizeNow()) viewPt worldPt snapped
		if h != undefined do
		(
			-- read from the body, measured from A; from a middle origin it is half of the height
			h += dot (body.row4 - AlecTools_createFrame.row4) AlecTools_createFrame.row3
			if AlecTools_createByPivot and AlecTools_createPivot.z == 0.5 do h *= 2
			AlecTools_createClicked.z = h
		)
	)
	default: ()
)

-- update for the mouse
fn AlecTools_createTrack viewPt worldPt snapped =
(
	AlecTools_createMouse = #(viewPt, worldPt, snapped)
	AlecTools_createHoverFrame = undefined
	case AlecTools_createSub of
	(
		#pivot: AlecTools_createHoverPivot = AlecTools_createNearestPivot viewPt
		#face: AlecTools_createHoverFrame = AlecTools_createFaceFrame viewPt
		#moveA: AlecTools_createHoverFrame = AlecTools_createFrameOf (AlecTools_createAxesOf AlecTools_createFrame) \
			(AlecTools_createCornerFrame viewPt worldPt snapped AlecTools_createFrame).row4
		undefined: AlecTools_createTrackStep viewPt worldPt snapped
		default: ()
	)
)

-- the last point of a pick: the axis, the size or the 3-point UCS
fn AlecTools_createPointsDone =
(
	local p = AlecTools_createSubPoints
	local i = AlecTools_createSubAxis
	case AlecTools_createSub of
	(
		#measure: (
			local m = AlecTools_createShape.measured i (distance p[1] p[2])
			AlecTools_createTyped[m[1]] = m[2]
			(python.import "AlecTools_caddy").tell_open "set_size" (m[1] - 1) m[2]
		)
		#mid: AlecTools_createSetOrigin ((p[1] + p[2]) / 2)
		#cross: AlecTools_createSetOrigin (AlecTools_createCrossing p[1] p[2] p[3] p[4])
		-- turned from the object's axes (a face's under AutoGrid), the UCS goes through its origin
		#axis: (
			local plane = AlecTools_createPlane()
			AlecTools_createSetUcs (AlecTools_createFrameOf (AlecTools_createWithAxis (AlecTools_createAxesOf plane) i (p[2] - p[1])) plane.row4)
		)
		default: AlecTools_createSetUcs (AlecTools_threePointFrame p[1] p[2] p[3])
	)
	AlecTools_createLeaveSub()
)

-- a point of a pick. Not taken: a point on top of the one before it on its line, the 3rd of a UCS on the line of the first 2,
-- the 4th of an intersection whose lines are parallel
fn AlecTools_createPickPoint p =
(
	local sub = AlecTools_createSub
	local p0 = AlecTools_createSubPoints
	local n = p0.count
	local fine = n == 0 or (sub == #cross and n == 2) or distance p p0[n] >= AlecTools_tiny
	if fine and sub == #three and n == 2 and (AlecTools_threePointFrame p0[1] p0[2] p) == undefined do
	(
		AlecTools_hint "The 3 points are on one line"
		fine = false
	)
	if fine and sub == #cross and n == 3 and (AlecTools_createCrossing p0[1] p0[2] p0[3] p) == undefined do
	(
		AlecTools_hint "The lines are parallel"
		fine = false
	)
	if fine do append AlecTools_createSubPoints p
	local needed = if sub == #three then 3 else if sub == #cross then 4 else 2
	if AlecTools_createSubPoints.count == needed do AlecTools_createPointsDone()
)

-- 3P: the second point, not on top of A
fn AlecTools_createThreePSecond viewPt worldPt snapped =
(
	local p = AlecTools_createPickAt viewPt worldPt snapped
	if distance p AlecTools_createFrame.row4 < AlecTools_tiny then AlecTools_hint "3P: click away from the first point"
	else append AlecTools_createBasePoints p
)

-- TTR / TTT: a line picked (the edge or segment under the mouse) or a point of one of 2 clicks; the last one sets the plane (the
-- UCS's, through the first line) and goes to the base step
fn AlecTools_createPickLine viewPt worldPt snapped =
(
	local p = AlecTools_createPickAt viewPt worldPt snapped
	local a = AlecTools_createLinePoint
	if a != undefined then
	(
		if distance p a < AlecTools_tiny then AlecTools_hint "Click the line's second point away from its first"
		else
		(
			append AlecTools_createLines #(a, p)
			AlecTools_createLinePoint = undefined
		)
	)
	else if AlecTools_createHoverLine != undefined then append AlecTools_createLines AlecTools_createHoverLine
	else AlecTools_createLinePoint = p
	if AlecTools_createLines.count == AlecTools_createLinesNeeded() do
	(
		AlecTools_createFrame = AlecTools_createFrameOf (AlecTools_createAxesOf AlecTools_createUcs) AlecTools_createLines[1][1]
		AlecTools_createClicked = [0, 0, 0]
		AlecTools_createHoverLine = undefined
		AlecTools_createStep = #base
	)
)

-- a click outside a sub-mode; none on a defined object
fn AlecTools_createStepClick viewPt worldPt snapped = case AlecTools_createStep of
(
	#corner: if AlecTools_createByTangent() then AlecTools_createPickLine viewPt worldPt snapped else (
		AlecTools_createFrame = AlecTools_createCornerFrame viewPt worldPt snapped AlecTools_createUcs
		AlecTools_createClicked = [0, 0, 0]
		AlecTools_createStep = #base
	)
	#defined: ()
	#base: if AlecTools_createByThreeP() and AlecTools_createBasePoints.count == 0 then AlecTools_createThreePSecond viewPt worldPt snapped
		else AlecTools_createAdvance()
	default: AlecTools_createAdvance()
)

-- the pivot picked at fraction frac, now the origin: A moves to it, the object stays. A far end on an axis with a side
-- becomes the near one, the size turning to the other side
fn AlecTools_createAnchor frac =
(
	-- no object yet when a type changes before the origin
	local placed = AlecTools_createStep != #corner
	local s = AlecTools_createSizeNow()
	local c = AlecTools_createShape.corners s
	local d = c[2] - c[1]
	if placed do
		AlecTools_createFrame = AlecTools_createFrameOf (AlecTools_createAxesOf AlecTools_createFrame) \
			((AlecTools_createPivotAt frac s) * AlecTools_createBody())
	local f = frac * 1
	local clicked = AlecTools_createClicked * 1
	for i = 1 to 3 where AlecTools_createShape.signedAxes[i] == 1 and f[i] == 1 do
	(
		f[i] = 0
		if placed do
		(
			clicked[i] = -d[i]
			local j = (AlecTools_createShape.measured i 0)[1]
			local t = AlecTools_createTyped[j]
			if t != undefined do
			(
				AlecTools_createTyped[j] = abs t
				(python.import "AlecTools_caddy").tell_open "set_size" (j - 1) (abs t)
			)
		)
	)
	AlecTools_createClicked = clicked
	AlecTools_createShift = [0, 0, 0]
	AlecTools_createPivot = f
	AlecTools_createByPivot = true
)

-- a click in a sub-mode
fn AlecTools_createSubClick viewPt worldPt snapped = case AlecTools_createSub of
(
	#pivot: if AlecTools_createHoverPivot != undefined do (AlecTools_createAnchor AlecTools_createHoverPivot; AlecTools_createLeaveSub())
	#face: (
		local m = AlecTools_createFaceFrame viewPt
		if m == undefined then AlecTools_hint "No face there" else (AlecTools_createSetUcs m; AlecTools_createLeaveSub())
	)
	#moveA: (
		AlecTools_createFrame = AlecTools_createHoverFrame
		AlecTools_createLeaveSub()
	)
	default: AlecTools_createPickPoint (AlecTools_createPickAt viewPt worldPt snapped)
)

-- a click
fn AlecTools_createClick viewPt worldPt snapped =
(
	AlecTools_createTrack viewPt worldPt snapped
	if AlecTools_createSub == undefined then AlecTools_createStepClick viewPt worldPt snapped
	else AlecTools_createSubClick viewPt worldPt snapped
	if AlecTools_createRunning do
	(
		AlecTools_createTrack viewPt worldPt snapped
		AlecTools_createShow()
	)
)

-- update at the last mouse position
fn AlecTools_createRetrack =
(
	local m = AlecTools_createMouse
	if m != undefined do AlecTools_createTrack m[1] m[2] m[3]
	AlecTools_createShow()
)

-- called by the caddy

-- back to the height step when the shape needs it again and its height was never clicked (W / E off, a typed height cleared)
fn AlecTools_createHeightBack =
	if AlecTools_createStep == #defined and AlecTools_createShape.needsHeight() and abs AlecTools_createClicked.z < AlecTools_tiny do
		AlecTools_createStep = #height

-- typed size i (a size box, from 1), undefined = cleared; any step
fn AlecTools_createType i value =
(
	AlecTools_createTyped[i] = value
	AlecTools_createHeightBack()
	AlecTools_createRetrack()
)

-- Enter: the next step
fn AlecTools_createEnter =
(
	if AlecTools_createSub == undefined do AlecTools_createAdvance()
	if AlecTools_createRunning do AlecTools_createRetrack()
)

-- true while a sub-mode runs, and then says so: the other keys wait for it
fn AlecTools_createBusy =
(
	local busy = AlecTools_createSub != undefined
	if busy do AlecTools_hint "Finish or right click the pick first"
	busy
)

-- a sub-mode; not inside another one. noSnaps: a pick on the real mouse
fn AlecTools_createStartSub kind axis:1 noSnaps:false =
(
	if not (AlecTools_createBusy()) do
	(
		AlecTools_createSub = kind
		AlecTools_createSubAxis = axis
		AlecTools_createSubPoints = #()
		AlecTools_createHoverPivot = undefined
		if noSnaps do
		(
			AlecTools_createSnapsWere = snapMode.active
			snapMode.active = false
		)
		AlecTools_createRetrack()
	)
)

fn AlecTools_createPickAxis i = AlecTools_createStartSub #axis axis:i
fn AlecTools_createMeasure i = AlecTools_createStartSub #measure axis:i
fn AlecTools_createPickFace = AlecTools_createStartSub #face noSnaps:true
fn AlecTools_createPickThree = AlecTools_createStartSub #three
fn AlecTools_createPickMid = AlecTools_createStartSub #mid
fn AlecTools_createPickCross = AlecTools_createStartSub #cross

-- a round shape's base mode. Before the base is set what was clicked of the old one goes (and a picked origin, for 3P); to or
-- from TTR / TTT it starts again from the first click
fn AlecTools_createSetBase mode =
(
	if AlecTools_createShape.hasDiameter and not (AlecTools_createBusy()) do
	(
		local wasTangent = AlecTools_createByTangent()
		AlecTools_createOptions.baseMode = mode
		AlecTools_rememberSettings "Create" AlecTools_createOptions
		if AlecTools_createStep == #corner or AlecTools_createStep == #base do
		(
			AlecTools_createClearBase()
			if mode == #threeP do AlecTools_createByPivot = false
			if AlecTools_createStep == #base and (wasTangent or AlecTools_createByTangent()) do
			(
				AlecTools_createStep = #corner
				AlecTools_createFrame = undefined
				AlecTools_createClicked = [0, 0, 0]
				AlecTools_createByPivot = false
			)
		)
		AlecTools_createRetrack()
	)
)

-- T on a round shape: the next base mode
fn AlecTools_createNextBase =
(
	local modes = AlecTools_createBaseModes
	local i = findItem modes AlecTools_createOptions.baseMode
	AlecTools_createSetBase modes[if i >= modes.count then 1 else i + 1]
)

-- O: the first size box is the diameter, on / off (a round shape); a typed size follows: a radius of 5 becomes a diameter of 10
fn AlecTools_createToggleDiameter =
(
	if AlecTools_createShape.hasDiameter do
	(
		AlecTools_createOptions.diameter = not AlecTools_createOptions.diameter
		AlecTools_rememberSettings "Create" AlecTools_createOptions
		local t = AlecTools_createTyped[1]
		if t != undefined do
		(
			AlecTools_createTyped[1] = if AlecTools_createOptions.diameter then t * 2.0 else t / 2.0
			(python.import "AlecTools_caddy").tell_open "set_size" 0 AlecTools_createTyped[1]
		)
		AlecTools_createRetrack()
	)
)

-- T on a shape drawn from corners: the origin is its middle, on / off; a picked origin is dropped
fn AlecTools_createToggleCenter =
(
	AlecTools_createByPivot = false
	AlecTools_createOptions.centered = not AlecTools_createOptions.centered
	AlecTools_rememberSettings "Create" AlecTools_createOptions
	AlecTools_createRetrack()
)

-- Q: move the origin, once it is set
fn AlecTools_createMoveA = if AlecTools_createStep == #corner then AlecTools_hint "Move origin: after the origin" else AlecTools_createStartSub #moveA

-- after W, H or a type change: a height step the shape no longer needs is skipped, one it needs again comes back
fn AlecTools_createToggled =
(
	if AlecTools_createStep == #height and not (AlecTools_createShape.needsHeight()) do AlecTools_createStep = #defined
	AlecTools_createHeightBack()
	AlecTools_createRetrack()
)

fn AlecTools_createToggleEven =
(
	AlecTools_createEven = not AlecTools_createEven
	AlecTools_createToggled()
)

fn AlecTools_createToggleHalf =
(
	AlecTools_createHalf = not AlecTools_createHalf
	AlecTools_createToggled()
)

fn AlecTools_createShapeNamed typeName = (for s in AlecTools_createShapes where s.name == typeName collect s)[1]

-- another type of the tool: the typed sizes that mean the same stay, the others are each type's own; the pivot stays when the new
-- type has that place; its caddy takes the old one's place
fn AlecTools_createSetType typeName =
(
	local old = AlecTools_createShape
	local target = AlecTools_createShapeNamed typeName
	if not (AlecTools_createBusy()) and target.name != old.name do
	(
		old.held = deepCopy AlecTools_createTyped
		AlecTools_createTyped = for i = 1 to target.sizeCount collect (if i <= target.shared then AlecTools_createTyped[i] else target.held[i])
		AlecTools_createShape = target
		putDictValue AlecTools_createLastType AlecTools_createShapes[1].name typeName
		local p = [AlecTools_createPivot.x, AlecTools_createPivot.y, (if target.flat then 0 else AlecTools_createPivot.z)]
		local has = p == [0.5, 0.5, 0.5] or findItem (target.pivotFracs()) p > 0
		AlecTools_createPivot = if has then p else [0.5, 0.5, 0]
		if not has do AlecTools_createByPivot = false
		if AlecTools_createByPivot do AlecTools_createAnchor p
		(python.import "AlecTools_caddy").tell_open "let_go"
		AlecTools_runPython target.caddy
		AlecTools_createToggled()
	)
)

fn AlecTools_createNextType =
(
	local names = for s in AlecTools_createShapes collect s.name
	local i = findItem names AlecTools_createShape.name
	AlecTools_createSetType names[if i == names.count then 1 else i + 1]
)

-- N: the object made, the next one started
fn AlecTools_createAndNext =
(
	if not (AlecTools_createBusy()) do
	(
		if AlecTools_createStep != #defined then AlecTools_hint "New: after the sizes are set"
		else
		(
			AlecTools_createCommit goOn:true
			if AlecTools_createRunning do AlecTools_createRetrack()
		)
	)
)

-- segments i of the shape (the caddy keeps them in range)
fn AlecTools_createSetSegs i n =
(
	local segs = AlecTools_createShape.segs()
	segs[i] = n
	AlecTools_createRetrack()
)

-- B / C / V (kind 1, 2, 3): once the origin is set
fn AlecTools_createSetPivot kind =
(
	if AlecTools_createStep == #corner then AlecTools_hint "Pivot: after the origin"
	else if AlecTools_createStep == #base and AlecTools_createByCircle() then AlecTools_hint "Pivot: after the circle is set"
	else if kind == 3 then AlecTools_createStartSub #pivot noSnaps:true
	else if not (AlecTools_createBusy()) do
	(
		-- a flat shape's C is the middle of its base
		AlecTools_createAnchor (if kind == 1 or AlecTools_createShape.flat then [0.5, 0.5, 0] else [0.5, 0.5, 0.5])
		AlecTools_createRetrack()
	)
)

-- A: only before the origin
fn AlecTools_createToggleAutoGrid =
(
	if AlecTools_createStep != #corner then AlecTools_hint "AutoGrid: before the origin"
	else
	(
		AlecTools_createOptions.autoGrid = not AlecTools_createOptions.autoGrid
		AlecTools_rememberSettings "Create" AlecTools_createOptions
		AlecTools_createRetrack()
	)
)

-- R: the UCS back to world
fn AlecTools_createResetUcs =
(
	if not (AlecTools_createBusy()) do
	(
		AlecTools_createSetUcs (matrix3 1)
		AlecTools_createRetrack()
	)
)

-- caddy closed: stop the tool
fn AlecTools_createEnd =
(
	AlecTools_createRunning = false
	if AlecTools_createToolOn and not AlecTools_createInToolClick do AlecTools_stopTool()
)

-- the tool

fn AlecTools_createToolClick viewPt worldPt snapped =
(
	AlecTools_createInToolClick = true
	try (AlecTools_createClick viewPt worldPt snapped)
	catch (AlecTools_createInToolClick = false; throw())
	AlecTools_createInToolClick = false
	if AlecTools_createRunning do (python.import "AlecTools_caddy").tell_open "take_keys"
)

tool AlecTools_createTool
(
	on start do
	(
		AlecTools_createToolOn = true
		AlecTools_createOverlay = AlecTools_Overlay()
		AlecTools_beginOverlayTool AlecTools_createDraw undefined
		AlecTools_createShow()
	)
	on freeMove do if not (AlecTools_overCaddy()) do (AlecTools_createTrack viewPoint worldPoint snapMode.hit; AlecTools_createShow())
	on mouseMove clickno do if not (AlecTools_overCaddy()) do (AlecTools_createTrack viewPoint worldPoint snapMode.hit; AlecTools_createShow())
	-- first click comes twice (press, release): skip the release
	on mousePoint clickno do if clickno != 2 do
	(
		if AlecTools_caddyClick() == undefined do AlecTools_createToolClick viewPoint worldPoint snapMode.hit
		AlecTools_createRestart = AlecTools_createRunning
		#stop
	)
	on stop do
	(
		AlecTools_createToolOn = false
		AlecTools_caddyStopAsked = false
		AlecTools_createOverlay = undefined
		AlecTools_endOverlayTool()
	)
)

fn AlecTools_createPick = startTool AlecTools_createTool snap:#3D prompt:(AlecTools_createPrompt())

fn AlecTools_createCancel =
(
	AlecTools_createRunning = false
	AlecTools_closeCaddy()
)

-- right click: on a box of the caddy its reset, in a sub-mode back, a defined object made, else cancel. Max ends a running tool
-- the same way for Esc, which always cancels
fn AlecTools_createRightClick =
(
	local caddy = python.import "AlecTools_caddy"
	if caddy.key_down 0x1B then AlecTools_createCancel()
	else if AlecTools_overCaddy() and (caddy.tell_open "right_click_at") == true then ()
	else if AlecTools_createSub != undefined then AlecTools_createLeaveSub()
	else if AlecTools_createLinePoint != undefined then AlecTools_createLinePoint = undefined
	else if AlecTools_createStep == #defined then AlecTools_createCommit()
	else AlecTools_createCancel()
)

-- the tool, started again after each click until it ends; it starts once the mouse buttons are up
fn AlecTools_createLoop =
(
	local caddy = python.import "AlecTools_caddy"
	while AlecTools_createRunning do
	(
		while (caddy.button_down caddy.VK_LBUTTON) or (caddy.button_down caddy.VK_RBUTTON) do sleep 0.01
		AlecTools_createRestart = false
		AlecTools_createPick()
		if AlecTools_createRunning and not AlecTools_createRestart do AlecTools_createRightClick()
	)
)

-- a tool with its caddy, on the type asked for (else the one used last), until its object is made or it is cancelled
fn AlecTools_createSession shapes typeName =
(
	AlecTools_closeCaddy()
	AlecTools_createShapes = shapes
	local key = shapes[1].name
	if typeName != undefined do putDictValue AlecTools_createLastType key typeName
	AlecTools_createShape = AlecTools_createShapeNamed (if hasDictValue AlecTools_createLastType key then getDictValue AlecTools_createLastType key else key)
	AlecTools_createOptions = AlecTools_recallSettings "Create" (AlecTools_CreateSettings())
	AlecTools_createReset()
	AlecTools_runPython AlecTools_createShape.caddy
	AlecTools_createRunning = true
	-- Max's snap marker is hidden while the tool runs: it draws its own
	AlecTools_withSnaps AlecTools_createLoop ownMark:true
	-- withSnaps already put the snaps back
	AlecTools_freePick()
	AlecTools_createSub = undefined
	AlecTools_createSnapsWere = undefined
	AlecTools_createOverlay = undefined
	AlecTools_createHoverFrame = undefined
	replacePrompt ""
)

-- a create tool's entry. Run while a create tool is open (a macro runs inside that tool's wait), that one is cancelled and this one
-- starts when it has ended
fn AlecTools_createRun shapes typeName =
(
	AlecTools_createNext = #(shapes, typeName)
	if AlecTools_createLooping then AlecTools_closeCaddy()
	else
	(
		AlecTools_createLooping = true
		try
		(
			while AlecTools_createNext != undefined do
			(
				local asked = AlecTools_createNext
				AlecTools_createNext = undefined
				AlecTools_createSession asked[1] asked[2]
			)
		)
		catch (AlecTools_createLooping = false; AlecTools_createNext = undefined; throw())
		AlecTools_createLooping = false
	)
)
