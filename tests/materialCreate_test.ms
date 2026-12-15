-- Material Create: presets (values, reuse), viewport assign targets, every class of the popup installed; Slate labels, wiring, swap; Alt+click to Slate.
fileIn (AlecTools_path "tools/material/materialCreate.ms")

global MCT_matches = fn matches item values = (for i = 1 to values.count by 2 where getProperty item values[i] != values[i + 1] collect values[i]).count == 0

(
	for p in AlecCreate_presets() do
	(
		local m = AlecCreate_preset p[1]
		T_check ("preset " + p[1] + " is a VRayMtl named so with its values") (classOf m == VRayMtl and m.name == p[1] and MCT_matches m p[2])
	)

	local b1 = Box()
	b1.material = AlecCreate_preset "Metal shiny"
	T_check "preset in the scene is reused" (AlecCreate_preset "Metal shiny" == b1.material)
	T_check "reused preset found by name" (AlecCreate_findMaterial "Metal shiny" == b1.material)
	b1.material.name = "Metal shiny 2"
	T_check "renamed preset: a new one is made" (AlecCreate_preset "Metal shiny" != b1.material)
	local bc = Box pos:[0, 0, 100] material:(AlecCreate_preset "Metal shiny")
	local copy = AlecCreate_preset "Metal shiny" fresh:true
	T_check "fresh preset is a new one" (copy != bc.material and MCT_matches copy (AlecCreate_presets())[4][2])
	T_check "fresh preset gets a free name" (copy.name == "Metal shiny 3")
	delete bc
	T_check "unknown name finds nothing" (AlecCreate_findMaterial "No such material xyz" == undefined)

	local b2 = Box pos:[100, 0, 0]
	local b3 = Box pos:[200, 0, 0]
	local head = group #(b2, b3)
	local shown = Circle radius:10 pos:[0, 100, 0]
	shown.render_renderable = true
	local hidden = Circle radius:10 pos:[0, 200, 0]
	local cam = Targetcamera pos:[0, -300, 0] target:(Targetobject pos:[0, 0, 0])
	local light = Omnilight pos:[0, 0, 300]
	select #(b1, head, b2, b3, shown, hidden, cam, cam.target, light)
	local targets = AlecCreate_assignTargets()
	T_check "assign targets: boxes, group members, renderable shape" (targets.count == 4 and findItem targets b1 > 0 and findItem targets b2 > 0 and findItem targets b3 > 0 and findItem targets shown > 0)
	T_check "assign targets: head, plain shape, camera, target, light skipped" (findItem targets head == 0 and findItem targets hidden == 0 and findItem targets cam.target == 0 and findItem targets light == 0)

	AlecCreate_assign (AlecCreate_preset "Glass shiny")
	T_check "preset assigned to the targets" (b2.material != undefined and b2.material.name == "Glass shiny" and b1.material == b2.material and shown.material == b2.material)
	T_check "group head gets no material" (head.material == undefined and hidden.material == undefined)
	AlecCreate_assign (AlecCreate_preset "Glass shiny")
	T_check "second assign reuses the same material" (b3.material == b2.material and (for m in sceneMaterials where m.name == "Glass shiny" collect m).count == 1)

	clearSelection()
	T_check "no selection: no targets" ((AlecCreate_assignTargets()).count == 0)

	local missing = #()
	for column in AlecCreate_columns() do for e in column[2] where e[2] != "swap" and not (AlecCreate_installed (AlecCreate_kindOf e[2]) e[3]) do append missing e[3]
	T_check ("every class of the popup installed " + (missing as string)) (missing.count == 0)
	T_check "four columns, presets first" ((AlecCreate_columns()).count == 4 and (AlecCreate_columns())[1][2].count == 7)
	T_check "falloff found whatever the case" (AlecCreate_installed "map" "Falloff")

	delete objects
)

