-- Create: the logic behind the Material Create (tools/material/materialCreatePopup.py). In the Slate Material Editor the node is made at the mouse: the
-- editor's own context menu makes a placeholder there (tools/material/smeCursor.py) and the node is made at its position; when that is not
-- possible it is put next to the selected nodes. A new node takes what is selected when it fits and goes next to it instead (see
-- AlecCreate_compose): selected maps become the inputs of a CompTex, Mix, Falloff, NormalMap, Triplanar, Color Correction or Color2Bump,
-- and fill a map Multi/Sub; selected materials fill a Multi/Sub; a NormalMap or a bitmap goes into the selected material's empty slot. A
-- material node has its unused slots hidden. Swap order turns round the inputs of the selected CompTex or Mix. In a viewport a material is assigned to the selected objects.
-- Presets are named VRayMtls, made once and reused by name. Everything here is for V-Ray GPU.
-- Alt+click over a viewport also shows the material in Slate (AlecCreate_showInSlate).

-- the class called className in classes (material.classes, textureMap.classes), undefined when it is not installed. Names ignore case: a
-- class name as text keeps the spelling Max met first
fn AlecCreate_class classes className =
(
	local found = for c in classes where stricmp (c as string) className == 0 collect c
	if found.count == 0 then undefined else found[1]
)

fn AlecCreate_classes kind = if kind == "material" then material.classes else textureMap.classes

fn AlecCreate_installed kind className = AlecCreate_class (AlecCreate_classes kind) className != undefined

fn AlecCreate_make kind className =
(
	local cls = AlecCreate_class (AlecCreate_classes kind) className
	if cls == undefined then undefined else cls()
)

-- a new Multi/Sub made for the Slate view starts with empty slots, not with the default sub-materials
fn AlecCreate_emptySlots item className =
(
	if className == "Multimaterial" do for i = 1 to item.numsubs do item.materialList[i] = undefined
)

fn AlecCreate_activeView = sme.GetView sme.activeView

-- a node's position in the view, read in two steps: n.position.x stops with "Unknown property: pos" on a node
fn AlecCreate_nodeX n = (local p = n.position; p.x)

fn AlecCreate_nodeY n = (local p = n.position; p.y)

-- where a new node goes: right of the given nodes, else right of every node in the view, else at the origin; at the top of them
fn AlecCreate_nodePosition view nodes =
(
	local near = if nodes.count > 0 then nodes else for i = 1 to view.GetNumNodes() collect view.GetNode i
	if near.count == 0 then [0, 0]
	else [(amax (for n in near collect AlecCreate_nodeX n)) + 250, amin (for n in near collect AlecCreate_nodeY n)]
)

-- how a new node opens: with its unused slots hidden when it is a material, but not a Multi/Sub (its slots are what it is made to be filled
-- through)
fn AlecCreate_collapse node item =
(
	if superClassOf item == material and classOf item != Multimaterial do node.hideUnusedNodeSlots = true
)

-- makes the node, selected
fn AlecCreate_placeNode view item pos =
(
	AlecCreate_collapse (view.CreateNode item pos) item
	view.SetSelectedNodes #(item)
)

fn AlecCreate_addNode view item nodes = AlecCreate_placeNode view item (AlecCreate_nodePosition view nodes)

-- the selected nodes that take a material: geometry (not a camera or light target) and renderable shapes; a group head is skipped, its
-- members are selected with it
fn AlecCreate_assignTargets =
	for o in selection where not (isGroupHead o) and AlecTools_isMeasurable o and (superClassOf o != shape or o.render_renderable) collect o

-- gives item
fn AlecCreate_assign item =
(
	local targets = AlecCreate_assignTargets()
	if targets.count == 0 then AlecTools_say "Material - Create" "select objects first" error:true
	else
	(
		undo "Material - Create" on for o in targets do o.material = item
		completeRedraw()
		AlecTools_say "Material - Create" (classOf item as string + " assigned")
	)
	item
)

