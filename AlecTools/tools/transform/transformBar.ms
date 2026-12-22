-- Transform - Move / Rotate / Scale by Points: AutoCAD's MOVE, ROTATE, SCALE and COPY in Max, with Polyline's command line
-- (lib/AlecTools_commandBar.py) along the bottom of the active viewport. The selected objects follow the mouse from a base point,
-- made in one undo. V, O, L (or the mode chips, or another mode's macro) switch the mode, the base kept.
--   Base point: a click (snaps: S), typed coordinates (10,15 / 10,15,5) or a point option (m, f, bb, fr, i, x, ac, av, fc, filters).
--   Move: the second point, a click, typed (@10,15[,5] or @10<45 from the base, 10 = that far toward the mouse, 10,15 absolute),
--   a point option (pp too), Ortho / Polar, <45 an angle lock, pa Parallel (along an edge, a straight spline segment or 2 points).
--   Rotate: about the base, around the drawing plane's normal: a typed angle (degrees, counterclockwise) or a point (its angle from
--   the plane's X); pa: turned by the line's angle. Scale: uniform about the base: a typed factor (2, 0.5, 1/3) or a point (its
--   distance in system units, as AutoCAD). K Reference (also before the base): 2 points give the old angle, then the new one.
--   Scale starts with Reference on (K: off): 2 points give the length to change (kept drawn with its value), then 2 points (or
--   a typed number) the length it becomes; scaled about the pivot: the 1st point, or J at any step: the next click (marked).
--   Reference points can snap to what moves.
--   C Copy on / off: what follows the mouse is a copy (made for the preview, no undo), the originals stay where they were (and can
--   be snapped to); at the second point the copy is made there in one undo and selected. Enter / OK / right click on an empty box:
--   done. Esc, Cancel, the macro again: the selection back where it was, no copy.
--   What follows the mouse is kept out of the snaps meanwhile (frozen, lib AlecTools_keepFromSnaps).
-- The typed points, the point options and the viewport tool are shared (lib/typedPoint*.ms, state in AlecTools_pt).
-- Top level objects only (an object with a selected ancestor follows it), USD prims are left out. No sub-objects yet.

AlecTools_closeCaddy()

-- command keys: #(letter, command), the UCS keys shared; no shared word starts with one
global AlecTransformBar_commands = #(#("c", #copy), #("k", #reference), #("j", #pivot), #("v", #move), #("o", #rotate),
	#("l", #scale))

global AlecTransformBar_mode = #move     -- #move, #rotate, #scale
global AlecTransformBar_selected = #()  -- the selected objects (no USD prims), what a copy clones
global AlecTransformBar_nodes = #()     -- the moved ones: the top level of the selected
global AlecTransformBar_start = #()     -- their transforms at the start
global AlecTransformBar_ghosts = #()    -- Copy: the copy made for the preview (no undo), it follows the mouse
global AlecTransformBar_moved = #()     -- what follows the mouse: the top level of the ghosts with Copy on, else the nodes
global AlecTransformBar_movedStart = #()  -- their transforms at the start
global AlecTransformBar_basePoint = undefined  -- the base point, undefined before it
global AlecTransformBar_ref = false     -- K: Reference on
global AlecTransformBar_refPoints = #() -- its 2 points (the old angle / length)
global AlecTransformBar_refLen = undefined  -- Scale: the reference length typed, in place of its 2 points
global AlecTransformBar_pivotAsked = false  -- J: Scale with Reference: the next click is the pivot
global AlecTransformBar_newPoints = #() -- Scale with Reference: the new length's points
global AlecTransformBar_copy = false    -- C: a copy goes to the second point, the originals stay
global AlecTransformBar_minFactor = 0.0001  -- a smaller scale factor is refused

-- the base: the one clicked; Scale with Reference: the pivot (J), else the Reference's 1st point
fn AlecTransformBar_base =
	if AlecTransformBar_basePoint != undefined then AlecTransformBar_basePoint
	else if AlecTransformBar_mode == #scale and AlecTransformBar_ref and AlecTransformBar_refPoints.count > 0 then AlecTransformBar_refPoints[1]
	else undefined

fn AlecTransformBar_label = case AlecTransformBar_mode of (#rotate: "Transform - Rotate by Points"; #scale: "Transform - Scale by Points"; default: "Transform - Move by Points")

-- Reference on and the old angle / length not given yet
fn AlecTransformBar_refPicking = AlecTransformBar_ref and AlecTransformBar_refLen == undefined and AlecTransformBar_refPoints.count < 2

-- Scale with Reference: the new length by 2 points
fn AlecTransformBar_newBy2 = AlecTransformBar_mode == #scale and AlecTransformBar_ref

-- Scale with Reference, its length given, the new length's 1st point not yet
fn AlecTransformBar_newPicking = AlecTransformBar_newBy2() and not (AlecTransformBar_refPicking()) and AlecTransformBar_newPoints.count == 0

-- Scale's Reference length: typed or its 2 points
fn AlecTransformBar_refLength =
	if AlecTransformBar_refLen != undefined then AlecTransformBar_refLen else distance AlecTransformBar_refPoints[1] AlecTransformBar_refPoints[2]

-- where the second point is measured from: the new length's 1st point, else the base
fn AlecTransformBar_from = if AlecTransformBar_newBy2() then AlecTransformBar_newPoints[1] else AlecTransformBar_base()

-- a point is asked that is not the second one: the base, the Reference's, the new length's 1st, J's pivot
fn AlecTransformBar_asking =
	AlecTransformBar_base() == undefined or AlecTransformBar_refPicking() or AlecTransformBar_newPicking() or AlecTransformBar_pivotAsked

-- m (world) about the point c
fn AlecTransformBar_about m c = transMatrix (-c) * m * transMatrix c

-- uniform scale by f about the base
fn AlecTransformBar_scaleAbout f = AlecTransformBar_about (scaleMatrix ([1, 1, 1] * f)) (AlecTransformBar_base())

-- what p gives from the base: Rotate the angle (degrees), Scale the factor, less the Reference's; Move undefined
fn AlecTransformBar_amount p =
(
	local base = AlecTransformBar_base()
	local r = AlecTransformBar_refPoints
	case AlecTransformBar_mode of
	(
		#rotate: (AlecTools_ptAngle (p - base)) - (if AlecTransformBar_ref then AlecTools_ptAngle (r[2] - r[1]) else 0)
		#scale: (distance p (AlecTransformBar_from())) / (if AlecTransformBar_ref then AlecTransformBar_refLength() else 1.0)
		default: undefined
	)
)

-- "" when p can be the second point, else why not
fn AlecTransformBar_why p =
	if distance p (AlecTransformBar_from()) < AlecTools_tiny then
		(if AlecTransformBar_newBy2() then "The same point as the 1st" else "The same point as the base")
	else if AlecTransformBar_mode == #scale and (AlecTransformBar_amount p) < AlecTransformBar_minFactor then "Scale: the factor is too small"
	else ""

-- the change (world) the second point p gives: Move by p - base, Rotate about the base around the plane's normal, Scale about the base
fn AlecTransformBar_change p =
(
	local base = AlecTransformBar_base()
	case AlecTransformBar_mode of
	(
		#rotate: (
			local axis = normalize (AlecTools_ucsDrawFrame()).row3
			AlecTransformBar_about (inverse ((angleAxis (AlecTransformBar_amount p) axis) as matrix3)) base  -- counterclockwise, as lib AlecTools_rotationBetween
		)
		#scale: AlecTransformBar_scaleAbout (AlecTransformBar_amount p)
		default: transMatrix (p - base)
	)
)

-- what follows the mouse changed by m (world) from its start, with the animate and undo state the caller has
fn AlecTransformBar_applyFromStart m =
	for i = 1 to AlecTransformBar_moved.count where isValidNode AlecTransformBar_moved[i] do
		AlecTransformBar_moved[i].transform = AlecTransformBar_movedStart[i] * m

fn AlecTransformBar_restore = AlecTools_restoreTransforms AlecTransformBar_moved AlecTransformBar_movedStart

-- what follows the mouse: the preview copy with Copy on, else the nodes
fn AlecTransformBar_setMoved =
(
	AlecTransformBar_moved = if AlecTransformBar_copy then AlecTools_topLevel AlecTransformBar_ghosts else AlecTransformBar_nodes
	AlecTransformBar_movedStart = if AlecTransformBar_copy then for n in AlecTransformBar_moved collect n.transform else AlecTransformBar_start
)

-- the preview copy deleted (no undo)
fn AlecTransformBar_dropGhosts =
(
	undo off delete (for n in AlecTransformBar_ghosts where isValidNode n collect n)
	AlecTransformBar_ghosts = #()
)

-- the mouse's point as the second point, or undefined while there is none (no base, a pick, the Reference's points, a bad point)
fn AlecTransformBar_second =
(
	local c = AlecTools_pt.cursor
	if c == undefined or AlecTools_pt.sub != undefined or AlecTransformBar_asking() or (AlecTransformBar_why c) != "" then undefined else c
)

