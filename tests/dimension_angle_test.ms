-- Dimension angle, radius and diameter create: sectors and arcs, 3 points, 2 lines, flat on a plane, circles, upright text.
fileIn (getFilenamePath (getThisScriptFilename()) + "dimension_common.ms")

AlecTools_forgetSettings()
viewport.setType #view_top
global D_u60 = [cos 60, sin 60, 0]
AlecTools_ucs = matrix3 1
T_check "sector: inside, outside, side 1 extended, side 2 extended" \
	(AlecDimension_sector D_x D_u60 (D_p 30 5) == 1 and AlecDimension_sector D_x D_u60 (D_p 210 5) == 2 and \
	AlecDimension_sector D_x D_u60 (D_p 120 5) == 3 and AlecDimension_sector D_x D_u60 (D_p 300 5) == 4)
T_check "sector: sides the other way round" (AlecDimension_sector D_u60 D_x (D_p 30 5) == 1 and AlecDimension_sector D_u60 D_x (D_p 120 5) == 4)
global D_sweeps = for w = 1 to 4 collect (AlecDimension_angleArc D_x D_u60 w)[2]
T_check "angle values: 60, 300, 120, 120" (T_near D_sweeps[1] 60 and T_near D_sweeps[2] 300 and T_near D_sweeps[3] 120 and T_near D_sweeps[4] 120)
global D_starts = for w = 1 to 4 collect (AlecDimension_angleArc D_x D_u60 w)[1]
T_check "angle arcs: where they start" (T_near D_starts[1] 0 and T_near D_starts[2] 60 and T_near D_starts[3] 60 and T_near D_starts[4] -120)
global D_ast = AlecDimension_standard()
T_check "angle text, 1 decimal" (AlecDimension_formatAngle 60.0 D_ast == "60.0" + bit.intAsChar 176)
global D_radii = fn onRadius vs r = (for v in vs where abs (distance v [0, 0, 0] - r) < 0.2 collect v).count

