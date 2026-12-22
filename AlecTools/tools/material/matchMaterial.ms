-- Match Material: assigns the material of a picked object to the selected objects (one undo step). All of them share that one material.
-- A picked closed group gives the material of its first member that has one. A source without a material changes nothing; the status bar says so.

-- the material of an object, or of the first member of a group that has one; undefined when there is none
fn AlecMatchMaterial_sourceMaterial source =
(
	local found = for p in AlecTools_parts source where p.material != undefined collect p.material
	found[1]
)

-- returns false (and changes nothing) when the source has no material
fn AlecMatchMaterial_assign targets source =
(
	local mat = AlecMatchMaterial_sourceMaterial source
	if mat != undefined do
	(
		undo "Material - Match" on
			for obj in targets do obj.material = mat
		completeRedraw()
	)
	mat != undefined
)

fn AlecMatchMaterial_pickSource = pickObject message:"Material - Match: pick the source object"

fn AlecMatchMaterial_run =
(
	if selection.count == 0 then
		AlecTools_say "Material - Match" "select something first" error:true
	else
	(
		local targets = selection as array
		local source = AlecTools_withPickTag "Material - Match: click the source object" AlecMatchMaterial_pickSource
		if source != undefined do
		(
			local mat = AlecMatchMaterial_sourceMaterial source
			if AlecMatchMaterial_assign targets source then AlecTools_say "Material - Match" (mat.name + " assigned to " + targets.count as string + " objects")
			else AlecTools_say "Material - Match" "the picked object has no material" error:true
		)
	)
)
