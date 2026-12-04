-- Dimension build: JSON of the styles, a plain linear dimension, helper and material, every end type, a rotated plane.
fileIn (getFilenamePath (getThisScriptFilename()) + "dimension_common.ms")

-- JSON
global D_st = AlecDimension_standard()
D_st["note"] = "a \"b\"\nc\\d"
global D_back = (AlecDimension_fromJson (AlecDimension_toJson (Dictionary #string #("S", D_st))))["S"]
T_check "json: every key back" (D_back.keys.count == D_st.keys.count)
T_check "json: strings, Ø, escapes" (D_back["font"] == "Arial" and D_back["prefixD"] == bit.intAsChar 216 and D_back["note"] == D_st["note"])
T_check "json: numbers and booleans" (D_back["textHeight"] == 7.0 and D_back["lineThick"] == 0.25 and D_back["hideExt1"] == false)

-- a plain linear dimension, Standard (ticks, text above)
global D_a = D_linear [100, 0, 0] 20
global D_ca = AlecDimension_data D_a
T_check "linear: Editable Poly with the attribute" (classOf D_a.baseObject == Editable_Poly and D_ca != undefined and D_ca.dimKind == "linear")
T_check "linear: on the Dimensions layer, no shadows, not in reflections" (D_a.layer.name == "Dimensions" and not D_a.castShadows and not D_a.receiveShadows and not D_a.secondaryVisibility)
T_check "linear: shared OpenPBR, emissive" (classOf D_a.material == OpenPBR_Material and D_a.material.name == "Alec Dimension FFFFFF" and D_a.material.emission_weight == 1 and D_a.material.base_weight == 0)
global D_lv = D_lineVerts D_a
T_check "linear: extension line 1 from the gap to past the line" (D_hasVert D_lv [-0.125, 1.5, 0] and D_hasVert D_lv [0.125, 22.5, 0])
T_check "linear: extension line 2" (D_hasVert D_lv [99.875, 1.5, 0] and D_hasVert D_lv [100.125, 22.5, 0])
T_check "linear: dimension line" (D_hasVert D_lv [0, 19.875, 0] and D_hasVert D_lv [100, 20.125, 0])
global D_tv = D_textVerts D_a
global D_ty = D_rangeY D_tv
T_check "linear: text above the line by the gap" (D_tv.count > 0 and T_near D_ty[1] 21.625 tol:0.4 and D_ty[2] > 25)
T_check "linear: text centered" (T_near ((D_minX D_tv + D_maxX D_tv) / 2) 50 tol:0.5)
T_check "linear: resolved style kept" ((AlecDimension_fromJson D_ca.resolved)["endType"] == "tick")
global D_count = polyop.getNumVerts D_a
AlecDimension_build D_a
T_check "rebuild: same node, same verts" (polyop.getNumVerts D_a == D_count and AlecDimension_data D_a != undefined)

-- helper
global D_b = D_linear [50, 0, 0] -10
global D_helpers = for h in helpers where isProperty h #alecDimStyles collect h
T_check "helper: one, frozen, not renderable, on the layer" (D_helpers.count == 1 and D_helpers[1].isFrozen and not D_helpers[1].renderable and D_helpers[1].layer.name == "Dimensions")
T_check "helper: has Standard" (hasDictValue (AlecDimension_styles()) "Standard")
T_check "material: one shared" (D_b.material == D_a.material)
T_check "offset below: extension lines go down" (D_hasVert (D_lineVerts D_b) [-0.125, -1.5, 0] and D_hasVert (D_lineVerts D_b) [0.125, -12.5, 0])

-- end types (override endType)
D_override D_a "endType" "none"
global D_noneX = D_maxX (D_lineVerts D_a)
T_check "end none: nothing past the extension line" (T_near D_noneX 100.125)
D_override D_a "endType" "tick"
T_check "end tick: oblique stroke past the line" (T_near (D_maxX (D_lineVerts D_a)) (100 + 1.5 * 0.7071 + 0.25 * 0.7071) tol:0.02)
D_override D_a "endType" "dot"
T_check "end dot: disc of radius size / 4" (T_near (D_maxX (D_lineVerts D_a)) 100.75 and D_hasVert (D_lineVerts D_a) [100.75, 20, 0])
D_override D_a "endType" "arrow"
D_lv = D_lineVerts D_a
T_check "end arrow: tips on the extension lines, inside" (D_hasVert D_lv [0, 20, 0] and D_hasVert D_lv [100, 20, 0] and D_hasVert D_lv [3, 20.5, 0] and D_hasVert D_lv [97, 19.5, 0])
global D_short = D_linear [5, 0, 0] 20
D_override D_short "endType" "arrow"
D_lv = D_lineVerts D_short
T_check "end arrow, short: outside, line extended" (D_hasVert D_lv [-3, 20.5, 0] and T_near (D_minX D_lv) -6 and T_near (D_maxX D_lv) 11)

-- rotated plane
global D_rot = (eulerAngles 30 40 50) as matrix3
D_rot.row4 = [10, 20, 30]
global D_r = D_linear [80, 0, 0] 15 frame:D_rot
global D_world = for v in D_verts D_r collect v * D_r.transform
T_check "rotated: transform is the plane" (distance D_r.transform.row4 D_rot.row4 < 0.001 and distance D_r.transform.row1 D_rot.row1 < 0.001 and distance D_r.transform.row3 D_rot.row3 < 0.001)
T_check "rotated: extension line 2 in world" (D_hasVert D_world ([79.875, 1.5, 0] * D_rot) and D_hasVert D_world ([80.125, 17.5, 0] * D_rot))
T_check "rotated: flat on the plane" ((for v in D_verts D_r where abs v.z > 0.002 collect v).count == 0)

delete (for o in objects where AlecDimension_data o != undefined or isProperty o #alecDimStyles collect o)
T_end()
