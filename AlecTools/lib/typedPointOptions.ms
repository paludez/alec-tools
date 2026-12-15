-- The point options and the command line's side of the typed points (typedPoint.ms), shared by the command-line tools (Polyline):
--   picks of a point (m Mid, f From, bb BBox, fr Fraction, i Intersection, pp Perpendicular onto a line, ac a circle's center,
--   av an average, fc a face's center, .x .y .z .xy .xz .yz filters), of a direction (pa Parallel, x Extension) and of the UCS
--   (E a face, N 3 points); i, pa, x, pp take a line as an edge or 2 points; the drawing (the points, the live segment, the picks, the grid,
--   the held ray); what the command line calls (AlecTools_ptSend, the mode, Ortho / Polar, plane and words setters, the right click)
--   and a viewport click (AlecTools_ptClick). The tool is called back through AlecTools_pt's functions.
-- Named to load after typedPoint.ms, pickLines.ms, nodes.ms, overlay.ms and settings.ms.

-- i, pa, x, pp: the pick takes a line, an edge or 2 points
fn AlecTools_ptLinePick = (findItem #(#int, #para, #ext, #pp) AlecTools_pt.sub) > 0

-- ac, av: the pick takes points until Enter or a right click
fn AlecTools_ptCenterPick = AlecTools_pt.sub == #ac or AlecTools_pt.sub == #av

fn AlecTools_ptAverage pts = (local s = [0, 0, 0]; for p in pts do s += p; s / pts.count)

-- ac, av: the point pts give (av: their average, ac: the center of the circle nearest to them), or a String saying why none
fn AlecTools_ptCenterOf pts =
(
	local c = if AlecTools_pt.sub == #av or pts.count < 3 then undefined else AlecTools_circleFit pts
	if AlecTools_pt.sub == #av and pts.count == 0 then "Average: click a point first"
	else if AlecTools_pt.sub == #av then AlecTools_ptAverage pts
	else if pts.count < 3 then "Arc center: 3 points at least"
	else if c == undefined then "The points are on one line"
	else c[1]
)

-- ac: the circle c (AlecTools_circleFit) drawn as 48 segments
fn AlecTools_ptAddCircle ov c =
(
	local m = matrixFromNormal c[3]
	local pts = for i = 0 to 48 collect c[1] + (m.row1 * (cos (i * 7.5)) + m.row2 * (sin (i * 7.5))) * c[2]
	for i = 2 to pts.count do append ov.lines #(pts[i - 1], pts[i], white)
)

-- ac, av: the clicks and the mouse's point (pts), the point they give, a line to it from last; ac its circle, av the path
fn AlecTools_ptAddCenters ov pts last =
(
	for i = 1 to pts.count - 1 do append ov.points #(pts[i], white)
	local c = AlecTools_ptCenterOf pts
	if AlecTools_pt.sub == #av then AlecTools_addPickPath ov pts white
	else if not isKindOf c String do AlecTools_ptAddCircle ov (AlecTools_circleFit pts)
	if not isKindOf c String do
	(
		append ov.points c
		if last != undefined do append ov.lines #(last, c)
	)
)

-- the drawing: the segments so far, the live one with its length, the points; a D pick's points, an F pick's face
fn AlecTools_ptBuildOverlay =
(
	local ov = AlecTools_Overlay()
	local pts = AlecTools_pt.points
	local last = AlecTools_ptLastPoint()
	local c = AlecTools_pt.cursor
	for i = 2 to pts.count do append ov.lines #(pts[i - 1], pts[i], AlecTools_drawColor)
	join ov.points pts
	if AlecTools_pt.sub == undefined and last != undefined and c != undefined do
	(
		append ov.lines #(last, c)
		AlecTools_addDistanceLabel ov last c
		if AlecTools_pt.ray != undefined do
			append ov.labels #(c, units.formatValue (distance last c) + " < " + (formattedPrint (AlecTools_ptAngle AlecTools_pt.ray[2]) format:".1f") + AlecTools_ptDegree, [12, 12, 0])
	)
	if (AlecTools_pt.sub == #mid or AlecTools_pt.sub == #fraction) and c != undefined do
	(
		local ends = AlecTools_pt.subPoints + #(c)
		local mid = AlecTools_ptBetween ends[1] ends[ends.count]
		AlecTools_addPickPath ov ends white
		for p in ends do append ov.points #(p, white)
		append ov.points mid
		if last != undefined do append ov.lines #(last, mid)
	)
	if AlecTools_pt.sub == #base and c != undefined do append ov.points #(c, white)
	if (AlecTools_ptLinePick()) and c != undefined do
	(
		for l in AlecTools_pt.intLines do append ov.lines #(l[1], l[2], white)
		for p in AlecTools_pt.subPoints do (append ov.points #(p, white); AlecTools_addPickPath ov #(p, c) white)
	)
	if (AlecTools_ptCenterPick()) and c != undefined do AlecTools_ptAddCenters ov (AlecTools_pt.subPoints + #(c)) last
	if AlecTools_pt.sub == #filter and c != undefined and AlecTools_pt.subPoints.count > 0 do
	(
		local p = AlecTools_ptFiltered AlecTools_pt.subPoints[1] c
		AlecTools_addPickPath ov #(AlecTools_pt.subPoints[1], c) white
		append ov.points #(AlecTools_pt.subPoints[1], white)
		append ov.points p
		if last != undefined do append ov.lines #(last, p)
	)
	if AlecTools_pt.fromBase != undefined and c != undefined do
	(
		append ov.points #(AlecTools_pt.fromBase, white)
		AlecTools_addPickPath ov #(AlecTools_pt.fromBase, c) white
	)
	if (AlecTools_pt.sub == #bbox or AlecTools_pt.sub == #fc) and AlecTools_pt.hoverPoint != undefined do
	(
		append ov.points AlecTools_pt.hoverPoint
		if last != undefined do append ov.lines #(last, AlecTools_pt.hoverPoint)
	)
	if AlecTools_pt.sub == #three and c != undefined do
	(
		AlecTools_addPickPath ov (AlecTools_pt.subPoints + #(c)) white
		for p in AlecTools_pt.subPoints do append ov.points #(p, white)
	)
	ov.outline = AlecTools_pt.faceLines + (if AlecTools_pt.hoverLine == undefined then #() else #(AlecTools_pt.hoverLine))
	ov.snap = AlecTools_pt.snap
	if AlecTools_pt.overlayFn != undefined do AlecTools_pt.overlayFn ov
	AlecTools_pt.overlay = ov
)

-- the held direction from o, dotted to past the view's edge; drawn now, in the redraw callback
fn AlecTools_ptDrawRay o dir =
(
	local a = gw.hTransPoint o
	local b = gw.hTransPoint (o + dir * (gw.getVPWorldWidth o))
	local s = [b.x - a.x, b.y - a.y, 0]
	if length s > 0.01 do
	(
		s = normalize s
		gw.setColor #line AlecTools_typedColor
		for i = 0 to (gw.getWinSizeX() + gw.getWinSizeY()) / 10 do gw.hPolyline #(a + s * (i * 10), a + s * (i * 10 + 5)) false
	)
)

-- the drawing plane's grid around the mouse (not during a UCS pick), the overlay, the ray, the UCS's axes
fn AlecTools_ptDraw = if AlecTools_pt.overlay != undefined do
(
	if AlecTools_pt.sub == undefined or (findItem #(#mid, #fraction, #base, #int, #filter, #para, #ext, #pp, #ac, #av) AlecTools_pt.sub) > 0 do
	(
		local plane = AlecTools_ucsDrawFrame through:(AlecTools_ptLastPoint())
		AlecTools_drawPlaneGrid plane (if AlecTools_pt.cursor != undefined then AlecTools_pt.cursor else plane.row4)
	)
	AlecTools_drawOverlay AlecTools_pt.overlay
	gw.setTransform (matrix3 1)
	if AlecTools_pt.ray != undefined do AlecTools_ptDrawRay AlecTools_pt.ray[1] AlecTools_pt.ray[2]
	AlecTools_drawFrame AlecTools_ucs
	gw.enlargeUpdateRect #whole
	gw.updateScreen()
)

-- the command line's state: the pick, the points, the live segment, the last input, the mouse in the UCS, what is asked
fn AlecTools_ptShow =
(
	local last = AlecTools_ptLastPoint()
	local c = AlecTools_pt.cursor
	local d = if last != undefined and c != undefined and AlecTools_pt.sub == undefined then c - last else undefined
	local sub = if AlecTools_pt.sub == undefined then "" else toLower (AlecTools_pt.sub as string)
	local picked = if AlecTools_pt.sub == #int then AlecTools_pt.intLines.count else AlecTools_pt.subPoints.count
	(python.import "AlecTools_caddy").tell_open "show_state" sub picked AlecTools_pt.points.count \
		(if d == undefined then "" else units.formatValue (length d)) (if d == undefined then 0.0 else AlecTools_ptAngle d) \
		AlecTools_pt.last (if c == undefined then undefined else c * (inverse AlecTools_ucs)) (AlecTools_ptAsked())
	redrawViews()
)

-- bb: the center of node's bounds in its own axes, onto the drawing plane through the last point (3D: as it is)
fn AlecTools_ptBboxPoint node =
(
	local frame = AlecTools_localFrame node
	local c = (AlecTools_boundsCenter (AlecTools_bounds #(node) frame)) * frame
	AlecTools_ptOnPlane c (AlecTools_ucsDrawFrame through:(AlecTools_ptLastPoint())) (AlecTools_pt.options.mode == #threeD)
)

-- fc: the center of the polygon under viewPt (its corners' average), onto the drawing plane through the last point (3D: as it
-- is); undefined for none
fn AlecTools_ptFaceCenter viewPt =
(
	local f = AlecTools_faceAt viewPt
	if f != undefined do
	(
		local m = f[3]
		local corners = for v in (meshop.getVertsUsingFace m (meshop.getPolysUsingFace m #{f[2]})) collect getVert m v
		AlecTools_ptOnPlane (AlecTools_ptAverage corners) (AlecTools_ucsDrawFrame through:(AlecTools_ptLastPoint())) (AlecTools_pt.options.mode == #threeD)
	)
)

-- i, pa, x, pp: a click takes the edge under the mouse unless it snapped or a line's 1st point is down
fn AlecTools_ptLineEdgeAt viewPt snapped =
	if snapped or AlecTools_pt.subPoints.count > 0 then undefined else AlecTools_lineAt viewPt AlecTools_linePickPixels

-- what a pick shows under the mouse: E the face, i, pa, x, pp the line a click takes, bb the center, fc the face and its center
fn AlecTools_ptHover viewPt = case AlecTools_pt.sub of
(
	#face: AlecTools_pt.faceLines = AlecTools_hitOutline (AlecTools_surfaceAt viewPt) viewPt
	#fc: (
		AlecTools_pt.faceLines = AlecTools_hitOutline (AlecTools_surfaceAt viewPt) viewPt
		AlecTools_pt.hoverPoint = AlecTools_ptFaceCenter viewPt
	)
	#bbox: (
		local node = AlecTools_objectAt viewPt
		AlecTools_pt.hoverPoint = if node == undefined then undefined else AlecTools_ptBboxPoint node
	)
	default: if AlecTools_ptLinePick() do AlecTools_pt.hoverLine = AlecTools_ptLineEdgeAt viewPt AlecTools_pt.mouse[3]
)

fn AlecTools_ptTrack viewPt worldPt snapped =
(
	AlecTools_pt.mouse = #(viewPt, worldPt, snapped)
	-- the 3 points of a UCS are anywhere a snap catches, whatever the mode
	local mode = if AlecTools_pt.sub == #three then #threeD else AlecTools_pt.options.mode
	local c = AlecTools_ptCursorAt viewPt worldPt snapped mode (AlecTools_ptLastPoint())
	local base = AlecTools_ptHoldFrom()
	AlecTools_pt.ray = undefined
	if base != undefined and AlecTools_pt.sub == undefined do
	(
		local h = AlecTools_ptHold c[1] c[2] base
		c[1] = h[1]
		if h[2] != undefined do AlecTools_pt.ray = #(base, h[2])
	)
	if AlecTools_pt.typed != undefined do (c = #(AlecTools_pt.typed, undefined); AlecTools_pt.ray = undefined)
	AlecTools_pt.cursor = c[1]
	AlecTools_pt.snap = c[2]
	if AlecTools_pt.sub != undefined and AlecTools_hoverMoved viewPt do AlecTools_ptHover viewPt
	if AlecTools_pt.trackFn != undefined do AlecTools_pt.trackFn()
	AlecTools_ptBuildOverlay()
)

-- update at the last mouse position
fn AlecTools_ptRetrack =
(
	local m = AlecTools_pt.mouse
	if m != undefined then AlecTools_ptTrack m[1] m[2] m[3]
	else
	(
		if AlecTools_pt.typed != undefined do AlecTools_pt.cursor = AlecTools_pt.typed
		if AlecTools_pt.trackFn != undefined do AlecTools_pt.trackFn()
		AlecTools_ptBuildOverlay()
	)
	AlecTools_ptShow()
)

-- out of a pick, snaps back after E or fc turned them off
fn AlecTools_ptLeaveSub =
(
	AlecTools_snapsBack()
	AlecTools_pt.sub = undefined
	AlecTools_pt.subPoints = #()
	AlecTools_pt.intLines = #()
	AlecTools_pt.factor = 0.5
	AlecTools_pt.filter = ""
	AlecTools_pt.faceLines = #()
	AlecTools_pt.hoverLine = undefined
	AlecTools_pt.hoverPoint = undefined
)

fn AlecTools_ptStartSub kind =
(
	AlecTools_ptLeaveSub()
	AlecTools_pt.sub = kind
	if kind == #face or kind == #fc do AlecTools_snapsOff()
	""
)

-- D: a point; the 3rd sets the UCS
fn AlecTools_ptPickThree p =
(
	local pts = AlecTools_pt.subPoints
	local n = pts.count
	if n > 0 and distance p pts[n] < AlecTools_tiny then AlecTools_hint "The same point as the last"
	else if n < 2 then append AlecTools_pt.subPoints p
	else
	(
		local m = AlecTools_threePointFrame pts[1] pts[2] p
		if m == undefined then AlecTools_hint "The 3 points are on one line" else (AlecTools_ucsSet m #three; AlecTools_ptLeaveSub())
	)
)

-- the end of a pick: out of it, pt added, named in the history line as name
fn AlecTools_ptAddFromPick pt name =
(
	AlecTools_ptLeaveSub()
	local why = AlecTools_pt.addFn pt
	if why == "" then AlecTools_pt.last = name else AlecTools_hint why
)

-- m, fr: a point as the mode gives it; the 2nd adds the point at the factor between the two (m: halfway)
fn AlecTools_ptPickMid p =
(
	local pts = AlecTools_pt.subPoints
	if pts.count == 0 then append AlecTools_pt.subPoints p
	else if distance p pts[1] < AlecTools_tiny then AlecTools_hint "The same point as the first"
	else
	(
		local name = if AlecTools_pt.sub == #mid then "mid" else "fraction"
		AlecTools_ptAddFromPick (AlecTools_ptBetween pts[1] p) name
	)
)

-- fr: the value typed ("" when taken, else why not); the 2 clicks come next
fn AlecTools_ptSetFraction text =
(
	local f = AlecTools_ptFractionValue text
	if f == undefined then "Fraction: a number (0.25) or a/b (1/3)"
	else
	(
		AlecTools_ptUnhold()
		AlecTools_ptStartSub #fraction
		AlecTools_pt.factor = f
		""
	)
)

-- i, pa, x, pp: a click is a line's point (a snap, the 2nd point of a line, or off any edge) or the edge under the mouse; the
-- line #(a, b) once it is whole, else undefined
fn AlecTools_ptLineFromClick viewPt p snapped =
(
	local l = AlecTools_ptLineEdgeAt viewPt snapped
	local pts = AlecTools_pt.subPoints
	if l == undefined do
	(
		if pts.count == 0 then append AlecTools_pt.subPoints p
		else if distance p pts[1] < AlecTools_tiny then AlecTools_hint "The same point as the first"
		else (l = #(pts[1], p); AlecTools_pt.subPoints = #())
	)
	l
)

-- i: the 2nd line meets the 1st at the next point
fn AlecTools_ptPickInt viewPt p snapped =
(
	local l = AlecTools_ptLineFromClick viewPt p snapped
	if l != undefined do append AlecTools_pt.intLines l
	local lines = AlecTools_pt.intLines
	if lines.count == 2 do
	(
		local pt = AlecTools_ptMeet lines[1][1] lines[1][2] lines[2][1] lines[2][2]
		if isKindOf pt String then (AlecTools_hint pt; deleteItem AlecTools_pt.intLines 2)
		else AlecTools_ptAddFromPick pt "int"
	)
)

-- x: the next point held on the line a b past its end nearer to viewPt (undefined: past b), laid onto the drawing plane (3D: as
-- it is); "" when taken, else why not
fn AlecTools_ptExtFrom a b viewPt =
(
	local ends = if viewPt != undefined and AlecTools_screenDistance viewPt b b > AlecTools_screenDistance viewPt a a then #(b, a) else #(a, b)
	local plane = AlecTools_ucsDrawFrame through:(AlecTools_ptLastPoint())
	local keep = AlecTools_pt.options.mode == #threeD
	a = AlecTools_ptOnPlane ends[1] plane keep
	b = AlecTools_ptOnPlane ends[2] plane keep
	if distance a b < AlecTools_tiny then "The edge is across the drawing plane"
	else
	(
		AlecTools_ptLeaveSub()
		AlecTools_ptHoldDir (normalize (b - a)) "Extension"
		AlecTools_pt.fromBase = b
		""
	)
)

-- .x ...: the 1st click gives the filter's coordinates, the 2nd the rest of the next point
fn AlecTools_ptPickFilter p =
(
	if AlecTools_pt.subPoints.count == 0 then append AlecTools_pt.subPoints p
	else AlecTools_ptAddFromPick (AlecTools_ptFiltered AlecTools_pt.subPoints[1] p) ("." + AlecTools_pt.filter)
)

-- f: p is the base the next typed point is taken from
fn AlecTools_ptPickFrom p =
(
	AlecTools_ptLeaveSub()
	AlecTools_ptUnhold()
	AlecTools_pt.fromBase = p
)

-- bb: the center of the object under viewPt is the next point
fn AlecTools_ptPickBBox viewPt =
(
	local node = AlecTools_objectAt viewPt
	if node == undefined then AlecTools_hint "No object there"
	else AlecTools_ptAddFromPick (AlecTools_ptBboxPoint node) "bbox"
)

-- pa: the next segment held parallel to the line a b, laid onto the drawing plane (3D: as it is); "" when taken, else why not
fn AlecTools_ptParaTo a b =
(
	local n = (AlecTools_ucsDrawFrame()).row3
	local d = normalize (b - a)
	if AlecTools_pt.options.mode != #threeD do d -= n * (dot d n)
	if length d < AlecTools_tiny then "The line is across the drawing plane"
	else (AlecTools_ptLeaveSub(); AlecTools_ptHoldDir (normalize d) "Parallel")
)

-- pp: the foot of the perpendicular from the last point onto the line a b, laid onto the drawing plane (3D: as it is), is the
-- next point; "" when taken, else why not
fn AlecTools_ptPerpTo a b =
(
	local last = AlecTools_ptLastPoint()
	local plane = AlecTools_ucsDrawFrame through:last
	local keep = AlecTools_pt.options.mode == #threeD
	a = AlecTools_ptOnPlane a plane keep
	local d = (AlecTools_ptOnPlane b plane keep) - a
	if length d < AlecTools_tiny then "The line is across the drawing plane"
	else (AlecTools_ptAddFromPick (a + d * ((dot (last - a) d) / (dot d d))) "pp"; "")
)

-- pa, x, pp: a click toward the line (an edge, or 2 points; x from 2 points goes on past the 2nd), then the pick's use of it
fn AlecTools_ptPickLine viewPt p snapped =
(
	local byPoints = AlecTools_pt.subPoints.count > 0
	local l = AlecTools_ptLineFromClick viewPt p snapped
	local why = if l == undefined then ""
		else if AlecTools_pt.sub == #para then AlecTools_ptParaTo l[1] l[2]
		else if AlecTools_pt.sub == #ext then AlecTools_ptExtFrom l[1] l[2] (if byPoints then undefined else viewPt)
		else AlecTools_ptPerpTo l[1] l[2]
	if why != "" do AlecTools_hint why
)

-- ac, av: a click's point p
fn AlecTools_ptPickCenter p =
(
	local pts = AlecTools_pt.subPoints
	if pts.count > 0 and distance p pts[pts.count] < AlecTools_tiny then AlecTools_hint "The same point as the last"
	else append AlecTools_pt.subPoints p
)

-- ac, av ended (Enter, right click): the point the clicks give is the next point; "" when taken, else why not
fn AlecTools_ptEndCenter =
(
	local c = AlecTools_ptCenterOf AlecTools_pt.subPoints
	if isKindOf c String then c else (AlecTools_ptAddFromPick c (toLower (AlecTools_pt.sub as string)); "")
)

-- fc: the center of the face under viewPt is the next point
fn AlecTools_ptPickFaceCenter viewPt =
(
	local c = AlecTools_ptFaceCenter viewPt
	if c == undefined then AlecTools_hint "No face there" else AlecTools_ptAddFromPick c "fc"
)

-- F: the face under viewPt sets the UCS
fn AlecTools_ptPickFace viewPt =
(
	local hit = AlecTools_surfaceAt viewPt
	if hit == undefined then AlecTools_hint "No face there" else (AlecTools_ucsSet (AlecTools_ucsFaceFrame hit) #face; AlecTools_ptLeaveSub())
)

-- R, the World button: the UCS back to World; the points stay
fn AlecTools_ptSetWorld =
(
	AlecTools_ptLeaveSub()
	AlecTools_ucsSet (matrix3 1) #world
	if AlecTools_pt.running do AlecTools_ptRetrack()
	""
)

-- the Top, Front, Left buttons: the drawing plane in the UCS (#top #front #left); the points stay
fn AlecTools_ptSetPlane kind =
(
	AlecTools_ucsSetPlane kind
	if AlecTools_pt.running do AlecTools_ptRetrack()
)

-- the commands and words every tool shares, called by a tool's commandFn for what it does not take itself; "" when done, else
-- why not; word: as typed (the filters)
fn AlecTools_ptCommand cmd word = case cmd of
(
	#fraction: (AlecTools_ptLeaveSub(); AlecTools_ptUnhold(); AlecTools_pt.fractionAsked = true; "")
	#filter: (AlecTools_ptStartSub cmd; AlecTools_pt.filter = substring word 2 -1; "")
	#world: AlecTools_ptSetWorld()
	#para: if AlecTools_pt.points.count == 0 then "Parallel: after the start point" else AlecTools_ptStartSub cmd
	#pp: if AlecTools_pt.points.count == 0 then "Perpendicular to: after the first point" else AlecTools_ptStartSub cmd
	#base: (AlecTools_ptUnhold(); AlecTools_ptStartSub cmd)
	default: AlecTools_ptStartSub cmd
)

-- the point of parsed typed input (a String says why none): from f's base or the last point, a number along a held direction
fn AlecTools_ptTypedPoint parsed =
(
	local base = AlecTools_ptHoldFrom()
	local c = AlecTools_pt.cursor
	local dir = if base == undefined then undefined else AlecTools_ptHeldDir (if c == undefined then undefined else c - base)
	if AlecTools_pt.lengthAsked and parsed[1] != #distance then "Length: a number or a click"
	else AlecTools_ptResolve parsed base c AlecTools_pt.options.mode dir:dir
)

-- text being typed, completed so it gives a point: a missing coordinate is 0 (@1 = @1,0; @10,10, = @10,10)
fn AlecTools_ptCompleted text =
(
	local t = trimLeft (trimRight text)
	while t.count > 0 and (t[t.count] == "," or t[t.count] == "<") do t = substring t 1 (t.count - 1)
	if t.count > 1 and t[1] == "@" and (findString t ",") == undefined and (findString t "<") == undefined then t + ",0" else t
)

-- the text as it is typed: the point it gives so far shown in place of the mouse's (Move: the objects go there), nothing taken
-- yet; text that gives no point: the mouse's point again
fn AlecTools_ptPreview text =
(
	local parsed = AlecTools_ptParse (AlecTools_ptCompleted text)
	local p = if (trimLeft text) == "" or parsed[1] == #command or parsed[1] == #angle or AlecTools_pt.sub != undefined or \
		AlecTools_pt.fractionAsked then undefined else AlecTools_ptTypedPoint parsed
	if isKindOf p String do p = undefined
	if p != undefined or AlecTools_pt.typed != undefined do
	(
		AlecTools_pt.typed = p
		if p == undefined and AlecTools_pt.mouse == undefined do AlecTools_pt.cursor = undefined
		AlecTools_ptRetrack()
	)
)

-- text sent (Enter, Space, an option clicked): "" when taken, else why not. Empty: finish
fn AlecTools_ptSend text =
(
	AlecTools_pt.typed = undefined
	local parsed = AlecTools_ptParse text
	local shown = if AlecTools_pt.fromBase != undefined and AlecTools_pt.lockDir == undefined and parsed[1] != #command then "from " + text else text
	local why = if (trimLeft text) == "" and AlecTools_ptCenterPick() then AlecTools_ptEndCenter()
		else if (trimLeft text) == "" then (AlecTools_pt.finishFn(); "")
		else if parsed[1] == #command then AlecTools_pt.commandFn parsed[2] parsed[3]
		else if AlecTools_pt.sub != undefined then "Finish or right click the pick first"
		else if AlecTools_pt.fractionAsked then AlecTools_ptSetFraction text
		else if parsed[1] == #angle then AlecTools_ptLock parsed[2]
		else
		(
			local p = AlecTools_ptTypedPoint parsed
			if isKindOf p String then p else AlecTools_pt.addFn p
		)
	if why == "" do AlecTools_pt.last = shown
	if AlecTools_pt.running do AlecTools_ptRetrack()
	why
)

-- the options kept for the tool (in memory, lib AlecTools_rememberSettings)
fn AlecTools_ptRemember = AlecTools_rememberSettings AlecTools_pt.name AlecTools_pt.options

-- 2D, 2.5D or 3D (#twoD, #twoFiveD, #threeD)
fn AlecTools_ptSetMode mode =
(
	AlecTools_pt.options.mode = mode
	AlecTools_ptRemember()
	AlecTools_ptRetrack()
)

-- Ortho, Polar on or off (one turns the other off); the Polar step (degrees) turns Polar on
fn AlecTools_ptSetHeld ortho polar =
(
	AlecTools_pt.options.ortho = ortho
	AlecTools_pt.options.polar = polar
	AlecTools_ptRemember()
	AlecTools_ptRetrack()
)

fn AlecTools_ptSetOrtho state = AlecTools_ptSetHeld state (AlecTools_pt.options.polar and not state)

fn AlecTools_ptSetPolar state = AlecTools_ptSetHeld (AlecTools_pt.options.ortho and not state) state

-- D: 2D, 2.5D, 3D in turn
fn AlecTools_ptNextMode = AlecTools_ptSetMode (AlecTools_ptAfter #(#twoD, #twoFiveD, #threeD) AlecTools_pt.options.mode)

-- T: the drawing plane Top, Front, Left in turn
fn AlecTools_ptNextPlane = AlecTools_ptSetPlane (AlecTools_ptAfter #(#top, #front, #left) AlecTools_ucsPlane)

-- R: Ortho, then Polar, then free
fn AlecTools_ptNextHeld =
	if AlecTools_pt.options.ortho then AlecTools_ptSetPolar true
	else if AlecTools_pt.options.polar then AlecTools_ptSetPolar false
	else AlecTools_ptSetOrtho true

-- the Words button: the words line under the bar shown or hidden
fn AlecTools_ptSetShowWords state =
(
	AlecTools_pt.options.showWords = state
	AlecTools_ptRemember()
)

fn AlecTools_ptSetPolarStep step =
(
	AlecTools_pt.options.polarStep = step
	AlecTools_ptSetPolar true
)

-- right click (on the bar or in a viewport) is Enter, as in AutoCAD: the typed input sent; with none, out of a pick or a held
-- option (L, <a, p, pa, x, f, fr), else finish. Max ends a running tool the same way for Esc, which cancels
fn AlecTools_ptRightClick =
(
	local caddy = python.import "AlecTools_caddy"
	if caddy.key_down caddy.VK_ESCAPE then AlecTools_pt.cancelFn()
	else if (caddy.tell_open "enter_typed") == true then ()
	else if AlecTools_ptCenterPick() and AlecTools_pt.subPoints.count > 0 then
	(
		local why = AlecTools_ptEndCenter()
		if why != "" do (AlecTools_hint why; AlecTools_ptLeaveSub())
		AlecTools_ptRetrack()
	)
	else if AlecTools_pt.sub != undefined or AlecTools_ptAsked() != "" then (AlecTools_ptLeaveSub(); AlecTools_ptUnhold(); AlecTools_ptRetrack())
	else AlecTools_pt.finishFn()
)

-- a viewport click: the pick's, else the point to the tool
fn AlecTools_ptClick viewPt worldPt snapped =
(
	AlecTools_pt.typed = undefined
	AlecTools_ptTrack viewPt worldPt snapped
	case AlecTools_pt.sub of
	(
		#face: AlecTools_ptPickFace viewPt
		#mid: AlecTools_ptPickMid AlecTools_pt.cursor
		#fraction: AlecTools_ptPickMid AlecTools_pt.cursor
		#base: AlecTools_ptPickFrom AlecTools_pt.cursor
		#bbox: AlecTools_ptPickBBox viewPt
		#para: AlecTools_ptPickLine viewPt AlecTools_pt.cursor snapped
		#ext: AlecTools_ptPickLine viewPt AlecTools_pt.cursor snapped
		#pp: AlecTools_ptPickLine viewPt AlecTools_pt.cursor snapped
		#int: AlecTools_ptPickInt viewPt AlecTools_pt.cursor snapped
		#ac: AlecTools_ptPickCenter AlecTools_pt.cursor
		#av: AlecTools_ptPickCenter AlecTools_pt.cursor
		#fc: AlecTools_ptPickFaceCenter viewPt
		#filter: AlecTools_ptPickFilter AlecTools_pt.cursor
		#three: AlecTools_ptPickThree AlecTools_pt.cursor
		default: (
			local why = AlecTools_pt.addFn AlecTools_pt.cursor
			if why != "" do AlecTools_hint why
		)
	)
	if AlecTools_pt.running do AlecTools_ptRetrack()
)
