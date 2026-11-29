-- MapConverter: converts bitmap maps between Bitmap (3ds Max), VRayBitmap and Uber Bitmap (OSL), in both directions.
-- Click: converts with the last settings. Shift + click (or a toolbar right click) opens the caddy (tools/mapConverterCaddy.py).
-- Each source is read into one record and the target is written from it: file, color space, map channel, tiling, offset, rotation,
-- wrap (tile, mirror, off), real-world size, and between Bitmap and VRayBitmap also the whole Coordinates and Output rollouts, the
-- cropping and the channel outputs. Everything that used the old map gets the new one (replaceInstances), in one undo step.
-- What did not map is listed in the Listener.
--
-- Mapping, checked by comparing renders (tests/mapConverter_test.ms). c = [0.5, 0.5], S = tiling, R = rotation by the W angle:
--   Bitmap, VRayBitmap: p = S R (x - offset - c) + c; with Mirror on the lookup is 2p, mirrored
--   Uber Bitmap:        p = S (R (x - offset - center) + center) / scale

-- the macro loads this file on every press: a caddy still open from the last press closes first
AlecTools_closeCaddy()

-- settings: the last choice is the next default, for this scene (lib/settings.ms)
struct AlecMapConverter_Settings
(
	input = 1,     -- 1 selected objects, 2 scene, 3 Material Editor slots
	target = 3     -- 1 Bitmap, 2 VRayBitmap, 3 Uber Bitmap
)

-- what is read from a source map. colorSpace is the name of a 3ds Max color space, "" when not known; colorAuto: the source
-- chose it by itself. uvGen and output are the source's Coordinates and Output, undefined for an Uber Bitmap
struct AlecMapConverter_Rec
(
	file = "", colorSpace = "", colorAuto = true,
	channel = 1, til = [1, 1], ofs = [0, 0], angle = 0.0, wrap = #tile,
	realWorld = false, realWidth = 1.0, realHeight = 1.0,
	uvGen, output,
	cropOn = false, crop = #(0.0, 0.0, 1.0, 1.0), cropPlace = 0,
	rgbOutput = 0, monoOutput = 0, alphaSource = 0,
	notes = #()
)