-- left before right, the upper one first when they are level (the Slate view moves the inputs of a node it connects, so they can be)
fn AlecCreate_byPosition a b =
(
	local ax = AlecCreate_nodeX a
	local bx = AlecCreate_nodeX b
	local topA = AlecCreate_nodeY a
	local topB = AlecCreate_nodeY b
	if ax != bx then (if ax < bx then -1 else 1)
	else if topA != topB then (if topA < topB then -1 else 1)
	else 0
)

-- upper before lower, the left one first when they are level: the order of several materials in a Multi/Sub
fn AlecCreate_byTop a b =
(
	local ax = AlecCreate_nodeX a
	local bx = AlecCreate_nodeX b
	local topA = AlecCreate_nodeY a
	local topB = AlecCreate_nodeY b
	if topA != topB then (if topA < topB then -1 else 1)
	else if ax != bx then (if ax < bx then -1 else 1)
	else 0
)

fn AlecCreate_leftToRight nodes =
(
	qsort nodes AlecCreate_byPosition
	nodes
)

fn AlecCreate_topToBottom nodes =
(
	qsort nodes AlecCreate_byTop
	nodes
)

-- the selected maps of the view, left one first
fn AlecCreate_selectedMaps view =
	AlecCreate_leftToRight (for n in view.GetSelectedNodes() where superClassOf n.reference == textureMap collect n)

-- the selected materials of the view that are not Multi/Sub, top one first
fn AlecCreate_selectedMaterials view =
	AlecCreate_topToBottom (for n in view.GetSelectedNodes() where superClassOf n.reference == material and classOf n.reference != Multimaterial collect n)

-- the selected Multi/Sub materials of the view, top one first
fn AlecCreate_selectedMultis view =
	AlecCreate_topToBottom (for n in view.GetSelectedNodes() where classOf n.reference == Multimaterial collect n)

-- the input slots of a map class in the order the selected maps fill them, undefined when count maps do not fit them
fn AlecCreate_inputs className count =
(
	local slots = case className of
	(
		"VRayCompTex": #(#sourceA, #sourceB)
		"Mix": #(#map1, #map2)
		"falloff": #(#map1, #map2)
		"VRayNormalMap": #(#normal_map)
		"VRayTriplanarTex": #(#texture)
		"Color_Correction": #(#map)
		"VRayColor2Bump": #(#map)
		default: #()
	)
	if count >= 1 and count <= slots.count then slots else undefined
)

-- the two input slots of a map class whose inputs can be swapped (CompTex, Mix), undefined for any other class
fn AlecCreate_slots className = if findItem #("VRayCompTex", "Mix") className > 0 then AlecCreate_inputs className 2 else undefined

-- the two input slots of a map in the scene, undefined when it does not mix two maps
fn AlecCreate_slotsOf item = AlecCreate_slots (classOf item as string)

-- the selected maps of the active Slate view whose two inputs can be swapped
fn AlecCreate_swappable =
	for n in (AlecCreate_activeView()).GetSelectedNodes() where AlecCreate_slotsOf n.reference != undefined collect n.reference

fn AlecCreate_canSwap = (AlecCreate_swappable()).count > 0

-- Swap order button: each selected CompTex or Mix takes its inputs the other way round, as one undo step
fn AlecCreate_swapInputs =
(
	local items = AlecCreate_swappable()
	undo "Material - Create: Swap Inputs" on for item in items do
	(
		local slots = AlecCreate_slotsOf item
		local held = getProperty item slots[1]
		setProperty item slots[1] (getProperty item slots[2])
		setProperty item slots[2] held
	)
	AlecTools_say "Material - Create" "inputs swapped"
)

-- the selected nodes that become the inputs of a map of this class, in slot order (left one first); empty when they do not fit
fn AlecCreate_inputNodes view className =
(
	local maps = AlecCreate_selectedMaps view
	if AlecCreate_inputs className maps.count == undefined then #() else maps
)

