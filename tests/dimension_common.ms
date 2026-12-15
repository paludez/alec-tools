-- Shared setup of the dimension tests (tests/dimension_*_test.ms): built-in styles, the build and create/edit code, helpers.
-- Text verts are told from line verts by their local z: flat TextPlus letters lie at z 0.001, strips at z 0.

global AlecDimension_defaultsFile = getDir #temp + "/AlecDimStyles_none.json"  -- the built-in styles, not the user's defaults
deleteFile AlecDimension_defaultsFile
fileIn (AlecTools_path "tools/dimension/dimensionBuild.ms")
fileIn (AlecTools_path "tools/dimension/dimension.ms")

-- the tests' numbers are written for these sizes, not the built-in ones (sized for small objects)
global D_builtinStandard = AlecDimension_standard
global AlecDimension_standard = fn testStandard =
(
	local d = D_builtinStandard()
	for kv in #(#("extOffset", 1.5), #("extBeyond", 2.5), #("endSize", 3.0), #("textGap", 1.5), #("textHeight", 7.0), \
		#("lineThick", 0.25), #("endThick", 0.5), #("unitGap", 2.0), #("lift", 0.0)) do d[kv[1]] = kv[2]
	d
)

-- local verts of a dimension, all / line and ends only / text only
global D_verts = fn verts n = in coordsys local (for i = 1 to polyop.getNumVerts n collect polyop.getVert n i)
global D_lineVerts = fn lineVerts n = for v in D_verts n where abs v.z < 0.0005 collect v
global D_textVerts = fn textVerts n = for v in D_verts n where abs (v.z - 0.001) < 0.0005 collect v
global D_hasVert = fn hasVert vs p = (for v in vs where distance v p < 0.01 collect v).count > 0
global D_maxX = fn maxX vs = (local m = -1e9; for v in vs do m = amax m v.x; m)
global D_minX = fn minX vs = (local m = 1e9; for v in vs do m = amin m v.x; m)
global D_rangeY = fn rangeY vs = (local lo = 1e9; local hi = -1e9; for v in vs do (lo = amin lo v.y; hi = amax hi v.y); #(lo, hi))
global D_override = fn override n key value = (local ca = AlecDimension_data n; local d = AlecDimension_fromJson ca.overrides; d[key] = value; ca.overrides = AlecDimension_toJson d; AlecDimension_build n)
global D_overrides = fn overrides n = AlecDimension_fromJson (AlecDimension_data n).overrides
global D_linear = fn linear p2 offset frame:(matrix3 1) style:"Standard" = AlecDimension_create "linear" frame #([0, 0, 0], p2) offset:offset styleName:style
global D_dims = fn dims = for o in objects where AlecDimension_data o != undefined collect o
global D_click = fn dimClick p = AlecDimension_createClick [10, 10] p true
global D_hover = fn hover p = AlecDimension_track [10, 10] p true
global D_at = fn at_ a b = distance a b < 0.01
global D_x = [1, 0, 0]
global D_y = [0, 1, 0]
global D_z = [0, 0, 1]
global D_p = fn polarPt a r = r * [cos a, sin a, 0]
global D_made = fn firstDim = (D_dims())[1]
global D_value = fn dimValue n = (local ca = AlecDimension_data n; (AlecDimension_angleArc ca.pts[2] ca.pts[3] ca.direction)[2])