struct AlecMapConverter_Job (log = #(), converted = 0)

fn AlecMapConverter_note r text = append r.notes text

fn AlecMapConverter_noteIf r test text = if test do append r.notes text

fn AlecMapConverter_isUber m = classOf m == OSLMap and matchPattern m.OSLShaderName pattern:"UberBitmap*"

-- 1 Bitmap, 2 VRayBitmap, 3 Uber Bitmap, 0 anything else
fn AlecMapConverter_kind m =
(
	case of
	(
		(classOf m == Bitmaptexture): 1
		(AlecTools_hasVRay() and classOf m == VRayBitmap): 2
		(AlecMapConverter_isUber m): 3
		default: 0
	)
)

fn AlecMapConverter_kindName kind = (#("Bitmap", "VRayBitmap", "Uber Bitmap"))[kind]

-- p turned counter-clockwise by deg
fn AlecMapConverter_rot p deg = [p.x * cos deg - p.y * sin deg, p.x * sin deg + p.y * cos deg]

-- read

fn AlecMapConverter_readWrap r c =
(
	r.wrap = case of
	(
		(c.U_Mirror and c.V_Mirror): #mirror
		(c.U_Tile and c.V_Tile): #tile
		(not (c.U_Mirror or c.V_Mirror or c.U_Tile or c.V_Tile)): #black
		default:
		(
			AlecMapConverter_note r "Tile / Mirror differ on U and V: an Uber Bitmap has one wrap mode for both"
			#tile
		)
	)
)

-- the Coordinates rollout of a Bitmap or VRayBitmap
fn AlecMapConverter_readCoords r c =
(
	r.uvGen = c
	r.channel = c.mapChannel
	r.til = [c.U_Tiling, c.V_Tiling]
	r.ofs = [c.U_Offset, c.V_Offset]
	r.angle = c.W_angle
	r.realWorld = c.realWorldScale
	r.realWidth = c.realWorldWidth
	r.realHeight = c.realWorldHeight
	AlecMapConverter_readWrap r c
)

fn AlecMapConverter_readOutputs r m =
(
	r.rgbOutput = m.rgbOutput
	r.monoOutput = m.monoOutput
	r.alphaSource = m.alphaSource
)

-- a Bitmap's color space is on its loaded image; an image that is not loaded leaves it to the target
fn AlecMapConverter_readBitmapColor r m =
(
	local img = m.bitmap
	if img != undefined and classOf img.colorSpace == String do
	(
		r.colorSpace = img.colorSpace
		r.colorAuto = img.colorSpaceSource == #inputRules
	)
)

fn AlecMapConverter_readBitmap r m =
(
	r.file = m.filename
	AlecMapConverter_readBitmapColor r m
	AlecMapConverter_readCoords r m.coords
	r.output = m.output
	r.cropOn = m.apply
	r.crop = #(m.clipu, m.clipv, m.clipw, m.cliph)
	r.cropPlace = m.cropPlace
	AlecMapConverter_readOutputs r m
)

-- VRayBitmap: color_space is the transfer function (0 none, 2 sRGB, 4 auto), rgbColorSpace the primaries (1 sRGB, 2 ACEScg, 3 raw;
-- 0 renders as sRGB)
fn AlecMapConverter_linearName primaries =
	if primaries == 2 then "ACEScg" else if primaries == 3 then "Raw" else "scene-linear Rec.709-sRGB"

fn AlecMapConverter_readVRayColor r m =
(
	local name = case m.color_space of
	(
		4: ""
		2:
		(
			AlecMapConverter_noteIf r (m.rgbColorSpace == 2 or m.rgbColorSpace == 3) "sRGB transfer with ACEScg or raw primaries has no 3ds Max color space, sRGB was used"
			"sRGB"
		)
		0: AlecMapConverter_linearName m.rgbColorSpace
		default:
		(
			AlecMapConverter_note r "the VRayBitmap transfer function (inverse gamma or from 3ds Max) was not converted, auto was used"
			""
		)
	)
	r.colorSpace = name
	r.colorAuto = name == ""
)

fn AlecMapConverter_readVRay r m =
(
	r.file = m.HDRIMapName
	AlecMapConverter_readVRayColor r m
	AlecMapConverter_readCoords r m.coords
	r.output = m.output
	r.cropOn = m.cropplace_on
	r.crop = #(m.cropplace_u, m.cropplace_v, m.cropplace_width, m.cropplace_height)
	r.cropPlace = m.cropplace_mode
	AlecMapConverter_readOutputs r m
	AlecMapConverter_noteIf r (m.maptype != 4) "the VRayBitmap Mapping type is not 3ds Max standard: its mapping was not converted"
	AlecMapConverter_noteIf r (m.multiplier != 1.0 or m.renderMultiplier != 1.0) "the VRayBitmap multipliers were not copied"
)

fn AlecMapConverter_readUberWrap r m =
(
	r.wrap = case m.WrapMode of
	(
		"periodic": #tile
		"mirror": #mirror
		"black": #black
		default:
		(
			AlecMapConverter_note r ("Wrap Mode " + m.WrapMode + " has no match, tiling was used")
			#tile
		)
	)
)

-- the Bitmap offset that gives the same picture as the Uber Bitmap's offset, rotation center and tiling
fn AlecMapConverter_uberOffset m scaled lookups =
(
	local c = [0.5, 0.5]
	local center = [m.RotCenter.x, m.RotCenter.y]
	local back = [lookups * c.x / scaled.x, lookups * c.y / scaled.y] - center
	[m.offset.x, m.offset.y] + center - c + AlecMapConverter_rot back (-m.Rotate)
)

fn AlecMapConverter_readUber r m =
(
	r.file = m.filename
	r.colorAuto = (toLower m.Filename_ColorSpace) == "auto"
	r.colorSpace = if r.colorAuto then "" else m.Filename_ColorSpace
	r.channel = m.UVSet
	AlecMapConverter_readUberWrap r m
	local lookups = if r.wrap == #mirror then 2.0 else 1.0
	local scaled = [m.tiling.x, m.tiling.y] / m.scale
	if scaled.x != 0 and scaled.y != 0 do
	(
		r.til = scaled / lookups
		r.ofs = AlecMapConverter_uberOffset m scaled lookups
	)
	r.angle = m.Rotate
	r.realWorld = m.RealWorld != 0
	r.realWidth = m.RealWidth
	r.realHeight = m.RealHeight
	AlecMapConverter_noteIf r (m.RotAxis != [0, 0, 1]) "the Uber Bitmap Rotation Axis is not Z: only the angle was copied"
	AlecMapConverter_noteIf r (m.manualGamma != 1.0) "the Uber Bitmap Manual Gamma was not copied"
	AlecMapConverter_noteIf r (m.UDIM != 0) "the Uber Bitmap UDIM lookup was not copied"
	AlecMapConverter_noteIf r r.realWorld "Real-World size copied: check the placement"
)

fn AlecMapConverter_read m =
(
	local r = AlecMapConverter_Rec()
	case AlecMapConverter_kind m of
	(
		1: AlecMapConverter_readBitmap r m
		2: AlecMapConverter_readVRay r m
		3: AlecMapConverter_readUber r m
	)
	r
)

-- write

fn AlecMapConverter_copyProps src dst skip =
	for p in getPropNames src where findItem skip p == 0 do setProperty dst p (getProperty src p)

-- the Coordinates of a new Bitmap or VRayBitmap: all of the source's when it has them, the record's values after an Uber Bitmap
fn AlecMapConverter_setCoords r c =
(
	if r.uvGen != undefined then AlecMapConverter_copyProps r.uvGen c #(#UVTransform)
	else
	(
		c.mapChannel = r.channel
		c.U_Tiling = r.til.x
		c.V_Tiling = r.til.y
		c.U_Offset = r.ofs.x
		c.V_Offset = r.ofs.y
		c.W_angle = r.angle
		-- the real-world size and the tiling are one value in the Coordinates: the size is set only when it is the one in use
		if r.realWorld do
		(
			c.realWorldScale = true
			c.realWorldWidth = r.realWidth
			c.realWorldHeight = r.realHeight
		)
		if r.wrap == #mirror do c.U_Mirror = c.V_Mirror = true
		if r.wrap == #black do c.U_Tile = c.V_Tile = false
	)
)

fn AlecMapConverter_setOutputs r m =
(
	if r.output != undefined do AlecMapConverter_copyProps r.output m.output #()
	m.rgbOutput = r.rgbOutput
	m.monoOutput = r.monoOutput
	m.alphaSource = r.alphaSource
)

-- a color space the source set by hand goes on the image as it is opened; the rest is left to 3ds Max's own rules
fn AlecMapConverter_setBitmapFile r b =
(
	if r.colorAuto or r.colorSpace == "" then b.filename = r.file
	else if doesFileExist r.file then b.bitmap = openBitmap r.file colorSpace:r.colorSpace
	else
	(
		b.filename = r.file
		AlecMapConverter_note r ("file not found, color space " + r.colorSpace + " was not set")
	)
)

fn AlecMapConverter_writeBitmap r =
(
	local b = Bitmaptexture()
	AlecMapConverter_setBitmapFile r b
	AlecMapConverter_setCoords r b.coords
	AlecMapConverter_setOutputs r b
	b.apply = r.cropOn
	b.clipu = r.crop[1]
	b.clipv = r.crop[2]
	b.clipw = r.crop[3]
	b.cliph = r.crop[4]
	b.cropPlace = r.cropPlace
	b
)

-- #(color_space, rgbColorSpace) of a 3ds Max color space name, auto for "" and for a name V-Ray has no setting for
fn AlecMapConverter_vrayColor r =
(
	case r.colorSpace of
	(
		"": #(4, 0)
		"sRGB": #(2, 1)
		"Raw": #(0, 3)
		"ACEScg": #(0, 2)
		"scene-linear Rec.709-sRGB": #(0, 1)
		default:
		(
			AlecMapConverter_note r ("color space " + r.colorSpace + " has no VRayBitmap setting, auto was used")
			#(4, 0)
		)
	)
)

fn AlecMapConverter_writeVRay r =
(
	local v = VRayBitmap()
	v.HDRIMapName = r.file
	local cs = AlecMapConverter_vrayColor r
	v.color_space = cs[1]
	v.rgbColorSpace = cs[2]
	AlecMapConverter_setCoords r v.coords
	AlecMapConverter_setOutputs r v
	v.cropplace_on = r.cropOn
	v.cropplace_u = r.crop[1]
	v.cropplace_v = r.crop[2]
	v.cropplace_width = r.crop[3]
	v.cropplace_height = r.crop[4]
	v.cropplace_mode = r.cropPlace
	v
)

-- what an Uber Bitmap has no setting for
fn AlecMapConverter_uberNotes r =
(
	local c = r.uvGen
	local o = r.output
	if c != undefined do
	(
		AlecMapConverter_noteIf r (c.mappingType != 0 or c.mapping != 0) "the mapping is not Texture / Explicit Map Channel: an Uber Bitmap only reads a map channel"
		AlecMapConverter_noteIf r (c.U_Angle != 0 or c.V_Angle != 0 or c.UVW_Type != 0) "U / V angle or a VW / WU plane not copied"
		AlecMapConverter_noteIf r c.Noise_On "Noise not copied"
	)
	if o != undefined do
		AlecMapConverter_noteIf r (o.invert or o.clamp or o.alphaFromRGB or o.enableColorMap or o.output_amount != 1.0 or o.RGB_Level != 1.0 or o.RGB_Offset != 0.0) "Output rollout not copied: an Uber Bitmap has none"
	AlecMapConverter_noteIf r r.cropOn "Cropping / Placement not copied"
	AlecMapConverter_noteIf r (r.monoOutput == 1 and r.rgbOutput != 1) "Mono Channel Output was Alpha: connect the A output where a single value is read"
	AlecMapConverter_noteIf r r.realWorld "Real-World size copied: check the placement"
)

fn AlecMapConverter_writeUber r =
(
	local u = osl_UberBitmap2b()
	u.filename = r.file
	u.Filename_ColorSpace = if r.colorAuto or r.colorSpace == "" then "auto" else r.colorSpace
	u.UVSet = r.channel
	local lookups = if r.wrap == #mirror then 2.0 else 1.0
	local c = [0.5, 0.5]
	u.tiling = [lookups * r.til.x, lookups * r.til.y, 1]
	u.Rotate = r.angle
	if r.til.x != 0 and r.til.y != 0 do
	(
		local ofs = r.ofs + AlecMapConverter_rot (c - [c.x / r.til.x, c.y / r.til.y]) (-r.angle)
		u.offset = [ofs.x, ofs.y, 0]
	)
	u.WrapMode = if r.wrap == #mirror then "mirror" else if r.wrap == #black then "black" else "periodic"
	if r.realWorld do
	(
		u.RealWorld = 1
		u.RealWidth = r.realWidth
		u.RealHeight = r.realHeight
	)
	AlecMapConverter_uberNotes r
	u
)

fn AlecMapConverter_write r target =
(
	case target of
	(
		1: AlecMapConverter_writeBitmap r
		2: AlecMapConverter_writeVRay r
		3: AlecMapConverter_writeUber r
	)
)

-- replace

-- an Uber Bitmap sits in a slot through a node for one of its outputs: Col (RGB), or A when the source gave its alpha as RGB
fn AlecMapConverter_replaceWithUber r m u =
(
	local channel = AlecTools_mapOutput u
	if r.rgbOutput == 1 do channel.outputChannelIndex = 5
	replaceInstances m channel
)

fn AlecMapConverter_alphaCopy out =
(
	local a = copy out
	a.rgbOutput = 1
	a.monoOutput = 1
	a.name = out.name + "_alpha"
	a
)

-- every output node of the Uber Bitmap gives way to the new map: the A output to a copy that gives its alpha, the others to the map
fn AlecMapConverter_replaceUber r m out =
(
	local channels = for d in refs.dependents m where classOf d == MultiOutputChannelTexmapToTexmap and d.sourceMap == m collect d
	local alpha = undefined
	for channel in channels do
	(
		local index = channel.outputChannelIndex
		if index == 5 then
		(
			if alpha == undefined do alpha = AlecMapConverter_alphaCopy out
			replaceInstances channel alpha
		)
		else
		(
			AlecMapConverter_noteIf r (index >= 2 and index <= 4) "the R, G or B output has no match: the whole map was connected instead"
			replaceInstances channel out
		)
	)
	replaceInstances m out
)

fn AlecMapConverter_convertOne job m target =
(
	local kind = AlecMapConverter_kind m
	local r = AlecMapConverter_read m
	local out = AlecMapConverter_write r target
	out.name = m.name
	if target == 3 then AlecMapConverter_replaceWithUber r m out
	else if kind == 3 then AlecMapConverter_replaceUber r m out
	else replaceInstances m out
	job.converted += 1
	append job.log (m.name + ": " + AlecMapConverter_kindName kind + " -> " + AlecMapConverter_kindName target)
	for n in r.notes do append job.log ("    " + n)
)

-- scene

fn AlecMapConverter_classes = #(Bitmaptexture, OSLMap) + (if AlecTools_hasVRay() then #(VRayBitmap) else #())

-- the bitmap maps under root, or of the whole scene when root is undefined
fn AlecMapConverter_mapsOf root =
(
	local found = #()
	for c in AlecMapConverter_classes() do join found (if root == undefined then getClassInstances c else getClassInstances c target:root)
	found
)

fn AlecMapConverter_sources s =
(
	local found = #()
	case s.input of
	(
		1: for o in selection where o.material != undefined do join found (AlecMapConverter_mapsOf o.material)
		2: found = AlecMapConverter_mapsOf undefined
		3: for i = 1 to meditMaterials.count do join found (AlecMapConverter_mapsOf meditMaterials[i])
	)
	for m in makeUniqueArray found where AlecMapConverter_kind m > 0 and AlecMapConverter_kind m != s.target collect m
)

fn AlecMapConverter_execute s =
(
	local maps = AlecMapConverter_sources s
	if s.target == 2 and not AlecTools_hasVRay() then displayTempPrompt "Map Converter: V-Ray is not installed, no VRayBitmap can be made" 4000
	else if maps.count == 0 then displayTempPrompt "Map Converter: no bitmaps to convert" 3000
	else
	(
		local job = AlecMapConverter_Job()
		undo "Map Converter" on
		(
			for m in maps do AlecMapConverter_convertOne job m s.target
		)
		AlecTools_report ("Map Converter: " + job.converted as string + " converted to " + AlecMapConverter_kindName s.target) job.log
	)
)

-- what the caddy (tools/mapConverterCaddy.py) calls

fn AlecMapConverter_lastSettings = AlecTools_recallSettings "MapConverter" (AlecMapConverter_Settings())

-- OK in the caddy: the settings are kept for this scene, then the conversion runs
fn AlecMapConverter_apply input target =
(
	local s = AlecMapConverter_Settings input:input target:target
	AlecTools_rememberSettings "MapConverter" s
	AlecMapConverter_execute s
)

-- run

fn AlecMapConverter_run showCaddy:true =
(
	AlecTools_closeCaddy()
	if showCaddy then AlecTools_runPython "mapConverterCaddy.py"
	else AlecMapConverter_execute (AlecMapConverter_lastSettings())
)
