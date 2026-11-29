-- Select Same Material: selects every object in the scene that uses the material of the first selected object, or any of its sub-materials.
-- No caddy. The old selection is replaced; the status bar says how many objects were selected.

-- the material and all its sub-materials, at any depth
fn AlecSelectSameMaterial_family mat =
(
	local result = #(mat)
	for i = 1 to getNumSubMtls mat do
	(
		local sub = getSubMtl mat i
		if sub != undefined do join result (AlecSelectSameMaterial_family sub)
	)
	result
)

-- the visible objects of the scene whose material is in the family of mat (a hidden object cannot be selected by hand either)
fn AlecSelectSameMaterial_users mat =
(
	local family = AlecSelectSameMaterial_family mat
	for obj in objects where not obj.isHidden and obj.material != undefined and findItem family obj.material != 0 collect obj
)

fn AlecSelectSameMaterial_run =
(
	if AlecTools_hasSelection() do
	(
		local mat = selection[1].material
		if mat == undefined then
			displayTempPrompt "Select Same Material: the first selected object has no material" 3000
		else
		(
			local found = AlecSelectSameMaterial_users mat
			select found
			displayTempPrompt ("Select Same Material: " + found.count as string + " objects with " + mat.name) 3000
		)
	)
)
