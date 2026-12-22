-- Get Materials: puts the materials of the selected objects in the Slate Material Editor, tab "Get Materials".
-- SME creates the whole node tree (sub-materials, maps) for a material and LayoutAll arranges it.

fn AlecGetMaterials_selectionMaterials =
(
	local mats = #()
	for obj in selection where obj.material != undefined and findItem mats obj.material == 0 do append mats obj.material
	mats
)

fn AlecGetMaterials_run tabName:"Get Materials" =
(
	local mats = AlecGetMaterials_selectionMaterials()
	if selection.count == 0 then
		AlecTools_say "Material - Get to SME" "select something first" error:true
	else if mats.count == 0 then
		AlecTools_say "Material - Get to SME" "the selection has no materials" error:true
	else
	(
		local view = AlecTools_smeView tabName
		local added = for m in mats where view.GetNodeByRef m == undefined collect m
		for m in added do view.CreateNode m [0, 0]
		-- before the layout: hidden slots make the nodes short
		for i = 1 to view.GetNumNodes() do (view.GetNode i).hideUnusedNodeSlots = true
		view.LayoutAll()
		if added.count > 0 do
		(
			view.SetSelectedNodes added
			view.ZoomExtents type:#selected
		)
	)
)
