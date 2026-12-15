-- Dimension build: units, text, text not upside down, overrides (Scale too), depth, rebuild with the helper deleted.
fileIn (getFilenamePath (getThisScriptFilename()) + "dimension_common.ms")

global D_a = D_linear [100, 0, 0] 20
global D_ca = AlecDimension_data D_a

-- units
global D_u = AlecDimension_standard()
T_check "units: Max's, 1 decimal, the unit after by default" (D_u["units"] == "max" and D_u["decimals"] == 1.0 and D_u["angleDecimals"] == 1.0 and D_u["unitSuffix"] == true)
D_u["decimals"] = 0.0
D_u["unitSuffix"] = false
D_u["units"] = "mm"
T_check "units: mm" (AlecDimension_formatLength 123.4 D_u == "1234")
D_u["units"] = "cm"
T_check "units: cm" (AlecDimension_formatLength 123.4 D_u == "123")
D_u["units"] = "m"
D_u["decimals"] = 2.0
T_check "units: m, 2 decimals" (AlecDimension_formatLength 123.4 D_u == "1.23")
D_u["unitSuffix"] = true
T_check "units: the unit after" (AlecDimension_formatLength 123.4 D_u == "1.23" + AlecDimension_unitMark + "m")
global D_unitsWas = #(units.DisplayType, units.MetricType)
units.DisplayType = #metric
units.MetricType = #millimeters
D_u["units"] = "max"
T_check "units: Max's display unit" (AlecDimension_unitName D_u == "mm" and AlecDimension_formatLength 123.4 D_u == "1234.00" + AlecDimension_unitMark + "mm")
units.DisplayType = D_unitsWas[1]
units.MetricType = D_unitsWas[2]
D_ca.prefix = "L="
D_ca.textOverride = "<> (x2)"
D_ca.suffix = "!"
T_check "text: override, prefix, suffix" (AlecDimension_text D_ca "100" == "L=100 (x2)!")
D_ca.prefix = D_ca.textOverride = D_ca.suffix = ""

