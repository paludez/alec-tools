-- Shared helpers for Alec Tools. Every lib/*.ms is loaded by AlecTools_load before the macros.

-- our own icons (made by tools/build_icons.ps1), as :/AlecTools/<Macro>.svg, before the macros that name them. Registered from memory, so
-- the file stays free while Max runs; the bytes must outlive the registration and are what takes the old icons out at a reload
python.Execute "
import sys
from PySide6 import QtCore
from pymxs import runtime as rt
if hasattr(sys, 'AlecTools_icons'):
    QtCore.QResource.unregisterResourceData(sys.AlecTools_icons)
with open(rt.AlecTools_path('icons/AlecTools.rcc'), 'rb') as _f:
    sys.AlecTools_icons = _f.read()
if not QtCore.QResource.registerResourceData(sys.AlecTools_icons):
    print('Alec Tools: the icons did not load')
"

-- the Python side: lib/ and every group folder of tools/ go on sys.path once here, so a tool's .py imports AlecTools_caddy or any
-- tools/ module by name; the modules imported by name are reloaded at every load (each after those it imports), so a Reload picks up
-- their changes. A new module imported by name joins this list, or its changes need a Max restart
python.Execute "
import os, sys, importlib
from pymxs import runtime as rt
_tools = rt.AlecTools_path('tools')
_groups = [os.path.join(_tools, _d) for _d in sorted(os.listdir(_tools)) if _d != '__pycache__' and os.path.isdir(os.path.join(_tools, _d))]
for _p in [rt.AlecTools_path('lib')] + _groups:
    if _p not in sys.path:
        sys.path.append(_p)
for _m in ('AlecTools_caddy', 'AlecTools_createCaddy', 'AlecTools_commandBar', 'dimensionStyleRows', 'smeCursor', 'smeWire'):
    if _m in sys.modules:
        importlib.reload(sys.modules[_m])
"

-- the ini of Alec Tools: where the toolbar is docked and where each caddy was left, one section per tool
fn AlecTools_iniFile = (getDir #userScripts) + "/AlecTools.ini"

global AlecTools_tiny = 0.001  -- shorter = no size, no direction

-- set by a right click on a toolbar button just before it runs the macro, read once by AlecTools_wantsOptions
global AlecTools_optionsClick = false

-- true when a macro should open its caddy: Shift held, or the toolbar button was right clicked
fn AlecTools_wantsOptions =
(
	local wanted = keyboard.shiftPressed or AlecTools_optionsClick
	AlecTools_optionsClick = false
	wanted
)

-- the screen rectangle of the active viewport as #(top-left corner, size), in pixels, or undefined (no viewport found).
-- No call gives it: a grid of points over the Max window is tried with viewport.getViewportFromScreenCoord, which for a point
-- on a viewport gives #(panel, viewport index, id, hwnd, point inside the viewport, ...); 100 px steps, smaller than any viewport
fn AlecTools_activeViewRect =
(
	local active = viewport.activeViewport
	local origin = getMAXWindowPos()
	local size = getMAXWindowSize()
	local found = undefined
	for y = origin.y + 50 to origin.y + size.y - 50 by 100 while found == undefined do
		for x = origin.x + 50 to origin.x + size.x - 50 by 100 while found == undefined do
		(
			local r = viewport.getViewportFromScreenCoord [x, y]
			if classOf r == Array and r[2] == active do found = #([x, y] - r[5], getViewSize())
		)
	found
)

-- the Slate Material Editor view named tabName, made when it is not there, opened and active
fn AlecTools_smeView tabName =
(
	if not sme.isOpen() do sme.Open()
	local index = sme.GetViewByName tabName
	if index == 0 do index = sme.CreateView tabName
	sme.activeView = index
	sme.GetView index
)

-- the section of the Qt caddy that is open (lib/AlecTools_caddy.py sets it), "" when none
global AlecTools_caddyOpen = ""

-- closes the Qt caddy that is open, so its preview is undone (its closed()) before a tool starts a new one
fn AlecTools_closeCaddy =
(
	python.Execute "import AlecTools_caddy\nAlecTools_caddy.close_all()"
)

-- a tag in the active viewport while a tool waits for a click. It is no caddy: showing it closes none, AlecTools_hidePickTag() removes
-- only the tag, AlecTools_closeCaddy() removes it too. hint is the second line.
fn AlecTools_showPickTag text hint:"right click = cancel" = (python.import "AlecTools_caddy").show_pick_tag text hint

fn AlecTools_hidePickTag = (python.import "AlecTools_caddy").hide_pick_tag()

-- true while the mouse is over an open caddy; a mouse tool ignores its events then
fn AlecTools_overCaddy = (python.import "AlecTools_caddy").over_caddy()

-- a short message in the viewport (2 s)
fn AlecTools_hint text = (python.import "AlecTools_caddy").show_hint text

-- the command panel on Create while a tool rebuilds objects (the Modify tab redraws for every change, which makes it slow);
-- gives the tab it was on, for AlecTools_restorePanel
fn AlecTools_createPanel =
(
	local was = getCommandPanelTaskMode()
	if was != #create do setCommandPanelTaskMode #create
	was
)

fn AlecTools_restorePanel was = if was != undefined and getCommandPanelTaskMode() != was do setCommandPanelTaskMode was

-- true when something is selected; else shows "Select objects first" for 2 s
fn AlecTools_hasSelection =
(
	if selection.count == 0 do AlecTools_hint "Select objects first"
	selection.count > 0
)

-- runs f (a function that picks) with the tag text shown, and takes the tag away after it, also when f stops with an error
fn AlecTools_withPickTag text f hint:"right click = cancel" =
(
	AlecTools_showPickTag text hint:hint
	local result = try (f()) catch (AlecTools_hidePickTag(); throw())
	AlecTools_hidePickTag()
	result
)

-- for a macro that toggles its caddy: closes it when it is the open one, and says so
fn AlecTools_closeIfOpen section =
(
	local isOpen = AlecTools_caddyOpen == section
	if isOpen do AlecTools_closeCaddy()
	isOpen
)

-- shows on the toolbar which caddy's button is pressed, after the Transform Bar's mode changed with its caddy open
fn AlecTools_refreshToolbar = (python.import "AlecTools_caddy").refresh_toolbar()

-- How a macro starts its tool. A macro is compiled before its tool file is loaded, so the call into the file goes through execute.

-- loads tools/<file> and runs call, a line of MAXScript that calls a function of that file
fn AlecTools_runTool file call =
(
	fileIn (AlecTools_path ("tools/" + file))
	execute call
)

fn AlecTools_runPython file = python.ExecuteFile (AlecTools_path ("tools/" + file))

-- a tool whose caddy toggles: pressed again, its open caddy (section) closes; otherwise fnName runs with showCaddy: true when Shift
-- is held or the toolbar button was right clicked (read first, before the file loads)
fn AlecTools_runCaddyTool section file fnName =
(
	local showCaddy = AlecTools_wantsOptions()
	if not (AlecTools_closeIfOpen section) do AlecTools_runTool file (fnName + " showCaddy:" + showCaddy as string)
)

-- a tool that is its own caddy (no options): pressed again, it closes
fn AlecTools_toggleTool section file call = if not (AlecTools_closeIfOpen section) do AlecTools_runTool file call

-- a tool with modes, one macro each (Transform Bar; its caddy in MODE_MACROS of lib/AlecTools_caddy.py): with its caddy open,
-- <prefix>_switch #mode switches to mode (false: already in it, the caddy closes); else <prefix>_run #mode starts it
fn AlecTools_toggleModeTool section file prefix mode =
	if AlecTools_caddyOpen != section then AlecTools_runTool file (prefix + "_run #" + mode)
	else if not (execute (prefix + "_switch #" + mode)) do AlecTools_closeCaddy()

-- Move, Rotate, Scale, Transform Popup and Material Create give way to each other (SWITCH_MACROS in lib/AlecTools_caddy.py): pressed again,
-- the tool's own caddy closes (cancelled); otherwise the one of the group that is open is accepted first, its change kept, and the tool
-- starts. file is a .py (the tool is its own caddy) or a .ms that call runs. Its shortcut is learned for the open caddy to recognise
fn AlecTools_switchTool section file call =
(
	(python.import "AlecTools_caddy").note_shortcut section
	if not (AlecTools_closeIfOpen section) do
	(
		(python.import "AlecTools_caddy").accept_group()
		if matchPattern file pattern:"*.py" then AlecTools_runPython file else AlecTools_runTool file call
	)
)

-- the rubber band and marker put back as AlecTools_withSnaps found them
fn AlecTools_restoreSnaps was = (snapMode.displayRubberBand = was[1]; snapMode.display = was[2])

-- runs f (a function that picks or starts a tool) with Max's snap rubber band off, and puts it back after, also when f stops with
-- an error. The snap toggle stays Max's (S): off stays off. ownMark: Max's snap marker hidden too, for a tool that draws its own
-- (overlay snap): Max's marker can sit on another snap than the point the tool gets (a vertex caught, the marker on the middle of an edge)
fn AlecTools_withSnaps f ownMark:false =
(
	local was = #(snapMode.displayRubberBand, snapMode.display)
	-- Max's own rubber band would draw a line from the first picked point to the mouse, over the tool's own lines
	snapMode.displayRubberBand = false
	if ownMark do snapMode.display = false
	local result = try (f()) catch (AlecTools_restoreSnaps was; throw())
	AlecTools_restoreSnaps was
	result
)

global AlecTools_snapsWere = undefined -- the snap toggle before a pick on the real mouse turned it off

-- a pick on the real mouse: snaps off until AlecTools_snapsBack
fn AlecTools_snapsOff =
(
	if AlecTools_snapsWere == undefined do AlecTools_snapsWere = snapMode.active
	snapMode.active = false
)

fn AlecTools_snapsBack =
(
	if AlecTools_snapsWere != undefined do snapMode.active = AlecTools_snapsWere
	AlecTools_snapsWere = undefined
)

global AlecTools_snapHeld = #()            -- #(node, isFrozen, showFrozenInGray) of the nodes kept out of the snaps
global AlecTools_snapFrozenWas = undefined -- Max's Snap to Frozen Objects before them

-- nodes that follow the mouse kept out of the snaps (else the snap catches their own points under the cursor and holds them):
-- frozen, not drawn gray, Snap to Frozen off; still selected and movable by a script. A node already kept is skipped
fn AlecTools_keepFromSnaps nodes =
(
	if AlecTools_snapFrozenWas == undefined do AlecTools_snapFrozenWas = snapMode.toFrozen
	snapMode.toFrozen = false
	local held = for h in AlecTools_snapHeld collect h[1]
	with undo off for n in nodes where isValidNode n and (findItem held n) == 0 do
	(
		append AlecTools_snapHeld #(n, n.isFrozen, n.showFrozenInGray)
		n.showFrozenInGray = false
		n.isFrozen = true
	)
)

-- the nodes AlecTools_keepFromSnaps kept given back to the snaps, as they were
fn AlecTools_releaseSnaps =
(
	with undo off for h in AlecTools_snapHeld where isValidNode h[1] do
	(
		h[1].isFrozen = h[2]
		h[1].showFrozenInGray = h[3]
	)
	AlecTools_snapHeld = #()
	if AlecTools_snapFrozenWas != undefined do snapMode.toFrozen = AlecTools_snapFrozenWas
	AlecTools_snapFrozenWas = undefined
)

-- in a tool's handler: the snap that caught the mouse, undefined for none. A tool's viewPoint and worldPoint are moved onto the snap,
-- also onto one far from the cursor (snapMode.hit still true), so only a snap within the snap radius of the real cursor (mouse.pos)
-- counts; a tool's rays start at mouse.pos, not viewPoint. p is the tool's worldPoint: snapMode.worldHitpoint can hold another vertex
fn AlecTools_snapPoint p =
(
	if snapMode.hit == true do
	(
		gw.setTransform (matrix3 1)
		local s = gw.transPoint p
		if distance [s.x, s.y] mouse.pos <= snapMode.snapRadius then p
	)
)

-- where the screen ray at viewPt meets the plane through o with normal n; undefined when the view looks along it or the plane is behind
fn AlecTools_rayOnPlane viewPt o n =
(
	local r = mapScreenToWorldRay viewPt
	local den = dot r.dir n
	local t = if abs den < 1e-6 then -1 else (dot (o - r.pos) n) / den
	if t > 0 then r.pos + r.dir * t
)

-- the point on the construction plane under the real cursor, or p when there is none
fn AlecTools_cursorOnPlane p =
(
	local cp = getCPTM()
	local q = AlecTools_rayOnPlane mouse.pos cp.row4 cp.row3
	if q == undefined then p else q
)

fn AlecTools_worldFromSnap w p = if w != undefined then w else if snapMode.hit == true then AlecTools_cursorOnPlane p else p

-- in a tool's handler: the point it works with for its worldPoint p, the snap near the cursor, else the cursor on the
-- construction plane when Max moved p onto a snap far from it, else p
fn AlecTools_snappedWorld p = AlecTools_worldFromSnap (AlecTools_snapPoint p) p

-- in a tool's handler: f viewPt worldPt snapped for its worldPoint p, the snap looked up once; gives what f gives
fn AlecTools_atCursor f p =
(
	local w = AlecTools_snapPoint p
	f mouse.pos (AlecTools_worldFromSnap w p) (w != undefined)
)


-- the renderers installed on this machine (the work laptop may lack one)
fn AlecTools_hasVRay = VRayMtl != undefined
fn AlecTools_hasArnold = Arnold_Light != undefined

-- what goes into a slot to connect this map: a map with several outputs (Uber Bitmap has 7) through a node for its first output, the way
-- Max connects it itself. Set directly it works in the slot but the Slate view shows no link to it
fn AlecTools_mapOutput item =
(
	if isProperty item #numIMultipleOutputChannels and item.numIMultipleOutputChannels > 1 then
	(
		local channel = MultiOutputChannelTexmapToTexmap()
		channel.sourceMap = item
		channel.outputChannelIndex = 1
		channel
	)
	else item
)

-- the map behind a channel node made by AlecTools_mapOutput, or the map itself
fn AlecTools_mapSource m = if classOf m == MultiOutputChannelTexmapToTexmap and m.sourceMap != undefined then m.sourceMap else m

fn AlecTools_isUberBitmap m = classOf m == OSLMap and matchPattern m.OSLShaderName pattern:"UberBitmap*"

-- one line in Max's prompt, the tool's name as on its button in front: 3 s, an error 5 s. Gives the line
fn AlecTools_say name text error:false =
(
	local line = name + ": " + text
	displayTempPrompt line (if error then 5000 else 3000)
	line
)

-- the end of a batch tool (the converters): the summary in the Listener with one indented line per detail, and in the prompt
fn AlecTools_report name summary details =
(
	format "%: %\n" name summary
	for line in details do format "  %\n" line
	AlecTools_say name (summary + " (details in the Listener)") error:true
)
