-- Create Box: the flow, with direct calls in place of the mouse (the mouse itself, snaps and AutoGrid on a real face are hand checks).
fileIn (getFilenamePath (getThisScriptFilename()) + "createBox_common.ms")

-- the flow, with direct calls in place of the mouse
AlecTools_createOptions = AlecTools_CreateSettings()
AlecTools_createUcs = matrix3 1
AlecTools_createReset()
AlecTools_createRunning = true
global CB_count = objects.count
AlecTools_createSetPivot 2
T_check "pivot before A: refused" (AlecTools_createPivot == [0.5, 0.5, 0] and AlecTools_createSub == undefined)
AlecTools_createClick [0, 0] [0, 0, 0] true
T_check "A: base step" (AlecTools_createStep == #base and T_near AlecTools_createFrame.row4 [0, 0, 0])
AlecTools_createType 1 30
AlecTools_createTrack [0, 0] [-100, 50, 0] true
T_check "typed X follows the mouse side" (T_near (AlecTools_createSizeNow()) [-30, 50, 0])
AlecTools_createClick [0, 0] [-100, 50, 0] true
T_check "B: height step" (AlecTools_createStep == #height)
AlecTools_createType 3 20
AlecTools_createEnter()
T_check "Enter: defined, no box yet" (AlecTools_createStep == #defined and objects.count == CB_count)
AlecTools_createType 1 40
T_check "X changed after the box is defined" (T_near (AlecTools_createSizeNow()) [-40, 50, 20])
AlecTools_createSetPivot 2
T_check "C: pivot center" (AlecTools_createPivot == [0.5, 0.5, 0.5])
AlecTools_createPickAxis 1
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [0, 10, 0] true
T_check "X axis changed on the defined box" (AlecTools_createStep == #defined and AlecTools_createSub == undefined and T_near AlecTools_createFrame.row1 [0, 1, 0])
T_check "axis pick changed the UCS" (T_near AlecTools_createUcs.row1 [0, 1, 0])
AlecTools_createResetUcs()
T_check "R: UCS back to world, the box too" (AlecTools_createUcs == matrix3 1 and T_near AlecTools_createFrame.row1 [1, 0, 0])
AlecTools_createClick (CB_screen ([-20, 25, 10] * AlecTools_createFrame)) [0, 0, 0] false
T_check "click on the box: still editing" (AlecTools_createStep == #defined and objects.count == CB_count)
AlecTools_createClick [2, 2] [0, 0, 0] false
T_check "a left click outside it: still editing" (AlecTools_createStep == #defined and objects.count == CB_count and AlecTools_createRunning)
AlecTools_createRightClick()
global CB_made = selection[1]
T_check "right click on the defined box: made, tool ends" (objects.count == CB_count + 1 and CB_made != undefined and classOf CB_made == Box and not AlecTools_createRunning)
if CB_made != undefined do
(
	T_check "box sizes" (CB_made.width == 40 and CB_made.length == 50 and CB_made.height == 20)
	T_check "box pivot at its center" (T_near CB_made.pos [-20, 25, 10])
	CB_bb = CB_bounds CB_made (matrix3 1)
	T_check "box place" (T_near CB_bb[1] [-40, 0, 0] and T_near CB_bb[2] [0, 50, 20])
	delete CB_made
)

AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createType 3 15
AlecTools_createClick [0, 0] [40, 30, 0] true
T_check "typed Z: B goes straight to defined" (AlecTools_createStep == #defined)
AlecTools_createEnter()
CB_made = selection[1]
T_check "Enter on the defined box makes it" (CB_made != undefined and CB_made.height == 15 and CB_made.width == 40 and not AlecTools_createRunning)
if CB_made != undefined do delete CB_made

AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createToggleEven()
AlecTools_createClick [0, 0] [40, 30, 0] true
T_check "cube: B goes straight to defined, all sides X" (AlecTools_createStep == #defined and T_near (AlecTools_createSizeNow()) [40, 40, 40])
AlecTools_createShape = AlecTools_createShapes[2]
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
T_check "plane: B goes straight to defined" (AlecTools_createStep == #defined)
AlecTools_createEnter()
CB_made = selection[1]
T_check "plane: a Plane made" (CB_made != undefined and classOf CB_made == Plane and CB_made.width == 40 and CB_made.length == 30 and T_near CB_made.pos [20, 15, 0])
if CB_made != undefined do delete CB_made
AlecTools_createShape = AlecTools_createShapes[1]

-- T: the origin is the middle of the base
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createToggleCenter()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [20, 10, 0] true
AlecTools_createClick [0, 0] [20, 10, 5] true
AlecTools_createEnter()
CB_made = selection[1]
T_check "T: box from the middle of its base" (CB_made != undefined and CB_made.width == 40 and CB_made.length == 20 and CB_made.height == 5 and T_near CB_made.pos [0, 0, 0])
if CB_made != undefined do delete CB_made
AlecTools_createToggleCenter()

-- N: made, and the next one started with the same pivot and toggles
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createAndNext()
T_check "N before the sizes are set: nothing" (AlecTools_createStep == #base and objects.count == CB_count)
AlecTools_createType 3 10
AlecTools_createClick [0, 0] [20, 10, 0] true
AlecTools_createSetPivot 2
AlecTools_createAndNext()
CB_made = selection[1]
T_check "N: made, the tool goes on from the origin" (objects.count == CB_count + 1 and CB_made != undefined and AlecTools_createRunning and AlecTools_createStep == #corner)
T_check "N: typed sizes cleared, pivot kept" (AlecTools_createTyped[3] == undefined and AlecTools_createPivot == [0.5, 0.5, 0.5])
if CB_made != undefined do delete CB_made
AlecTools_createCancel()

AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createMoveA()
AlecTools_createTrack [0, 0] [10, 0, 0] true
T_check "move origin: a line from the origin to the mouse" ((for l in (AlecTools_createBuildOverlay()).lines where T_near l[1] [0, 0, 0] and T_near l[2] [10, 0, 0] collect l).count == 1)
AlecTools_createReset()

AlecTools_createReset()
AlecTools_createRunning = true
snapMode.active = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createClick [0, 0] [40, 30, 25] true
AlecTools_createSetPivot 3
T_check "V: pivot pick, snaps off" (AlecTools_createSub == #pivot and snapMode.active == false)
AlecTools_createTrack (CB_screen [20, 0, 0]) [20, 0, 0] true
T_check "V: edge middle under the mouse" (AlecTools_createHoverPivot == [0.5, 0, 0])
AlecTools_createClick (CB_screen [40, 30, 0]) [40, 30, 0] true
T_check "V: far corner picked: the origin there, snaps back" (AlecTools_createPivot == [0, 0, 0] and T_near AlecTools_createFrame.row4 [40, 30, 0] and AlecTools_createSub == undefined and snapMode.active == true)
AlecTools_createEnter()
CB_made = selection[1]
T_check "picked pivot on the box made" (CB_made != undefined and T_near CB_made.pos [40, 30, 0])
if CB_made != undefined do delete CB_made

AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createMeasure 2
T_check "measure before A" (AlecTools_createSub == #measure and AlecTools_createSubAxis == 2)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [0, 30, 40] true
T_check "measure: distance becomes the Y size" (AlecTools_createStep == #corner and AlecTools_createSub == undefined and AlecTools_createTyped[2] == 50)
AlecTools_createPickAxis 3
AlecTools_createRightClick()
T_check "right click in a pick: back" (AlecTools_createSub == undefined and AlecTools_createRunning)
AlecTools_createRightClick()
T_check "right click: cancel" (not AlecTools_createRunning)

CB_finish()
