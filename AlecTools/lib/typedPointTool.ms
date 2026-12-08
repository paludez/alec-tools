-- The viewport tool of the command-line tools (Polyline, Transform Bar): it starts again after every click (a running tool holds
-- the mouse after its first click, the command line would get none), sends the mouse to the typed points (typedPointOptions.ms)
-- and ends when the command line closes. A tool sets up AlecTools_pt, then calls AlecTools_ptRun with its command line's file.
-- Named to load after typedPointOptions.ms and overlayTool.ms.

global AlecTools_ptToolOn = false         -- startTool running
global AlecTools_ptInToolClick = false    -- during the tool's own click (it returns #stop itself)
global AlecTools_ptRestart = false        -- the tool ended on a click: start it again

-- the command line closed: stop the tool (a tool's own closed() calls it)
fn AlecTools_ptEnd =
(
	AlecTools_pt.running = false
	if AlecTools_ptToolOn and not AlecTools_ptInToolClick do AlecTools_stopTool()
)

fn AlecTools_ptMove viewPt worldPt snapped =
(
	AlecTools_ptTrack viewPt worldPt snapped
	AlecTools_ptShow()
)

fn AlecTools_ptToolClick viewPt worldPt snapped =
(
	AlecTools_ptInToolClick = true
	try (AlecTools_ptClick viewPt worldPt snapped)
	catch (AlecTools_ptInToolClick = false; throw())
	AlecTools_ptInToolClick = false
	if AlecTools_pt.running do (python.import "AlecTools_caddy").tell_open "take_keys"
)

tool AlecTools_ptTool
(
	on start do
	(
		AlecTools_ptToolOn = true
		AlecTools_beginOverlayTool AlecTools_ptDraw undefined
		AlecTools_ptRetrack()
	)
	on freeMove do if not (AlecTools_overCaddy()) do AlecTools_atCursor AlecTools_ptMove worldPoint
	on mouseMove clickno do if not (AlecTools_overCaddy()) do AlecTools_atCursor AlecTools_ptMove worldPoint
	-- first click comes twice (press, release): skip the release
	on mousePoint clickno do if clickno != 2 do
	(
		if AlecTools_caddyClick() == undefined do AlecTools_atCursor AlecTools_ptToolClick worldPoint
		AlecTools_ptRestart = AlecTools_pt.running
		#stop
	)
	on stop do
	(
		AlecTools_ptToolOn = false
		AlecTools_caddyStopAsked = false
		AlecTools_endOverlayTool()
	)
)

-- the tool, started again after each click until the command line closes; it starts once the mouse buttons are up
fn AlecTools_ptLoop =
(
	local caddy = python.import "AlecTools_caddy"
	while AlecTools_pt.running do
	(
		while (caddy.button_down caddy.VK_LBUTTON) or (caddy.button_down caddy.VK_RBUTTON) do sleep 0.01
		AlecTools_ptRestart = false
		startTool AlecTools_ptTool snap:#3D prompt:AlecTools_pt.name
		if AlecTools_pt.running and not AlecTools_ptRestart do AlecTools_ptRightClick()
	)
)

-- the command line (caddy: its .py, relative to tools/) and the tool, until the command line closes. Max's snap marker is hidden
-- while the tool runs: it draws its own
fn AlecTools_ptRun caddy =
(
	AlecTools_runPython caddy
	AlecTools_pt.running = true
	AlecTools_withSnaps AlecTools_ptLoop ownMark:true
	AlecTools_freePick()
	AlecTools_ptLeaveSub()
	AlecTools_pt.overlay = undefined
)
