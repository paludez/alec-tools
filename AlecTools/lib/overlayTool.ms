-- Start and end of a viewport tool (Measure*, Measure Angle, Create Box): its drawing callback, its Ctrl watcher (lib/ctrlKey.ms; a tool with a
-- Ctrl switch calls AlecTools_ctrlSeen() first thing in its freeMove and mouseMove), and a click of the running tool on a caddy.
-- One tool runs at a time; the running one's callback is kept here, so AlecTools_load can end it before the purge orphans it.

global AlecTools_toolDraw = undefined
-- the screen point of the last hover that cast a ray into the scene
global AlecTools_lastHover = undefined

-- true when the mouse has moved at least 2 pixels since the last hover that counted: the tools that cast a ray into the scene
-- on every move skip the moves too small to change what is under the mouse
fn AlecTools_hoverMoved p =
(
	local moved = AlecTools_lastHover == undefined or distance p AlecTools_lastHover >= 2
	if moved do AlecTools_lastHover = p
	moved
)

fn AlecTools_endOverlayTool =
(
	AlecTools_stopWatchCtrl()
	if AlecTools_toolDraw != undefined do unregisterRedrawViewsCallback AlecTools_toolDraw
	AlecTools_toolDraw = undefined
	redrawViews()
)

-- ctrlAction undefined = the tool has no Ctrl switch
fn AlecTools_beginOverlayTool drawFn ctrlAction =
(
	AlecTools_endOverlayTool()
	AlecTools_lastHover = undefined
	AlecTools_readSnapStyle()
	AlecTools_toolDraw = drawFn
	registerRedrawViewsCallback drawFn
	if ctrlAction != undefined do AlecTools_watchCtrl ctrlAction
)

-- true while a running tool hands a click on the caddy on (AlecTools_caddyClick); a stop asked then waits for the tool's #stop
global AlecTools_inCaddyClick = false
global AlecTools_caddyStopAsked = false

-- ends the running tool from outside by switching to the Select command (stopTool did not end it); inside the tool's own click on
-- the caddy the tool returns #stop instead
fn AlecTools_stopTool = if AlecTools_inCaddyClick then AlecTools_caddyStopAsked = true else max select

-- a click of a running tool on the caddy (the tool holds the mouse) clicks the caddy's button there. Gives undefined when the click
-- was not on the caddy, #stop when that button asked the tool to stop (an option changed, the caddy closed), else #done
fn AlecTools_caddyClick =
(
	if not (AlecTools_overCaddy()) then undefined
	else
	(
		AlecTools_inCaddyClick = true
		try ((python.import "AlecTools_caddy").click_caddy()) catch (AlecTools_inCaddyClick = false; throw())
		AlecTools_inCaddyClick = false
		if AlecTools_caddyStopAsked then #stop else #done
	)
)
