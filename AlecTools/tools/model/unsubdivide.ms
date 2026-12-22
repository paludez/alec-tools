-- Unsubdivide: undoes TurboSmooth on the selected mesh. The engine (tools/model/Unsubdivide.cs, compiled in memory once per session)
-- finds the Catmull-Clark pattern, rebuilds the low-poly cage and fits it so that TurboSmooth on it gives back the mesh.
-- The caddy (tools/model/unsubdivideCaddy.py) shows the result on a temp copy while the original is hidden; OK puts the cage
-- (+ TurboSmooth) on the same node in one undo step, with the faces that close broken spots selected; Cancel deletes the copy
-- and shows the original untouched. "Show original" adds a see-through wire ghost of the original while the caddy is open.
-- "Keep maps" carries every map channel: each cage corner takes the map vertex of its old vertex in the child face, so seams stay.

-- the macro loads this file on every press: a caddy still open from the last press closes first
AlecTools_closeCaddy()

struct AlecUnsubdivide_Settings
(
	addTurboSmooth = true,   -- a TurboSmooth with Iterations = Levels on top of the cage
	keepMaps = true,         -- every map channel of the original carried to the cage corners
	showOriginal = false     -- the ghost of the original shown with the preview
)

-- one run: the node, the preview copy, the ghost of the original, the levels shown and how many the reading allows; the reading
-- (a closed mesh reads two ways: old vertices and face points swapped) in use, whether there is a second one, and the engine's pick;
-- the original's map channels (read the first time Keep maps needs them)
struct AlecUnsubdivide_Session (settings, node, preview, ghost, levels = 1, maxLevels = 0, swapped = false, canSwap = false, autoSwapped = false, maps)