fn AlecCreate_wire item className nodes =
(
	local slots = AlecCreate_inputs className nodes.count
	for i = 1 to nodes.count do setProperty item slots[i] (AlecTools_mapOutput nodes[i].reference)
)

-- the slot of a material that a new map of this class goes into, undefined when there is none
fn AlecCreate_materialSlot mtl className =
(
	case ((classOf mtl as string) + ":" + className) of
	(
		"VRayMtl:VRayNormalMap": #texmap_bump
		"OpenPBR_Material:VRayNormalMap": #geometry_normal_map
		"VRayMtl:VRayBitmap": #texmap_diffuse
		"OpenPBR_Material:VRayBitmap": #base_color_map
		default: undefined
	)
)

-- the material a new map of this class goes into: the only selected one, when its slot is empty (what is there is never replaced)
fn AlecCreate_linkTarget view className =
(
	local mats = AlecCreate_selectedMaterials view
	local slot = if mats.count == 1 then AlecCreate_materialSlot mats[1].reference className else undefined
	if slot != undefined and getProperty mats[1].reference slot == undefined then mats[1].reference else undefined
)

-- a VRayMtl's bump slot scales what is in it (30 by default), a normal map is to come through whole
fn AlecCreate_link target item className =
(
	if target != undefined do
	(
		local slot = AlecCreate_materialSlot target className
		setProperty target slot (AlecTools_mapOutput item)
		if slot == #texmap_bump do target.texmap_bump_multiplier = 100
	)
)

-- the selected maps that go into a map Multi/Sub, top one first
fn AlecCreate_plainMaps view =
	AlecCreate_topToBottom (for n in AlecCreate_selectedMaps view where classOf n.reference != VRayMultiSubTex collect n)

-- the selected map Multi/Subs of the view
fn AlecCreate_selectedMultiTexs view =
	for n in AlecCreate_selectedMaps view where classOf n.reference == VRayMultiSubTex collect n

-- puts the maps it does not hold yet into the first free slots of a map Multi/Sub, adding slots when none is free
fn AlecCreate_fillMultiTex multi maps =
(
	local held = for i = 1 to multi.texmap_num collect AlecTools_mapSource multi.texmap[i]
	for m in maps where findItem held m == 0 do
	(
		local slot = findItem held undefined
		if slot == 0 do
		(
			append held undefined
			slot = held.count
			multi.texmap_num = slot
		)
		held[slot] = m
		multi.texmap[slot] = AlecTools_mapOutput m
	)
)

-- the selected maps go into a map Multi/Sub: the selected one when there is one, else the new item, which has a slot for each of them and
-- goes in front of them
fn AlecCreate_composeMultiTex view item =
(
	local nodes = AlecCreate_plainMaps view
	local maps = for n in nodes collect n.reference
	local multis = AlecCreate_selectedMultiTexs view
	if multis.count > 0 then
	(
		AlecCreate_fillMultiTex multis[1].reference maps
		view.SetSelectedNodes #(multis[1].reference)
	)
	else
	(
		local pos = AlecCreate_nodePosition view nodes
		item.texmap_num = maps.count
		AlecCreate_fillMultiTex item maps
		AlecCreate_placeNode view item pos
	)
)

-- the references of the nodes of the active Slate view
fn AlecCreate_nodeRefs =
(
	local view = AlecCreate_activeView()
	for i = 1 to view.GetNumNodes() collect (view.GetNode i).reference
)

-- "map", "2 maps", "3 mtls": how many selected nodes a new node takes
fn AlecCreate_countText count word = if count == 1 then word else (count as string) + " " + word + "s"

