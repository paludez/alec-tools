-- Dimension build (tools/dimension/dimensionBuild.ms): dimensions made from values alone, no UI.
-- JSON of the styles, the linear build (extension lines, line, ends, text), every end type, a rotated plane, units,
-- text not upside down, overrides and multipliers, depth, rebuild with the helper deleted, layer, helper and material.
-- Text verts are told from line verts by their local z: flat TextPlus letters lie at z 0.001, strips at z 0.

fileIn (AlecTools_path "tools/dimension/dimensionBuild.ms")

global D_fails = #()
global D_check = fn check label ok = (format "% %\n" (if ok then "PASS" else "FAIL") label; if not ok do append D_fails label)
global D_near = fn near a b tol:0.01 = abs (a - b) < tol
-- local verts of a dimension, all / line and ends only / text only
global D_verts = fn verts n = in coordsys local (for i = 1 to polyop.getNumVerts n collect polyop.getVert n i)
global D_lineVerts = fn lineVerts n = for v in D_verts n where abs v.z < 0.0005 collect v
global D_textVerts = fn textVerts n = for v in D_verts n where abs (v.z - 0.001) < 0.0005 collect v
global D_hasVert = fn hasVert vs p = (for v in vs where distance v p < 0.01 collect v).count > 0
global D_maxX = fn maxX vs = (local m = -1e9; for v in vs do m = amax m v.x; m)
global D_minX = fn minX vs = (local m = 1e9; for v in vs do m = amin m v.x; m)
global D_rangeY = fn rangeY vs = (local lo = 1e9; local hi = -1e9; for v in vs do (lo = amin lo v.y; hi = amax hi v.y); #(lo, hi))
global D_override = fn override n key value = (local ca = AlecDimension_data n; local d = AlecDimension_fromJson ca.overrides; d[key] = value; ca.overrides = AlecDimension_toJson d; if findItem ca.overridesOn key == 0 do append ca.overridesOn key; AlecDimension_build n)
global D_linear = fn linear p2 offset frame:(matrix3 1) style:"Standard" = AlecDimension_create "linear" frame #([0, 0, 0], p2) offset:offset styleName:style

-- JSON
global D_st = AlecDimension_standard()
D_st["note"] = "a \"b\"\nc\\d"
global D_back = (AlecDimension_fromJson (AlecDimension_toJson (Dictionary #string #("S", D_st))))["S"]
D_check "json: every key back" (D_back.keys.count == D_st.keys.count)
D_check "json: strings, Ø, escapes" (D_back["font"] == "Arial" and D_back["prefixD"] == bit.intAsChar 216 and D_back["note"] == D_st["note"])
D_check "json: numbers and booleans" (D_back["textHeight"] == 7.0 and D_back["lineThick"] == 0.25 and D_back["hideExt1"] == false)

-- a plain linear dimension, Standard (ticks, text above)
global D_a = D_linear [100, 0, 0] 20
global D_ca = AlecDimension_data D_a
D_check "linear: Editable Poly with the attribute" (classOf D_a.baseObject == Editable_Poly and D_ca != undefined and D_ca.dimKind == "linear")
D_check "linear: on the Dimensions layer, no shadows" (D_a.layer.name == "Dimensions" and not D_a.castShadows)
D_check "linear: shared OpenPBR, emissive" (classOf D_a.material == OpenPBR_Material and D_a.material.name == "Alec Dimension FFFFFF" and D_a.material.emission_weight == 1 and D_a.material.base_weight == 0)
global D_lv = D_lineVerts D_a
D_check "linear: extension line 1 from the gap to past the line" (D_hasVert D_lv [-0.125, 1.5, 0] and D_hasVert D_lv [0.125, 22.5, 0])
D_check "linear: extension line 2" (D_hasVert D_lv [99.875, 1.5, 0] and D_hasVert D_lv [100.125, 22.5, 0])
D_check "linear: dimension line" (D_hasVert D_lv [0, 19.875, 0] and D_hasVert D_lv [100, 20.125, 0])
global D_tv = D_textVerts D_a
global D_ty = D_rangeY D_tv
D_check "linear: text above the line by the gap" (D_tv.count > 0 and D_near D_ty[1] 21.625 tol:0.4 and D_ty[2] > 25)
D_check "linear: text centered" (D_near ((D_minX D_tv + D_maxX D_tv) / 2) 50 tol:0.5)
D_check "linear: resolved style kept" ((AlecDimension_fromJson D_ca.resolved)["endType"] == "tick")
global D_count = polyop.getNumVerts D_a
AlecDimension_build D_a
D_check "rebuild: same node, same verts" (polyop.getNumVerts D_a == D_count and AlecDimension_data D_a != undefined)

-- helper
global D_b = D_linear [50, 0, 0] -10
global D_helpers = for h in helpers where isProperty h #alecDimStyles collect h
D_check "helper: one, frozen, not renderable, on the layer" (D_helpers.count == 1 and D_helpers[1].isFrozen and not D_helpers[1].renderable and D_helpers[1].layer.name == "Dimensions")
D_check "helper: has Standard" (hasDictValue (AlecDimension_styles()) "Standard")
D_check "material: one shared" (D_b.material == D_a.material)
D_check "offset below: extension lines go down" (D_hasVert (D_lineVerts D_b) [-0.125, -1.5, 0] and D_hasVert (D_lineVerts D_b) [0.125, -12.5, 0])

-- end types (override endType)
D_override D_a "endType" "none"
global D_noneX = D_maxX (D_lineVerts D_a)
D_check "end none: nothing past the extension line" (D_near D_noneX 100.125)
D_override D_a "endType" "tick"
D_check "end tick: oblique stroke past the line" (D_near (D_maxX (D_lineVerts D_a)) (100 + 1.5 * 0.7071 + 0.25 * 0.7071) tol:0.02)
D_override D_a "endType" "dot"
D_check "end dot: disc of radius size / 4" (D_near (D_maxX (D_lineVerts D_a)) 100.75 and D_hasVert (D_lineVerts D_a) [100.75, 20, 0])
D_override D_a "endType" "arrow"
D_lv = D_lineVerts D_a
D_check "end arrow: tips on the extension lines, inside" (D_hasVert D_lv [0, 20, 0] and D_hasVert D_lv [100, 20, 0] and D_hasVert D_lv [3, 20.5, 0] and D_hasVert D_lv [97, 19.5, 0])
global D_short = D_linear [5, 0, 0] 20
D_override D_short "endType" "arrow"
D_lv = D_lineVerts D_short
D_check "end arrow, short: outside, line extended" (D_hasVert D_lv [-3, 20.5, 0] and D_near (D_minX D_lv) -6 and D_near (D_maxX D_lv) 11)

-- rotated plane
global D_rot = (eulerAngles 30 40 50) as matrix3
D_rot.row4 = [10, 20, 30]
global D_r = D_linear [80, 0, 0] 15 frame:D_rot
global D_world = for v in D_verts D_r collect v * D_r.transform
D_check "rotated: transform is the plane" (distance D_r.transform.row4 D_rot.row4 < 0.001 and distance D_r.transform.row1 D_rot.row1 < 0.001 and distance D_r.transform.row3 D_rot.row3 < 0.001)
D_check "rotated: extension line 2 in world" (D_hasVert D_world ([79.875, 1.5, 0] * D_rot) and D_hasVert D_world ([80.125, 17.5, 0] * D_rot))
D_check "rotated: flat on the plane" ((for v in D_verts D_r where abs v.z > 0.002 collect v).count == 0)

-- units
global D_u = AlecDimension_standard()
D_u["units"] = "mm"
D_check "units: mm" (AlecDimension_formatLength 123.4 D_u == "1234")
D_u["units"] = "cm"
D_check "units: cm" (AlecDimension_formatLength 123.4 D_u == "123")
D_u["units"] = "m"
D_u["decimals"] = 2.0
D_check "units: m, 2 decimals" (AlecDimension_formatLength 123.4 D_u == "1.23")
D_ca.prefix = "L="
D_ca.textOverride = "<> (x2)"
D_ca.suffix = "!"
D_check "text: override, prefix, suffix" (AlecDimension_text D_ca "100" == "L=100 (x2)!")
D_ca.prefix = D_ca.textOverride = D_ca.suffix = ""

-- text not upside down
D_check "read sign: plan X" (AlecDimension_readSign (matrix3 1) == 1)
D_check "read sign: plan -X" (AlecDimension_readSign (rotateZMatrix 180) == -1)
D_check "read sign: plan +Y reads bottom to top" (AlecDimension_readSign (rotateZMatrix 90) == 1)
D_check "read sign: plan -Y" (AlecDimension_readSign (rotateZMatrix -90) == -1)
global D_wall = matrix3 [-1, 0, 0] [0, 0, -1] [0, -1, 0] [0, 0, 0]  -- a front wall (normal -Y), X toward world -X
D_check "read sign: wall, X toward -X" (AlecDimension_readSign D_wall == -1)
global D_back2 = D_linear [100, 0, 0] 20 frame:(rotateZMatrix 180)
D_tv = for v in D_textVerts D_back2 collect v * D_back2.transform
D_ty = D_rangeY D_tv
D_check "upright: text above the line in world (+Y)" (D_tv.count > 0 and D_ty[1] > -20 and D_ty[2] < -1)
global D_up = D_linear [100, 0, 0] 20 frame:D_wall
D_tv = for v in D_textVerts D_up collect v * D_up.transform
D_ty = D_rangeY (for v in D_tv collect [v.x, v.z, 0])
D_check "upright: wall text above the line (+Z)" (D_tv.count > 0 and D_ty[1] > -20 and D_ty[2] < -1)
(AlecDimension_data D_back2).textFlip = true
AlecDimension_build D_back2
D_tv = for v in D_textVerts D_back2 collect v * D_back2.transform
D_check "flip: text on the other side" ((D_rangeY D_tv)[2] < -20)

-- overrides and multipliers
D_override D_a "endType" "tick"
global D_h0 = (D_rangeY (D_textVerts D_a))
D_h0 = D_h0[2] - D_h0[1]
D_ca.overrides = AlecDimension_toJson (Dictionary #string #("textHeight", 14.0))
D_ca.overridesOn = #()
AlecDimension_build D_a
global D_h = D_rangeY (D_textVerts D_a)
D_check "override off: no change" (D_near (D_h[2] - D_h[1]) D_h0)
D_ca.overridesOn = #("textHeight")
AlecDimension_build D_a
D_h = D_rangeY (D_textVerts D_a)
D_check "override on: text twice as tall" (D_near (D_h[2] - D_h[1]) (2 * D_h0) tol:0.05)
D_ca.overridesOn = #()
D_ca.textMult = 2.0
D_ca.lineMult = 2.0
AlecDimension_build D_a
D_h = D_rangeY (D_textVerts D_a)
D_check "text multiplier: twice as tall" (D_near (D_h[2] - D_h[1]) (2 * D_h0) tol:0.05)
D_check "line multiplier: wider and longer extension lines" (D_hasVert (D_lineVerts D_a) [-0.25, 3, 0] and D_hasVert (D_lineVerts D_a) [0.25, 25, 0])
D_ca.textMult = D_ca.lineMult = 1.0
D_ca.overridesOn = #("textPos")
D_ca.overrides = AlecDimension_toJson (Dictionary #string #("textPos", "centered"))
AlecDimension_build D_a
D_check "centered: line broken at the text" ((for v in D_lineVerts D_a where abs (v.x - 50) < 3 and abs (v.y - 20) < 1 collect v).count == 0)
D_tv = D_textVerts D_a
D_ty = D_rangeY D_tv
D_check "centered: text on the line" (D_near ((D_ty[1] + D_ty[2]) / 2) 20 tol:0.4)

-- depth
D_override D_a "depth" 2.0
global D_bb = nodeGetBoundingBox D_a D_a.transform
D_check "depth: solid of the depth, closed" (D_near D_bb[1].z 0 and D_near D_bb[2].z 2.0 tol:0.02 and (polyop.getOpenEdges D_a).numberSet == 0)
D_check "depth: attribute kept" (AlecDimension_data D_a != undefined)

-- rebuild with the helper deleted
global D_sh = AlecDimension_settingsNode()
global D_styles = AlecDimension_styles()
global D_big = AlecDimension_standard()
D_big["endType"] = "dot"
D_big["endSize"] = 10.0
D_styles["Big"] = D_big
D_sh.alecDimStyles = AlecDimension_toJson D_styles
global D_g = D_linear [100, 0, 0] 20 style:"Big"
D_check "style Big: used" (D_near (D_maxX (D_lineVerts D_g)) 102.5)
global D_gCount = polyop.getNumVerts D_g
D_sh.isFrozen = false
delete D_sh
AlecDimension_build D_g
D_check "helper deleted: same build from resolved" (polyop.getNumVerts D_g == D_gCount and D_near (D_maxX (D_lineVerts D_g)) 102.5)
D_helpers = for h in helpers where isProperty h #alecDimStyles collect h
D_check "helper deleted: made again with Standard" (D_helpers.count == 1 and (AlecDimension_styles()).keys.count == 1)

delete (for o in objects where AlecDimension_data o != undefined or isProperty o #alecDimStyles collect o)

-- create and edit (tools/dimension/dimension.ms), driven without the tool: every point is a snapped one
fileIn (AlecTools_path "tools/dimension/dimension.ms")
global D_dims = fn dims = for o in objects where AlecDimension_data o != undefined collect o
global D_click = fn dimClick p = AlecDimension_createClick [10, 10] p true
global D_hover = fn hover p = AlecDimension_track [10, 10] p true
global D_at = fn at_ a b = distance a b < 0.01
global D_x = [1, 0, 0]
global D_y = [0, 1, 0]
global D_z = [0, 0, 1]
global D_snapFrozen = snapMode.toFrozen
AlecTools_createUcs = matrix3 1
viewport.setType #view_top
global D_top = viewport.getTM()
viewport.setType #view_front
global D_front = viewport.getTM()

-- planes
D_check "eye: top view looks down" (D_at (AlecDimension_toEye D_top) D_z)
D_check "eye: front view looks along +Y" (D_at (AlecDimension_toEye D_front) -D_y)
viewport.setType #view_top
global D_pl = AlecDimension_planeFor 1 [5, 6, 7] (viewport.getTM())
D_check "plane grid: through P1, flat in Top" (D_at D_pl.row4 [5, 6, 7] and D_at D_pl.row3 D_z and D_at D_pl.row1 D_x)
viewport.setType #view_front
D_pl = AlecDimension_planeFor 1 [5, 6, 7] (viewport.getTM())
D_check "plane grid: the Front view's grid faces the view" (D_at D_pl.row3 -D_y and D_at D_pl.row1 D_x and D_at D_pl.row4 [5, 6, 7])
D_pl = AlecDimension_planeFor 3 [1, 2, 3] D_front
D_check "plane view: square to the view, X right" (D_at D_pl.row3 -D_y and D_at D_pl.row1 D_x and D_at D_pl.row2 D_z)
AlecTools_createUcs = (rotateXMatrix 90)
D_pl = AlecDimension_planeFor 1 [0, 0, 0] D_front
D_check "plane grid: a turned create UCS is used, facing the view" (abs (dot D_pl.row3 D_y) > 0.999 and dot D_pl.row3 (AlecDimension_toEye D_front) > 0)
AlecTools_createUcs = matrix3 1
D_pl = AlecDimension_planeFrame D_x [3, 0, 0]
D_check "plane frame: wall, upright axes" (D_at D_pl.row2 D_z and D_at D_pl.row1 D_y and D_at D_pl.row3 D_x)

-- directions
global D_f = AlecDimension_dimFrame (matrix3 1) [10, 0, 5] [40, 40, 9] 1
D_check "aligned: X along the points, on the plane through P1" (D_at D_f[1].row4 [10, 0, 0] and D_at D_f[1].row1 [0.6, 0.8, 0] and D_at D_f[2] [50, 0, 0])
D_f = AlecDimension_dimFrame (matrix3 1) [10, 0, 0] [40, 40, 0] 2
D_check "horizontal: X of the plane" (D_at D_f[1].row1 D_x and D_at D_f[2] [30, 40, 0])
D_f = AlecDimension_dimFrame (matrix3 1) [10, 0, 0] [40, 40, 0] 3
D_check "vertical: Y of the plane" (D_at D_f[1].row1 D_y and D_at D_f[2] [40, -30, 0] and D_at (D_f[2] * D_f[1]) [40, 40, 0])
D_check "no length along the direction: none" (AlecDimension_dimFrame (matrix3 1) [10, 0, 0] [10, 40, 0] 2 == undefined and AlecDimension_dimFrame (matrix3 1) [10, 0, 0] [10, 0, 9] 1 == undefined)

-- create: grid plane, horizontal, preview, commit, chain
viewport.setType #view_top
AlecDimension_session = undefined
AlecDimension_kind = #linear
AlecDimension_section = "DimensionLinear"
AlecDimension_createReset 1 2
D_click [0, 0, 10]
D_hover [100, 30, 25]
D_check "create: overlay while picking P2, no object" (AlecDimension_overlay.lines.count > 0 and (D_dims()).count == 0)
D_click [100, 30, 25]
D_check "create: preview after P2, kept out of the snaps" ((D_dims()).count == 1 and AlecDimension_preview.isFrozen and not snapMode.toFrozen)
D_check "create: preview makes no helper" ((for h in helpers where isProperty h #alecDimStyles collect h).count == 0)
D_hover [50, 60, 0]
D_check "create: preview follows the mouse" (D_near (AlecDimension_data AlecDimension_preview).offset 60)
D_click [50, 50, 0]
global D_c1 = (D_dims())[1]
D_check "create: one dimension, not frozen, offset" ((D_dims()).count == 1 and not D_c1.isFrozen and AlecDimension_preview == undefined and D_near (AlecDimension_data D_c1).offset 50)
D_check "create: snaps to frozen back" (snapMode.toFrozen == D_snapFrozen)
D_check "create: plane through P1, horizontal" (D_at D_c1.transform.row4 [0, 0, 10] and D_at D_c1.transform.row1 D_x and (AlecDimension_data D_c1).direction == 2)
D_check "create: helper made with the dimension" ((for h in helpers where isProperty h #alecDimStyles collect h).count == 1)
D_hover [150, 90, 0]
D_check "chain: overlay follows" (AlecDimension_overlay.lines.count > 0 and (D_dims()).count == 1)
D_click [160, 90, 40]
global D_c2 = (for n in D_dims() where n != D_c1 collect n)[1]
global D_c2a = AlecDimension_data D_c2
D_check "chain: starts at the last point" (D_at D_c2.transform.row4 [100, 30, 10] and D_at D_c2a.pts[2] [60, 60, 0])
D_check "chain: same dimension line" (D_near (D_c2.transform.row4.y + D_c2a.offset) 50 and D_at D_c2.transform.row1 D_x)
D_click [160, 0, 0]
D_check "chain: no length, nothing made" ((D_dims()).count == 2)
D_click [200, 0, 0]
D_check "chain: goes on" ((D_dims()).count == 3)
D_click [210, 0, 0]
delete (D_dims())

-- create: 3 points plane, face plane, cancel
AlecDimension_createReset 4 1
D_click [0, 0, 0]
D_click [100, 0, 0]
D_click [200, 0, 0]
D_check "3 points: on one line, third dropped" (AlecDimension_stage == #points and AlecDimension_clicked.count == 2)
D_click [0, 0, 100]
D_check "3 points: wall plane facing the top view" (AlecDimension_stage == #first and abs (dot AlecDimension_fixedPlane.row3 D_y) > 0.999)
D_click [10, 40, 0]
D_click [90, 70, 0]
D_check "3 points: points moved onto the plane" (D_at AlecDimension_frame.row4 [10, 0, 0] and D_near AlecDimension_placed[1][2].x 80)
AlecDimension_removePreview()
D_check "cancel create: preview gone, snaps back" ((D_dims()).count == 0 and snapMode.toFrozen == D_snapFrozen)
AlecDimension_createReset 2 1
D_check "face: asks for the face first" (AlecDimension_stage == #face)
global D_box = Box length:100 width:100 height:50
viewport.setType #view_top
max zoomext sel all
completeRedraw()
global D_pix = (gw.setTransform (matrix3 1); gw.wTransPoint [0, 0, 50])
AlecDimension_createClick [D_pix.x, D_pix.y] [0, 0, 50] false
D_check "face: plane of the clicked face" (AlecDimension_stage == #first and D_near AlecDimension_fixedPlane.row4.z 50 and D_at AlecDimension_fixedPlane.row3 D_z)
AlecTools_freePick()
delete D_box

-- edit
global D_e = D_linear [100, 0, 0] 20
global D_e2 = D_linear [60, 0, 0] 10 frame:(transMatrix [0, 100, 0])
global D_eCount = polyop.getNumVerts D_e
global D_eTm = D_e.transform
AlecDimension_editOpen #(D_e, D_e2)
AlecDimension_editSet "textMult" 2.0
AlecDimension_editSet "textOverride" "a <>\nb"
AlecDimension_editOverride "endType" true "none"
D_check "edit: live on all" ((AlecDimension_data D_e).textMult == 2.0 and (AlecDimension_data D_e2).textMult == 2.0 and D_near (D_maxX (D_lineVerts D_e2)) 60.125)
D_check "edit: info for the caddy" ((AlecDimension_fromJson (AlecDimension_editInfo()))["style"]["endType"] == "none")
AlecDimension_editEnd()
D_check "cancel edit: old values and mesh" ((AlecDimension_data D_e).textMult == 1.0 and (AlecDimension_data D_e).textOverride == "" and (AlecDimension_data D_e).overridesOn.count == 0 and polyop.getNumVerts D_e == D_eCount and AlecDimension_session == undefined)
AlecDimension_editOpen #(D_e)
AlecDimension_editOverride "endType" true "dot"
AlecDimension_editOverride "endType" false "dot"
D_check "edit: override released" ((AlecDimension_data D_e).overridesOn.count == 0)
AlecDimension_editSet "prefix" "P "
AlecDimension_editAccept()
D_check "OK edit: kept" ((AlecDimension_data D_e).prefix == "P " and AlecDimension_session == undefined)

-- edit picks
AlecDimension_editOpen #(D_e, D_e2)
AlecDimension_stage = #moveOffset
AlecDimension_overlay = AlecTools_Overlay()
D_check "offset pick: done in one click" (AlecDimension_editClick [10, 10] [0, 150, 0] true == #stop)
D_check "offset pick: each on its plane, one line" (D_near (AlecDimension_data D_e).offset 150 and D_near (AlecDimension_data D_e2).offset 50)
AlecDimension_editEnd()
D_check "cancel after offset: old offsets" (D_near (AlecDimension_data D_e).offset 20 and D_near (AlecDimension_data D_e2).offset 10)
AlecDimension_editOpen #(D_e)
AlecDimension_stage = #repick
AlecDimension_picked = #()
AlecDimension_editClick [10, 10] [10, 10, 0] true
D_check "re-pick: waits for the second point" (AlecDimension_picked.count == 1)
AlecDimension_editTrack (AlecTools_Overlay()) [10, 10] [10, 90, 0] true
D_check "re-pick: shown live" (D_at D_e.transform.row4 [10, 10, 0] and D_at D_e.transform.row1 D_y)
AlecDimension_editShow AlecDimension_session.pending
D_check "re-pick dropped half way: back" (D_at D_e.transform.row4 D_eTm.row4 and D_at D_e.transform.row1 D_x)
AlecDimension_editClick [10, 10] [10, 90, 0] true
D_check "re-pick: new points, distance from P1 kept" (D_at (AlecDimension_data D_e).pts[2] [80, 0, 0] and D_near (AlecDimension_data D_e).offset 20)
AlecDimension_editEnd()
D_check "cancel after re-pick: old transform and points" (D_at D_e.transform.row4 D_eTm.row4 and D_at D_e.transform.row1 D_x and D_at (AlecDimension_data D_e).pts[2] [100, 0, 0])
global D_h2 = D_linear [100, 0, 0] 20
(AlecDimension_data D_h2).direction = 2
global D_rp = AlecDimension_repick (AlecDimension_stateOf D_h2) #([0, 5, 0], [50, 40, 0])
D_check "re-pick horizontal: axis and line stay" (D_at D_rp.tm.row1 D_x and D_near (D_rp.tm.row4.y + D_rp.offset) 20)

-- selection decides: edit or create
select #(D_e, D_h2)
D_check "selected dimensions are edited" ((AlecDimension_selected()).count == 2)
clearSelection()

-- the caddies open and close
AlecDimension_session = undefined
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
D_check "create caddy opens" (AlecTools_caddyOpen == "DimensionLinear")
AlecTools_closeCaddy()
AlecDimension_editOpen #(D_e)
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
D_check "edit caddy opens" (AlecTools_caddyOpen == "DimensionLinear")
python.Execute "import AlecTools_caddy as _c\n_d = _c.open_caddies()[0]\n_d.styles_button.click()\n_d.style_rows[1].field.enter(1.0)\n_d.style_rows[2].chips['dot'].click()\n_d.multipliers['lineMult'].enter(2.0)"
D_check "edit caddy: a value overrides, live" (findItem (AlecDimension_data D_e).overridesOn "lineThick" > 0 and findItem (AlecDimension_data D_e).overridesOn "endType" > 0 and (AlecDimension_data D_e).lineMult == 2.0)
AlecTools_closeCaddy()
D_check "edit caddy closed: Cancel" (AlecDimension_session == undefined and (AlecDimension_data D_e).overridesOn.count == 0 and (AlecDimension_data D_e).lineMult == 1.0)

-- the whole command through its macro entry: Qt timers press the caddy while the tool or the click loop waits
global D_seen = #()
global D_note = fn note = append D_seen #(AlecDimension_toolOn, AlecDimension_stage)
global D_later = fn later ms code = python.Execute ("from PySide6 import QtCore
from pymxs import runtime as rt
import AlecTools_caddy
QtCore.QTimer.singleShot(" + ms as string + ", lambda: " + code + ")")
clearSelection()
global D_n0 = (D_dims()).count
D_later 700 "rt.D_note()"
D_later 900 "AlecTools_caddy.open_caddies()[0].choices[0].button(4).click()"
D_later 1500 "rt.D_note()"
D_later 1800 "AlecTools_caddy.close_all()"
AlecDimension_run #linear
D_check "run create: the tool runs with the caddy" (D_seen.count == 2 and D_seen[1][1] and D_seen[1][2] == #first)
D_check "run create: a changed option starts it again" (D_seen.count == 2 and D_seen[2][1] and D_seen[2][2] == #points)
D_check "run create: closing ends it, nothing made" (not AlecDimension_toolOn and AlecTools_caddyOpen == "" and (D_dims()).count == D_n0)
AlecTools_forgetSettings()
select D_e
D_seen = #()
D_later 700 "AlecTools_caddy.open_caddies()[0].multipliers['lineMult'].enter(3.0)"
D_later 900 "rt.AlecDimension_editPick(rt.Name('moveOffset'))"
D_later 1700 "rt.D_note()"
D_later 1900 "rt.execute('max select')"
D_later 2500 "rt.D_note()"
D_later 2800 "AlecTools_caddy.open_caddies()[0].ok()"
AlecDimension_run #linear
D_check "run edit: the Offset button runs the pick" (D_seen.count == 2 and D_seen[1][1] and D_seen[1][2] == #moveOffset)
D_check "run edit: a cancelled pick keeps the caddy" (D_seen.count == 2 and not D_seen[2][1])
D_check "run edit: OK ends and keeps" (AlecDimension_session == undefined and AlecTools_caddyOpen == "" and (AlecDimension_data D_e).lineMult == 3.0 and not D_e.isFrozen)
clearSelection()

-- angle: the 4 angles of sides at 0 and 60 degrees
delete (D_dims())
AlecTools_forgetSettings()
viewport.setType #view_top
global D_u60 = [cos 60, sin 60, 0]
global D_p = fn polarPt a r = r * [cos a, sin a, 0]
D_check "sector: inside, outside, side 1 extended, side 2 extended" \
	(AlecDimension_sector D_x D_u60 (D_p 30 5) == 1 and AlecDimension_sector D_x D_u60 (D_p 210 5) == 2 and \
	AlecDimension_sector D_x D_u60 (D_p 120 5) == 3 and AlecDimension_sector D_x D_u60 (D_p 300 5) == 4)
D_check "sector: sides the other way round" (AlecDimension_sector D_u60 D_x (D_p 30 5) == 1 and AlecDimension_sector D_u60 D_x (D_p 120 5) == 4)
global D_sweeps = for w = 1 to 4 collect (AlecDimension_angleArc D_x D_u60 w)[2]
D_check "angle values: 60, 300, 120, 120" (D_near D_sweeps[1] 60 and D_near D_sweeps[2] 300 and D_near D_sweeps[3] 120 and D_near D_sweeps[4] 120)
global D_starts = for w = 1 to 4 collect (AlecDimension_angleArc D_x D_u60 w)[1]
D_check "angle arcs: where they start" (D_near D_starts[1] 0 and D_near D_starts[2] 60 and D_near D_starts[3] 60 and D_near D_starts[4] -120)
global D_ast = AlecDimension_standard()
D_check "angle text" (AlecDimension_formatAngle 60.0 D_ast == "60" + bit.intAsChar 176)

global D_made = fn firstDim = (D_dims())[1]
global D_value = fn dimValue n = (local ca = AlecDimension_data n; (AlecDimension_angleArc ca.pts[2] ca.pts[3] ca.direction)[2])
global D_radii = fn onRadius vs r = (for v in vs where abs (distance v [0, 0, 0] - r) < 0.2 collect v).count

-- 3 points, from points, each of the 4 choices by the last click
AlecDimension_kind = #angle
AlecDimension_section = "DimensionAngle"
global D_angles = #(#(30, 60.0), #(210, 300.0), #(120, 120.0), #(300, 120.0))
for i = 1 to 4 do
(
	AlecDimension_createReset 1 0
	D_click [10, 20, 5]
	D_hover [60, 20, 5]
	D_click ([10, 20, 5] + D_p 0 100)
	D_click ([10, 20, 5] + D_p 60 80)
	D_hover ([10, 20, 5] + D_p D_angles[i][1] 40)
	D_click ([10, 20, 5] + D_p D_angles[i][1] 40)
	local n = D_made()
	local ca = AlecDimension_data n
	D_check ("angle 3 points, choice " + i as string) ((D_dims()).count == 1 and ca.direction == i and D_near (D_value n) D_angles[i][2] \
		and D_near ca.offset 40 and D_at n.transform.row4 [10, 20, 5] and D_at n.transform.row1 D_x and D_at n.transform.row3 D_z)
	D_check ("angle mesh on the arc, choice " + i as string) (D_radii (D_lineVerts n) 40 > 5 and (D_textVerts n).count > 0)
	D_check ("angle: next one starts over, choice " + i as string) (AlecDimension_stage == #angle and AlecDimension_picked.count == 0)
	delete (D_dims())
)

-- 2 lines
AlecDimension_createReset 2 0
D_click [50, 0, 0]
D_click [100, 0, 0]
D_click (D_p 60 30)
D_check "2 lines: waits for the 4th point" (AlecDimension_stage == #angle and (D_dims()).count == 0)
D_click (D_p 60 90)
D_check "2 lines: placing after 4 points" (AlecDimension_stage == #arc and AlecDimension_preview != undefined)
D_click (D_p 30 40)
D_check "angle 2 lines: value and vertex" (D_near (D_value (D_made())) 60 and D_at (D_made()).transform.row4 [0, 0, 0])
delete (D_dims())
AlecDimension_createReset 2 0
for p in #([0, 0, 0], [10, 0, 0], [0, 5, 0], [10, 5, 0]) do D_click p
D_check "2 lines parallel: fourth dropped" (AlecDimension_stage == #angle and AlecDimension_picked.count == 3)

-- flat on a plane, and sides on one line
AlecDimension_createReset 1 1
D_click [0, 0, 0]
D_click [100, 0, 30]
D_click [0, 100, 70]
D_check "angle flat: points moved onto the grid" (AlecDimension_stage == #arc and D_near (AlecDimension_angleArc AlecDimension_placed[1][2] AlecDimension_placed[1][3] 1)[2] 90)
AlecDimension_removePreview()
AlecDimension_createReset 1 0
for p in #([0, 0, 0], [10, 0, 0], [20, 0, 0]) do D_click p
D_check "angle: sides on one line, third dropped" (AlecDimension_stage == #angle and AlecDimension_picked.count == 2)

-- radius and diameter from 3 points
AlecDimension_kind = #radius
AlecDimension_section = "DimensionRadius"
global D_circle = #([60, 20, 0], [10, 70, 0], [-40, 20, 0])  -- center [10, 20, 0], radius 50
for i = 1 to 2 do
(
	AlecDimension_createReset i 0
	D_click D_circle[1]
	D_click D_circle[2]
	D_hover D_circle[3]
	D_check "circle: previewed with 2 points" (AlecDimension_overlay.labels.count == 1 and (D_dims()).count == 0)
	D_click D_circle[3]
	D_hover ([10, 20, 0] + D_p 30 80)
	D_click ([10, 20, 0] + D_p 30 80)
	local n = D_made()
	local ca = AlecDimension_data n
	local nm = #("radius", "diameter")[i]
	D_check (nm + ": center, radius, leader, text outside") (ca.dimKind == nm and D_at n.transform.row4 [10, 20, 0] and \
		D_near (length ca.pts[2]) 50 and D_at ca.pts[2] (D_p 30 50) and D_near ca.offset 80)
	local vs = for v in D_lineVerts n collect length v
	D_check (nm + " outside: leader from the circle out") ((amin vs) > 45 and (amax vs) > 80)
	ca.offset = 20.0
	AlecDimension_build n
	vs = D_lineVerts n
	local back = (for v in vs where dot v (D_p 30 1) < -45 collect v).count
	D_check (nm + " inside: from the center, or across") (if i == 1 then back == 0 else back > 0)
	delete (D_dims())
)
global D_rst = AlecDimension_standard()
D_check "radius text with the prefix" (D_rst["prefixR"] == "R")
AlecDimension_createReset 1 0
for p in #([0, 0, 0], [10, 0, 0], [20, 0, 0]) do D_click p
D_check "radius: 3 points on one line, third dropped" (AlecDimension_stage == #circle and AlecDimension_picked.count == 2)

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
D_check ("upright: angle and radius text all around " + D_bad as string) (D_bad.count == 0)

-- edit an angle and a radius: info, place, re-pick, cancel
global D_ea = AlecDimension_create "angle" (matrix3 1) #([0, 0, 0], D_p 0 100, D_p 60 80) offset:40.0
global D_er = AlecDimension_create "diameter" (matrix3 1) #([0, 0, 0], D_p 0 50) offset:70.0
global D_erad = AlecDimension_create "radius" (transMatrix [300, 0, 0]) #([0, 0, 0], D_p 0 50) offset:25.0
select D_ea
D_check "selected: an angle alone" ((AlecDimension_selected()).count == 1)
select #(D_er, D_erad)
D_check "selected: radius and diameter together" ((AlecDimension_selected()).count == 2)
clearSelection()
AlecDimension_editOpen #(D_ea)
AlecDimension_stage = #moveOffset
AlecDimension_overlay = AlecTools_Overlay()
AlecDimension_editClick [10, 10] (D_p 210 55) true
D_check "angle edit: radius and angle by the click" (D_near (AlecDimension_data D_ea).offset 55 and (AlecDimension_data D_ea).direction == 2)
AlecDimension_editEnd()
D_check "angle edit cancel" (D_near (AlecDimension_data D_ea).offset 40 and (AlecDimension_data D_ea).direction == 1)
AlecDimension_editOpen #(D_ea)
AlecDimension_stage = #repick
AlecDimension_picked = #()
for p in #([5, 5, 0], [105, 5, 0], [5, 105, 0]) do AlecDimension_editClick [10, 10] p true
D_check "angle re-pick: new vertex and sides" (D_at D_ea.transform.row4 [5, 5, 0] and D_near (D_value D_ea) 90)
AlecDimension_editEnd()
D_check "angle re-pick cancel" (D_at D_ea.transform.row4 [0, 0, 0] and D_near (D_value D_ea) 60)
AlecDimension_editOpen #(D_er, D_erad)
AlecDimension_stage = #moveOffset
AlecDimension_editClick [10, 10] [0, 90, 0] true
D_check "radius edit: leader and text by the click" (D_at (AlecDimension_data D_er).pts[2] [0, 50, 0] and D_near (AlecDimension_data D_er).offset 90)
AlecDimension_editEnd()
AlecDimension_editOpen #(D_er)
AlecDimension_stage = #repick
AlecDimension_picked = #()
for p in #([100, 0, 0], [0, 100, 0], [-100, 0, 0]) do AlecDimension_editClick [10, 10] p true
D_check "radius re-pick: new circle, same direction and distance out" (D_near (length (AlecDimension_data D_er).pts[2]) 100 and D_near (AlecDimension_data D_er).offset 120)
AlecDimension_editEnd()

-- the new caddies open, create and edit
for k in #(#linear, #angle, #radius) do
(
	AlecDimension_kind = k
	AlecDimension_section = "DimensionRadius"
	AlecDimension_session = undefined
	python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
	D_check ("create caddy " + k as string) (AlecTools_caddyOpen == "DimensionRadius")
	AlecTools_closeCaddy()
)
for pair in #(#(#angle, D_ea), #(#radius, D_er)) do
(
	AlecDimension_kind = pair[1]
	AlecDimension_editOpen #(pair[2])
	python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
	python.Execute "import AlecTools_caddy as _c\n_d = _c.open_caddies()[0]\n_d.styles_button.click()\n[r for r in _d.style_rows if r.key == 'textHeight'][0].field.enter(9.0)"
	D_check ("edit caddy " + pair[1] as string) (findItem (AlecDimension_data pair[2]).overridesOn "textHeight" > 0)
	AlecTools_closeCaddy()
	D_check ("edit caddy cancel " + pair[1] as string) ((AlecDimension_data pair[2]).overridesOn.count == 0)
)

-- Face view: the text turns to the view's eye and reads left to right there
delete (D_dims())
-- one polygon per glyph
global D_facing = fn facing n eye = (for f = 1 to polyop.getNumFaces n where dot (polyop.getFaceNormal n f) eye > 0.99 collect f).count
global D_fv = D_linear [100, 0, 0] 20
global D_fs = AlecDimension_facedState (AlecDimension_stateOf D_fv) D_front
D_check "face view front: not flipped, tilted up" (not D_fs.textFlip and D_near D_fs.textTilt 90)
AlecDimension_write D_fv D_fs
D_check "face view front: text faces the view" (D_facing D_fv (AlecDimension_toEye D_front) >= 3 and D_facing D_fv D_z > 0)
viewport.setType #view_back
global D_backTM = viewport.getTM()
D_fs = AlecDimension_facedState (AlecDimension_stateOf D_fv) D_backTM
D_check "face view back: flipped" (D_fs.textFlip)
AlecDimension_write D_fv D_fs
D_check "face view back: text faces the view" (D_facing D_fv (AlecDimension_toEye D_backTM) >= 3)
global D_fa = AlecDimension_create "angle" (matrix3 1) #([0, 0, 0], D_p 45 100, D_p 135 80) offset:40.0  -- text along X
global D_persp = (rotateXMatrix -60) * (transMatrix [0, -300, 200])
AlecDimension_write D_fa (AlecDimension_facedState (AlecDimension_stateOf D_fa) (inverse D_persp))
D_check "face view: an angle faces a tilted view" (D_facing D_fa (AlecDimension_toEye (inverse D_persp)) >= 2)
viewport.setType #view_top

-- Match style: style, overrides, sizes and text turn copied, across kinds; the points stay
global D_src = D_linear [100, 0, 0] 20
global D_srcCa = AlecDimension_data D_src
D_srcCa.overrides = AlecDimension_toJson (Dictionary #string #("endType", "dot"))
D_srcCa.overridesOn = #("endType")
D_srcCa.textMult = 2.0
D_srcCa.textTilt = 30.0
global D_mt = AlecDimension_create "radius" (transMatrix [0, 300, 0]) #([0, 0, 0], D_p 0 50) offset:25.0
AlecDimension_editOpen #(D_mt)
AlecDimension_session.pending = AlecDimension_matchedStates AlecDimension_session.pending (AlecDimension_stateOf D_src)
AlecDimension_editAccept()
global D_mtCa = AlecDimension_data D_mt
D_check "match: copied" (D_mtCa.overridesOn as string == #("endType") as string and D_mtCa.textMult == 2.0 and D_mtCa.textTilt == 30.0 and (AlecDimension_fromJson D_mtCa.overrides)["endType"] == "dot")
D_check "match: own kind and points kept" (D_mtCa.dimKind == "radius" and D_near (length D_mtCa.pts[2]) 50 and D_near D_mtCa.offset 25)
AlecDimension_session = undefined
global D_sourceOk = fn sourceOk = (AlecDimension_editOpen #(D_mt); local r = #(AlecDimension_isSource D_src, AlecDimension_isSource D_mt); AlecDimension_session = undefined; r)
D_check "match: a source is another dimension" ((D_sourceOk()) as string == #(true, false) as string)

-- Continue: the edit picks an end, then the create command chains from it (a real run, the clicks given by timers)
delete (D_dims())
AlecTools_forgetSettings()
global D_ct = D_linear [100, 0, 0] 20
global D_wide = AlecDimension_styles()
D_wide["Wide"] = AlecDimension_standard()
(AlecDimension_settingsNode()).alecDimStyles = AlecDimension_toJson D_wide
(AlecDimension_data D_ct).styleName = "Wide"
global D_ctPix = (gw.setTransform (matrix3 1); gw.wTransPoint [100, 0, 0])
D_check "continue: from P2, as made" ((AlecDimension_chainStart (AlecDimension_stateOf D_ct) 2)[2][1][2] == [100, 0, 0])
D_check "continue: from P1, backwards" ((AlecDimension_chainStart (AlecDimension_stateOf D_ct) 1)[2][1][2] == [0, 0, 0])
global D_contClick = fn contClick = AlecDimension_editClick [D_ctPix.x, D_ctPix.y] [100, 0, 0] true
global D_chainClick = fn chainClick = AlecDimension_createClick [10, 10] [150, 40, 0] true
D_seen = #()
select D_ct
D_later 700 "rt.AlecDimension_editPick(rt.Name('continue'))"
D_later 1500 "rt.D_note()"
D_later 1700 "rt.D_contClick()"
D_later 1800 "rt.execute('max select')"
D_later 2600 "rt.D_note()"
D_later 2700 "rt.D_chainClick()"
D_later 3000 "AlecTools_caddy.close_all()"
AlecDimension_run #linear
clearSelection()
global D_ct2 = (for n in D_dims() where n != D_ct collect n)
D_check "continue: the pick ran" (D_seen.count == 2 and D_seen[1][1] and D_seen[1][2] == #continue)
D_check "continue: then the chain" (D_seen.count == 2 and D_seen[2][1] and D_seen[2][2] == #chain)
D_check "continue: one new dimension from P2 on the same line, same style" (D_ct2.count == 1 and D_at D_ct2[1].transform.row4 [100, 0, 0] \
	and D_near (D_ct2[1].transform.row4.y + (AlecDimension_data D_ct2[1]).offset) 20 and (AlecDimension_data D_ct2[1]).styleName == "Wide")
D_check "continue: ended clean" (not AlecDimension_toolOn and AlecTools_caddyOpen == "" and AlecDimension_session == undefined)
AlecTools_forgetSettings()

-- the edit caddy's new buttons
select D_ct
AlecDimension_kind = #linear
AlecDimension_editOpen #(D_ct)
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
viewport.setType #view_front
python.Execute "from PySide6 import QtWidgets\nimport AlecTools_caddy as _c\n_d = _c.open_caddies()[0]\n[b for b in _d.findChildren(QtWidgets.QPushButton) if b.text() == 'Face view'][0].click()"
D_check "edit caddy Face view: live" ((AlecDimension_data D_ct).textTilt != 0.0)
AlecTools_closeCaddy()
D_check "edit caddy Face view: Cancel puts it back" ((AlecDimension_data D_ct).textTilt == 0.0)
viewport.setType #view_top
clearSelection()

-- through the macros: another dimension command while one is open takes its place
delete (D_dims())
clearSelection()
D_seen = #()
global D_kinds = #()
global D_noteKind = fn noteKind = (D_note(); append D_kinds #(AlecDimension_kind, AlecTools_caddyOpen, (D_dims()).count))
D_later 700 "rt.execute('macros.run \"Alec Tools\" \"DimensionAngle\"')"
D_later 1600 "rt.D_noteKind()"
D_later 1900 "rt.execute('macros.run \"Alec Tools\" \"DimensionRadius\"')"
D_later 2800 "rt.D_noteKind()"
D_later 3100 "rt.execute('macros.run \"Alec Tools\" \"DimensionRadius\"')"
macros.run "Alec Tools" "DimensionLinear"
D_check "macros: Angle takes Linear's place" (D_kinds.count == 2 and D_seen[1][1] and D_kinds[1][1] == #angle and D_kinds[1][2] == "DimensionAngle")
D_check "macros: Radius takes Angle's place" (D_kinds.count == 2 and D_seen[2][1] and D_kinds[2][1] == #radius and D_kinds[2][2] == "DimensionRadius" and D_seen[2][2] == #circle)
D_check "macros: the same one again ends it" (not AlecDimension_toolOn and AlecTools_caddyOpen == "" and not AlecDimension_looping and (D_dims()).count == 0)

delete (for o in objects where AlecDimension_data o != undefined or isProperty o #alecDimStyles collect o)
format "failures: %\n" D_fails.count
for f in D_fails do format "FAIL %\n" f
