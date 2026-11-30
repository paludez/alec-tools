-- Rotate Ref, Scale Ref: the math, and the preview / commit / restore on boxes (no mouse).

fileIn (AlecTools_path "tools/transform/refTransform.ms")

global RT_failed = #()

fn RT_check label ok =
(
	if ok then format "PASS %\n" label
	else (format "FAIL %\n" label; append RT_failed label)
)

fn RT_near a b = (length (a - b)) < 0.001

-- the old pair measured as vectors: the reference and the new direction are given as base, end points
fn RT_rot base ref target = AlecTools_rotationBetween (ref - base) (target - base)

fn RT_fac base ref target = AlecRefTransform_factor (ref - base) (target - base)

-- start a session by hand: the mode, the nodes, the clicked points
fn RT_session mode nodes pts =
(
	select nodes
	AlecRefTransform_begin mode
	AlecRefTransform_points = pts
	AlecRefTransform_committed = false
)

fn RT_run =
(
	local base = [10, 20, 5]

	-- rotation math
	local ref = base + [100, 0, 0]
	local m = RT_rot base ref (base + [0, 50, 0])
	RT_check "rotation: x onto y" (RT_near ([1, 0, 0] * m) [0, 1, 0])
	m = RT_rot base ref (base + [0, 0, 7])
	RT_check "rotation: x onto z" (RT_near ([1, 0, 0] * m) [0, 0, 1])
	local oblique = RT_rot base (base + [1, 1, 0]) (base + [-3, 2, 4])
	RT_check "rotation: oblique" (RT_near ([1, 1, 0] * oblique) ((normalize [-3, 2, 4]) * (length [1, 1, 0])))
	m = RT_rot base ref (base + [-5, 0, 0])
	RT_check "rotation: opposite is 180 deg" (RT_near ([1, 0, 0] * m) [-1, 0, 0])
	m = RT_rot base (base + [0, 0, 3]) (base + [0, 0, -9])
	RT_check "rotation: opposite along z" (RT_near ([0, 0, 1] * m) [0, 0, -1])
	RT_check "rotation: same direction is identity" (RT_near ([1, 2, 3] * (RT_rot base ref (base + [9, 0, 0]))) [1, 2, 3])
	RT_check "rotation: cursor on base is identity" (RT_near ([1, 2, 3] * (RT_rot base ref base)) [1, 2, 3])
	RT_check "rotation: reference on base is identity" (RT_near ([1, 2, 3] * (RT_rot base base ref)) [1, 2, 3])
	-- coplanar: 30 degrees in the XY plane
	m = RT_rot base ref (base + [cos 30, sin 30, 0] * 40)
	local turned = (m.rotation as eulerAngles).z
	RT_check "rotation: coplanar angle is 30" (abs (turned - 30) < 0.001)

	-- factor math
	RT_check "factor: double" (abs ((RT_fac base ref (base + [0, 200, 0])) - 2.0) < 0.0001)
	RT_check "factor: half" (abs ((RT_fac base ref (base + [0, 0, -50])) - 0.5) < 0.0001)
	RT_check "factor: reference on base is 0" ((RT_fac base base ref) == 0.0)

	local a = Box pos:[0, 0, 0]
	local b = Box pos:[100, 0, 0]

	-- rotate: base -> ref turned onto base -> new, about the base
	a.transform = matrix3 1
	b.transform = transMatrix [100, 0, 0]
	RT_session #rotate #(a, b) #([0, 0, 0], [1, 0, 0], [0, 0, 0])
	AlecRefTransform_preview [0, 10, 0]
	RT_check "rotate: b about the base" (RT_near b.pos [0, 100, 0])
	RT_check "rotate: a on the pivot stays" (RT_near a.pos [0, 0, 0])
	RT_check "rotate: b turned too" (RT_near (b.transform.row1) [0, 1, 0])
	AlecRefTransform_restore()
	RT_check "rotate: restore b" (RT_near b.transform.row1 [1, 0, 0] and RT_near b.pos [100, 0, 0])
	AlecRefTransform_commit [0, 10, 0]
	RT_check "rotate: commit b" (RT_near b.pos [0, 100, 0])

	-- rotate, identity branch: the selection shows at its start
	AlecRefTransform_restore()
	AlecRefTransform_preview [5, 0, 0]
	RT_check "rotate: same direction leaves the start" (RT_near b.pos [100, 0, 0])
	AlecRefTransform_restore()

	-- scale: about the base, factor from the points
	a.transform = matrix3 1
	b.transform = transMatrix [100, 0, 0]
	RT_session #scale #(a, b) #([0, 0, 0], [10, 0, 0], [0, 0, 0])
	AlecRefTransform_preview [0, 30, 0]
	RT_check "scale: pivot distance x3" (RT_near b.pos [300, 0, 0])
	RT_check "scale: size x3" (abs ((b.max.x - b.min.x) - 3 * 25) < 0.01 or (abs (b.scale.x - 3) < 0.001))
	AlecRefTransform_restore()
	RT_check "scale: restore" (RT_near b.pos [100, 0, 0] and RT_near b.scale [1, 1, 1])
	AlecRefTransform_commit [0, 30, 0]
	RT_check "scale: commit" (RT_near b.pos [300, 0, 0])


	-- the new pair away from the reference pair (measured on other objects): rotate and scale use only its direction and length
	a.transform = matrix3 1
	b.transform = transMatrix [100, 0, 0]
	RT_session #scale #(a, b) #([0, 0, 0], [10, 0, 0], [50, 50, 50])
	AlecRefTransform_preview [50, 50, 70]
	RT_check "scale: new pair elsewhere, factor 2" (RT_near b.pos [200, 0, 0])
	AlecRefTransform_restore()
	RT_session #rotate #(a, b) #([0, 0, 0], [1, 0, 0], [50, 50, 50])
	AlecRefTransform_preview [50, 60, 50]
	RT_check "rotate: new pair elsewhere, x onto y" (RT_near b.pos [0, 100, 0])
	AlecRefTransform_restore()

	-- Ctrl: point 1 also lands on point 3
	a.transform = matrix3 1
	b.transform = transMatrix [100, 0, 0]
	AlecRefTransform_carry = true
	RT_session #scale #(a, b) #([0, 0, 0], [10, 0, 0], [50, 50, 50])
	AlecRefTransform_preview [50, 50, 70]
	RT_check "scale carry: b" (RT_near b.pos [250, 50, 50])
	RT_check "scale carry: a on point 3" (RT_near a.pos [50, 50, 50])
	AlecRefTransform_restore()
	RT_session #rotate #(a, b) #([0, 0, 0], [1, 0, 0], [50, 50, 50])
	AlecRefTransform_preview [50, 60, 50]
	RT_check "rotate carry: b" (RT_near b.pos [50, 150, 50])
	RT_check "rotate carry: a on point 3" (RT_near a.pos [50, 50, 50])
	AlecRefTransform_restore()
	AlecRefTransform_carry = false
	-- scale guard: a factor at 0 changes nothing, also on commit
	a.transform = matrix3 1
	b.transform = transMatrix [100, 0, 0]
	RT_session #scale #(a, b) #([0, 0, 0], [10, 0, 0], [0, 0, 0])
	AlecRefTransform_preview [0, 0, 0]
	RT_check "scale guard: preview shows the start" (RT_near b.pos [100, 0, 0] and RT_near b.scale [1, 1, 1])
	AlecRefTransform_commit [0, 0, 0]
	RT_check "scale guard: commit changes nothing" (RT_near b.pos [100, 0, 0] and RT_near b.scale [1, 1, 1] and AlecRefTransform_committed)

	-- a node with a selected ancestor follows it and is not moved twice
	local child = Box pos:[0, 50, 0]
	child.parent = a
	a.transform = matrix3 1
	child.pos = [0, 50, 0]
	RT_session #scale #(a, child) #([0, 0, 0], [10, 0, 0], [0, 0, 0])
	RT_check "top level: only the parent" (AlecRefTransform_nodes.count == 1 and AlecRefTransform_nodes[1] == a)
	AlecRefTransform_commit [0, 20, 0]
	RT_check "top level: child scaled once" (RT_near child.pos [0, 100, 0])
	RT_check "commit flag" AlecRefTransform_committed

	-- nothing selected: no session
	clearSelection()
	RT_check "empty selection: begin says no" (not (AlecRefTransform_begin #scale))

	-- Auto Key: the preview and the restore leave no keys
	child.parent = undefined
	a.transform = matrix3 1
	b.transform = transMatrix [100, 0, 0]
	RT_session #rotate #(a, b) #([0, 0, 0], [1, 0, 0], [0, 0, 0])
	local wasKey = animButtonState
	animButtonState = true
	AlecRefTransform_preview [0, 10, 0]
	AlecRefTransform_restore()
	animButtonState = wasKey
	RT_check "auto key: no keys from preview and restore" (numKeys b.controller == 0 or b.pos.controller.keys.count == 0)

	delete #(a, b, child)

	format "FAILED: %\n" RT_failed.count
	for label in RT_failed do format "FAIL %\n" label
)

RT_run()