-- what a new node of this class does with what is selected in the active Slate view: #(what it takes ("2 maps", "" for nothing), the
-- class of the material it goes into ("" for none), the full sentence for the tip, "" for nothing). With nothing to take it goes at the
-- mouse, else next to what it takes. The popup writes the first two into the button text
fn AlecCreate_compose className =
(
	local view = AlecCreate_activeView()
	local inputs = (AlecCreate_inputNodes view className).count
	local target = AlecCreate_linkTarget view className
	local into = if target == undefined then "" else classOf target as string
	local takes = if inputs > 0 then AlecCreate_countText inputs "map" else ""
	local mats = (AlecCreate_selectedMaterials view).count
	local maps = (AlecCreate_plainMaps view).count
	case of
	(
		(className == "Multimaterial"): if mats > 0 then #(AlecCreate_countText mats "mtl", "", "Takes the selected materials") else #("", "", "")
		(className == "VRayMultiSubTex"): if maps > 0 then #(AlecCreate_countText maps "map", "", "Takes the selected maps") else #("", "", "")
		(inputs > 0 and target != undefined): #(takes, into, "Takes the selected map and goes into the selected material")
		(inputs > 0): #(takes, "", "Takes the selected maps as its inputs")
		(target != undefined): #("", into, "Goes into the selected material")
		default: #("", "", "")
	)
)

fn AlecCreate_composes className = (AlecCreate_compose className)[3] != ""

