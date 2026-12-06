-- The UCS shared by every tool that draws in one (the create tools in lib/shapes.ms, Create - Polyline): kept for this Max session
-- (until Alec Tools reloads), World at first; F a face, D 3 points, R world. The drawing plane is Top, Front or Left of the UCS: the
-- UCS stays, its axes and coordinates too, only the plane turns. Frames are matrix3: axes in rows 1-3, origin in row4.
-- Loads after common.ms and nodes.ms and before shapes.ms, which calls it (lib files load in file-name order, folders included).

global AlecTools_ucs = matrix3 1       -- the UCS
global AlecTools_ucsKind = #world      -- what set it: #world #face #three #axis
global AlecTools_ucsPlane = #top       -- the drawing plane in it, Top again when a tool starts: #top its XY, #front its XZ (seen from -Y), #left its YZ (seen from -X)
global AlecTools_ucsGridColor = color 80 80 80    -- the drawing plane's grid, faint
global AlecTools_ucsGridCells = 3                  -- grid cells on a side

fn AlecTools_ucsSet m kind =
(
	AlecTools_ucs = m
	AlecTools_ucsKind = kind
)

fn AlecTools_ucsSetPlane kind = AlecTools_ucsPlane = kind

-- the drawing plane's frame, through a point (undefined: the UCS origin): its X, Y in the plane, Z its normal, as Max's views
fn AlecTools_ucsDrawFrame through:undefined =
(
	local u = AlecTools_ucs
	local o = if through == undefined then u.row4 else through
	case AlecTools_ucsPlane of
	(
		#front: matrix3 u.row1 u.row3 -u.row2 o
		#left: matrix3 -u.row2 u.row3 -u.row1 o
		default: matrix3 u.row1 u.row2 u.row3 o
	)
)

-- the UCS whose drawing plane is frame m (back from AlecTools_ucsDrawFrame)
fn AlecTools_ucsFromDraw m = case AlecTools_ucsPlane of
(
	#front: matrix3 m.row1 -m.row3 m.row2 m.row4
	#left: matrix3 -m.row3 -m.row1 m.row2 m.row4
	default: copy m
)

-- v made perpendicular to n, normalized; undefined if v is along n
fn AlecTools_ucsOrth v n =
(
	local p = v - n * (dot v n)
	if length p < AlecTools_tiny then undefined else normalize p
)

-- axes with axis i set to d; the others turn as little as possible, right-handed
fn AlecTools_ucsWithAxis axes i d =
(
	d = normalize d
	local x = axes[1]
	local y = axes[2]
	local z = axes[3]
	case i of
	(
		1: (
			x = d
			z = AlecTools_ucsOrth z x
			if z == undefined then (y = AlecTools_ucsOrth y x; z = cross x y) else y = cross z x
		)
		2: (
			y = d
			z = AlecTools_ucsOrth z y
			if z == undefined then (x = AlecTools_ucsOrth x y; z = cross x y) else x = cross y z
		)
		3: (
			z = d
			x = AlecTools_ucsOrth x z
			if x == undefined then (y = AlecTools_ucsOrth y z; x = cross y z) else y = cross z x
		)
	)
	#(x, y, z)
)

fn AlecTools_ucsAxesOf m = #(m.row1, m.row2, m.row3)

fn AlecTools_ucsFrameOf axes origin = matrix3 axes[1] axes[2] axes[3] origin

-- F: the UCS on a face hit (AlecTools_surfaceAt): its axes turned onto the face's normal, origin at the hit
fn AlecTools_ucsFaceFrame hit = AlecTools_ucsFrameOf (AlecTools_ucsWithAxis (AlecTools_ucsAxesOf AlecTools_ucs) 3 hit[2].dir) hit[2].pos

-- p projected onto the frame's XY plane
fn AlecTools_ucsOntoPlane p frame = p - frame.row3 * (dot (p - frame.row4) frame.row3)

-- the mouse on the frame's XY plane: snapped point projected, else the ray hit
fn AlecTools_ucsPlanePoint frame viewPt worldPt snapped =
(
	local hit = if snapped then undefined else AlecTools_rayOnPlane viewPt frame.row4 frame.row3
	if hit == undefined then AlecTools_ucsOntoPlane worldPt frame else hit
)

-- a round grid step near w: 1, 2 or 5 times a power of 10
fn AlecTools_ucsGridStep w =
(
	local e = 10.0 ^ (floor (log10 w))
	local f = w / e
	e * (if f < 2 then 1 else if f < 5 then 2 else 5)
)

-- the drawing plane shown as a small grid (as Max's AutoGrid): frame's XY, its lines on whole steps from its origin, the cells
-- around the one p is in; drawn now, in a redraw callback
fn AlecTools_drawPlaneGrid frame p =
(
	local x = frame.row1
	local y = frame.row2
	local o = frame.row4
	local step = AlecTools_ucsGridStep ((gw.getVPWorldWidth p) / 27)
	local n = AlecTools_ucsGridCells
	local i0 = (floor ((dot (p - o) x) / step)) - (n - 1) / 2
	local j0 = (floor ((dot (p - o) y) / step)) - (n - 1) / 2
	gw.setTransform (matrix3 1)
	gw.setColor #line AlecTools_ucsGridColor
	for k = 0 to n do
	(
		local a = o + x * ((i0 + k) * step)
		local b = o + y * ((j0 + k) * step)
		gw.polyline #(a + y * (j0 * step), a + y * ((j0 + n) * step)) false
		gw.polyline #(b + x * (i0 * step), b + x * ((i0 + n) * step)) false
	)
)
