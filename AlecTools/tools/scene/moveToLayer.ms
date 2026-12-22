-- Move to Layer: the scene side of the popup in moveToLayer.py. Moves the selection into a layer (one undo step),
-- hides layers, sets the current one and creates layers. A closed group always moves whole.

-- the nodes that really move: each node lifted to the head of its closed group, plus every member of the groups
fn AlecMoveToLayer_targets nodes =
(
	local out = #()
	for n in nodes do
	(
		local obj = AlecTools_groupObject n
		appendIfUnique out obj
		if isGroupHead obj do for m in AlecTools_groupMembers obj do appendIfUnique out m
	)
	out
)

-- returns how many nodes moved
fn AlecMoveToLayer_move nodes layer =
(
	local targets = AlecMoveToLayer_targets nodes
	undo "Layer - Move To" on
		for n in targets do layer.addNode n
	targets.count
)

-- the popup's eye, undoable; the sublayers of a layer follow it
fn AlecMoveToLayer_toggleHidden layer =
	undo "Layer - Move To" on layer.isHidden = not layer.isHidden

-- the layer made current, undoable
fn AlecMoveToLayer_makeCurrent layer =
	undo "Layer - Move To" on layer.current = true

-- a new layer called name (under parent when parent is not undefined), undoable;
-- undefined when the name is empty or taken (layer names ignore case)
fn AlecMoveToLayer_create name parent =
(
	local layer
	if name != "" do undo "Layer - Move To" on
	(
		layer = LayerManager.newLayerFromName name
		if layer != undefined and parent != undefined do layer.setParent parent
	)
	layer
)

-- the entry point: opens the popup (a second run closes it)
fn AlecMoveToLayer_run = AlecTools_runPython "scene/moveToLayer.py"