-- one map channel of the original: its map vertices and, per corner (in the engine's corner order), its map vertex
struct AlecUnsubdivide_Map (channel, verts, corners)

global AlecUnsubdivide_active = undefined
global AlecUnsubdivide_engine   -- the compiled engine class, kept for the session

-- compiling

-- args as a .NET argument array for the parameters ps, the parameters after them with their defaults
fn AlecUnsubdivide_args ps args =
(
	local objs = dotNetObject "System.Object[]" ps.count
	for i = 1 to ps.count do objs.SetValue (if i <= args.count then args[i] else ps[i].DefaultValue) (i - 1)
	objs
)

-- calls the method mname of the .NET type typ (static: target undefined) with args; the parameters after them take their defaults
-- (MAXScript cannot leave out optional .NET parameters). The first method whose leading parameters take args
fn AlecUnsubdivide_invoke typ target mname args =
(
	local found = undefined
	for mi in typ.GetMethods() where found == undefined and mi.Name == mname do
	(
		local ps = mi.GetParameters()
		local fits = ps.count >= args.count
		for i = 1 to ps.count while fits do
			fits = if i <= args.count then ps[i].ParameterType.IsInstanceOfType args[i] else ps[i].IsOptional
		if fits do found = mi
	)
	found.Invoke target (AlecUnsubdivide_args (found.GetParameters()) args)
)

-- Unsubdivide.cs compiled with Max's own Roslyn (bin/assemblies) against the running .NET; gives the engine class
fn AlecUnsubdivide_compile =
(
	local asmDir = (getDir #maxRoot) + "bin\\assemblies\\"
	dotNet.loadAssembly (asmDir + "Microsoft.CodeAnalysis.dll")
	dotNet.loadAssembly (asmDir + "Microsoft.CodeAnalysis.CSharp.dll")
	local src = (dotNetClass "System.IO.File").ReadAllText (AlecTools_path "tools/model/Unsubdivide.cs")
	local tree = AlecUnsubdivide_invoke (dotNet.getType "Microsoft.CodeAnalysis.CSharp.CSharpSyntaxTree") undefined "ParseText" #(dotNetObject "System.String" src)
	local rtDir = (dotNetClass "System.Runtime.InteropServices.RuntimeEnvironment").GetRuntimeDirectory()
	local mrType = dotNet.getType "Microsoft.CodeAnalysis.MetadataReference"
	local refs = for f in #("System.Private.CoreLib.dll", "System.Runtime.dll", "System.Collections.dll") collect
		AlecUnsubdivide_invoke mrType undefined "CreateFromFile" #(dotNetObject "System.String" (rtDir + f))
	local ctor = ((dotNet.getType "Microsoft.CodeAnalysis.CSharp.CSharpCompilationOptions").GetConstructors())[1]
	local options = ctor.Invoke (AlecUnsubdivide_args (ctor.GetParameters()) #((dotNetClass "Microsoft.CodeAnalysis.OutputKind").DynamicallyLinkedLibrary))
	local trees = dotNet.ValueToDotNetObject #(tree) (dotNetClass "Microsoft.CodeAnalysis.SyntaxTree[]")
	local refArray = dotNet.ValueToDotNetObject refs (dotNetClass "Microsoft.CodeAnalysis.MetadataReference[]")
	local comp = AlecUnsubdivide_invoke (dotNet.getType "Microsoft.CodeAnalysis.CSharp.CSharpCompilation") undefined "Create" \
		#(dotNetObject "System.String" "AlecUnsubdivide", trees, refArray, options)
	local stream = dotNetObject "System.IO.MemoryStream"
	local result = AlecUnsubdivide_invoke (comp.GetType()) comp "Emit" #(stream)
	if not result.Success do
	(
		local errors = for d in result.Diagnostics collect d.ToString()
		throw ("Unsubdivide.cs does not compile: " + errors[1])
	)
	dotNetClass (((dotNetClass "System.Reflection.Assembly").Load (stream.ToArray())).GetType "AlecUnsubdivideEngine")
)

fn AlecUnsubdivide_getEngine =
(
	if AlecUnsubdivide_engine == undefined do AlecUnsubdivide_engine = AlecUnsubdivide_compile()
	AlecUnsubdivide_engine
)

-- mesh in and out

-- the evaluated mesh of node (its whole stack, through a poly copy) into the engine, in world space; gives the levels it allows
fn AlecUnsubdivide_load eng node =
(
	local c = copy node
	convertToPoly c
	local nv = polyop.getNumVerts c
	local nf = polyop.getNumFaces c
	local levels = 0
	if nv > 0 and nf > 0 do
	(
		local pts = polyop.getVerts c #{1..nv}
		local pos = #()
		pos[nv * 3] = 0.0
		for i = 1 to nv do (local p = pts[i]; pos[i * 3 - 2] = p.x; pos[i * 3 - 1] = p.y; pos[i * 3] = p.z)
		local sizes = #()
		local mats = #()
		local sgs = #()
		local corners = #()
		for f = 1 to nf do
		(
			local fv = polyop.getFaceVerts c f
			sizes[f] = fv.count
			join corners fv
			mats[f] = polyop.getFaceMatID c f
			sgs[f] = polyop.getFaceSmoothGroup c f
		)
		levels = eng.Load pos sizes corners mats sgs
	)
	delete c
	levels
)

-- the poly p's map channels that can be on: vertex alpha, illumination, then 0 (vertex color) up
fn AlecUnsubdivide_channels p = #(-2, -1) + (for i = 0 to (polyop.getNumMaps p) - 1 collect i)

-- the map channels of node's evaluated mesh (the same poly copy as AlecUnsubdivide_load, so the corners come in the same order)
fn AlecUnsubdivide_readMaps node =
(
	local c = copy node
	convertToPoly c
	local nf = polyop.getNumFaces c
	local maps = for ch in AlecUnsubdivide_channels c where polyop.getMapSupport c ch collect
	(
		local verts = for i = 1 to polyop.getNumMapVerts c ch collect polyop.getMapVert c ch i
		local corners = #()
		for f = 1 to nf do join corners (polyop.getMapFace c ch f)
		AlecUnsubdivide_Map channel:ch verts:verts corners:corners
	)
	delete c
	maps
)

-- the session's map channels, read once
fn AlecUnsubdivide_getMaps sess =
(
	if sess.maps == undefined do sess.maps = AlecUnsubdivide_readMaps sess.node
	sess.maps
)

-- the maps on the triangles of mesh m: per triangle corner the original map vertex of its source corner (eng.OutTriSrc); only the
-- map vertices used are kept
fn AlecUnsubdivide_setMaps m eng maps =
(
	local src = eng.OutTriSrc
	local nt = src.count / 3
	if maps.count > 0 do meshop.setNumMaps m ((amax (for mp in maps collect mp.channel)) + 1) keep:true
	for mp in maps do
	(
		local newOf = for i = 1 to mp.verts.count collect 0   -- old map vertex -> its index on the cage (0: not used yet)
		local used = #()
		local faces = for t = 1 to nt collect
		(
			local idx = for k = 1 to 3 collect
			(
				local old = mp.corners[src[t * 3 - 3 + k]]
				if newOf[old] == 0 do (append used old; newOf[old] = used.count)
				newOf[old]
			)
			[idx[1], idx[2], idx[3]]
		)
		meshop.setMapSupport m mp.channel true
		meshop.setNumMapVerts m mp.channel used.count
		for i = 1 to used.count do meshop.setMapVert m mp.channel i mp.verts[used[i]]
		for t = 1 to nt do meshop.setMapFace m mp.channel t faces[t]
	)
)

-- every map channel of the poly node switched off but those in maps
fn AlecUnsubdivide_clearMaps node maps =
(
	local kept = for mp in maps collect mp.channel
	for ch in AlecUnsubdivide_channels node \
		where findItem kept ch == 0 and polyop.getMapSupport node ch do polyop.setMapSupport node ch false
)

-- the engine's last result as a new Editable Poly node in world space: the fan triangles of each face with only its outline
-- visible, so the conversion makes each face one polygon again; material IDs, smoothing groups and the maps set on the triangles
fn AlecUnsubdivide_buildCage eng maps =
(
	local pos = eng.OutPos
	local tris = eng.OutTris
	local vis = eng.OutEdgeVis
	local sgs = eng.OutTriSg
	local verts = for i = 1 to pos.count by 3 collect [pos[i], pos[i + 1], pos[i + 2]]
	local faces = for i = 1 to tris.count by 3 collect [tris[i], tris[i + 1], tris[i + 2]]
	local m = mesh vertices:verts faces:faces materialIDs:(eng.OutTriMat)
	for t = 1 to faces.count do
	(
		for k = 1 to 3 do setEdgeVis m t k (vis[t * 3 - 3 + k] == 1)
		setFaceSmoothGroup m t sgs[t]
	)
	AlecUnsubdivide_setMaps m eng maps
	update m
	convertToPoly m
	AlecUnsubdivide_clearMaps m maps
	m
)

fn AlecUnsubdivide_addTurboSmooth node levels = addModifier node (TurboSmooth iterations:levels)

-- the maps the cage gets: the original's when Keep maps is on, else none
fn AlecUnsubdivide_cageMaps sess = if sess.settings.keepMaps then AlecUnsubdivide_getMaps sess else #()

-- preview

fn AlecUnsubdivide_removePreview sess =
(
	if isValidNode sess.preview do with undo off (delete sess.preview)
	sess.preview = undefined
)

-- fit for the session's levels and show it on a new temp copy (the material and wire color of the original)
fn AlecUnsubdivide_updatePreview sess =
(
	AlecUnsubdivide_removePreview sess
	local eng = AlecUnsubdivide_getEngine()
	eng.Solve sess.levels
	with undo off
	(
		sess.preview = AlecUnsubdivide_buildCage eng (AlecUnsubdivide_cageMaps sess)
		sess.preview.name = uniqueName (sess.node.name + "_unsubdivide")
		sess.preview.material = sess.node.material
		sess.preview.wirecolor = sess.node.wirecolor
		if sess.settings.addTurboSmooth do AlecUnsubdivide_addTurboSmooth sess.preview sess.levels
	)
	redrawViews()
)

fn AlecUnsubdivide_removeGhost sess =
(
	if isValidNode sess.ghost do with undo off (delete sess.ghost)
	sess.ghost = undefined
)

-- the ghost on or off as the settings say: a frozen, see-through, unrenderable mesh copy of the original with a wire material
fn AlecUnsubdivide_updateGhost sess =
(
	if not sess.settings.showOriginal then AlecUnsubdivide_removeGhost sess
	else if not (isValidNode sess.ghost) do with undo off
	(
		local g = snapshot sess.node
		g.name = uniqueName (sess.node.name + "_original")
		g.material = Standardmaterial name:"Unsubdivide original" wire:true diffuse:(color 160 160 160) selfIllumAmount:100
		g.wirecolor = color 160 160 160
		g.renderable = false
		g.xray = true
		g.showFrozenInGray = false
		g.isFrozen = true
		g.isHidden = false
		sess.ghost = g
	)
	redrawViews()
)

-- the original shown and selected again, the ghost gone
fn AlecUnsubdivide_restore sess =
(
	AlecUnsubdivide_removeGhost sess
	with undo off
	(
		if isValidNode sess.node do
		(
			sess.node.isHidden = false
			select sess.node
		)
	)
)

fn AlecUnsubdivide_end =
(
	if AlecUnsubdivide_active != undefined do
	(
		AlecUnsubdivide_removePreview AlecUnsubdivide_active
		AlecUnsubdivide_restore AlecUnsubdivide_active
		AlecUnsubdivide_active = undefined
		redrawViews()
	)
)

-- the preview goes; in one undo step the node's stack becomes the cage as Editable Poly (+ TurboSmooth): name, material,
-- layer, links and transform stay; the faces that close broken spots are selected
fn AlecUnsubdivide_accept =
(
	local sess = AlecUnsubdivide_active
	AlecUnsubdivide_removePreview sess
	AlecUnsubdivide_restore sess
	local node = sess.node
	undo "Model - Unsubdivide" on
	(
		local eng = AlecUnsubdivide_getEngine()
		local maps = AlecUnsubdivide_cageMaps sess
		local cage = AlecUnsubdivide_buildCage eng maps
		convertToPoly node
		polyop.deleteVerts node #{1..(polyop.getNumVerts node)}
		AlecUnsubdivide_clearMaps node #()
		polyop.attach node cage
		AlecUnsubdivide_clearMaps node maps
		polyop.setFaceSelection node ((eng.OutBroken) as bitArray)
		if sess.settings.addTurboSmooth do AlecUnsubdivide_addTurboSmooth node sess.levels
	)
	AlecUnsubdivide_active = undefined
	redrawViews()
)

-- what the caddy calls

-- new levels / settings / reading from the caddy: settings kept in memory; the preview rebuilt when Levels, Add TurboSmooth,
-- Keep maps or the reading changed, the ghost shown or removed
fn AlecUnsubdivide_change levels addTurboSmooth keepMaps showOriginal swapped =
(
	local s = AlecUnsubdivide_Settings addTurboSmooth:addTurboSmooth keepMaps:keepMaps showOriginal:showOriginal
	AlecTools_rememberSettings "Unsubdivide" s
	local sess = AlecUnsubdivide_active
	local rebuild = swapped != sess.swapped
	if rebuild do
	(
		local eng = AlecUnsubdivide_getEngine()
		sess.maxLevels = eng.UseReading swapped
		sess.swapped = eng.Swapped
	)
	levels = amax 1 (amin sess.maxLevels levels)
	rebuild = rebuild or levels != sess.levels or addTurboSmooth != sess.settings.addTurboSmooth or keepMaps != sess.settings.keepMaps
	sess.settings = s
	sess.levels = levels
	if rebuild do AlecUnsubdivide_updatePreview sess
	AlecUnsubdivide_updateGhost sess
)

-- the readout under the rows: faces before and after, the largest distance of the result from the original, broken spots
fn AlecUnsubdivide_readout =
(
	local eng = AlecUnsubdivide_getEngine()
	#(eng.SourceFaces, eng.CoarseFaces, eng.Deviation, (eng.OutBroken).count)
)

-- run

-- one mesh object selected: its pattern is read and the caddy opens on the 1-level result; else a hint and no caddy
fn AlecUnsubdivide_open =
(
	AlecTools_closeCaddy()
	local opened = false
	if AlecTools_hasSelection() do
	(
		local node = selection[1]
		if selection.count > 1 or superClassOf node != GeometryClass or not (canConvertTo node Editable_Poly) then
			AlecTools_hint "Select one mesh object"
		else
		(
			local eng = AlecUnsubdivide_getEngine()
			local maxLevels = AlecUnsubdivide_load eng node
			if maxLevels == 0 then AlecTools_hint "No subdivision pattern found"
			else
			(
				AlecUnsubdivide_active = AlecUnsubdivide_Session node:node maxLevels:maxLevels \
					swapped:eng.Swapped canSwap:eng.CanSwap autoSwapped:eng.Swapped \
					settings:(AlecTools_recallSettings "Unsubdivide" (AlecUnsubdivide_Settings()))
				with undo off (node.isHidden = true)
				AlecUnsubdivide_updatePreview AlecUnsubdivide_active
				AlecUnsubdivide_updateGhost AlecUnsubdivide_active
				AlecTools_runPython "model/unsubdivideCaddy.py"
				opened = true
			)
		)
	)
	opened
)

-- the caddy, then the viewport clicks until it closes
fn AlecUnsubdivide_run = if AlecUnsubdivide_open() do AlecTools_clickLoop()
