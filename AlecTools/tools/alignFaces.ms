-- Align Faces: moves and turns the object selection so that a plane picked on it lands on a target plane, both given by three clicks
-- with snaps (a replacement for Max's Normal Align, which has no base point or axis). Six clicks, the moving plane first:
-- base point, a point on the axis, a point on the plane (it only says on which side of the axis the plane lies); then the same three for the target.
-- At the end the moving base sits on the target base, the moving axis lies along the target axis, and the moving plane point lies in the
-- target plane on the same side of the axis as the target plane point. All the objects move as one rigid body, no scale is introduced.
-- Once the moving plane is complete the selection follows the mouse live (animate off, undo off); Ctrl switches that preview on and off, and
-- the last click applies the result as one undo step either way. A right click or Esc puts the selection back.
-- While the preview is on, what moves is frozen so the snaps do not catch it (AlecAlignFaces_shield); with it off it can be snapped to again.
-- Top level objects only (an object with a selected ancestor follows it), USD prims are left out. No sub-object support.

AlecTools_closeCaddy()

global AlecAlignFaces_nodes = #()
global AlecAlignFaces_start = #()
-- the clicked points, up to 6 in click order: 1 to 3 on the moving plane, 4 to 6 on the target plane
global AlecAlignFaces_points = #()
global AlecAlignFaces_cursor = undefined
global AlecAlignFaces_previewOn = true
global AlecAlignFaces_committed = false
global AlecAlignFaces_overlay = undefined
-- the moved nodes with all their descendants, and #(isFrozen, showFrozenInGray) of each at the start
global AlecAlignFaces_family = #()
global AlecAlignFaces_familyState = #()
-- true while the family is kept out of the snaps (AlecAlignFaces_shield), and Max's Snap to Frozen Objects as the user had it
global AlecAlignFaces_shielded = false
global AlecAlignFaces_snapToFrozen = false

-- a direction shorter than this has none, and a point closer than this to a line is on it
global AlecAlignFaces_minLength = 0.001

fn AlecAlignFaces_draw = if AlecAlignFaces_overlay != undefined do AlecTools_drawOverlay AlecAlignFaces_overlay

-- math, free of the mouse

-- the frame of a plane given by a base point, a point on the axis and a point on the plane: x along the axis, z the plane normal, y in the
-- plane toward p3, origin at p1, no scale. undefined when the axis has no length or p3 is on the axis line
fn AlecAlignFaces_frame p1 p2 p3 =
(
	local x = p2 - p1
	if (length x) < AlecAlignFaces_minLength then undefined
	else
	(
		x = normalize x
		local c = cross x (p3 - p1)
		if (length c) < AlecAlignFaces_minLength then undefined
		else
		(
			local z = normalize c
			matrix3 x (cross z x) z p1
		)
	)
)

-- base on base, and the direction base -> axis turned onto the target's
fn AlecAlignFaces_twoPoints moving target =
	transMatrix (-moving[1]) * (AlecTools_rotationBetween (moving[2] - moving[1]) (target[2] - target[1])) * transMatrix target[1]

-- the world matrix that carries the selection: moving is the 3 moving points, target holds 1, 2 or 3 points (the clicked ones, then the cursor)
fn AlecAlignFaces_matrix moving target =
(
	if target.count == 1 then transMatrix (target[1] - moving[1])
	else if target.count == 2 then AlecAlignFaces_twoPoints moving target
	else
	(
		local fm = AlecAlignFaces_frame moving[1] moving[2] moving[3]
		local ft = AlecAlignFaces_frame target[1] target[2] target[3]
		-- a point p is p * inverse fm in the moving frame, and the same coordinates in the target frame are * ft
		if classOf fm == matrix3 and classOf ft == matrix3 then (inverse fm) * ft
		else AlecAlignFaces_twoPoints moving target
	)
)

-- the nodes

-- the moving plane is complete: from here the cursor changes the selection
fn AlecAlignFaces_ready = AlecAlignFaces_points.count >= 3

fn AlecAlignFaces_moving = #(AlecAlignFaces_points[1], AlecAlignFaces_points[2], AlecAlignFaces_points[3])

-- the clicked target points
fn AlecAlignFaces_targetPoints = for i = 4 to AlecAlignFaces_points.count collect AlecAlignFaces_points[i]

-- the clicked target points plus the cursor
fn AlecAlignFaces_targetWith pt = (AlecAlignFaces_targetPoints()) + #(pt)

-- the matrix the selection shows now: identity while the preview is off or the moving plane is not complete
fn AlecAlignFaces_current =
(
	if AlecAlignFaces_previewOn and AlecAlignFaces_ready() and AlecAlignFaces_cursor != undefined then
		AlecAlignFaces_matrix (AlecAlignFaces_moving()) (AlecAlignFaces_targetWith AlecAlignFaces_cursor)
	else matrix3 1
)

-- a node and everything linked under it
fn AlecAlignFaces_withDescendants n =
(
	local all = #(n)
	for c in n.children do join all (AlecAlignFaces_withDescendants c)
	all
)

-- keeps the snaps off what moves (state true) or gives it back to them. While the selection follows the mouse its own points sit under
-- the cursor, so the snap would catch them, hold the selection there and let it go in steps. Frozen nodes are not snapped to (with
-- Max's Snap to Frozen Objects off), stay selected and can still be moved by a script; they are not drawn gray meanwhile.
fn AlecAlignFaces_shield state =
(
	if state != AlecAlignFaces_shielded do undo off
	(
		if state do AlecAlignFaces_snapToFrozen = snapMode.toFrozen
		snapMode.toFrozen = if state then false else AlecAlignFaces_snapToFrozen
		for i = 1 to AlecAlignFaces_family.count where isValidNode AlecAlignFaces_family[i] do
		(
			local n = AlecAlignFaces_family[i]
			local was = AlecAlignFaces_familyState[i]
			n.showFrozenInGray = if state then false else was[2]
			n.isFrozen = if state then true else was[1]
		)
		AlecAlignFaces_shielded = state
	)
)

-- the start transforms put back without keys: under Auto Key the preview and the restore must not leave any behind
fn AlecAlignFaces_restore =
(
	undo off
	(
		with animate off
		(
			for i = 1 to AlecAlignFaces_nodes.count where isValidNode AlecAlignFaces_nodes[i] do
				AlecAlignFaces_nodes[i].transform = AlecAlignFaces_start[i]
		)
	)
)

-- the nodes as they are (at their start) carried by the matrix for target, with the animate state the caller has
fn AlecAlignFaces_applyFromStart target =
(
	local m = AlecAlignFaces_matrix (AlecAlignFaces_moving()) target
	for i = 1 to AlecAlignFaces_nodes.count where isValidNode AlecAlignFaces_nodes[i] do
		AlecAlignFaces_nodes[i].transform = AlecAlignFaces_start[i] * m
)

fn AlecAlignFaces_preview target =
(
	with animate off
	(
		undo off
		(
			AlecAlignFaces_restore()
			AlecAlignFaces_applyFromStart target
		)
	)
)

fn AlecAlignFaces_commit target =
(
	AlecAlignFaces_shield false
	AlecAlignFaces_restore()
	-- the undo name has to be a literal: undo takes an expression in that place for on/off
	undo "Align Faces" on AlecAlignFaces_applyFromStart target
	AlecAlignFaces_committed = true
)

-- overlay and prompt

-- point i of the picks as drawn: the moving ones go with the matrix m, the target ones stay
fn AlecAlignFaces_shown i m = if i <= 3 then AlecAlignFaces_points[i] * m else AlecAlignFaces_points[i]

-- the line that follows the cursor from the base point of the plane being picked: green for the axis point, yellow for the plane point
fn AlecAlignFaces_rubber ov m =
(
	local n = AlecAlignFaces_points.count
	local c = AlecAlignFaces_cursor
	if c != undefined and n >= 1 and n <= 5 and n != 3 do
	(
		local baseAt = if n < 3 then 1 else 4
		append ov.lines #(AlecAlignFaces_shown baseAt m, c, (if n == baseAt then green else yellow))
	)
)

fn AlecAlignFaces_prompt =
(
	local n = AlecAlignFaces_points.count
	local text = "Align Faces: " + (if n < 3 then "moving plane" else "target plane") + ", "
	local steps = #("click the base point", "click a point on the axis", "click a point on the plane")
	text += steps[n - 3 * (n / 3) + 1]
	if n >= 3 do text += " | Ctrl = preview on/off (" + (if AlecAlignFaces_previewOn then "on" else "off") + ")"
	text + " | right click or Esc = cancel"
)

fn AlecAlignFaces_show =
(
	local ov = AlecTools_Overlay()
	local m = AlecAlignFaces_current()
	local n = AlecAlignFaces_points.count
	local colors = #(white, green, yellow)
	for i = 1 to n do
		append ov.points #(AlecAlignFaces_shown i m, colors[(if i > 3 then i - 3 else i)])
	for b in #(1, 4) where n > b do
		append ov.lines #(AlecAlignFaces_shown b m, AlecAlignFaces_shown (b + 1) m, green)
	AlecAlignFaces_rubber ov m
	AlecAlignFaces_overlay = ov
	replacePrompt (AlecAlignFaces_prompt())
	redrawViews()
)

fn AlecAlignFaces_track pt =
(
	AlecAlignFaces_cursor = pt
	AlecAlignFaces_shield (AlecAlignFaces_previewOn and AlecAlignFaces_ready())
	if AlecAlignFaces_ready() do
	(
		if AlecAlignFaces_previewOn then AlecAlignFaces_preview (AlecAlignFaces_targetWith pt)
		else AlecAlignFaces_restore()
	)
	AlecAlignFaces_show()
)

-- Ctrl: the preview on or off, shown for the cursor where it is
fn AlecAlignFaces_togglePreview =
(
	AlecAlignFaces_previewOn = not AlecAlignFaces_previewOn
	if AlecAlignFaces_cursor != undefined then AlecAlignFaces_track AlecAlignFaces_cursor
	else AlecAlignFaces_show()
)

-- an axis point on its base point, or a plane point on the axis line, gives no plane
fn AlecAlignFaces_rejected pt =
(
	local p = AlecAlignFaces_points
	local n = p.count
	if n == 1 or n == 4 then (distance p[n] pt) < AlecAlignFaces_minLength
	else if n == 2 or n == 5 then classOf (AlecAlignFaces_frame p[n - 1] p[n] pt) != matrix3
	else false
)

-- a click at pt; true when it was the last one (the sixth commits). A rejected click changes nothing.
fn AlecAlignFaces_click pt =
(
	local last = false
	if not (AlecAlignFaces_rejected pt) do
	(
		append AlecAlignFaces_points pt
		if AlecAlignFaces_points.count == 6 do
		(
			AlecAlignFaces_commit (AlecAlignFaces_targetPoints())
			last = true
		)
	)
	last
)

tool AlecAlignFaces_tool
(
	on start do
	(
		AlecAlignFaces_points = #()
		AlecAlignFaces_cursor = undefined
		AlecAlignFaces_previewOn = true
		AlecAlignFaces_committed = false
		AlecAlignFaces_overlay = AlecTools_Overlay()
		AlecTools_beginOverlayTool AlecAlignFaces_draw AlecAlignFaces_togglePreview
	)
	-- the first click comes twice, on press (1) and on release (2): the release is skipped
	on mousePoint clickno do if clickno != 2 do
	(
		if AlecAlignFaces_click worldPoint then #stop
		else AlecAlignFaces_track worldPoint
	)
	on freeMove do (AlecTools_ctrlSeen(); AlecAlignFaces_track worldPoint)
	on mouseMove clickno do (AlecTools_ctrlSeen(); AlecAlignFaces_track worldPoint)
	on stop do
	(
		AlecAlignFaces_shield false
		if not AlecAlignFaces_committed do AlecAlignFaces_restore()
		AlecAlignFaces_overlay = undefined
		AlecTools_endOverlayTool()
		redrawViews()
	)
)

fn AlecAlignFaces_pick =
	startTool AlecAlignFaces_tool snap:#3D prompt:"Align Faces: moving plane, click the base point | right click or Esc = cancel"

-- the moved nodes and where they start; false when there is nothing to move
fn AlecAlignFaces_begin =
(
	AlecAlignFaces_nodes = AlecTools_movableSelection()
	AlecAlignFaces_start = for o in AlecAlignFaces_nodes collect o.transform
	AlecAlignFaces_family = #()
	for o in AlecAlignFaces_nodes do join AlecAlignFaces_family (AlecAlignFaces_withDescendants o)
	AlecAlignFaces_familyState = for o in AlecAlignFaces_family collect #(o.isFrozen, o.showFrozenInGray)
	AlecAlignFaces_shielded = false
	AlecAlignFaces_nodes.count > 0
)

fn AlecAlignFaces_run =
(
	AlecTools_closeCaddy()
	if AlecAlignFaces_begin() then AlecTools_withSnaps AlecAlignFaces_pick
	else displayTempPrompt "Align Faces: select something first" 3000
)
