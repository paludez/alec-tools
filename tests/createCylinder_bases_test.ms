-- Create Cylinder: the base modes 2P, 3P, TTR, TTT.
fileIn (getFilenamePath (getThisScriptFilename()) + "createCylinder_common.ms")

-- 2P (shown as a diameter, O): A and the second click are the ends of a diameter; A moves to the center
AlecTools_createReset()
AlecTools_createOptions.diameter = true
AlecTools_createOptions.baseMode = #twoP
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createTrack [0, 0] [0, 20, 0] true
T_check "diameter: radius half the distance" (T_near (AlecTools_createSizeNow()) [10, 0, 0])
T_check "diameter: drawn around the middle, A kept" (T_near (AlecTools_createBody()).row4 [0, 10, 0] and T_near AlecTools_createFrame.row4 [0, 0, 0])
AlecTools_createClick [0, 0] [0, 20, 0] true
T_check "diameter: A at the center after the click" (AlecTools_createStep == #height and T_near AlecTools_createFrame.row4 [0, 10, 0] and AlecTools_createShift == [0, 0, 0])
AlecTools_createType 2 5
AlecTools_createEnter()
AlecTools_createEnter()
CC_made = selection[1]
T_check "diameter: cylinder made on the diameter" (CC_made != undefined and CC_made.radius == 10 and CC_made.height == 5 and T_near CC_made.pos [0, 10, 0])
if CC_made != undefined do delete CC_made
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createType 1 30
AlecTools_createTrack [0, 0] [-50, 0, 0] true
T_check "typed diameter: radius 15 toward the mouse" (T_near (AlecTools_createSizeNow()) [15, 0, 0] and T_near (AlecTools_createBody()).row4 [-15, 0, 0])
T_check "typed diameter: the box shows the diameter" ((AlecTools_createShape.fieldValues (AlecTools_createSizeNow()))[1] == 30)
AlecTools_createRightClick()

-- 2P changed to Center in the radius step: no shift left, the radius from A
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createTrack [0, 0] [20, 0, 0] true
AlecTools_createSetBase #center
T_check "Center in the radius step: centered on A, radius 20" (AlecTools_createShift == [0, 0, 0] and T_near (AlecTools_createBody()).row4 [0, 0, 0] and T_near (AlecTools_createSizeNow()) [20, 0, 0])
AlecTools_createClick [0, 0] [20, 0, 0] true
T_check "Center: A stays the center after the click" (T_near AlecTools_createFrame.row4 [0, 0, 0])
AlecTools_createType 2 -10
T_check "H typed negative goes down" (T_near (AlecTools_createSizeNow()) [20, -10, 0])
AlecTools_createRightClick()
AlecTools_createOptions.diameter = false

-- the circle through 3 points
global CC_c3 = AlecTools_circle3P [0, 0, 0] [10, 0, 0] [0, 10, 10]
T_check "circle3P: center, radius, normal" (CC_c3 != undefined and T_near CC_c3[1] [5, 5, 5] and abs (CC_c3[2] - sqrt 75) < 0.001 and T_near CC_c3[3] (normalize [0, -1, 1]))
T_check "circle3P: none on one line" (AlecTools_circle3P [0, 0, 0] [10, 0, 0] [25, 0, 0] == undefined)

-- 3P: A and 2 more points, the cylinder in their plane
AlecTools_createReset()
AlecTools_createOptions.baseMode = #threeP
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createEnter()
T_check "3P: Enter before the points does nothing" (AlecTools_createStep == #base)
AlecTools_createSetPivot 1
T_check "3P: no pivot before the 3 points" (not AlecTools_createByPivot)
AlecTools_createTrack [0, 0] [20, 0, 0] true
T_check "3P, 2 points: the circle on their diameter" (T_near (AlecTools_createSizeNow()) [10, 0, 0] and T_near (AlecTools_createBody()).row4 [10, 0, 0])
AlecTools_createClick [0, 0] [10, 0, 0] true
T_check "3P: second point taken" (AlecTools_createStep == #base and AlecTools_createBasePoints.count == 1)
AlecTools_createTrack [0, 0] [25, 0, 0] true
T_check "3P: on one line, no circle" ((AlecTools_createSizeNow()).x == 0)
AlecTools_createClick [0, 0] [25, 0, 0] true
T_check "3P: a click on one line is not taken" (AlecTools_createStep == #base)
AlecTools_createTrack [0, 0] [0, 10, 10] true
T_check "3P: the circle through the 3, in their plane" (abs ((AlecTools_createSizeNow()).x - sqrt 75) < 0.001 and T_near (AlecTools_createBody()).row4 [5, 5, 5] and T_near (AlecTools_createBody()).row3 (normalize [0, -1, 1]))
T_check "3P: drawn with its points" ((AlecTools_createBuildOverlay()).points.count >= 2)
AlecTools_createClick [0, 0] [0, 10, 10] true
T_check "3P: A at the center, height step" (AlecTools_createStep == #height and T_near AlecTools_createFrame.row4 [5, 5, 5] and AlecTools_createBasePoints.count == 0 and AlecTools_createCircle == undefined)
AlecTools_createType 2 5
AlecTools_createEnter()
AlecTools_createEnter()
CC_made = selection[1]
T_check "3P: cylinder made in the plane" (CC_made != undefined and abs (CC_made.radius - sqrt 75) < 0.001 and T_near CC_made.pos [5, 5, 5] and T_near (normalize CC_made.transform.row3) (normalize [0, -1, 1]))
if CC_made != undefined do delete CC_made
AlecTools_createOptions.baseMode = #center

-- tangent circles: the X and Y axes, 2 parallel lines, a 3-4-5 triangle
global CC_lx = AlecTools_lineEq [0, 0, 0] [10, 0, 0]
global CC_ly = AlecTools_lineEq [0, 0, 0] [0, 10, 0]
global CC_t = AlecTools_circleTanTwo CC_lx CC_ly [3, 5, 0] undefined
T_check "TTR from the mouse: on the bisector" (CC_t != undefined and T_near CC_t[1] [4, 4, 0] and abs (CC_t[2] - 4) < 0.001)
CC_t = AlecTools_circleTanTwo CC_lx CC_ly [3, 5, 0] 2
T_check "TTR typed 2: in the mouse's corner" (CC_t != undefined and T_near CC_t[1] [2, 2, 0] and CC_t[2] == 2)
CC_t = AlecTools_circleTanTwo CC_lx CC_ly [-3, 5, 0] 2
T_check "TTR typed 2: the other corner" (CC_t != undefined and T_near CC_t[1] [-2, 2, 0])
CC_t = AlecTools_circleTanTwo CC_lx (AlecTools_lineEq [0, 10, 0] [10, 10, 0]) [7, 3, 0] 2
T_check "TTR parallel: half the gap, the mouse slides it" (CC_t != undefined and T_near CC_t[1] [7, 5, 0] and abs (CC_t[2] - 5) < 0.001)
global CC_hyp = AlecTools_lineEq [4, 0, 0] [0, 3, 0]
CC_t = AlecTools_circleTanThree CC_lx CC_ly CC_hyp [1.2, 0.8, 0]
T_check "TTT: the incircle of 3-4-5" (CC_t != undefined and T_near CC_t[1] [1, 1, 0] and abs (CC_t[2] - 1) < 0.001)
CC_t = AlecTools_circleTanThree CC_lx CC_ly CC_hyp [6, 6, 0]
T_check "TTT: the escribed circle the mouse is in" (CC_t != undefined and T_near CC_t[1] [6, 6, 0] and abs (CC_t[2] - 6) < 0.001)

-- TTR: 2 lines of 2 clicks (no edge under the mouse in an empty scene), the radius from the mouse, then typed
global CC_lines2 = fn lines2 =
(
	for p in #([0, 0, 0], [10, 0, 0], [0, 0, 0], [0, 10, 0]) do AlecTools_createClick [0, 0] p true
)
AlecTools_createReset()
AlecTools_createOptions.baseMode = #ttr
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
T_check "TTR: the first point of a line" (AlecTools_createStep == #corner and AlecTools_createLinePoint != undefined)
AlecTools_createRightClick()
T_check "TTR: right click drops it, the tool goes on" (AlecTools_createRunning and AlecTools_createLinePoint == undefined)
AlecTools_createPickMid()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [4, 0, 0] true
T_check "TTR: no origin from M" (AlecTools_createStep == #corner)
CC_lines2()
T_check "TTR: 2 lines, base step" (AlecTools_createStep == #base and AlecTools_createLines.count == 2)
AlecTools_createTrack [0, 0] [3, 5, 0] true
T_check "TTR: radius from the mouse" (T_near (AlecTools_createSizeNow()) [4, 0, 0] and T_near (AlecTools_createBody()).row4 [4, 4, 0])
T_check "TTR: the lines drawn" ((AlecTools_createBuildOverlay()).lines.count > 50)
AlecTools_createSetPivot 2
T_check "TTR: no pivot before the circle" (not AlecTools_createByPivot)
AlecTools_createType 1 2
T_check "TTR: typed radius in the mouse's corner" (T_near (AlecTools_createSizeNow()) [2, 0, 0] and T_near (AlecTools_createBody()).row4 [2, 2, 0])
AlecTools_createType 1 undefined
AlecTools_createClick [0, 0] [3, 5, 0] true
T_check "TTR: the circle set, height step" (AlecTools_createStep == #height and T_near AlecTools_createFrame.row4 [4, 4, 0] and AlecTools_createLines.count == 0)
AlecTools_createType 2 5
AlecTools_createEnter()
AlecTools_createEnter()
CC_made = selection[1]
T_check "TTR: cylinder made" (CC_made != undefined and abs (CC_made.radius - 4) < 0.001 and T_near CC_made.pos [4, 4, 0])
if CC_made != undefined do delete CC_made

-- TTT on a Circle, then T back to Center starts again
AlecTools_createShape = AlecTools_createShapes[3]
AlecTools_createReset()
AlecTools_createOptions.baseMode = #ttt
AlecTools_createRunning = true
CC_lines2()
T_check "TTT: 2 lines, still picking" (AlecTools_createStep == #corner and AlecTools_createLines.count == 2)
AlecTools_createClick [0, 0] [4, 0, 0] true
AlecTools_createClick [0, 0] [0, 3, 0] true
AlecTools_createTrack [0, 0] [1.2, 0.8, 0] true
T_check "TTT: the incircle" (T_near (AlecTools_createSizeNow()) [1, 0, 0] and T_near (AlecTools_createBody()).row4 [1, 1, 0])
AlecTools_createClick [0, 0] [1.2, 0.8, 0] true
AlecTools_createEnter()
CC_made = selection[1]
T_check "TTT: circle made" (CC_made != undefined and classOf CC_made == Circle and abs (CC_made.radius - 1) < 0.001 and T_near CC_made.pos [1, 1, 0])
if CC_made != undefined do delete CC_made
AlecTools_createReset()
AlecTools_createRunning = true
CC_lines2()
AlecTools_createSetBase #center
T_check "TTT to Center in the base step: back to the origin step" (AlecTools_createStep == #corner and AlecTools_createLines.count == 0 and AlecTools_createFrame == undefined)
AlecTools_createCancel()
AlecTools_createShape = AlecTools_createShapes[1]
AlecTools_createOptions.baseMode = #center

CC_finish()