-- 3 points, from points, each of the 4 choices by the last click
AlecDimension_kind = #angle
AlecDimension_section = "DimensionAngle"
global D_angles = #(#(30, 60.0), #(210, 300.0), #(120, 120.0), #(300, 120.0))
for i = 1 to 4 do
(
	AlecDimension_createReset 1 0 0
	D_click [10, 20, 5]
	D_hover [60, 20, 5]
	D_click ([10, 20, 5] + D_p 0 100)
	D_click ([10, 20, 5] + D_p 60 80)
	D_hover ([10, 20, 5] + D_p D_angles[i][1] 40)
	D_click ([10, 20, 5] + D_p D_angles[i][1] 40)
	local n = D_made()
	local ca = AlecDimension_data n
	T_check ("angle 3 points, choice " + i as string) ((D_dims()).count == 1 and ca.direction == i and T_near (D_value n) D_angles[i][2] \
		and T_near ca.offset 40 and D_at n.transform.row4 [10, 20, 5] and D_at n.transform.row1 D_x and D_at n.transform.row3 D_z)
	T_check ("angle mesh on the arc, choice " + i as string) (D_radii (D_lineVerts n) 40 > 5 and (D_textVerts n).count > 0)
	T_check ("angle: next one starts over, choice " + i as string) (AlecDimension_stage == #angle and AlecDimension_picked.count == 0)
	delete (D_dims())
)

-- 2 lines
AlecDimension_createReset 2 0 0
D_click [50, 0, 0]
D_click [100, 0, 0]
D_click (D_p 60 30)
T_check "2 lines: waits for the 4th point" (AlecDimension_stage == #angle and (D_dims()).count == 0)
D_click (D_p 60 90)
T_check "2 lines: placing after 4 points" (AlecDimension_stage == #arc and AlecDimension_preview != undefined)
D_click (D_p 30 40)
T_check "angle 2 lines: value and vertex" (T_near (D_value (D_made())) 60 and D_at (D_made()).transform.row4 [0, 0, 0])
delete (D_dims())
AlecDimension_createReset 2 0 0
for p in #([0, 0, 0], [10, 0, 0], [0, 5, 0], [10, 5, 0]) do D_click p
T_check "2 lines parallel: fourth dropped" (AlecDimension_stage == #angle and AlecDimension_picked.count == 3)

-- flat on a plane, and sides on one line
AlecDimension_createReset 1 1 0
D_click [0, 0, 0]
D_click [100, 0, 30]
D_click [0, 100, 70]
T_check "angle flat: points moved onto the grid" (AlecDimension_stage == #arc and T_near (AlecDimension_angleArc AlecDimension_placed[1][2] AlecDimension_placed[1][3] 1)[2] 90)
AlecDimension_removePreview()
AlecDimension_createReset 1 0 0
for p in #([0, 0, 0], [10, 0, 0], [20, 0, 0]) do D_click p
T_check "angle: sides on one line, third dropped" (AlecDimension_stage == #angle and AlecDimension_picked.count == 2)

-- radius and diameter from 3 points
AlecDimension_kind = #radius
AlecDimension_section = "DimensionRadius"
global D_circle = #([60, 20, 0], [10, 70, 0], [-40, 20, 0])  -- center [10, 20, 0], radius 50
for i = 1 to 2 do
(
	AlecDimension_createReset i 0 0
	D_click D_circle[1]
	D_click D_circle[2]
	D_hover D_circle[3]
	T_check "circle: previewed with 2 points" (AlecDimension_overlay.labels.count == 1 and (D_dims()).count == 0)
	D_click D_circle[3]
	D_hover ([10, 20, 0] + D_p 30 80)
	D_click ([10, 20, 0] + D_p 30 80)
	local n = D_made()
	local ca = AlecDimension_data n
	local nm = #("radius", "diameter")[i]
	T_check (nm + ": center, radius, leader, text outside") (ca.dimKind == nm and D_at n.transform.row4 [10, 20, 0] and \
		T_near (length ca.pts[2]) 50 and D_at ca.pts[2] (D_p 30 50) and T_near ca.offset 80)
	local vs = for v in D_lineVerts n collect length v
	T_check (nm + " outside: leader from the circle out") ((amin vs) > 45 and (amax vs) > 80)
	ca.offset = 20.0
	AlecDimension_build n
	vs = D_lineVerts n
	local back = (for v in vs where dot v (D_p 30 1) < -45 collect v).count
	T_check (nm + " inside: from the center, or across") (if i == 1 then back == 0 else back > 0)
	delete (D_dims())
)
global D_rst = AlecDimension_standard()
T_check "radius text with the prefix" (D_rst["prefixR"] == "R")
AlecDimension_createReset 1 0 0
for p in #([0, 0, 0], [10, 0, 0], [20, 0, 0]) do D_click p
T_check "radius: 3 points on one line, third dropped" (AlecDimension_stage == #circle and AlecDimension_picked.count == 2)

-- text not upside down: the frame angle and radius text gets (AlecDimension_textOn), along lines all around, in plan and on walls
global D_bad = #()
for f in #((matrix3 1), (matrix3 D_x D_z -D_y [0, 0, 0]), (matrix3 -D_x D_z D_y [0, 0, 0])) do
(
	local n = AlecDimension_create "radius" f #([0, 0, 0], [50, 0, 0]) offset:90.0
	local ca = AlecDimension_data n
	local st = AlecDimension_standard()
	local sz = AlecDimension_sizes st ca
	local axes = AlecDimension_planeAxes (normalize f.row3)
	for a = 5 to 355 by 25 do
	(
		local t = AlecDimension_textNode "1" st sz
		local placed = AlecDimension_textOn n ca st sz t (D_p a 90) (D_p a 1)
		local w = placed[2] * n.transform
		if not (dot w.row1 axes[1] > -0.001 and (dot w.row1 axes[1] > 0.001 or dot w.row1 axes[2] > 0) and dot w.row3 f.row3 > 0.99) do
			append D_bad (a as string + " " + f.row3 as string)
		delete t
	)
	delete n
)
T_check ("upright: angle and radius text all around " + D_bad as string) (D_bad.count == 0)

delete (for o in objects where AlecDimension_data o != undefined or isProperty o #alecDimStyles collect o)
T_end()
