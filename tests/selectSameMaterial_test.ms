-- Select Same Material: the material of the first selected object and all its sub-materials (Multi/Sub-Object, nested, VRayBlendMtl when installed).

fileIn (AlecTools_path "tools/material/selectSameMaterial.ms")
fileIn (AlecTools_path "tools/material/matchMaterial.ms")

fn SSM_box mat =
(
	local b = Box()
	b.material = mat
	b
)

fn SSM_sameSet a b =
(
	a.count == b.count and (for n in a where findItem b n == 0 collect n).count == 0
)

fn SSM_run =
(
	local matA = StandardMaterial name:"ssmA"
	local matB = StandardMaterial name:"ssmB"
	local matC = StandardMaterial name:"ssmC"
	local matD = StandardMaterial name:"ssmD"
	local inner = MultiMaterial name:"ssmInner" numsubs:2
	inner[1] = matC
	inner[2] = matD
	local multi = MultiMaterial name:"ssmMulti" numsubs:2
	multi[1] = matA
	multi[2] = inner

	local multiBox = SSM_box multi
	local aBox = SSM_box matA
	local aBox2 = SSM_box matA
	local cBox = SSM_box matC
	local dBox = SSM_box matD
	local bBox = SSM_box matB
	local noneBox = SSM_box undefined

	-- a plain material: only the objects with exactly that material
	select aBox
	AlecSelectSameMaterial_run()
	T_check "plain: both users of A" (SSM_sameSet (selection as array) #(aBox, aBox2))

	-- a multi material: itself and every sub-material, nested ones too
	select multiBox
	AlecSelectSameMaterial_run()
	T_check "multi: multi, A, C, D users" (SSM_sameSet (selection as array) #(multiBox, aBox, aBox2, cBox, dBox))
	T_check "multi: B user left out" (not (isValidNode bBox and bBox.isSelected))

	-- the first object of the selection decides (selection[1]), the others are replaced
	select #(multiBox, bBox)
	AlecSelectSameMaterial_run()
	T_check "first selected decides" (SSM_sameSet (selection as array) #(multiBox, aBox, aBox2, cBox, dBox))

	-- a sub-material alone does not pull in its parent
	select cBox
	AlecSelectSameMaterial_run()
	T_check "sub-material alone: only C users" (SSM_sameSet (selection as array) #(cBox))

	-- no material: the selection stays as it was
	select noneBox
	AlecSelectSameMaterial_run()
	T_check "no material: selection unchanged" (SSM_sameSet (selection as array) #(noneBox))

	-- nothing selected: nothing happens, no error
	clearSelection()
	AlecSelectSameMaterial_run()
	T_check "empty selection: stays empty" (selection.count == 0)

	-- hidden objects are not selected by Max
	aBox2.isHidden = true
	select aBox
	AlecSelectSameMaterial_run()
	T_check "hidden user not selected" (SSM_sameSet (selection as array) #(aBox))
	aBox2.isHidden = false

	-- V-Ray blend material
	if AlecTools_hasVRay() do
	(
		local vA = VRayMtl name:"ssmVA"
		local vB = VRayMtl name:"ssmVB"
		local blend = VRayBlendMtl name:"ssmBlend"
		blend.baseMtl = vA
		blend.coatMtl[1] = vB
		local blendBox = SSM_box blend
		local vABox = SSM_box vA
		local vBBox = SSM_box vB
		select blendBox
		AlecSelectSameMaterial_run()
		T_check "VRayBlendMtl: blend, base and coat users" (SSM_sameSet (selection as array) #(blendBox, vABox, vBBox))
		delete #(blendBox, vABox, vBBox)
	)

	-- every message and undo entry carries the macro's name
	T_check "say: tool name in front" (AlecTools_say "Material - Match" "done" == "Material - Match: done")
	AlecMatchMaterial_assign #(noneBox) aBox
	local undoNames = theHold.getUndoNames()
	T_check "match: undo entry has the macro's name" (findItem undoNames "Material - Match" != 0)

	delete #(multiBox, aBox, aBox2, cBox, dBox, bBox, noneBox)

	T_end()
)

SSM_run()