-- a Multi/Sub slot is free when it is empty or still holds the default material that a new Multi/Sub is made with: named Material #n and of
-- the class Max makes there (a material of the user's can be named Material #n too)
fn AlecCreate_slotIsFree multi slot =
(
	local held = multi.materialList[slot]
	held == undefined or (matchPattern held.name pattern:"Material #*" and classOf held == classOf (Multimaterial()).materialList[1])
)

-- puts the materials (references) it does not hold yet into the first free slots of a Multi/Sub in the view, adding a slot when none is
-- free; the default material a slot held is taken out of the view too
fn AlecCreate_fillMulti view multi materials =
(
	local held = for i = 1 to multi.numsubs collect multi.materialList[i]
	for m in materials where findItem held m == 0 do
	(
		local slot = 1
		while slot <= multi.numsubs and not (AlecCreate_slotIsFree multi slot) do slot += 1
		if slot > multi.numsubs do multi.numsubs = slot
		local replaced = multi.materialList[slot]
		multi.materialList[slot] = m
		if replaced != undefined and view.GetNodeByRef replaced != undefined do
		(
			view.SetSelectedNodes #(replaced)
			view.DeleteSelection()
		)
	)
)

-- the selected materials go into a Multi/Sub: the selected one when there is one, else the new item, which has a slot for each of
-- them and goes in front of them
fn AlecCreate_composeMulti view item =
(
	local materials = for n in AlecCreate_selectedMaterials view collect n.reference
	local multis = AlecCreate_selectedMultis view
	if multis.count > 0 then
	(
		AlecCreate_fillMulti view multis[1].reference materials
		view.SetSelectedNodes #(multis[1].reference)
	)
	else
	(
		item.numsubs = materials.count
		for i = 1 to materials.count do item.materialList[i] = materials[i]
		AlecCreate_addNode view item (AlecCreate_selectedMaterials view)
	)
)

-- the editor's own menu (tools/material/smeCursor.py) made a placeholder node at the mouse, the only new node since before (AlecCreate_nodeRefs):
-- it is taken out (neither is in the undo list: the caller makes it with undo off) and the item is placed at its position, selected, as one
-- undo step. True when there was a placeholder
fn AlecCreate_takePlaceholder before =
(
	local view = AlecCreate_activeView()
	local fresh = for r in AlecCreate_nodeRefs() where findItem before r == 0 collect r
	if fresh.count == 0 then undefined
	else
	(
		local node = view.GetNodeByRef fresh[1]
		local spot = node.position
		undo off
		(
			view.SetSelectedNodes fresh
			view.DeleteSelection()
		)
		spot
	)
)

fn AlecCreate_replacePlaceholder before kind className =
(
	local view = AlecCreate_activeView()
	local spot = AlecCreate_takePlaceholder before
	if spot == undefined then false
	else
	(
		local item = AlecCreate_make kind className
		if item == undefined then AlecTools_say "Material - Create" (className + " is not installed") error:true
		else
		(
			AlecCreate_emptySlots item className
			undo "Material - Create" on AlecCreate_placeNode view item spot
			AlecTools_say "Material - Create" (className + " made")
		)
		true
	)
)

-- where a new node goes that only feeds a material: left of it
fn AlecCreate_leftOf view target =
(
	local n = view.GetNodeByRef target
	[(AlecCreate_nodeX n) - 250, AlecCreate_nodeY n]
)

-- the node goes next to the selected nodes and takes what the class combines (see AlecCreate_compose): the maps as its inputs, the
-- materials or maps in a Multi/Sub; then it goes into the selected material
fn AlecCreate_addToSme item className =
(
	local view = AlecCreate_activeView()
	if className == "Multimaterial" and AlecCreate_composes className then AlecCreate_composeMulti view item
	else if className == "VRayMultiSubTex" and AlecCreate_composes className then AlecCreate_composeMultiTex view item
	else
	(
		local inputs = AlecCreate_inputNodes view className
		local target = AlecCreate_linkTarget view className
		local pos = if inputs.count > 0 then AlecCreate_nodePosition view inputs
			else if target != undefined then AlecCreate_leftOf view target
			else AlecCreate_nodePosition view (view.GetSelectedNodes())
		AlecCreate_emptySlots item className
		AlecCreate_wire item className inputs
		AlecCreate_placeNode view item pos
		AlecCreate_link target item className
	)
)

-- what a texture file holds, from the words of its name; the first match of this order counts, base color last because "color" is a
-- common word. undefined when no word says: it stays out of the material
fn AlecCreate_textureRole file =
(
	local words = filterString (toLower (getFilenameFile file)) "_-. "
	local roles = #(#("rough", #("roughness", "rough", "rgh")), #("gloss", #("glossiness", "gloss")), #("metal", #("metalness", "metallic", "metal")),
		#("normal", #("normal", "normalgl", "normaldx", "nrm", "nor", "norm")), #("bump", #("bump")), #("opacity", #("opacity", "alpha")),
		#("emission", #("emission", "emissive", "emit")), #("base", #("basecolor", "albedo", "diffuse", "diff", "color", "col")))
	local found = for r in roles where (for k in r[2] where findItem words k > 0 collect k).count > 0 collect r[1]
	if found.count == 0 then undefined else found[1]
)

-- the slot of a VRayMtl that a texture of this role goes into, undefined when it has none
fn AlecCreate_textureSlot role =
(
	case (role as string) of
	(
		"base": #texmap_diffuse
		"rough": #texmap_reflectionGlossiness
		"gloss": #texmap_reflectionGlossiness
		"metal": #texmap_metalness
		"normal": #texmap_bump
		"bump": #texmap_bump
		"opacity": #texmap_opacity
		"emission": #texmap_self_illumination
		default: undefined
	)
)

-- the VRayBitmap of a texture file. What does not hold a color is read as linear data
fn AlecCreate_loadBitmap file role =
(
	local item = VRayBitmap HDRIMapName:file name:(filenameFromPath file)
	if role != undefined and role != "base" and role != "emission" do item.color_space = 0
	item
)

-- the map goes into the slot, a normal map through a VRayNormalMap, and the material is set up to use it (black reflection shows no
-- roughness or metalness; a color already there is kept). Gives the map or normal node that went in
fn AlecCreate_wireTexture item role slot map =
(
	local input = map
	if role == "normal" do input = VRayNormalMap normal_map:map
	setProperty item slot input
	case role of
	(
		"rough": item.brdf_useRoughness = true
		"metal": item.reflection_metalness = 1.0
		"normal": item.texmap_bump_multiplier = 100
		default: ()
	)
	if findItem #("rough", "gloss", "metal") role > 0 and item.Reflection == black do item.Reflection = white
	input
)

-- texture files go into the VRayMtl, each to the slot its name says when that slot is empty (what is there is never replaced). Gives
-- #(material, the maps of the files that went nowhere, the maps of all the files, what went into the slots: maps or normal nodes)
fn AlecCreate_fillFromFiles item files =
(
	local loose = #()
	local maps = #()
	local fed = #()
	for file in files do
	(
		local role = AlecCreate_textureRole file
		local slot = if role == undefined then undefined else AlecCreate_textureSlot role
		local map = AlecCreate_loadBitmap file role
		append maps map
		if slot != undefined and getProperty item slot == undefined then append fed (AlecCreate_wireTexture item role slot map)
		else append loose map
	)
	#(item, loose, maps, fed)
)

fn AlecCreate_materialFromFiles files = AlecCreate_fillFromFiles (VRayMtl Reflection:white) files

-- the material that texture files go into instead of a new one: the only one selected in the active Slate view, when it is a VRayMtl
fn AlecCreate_filesTarget =
(
	local mats = AlecCreate_selectedMaterials (AlecCreate_activeView())
	if mats.count == 1 and classOf mats[1].reference == VRayMtl then mats[1].reference else undefined
)

fn AlecCreate_collapseMaps view maps =
	for m in maps do AlecCreate_collapse (view.GetNodeByRef m) m

-- the files go into the selected material: their maps get nodes left of it, the ones that went nowhere under them
fn AlecCreate_fillSelected view target files =
(
	local made
	undo "Material - Create: Fill Material" on
	(
		made = AlecCreate_fillFromFiles target files
		local pos = AlecCreate_leftOf view target
		local stack = made[4] + made[2]
		for i = 1 to stack.count do view.CreateNode stack[i] (pos + [0, 200 * (i - 1)])
		AlecCreate_collapseMaps view made[3]
		view.SetSelectedNodes #(target)
	)
	made
)

-- a new material over the Slate view goes at spot (next to the selection when undefined), the files that went nowhere as loose nodes under it
fn AlecCreate_placeFromFiles view files spot =
(
	local made = AlecCreate_materialFromFiles files
	local pos = if spot == undefined then AlecCreate_nodePosition view (view.GetSelectedNodes()) else spot
	undo "Material - Create" on
	(
		for i = 1 to made[2].count do view.CreateNode made[2][i] (pos + [0, 200 * i])
		AlecCreate_placeNode view made[1] pos
		AlecCreate_collapseMaps view made[3]
	)
	made
)

-- VRayMtl from Files: over the Slate view it fills the selected VRayMtl, else makes a new one; over a viewport the new one goes to the
-- selected objects
fn AlecCreate_fromFiles files inSme spot =
(
	local made
	if inSme then
	(
		local view = AlecCreate_activeView()
		local target = AlecCreate_filesTarget()
		made = if target != undefined then AlecCreate_fillSelected view target files else AlecCreate_placeFromFiles view files spot
	)
	else
	(
		made = AlecCreate_materialFromFiles files
		AlecCreate_assign made[1]
	)
	if made[2].count > 0 then
		AlecTools_say "Material - Create" ("not connected: " + (made[2].count as string) + " of " + (files.count as string) + " files, no free slot or the name did not say where (see the Listener)") error:true
	else AlecTools_say "Material - Create" ((files.count as string) + " files connected")
	for m in made[2] do format "Material - Create: not connected: %\n" m.name
	made[1]
)

-- VRayBitmap button: a node per file, all selected, as one undo step. The first goes at spot, or when it is undefined next to the selection
-- and into the selected material's empty slot (see AlecCreate_addToSme); the others go under it
fn AlecCreate_addBitmaps files spot =
(
	local view = AlecCreate_activeView()
	local items = for file in files collect AlecCreate_loadBitmap file (AlecCreate_textureRole file)
	undo "Material - Create" on
	(
		if spot == undefined then AlecCreate_addToSme items[1] "VRayBitmap" else AlecCreate_placeNode view items[1] spot
		local first = view.GetNodeByRef items[1]
		local pos = first.position
		for i = 2 to items.count do view.CreateNode items[i] (pos + [0, 200 * (i - 1)])
		view.SetSelectedNodes items
	)
	AlecTools_say "Material - Create" ((items.count as string) + " bitmaps made")
)

-- Add button without the editor's menu: kind is "material" or "map", className a class name; inSme is whether the mouse was over the
-- Slate view when the popup opened (then it is a node next to the selection), else a material goes to the selected objects. Gives the item
fn AlecCreate_add kind className inSme =
(
	local item = AlecCreate_make kind className
	if item == undefined then AlecTools_say "Material - Create" (className + " is not installed") error:true
	else if inSme then
	(
		undo "Material - Create" on AlecCreate_addToSme item className
		AlecTools_say "Material - Create" (className + " made")
	)
	else if kind == "material" do AlecCreate_assign item
	item
)

-- the presets: #(name, #(property, value, ...)) for a VRayMtl. Colors are in the rendering space (0.8 = 204, docs/verified/materials.md)
fn AlecCreate_presets =
(
	local w8 = color 204 204 204
	#(
		#("White matte", #(#Diffuse, w8, #Reflection, black)),
		#("White shiny", #(#Diffuse, w8, #Reflection, white, #reflection_glossiness, 1.0)),
		#("White rough", #(#Diffuse, w8, #Reflection, white, #reflection_glossiness, 0.7)),
		#("Metal shiny", #(#Diffuse, w8, #reflection_metalness, 1.0, #Reflection, white, #reflection_glossiness, 1.0)),
		#("Metal rough", #(#Diffuse, w8, #reflection_metalness, 1.0, #Reflection, white, #reflection_glossiness, 0.7)),
		#("Glass shiny", #(#Diffuse, black, #Reflection, white, #Refraction, white, #refraction_ior, 1.5, #reflection_glossiness, 1.0, #refraction_glossiness, 1.0)),
		#("Glass frosted", #(#Diffuse, black, #Reflection, white, #Refraction, white, #refraction_ior, 1.5, #reflection_glossiness, 1.0, #refraction_glossiness, 0.7))
	)
)