-- live (AlecTools_pt.trackFn): the nodes changed for the mouse's point; at their start while there is no second point
fn AlecTransformBar_track =
(
	local p = AlecTransformBar_second()
	local m = if p == undefined then matrix3 1 else AlecTransformBar_change p
	undo off (with animate off AlecTransformBar_applyFromStart m)
)

-- the live text of the command line: what the mouse's point does, "" when nothing
fn AlecTransformBar_readout =
(
	local p = AlecTransformBar_second()
	if p == undefined then ""
	else case AlecTransformBar_mode of
	(
		#rotate: "Rotate " + (formattedPrint (AlecTransformBar_amount p) format:".2f") + AlecTools_ptDegree
		#scale: "Scale " + (formattedPrint (AlecTransformBar_amount p) format:".4g") + (if not AlecTransformBar_ref then "" else
			"  = " + (units.formatValue (distance p (AlecTransformBar_from()))) + " / " + (units.formatValue (AlecTransformBar_refLength())))
		default: "Move " + (units.formatValue (distance p (AlecTransformBar_base()))) + "  < " + \
			(formattedPrint (AlecTools_ptAngle (p - AlecTransformBar_base())) format:".1f") + AlecTools_ptDegree
	)
)

-- what the command line asks, when no pick or held option asks
fn AlecTransformBar_prompt =
	if AlecTransformBar_pivotAsked then "Pivot point (scaled about it):"
	else if AlecTransformBar_newBy2() then
	(
		if AlecTransformBar_refPicking() then
		(
			if AlecTransformBar_refPoints.count == 1 then "Length to change: point 2 of 2"
			else if AlecTransformBar_base() != undefined then "Length to change: a number or point 1 of 2"
			else "Length to change: point 1 of 2 (the pivot, unless J) or"
		)
		else if AlecTransformBar_newPicking() then "New length: a number or point 1 of 2"
		else "New length: point 2 of 2 or"
	)
	else if AlecTransformBar_base() == undefined then "Base point:"
	else if AlecTransformBar_refPicking() then "Reference: point " + ((AlecTransformBar_refPoints.count + 1) as string) + " of 2"
	else case AlecTransformBar_mode of
	(
		#rotate: if AlecTransformBar_ref then "New angle or" else "Angle or"
		#scale: if AlecTransformBar_ref then "New length or" else "Factor or"
		default: "Second point or"
	)

