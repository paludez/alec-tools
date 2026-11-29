-- Rotate Ref and Scale Ref: AutoCAD style transforms of the object selection by points clicked with snaps.
-- Both take two pairs of points, so the second pair can be measured on objects the selection does not touch: points 1 and 2
-- are the reference (point 1 is also the pivot / center), points 3 and 4 are the new pair (point 4 follows the mouse).
-- Rotate: the direction 1 -> 2 is turned onto the direction 3 -> 4 about point 1, in 3D. Scale: uniform scale about point 1 by
-- distance(3, 4) / distance(1, 2). With Alt held (read at every mouse event) the result is also moved so that point 1 lands on point 3.
-- The selection follows the mouse live (animate off, undo off); the last click commits as one undo step, a right click or Esc puts it back.
-- Top level objects only (an object with a selected ancestor follows it), USD prims are left out. No sub-object support.

AlecTools_closeCaddy()

global AlecRefTransform_mode = #rotate
global AlecRefTransform_nodes = #()
global AlecRefTransform_start = #()
-- the clicked points, up to 3 (base, end of the reference, start of the new pair); the 4th is the cursor
global AlecRefTransform_points = #()
global AlecRefTransform_cursor = undefined
-- Alt is held: rotate and scale also move point 1 onto point 3
global AlecRefTransform_carry = false
global AlecRefTransform_committed = false
global AlecRefTransform_overlay = undefined

-- a scale factor below this is not applied, a direction shorter than this has none
global AlecRefTransform_minFactor = 0.0001
global AlecRefTransform_minLength = 0.001

fn AlecRefTransform_draw = if AlecRefTransform_overlay != undefined do AlecTools_drawOverlay AlecRefTransform_overlay

-- math, free of the mouse

-- the scale factor length(b) / length(a); 0 when a has no length
fn AlecRefTransform_factor a b =
	if (length a) < AlecRefTransform_minLength then 0.0 else (length b) / (length a)

-- the nodes

-- the start transforms put back without keys: under Auto Key the preview and the restore must not leave any behind
fn AlecRefTransform_restore =
(
	undo off
	(
		with animate off
		(
			for i = 1 to AlecRefTransform_nodes.count where isValidNode AlecRefTransform_nodes[i] do
				AlecRefTransform_nodes[i].transform = AlecRefTransform_start[i]
		)
	)
)

-- the reference direction (point 1 -> 2) and the new one (point 3 -> target)
fn AlecRefTransform_oldVector = AlecRefTransform_points[2] - AlecRefTransform_points[1]

fn AlecRefTransform_newVector target = target - AlecRefTransform_points[3]

-- true when the target gives something to apply: a scale that reaches 0 would flatten the objects for good
fn AlecRefTransform_usable target =
	AlecRefTransform_mode != #scale or (AlecRefTransform_factor (AlecRefTransform_oldVector()) (AlecRefTransform_newVector target)) > AlecRefTransform_minFactor

-- the change for target on the nodes as they are (at their start), with the animate state the caller has
fn AlecRefTransform_applyFromStart target =
(
	local p = AlecRefTransform_points
	local old = AlecRefTransform_oldVector()
	local new = AlecRefTransform_newVector target
	local m = if AlecRefTransform_mode == #rotate then AlecTools_rotationBetween old new
		else scaleMatrix ([1, 1, 1] * (AlecRefTransform_factor old new))
	for n in AlecRefTransform_nodes where isValidNode n do
	(
		AlecTools_transformAbout n m p[1]
		if AlecRefTransform_carry do n.transform = n.transform * transMatrix (p[3] - p[1])
	)
)

-- the three points are clicked: from here the cursor (the 4th) changes the selection
fn AlecRefTransform_ready = AlecRefTransform_points.count >= 3

fn AlecRefTransform_preview target =
(
	with animate off
	(
		undo off
		(
			AlecRefTransform_restore()
			if AlecRefTransform_usable target do AlecRefTransform_applyFromStart target
		)
	)
)

fn AlecRefTransform_commit target =
(
	AlecRefTransform_restore()
	if AlecRefTransform_usable target do
	(
		-- the undo name has to be a literal: undo takes an expression in that place for on/off
		if AlecRefTransform_mode == #rotate then undo "Rotate Ref" on AlecRefTransform_applyFromStart target
		else undo "Scale Ref" on AlecRefTransform_applyFromStart target
	)
	AlecRefTransform_committed = true
)

-- overlay and prompt

fn AlecRefTransform_name = if AlecRefTransform_mode == #rotate then "Rotate Ref" else "Scale Ref"