-- the materials of every Slate view (none while Slate was not opened since the scene was loaded)
fn AlecCreate_viewMaterials =
(
	local found = #()
	for i = 1 to sme.GetNumViews() do
	(
		local view = sme.GetView i
		for j = 1 to view.GetNumNodes() where superClassOf (view.GetNode j).reference == material do appendIfUnique found (view.GetNode j).reference
	)
	found
)

-- the material named exactly so, in the scene or in a Slate view; undefined when there is none
fn AlecCreate_findMaterial name =
(
	local found = for m in (for s in sceneMaterials collect s) + AlecCreate_viewMaterials() where m.name == name collect m
	if found.count == 0 then undefined else found[1]
)

-- name, or name + " 2", " 3", ... when a material of that name is already there
fn AlecCreate_freeName name =
(
	local n = 1
	local free = name
	while AlecCreate_findMaterial free != undefined do free = name + " " + ((n += 1) as string)
	free
)

-- the preset's material: the one of that name already there, else a new VRayMtl with the preset's values; fresh: always a new one, under a
-- free name (Ctrl+click)
fn AlecCreate_preset name fresh:false =
(
	local found = if fresh then undefined else AlecCreate_findMaterial name
	if found != undefined then found
	else
	(
		local values = (for p in AlecCreate_presets() where p[1] == name collect p[2])[1]
		local item = VRayMtl name:(AlecCreate_freeName name)
		for i = 1 to values.count by 2 do setProperty item values[i] values[i + 1]
		item
	)
)


