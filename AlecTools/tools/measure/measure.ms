-- Measure: the distance between two or more points clicked with snaps, live.
-- While the mouse moves, a line follows it from the last point with its length and the running total.
-- Every fixed segment keeps its line and length in the viewports; the prompt line shows the same numbers.
-- Ctrl switches to Area: the points close into a polygon (a line back to the first point) and its area and perimeter are shown.
-- Right click or Esc ends the command and the lines and texts go from the viewports.

global AlecMeasure_overlay = undefined
-- the color of the total, area and perimeter text: cyan
global AlecMeasure_labelColor = color 0 255 255

fn AlecMeasure_draw = if AlecMeasure_overlay != undefined do AlecTools_drawOverlay AlecMeasure_overlay

-- the sum of the segment lengths of a polyline, closed back to the first point when closed is true
fn AlecMeasure_total points closed:false =
(
	local sum = 0.0
	for i = 2 to points.count do sum += distance points[i - 1] points[i]
	if closed and points.count > 2 do sum += distance points[points.count] points[1]
	sum
)

-- the area of the polygon through the points (in 3D, not only flat on a plane), in square system units
fn AlecMeasure_area points =
(
	local sum = [0, 0, 0]
	for i = 1 to points.count do sum += cross points[i] points[(mod i points.count) as integer + 1]
	(length sum) / 2
)

-- the metric display unit of the scene as #(suffix, size in system units); meters when the display is not metric
fn AlecMeasure_areaUnit =
(
	local name = if units.DisplayType == #Metric then units.MetricType else #Meters
	local suffix = case name of
	(
		#Millimeters: "mm"
		#Centimeters: "cm"
		#Kilometers: "km"
		default: "m"
	)
	#(suffix, units.decodeValue ("1" + suffix))
)

-- an area in the square of the display unit (m2 when the display is not metric), written with 2 decimals
fn AlecMeasure_formatArea a =
(
	local u = AlecMeasure_areaUnit()
	(formattedPrint (a / (u[2] * u[2])) format:".2f") + " " + u[1] + "2"
)

-- the overlay of the points: a line and its length per segment, and the total next to the last point when there are 2 segments or more;
-- in area mode the closing segment too, and the area and perimeter in the middle of the polygon
fn AlecMeasure_buildOverlay points area:false =
(
	local ov = AlecTools_Overlay()
	local segs = for i = 2 to points.count collect #(points[i - 1], points[i])
	if area and points.count > 2 do append segs #(points[points.count], points[1])
	for s in segs do
	(
		append ov.lines s
		append ov.labels #((s[1] + s[2]) / 2, units.formatValue (distance s[1] s[2]))
	)
	if area then
	(
		if points.count > 2 do
			append ov.labels #(AlecTools_average points, "Area: " + AlecMeasure_formatArea (AlecMeasure_area points) + \
				"  Perimeter: " + units.formatValue (AlecMeasure_total points closed:true), [0, 0, 0], AlecMeasure_labelColor)
	)
	else if points.count > 2 do
		append ov.labels #(points[points.count], "Total: " + units.formatValue (AlecMeasure_total points), [18, 26, 0], AlecMeasure_labelColor)
	ov
)

fn AlecMeasure_prompt points area =
(
	local text = "Measure - Distance: " + (if points.count == 0 then "click the first point" else "click point " + (points.count as string))
	if area then
	(
		if points.count > 2 do
			text += ", area " + AlecMeasure_formatArea (AlecMeasure_area points) + ", perimeter " + units.formatValue (AlecMeasure_total points closed:true)
	)
	else if points.count > 1 do
		text += ", last " + units.formatValue (distance points[points.count - 1] points[points.count]) + \
			", total " + units.formatValue (AlecMeasure_total points)
	text + " | " + (if area then "Area" else "Distance") + ", Ctrl = Distance/Area | right click or Esc = end and clear"
)

-- state of the running command, global so the Ctrl watcher (lib/ctrlKey.ms) can redraw it too: the clicked points, the cursor, area mode
global AlecMeasure_fixed = #()
global AlecMeasure_cursor = undefined
global AlecMeasure_areaMode = false
global AlecMeasure_snap = undefined -- where a snap caught the mouse, or undefined

fn AlecMeasure_show =
(
	-- a new array, not copy: copy of an empty array gives OK
	local points = AlecMeasure_fixed + (if AlecMeasure_cursor == undefined then #() else #(AlecMeasure_cursor))
	AlecMeasure_overlay = AlecMeasure_buildOverlay points area:AlecMeasure_areaMode
	AlecMeasure_overlay.points = AlecMeasure_fixed + #()
	AlecMeasure_overlay.snap = AlecMeasure_snap
	replacePrompt (AlecMeasure_prompt points AlecMeasure_areaMode)
	redrawViews()
)

fn AlecMeasure_toggleArea =
(
	AlecMeasure_areaMode = not AlecMeasure_areaMode
	AlecMeasure_show()
)

tool AlecMeasure_tool
(
	on start do
	(
		AlecMeasure_fixed = #()
		AlecMeasure_cursor = undefined
		AlecMeasure_areaMode = false
		AlecMeasure_snap = undefined
		AlecMeasure_overlay = AlecTools_Overlay()
		AlecTools_beginOverlayTool AlecMeasure_draw AlecMeasure_toggleArea
	)
	-- the first click comes twice, on press (1) and on release (2): the release is skipped
	on mousePoint clickno do if clickno != 2 do
	(
		AlecMeasure_cursor = AlecTools_snappedWorld worldPoint
		append AlecMeasure_fixed AlecMeasure_cursor
		AlecMeasure_show()
	)
	fn track =
	(
		AlecTools_ctrlSeen()
		AlecMeasure_snap = AlecTools_snapPoint worldPoint
		if AlecMeasure_fixed.count > 0 do AlecMeasure_cursor = AlecTools_snappedWorld worldPoint
		AlecMeasure_show()
	)
	on freeMove do track()
	on mouseMove clickno do track()
	on stop do
	(
		AlecMeasure_overlay = undefined
		AlecTools_freePick()
		AlecTools_endOverlayTool()
	)
)

fn AlecMeasure_pick = startTool AlecMeasure_tool snap:#3D prompt:(AlecMeasure_prompt #() AlecMeasure_areaMode)

fn AlecMeasure_run =
	AlecTools_withSnaps AlecMeasure_pick ownMark:true
