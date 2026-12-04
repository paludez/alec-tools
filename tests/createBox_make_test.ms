-- Create Box: the facts it relies on, the axes, the Box made, the mouse on the plane.
fileIn (getFilenamePath (getThisScriptFilename()) + "createBox_common.ms")

-- facts the tool relies on
T_check "snapMode.hit, snapMode.display exist" (isProperty snapMode #hit and isProperty snapMode #display)
T_check "getCPTM gives a matrix" (classOf (getCPTM()) == Matrix3)
T_check "macro icon exists" ((CB_py "cb_icon()") == true)
global CB_ray = mapScreenToWorldRay (CB_screen [30, -20, 10])
T_check "screen point of a world point is where the mouse ray goes" (length (cross CB_ray.dir ([30, -20, 10] - CB_ray.pos)) < 1)

-- axes: the picked one exact, all three unit, perpendicular, right-handed
global CB_axes0 = #([1, 0, 0], [0, 1, 0], [0, 0, 1])
for i = 1 to 3 do for d in #([1, 1, 0], [0, 0, 1], [1, 0, 0], [0.3, -2, 5]) do
(
	local a = AlecTools_createWithAxis CB_axes0 i d
	local tl = "withAxis " + i as string + " " + d as string
	T_check (tl + " picked axis exact") (T_near a[i] (normalize d))
	T_check (tl + " orthonormal") (abs (dot a[1] a[2]) < 1e-4 and abs (dot a[2] a[3]) < 1e-4 and abs (dot a[1] a[3]) < 1e-4 and abs (length a[1] - 1) < 1e-4 and abs (length a[2] - 1) < 1e-4)
	T_check (tl + " right-handed") (T_near (cross a[1] a[2]) a[3])
)

AlecTools_createShapes = AlecCreateBox_shapes()
AlecTools_createShape = AlecTools_createShapes[1]
T_check "pivot places: 9 on each of 3 levels" ((AlecTools_createShape.pivotFracs()).count == 27 and findItem (AlecTools_createShape.pivotFracs()) [0.5, 0.5, 0.5] > 0)
T_check "pivot places: a Plane has no center" (findItem (AlecTools_createShapes[2].pivotFracs()) [0.5, 0.5, 0.5] == 0)
AlecTools_createReset()

-- the Box made: parametric, sizes, place, negative directions, pivots
global CB_frame = matrix3 [1, 0, 0] [0, 1, 0] [0, 0, 1] [10, 20, 0]
global CB_b = AlecTools_createMake CB_frame [-30, 40, -10]
T_check "make: a Box" (classOf CB_b == Box)
T_check "make: sizes" (CB_b.width == 30 and CB_b.length == 40 and CB_b.height == -10)
T_check "make: pivot at the base middle" (T_near CB_b.pos [-5, 40, 0])
global CB_bb = CB_bounds CB_b (matrix3 1)
T_check "make: bounds" (T_near CB_bb[1] [-20, 20, -10] and T_near CB_bb[2] [10, 60, 0])
delete CB_b
AlecTools_createPivot = [0.5, 0.5, 0.5]
CB_b = AlecTools_createMake CB_frame [-30, 40, -10]
T_check "make center: pivot, still a Box" (T_near CB_b.pos [-5, 40, -5] and classOf CB_b == Box)
CB_bb = CB_bounds CB_b (matrix3 1)
T_check "make center: bounds unchanged" (T_near CB_bb[1] [-20, 20, -10] and T_near CB_bb[2] [10, 60, 0])
delete CB_b
global CB_axesR = AlecTools_createWithAxis CB_axes0 1 [1, 1, 0.5]
global CB_frameR = matrix3 CB_axesR[1] CB_axesR[2] CB_axesR[3] [5, 5, 5]
AlecTools_createPivot = [1, 1, 1]
CB_b = AlecTools_createMake CB_frameR [30, -40, 10]
CB_bb = CB_bounds CB_b CB_frameR
T_check "make rotated: bounds in its frame" (T_near CB_bb[1] [0, -40, 0] and T_near CB_bb[2] [30, 0, 10])
T_check "make rotated: pivot at the corner" (T_near CB_b.pos ([30, -40, 10] * CB_frameR))
T_check "make rotated: axes" (T_near CB_b.transform.row1 CB_axesR[1] and T_near CB_b.transform.row3 CB_axesR[3])
delete CB_b
AlecCreateBox_segs = #(2, 3, 4)
AlecTools_createPivot = [0.5, 0.5, 0]
CB_b = AlecTools_createMake CB_frame [10, 10, 10]
T_check "make: segments" (CB_b.widthsegs == 2 and CB_b.lengthsegs == 3 and CB_b.heightsegs == 4)
delete CB_b
AlecCreateBox_segs = #(1, 1, 1)

-- the mouse on the plane, the height
global CB_plane = matrix3 [1, 0, 0] [0, 1, 0] [0, 0, 1] [0, 0, 10]
global CB_p = AlecTools_createPlanePoint CB_plane ((getViewSize()) / 2) [0, 0, 0] false
T_check "planePoint: ray meets the plane" (abs (CB_p.z - 10) < 0.01)
T_check "planePoint: snapped point moved onto it" (T_near (AlecTools_createPlanePoint CB_plane [0, 0] [5, 5, 30] true) [5, 5, 10])
T_check "heightAt: snapped" (abs ((AlecTools_createHeightAt CB_plane [10, 10, 0] [0, 0] [0, 0, 25] true) - 15) < 0.01)

CB_finish()
