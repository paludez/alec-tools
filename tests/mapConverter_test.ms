-- Map Converter (tools/convert/mapConverter.ms): Bitmap, VRayBitmap and Uber Bitmap converted into each other give the same picture
-- (renderMap of the source against renderMap of the result), keep the color space, and stay connected to their materials.
fileIn (AlecTools_path "tools/convert/mapConverter.ms")

global MC_fails = #()

fn MC_check label ok =
(
	if ok then format "PASS %\n" label
	else (format "FAIL %\n" label; append MC_fails label)
)

-- a 64 x 64 image of 16 blocks of different colors, so that any flip, turn or shift shows
fn MC_image =
(
	local f = (getDir #temp) + "\\alecMapConverter_test.png"
	local img = bitmap 64 64 filename:f
	seed 7
	for row = 0 to 3 do for col = 0 to 3 do
	(
		local c = color (random 20 235) (random 20 235) (random 20 235)
		for y = row * 16 to row * 16 + 15 do setPixels img [col * 16, y] (for i = 1 to 16 collect c)
	)
	save img
	close img
	f
)

-- mean difference per channel between the renders of two maps (0-255)
fn MC_diff a b =
(
	local ra = renderMap a size:[48, 48]
	local rb = renderMap b size:[48, 48]
	local total = 0.0
	for y = 0 to 47 do
	(
		local pa = getPixels ra [0, y] 48
		local pb = getPixels rb [0, y] 48
		for i = 1 to 48 do total += (abs (pa[i].r - pb[i].r)) + (abs (pa[i].g - pb[i].g)) + (abs (pa[i].b - pb[i].b))
	)
	total / (48 * 48 * 3)
)

fn MC_converted m target = AlecMapConverter_write (AlecMapConverter_read m) target

-- m converted to target gives the same picture, and converted back again too
fn MC_same label m target =
(
	local out = MC_converted m target
	local d = MC_diff m out
	MC_check (label + " (" + d as string + ")") (d < 6)
	local back = MC_converted out (AlecMapConverter_kind m)
	local d2 = MC_diff m back
	MC_check (label + " and back (" + d2 as string + ")") (d2 < 6)
)

fn MC_setCoords c til ofs angle =
(
	c.U_Tiling = til.x
	c.V_Tiling = til.y
	c.U_Offset = ofs.x
	c.V_Offset = ofs.y
	c.W_angle = angle
)

fn MC_bitmap f til ofs angle =
(
	local b = Bitmaptexture filename:f
	b.filtering = 2
	MC_setCoords b.coords til ofs angle
	b
)

fn MC_mappingTests f =
(
	local targets = #(3) + (if AlecTools_hasVRay() then #(2) else #())
	for target in targets do
	(
		local tn = AlecMapConverter_kindName target
		MC_same ("Bitmap -> " + tn + ", plain") (MC_bitmap f [1, 1] [0, 0] 0) target
		MC_same ("Bitmap -> " + tn + ", tiling offset rotation") (MC_bitmap f [2, 3] [0.1, 0.2] 30) target
		local mirrored = MC_bitmap f [2, 3] [0.1, 0.2] 0
		mirrored.coords.U_Mirror = mirrored.coords.V_Mirror = true
		MC_same ("Bitmap -> " + tn + ", mirror") mirrored target
		local once = MC_bitmap f [3, 2] [0.1, 0] 20
		once.coords.U_Tile = once.coords.V_Tile = false
		MC_same ("Bitmap -> " + tn + ", tile off") once target
	)
	local u = osl_UberBitmap2b()
	u.filename = f
	u.tiling = [4, 2, 1]
	u.scale = 2
	u.offset = [0.15, 0.05, 0]
	u.Rotate = 25
	u.RotCenter = [0.2, 0.7, 0]
	MC_same "Uber Bitmap with scale and rotation center -> Bitmap" u 1
	if AlecTools_hasVRay() do
	(
		local v = VRayBitmap HDRIMapName:f
		MC_setCoords v.coords [2, 3] [0.1, 0.2] 30
		MC_same "VRayBitmap -> Uber Bitmap" v 3
		MC_same "VRayBitmap -> Bitmap" v 1
	)
)

fn MC_bitmapIn f cs =
(
	local b = Bitmaptexture()
	b.bitmap = openBitmap f colorSpace:cs
	b
)

fn MC_colorTests f =
(
	for cs in #("sRGB", "Raw", "ACEScg", "scene-linear Rec.709-sRGB") do
	(
		local b = MC_bitmapIn f cs
		local u = MC_converted b 3
		MC_check ("color " + cs + ": Uber Bitmap takes the name") (u.Filename_ColorSpace == cs)
		MC_check ("color " + cs + ": Bitmap -> Uber Bitmap renders alike") (MC_diff b u < 4)
		local back = MC_converted u 1
		MC_check ("color " + cs + ": Uber Bitmap -> Bitmap keeps it") (back.bitmap.colorSpace == cs)
		if AlecTools_hasVRay() do
		(
			local v = MC_converted b 2
			MC_check ("color " + cs + ": Bitmap -> VRayBitmap renders alike") (MC_diff b v < 4)
			MC_check ("color " + cs + ": VRayBitmap -> Uber Bitmap takes the name") ((MC_converted v 3).Filename_ColorSpace == cs)
			MC_check ("color " + cs + ": VRayBitmap -> Bitmap keeps it") ((MC_converted v 1).bitmap.colorSpace == cs)
		)
	)
	local auto = Bitmaptexture filename:f
	MC_check "color by the rules: Uber Bitmap stays auto" ((MC_converted auto 3).Filename_ColorSpace == "auto")
	local ua = osl_UberBitmap2b()
	ua.filename = f
	if AlecTools_hasVRay() do MC_check "color auto: VRayBitmap stays auto" ((MC_converted ua 2).color_space == 4)
)

-- Bitmap and VRayBitmap share the Coordinates and Output rollouts, the cropping and the channel outputs
fn MC_rolloutTests f =
(
	local b = Bitmaptexture filename:f
	b.coords.mapChannel = 3
	b.coords.blur = 0.4
	b.coords.U_Angle = 12
	b.output.invert = true
	b.output.RGB_Level = 1.5
	b.apply = true
	b.clipu = 0.1
	b.clipw = 0.5
	b.alphaSource = 2
	local v = MC_converted b 2
	MC_check "Bitmap -> VRayBitmap keeps the coordinates" (v.coords.mapChannel == 3 and abs (v.coords.blur - 0.4) < 0.001 and v.coords.U_Angle == 12)
	MC_check "Bitmap -> VRayBitmap keeps the output" (v.output.invert and v.output.RGB_Level == 1.5)
	MC_check "Bitmap -> VRayBitmap keeps the cropping" (v.cropplace_on and abs (v.cropplace_u - 0.1) < 0.001 and abs (v.cropplace_width - 0.5) < 0.001)
	MC_check "Bitmap -> VRayBitmap keeps the alpha source" (v.alphaSource == 2)
	local back = MC_converted v 1
	MC_check "VRayBitmap -> Bitmap keeps all of it" (back.coords.mapChannel == 3 and back.output.invert and back.apply and abs (back.clipw - 0.5) < 0.001 and back.alphaSource == 2)
	local r = AlecMapConverter_read b
	local u = AlecMapConverter_write r 3
	MC_check "Bitmap -> Uber Bitmap keeps the map channel" (u.UVSet == 3)
	MC_check "Bitmap -> Uber Bitmap lists what it cannot hold" (r.notes.count >= 3)
)

fn MC_slot mtl = AlecMapConverter_kind (if classOf mtl.base_color_map == MultiOutputChannelTexmapToTexmap then mtl.base_color_map.sourceMap else mtl.base_color_map)

-- the real run on the scene: one bitmap shared by two materials, and an Uber Bitmap whose A output is used
fn MC_sceneTests f =
(
	local shared = Bitmaptexture filename:f name:"MC_shared"
	local m1 = OpenPBR_Material name:"MC_m1" base_color_map:shared
	local m2 = OpenPBR_Material name:"MC_m2" base_color_map:shared
	local b1 = box name:"MC_box1" material:m1
	local b2 = box name:"MC_box2" material:m2
	local order = #(3) + (if AlecTools_hasVRay() then #(2) else #()) + #(1)
	for target in order do
	(
		select #(b1, b2)
		AlecMapConverter_execute (AlecMapConverter_Settings input:1 target:target)
		local tn = AlecMapConverter_kindName target
		MC_check ("selected objects -> " + tn + ": both materials have it") (MC_slot m1 == target and MC_slot m2 == target)
		MC_check ("selected objects -> " + tn + ": still one shared map") (m1.base_color_map == m2.base_color_map)
		local map = if target == 3 then m1.base_color_map.sourceMap else m1.base_color_map
		MC_check ("selected objects -> " + tn + ": name kept") (map.name == "MC_shared")
	)
	local u = osl_UberBitmap2b()
	u.filename = f
	local col = AlecTools_mapOutput u
	local alpha = AlecTools_mapOutput u
	alpha.outputChannelIndex = 5
	local m3 = OpenPBR_Material name:"MC_m3" base_color_map:col geometry_opacity_map:alpha
	local b3 = box name:"MC_box3" material:m3
	AlecMapConverter_execute (AlecMapConverter_Settings input:2 target:1)
	MC_check "scene -> Bitmap: the color output became a Bitmap" (classOf m3.base_color_map == Bitmaptexture and m3.base_color_map.rgbOutput == 0)
	MC_check "scene -> Bitmap: the A output became a Bitmap that gives its alpha" (classOf m3.geometry_opacity_map == Bitmaptexture and m3.geometry_opacity_map.rgbOutput == 1)
	AlecMapConverter_execute (AlecMapConverter_Settings input:2 target:3)
	MC_check "scene -> Uber Bitmap: alpha as RGB goes to the A output" (classOf m3.geometry_opacity_map == MultiOutputChannelTexmapToTexmap and m3.geometry_opacity_map.outputChannelIndex == 5)
	MC_check "scene -> Uber Bitmap: nothing left to convert" ((AlecMapConverter_sources (AlecMapConverter_Settings input:2 target:3)).count == 0)
	delete #(b1, b2, b3)
)

(
	local f = MC_image()
	MC_mappingTests f
	MC_colorTests f
	if AlecTools_hasVRay() do MC_rolloutTests f
	MC_sceneTests f
	deleteFile f
)

format "% failures\n" MC_fails.count
for label in MC_fails do format "FAIL %\n" label
