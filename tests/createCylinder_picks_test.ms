-- Create Cylinder: lines under the mouse, a picked side point as the origin.
fileIn (getFilenamePath (getThisScriptFilename()) + "createCylinder_common.ms")

-- lines under the mouse: an edge of Editable Poly and of an Edit Poly modifier, straight spline segments
global CC_edgeAt = fn edgeAt node =
(
	select node
	max zoomext sel
	clearSelection()
	completeRedraw()
	AlecTools_freePick()
	local e = AlecTools_lineAt (CC_screen [0, -19.9, 20]) 10
	e != undefined and ((T_near e[1] [-20, -20, 20] and T_near e[2] [20, -20, 20]) or (T_near e[2] [-20, -20, 20] and T_near e[1] [20, -20, 20]))
)
global CC_box = Box length:40 width:40 height:20
convertToPoly CC_box
T_check "edge under the mouse: Editable Poly" (CC_edgeAt CC_box)
T_check "far from an edge: none" (AlecTools_lineAt (CC_screen [0, 0, 20]) 10 == undefined)
delete CC_box
CC_box = Box length:40 width:40 height:20
addModifier CC_box (Edit_Poly())
T_check "edge under the mouse: Edit Poly modifier" (CC_edgeAt CC_box)
delete CC_box
global CC_sp = SplineShape()
addNewSpline CC_sp
addKnot CC_sp 1 #corner #line [0, 0, 0]
addKnot CC_sp 1 #corner #line [30, 0, 0]
addKnot CC_sp 1 #smooth #curve [30, 20, 0]
addKnot CC_sp 1 #smooth #curve [0, 40, 0]
addKnot CC_sp 1 #smooth #curve [-20, 10, 0]
updateShape CC_sp
move CC_sp [0, 0, 5]
AlecTools_freePick()
global CC_segs = AlecTools_splineLines()
T_check "spline: the straight segments, world" (CC_segs.count == 2 and T_near CC_segs[1][1] [0, 0, 5] and T_near CC_segs[1][2] [30, 0, 5] and T_near CC_segs[2][2] [30, 20, 5])
delete CC_sp
AlecTools_freePick()

-- a picked side point is the origin: the cylinder stays, a typed radius grows from it
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [10, 0, 0] true
AlecTools_createClick [0, 0] [10, 0, 20] true
AlecTools_createAnchor [1, 0.5, 0]
T_check "side picked: A on it, the cylinder stays" (T_near AlecTools_createFrame.row4 [10, 0, 0] and T_near (AlecTools_createBody()).row4 [0, 0, 0])
AlecTools_createType 1 5
T_check "side origin: typed radius grows from it" (T_near (AlecTools_createBody()).row4 [5, 0, 0])
AlecTools_createType 1 undefined
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createAnchor [1, 0.5, 0]
AlecTools_createTrack [0, 0] [-20, 0, 0] true
T_check "side origin before the base: the mouse gives the diameter" (T_near (AlecTools_createSizeNow()) [10, 0, 0] and T_near (AlecTools_createBody()).row4 [-10, 0, 0])
AlecTools_createClick [0, 0] [-20, 0, 0] true
T_check "side origin: A stays on the side after the click" (AlecTools_createStep == #height and T_near AlecTools_createFrame.row4 [0, 0, 0])
AlecTools_createCancel()

CC_finish()
