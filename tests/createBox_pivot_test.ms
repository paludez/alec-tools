-- Create Box: a picked pivot is the origin.
fileIn (getFilenamePath (getThisScriptFilename()) + "createBox_common.ms")

-- a picked pivot is the origin: A moves to it, the object stays and sizes grow from the new A
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createTrack [0, 0] [40, 30, 0] true
AlecTools_createSetPivot 1
T_check "picked while drawing the base: A moves, the base stays" (T_near AlecTools_createFrame.row4 [20, 15, 0] and T_near (AlecTools_createBody()).row4 [0, 0, 0] and T_near (AlecTools_createSizeNow()) [40, 30, 0])
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createAnchor [0.5, 0, 0]
AlecTools_createClick [0, 0] [20, 10, 0] true
T_check "edge middle before the base: X grows both ways" (T_near (AlecTools_createSizeNow()) [40, 10, 0] and T_near AlecTools_createFrame.row4 [0, 0, 0])
AlecTools_createTrack [0, 0] [20, 10, 6] true
T_check "edge middle: box around A in X" (CB_spans [-20, 0, 0] [20, 10, 6])
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createClick [0, 0] [40, 30, 10] true
AlecTools_createAnchor [1, 0.5, 1]
T_check "picked on the defined box: it stays, A moves" (CB_spans [0, 0, 0] [40, 30, 10] and T_near AlecTools_createFrame.row4 [40, 15, 10] and AlecTools_createPivot == [0, 0.5, 0])
AlecTools_createType 1 20
T_check "typed X grows from the new origin" (CB_spans [20, 0, 0] [40, 30, 10])
AlecTools_createType 3 5
T_check "top picked: a typed height grows from it into the box" (CB_spans [20, 0, 5] [40, 30, 10])
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createType 3 20
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createAnchor [0, 0, 1]
T_check "top picked with a typed height: the box stays" (CB_spans [0, 0, 0] [40, 30, 20] and AlecTools_createTyped[3] == 20)
AlecTools_createType 3 undefined
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createClick [0, 0] [40, 30, 10] true
AlecTools_createAnchor [0, 0, 0.5]
AlecTools_createType 3 20
T_check "middle height: Z grows both ways" (CB_spans [0, 0, -5] [40, 30, 15])
AlecTools_createSetPivot 1
T_check "B: the box stays, A at the base middle" (CB_spans [0, 0, -5] [40, 30, 15] and T_near AlecTools_createFrame.row4 [20, 15, -5])
AlecTools_createToggleCenter()
T_check "T drops the picked origin" (not AlecTools_createByPivot)
AlecTools_createToggleCenter()
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createAnchor [0, 0, 0.5]
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createTrack [0, 0] [40, 30, 6] true
T_check "middle height before the base: the mouse gives half" (CB_spans [0, 0, -6] [40, 30, 6])
AlecTools_createCancel()

CB_finish()