-- the text of what the cursor does now; undefined before the stage that has one
fn AlecRefTransform_readout =
(
	local c = AlecRefTransform_cursor
	if c == undefined or not (AlecRefTransform_ready()) then undefined
	else if AlecRefTransform_mode == #rotate then
	(
		-- the angle of the rotation (w of a quat is cos of half of it)
		local q = (AlecTools_rotationBetween (AlecRefTransform_oldVector()) (AlecRefTransform_newVector c)).rotation
		(formattedPrint ((acos (amin 1.0 (abs q.w))) * 2) format:".2f") + " deg"
	)
	else (formattedPrint ((AlecRefTransform_factor (AlecRefTransform_oldVector()) (AlecRefTransform_newVector c)) * 100) format:".1f") + " %"
)

fn AlecRefTransform_prompt =
(
	local n = AlecRefTransform_points.count
	local text = AlecRefTransform_name() + ": "
	text += case n of
	(
		0: "click the base point"
		1: "click the end of the reference"
		2: "click the start of the new pair (Alt = also move point 1 there)"
		default: "click the end of the new pair"
	)
	local r = AlecRefTransform_readout()
	if r != undefined do text += ", " + r
	text + " | right click or Esc = cancel"
)

fn AlecRefTransform_show =
(
	local ov = AlecTools_Overlay()
	local p = AlecRefTransform_points
	local c = AlecRefTransform_cursor
	ov.points = p + #()
	-- the rubber line follows the cursor from the base point (to the end of the reference) or from the start of the new pair
	if c != undefined and (p.count == 1 or p.count == 3) do
		append ov.lines #(p[p.count], c)
	if p.count > 1 do append ov.lines #(p[1], p[2])
	local r = AlecRefTransform_readout()
	if r != undefined do append ov.labels #(c, r, [18, 26, 0])
	AlecRefTransform_overlay = ov
	replacePrompt (AlecRefTransform_prompt())
	redrawViews()
)

fn AlecRefTransform_track pt =
(
	AlecRefTransform_cursor = pt
	if AlecRefTransform_ready() do AlecRefTransform_preview pt
	AlecRefTransform_show()
)

-- a click at pt; true when it was the last one. The end of the reference must not sit on the base point.
fn AlecRefTransform_click pt =
(
	local last = false
	local p = AlecRefTransform_points
	if AlecRefTransform_ready() then
	(
		AlecRefTransform_commit pt
		last = true
	)
	else if p.count != 1 or (distance p[1] pt) >= AlecRefTransform_minLength do
		append p pt
	last
)

tool AlecRefTransform_tool
(
	on start do
	(
		AlecRefTransform_points = #()
		AlecRefTransform_cursor = undefined
		AlecRefTransform_carry = false
		AlecRefTransform_committed = false
		AlecRefTransform_overlay = AlecTools_Overlay()
		AlecTools_beginOverlayTool AlecRefTransform_draw undefined
	)
	-- the first click comes twice, on press (1) and on release (2): the release is skipped
	on mousePoint clickno do if clickno != 2 do
	(
		AlecRefTransform_carry = altKey
		if AlecRefTransform_click worldPoint then #stop
		else
		(
			AlecRefTransform_cursor = worldPoint
			AlecRefTransform_show()
		)
	)
	on freeMove do (AlecRefTransform_carry = altKey; AlecRefTransform_track worldPoint)
	on mouseMove clickno do (AlecRefTransform_carry = altKey; AlecRefTransform_track worldPoint)
	on stop do
	(
		if not AlecRefTransform_committed do AlecRefTransform_restore()
		AlecRefTransform_overlay = undefined
		AlecTools_endOverlayTool()
		redrawViews()
	)
)

fn AlecRefTransform_pick =
	startTool AlecRefTransform_tool snap:#3D prompt:(AlecRefTransform_name() + ": click the base point")

-- the moved nodes: no USD prims (no pos or scale to set), no node that follows a selected ancestor
fn AlecRefTransform_begin mode =
(
	AlecRefTransform_mode = mode
	AlecRefTransform_nodes = AlecTools_movableSelection()
	AlecRefTransform_start = for o in AlecRefTransform_nodes collect o.transform
	AlecRefTransform_nodes.count > 0
)

-- mode: #rotate or #scale
fn AlecRefTransform_run mode =
(
	AlecTools_closeCaddy()
	if AlecRefTransform_begin mode then AlecTools_withSnaps AlecRefTransform_pick
	else displayTempPrompt (AlecRefTransform_name() + ": select something first") 3000
)