-- the unit gap: between the outlines of the number and the unit
global D_gapWidth = fn gapWidth s gap =
(
	local st = AlecDimension_standard()
	st["unitGap"] = gap
	local t = AlecDimension_textNode s st (AlecDimension_sizes st)
	local w = AlecDimension_textWidth t
	delete t
	w
)
global D_marked = "12.4" + AlecDimension_unitMark + "cm"
T_check "unit gap: 0 = number and unit touch" (T_near (D_gapWidth D_marked 0.0) ((D_gapWidth "12.4" 0.0) + (D_gapWidth "cm" 0.0)) tol:0.02)
T_check "unit gap: its distance" (T_near (D_gapWidth D_marked 5.0) ((D_gapWidth D_marked 0.0) + 5.0) tol:0.02)
T_check "unit gap: two lines, centered" (T_near (D_gapWidth ("HHHHHHHHHH
" + D_marked) 2.0) (D_gapWidth "HHHHHHHHHH" 2.0) tol:0.02)
global D_before = objects.count
D_textW = fn textW = (local vs = D_textVerts D_a; (D_maxX vs) - (D_minX vs))
D_override D_a "unitGap" 1.0
global D_w1 = D_textW()
D_override D_a "unitGap" 4.0
T_check "unit gap: on a dimension, nothing left behind" (T_near (D_textW()) (D_w1 + 3.0) tol:0.02 and objects.count == D_before)

-- text not upside down
T_check "read sign: plan X" (AlecDimension_readSign (matrix3 1) == 1)
T_check "read sign: plan -X" (AlecDimension_readSign (rotateZMatrix 180) == -1)
T_check "read sign: plan +Y reads bottom to top" (AlecDimension_readSign (rotateZMatrix 90) == 1)
T_check "read sign: plan -Y" (AlecDimension_readSign (rotateZMatrix -90) == -1)
global D_wall = matrix3 [-1, 0, 0] [0, 0, -1] [0, -1, 0] [0, 0, 0]  -- a front wall (normal -Y), X toward world -X
T_check "read sign: wall, X toward -X" (AlecDimension_readSign D_wall == -1)
global D_back2 = D_linear [100, 0, 0] 20 frame:(rotateZMatrix 180)
D_tv = for v in D_textVerts D_back2 collect v * D_back2.transform
D_ty = D_rangeY D_tv
T_check "upright: text above the line in world (+Y)" (D_tv.count > 0 and D_ty[1] > -20 and D_ty[2] < -1)
global D_up = D_linear [100, 0, 0] 20 frame:D_wall
D_tv = for v in D_textVerts D_up collect v * D_up.transform
D_ty = D_rangeY (for v in D_tv collect [v.x, v.z, 0])
T_check "upright: wall text above the line (+Z)" (D_tv.count > 0 and D_ty[1] > -20 and D_ty[2] < -1)
(AlecDimension_data D_back2).textFlip = true
AlecDimension_build D_back2
D_tv = for v in D_textVerts D_back2 collect v * D_back2.transform
T_check "flip: text on the other side" ((D_rangeY D_tv)[2] < -20)

-- overrides
D_override D_a "endType" "tick"
global D_h0 = (D_rangeY (D_textVerts D_a))
D_h0 = D_h0[2] - D_h0[1]
D_ca.overrides = AlecDimension_toJson (Dictionary #string #("textHeight", 14.0))
AlecDimension_build D_a
global D_h = D_rangeY (D_textVerts D_a)
T_check "override: text twice as tall" (T_near (D_h[2] - D_h[1]) (2 * D_h0) tol:0.05)
D_ca.overrides = AlecDimension_toJson (Dictionary #string #("scale", 2.0))
AlecDimension_build D_a
D_h = D_rangeY (D_textVerts D_a)
T_check "Scale override: text twice as tall" (T_near (D_h[2] - D_h[1]) (2 * D_h0) tol:0.05)
T_check "Scale override: wider and longer extension lines" (D_hasVert (D_lineVerts D_a) [-0.25, 3, 0] and D_hasVert (D_lineVerts D_a) [0.25, 25, 0])
D_ca.overrides = AlecDimension_toJson (Dictionary #string #("textPos", "centered"))
AlecDimension_build D_a
T_check "centered: line broken at the text" ((for v in D_lineVerts D_a where abs (v.x - 50) < 3 and abs (v.y - 20) < 1 collect v).count == 0)
D_tv = D_textVerts D_a
D_ty = D_rangeY D_tv
T_check "centered: text on the line" (T_near ((D_ty[1] + D_ty[2]) / 2) 20 tol:0.4)

-- depth
D_override D_a "depth" 2.0
global D_bb = nodeGetBoundingBox D_a D_a.transform
T_check "depth: solid of the depth, closed" (T_near D_bb[1].z 0 and T_near D_bb[2].z 2.0 tol:0.02 and (polyop.getOpenEdges D_a).numberSet == 0)
T_check "depth: attribute kept" (AlecDimension_data D_a != undefined)
global D_l = D_linear [100, -50, 0] 20
global D_lz = for v in D_verts D_l collect v.z
D_override D_l "lift" 0.3
global D_lv = D_verts D_l
T_check "lift: every vert raised by it" (D_lz.count == D_lv.count and (for i = 1 to D_lz.count where not T_near D_lv[i].z (D_lz[i] + 0.3) collect i).count == 0)

-- rebuild with the helper deleted
global D_sh = AlecDimension_settingsNode()
global D_styles = AlecDimension_styles()
global D_big = AlecDimension_standard()
D_big["endType"] = "dot"
D_big["endSize"] = 10.0
D_styles["Big"] = D_big
D_sh.alecDimStyles = AlecDimension_toJson D_styles
global D_g = D_linear [100, 0, 0] 20 style:"Big"
T_check "style Big: used" (T_near (D_maxX (D_lineVerts D_g)) 102.5)
global D_g2 = D_linear [100, 50, 0] 20 style:"Big"
T_check "wire color: same style, same color" (D_g.wirecolor == D_g2.wirecolor)
T_check "wire color: other style, other color" (D_g.wirecolor != D_a.wirecolor)
global D_gCount = polyop.getNumVerts D_g
D_sh.isFrozen = false
delete D_sh
AlecDimension_build D_g
T_check "helper deleted: same build from resolved" (polyop.getNumVerts D_g == D_gCount and T_near (D_maxX (D_lineVerts D_g)) 102.5)
D_helpers = for h in helpers where isProperty h #alecDimStyles collect h
T_check "helper deleted: made again with Standard" (D_helpers.count == 1 and (AlecDimension_styles()).keys.count == 1)

delete (for o in objects where AlecDimension_data o != undefined or isProperty o #alecDimStyles collect o)
T_end()