-- the nodes changed by m in one undo; that is their start from now on
fn AlecTransformBar_commit m =
(
	AlecTransformBar_restore()
	local label = AlecTransformBar_label()
	undo label on AlecTransformBar_applyFromStart m
	AlecTransformBar_start = for n in AlecTransformBar_nodes collect (if isValidNode n then n.transform else matrix3 1)
	AlecTransformBar_setMoved()
)

-- clones of the selected (at their start: with Copy on they never move), the top level changed by m; with the undo state the
-- caller has. The snaps are given back first, so the clones keep the originals' frozen state
fn AlecTransformBar_clone m =
(
	AlecTools_releaseSnaps()
	local made = #()
	maxOps.cloneNodes (for n in AlecTransformBar_selected where isValidNode n collect n) cloneType:#copy newNodes:&made
	for n in AlecTools_topLevel made do n.transform = n.transform * m
	made
)

-- the second point with Copy on: the preview copy gone, the copy made there in one undo and selected; the originals stay
fn AlecTransformBar_makeCopy m =
(
	AlecTransformBar_dropGhosts()
	local label = AlecTransformBar_label() + ": Copy"
	undo label on select (AlecTransformBar_clone m)
)

-- what moves kept out of the snaps after the base, given back while points are asked with it at its start (Reference, J's 1st)
fn AlecTransformBar_holdSnaps =
	if AlecTransformBar_asking() then AlecTools_releaseSnaps() else AlecTools_keepFromSnaps (AlecTools_familyOf AlecTransformBar_moved)

-- C: Copy on or off: on, a copy made for the preview follows the mouse and the originals go back where they were; off, the
-- originals follow again. ""
fn AlecTransformBar_setCopy state =
(
	AlecTransformBar_restore()
	AlecTransformBar_dropGhosts()
	AlecTransformBar_copy = state
	if state do AlecTransformBar_ghosts = undo off (AlecTransformBar_clone (matrix3 1))
	AlecTransformBar_setMoved()
	AlecTransformBar_holdSnaps()
	""
)

-- the command line closed (its closed()), also after a Move: the selection back where it was, the preview copy gone, the snaps
-- given back, the tool stopped
fn AlecTransformBar_end =
(
	AlecTransformBar_restore()
	AlecTools_releaseSnaps()
	AlecTransformBar_dropGhosts()
	AlecTools_ptEnd()
)

-- Enter, OK, Esc, Cancel: the bar closes
fn AlecTransformBar_finish =
(
	AlecTransformBar_end()
	AlecTools_closeCaddy()
)

-- the points the live line starts from: the Reference's 1st point while its 2nd is asked; Scale with Reference: the new length's
-- 1st point, else none (the pivot, 1st points); else the base. The snaps held or given back to match
fn AlecTransformBar_setPoints =
(
	local r = AlecTransformBar_refPoints
	AlecTools_pt.points = if AlecTransformBar_pivotAsked then #()
		else if AlecTransformBar_refPicking() and r.count == 1 then #(r[1])
		else if AlecTransformBar_newBy2() then (if AlecTransformBar_newPoints.count == 1 then #(AlecTransformBar_newPoints[1]) else #())
		else if AlecTransformBar_base() == undefined then #()
		else #(AlecTransformBar_base())
	AlecTransformBar_holdSnaps()
)

-- a point of the Reference; "" when taken, else why not
fn AlecTransformBar_addRef p =
(
	local r = AlecTransformBar_refPoints
	if r.count == 1 and distance p r[1] < AlecTools_tiny then "The same point as the 1st"
	else (append r p; AlecTransformBar_setPoints(); "")
)

-- the change m made (Copy: a copy), the bar closes
fn AlecTransformBar_apply m =
(
	if AlecTransformBar_copy then AlecTransformBar_makeCopy m else AlecTransformBar_commit m
	AlecTransformBar_finish()
)

-- J's pivot, the base (not in Scale with Reference), the Reference's points, the new length's 1st point, then the second point:
-- the change made there; "" when taken, else why not
fn AlecTransformBar_add p =
(
	local base = AlecTransformBar_base()
	local why = if AlecTransformBar_asking() then "" else AlecTransformBar_why p
	if why == "" do
	(
		AlecTools_ptUnhold()
		if AlecTransformBar_pivotAsked or (base == undefined and not (AlecTransformBar_newBy2())) then
		(
			AlecTransformBar_basePoint = p
			AlecTransformBar_pivotAsked = false
			AlecTransformBar_setPoints()
		)
		else if AlecTransformBar_refPicking() then why = AlecTransformBar_addRef p
		else if AlecTransformBar_newPicking() then (append AlecTransformBar_newPoints p; AlecTransformBar_setPoints())
		else AlecTransformBar_apply (AlecTransformBar_change p)
	)
	why
)

-- Scale about the base by the typed length word: the Reference's (#refLength) or the new one (#newLength, before its 1st point);
-- "" when taken, else why not
fn AlecTransformBar_setLength kind word =
(
	local f = AlecTools_ptFractionValue word
	if kind == #refLength then (AlecTransformBar_refLen = f; AlecTransformBar_setPoints())
	else AlecTransformBar_apply (AlecTransformBar_scaleAbout (f / AlecTransformBar_refLength()))
	""
)

-- Rotate (AlecTools_pt.parseFn): a typed number after the base is an angle, the point at it from the base; else undefined (shared)
fn AlecTransformBar_parseAngle t =
(
	local a = AlecTools_ptNumber t
	local base = AlecTransformBar_base()
	if a == undefined or base == undefined or AlecTransformBar_refPicking() then undefined
	else
	(
		local c = AlecTools_pt.cursor
		#(#polar, [(if c == undefined or distance c base < AlecTools_tiny then 1.0 else distance c base), a])
	)
)

-- Scale (AlecTools_pt.parseFn): a typed number after the base (2, 0.5, 1/3): the Reference's length before its 1st point, the new
-- length before J's 1st point (both as #command), else the point that far toward the mouse (no mouse yet: along the plane's X)
-- from the base or J's 1st point; undefined (shared) before the base and for the Reference's 2nd point
fn AlecTransformBar_parseFactor t =
(
	local f = AlecTools_ptFractionValue t
	local base = AlecTransformBar_base()
	if f == undefined or base == undefined or AlecTransformBar_pivotAsked or AlecTransformBar_refPoints.count == 1 then undefined
	else if f <= 0 then #(#bad, "Scale: a number more than 0")
	else if AlecTransformBar_refPicking() then #(#command, #refLength, t)
	else if AlecTransformBar_newPicking() then #(#command, #newLength, t)
	else
	(
		local start = AlecTransformBar_from()
		local c = AlecTools_pt.cursor
		#(#polar, [f, (if c == undefined or distance c start < AlecTools_tiny then 0 else AlecTools_ptAngle (c - start))])
	)
)

-- Reference on or off, its points and J cleared; ""
fn AlecTransformBar_resetRef state =
(
	AlecTools_ptUnhold()
	AlecTransformBar_ref = state
	AlecTransformBar_refPoints = #()
	AlecTransformBar_refLen = undefined
	AlecTransformBar_pivotAsked = false
	AlecTransformBar_newPoints = #()
	AlecTransformBar_setPoints()
	""
)

-- K: Reference on or off; "" when done, else why not
fn AlecTransformBar_setRef state =
	if AlecTransformBar_mode == #move then "Reference: in Rotate and Scale" else AlecTransformBar_resetRef state

-- J: Scale with Reference, at any step: the next click is the pivot (on / off); "" when done, else why not
fn AlecTransformBar_setPivot state =
	if not (AlecTransformBar_newBy2()) then "Pivot: in Scale with Reference (K)"
	else
	(
		AlecTools_ptUnhold()
		AlecTransformBar_pivotAsked = state
		AlecTransformBar_setPoints()
		""
	)

-- V, O, L, the mode chips: Move, Rotate, Scale (#move ...), the base kept; Reference on in Scale, off in the others; ""
fn AlecTransformBar_setMode mode =
(
	AlecTransformBar_mode = mode
	AlecTransformBar_resetRef (mode == #scale)
	AlecTools_pt.parseFn = case mode of (#rotate: AlecTransformBar_parseAngle; #scale: AlecTransformBar_parseFactor; default: undefined)
	AlecTransformBar_restore()
	AlecTools_refreshToolbar()
	""
)

-- another mode's macro while the bar is open: true when it switched, false for its own mode (the macro then closes the bar)
fn AlecTransformBar_switch mode =
(
	local other = mode != AlecTransformBar_mode
	if other do (AlecTransformBar_setMode mode; AlecTools_ptRetrack())
	other
)

-- the bar's own commands, the rest shared; "" when done, else why not; word: as typed (the filters)
fn AlecTransformBar_command cmd word = case cmd of
(
	#copy: AlecTransformBar_setCopy (not AlecTransformBar_copy)
	#reference: AlecTransformBar_setRef (not AlecTransformBar_ref)
	#pivot: AlecTransformBar_setPivot (not AlecTransformBar_pivotAsked)
	#refLength: AlecTransformBar_setLength cmd word
	#newLength: AlecTransformBar_setLength cmd word
	#move: AlecTransformBar_setMode cmd
	#rotate: AlecTransformBar_setMode cmd
	#scale: AlecTransformBar_setMode cmd
	#para: if AlecTransformBar_mode == #scale then "Parallel: not in Scale" else AlecTools_ptCommand cmd word
	default: AlecTools_ptCommand cmd word
)

-- the overlay (AlecTools_pt.overlayFn), Scale with Reference: the length to change with its value, the pivot as the UCS's axes
fn AlecTransformBar_drawOverlay ov =
(
	local r = AlecTransformBar_refPoints
	local pivot = AlecTransformBar_base()
	if AlecTransformBar_newBy2() do
	(
		if r.count == 2 do
		(
			append ov.lines #(r[1], r[2], AlecTools_drawColor)
			AlecTools_addDistanceLabel ov r[1] r[2]
			join ov.points r
		)
		if pivot != undefined do
		(
			append ov.frames (AlecTools_ucsFrameOf (AlecTools_ucsAxesOf AlecTools_ucs) pivot)
			append ov.labels #(pivot, "Pivot", [10, 10, 0], white)
		)
	)
)

-- the shared state set up for the bar in mode (#move ...), no base yet; the selection taken as it is now
fn AlecTransformBar_reset mode =
(
	AlecTools_pt = AlecTools_PointState name:"Transform Bar" commands:AlecTransformBar_commands words:AlecTools_ptWords \
		addFn:AlecTransformBar_add commandFn:AlecTransformBar_command finishFn:AlecTransformBar_finish \
		cancelFn:AlecTransformBar_finish trackFn:AlecTransformBar_track overlayFn:AlecTransformBar_drawOverlay
	AlecTools_pt.options = AlecTools_recallSettings "Transform Bar" (AlecTools_PointSettings())
	AlecTransformBar_selected = for o in selection where not (AlecTools_isUsdPrim o) collect o
	AlecTransformBar_nodes = AlecTools_topLevel AlecTransformBar_selected
	AlecTransformBar_start = for n in AlecTransformBar_nodes collect n.transform
	AlecTransformBar_basePoint = undefined
	AlecTransformBar_copy = false
	AlecTransformBar_ghosts = #()
	AlecTransformBar_setMoved()
	AlecTransformBar_setMode mode
	AlecTools_ptLeaveSub()
)

-- mode: #move, #rotate, #scale
fn AlecTransformBar_run mode =
(
	AlecTools_closeCaddy()
	AlecTransformBar_reset mode
	if AlecTransformBar_nodes.count == 0 then AlecTools_say (AlecTransformBar_label()) "select something first" error:true
	else
	(
		AlecTools_ucsSetPlane #top
		AlecTools_ptRun "transform/transformBarCaddy.py"
	)
)
