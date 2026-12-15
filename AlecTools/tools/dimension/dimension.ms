-- Dimension - Linear, Angle, Radius and Baseline: with dimensions of its kind selected each edits them, else it creates new ones
-- of its kind. The caddy is dimensionCaddy.py.
-- Create: the plane first when it needs clicks (a face, or 3 points), then the clicks of the kind:
--   linear: P1 and P2 (snapped in 3D, projected on the plane) and a click for the dimension line; every further click continues
--     from the last point on the same line;
--   angle: the vertex and a point on each side, or 2 points on each of 2 lines, then a click for the arc's radius and which angle;
--   radius / diameter: 3 points of the circle, then a click for the leader's direction and the text's place;
--   baseline: the 0 point, the first point and a click for the base line; every further click adds a point to it (level marks or
--     stacked lines).
-- One undo per dimension (per added baseline point). OK, Enter or a right click keep the dimension being placed and end the
-- command; Cancel, Esc or the macro again drop it and end. Reset: the caddy's choices back to their defaults.
-- Edit: changes show live (undo off); OK or a left click in a viewport keeps them in one undo step, Cancel puts the old ones back,
-- Reset shows the old ones and stays open.
-- Face view turns the text to the active view, Match style copies another dimension's look, Continue (linear) keeps the edit and
-- creates on along the line from a clicked end.

fileIn (AlecTools_path "tools/dimension/dimensionBuild.ms")

-- A dimension macro run while another one's command is open loads this file again inside that command's wait: the globals declared
-- without a value keep theirs
global AlecDimension_kind                     -- the command: #linear, #angle, #radius, #baseline
global AlecDimension_section                  -- the caddy's name: the macro's
global AlecDimension_looping                  -- AlecDimension_run is running a command
global AlecDimension_next                     -- the command to start once the running one ends
global AlecDimension_toolOn
global AlecDimension_stopping                 -- the tool is stopped on purpose: that is no end of the command
global AlecDimension_wanted                   -- create: the caddy's 2 choices to start the command with
global AlecDimension_session                  -- edit: what is being edited
global AlecDimension_preview                  -- the dimension that follows the mouse
global AlecDimension_continueFrom             -- edit Continue: #(frame, placement, style) the create command chains from

