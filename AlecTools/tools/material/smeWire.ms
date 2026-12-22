-- SME Wire: in the Slate Material Editor, connects the selected node to another one.
-- With the mouse over another node: a list of that node's inputs opens at the mouse, and the chosen one gets the selected node (its first
-- output). The selected node can be anywhere, also outside the window.
-- With the mouse anywhere else: a wire starts from the selected node's output socket, follows the mouse, and the next click drops it
-- (Esc or a right click drops it on nothing). This needs the node's right edge and socket in the window.
-- It needs exactly one node selected: with several it does nothing but say so. The mouse and menu work is in tools/material/smeWire.py.

-- true when the item is plugged into inputs of the kind a map has (else of the kind a sub-material has)
fn AlecSmeWire_isMap item = superClassOf item == textureMap

-- the names of the target's inputs that take the source: its map slots for a map, its sub-material slots for a material
fn AlecSmeWire_inputs source target =
(
	if AlecSmeWire_isMap source then for i = 1 to (getNumSubTexmaps target) collect (getSubTexmapSlotName target i)
	else if superClassOf source == material then for i = 1 to (getNumSubMtls target) collect (getSubMtlSlotName target i)
	else #()
)

-- true for each input of the target that already holds something
fn AlecSmeWire_used source target =
(
	if AlecSmeWire_isMap source then for i = 1 to (getNumSubTexmaps target) collect (getSubTexmap target i != undefined)
	else for i = 1 to (getNumSubMtls target) collect (getSubMtl target i != undefined)
)

-- the source goes into input index of the target
fn AlecSmeWire_connect source target index =
(
	with undo "Material - SME Wire" on
	(
		if AlecSmeWire_isMap source then setSubTexmap target index (AlecTools_mapOutput source)
		else setSubMtl target index source
	)
)

-- the list of the target's inputs at the mouse, or a hint when the source cannot go into it
fn AlecSmeWire_offer wire source target =
(
	local names = AlecSmeWire_inputs source target
	if refs.DependencyLoopTest source target then AlecTools_hint "Material - SME Wire: that node already feeds the selected one"
	else if names.count == 0 then AlecTools_hint "Material - SME Wire: that node has no input for the selected one"
	else wire.offer source target names (AlecSmeWire_used source target)
)

-- the reference of the one node under the mouse, undefined when there is none. The editor selects it by a click, so the selection is
-- put back as it was
fn AlecSmeWire_hovered view wire =
(
	local kept = for n in view.GetSelectedNodes() collect n.reference
	local hovered = undefined
	if wire.click_under_mouse() do
	(
		local found = view.GetSelectedNodes()
		if found.count == 1 do hovered = found[1].reference
		view.SetSelectedNodes kept
	)
	hovered
)

fn AlecSmeWire_run =
(
	if not sme.isOpen() then AlecTools_hint "Material - SME Wire: open the Slate Material Editor first"
	else
	(
		local view = sme.GetView sme.activeView
		local selected = view.GetSelectedNodes()
		if selected.count == 0 then AlecTools_hint "Material - SME Wire: select a node first"
		else if selected.count > 1 then AlecTools_hint ("Material - SME Wire: " + selected.count as string + " nodes are selected, select only one")
		else
		(
			local source = selected[1]
			local wire = python.import "smeWire"
			local target = AlecSmeWire_hovered view wire
			if target != undefined and target != source.reference then AlecSmeWire_offer wire source.reference target
			else if not wire.start() do AlecTools_hint "Material - SME Wire: hold the mouse over the node to connect to"
		)
	)
)