-- a preset already in the active Slate view is selected there instead of getting a second node; true when it was
fn AlecCreate_selectPreset name =
(
	local view = AlecCreate_activeView()
	local found = AlecCreate_findMaterial name
	local there = found != undefined and view.GetNodeByRef found != undefined
	if there do view.SetSelectedNodes #(found)
	there
)

-- the preset's node goes at spot, or next to the selection when it is undefined, as one undo step; fresh: a new copy
fn AlecCreate_presetToSme name spot fresh:false =
(
	local view = AlecCreate_activeView()
	local pos = if spot == undefined then AlecCreate_nodePosition view (view.GetSelectedNodes()) else spot
	local item = AlecCreate_preset name fresh:fresh
	undo "Material - Create" on AlecCreate_placeNode view item pos
	AlecTools_say "Material - Create" (item.name)
)

-- the Slate view Alt+click shows item in: the active view when it has the item, else another view that has it, else the view "Alec Tools"
-- (made once, found by name after) with a new node for it; its index
fn AlecCreate_slateView item =
(
	local found = for i = 1 to sme.GetNumViews() where (sme.GetView i).GetNodeByRef item != undefined collect i
	if findItem found sme.activeView > 0 then sme.activeView
	else if found.count > 0 then found[1]
	else
	(
		local index = sme.GetViewByName "Alec Tools"
		if index == 0 do index = sme.CreateView "Alec Tools"
		local view = sme.GetView index
		AlecCreate_placeNode view item (AlecCreate_nodePosition view #())
		index
	)
)

-- Alt+click over a viewport: Slate opens (or comes to the front) on the view that shows item, its node selected and zoomed to
fn AlecCreate_showInSlate item =
(
	sme.Open()
	local index = AlecCreate_slateView item
	sme.activeView = index
	local view = sme.GetView index
	view.SetSelectedNodes #(item)
	view.ZoomExtents type:#selected
)

-- the popup's columns: #(title, #(#(button text, what it does, class name), ...)). What it does: "preset", "material", "files" (VRayMtl from
-- texture files), "map", "bitmaps" (a VRayBitmap per file), "swap". Over a viewport only the first two columns are shown
fn AlecCreate_columns =
(
	#(
		#("Presets", for p in AlecCreate_presets() collect #(p[1], "preset", "VRayMtl")),
		#("Materials", #(#("VRayMtl", "material", "VRayMtl"), #("VRayMtl from Files", "files", "VRayMtl"),
			#("OpenPBR", "material", "OpenPBR_Material"), #("Multi/Sub", "material", "Multimaterial"))),
		#("Maps", #(#("VRayBitmap", "bitmaps", "VRayBitmap"), #("VRayColor", "map", "VRayColor"), #("VRayNoiseTex", "map", "VRayNoiseTex"),
			#("Noise", "map", "Noise"), #("Gradient Ramp", "map", "Gradient_Ramp"), #("Triplanar", "map", "VRayTriplanarTex"),
			#("Multi/Sub map", "map", "VRayMultiSubTex"))),
		#("Combine & utility", #(#("CompTex", "map", "VRayCompTex"), #("Mix", "map", "Mix"), #("Falloff", "map", "falloff"),
			#("Color Correction", "map", "Color_Correction"), #("NormalMap", "map", "VRayNormalMap"), #("Color2Bump", "map", "VRayColor2Bump"),
			#("Dirt", "map", "VRayDirt"), #("EdgesTex", "map", "VRayEdgesTex"), #("Swap order", "swap", "")))
	)
)

-- "material" or "map": which class list a button's class is in
fn AlecCreate_kindOf what = if findItem #("preset", "material", "files") what > 0 then "material" else "map"
