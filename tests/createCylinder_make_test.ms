-- Create Cylinder: the Cylinder made, the flow with direct calls in place of the mouse, typed sizes (the mouse itself is a hand check).
fileIn (getFilenamePath (getThisScriptFilename()) + "createCylinder_common.ms")

T_check "macro icon exists" ((CC_py "cc_icon()") == true)

-- the Cylinder made: parametric, sizes, place, negative height, pivots, segments
global CC_c = AlecTools_createMake CC_frame [10, 30, 0]
T_check "make: a Cylinder" (classOf CC_c == Cylinder)
T_check "make: sizes" (CC_c.radius == 10 and CC_c.height == 30)
T_check "make: pivot at the base middle" (T_near CC_c.pos [10, 20, 0])
global CC_bb = CC_bounds CC_c
T_check "make: bounds" (T_near CC_bb[1] [0, 10, 0] and T_near CC_bb[2] [20, 30, 30])
delete CC_c
AlecTools_createPivot = [0.5, 0.5, 0.5]
CC_c = AlecTools_createMake CC_frame [10, 30, 0]
CC_bb = CC_bounds CC_c
T_check "make center: pivot, bounds unchanged, still a Cylinder" (T_near CC_c.pos [10, 20, 15] and T_near CC_bb[1] [0, 10, 0] and T_near CC_bb[2] [20, 30, 30] and classOf CC_c == Cylinder)
delete CC_c
AlecTools_createPivot = [0.5, 0.5, 0]
CC_c = AlecTools_createMake CC_frame [10, -30, 0]
CC_bb = CC_bounds CC_c
T_check "make: negative height goes down" (CC_c.height == -30 and T_near CC_bb[1] [0, 10, -30] and T_near CC_bb[2] [20, 30, 0])
delete CC_c
AlecCreateCylinder_segs = #(2, 3, 12)
CC_c = AlecTools_createMake CC_frame [10, 10, 0]
T_check "make: segments" (CC_c.heightsegs == 2 and CC_c.capsegs == 3 and CC_c.sides == 12)
delete CC_c
AlecCreateCylinder_segs = #(1, 1, 24)
T_check "pivot places: 15 (center and 4 circle points on base, middle, top)" ((AlecTools_createShape.pivotFracs()).count == 15)

-- the flow: center, radius, height, Enter
AlecTools_createReset()
AlecTools_createRunning = true
global CC_count = objects.count
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createTrack [0, 0] [30, 40, 0] true
T_check "radius from the mouse" (T_near (AlecTools_createSizeNow()) [50, 0, 0])
AlecTools_createClick [0, 0] [30, 40, 0] true
T_check "radius: height step" (AlecTools_createStep == #height)
AlecTools_createTrack [0, 0] [0, 0, 20] true
T_check "height from the mouse" (T_near (AlecTools_createSizeNow()) [50, 20, 0])
T_check "drawing: hatch, circles, lines" ((AlecTools_createBuildOverlay()).lines.count > 100)
AlecTools_createClick [0, 0] [0, 0, 20] true
T_check "height: defined, no cylinder yet" (AlecTools_createStep == #defined and objects.count == CC_count)
AlecTools_createSetPivot 3
AlecTools_createTrack (CC_screen [0, 0, 20]) [0, 0, 0] false
T_check "V: top middle under the mouse" (AlecTools_createHoverPivot == [0.5, 0.5, 1])
AlecTools_createClick (CC_screen [0, 0, 20]) [0, 0, 0] false
T_check "V: top middle picked: the origin there, the height goes down" (AlecTools_createPivot == [0.5, 0.5, 0] and T_near AlecTools_createFrame.row4 [0, 0, 20] and (AlecTools_createSizeNow()).y == -20 and AlecTools_createSub == undefined)
AlecTools_createSetPivot 3
for t in #(#([50, 0, 0], [1, 0.5, 1]), #([0, -50, 20], [0.5, 0, 0]), #([-50, 0, 10], [0, 0.5, 0.5])) do
(
	AlecTools_createTrack (CC_screen t[1]) [0, 0, 0] false
	T_check ("V: circle point under the mouse " + t[1] as string) (AlecTools_createHoverPivot == t[2])
)
AlecTools_createClick (CC_screen [50, 0, 0]) [0, 0, 0] false
T_check "V: base circle point picked" (AlecTools_createPivot == [1, 0.5, 0])
AlecTools_createSetPivot 3
AlecTools_createClick (CC_screen [0, 0, 20]) [0, 0, 0] false
AlecTools_createEnter()
global CC_made = selection[1]
T_check "Enter: Cylinder made, tool ends" (objects.count == CC_count + 1 and CC_made != undefined and classOf CC_made == Cylinder and not AlecTools_createRunning)
if CC_made != undefined do
(
	T_check "cylinder sizes" (CC_made.radius == 50 and CC_made.height == -20)
	T_check "cylinder pivot on top" (T_near CC_made.pos [0, 0, 20])
	delete CC_made
)

-- typed radius, W: the height follows the diameter, the height step skipped
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createType 1 5
AlecTools_createClick [0, 0] [100, 0, 0] true
AlecTools_createToggleEven()
T_check "W at the height step: defined, height = diameter" (AlecTools_createStep == #defined and T_near (AlecTools_createSizeNow()) [5, 10, 0])
AlecTools_createEnter()
CC_made = selection[1]
T_check "W: cylinder made" (CC_made != undefined and CC_made.radius == 5 and CC_made.height == 10)
if CC_made != undefined do delete CC_made

-- typed height: the radius goes straight to defined; measures
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createMeasure 3
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [0, 0, 7] true
T_check "Alt+Z: the height" (AlecTools_createTyped[2] == 7)
AlecTools_createMeasure 1
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [8, 0, 0] true
T_check "Alt+X: the distance is the radius" (AlecTools_createTyped[1] == 8)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [1, 0, 0] true
T_check "typed height: radius goes straight to defined" (AlecTools_createStep == #defined and T_near (AlecTools_createSizeNow()) [8, 7, 0])
AlecTools_createRightClick()
CC_made = selection[1]
T_check "right click on the defined cylinder: made" (not AlecTools_createRunning and objects.count == CC_count + 1 and CC_made.height == 7)
if CC_made != undefined do delete CC_made

CC_finish()