-- phase 2: what the buttons take in Slate, and the wiring of the new map classes
(
	if not sme.isOpen() do sme.Open()
	local index = sme.CreateView "MCT_test"
	sme.activeView = index
	local view = sme.GetView index
	local a = Checker()
	local b = Noise()
	local mtl = VRayMtl()
	local m2 = VRayMtl()
	local m3 = VRayMtl()
	view.CreateNode a [0, 0]
	view.CreateNode b [300, 0]
	view.CreateNode mtl [600, 0]
	view.CreateNode m2 [600, 300]
	view.CreateNode m3 [600, 600]

	view.SetSelectedNodes #()
	T_check "nothing selected: no label, no tip" ((AlecCreate_compose "VRayCompTex")[3] == "" and not (AlecCreate_composes "Mix"))
	view.SetSelectedNodes #(a, b)
	T_check "2 maps: CompTex, Mix, Falloff take 2 maps" ((AlecCreate_compose "VRayCompTex")[1] == "2 maps" and (AlecCreate_compose "Mix")[1] == "2 maps" and (AlecCreate_compose "falloff")[1] == "2 maps")
	T_check "2 maps: Triplanar and Color Correction take none" (not (AlecCreate_composes "VRayTriplanarTex") and not (AlecCreate_composes "Color_Correction"))
	view.SetSelectedNodes #(a)
	T_check "1 map: Triplanar, Color Correction, Color2Bump take map" ((AlecCreate_compose "VRayTriplanarTex")[1] == "map" and (AlecCreate_compose "Color_Correction")[1] == "map" and (AlecCreate_compose "VRayColor2Bump")[1] == "map")
	view.SetSelectedNodes #(a, mtl)
	local nl = AlecCreate_compose "VRayNormalMap"
	T_check "map + VRayMtl: NormalMap takes map, goes into VRayMtl" (nl[1] == "map" and nl[2] == "VRayMtl")
	view.SetSelectedNodes #(mtl)
	local bl = AlecCreate_compose "VRayBitmap"
	T_check "VRayMtl: VRayBitmap goes into it" (bl[1] == "" and bl[2] == "VRayMtl")
	view.SetSelectedNodes #(mtl, m2, m3)
	T_check "3 materials: Multi/Sub takes 3 mtls" ((AlecCreate_compose "Multimaterial")[1] == "3 mtls")

	view.SetSelectedNodes #(a, b)
	local mixMap = Mix()
	AlecCreate_addToSme mixMap "Mix"
	T_check "Mix wired: left map 1, right map 2" (mixMap.map1 == a and mixMap.map2 == b)
	view.SetSelectedNodes #(a, b)
	local fo = falloff()
	AlecCreate_addToSme fo "falloff"
	T_check "Falloff wired: left map 1, right map 2" (fo.map1 == a and fo.map2 == b)
	view.SetSelectedNodes #(a)
	local cc = Color_Correction()
	AlecCreate_addToSme cc "Color_Correction"
	T_check "Color Correction takes the map" (cc.map == a)
	view.SetSelectedNodes #(b, m2)
	local nm = VRayNormalMap()
	AlecCreate_addToSme nm "VRayNormalMap"
	T_check "NormalMap takes the map, goes into the bump slot" (nm.normal_map == b and m2.texmap_bump == nm)

	view.SetSelectedNodes #(mixMap)
	T_check "Swap order on with a Mix selected" (AlecCreate_canSwap())
	AlecCreate_swapInputs()
	T_check "Swap order turns the Mix round" (mixMap.map1 == b and mixMap.map2 == a)

	sme.DeleteView index false
)

-- phase 3: Alt+click shows the material in Slate
(
	local m1 = VRayMtl name:"MCT alt 1"
	AlecCreate_showInSlate m1
	local own = sme.GetViewByName "Alec Tools"
	T_check "material in no view lands in Alec Tools, active, selected" (own > 0 and sme.activeView == own and ((sme.GetView own).GetSelectedNodes())[1].reference == m1)
	local views = sme.GetNumViews()
	local m2 = VRayMtl name:"MCT alt 2"
	AlecCreate_showInSlate m2
	T_check "second call keeps the view count, same view" (sme.GetNumViews() == views and sme.activeView == own and (sme.GetView own).GetNodeByRef m2 != undefined)
	local other = sme.CreateView "MCT_alt"
	local m3 = VRayMtl name:"MCT alt 3"
	(sme.GetView other).CreateNode m3 [0, 0]
	AlecCreate_showInSlate m3
	T_check "material in a view: that view active, not added to Alec Tools" (sme.activeView == other and (sme.GetView own).GetNodeByRef m3 == undefined)
	T_check "material in a view: its node selected" (((sme.GetView other).GetSelectedNodes())[1].reference == m3)
	sme.DeleteView (sme.GetViewByName "MCT_alt") false
	sme.DeleteView (sme.GetViewByName "Alec Tools") false
)
T_end()
