-- Dimension create (tools/dimension/dimension.ms), driven without the tool, every point a snapped one:
-- planes, directions, grid plane create and chain, 3 points plane, face plane, cancel.
fileIn (getFilenamePath (getThisScriptFilename()) + "dimension_common.ms")

global D_snapFrozen = snapMode.toFrozen
AlecTools_createUcs = matrix3 1
viewport.setType #view_top
global D_top = viewport.getTM()
viewport.setType #view_front
global D_front = viewport.getTM()

-- planes
T_check "eye: top view looks down" (D_at (AlecDimension_toEye D_top) D_z)
T_check "eye: front view looks along +Y" (D_at (AlecDimension_toEye D_front) -D_y)
viewport.setType #view_top
global D_pl = AlecDimension_planeFor 1 [5, 6, 7] (viewport.getTM())
T_check "plane grid: through P1, flat in Top" (D_at D_pl.row4 [5, 6, 7] and D_at D_pl.row3 D_z and D_at D_pl.row1 D_x)
viewport.setType #view_front
D_pl = AlecDimension_planeFor 1 [5, 6, 7] (viewport.getTM())
T_check "plane grid: the Front view's grid faces the view" (D_at D_pl.row3 -D_y and D_at D_pl.row1 D_x and D_at D_pl.row4 [5, 6, 7])
D_pl = AlecDimension_planeFor 3 [1, 2, 3] D_front
T_check "plane view: square to the view, X right" (D_at D_pl.row3 -D_y and D_at D_pl.row1 D_x and D_at D_pl.row2 D_z)
AlecTools_createUcs = (rotateXMatrix 90)
D_pl = AlecDimension_planeFor 1 [0, 0, 0] D_front
T_check "plane grid: a turned create UCS is used, facing the view" (abs (dot D_pl.row3 D_y) > 0.999 and dot D_pl.row3 (AlecDimension_toEye D_front) > 0)
AlecTools_createUcs = matrix3 1
D_pl = AlecDimension_planeFrame D_x [3, 0, 0]
T_check "plane frame: wall, upright axes" (D_at D_pl.row2 D_z and D_at D_pl.row1 D_y and D_at D_pl.row3 D_x)

-- directions
global D_f = AlecDimension_dimFrame (matrix3 1) [10, 0, 5] [40, 40, 9] 1
T_check "aligned: X along the points, on the plane through P1" (D_at D_f[1].row4 [10, 0, 0] and D_at D_f[1].row1 [0.6, 0.8, 0] and D_at D_f[2] [50, 0, 0])
D_f = AlecDimension_dimFrame (matrix3 1) [10, 0, 0] [40, 40, 0] 2
T_check "horizontal: X of the plane" (D_at D_f[1].row1 D_x and D_at D_f[2] [30, 40, 0])
D_f = AlecDimension_dimFrame (matrix3 1) [10, 0, 0] [40, 40, 0] 3
T_check "vertical: Y of the plane" (D_at D_f[1].row1 D_y and D_at D_f[2] [40, -30, 0] and D_at (D_f[2] * D_f[1]) [40, 40, 0])
T_check "no length along the direction: none" (AlecDimension_dimFrame (matrix3 1) [10, 0, 0] [10, 40, 0] 2 == undefined and AlecDimension_dimFrame (matrix3 1) [10, 0, 0] [10, 0, 9] 1 == undefined)

-- create: grid plane, horizontal, preview, commit, chain
viewport.setType #view_top
AlecDimension_session = undefined
AlecDimension_kind = #linear
AlecDimension_section = "DimensionLinear"
AlecDimension_createReset 1 2
D_click [0, 0, 10]
D_hover [100, 30, 25]
T_check "create: overlay while picking P2, no object" (AlecDimension_overlay.lines.count > 0 and (D_dims()).count == 0)
D_click [100, 30, 25]
T_check "create: preview after P2, kept out of the snaps" ((D_dims()).count == 1 and AlecDimension_preview.isFrozen and not snapMode.toFrozen)
T_check "create: preview makes no helper" ((for h in helpers where isProperty h #alecDimStyles collect h).count == 0)
D_hover [50, 60, 0]
T_check "create: preview follows the mouse" (T_near (AlecDimension_data AlecDimension_preview).offset 60)
D_click [50, 50, 0]
global D_c1 = (D_dims())[1]
T_check "create: one dimension, not frozen, offset" ((D_dims()).count == 1 and not D_c1.isFrozen and AlecDimension_preview == undefined and T_near (AlecDimension_data D_c1).offset 50)
T_check "create: snaps to frozen back" (snapMode.toFrozen == D_snapFrozen)
T_check "create: plane through P1, horizontal" (D_at D_c1.transform.row4 [0, 0, 10] and D_at D_c1.transform.row1 D_x and (AlecDimension_data D_c1).direction == 2)
T_check "create: helper made with the dimension" ((for h in helpers where isProperty h #alecDimStyles collect h).count == 1)
D_hover [150, 90, 0]
T_check "chain: overlay follows" (AlecDimension_overlay.lines.count > 0 and (D_dims()).count == 1)
D_click [160, 90, 40]
global D_c2 = (for n in D_dims() where n != D_c1 collect n)[1]
global D_c2a = AlecDimension_data D_c2
T_check "chain: starts at the last point" (D_at D_c2.transform.row4 [100, 30, 10] and D_at D_c2a.pts[2] [60, 60, 0])
T_check "chain: same dimension line" (T_near (D_c2.transform.row4.y + D_c2a.offset) 50 and D_at D_c2.transform.row1 D_x)
D_click [160, 0, 0]
T_check "chain: no length, nothing made" ((D_dims()).count == 2)
D_click [200, 0, 0]
T_check "chain: goes on" ((D_dims()).count == 3)
D_click [210, 0, 0]
delete (D_dims())

-- create: 3 points plane, face plane, cancel
AlecDimension_createReset 4 1
D_click [0, 0, 0]
D_click [100, 0, 0]
D_click [200, 0, 0]
T_check "3 points: on one line, third dropped" (AlecDimension_stage == #points and AlecDimension_clicked.count == 2)
D_click [0, 0, 100]
T_check "3 points: wall plane facing the top view" (AlecDimension_stage == #first and abs (dot AlecDimension_fixedPlane.row3 D_y) > 0.999)
D_click [10, 40, 0]
D_click [90, 70, 0]
T_check "3 points: points moved onto the plane" (D_at AlecDimension_frame.row4 [10, 0, 0] and T_near AlecDimension_placed[1][2].x 80)
AlecDimension_removePreview()
T_check "cancel create: preview gone, snaps back" ((D_dims()).count == 0 and snapMode.toFrozen == D_snapFrozen)
AlecDimension_createReset 2 1
T_check "face: asks for the face first" (AlecDimension_stage == #face)
global D_box = Box length:100 width:100 height:50
viewport.setType #view_top
max zoomext sel all
completeRedraw()
global D_pix = (gw.setTransform (matrix3 1); gw.wTransPoint [0, 0, 50])
AlecDimension_createClick [D_pix.x, D_pix.y] [0, 0, 50] false
T_check "face: plane of the clicked face" (AlecDimension_stage == #first and T_near AlecDimension_fixedPlane.row4.z 50 and D_at AlecDimension_fixedPlane.row3 D_z)
AlecTools_freePick()
delete D_box

delete (for o in objects where AlecDimension_data o != undefined or isProperty o #alecDimStyles collect o)
T_end()