-- planes: 0 From points (angle), 1 Grid / UCS, 2 Face, 3 Facing view, 4 3 points; directions: 1 Aligned, 2 X, 3 Y (the plane's axes)
global AlecDimension_stage = #first           -- create: #face #points, #first #second #offset #chain #more, #angle #arc, #circle #leader;
global AlecDimension_planeMode = 1            --   edit: #moveOffset #repick #continue
global AlecDimension_direction = 1            -- linear
global AlecDimension_pickBy = 1               -- angle: 1 = 3 points, 2 = 2 lines
global AlecDimension_dimKind = "linear"       -- what is created: linear, angle, radius, diameter, ordinate, baseline
global AlecDimension_fixedPlane = undefined   -- the plane of a face or of 3 points
global AlecDimension_clicked = #()            -- the points of a 3 points plane
global AlecDimension_picked = #()             -- the points of a dimension, or of a re-pick (world)
global AlecDimension_plane = undefined        -- the plane of the first point
global AlecDimension_frame = undefined        -- the dimension's transform
global AlecDimension_placed = undefined       -- #(local points, offset, direction) of the dimension being created
global AlecDimension_overlay = undefined
global AlecDimension_faceEdges = #()          -- of the face under the mouse
global AlecDimension_baseNode = undefined     -- the baseline that further clicks add points to

-- what the edit can change on a dimension (its properties are named as the attribute's; kind is only read)
struct AlecDimension_State (kind, styleName, tm, pts, offset, direction, overrides, textOverride, prefix, suffix, textRotate, textFlip, \
	textTilt)

-- nodes, their states before and now, moved: the transforms were changed, pick: the viewport pick asked for, styles: the style
-- copy Save to style and New style from this change (undefined until one of them is used)
struct AlecDimension_Edit (nodes, originals, pending, moved = false, pick = undefined, shown = undefined, styles = undefined)

fn AlecDimension_title group = case group of
(
	#linear: "Dimension - Linear"
	#angle: "Dimension - Angle"
	#radius: "Dimension - Radius"
	#baseline: "Dimension - Baseline"
)

-- a kind whose points are measured along X with its line at offset (linear, ordinate, baseline)
fn AlecDimension_alongX kind = findItem #(#linear, #baseline) (AlecDimension_group kind) > 0

-- planes and frames

fn AlecDimension_toEye viewTM = normalize (inverse viewTM).row3

fn AlecDimension_facing n eye = if dot n eye < -0.001 then -n else n

-- a plane of the normal through origin, X and Y upright
fn AlecDimension_planeFrame normal origin =
(
	local a = AlecDimension_planeAxes (normalize normal)
	matrix3 a[1] a[2] a[3] origin
)

-- the create tools' UCS when it is not World, else Max's construction plane
fn AlecDimension_gridTM =
(
	local u = AlecTools_ucs
	local isWorld = distance u.row1 [1, 0, 0] < 0.001 and distance u.row2 [0, 1, 0] < 0.001
	if isWorld then getCPTM() else u
)

-- the plane of a dimension that starts at p1; Grid / UCS and Facing view go through p1, a face or 3 points stay where they are
fn AlecDimension_planeFor mode p1 viewTM =
(
	case mode of
	(
		1:
		(
			local g = AlecDimension_gridTM()
			local x = normalize g.row1
			local z = normalize g.row3
			if dot z (AlecDimension_toEye viewTM) < -0.001 do (x = -x; z = -z)
			matrix3 x (normalize g.row2) z p1
		)
		3:
		(
			local v = inverse viewTM
			matrix3 (normalize v.row1) (normalize v.row2) (normalize v.row3) p1
		)
		default: AlecDimension_fixedPlane
	)
)

-- the frame of a dimension from p1 to p2 on the plane, and p2 local to it; undefined when there is no length along it
fn AlecDimension_dimFrame plane p1 p2 direction =
(
	local z = normalize plane.row3
	local o = p1 - z * (dot (p1 - plane.row4) z)
	local d = p2 - o
	d -= z * (dot d z)
	local x = case direction of
	(
		1: (if length d < AlecTools_tiny then undefined else normalize d)
		2: normalize plane.row1
		3: normalize plane.row2
	)
	if x == undefined or abs (dot d x) < AlecTools_tiny then undefined
	else
	(
		local y = cross z x
		#(matrix3 x y z o, [dot d x, dot d y, 0])
	)
)

-- the local Y of a world point in a frame: where the dimension line goes through it
fn AlecDimension_offsetAt frame p = (p * (inverse frame)).y

-- a world point local to a dimension's frame, on its plane
fn AlecDimension_localOn frame p =
(
	local q = p * (inverse frame)
	q.z = 0
	q
)

-- the vertex and a point on each side of an angle from its picked points: 3 as they are, 4 as 2 lines (their meeting point and
-- each one's far end). With a plane the points are moved onto it first. Undefined for parallel lines
fn AlecDimension_angleSides points byLines plane =
(
	local q = points
	if plane != undefined do
	(
		q = AlecTools_projectToPlane (#(plane.row4) + points) plane.row3
		deleteItem q 1
	)
	if not byLines then q
	else
	(
		local c = AlecTools_closestOnLines q[1] q[2] q[3] q[4]
		if c == undefined then undefined
		else
		(
			local v = (c[1] + c[2]) / 2
			#(v, AlecTools_farEnd q[1] q[2] v, AlecTools_farEnd q[3] q[4] v)
		)
	)
)

-- #(frame, local points) of an angle from #(vertex, side 1, side 2) on a plane, or on the plane of the points (its normal toward
-- eye) when there is none; undefined when the sides are on one line
fn AlecDimension_angleFrame plane sides eye =
(
	local v = sides[1]
	if plane == undefined do
	(
		local n = cross (sides[2] - v) (sides[3] - v)
		if length n > AlecTools_tiny do plane = AlecDimension_planeFrame (AlecDimension_facing (normalize n) eye) v
	)
	local r = if plane == undefined then undefined else AlecDimension_dimFrame plane v sides[2] 1
	if r == undefined then undefined
	else
	(
		local b = AlecDimension_localOn r[1] sides[3]
		if abs b.y < AlecTools_tiny then undefined else #(r[1], #([0, 0, 0], r[2], b))
	)
)

-- #(frame, local points) of the circle through 3 points, its normal toward eye; undefined when they are on one line
fn AlecDimension_radiusFrame points eye =
(
	local c = AlecTools_circle3P points[1] points[2] points[3]
	if c != undefined then #(AlecDimension_planeFrame (AlecDimension_facing c[3] eye) c[1], #([0, 0, 0], [c[2], 0, 0]))
)

-- #(points, offset, direction) of a dimension of a kind whose line, arc or leader goes through the local point p
fn AlecDimension_place kind pts offset direction p =
(
	if AlecDimension_alongX kind then #(pts, p.y, direction)
	else if length p < AlecTools_tiny then #(pts, offset, direction)
	else if kind == "angle" then #(pts, length p, AlecDimension_sector pts[2] pts[3] p)
	else #(#(pts[1], (normalize p) * (length pts[2])), length p, direction)
)

-- states

fn AlecDimension_stateOf node =
(
	local ca = AlecDimension_data node
	AlecDimension_State kind:ca.dimKind styleName:ca.styleName tm:node.transform pts:(for p in ca.pts collect p) offset:ca.offset direction:ca.direction \
		overrides:ca.overrides textOverride:ca.textOverride prefix:ca.prefix suffix:ca.suffix textRotate:ca.textRotate \
		textFlip:ca.textFlip textTilt:ca.textTilt
)

fn AlecDimension_copyState s =
	AlecDimension_State kind:s.kind styleName:s.styleName tm:s.tm pts:(s.pts + #()) offset:s.offset direction:s.direction overrides:s.overrides \
		textOverride:s.textOverride prefix:s.prefix suffix:s.suffix textRotate:s.textRotate textFlip:s.textFlip textTilt:s.textTilt

-- the state into the dimension, rebuilt (base: the style values to build with, undefined: its style's); its transform too only
-- when transform is true
fn AlecDimension_write node s transform:false base:undefined =
(
	if isValidNode node do
	(
		local ca = AlecDimension_data node
		if transform do node.transform = s.tm
		ca.dimKind = s.kind
		ca.styleName = s.styleName
		ca.pts = s.pts
		ca.offset = s.offset
		ca.direction = s.direction
		ca.overrides = s.overrides
		ca.textOverride = s.textOverride
		ca.prefix = s.prefix
		ca.suffix = s.suffix
		ca.textRotate = s.textRotate
		ca.textFlip = s.textFlip
		ca.textTilt = s.textTilt
		AlecDimension_build node base:base
	)
)

-- the points a re-pick takes
fn AlecDimension_pickCount kind = if kind == "linear" then 2 else 3

-- a state with its points picked again (world). Linear and angle stay on their plane; aligned keeps the line's distance from P1,
-- X and Y keep their axis and the line where it is; an angle keeps its radius and which angle; a circle keeps the
-- leader's direction, and the text as far outside it, or at the same part of the radius inside. Undefined when the points give none
fn AlecDimension_repick s points =
(
	local group = AlecDimension_group s.kind
	local r = case group of
	(
		#linear: AlecDimension_dimFrame s.tm points[1] points[2] (if s.direction == 1 then 1 else 2)
		#angle: AlecDimension_angleFrame s.tm (AlecDimension_angleSides points false s.tm) s.tm.row3
		#radius: AlecDimension_radiusFrame points s.tm.row3
	)
	if r == undefined then undefined
	else
	(
		local n = AlecDimension_copyState s
		n.tm = r[1]
		case group of
		(
			#linear:
			(
				n.pts = #([0, 0, 0], r[2])
				if s.direction != 1 do n.offset = AlecDimension_offsetAt r[1] ([0, s.offset, 0] * s.tm)
			)
			#angle: n.pts = r[2]
			#radius:
			(
				local was = length s.pts[2]
				local radius = r[2][2].x
				local d = AlecDimension_localOn r[1] (r[1].row4 + (s.pts[2] * s.tm - s.tm.row4))
				d = if length d < AlecTools_tiny then [1, 0, 0] else normalize d
				n.pts = #([0, 0, 0], d * radius)
				n.offset = if s.offset > was then radius + s.offset - was else s.offset * radius / was
			)
		)
		n
	)
)

-- create

-- the style of new dimensions: the one last chosen in this scene, Standard when that one is gone
fn AlecDimension_currentStyle =
(
	local name = AlecTools_recallSettings "Dimension style" "Standard"
	if findItem (AlecDimension_styleNames()) name > 0 then name else "Standard"
)

-- the create caddy's style: kept for the next dimensions and shown on the one that follows the mouse
fn AlecDimension_chooseStyle name =
(
	AlecTools_rememberSettings "Dimension style" name
	if isValidNode AlecDimension_preview do with undo off
	(
		(AlecDimension_data AlecDimension_preview).styleName = name
		AlecDimension_build AlecDimension_preview helper:false
	)
)

fn AlecDimension_removePreview =
(
	AlecTools_releaseSnaps()
	if isValidNode AlecDimension_preview do with undo off delete AlecDimension_preview
	AlecDimension_preview = undefined
)

-- the stage that takes the first point of the kind
fn AlecDimension_firstStage = case AlecDimension_kind of
(
	#angle: #angle
	#radius: #circle
	default: #first
)

-- a, b, c: the choices of the caddy: linear = plane, direction, unused; angle = pick by, plane, unused; radius = 1 radius or
-- 2 diameter, unused, unused; baseline = plane, direction, 1 level marks or 2 stacked
fn AlecDimension_createReset a b c =
(
	AlecDimension_removePreview()
	AlecDimension_planeMode = case AlecDimension_kind of (#angle: b; #radius: 0; default: a)
	AlecDimension_direction = b
	AlecDimension_pickBy = a
	AlecDimension_dimKind = case AlecDimension_kind of
	(
		#linear: "linear"
		#angle: "angle"
		#radius: (if a == 2 then "diameter" else "radius")
		#baseline: (if c == 2 then "baseline" else "ordinate")
	)
	AlecDimension_baseNode = undefined
	AlecDimension_stage = case AlecDimension_planeMode of (2: #face; 4: #points; default: (AlecDimension_firstStage()))
	AlecDimension_fixedPlane = undefined
	AlecDimension_plane = undefined
	AlecDimension_clicked = #()
	AlecDimension_picked = #()
	AlecDimension_frame = undefined
	AlecDimension_placed = undefined
	AlecDimension_overlay = AlecTools_Overlay()
	AlecDimension_faceEdges = #()
)

-- the points the angle or circle being created takes
fn AlecDimension_needed = if AlecDimension_dimKind == "angle" and AlecDimension_pickBy == 2 then 4 else 3

fn AlecDimension_pointText =
(
	local n = AlecDimension_picked.count
	local editing = AlecDimension_session != undefined
	local kind = if editing then AlecDimension_session.pending[1].kind else AlecDimension_dimKind
	if kind == "linear" then "click the new " + (if n == 0 then "first" else "second") + " point"
	else if kind != "angle" then "click point " + (n + 1) as string + " of 3 of the circle"
	else if not editing and AlecDimension_pickBy == 2 then
		"click point " + (n + 1) as string + " of 4 (line " + (if n < 2 then "1" else "2") + ")"
	else "click " + #("the vertex", "a point on side 1", "a point on side 2")[n + 1]
)

-- what the click that places the line, arc or leader says
fn AlecDimension_placeText group = case group of
(
	#linear: "click where the dimension line goes"
	#angle: "click where the arc goes: its radius and which angle"
	#radius: "click the leader's direction and the text's place"
	#baseline: "click where the base line goes"
)

fn AlecDimension_prompt =
(
	local stage = AlecDimension_stage
	local text = if stage == #face then "click the face of the plane"
		else if stage == #points then "click point " + (AlecDimension_clicked.count + 1) as string + " of 3 of the plane"
		else if stage == #first then "click the first point"
		else if stage == #second then "click the second point"
		else if stage == #chain then "click the next point of the line"
		else if stage == #more then "click the next point to measure from 0"
		else if stage == #moveOffset then AlecDimension_placeText (AlecDimension_group AlecDimension_session.pending[1].kind)
		else if stage == #continue then "click the end to continue from"
		else if findItem #(#offset, #arc, #leader) stage > 0 then AlecDimension_placeText AlecDimension_kind
		else AlecDimension_pointText()
	local keys = if AlecDimension_session == undefined then "right click = done, Esc = cancel" else "right click or Esc = back"
	(AlecDimension_title AlecDimension_kind) + ": " + text + " | " + keys
)

-- the extension lines, the dimension line and the length, from the frame's origin to p2 (local), the line at offset
fn AlecDimension_lineOverlay ov frame p2 offset =
(
	local a = [0, offset, 0] * frame
	local b = [p2.x, offset, 0] * frame
	append ov.lines #(frame.row4, a)
	append ov.lines #(p2 * frame, b)
	AlecTools_addDimension ov a b (frame.row2 * ((AlecDimension_standard())["endSize"] / 2)) (abs p2.x)
)

-- the sides of the angle picked so far, with the mouse p as the next point
fn AlecDimension_angleOverlay ov p =
(
	local points = AlecDimension_picked + #(p)
	if AlecDimension_pickBy == 1 then
		for i = 2 to points.count do append ov.lines #(points[1], points[i])
	else
		for i = 2 to points.count by 2 do append ov.lines #(points[i - 1], points[i])
)

-- the points of the circle picked so far and, with 2 of them, the circle through the mouse p
fn AlecDimension_circleOverlay ov p =
(
	local points = AlecDimension_picked + #(p)
	if points.count == 2 do append ov.lines #(points[1], points[2])
	if points.count == 3 do
	(
		local c = AlecTools_circle3P points[1] points[2] points[3]
		if c != undefined do
		(
			AlecTools_addArc ov [0, 0, 0] [1, 0, 0] [0, 1, 0] c[2] (AlecDimension_planeFrame c[3] c[1]) AlecTools_drawColor
			append ov.labels #(c[1], "R " + units.formatValue c[2])
		)
	)
)

fn AlecDimension_draw = if AlecDimension_overlay != undefined do AlecTools_drawOverlay AlecDimension_overlay

-- a picked point: unsnapped it goes on the plane there is, else it is the point as it is
fn AlecDimension_pickAt plane viewPt worldPt snapped =
	if snapped or plane == undefined then worldPt else AlecTools_ucsPlanePoint plane viewPt worldPt false

fn AlecDimension_makePreview =
(
	local p = AlecDimension_placed
	with undo off
	(
		AlecDimension_preview = AlecDimension_create AlecDimension_dimKind AlecDimension_frame p[1] offset:p[2] direction:p[3] \
			styleName:(AlecDimension_currentStyle()) helper:false
	)
	AlecTools_keepFromSnaps #(AlecDimension_preview)
)

-- the placement with the line, arc or leader through the mouse
fn AlecDimension_placeAt viewPt worldPt snapped =
(
	local p = AlecDimension_placed
	local q = AlecDimension_localOn AlecDimension_frame (AlecTools_ucsPlanePoint AlecDimension_frame viewPt worldPt snapped)
	AlecDimension_place AlecDimension_dimKind p[1] p[2] p[3] q
)

fn AlecDimension_movePreview placed =
(
	local old = AlecDimension_placed
	if abs (placed[2] - old[2]) > AlecTools_tiny or placed[3] != old[3] or distance placed[1][2] old[1][2] > AlecTools_tiny do
	(
		AlecDimension_placed = placed
		with undo off
		(
			local ca = AlecDimension_data AlecDimension_preview
			ca.pts = placed[1]
			ca.offset = placed[2]
			ca.direction = placed[3]
			AlecDimension_build AlecDimension_preview helper:false
		)
	)
)

-- the dimension of the current frame and placement, in one undo step. Linear goes on along its line, a baseline takes more points,
-- the others start the next one
fn AlecDimension_commit =
(
	AlecDimension_removePreview()
	local p = AlecDimension_placed
	local label = AlecDimension_title AlecDimension_kind
	local node = undefined
	undo label on
	(
		node = AlecDimension_create AlecDimension_dimKind AlecDimension_frame p[1] offset:p[2] direction:p[3] \
			styleName:(AlecDimension_currentStyle())
	)
	AlecDimension_picked = #()
	AlecDimension_baseNode = node
	AlecDimension_stage = case AlecDimension_kind of (#linear: #chain; #baseline: #more; default: (AlecDimension_firstStage()))
)

-- OK, Enter or a right click while creating: the dimension that follows the mouse is made as it is
fn AlecDimension_createFinish =
	if AlecDimension_session == undefined and AlecDimension_placed != undefined and findItem #(#offset, #arc, #leader) AlecDimension_stage > 0 do
		AlecDimension_commit()

-- a further click of a baseline: the point goes into it, one undo step
fn AlecDimension_addLevel p =
(
	local node = AlecDimension_baseNode
	local q = AlecDimension_localOn AlecDimension_frame p
	if not isValidNode node then AlecDimension_stage = #first
	else if abs q.x < AlecTools_tiny then AlecTools_hint "That is the 0 point: click another one"
	else
	(
		local label = AlecDimension_title #baseline
		undo label on
		(
			local ca = AlecDimension_data node
			ca.pts = (for v in ca.pts collect v) + #(q)
			AlecDimension_build node
		)
	)
)

-- the next dimension of the line: #(frame, placement) from the last point to p, or undefined
fn AlecDimension_chainTo p =
(
	local last = AlecDimension_placed
	local r = AlecDimension_dimFrame AlecDimension_frame (last[1][2] * AlecDimension_frame) p 2
	if r != undefined then #(r[1], #(#([0, 0, 0], r[2]), last[2] - last[1][2].y, last[3]))
)

fn AlecDimension_createTrack ov viewPt worldPt snapped =
(
	local stage = AlecDimension_stage
	if stage == #face then
	(
		local f = AlecTools_faceUnder viewPt
		AlecDimension_faceEdges = if f == undefined then #() else f[3]
		join ov.lines AlecDimension_faceEdges
	)
	else if stage == #points then
	(
		local points = AlecDimension_clicked + #(worldPt)
		if points.count > 1 do AlecTools_addPolygon ov points
	)
	else if stage == #second then
	(
		local p = AlecTools_ucsPlanePoint AlecDimension_plane viewPt worldPt snapped
		local r = AlecDimension_dimFrame AlecDimension_plane AlecDimension_picked[1] p AlecDimension_direction
		if r != undefined do AlecDimension_lineOverlay ov r[1] r[2] 0.0
	)
	else if stage == #angle then AlecDimension_angleOverlay ov (AlecDimension_pickAt AlecDimension_plane viewPt worldPt snapped)
	else if stage == #circle then AlecDimension_circleOverlay ov worldPt
	else if stage == #chain then
	(
		local found = AlecDimension_chainTo (AlecTools_ucsPlanePoint AlecDimension_frame viewPt worldPt snapped)
		if found != undefined do AlecDimension_lineOverlay ov found[1] found[2][1][2] found[2][2]
	)
	else if stage == #more then
	(
		local p = AlecTools_ucsPlanePoint AlecDimension_frame viewPt worldPt snapped
		local q = AlecDimension_localOn AlecDimension_frame p
		append ov.lines #(p, [q.x, AlecDimension_placed[2], 0] * AlecDimension_frame)
		append ov.labels #(p, (if q.x < 0 then "-" else "+") + units.formatValue (abs q.x))
	)
	else if findItem #(#offset, #arc, #leader) stage > 0 do AlecDimension_movePreview (AlecDimension_placeAt viewPt worldPt snapped)
)

-- the frame and points are known: the dimension follows the mouse from now
fn AlecDimension_startPlacing frame placed stage =
(
	AlecDimension_frame = frame
	AlecDimension_placed = placed
	AlecDimension_stage = stage
	AlecDimension_makePreview()
)

-- the last point of an angle or a circle: dropped when the points give nothing
fn AlecDimension_pointsDone =
(
	local eye = AlecDimension_toEye (viewport.getTM())
	local p = AlecDimension_picked
	local angle = AlecDimension_dimKind == "angle"
	local r = undefined
	if angle then
	(
		local sides = AlecDimension_angleSides p (AlecDimension_pickBy == 2) AlecDimension_plane
		if sides != undefined do r = AlecDimension_angleFrame AlecDimension_plane sides eye
	)
	else r = AlecDimension_radiusFrame p eye
	if r == undefined then
	(
		AlecTools_hint (if angle then "The sides are on one line" else "The 3 points are on one line")
		deleteItem p p.count
	)
	else if angle then AlecDimension_startPlacing r[1] #(r[2], (amin (length r[2][2]) (length r[2][3])) / 2, 1) #arc
	else AlecDimension_startPlacing r[1] #(r[2], r[2][2].x * 1.3, 1) #leader
)

fn AlecDimension_clickFace viewPt =
(
	local f = AlecTools_faceUnder viewPt
	if f != undefined do
	(
		AlecDimension_fixedPlane = AlecDimension_planeFrame f[2] f[1]
		AlecDimension_stage = AlecDimension_firstStage()
	)
)

fn AlecDimension_clickPlanePoint worldPt =
(
	append AlecDimension_clicked worldPt
	if AlecDimension_clicked.count == 3 do
	(
		local p = AlecDimension_clicked
		local f = AlecTools_threePointFrame p[1] p[2] p[3]
		if f == undefined then
		(
			AlecTools_hint "The 3 points are on one line"
			deleteItem AlecDimension_clicked 3
		)
		else
		(
			local normal = AlecDimension_facing f.row3 (AlecDimension_toEye (viewport.getTM()))
			AlecDimension_fixedPlane = AlecDimension_planeFrame normal p[1]
			AlecDimension_stage = AlecDimension_firstStage()
		)
	)
)

-- a point of an angle; the first one sets the plane the others go on (From points: none)
fn AlecDimension_clickAnglePoint viewPt worldPt snapped =
(
	local first = AlecDimension_picked.count == 0
	local p = AlecDimension_pickAt (if first then AlecDimension_fixedPlane else AlecDimension_plane) viewPt worldPt snapped
	if first do AlecDimension_plane = if AlecDimension_planeMode == 0 then undefined \
		else AlecDimension_planeFor AlecDimension_planeMode p (viewport.getTM())
	append AlecDimension_picked p
	if AlecDimension_picked.count == AlecDimension_needed() do AlecDimension_pointsDone()
)

fn AlecDimension_createClick viewPt worldPt snapped =
(
	local stage = AlecDimension_stage
	if stage == #face then AlecDimension_clickFace viewPt
	else if stage == #points then AlecDimension_clickPlanePoint worldPt
	else if stage == #first then
	(
		local p = AlecDimension_pickAt AlecDimension_fixedPlane viewPt worldPt snapped
		AlecDimension_plane = AlecDimension_planeFor AlecDimension_planeMode p (viewport.getTM())
		AlecDimension_picked = #(p)
		AlecDimension_stage = #second
	)
	else if stage == #second then
	(
		local p = AlecTools_ucsPlanePoint AlecDimension_plane viewPt worldPt snapped
		local r = AlecDimension_dimFrame AlecDimension_plane AlecDimension_picked[1] p AlecDimension_direction
		if r == undefined then AlecTools_hint "No length there: click another point"
		else AlecDimension_startPlacing r[1] #(#([0, 0, 0], r[2]), 0.0, AlecDimension_direction) #offset
	)
	else if stage == #angle then AlecDimension_clickAnglePoint viewPt worldPt snapped
	else if stage == #circle then
	(
		append AlecDimension_picked worldPt
		if AlecDimension_picked.count == 3 do AlecDimension_pointsDone()
	)
	else if stage == #chain then
	(
		local found = AlecDimension_chainTo (AlecTools_ucsPlanePoint AlecDimension_frame viewPt worldPt snapped)
		if found == undefined then AlecTools_hint "No length there: click another point"
		else
		(
			AlecDimension_frame = found[1]
			AlecDimension_placed = found[2]
			AlecDimension_commit()
		)
	)
	else if stage == #more then AlecDimension_addLevel (AlecTools_ucsPlanePoint AlecDimension_frame viewPt worldPt snapped)
	else
	(
		AlecDimension_placed = AlecDimension_placeAt viewPt worldPt snapped
		AlecDimension_commit()
	)
)

-- edit

-- the style values an edited state is built with: its style in the session's style copy, else undefined (the scene's)
fn AlecDimension_editBase s =
(
	local c = AlecDimension_session.styles
	if c != undefined and hasDictValue c.styles s.styleName then c.styles[s.styleName]
)

-- shows the states on the dimensions (transform: their transforms too)
fn AlecDimension_editShow states transform:false =
(
	local sess = AlecDimension_session
	sess.shown = states
	if transform do sess.moved = true
	with undo off for i = 1 to sess.nodes.count do
		AlecDimension_write sess.nodes[i] states[i] transform:sess.moved base:(AlecDimension_editBase states[i])
)

-- the session's style copy, made at its first use
fn AlecDimension_editCopy =
(
	local sess = AlecDimension_session
	if sess.styles == undefined do sess.styles = AlecDimension_styleCopyOpen()
	sess.styles
)

-- the session's style copy dropped, the other dimensions it showed on back as they were; gives the copy (undefined: none)
fn AlecDimension_editDropCopy =
(
	local c = AlecDimension_session.styles
	AlecDimension_session.styles = undefined
	if c != undefined do AlecDimension_styleCopyRestore c
	c
)

-- the style names the edit offers: the session's style copy's, else the scene's
fn AlecDimension_editStyleNames =
(
	local c = AlecDimension_session.styles
	if c == undefined then AlecDimension_styleNames() else AlecDimension_styleCopyNames c
)

-- the style values of the first edited dimension, without its overrides
fn AlecDimension_editStyle =
(
	local sess = AlecDimension_session
	local base = AlecDimension_editBase sess.pending[1]
	if base == undefined then AlecDimension_baseStyle (AlecDimension_data sess.nodes[1]) else base
)

-- the look of the first edited dimension: its style values with its overrides
fn AlecDimension_editLook = AlecDimension_merge (AlecDimension_editStyle()) (AlecDimension_fromJson AlecDimension_session.pending[1].overrides)

-- Save to style: the first edited dimension's overrides go into its style (in the style copy, written at OK); the edited
-- dimensions of that style are left with none, its other dimensions show it
fn AlecDimension_editSaveToStyle =
(
	local sess = AlecDimension_session
	local s = sess.pending[1]
	local name = s.styleName
	local look = AlecDimension_editLook()
	local c = AlecDimension_editCopy()
	if hasDictValue c.styles name then c.styles[name] = look else AlecDimension_styleCopyAdd c name look
	for p in sess.pending where p.styleName == name do p.overrides = "{}"
	AlecDimension_editShow sess.pending
	AlecDimension_styleCopyPreview c #(name) skip:sess.nodes
)

-- New style from this: the first edited dimension's look becomes the style name (in the style copy, written at OK); every edited
-- dimension gets it, with no overrides
fn AlecDimension_editNewStyle name =
(
	local sess = AlecDimension_session
	local look = AlecDimension_editLook()
	AlecDimension_styleCopyAdd (AlecDimension_editCopy()) name look
	for p in sess.pending do
	(
		p.styleName = name
		p.overrides = "{}"
	)
	AlecDimension_editShow sess.pending
)

fn AlecDimension_editOpen nodes =
(
	local states = for n in nodes collect AlecDimension_stateOf n
	AlecDimension_session = AlecDimension_Edit nodes:nodes originals:states pending:(for s in states collect AlecDimension_copyState s)
)

-- a property of every edited dimension (key: its name in AlecDimension_State)
fn AlecDimension_editSet key value =
(
	for s in AlecDimension_session.pending do setProperty s (key as name) value
	AlecDimension_editShow AlecDimension_session.pending
)

-- a style value of every edited dimension: overridden with value when enabled, else back to the style's
fn AlecDimension_editOverride key enabled value =
(
	for s in AlecDimension_session.pending do
	(
		local d = AlecDimension_fromJson s.overrides
		if enabled then d[key] = value else removeDictValue d key
		s.overrides = AlecDimension_toJson d
	)
	AlecDimension_editShow AlecDimension_session.pending
)

-- Clear overrides: every edited dimension follows its style again
fn AlecDimension_editClearOverrides = AlecDimension_editSet "overrides" "{}"

-- for the caddy, from the first dimension: the style values in use, the overridden keys and the dimension's own values, as JSON
fn AlecDimension_editInfo =
(
	local sess = AlecDimension_session
	local s = sess.pending[1]
	local d = Dictionary #string
	local over = AlecDimension_fromJson s.overrides
	d["style"] = AlecDimension_editLook()
	local names = ""
	for k in AlecDimension_editStyleNames() do names += (if names == "" then "" else "|") + k
	d["styleNames"] = names
	local on_ = ""
	for k in over.keys do on_ += (if on_ == "" then "" else ",") + k
	d["on"] = on_
	for key in #("styleName", "textOverride", "prefix", "suffix", "textRotate", "textFlip", "textTilt") do
		d[key] = getProperty s (key as name)
	d["count"] = sess.nodes.count
	d["kind"] = toLower ((AlecDimension_group s.kind) as string)
	d["dimKind"] = s.kind
	AlecDimension_toJson d
)

-- a state with its line, arc or leader through the mouse
fn AlecDimension_placedState s viewPt worldPt snapped =
(
	local q = AlecDimension_localOn s.tm (AlecTools_ucsPlanePoint s.tm viewPt worldPt snapped)
	local r = AlecDimension_place s.kind s.pts s.offset s.direction q
	local n = AlecDimension_copyState s
	n.pts = r[1]
	n.offset = r[2]
	n.direction = r[3]
	n
)

-- a plain function: the collect inside the caller raises "Bad free thunk"
fn AlecDimension_placedStates states viewPt worldPt snapped = for s in states collect AlecDimension_placedState s viewPt worldPt snapped

-- a state whose text faces the view: Flip so it reads left to right there, Tilt about its line so it turns to the eye
fn AlecDimension_facedState s viewTM =
(
	local along = AlecDimension_textAlong s.kind s.pts s.direction
	local line = (matrix3 along (cross [0, 0, 1] along) [0, 0, 1] [0, 0, 0]) * s.tm
	local sgn = if dot line.row1 (inverse viewTM).row1 < 0 then -1 else 1
	local eye = AlecDimension_toEye viewTM
	local n = AlecDimension_copyState s
	n.textFlip = sgn != AlecDimension_readSign line
	n.textTilt = atan2 (-(dot (sgn * normalize line.row2) eye)) (dot (normalize line.row3) eye)
	n
)

fn AlecDimension_facedStates states viewTM = for s in states collect AlecDimension_facedState s viewTM

-- Face view: the edited dimensions' text faces the active view (a camera's too)
fn AlecDimension_editFaceView =
(
	local sess = AlecDimension_session
	sess.pending = AlecDimension_facedStates sess.pending (viewport.getTM())
	AlecDimension_editShow sess.pending
)

-- a state with the style, overrides and text orientation of the state src (of any kind)
fn AlecDimension_matchedState s src =
(
	local n = AlecDimension_copyState s
	for key in #(#styleName, #overrides, #textRotate, #textFlip, #textTilt) do setProperty n key (getProperty src key)
	n
)

fn AlecDimension_matchedStates states src = for s in states collect AlecDimension_matchedState s src

-- a dimension Match style can copy from: not one being edited
fn AlecDimension_isSource o = AlecDimension_data o != undefined and findItem AlecDimension_session.nodes o == 0

fn AlecDimension_pickSource = pickObject filter:AlecDimension_isSource

-- Match style: a picked dimension's look onto the edited ones
fn AlecDimension_runMatch =
(
	local src = AlecTools_withPickTag "Match style: click the dimension to copy from" AlecDimension_pickSource
	local sess = AlecDimension_session
	if isValidNode src and sess != undefined do
	(
		sess.pending = AlecDimension_matchedStates sess.pending (AlecDimension_stateOf src)
		AlecDimension_editShow sess.pending
		(python.import "AlecTools_caddy").tell_open "refresh"
	)
)

-- the ends of the edited dimensions: #(world point, state, 1 for P1 or 2 for P2)
fn AlecDimension_ends =
(
	local r = #()
	for s in AlecDimension_session.pending do
	(
		append r #(s.tm.row4, s, 1)
		append r #(s.pts[2] * s.tm, s, 2)
	)
	r
)

-- the end nearest the mouse on screen
fn AlecDimension_endAt viewPt =
(
	local best = undefined
	local bestDist = 1e30
	for e in AlecDimension_ends() do
	(
		local d = AlecTools_screenDistance viewPt e[1] e[1]
		if d < bestDist do (best = e; bestDist = d)
	)
	best
)

-- #(frame, placement, style) of a linear dimension's state set as just made with its last point at the end k (the chain goes on
-- from there, in its style)
fn AlecDimension_chainStart s k =
	#(s.tm, #((if k == 2 then #([0, 0, 0], s.pts[2]) else #(s.pts[2], [0, 0, 0])), s.offset, s.direction), s.styleName)

-- a point of a re-pick: a circle's in 3D, the others' on the dimension's plane
fn AlecDimension_repickAt s viewPt worldPt snapped =
	if (AlecDimension_group s.kind) == #radius then worldPt else AlecTools_ucsPlanePoint s.tm viewPt worldPt snapped

fn AlecDimension_editTrack ov viewPt worldPt snapped =
(
	local sess = AlecDimension_session
	case AlecDimension_stage of
	(
		#moveOffset: AlecDimension_editShow (AlecDimension_placedStates sess.pending viewPt worldPt snapped)
		#repick:
		(
			local s = sess.pending[1]
			local points = AlecDimension_picked + #(AlecDimension_repickAt s viewPt worldPt snapped)
			if points.count == AlecDimension_pickCount s.kind then
			(
				local n = AlecDimension_repick s points
				if n != undefined do AlecDimension_editShow #(n) transform:true
			)
			else AlecTools_addPickPath ov points yellow
			for p in AlecDimension_picked do append ov.points #(p, yellow)
		)
		#continue:
		(
			local near = AlecDimension_endAt viewPt
			for e in AlecDimension_ends() where e[1] != near[1] do append ov.points #(e[1], yellow)
			AlecTools_addFoundPoint ov near[1]
		)
	)
)

-- gives #stop when the pick is done
fn AlecDimension_editClick viewPt worldPt snapped =
(
	local sess = AlecDimension_session
	AlecDimension_editTrack AlecDimension_overlay viewPt worldPt snapped
	case AlecDimension_stage of
	(
		#moveOffset: (sess.pending = sess.shown; #stop)
		#repick:
		(
			local s = sess.pending[1]
			local points = AlecDimension_picked + #(AlecDimension_repickAt s viewPt worldPt snapped)
			if points.count < AlecDimension_pickCount s.kind then (AlecDimension_picked = points; undefined)
			else
			(
				local n = AlecDimension_repick s points
				if n == undefined then (AlecTools_hint "No dimension there: click another point"; undefined)
				else
				(
					sess.pending = #(n)
					#stop
				)
			)
		)
		#continue:
		(
			local near = AlecDimension_endAt viewPt
			AlecDimension_continueFrom = AlecDimension_chainStart near[2] near[3]
			#stop
		)
	)
)

-- Reset: the old values shown again, the edit stays open
fn AlecDimension_editReset =
(
	local sess = AlecDimension_session
	AlecDimension_editDropCopy()
	sess.pending = for s in sess.originals collect AlecDimension_copyState s
	AlecDimension_editShow sess.pending
	redrawViews()
)

-- OK: the old values come back unrecorded, then the new ones go in as one undo step
fn AlecDimension_editAccept =
(
	local sess = AlecDimension_session
	if sess != undefined do
	(
		AlecTools_releaseSnaps()
		local c = AlecDimension_editDropCopy()
		AlecDimension_editShow sess.originals
		local label = AlecDimension_title AlecDimension_kind
		-- the styles first: an edited dimension may have a style that is new in them
		undo label on
		(
			if c != undefined do AlecDimension_styleCopyWrite c skip:sess.nodes
			for i = 1 to sess.nodes.count do AlecDimension_write sess.nodes[i] sess.pending[i] transform:sess.moved
		)
		AlecDimension_session = undefined
		redrawViews()
	)
)

-- the tool

fn AlecDimension_stop =
(
	if AlecDimension_toolOn == true do
	(
		AlecDimension_stopping = true
		AlecTools_stopTool()
		AlecDimension_stopping = false
	)
)

-- the edit caddy closed: without OK the old values come back
fn AlecDimension_editEnd =
(
	if AlecDimension_session != undefined do
	(
		AlecTools_releaseSnaps()
		AlecDimension_editDropCopy()
		AlecDimension_editShow AlecDimension_session.originals
		AlecDimension_session = undefined
		redrawViews()
	)
	AlecDimension_stop()
	AlecTools_clickEnd()
)

-- the create caddy closed: the command ends for good
fn AlecDimension_createEnd =
(
	AlecDimension_wanted = undefined
	AlecDimension_stop()
)

-- an option of the create caddy changed: the command starts again with it
fn AlecDimension_restart a b c =
(
	AlecDimension_wanted = #(a, b, c)
	AlecDimension_stop()
)

fn AlecDimension_track viewPt worldPt snapped =
(
	local ov = AlecTools_Overlay()
	if AlecDimension_session == undefined then AlecDimension_createTrack ov viewPt worldPt snapped
	else AlecDimension_editTrack ov viewPt worldPt snapped
	if findItem #(#second, #angle, #circle) AlecDimension_stage > 0 do for p in AlecDimension_picked do append ov.points p
	for p in AlecDimension_clicked where AlecDimension_stage == #points do append ov.points p
	if snapped do ov.snap = worldPt
	AlecDimension_overlay = ov
	replacePrompt (AlecDimension_prompt())
	if AlecDimension_session == undefined and ov.labels.count > 0 do (python.import "AlecTools_caddy").show_result ov.labels[1][2]
	redrawViews()
)

-- a click in the viewport: create or edit; gives #stop when the tool ends
fn AlecDimension_click viewPt p snapped =
(
	local result = undefined
	if AlecDimension_session == undefined then AlecDimension_createClick viewPt p snapped
	else result = AlecDimension_editClick viewPt p snapped
	if result != #stop do AlecDimension_track viewPt p snapped
	result
)

tool AlecDimension_tool
(
	on start do
	(
		AlecDimension_toolOn = true
		AlecDimension_overlay = AlecTools_Overlay()
		AlecTools_beginOverlayTool AlecDimension_draw undefined
	)
	on freeMove do if not (AlecTools_overCaddy()) do AlecTools_atCursor AlecDimension_track worldPoint
	on mouseMove clickno do if not (AlecTools_overCaddy()) do AlecTools_atCursor AlecDimension_track worldPoint
	-- the first click comes twice, on press (1) and on release (2): the release is skipped
	on mousePoint clickno do if clickno != 2 do
	(
		local c = AlecTools_caddyClick()
		if c != undefined then c
		else AlecTools_atCursor AlecDimension_click worldPoint
	)
	on stop do
	(
		AlecDimension_toolOn = false
		AlecDimension_removePreview()
		AlecDimension_overlay = undefined
		AlecTools_freePick()
		AlecTools_endOverlayTool()
		-- while creating a right click is OK (keeps the dimension being placed) and Esc is Cancel, both end the command; while
		-- editing either only ends the pick
		if AlecDimension_session == undefined and AlecDimension_stopping != true and not AlecTools_caddyStopAsked \
			and AlecDimension_wanted == undefined do
		(
			local caddy = python.import "AlecTools_caddy"
			if caddy.key_down caddy.VK_ESCAPE then AlecTools_closeCaddy() else caddy.accept_open()
		)
		AlecTools_caddyStopAsked = false
	)
)

fn AlecDimension_startTool = startTool AlecDimension_tool snap:#3D prompt:(AlecDimension_prompt())

fn AlecDimension_withSnaps = AlecTools_withSnaps AlecDimension_startTool ownMark:true

-- the caddy's 3 choices of a command before any was made (see AlecDimension_createReset)
fn AlecDimension_defaults kind = case kind of
(
	#angle: #(1, 0, 0)
	#radius: #(1, 0, 0)
	#baseline: #(1, 1, 1)
	default: #(1, 1, 0)
)

-- the choices to start a command with: the ones kept for this scene, the defaults when none (or older ones of 2)
fn AlecDimension_choices kind =
(
	local kept = AlecTools_recallSettings (AlecDimension_title kind) (AlecDimension_defaults kind)
	if kept.count == 3 then kept else AlecDimension_defaults kind
)

fn AlecDimension_createRun =
(
	AlecTools_runPython "dimension/dimensionCaddy.py"
	AlecDimension_wanted = AlecDimension_choices AlecDimension_kind
	while AlecDimension_wanted != undefined do
	(
		local w = AlecDimension_wanted
		AlecDimension_wanted = undefined
		AlecDimension_createReset w[1] w[2] w[3]
		-- an edit's Continue: the line goes on from the end it picked
		if AlecDimension_continueFrom != undefined do
		(
			AlecDimension_frame = AlecDimension_continueFrom[1]
			AlecDimension_placed = AlecDimension_continueFrom[2]
			AlecDimension_stage = #chain
			AlecDimension_continueFrom = undefined
		)
		AlecDimension_withSnaps()
	)
	replacePrompt ""
)

-- a button of the edit caddy: #moveOffset, #repick, #continue or #match, run by the loop of AlecDimension_editRun once the click
-- tool has ended
fn AlecDimension_editPick kind =
(
	AlecDimension_session.pick = kind
	AlecTools_clickEnd()
)

-- Continue picked an end: the edit is kept and its caddy closes; AlecDimension_command then chains from that end
fn AlecDimension_continueNow =
(
	AlecDimension_editAccept()
	AlecTools_closeCaddy()
	AlecTools_rememberSettings "Dimension style" AlecDimension_continueFrom[3]
)

fn AlecDimension_runPick =
(
	local sess = AlecDimension_session
	local pick = sess.pick
	sess.pick = undefined
	if pick == #match then AlecDimension_runMatch()
	else
	(
		AlecDimension_stage = pick
		AlecDimension_picked = #()
		AlecTools_keepFromSnaps sess.nodes
		AlecTools_withPickTag (AlecDimension_prompt()) AlecDimension_withSnaps
		AlecTools_releaseSnaps()
		-- a pick ended half way shows what was there before it
		if AlecDimension_session != undefined do AlecDimension_editShow sess.pending
		if AlecDimension_continueFrom != undefined do AlecDimension_continueNow()
	)
	replacePrompt ""
)

fn AlecDimension_editRun nodes =
(
	AlecDimension_editOpen nodes
	AlecTools_runPython "dimension/dimensionCaddy.py"
	while AlecDimension_session != undefined do
		if AlecDimension_session.pick == undefined then AlecTools_clickLoop() else AlecDimension_runPick()
)

-- the selected dimensions of a command's group
fn AlecDimension_isKind o kind = (local d = AlecDimension_data o; d != undefined and AlecDimension_group d.dimKind == kind)

fn AlecDimension_selected kind = for o in selection where AlecDimension_isKind o kind collect o

-- one command: edit the selected dimensions, else create. kind: the macro's
fn AlecDimension_command kind =
(
	AlecTools_closeCaddy()
	AlecDimension_session = undefined
	AlecDimension_continueFrom = undefined
	AlecDimension_section = case kind of
	(
		#linear: "DimensionLinear"
		#angle: "DimensionAngle"
		#radius: "DimensionRadius"
		#baseline: "DimensionBaseline"
	)
	local nodes = AlecDimension_selected kind
	AlecDimension_kind = kind
	if nodes.count > 0 do AlecDimension_editRun nodes
	-- nothing selected, or an edit's Continue: the create command
	if nodes.count == 0 or AlecDimension_continueFrom != undefined do AlecDimension_createRun()
)

-- a macro's entry. Run while a dimension command is open (inside its wait), that one ends and this one starts after it. The command
-- panel is on Create meanwhile (the Modify tab makes every rebuild slow), then back on its tab
fn AlecDimension_run kind =
(
	AlecDimension_next = kind
	if AlecDimension_looping == true then AlecTools_closeCaddy()
	else
	(
		AlecDimension_looping = true
		local panel = AlecTools_createPanel()
		try
		(
			while AlecDimension_next != undefined do
			(
				local asked = AlecDimension_next
				AlecDimension_next = undefined
				AlecDimension_command asked
			)
		)
		catch (AlecDimension_looping = false; AlecDimension_next = undefined; AlecTools_restorePanel panel; throw())
		AlecDimension_looping = false
		AlecTools_restorePanel panel
	)
)
