-- Create Box: sizes of 0 and typed ones, a rotated UCS, the UCS picks, the origin from picks, AutoGrid.
fileIn (getFilenamePath (getThisScriptFilename()) + "createBox_common.ms")

-- no size of 0 is made; a skipped height step comes back; typed sizes before the origin and negative ones
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
T_check "height 0 clicked: still the height step" (AlecTools_createStep == #height)
AlecTools_createToggleEven()
AlecTools_createToggleEven()
T_check "W on and off at the height step: the height step again" (AlecTools_createStep == #height)
AlecTools_createType 3 10
AlecTools_createEnter()
AlecTools_createType 3 undefined
T_check "typed height cleared on the defined box: the height step again" (AlecTools_createStep == #height)
AlecTools_createType 3 10
AlecTools_createEnter()
AlecTools_createType 1 0
AlecTools_createEnter()
T_check "X typed 0: Enter makes nothing" (AlecTools_createRunning and objects.count == CB_count)
AlecTools_createRightClick()
T_check "X typed 0: right click makes nothing" (AlecTools_createRunning and objects.count == CB_count)
AlecTools_createCancel()
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createType 1 25
AlecTools_createType 2 15
AlecTools_createType 3 -20
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [-5, -5, 0] true
T_check "sizes typed before the origin; Z typed negative goes down" (AlecTools_createStep == #defined and T_near (AlecTools_createSizeNow()) [-25, -15, -20])
AlecTools_createCancel()

-- a rotated UCS: the pivot picked under the mouse
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_ucs = rotateZMatrix 45
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] ([40, 30, 0] * AlecTools_ucs) true
AlecTools_createType 3 10
AlecTools_createEnter()
AlecTools_createSetPivot 3
AlecTools_createTrack (CB_screen ([40, 30, 0] * AlecTools_createFrame)) [0, 0, 0] false
T_check "rotated UCS: far corner under the mouse" (AlecTools_createHoverPivot == [1, 1, 0])
AlecTools_createRightClick()
AlecTools_createCancel()
AlecTools_ucs = matrix3 1

-- picks off a snap land on the object's plane; Q and Align keep a plane that is not the UCS's (AutoGrid)
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_ucs = transMatrix [0, 0, 50]
AlecTools_createPickMid()
AlecTools_createClick ((getViewSize()) / 2) [0, 0, 0] false
AlecTools_createClick ((getViewSize()) / 2 + [40, 0]) [40, 0, 0] false
T_check "M off a snap: the origin on the UCS plane" (AlecTools_createStep == #base and abs (AlecTools_createFrame.row4.z - 50) < 0.01)
AlecTools_ucs = matrix3 1
AlecTools_createFrame = matrix3 [1, 0, 0] [0, 0, 1] [0, -1, 0] [0, 0, 30]
AlecTools_createMoveA()
AlecTools_createClick ((getViewSize()) / 2) [0, 0, 0] false
T_check "Q off a snap: the new origin on the object's plane, its axes kept" (AlecTools_createSub == undefined and abs (dot (AlecTools_createFrame.row4 - [0, 0, 30]) [0, -1, 0]) < 0.01 and T_near AlecTools_createFrame.row3 [0, -1, 0])
AlecTools_createPickAxis 1
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [10, 0, 10] true
T_check "Align X: turned from the object's axes, its Z kept" (T_near AlecTools_createFrame.row1 (normalize [1, 0, 1]) and T_near AlecTools_createFrame.row3 [0, -1, 0])
AlecTools_createRightClick()
AlecTools_ucs = matrix3 1
T_check "hotkey file: the create tools' shortcuts are read" ((CB_py "cb_hotkeys()") == true)

-- UCS: kept when the file loads again, A on its plane, 3 points, face, move A
AlecTools_ucs = transMatrix [0, 0, 50]
fileIn (AlecTools_path "tools/create/createBox.ms")
AlecTools_createShapes = AlecCreateBox_shapes()
AlecTools_createShape = AlecTools_createShapes[1]
T_check "UCS kept for the next run" (T_near AlecTools_ucs.row4 [0, 0, 50])
AlecTools_createOptions = AlecTools_CreateSettings()
global CB_m = AlecTools_createCornerFrame ((getViewSize()) / 2) [0, 0, 0] false AlecTools_ucs
T_check "A on the UCS plane" (abs (CB_m.row4.z - 50) < 0.01)
CB_m = AlecTools_createCornerFrame [0, 0] [10, 10, 0] true AlecTools_ucs
T_check "snapped A stays where it snapped" (T_near CB_m.row4 [10, 10, 0] and T_near CB_m.row3 [0, 0, 1])
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createPickThree()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [0, 10, 0] true
AlecTools_createClick [0, 0] [0, 0, 10] true
T_check "3 points: UCS" (AlecTools_createSub == undefined and T_near AlecTools_ucs.row1 [0, 1, 0] and T_near AlecTools_ucs.row3 [1, 0, 0] and T_near AlecTools_ucs.row4 [0, 0, 0])
AlecTools_createPickThree()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [10, 0, 0] true
AlecTools_createClick [0, 0] [20, 0, 0] true
T_check "3 points on a line: third not taken" (AlecTools_createSub == #three and AlecTools_createSubPoints.count == 2)
AlecTools_createRightClick()
AlecTools_createResetUcs()
T_check "R: world" (AlecTools_ucs == matrix3 1)
AlecTools_createPickFace()
AlecTools_createClick [3, 3] [0, 0, 0] false
T_check "face pick on nothing: still picking" (AlecTools_createSub == #face and AlecTools_ucs == matrix3 1)
global CB_target = Box width:200 length:200 height:50 pos:[0, 0, -25]
global CB_hit = AlecTools_surfaceAt ((getViewSize()) / 2)
if CB_hit == undefined then T_check "test setup: a face under the view center" false
else
(
	AlecTools_createTrack ((getViewSize()) / 2) [0, 0, 0] false
	T_check "face pick: the face under the mouse outlined" ((AlecTools_createBuildOverlay()).outline.count == 4)
	AlecTools_createTrack [3, 3] [0, 0, 0] false
	T_check "face pick: nothing outlined off the object" ((AlecTools_createBuildOverlay()).outline.count == 0)
	AlecTools_createClick ((getViewSize()) / 2) [0, 0, 0] false
	T_check "face pick: UCS on the face" (AlecTools_createSub == undefined and T_near AlecTools_ucs.row3 (normalize CB_hit[2].dir) and T_near AlecTools_ucs.row4 CB_hit[2].pos)
)
delete CB_target
AlecTools_createResetUcs()
AlecTools_createLeaveSub()
AlecTools_createMoveA()
T_check "move A before A: refused" (AlecTools_createSub == undefined)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createMoveA()
AlecTools_createClick [0, 0] [5, 5, 0] true
T_check "move A" (AlecTools_createSub == undefined and AlecTools_createStep == #height and T_near AlecTools_createFrame.row4 [5, 5, 0])

-- the origin from picks: the middle of 2 clicks, the intersection of 2 lines (before A it sets A, after it moves it)
AlecTools_createReset()
AlecTools_createPickMid()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createTrack [0, 0] [10, 20, 0] true
T_check "M: the middle drawn" ((for p in (AlecTools_createBuildOverlay()).points where classOf p == Array and T_near p[1] [5, 10, 0] collect p).count == 1)
AlecTools_createClick [0, 0] [10, 20, 0] true
T_check "M before A: A in the middle" (AlecTools_createSub == undefined and AlecTools_createStep == #base and T_near AlecTools_createFrame.row4 [5, 10, 0])
AlecTools_createPickCross()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [10, 0, 0] true
AlecTools_createClick [0, 0] [7, -5, 3] true
AlecTools_createClick [0, 0] [17, -5, 3] true
T_check "I: parallel 2nd line, its end not taken" (AlecTools_createSub == #cross and AlecTools_createSubPoints.count == 3)
AlecTools_createClick [0, 0] [7, 5, 3] true
T_check "I after A: A moved to the crossing (middle of the closest points)" (AlecTools_createSub == undefined and AlecTools_createStep == #base and T_near AlecTools_createFrame.row4 [7, 0, 1.5])

-- AutoGrid: only before A
AlecTools_createReset()
AlecTools_createToggleAutoGrid()
T_check "G before A: on" (AlecTools_createOptions.autoGrid == true)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createToggleAutoGrid()
T_check "G after A: refused" (AlecTools_createOptions.autoGrid == true)
AlecTools_createReset()
AlecTools_createToggleAutoGrid()
T_check "G again: off" (AlecTools_createOptions.autoGrid == false)

CB_finish()
