-- Dimension - Settings: the named styles of the scene (the "Dimension Settings" helper, tools/dimension/dimensionBuild.ms).
-- The caddy (dimensionSettingsCaddy.py) changes a copy of them: New, Rename, Delete, the values of each style, Save as default.
-- OK writes the copy into the helper and rebuilds the dimensions whose style changed, in one undo step; the dimensions of a deleted
-- style go to Standard. Cancel drops the copy, Reset brings it back to the scene's styles. While the caddy is open a viewport tool
-- runs: a left click picks the dimensions that show the copy live (a preview, unrecorded), a right click or Esc is Cancel. The tool
-- holds the mouse, so the caddy pauses it while the mouse is over the caddy and starts it again when the mouse leaves. The selection
-- the picks change goes back as it was when the caddy closes.

fileIn (AlecTools_path "tools/dimension/dimensionBuild.ms")

global AlecDimensionSettings_before           -- the scene's styles when the caddy opened (on top of Standard)
global AlecDimensionSettings_styles           -- the copy being changed: name -> values
global AlecDimensionSettings_origin           -- name in the copy -> its name in the scene ("" for a new one)
global AlecDimensionSettings_shown = #()      -- the dimensions picked in a viewport: they show the copy
global AlecDimensionSettings_running = false  -- the caddy is open with its viewport tool
global AlecDimensionSettings_toolOn = false
global AlecDimensionSettings_pausing = false  -- the tool is stopped by the caddy for a while: no Cancel
global AlecDimensionSettings_selection = #()  -- the selection when the caddy opened
global AlecDimensionSettings_panel            -- the command panel's tab when the caddy opened (Create while it is open)

-- the copy made again from the scene's styles
fn AlecDimensionSettings_copyBefore =
(
	AlecDimensionSettings_styles = Dictionary #string
	AlecDimensionSettings_origin = Dictionary #string
	for k in AlecDimensionSettings_before.keys do
	(
		AlecDimensionSettings_styles[k] = AlecDimension_merge AlecDimensionSettings_before[k] (Dictionary #string)
		AlecDimensionSettings_origin[k] = k
	)
)

fn AlecDimensionSettings_open =
(
	local scene = AlecDimension_styles()
	if not hasDictValue scene "Standard" do scene["Standard"] = AlecDimension_standard()
	AlecDimensionSettings_before = Dictionary #string
	for k in scene.keys do AlecDimensionSettings_before[k] = AlecDimension_merge (AlecDimension_standard()) scene[k]
	AlecDimensionSettings_copyBefore()
)

fn AlecDimensionSettings_forget =
(
	AlecDimensionSettings_styles = AlecDimensionSettings_origin = AlecDimensionSettings_before = undefined
	AlecDimensionSettings_shown = #()
)

fn AlecDimensionSettings_names = sort (for k in AlecDimensionSettings_styles.keys collect k)

-- the values of a style, as JSON
fn AlecDimensionSettings_values name = AlecDimension_toJson AlecDimensionSettings_styles[name]

fn AlecDimensionSettings_set name key value = AlecDimensionSettings_styles[name][key] = value

-- the scene name a style called name takes: its own when the scene had it and no style of the copy holds it now, else none
fn AlecDimensionSettings_freshOrigin name =
(
	local taken = for k in AlecDimensionSettings_origin.keys where AlecDimensionSettings_origin[k] == name collect k
	if hasDictValue AlecDimensionSettings_before name and taken.count == 0 then name else ""
)

-- a new style called name with the values of source
fn AlecDimensionSettings_add name source =
(
	AlecDimensionSettings_origin[name] = AlecDimensionSettings_freshOrigin name
	AlecDimensionSettings_styles[name] = AlecDimension_merge AlecDimensionSettings_styles[source] (Dictionary #string)
)

fn AlecDimensionSettings_rename old new =
(
	AlecDimensionSettings_styles[new] = AlecDimensionSettings_styles[old]
	AlecDimensionSettings_origin[new] = AlecDimensionSettings_origin[old]
	removeDictValue AlecDimensionSettings_styles old
	removeDictValue AlecDimensionSettings_origin old
)

fn AlecDimensionSettings_delete name =
(
	removeDictValue AlecDimensionSettings_styles name
	removeDictValue AlecDimensionSettings_origin name
)

fn AlecDimensionSettings_dimensions = for n in objects where AlecDimension_data n != undefined collect n

-- how many dimensions of the scene use a style of the copy
fn AlecDimensionSettings_usedBy name =
(
	local was = AlecDimensionSettings_origin[name]
	if was == "" then 0 else (for n in AlecDimensionSettings_dimensions() where (AlecDimension_data n).styleName == was collect n).count
)

-- the style of the copy a scene dimension has now: its style or the new name of it, Standard when it was deleted; undefined when
-- its style is not one of the scene's
fn AlecDimensionSettings_styleFor node =
(
	local was = (AlecDimension_data node).styleName
	local found = for k in AlecDimensionSettings_origin.keys where AlecDimensionSettings_origin[k] == was collect k
	if found.count > 0 then found[1] else if hasDictValue AlecDimensionSettings_before was then "Standard"
)

fn AlecDimensionSettings_alive = for n in AlecDimensionSettings_shown where isValidNode n collect n

-- the picked dimensions rebuilt with the values of the copy, unrecorded
fn AlecDimensionSettings_preview =
(
	with undo off for n in AlecDimensionSettings_alive() do
	(
		local name = AlecDimensionSettings_styleFor n
		AlecDimension_build n helper:false base:(if name != undefined then AlecDimensionSettings_styles[name])
	)
	redrawViews()
)

-- Reset: the copy as the scene's styles again, shown on the picked dimensions
fn AlecDimensionSettings_reset =
(
	AlecDimensionSettings_copyBefore()
	AlecDimensionSettings_preview()
)

-- dimensions back to the scene's styles, unrecorded
fn AlecDimensionSettings_restore nodes =
(
	with undo off for n in nodes where isValidNode n do AlecDimension_build n helper:false
	redrawViews()
)

-- the dimension a few pixels around a viewport point, or undefined
fn AlecDimensionSettings_dimensionAt p =
(
	local hits = boxPickNode (box2 (p.x - 4) (p.y - 4) 9 9) crossing:true
	local found = for n in hits where AlecDimension_data n != undefined collect n
	found[1]
)

-- a left click in a viewport: the dimension there alone shows the copy (Ctrl: it is added, or taken away when it was in), none there
-- with no Ctrl: none shows it. The picked ones are selected, and the caddy shows the style of the one clicked
fn AlecDimensionSettings_click p ctrl =
(
	local n = AlecDimensionSettings_dimensionAt p
	local was = AlecDimensionSettings_alive()
	local picked = #()
	if ctrl do picked = for o in was collect o
	if n != undefined do
	(
		local i = findItem picked n
		if i > 0 then deleteItem picked i else append picked n
	)
	local dropped = #()
	for o in was do if findItem picked o == 0 do append dropped o
	AlecDimensionSettings_restore dropped
	AlecDimensionSettings_shown = picked
	with undo off (if picked.count == 0 then clearSelection() else select picked)
	AlecDimensionSettings_preview()
	if findItem picked n > 0 do
	(
		local name = AlecDimensionSettings_styleFor n
		if name != undefined do (python.import "AlecTools_caddy").tell_open "show_style" name
	)
)

-- every style of the copy, as JSON (Save as default)
fn AlecDimensionSettings_json = AlecDimension_toJson AlecDimensionSettings_styles

-- OK: the copy into the helper; a dimension whose style was renamed, deleted or changed is rebuilt
fn AlecDimensionSettings_apply =
(
	local styles = AlecDimensionSettings_styles
	local before = AlecDimensionSettings_before
	-- where the dimensions of each scene style go: the name it has now, Standard when it was deleted
	local moved = Dictionary #string
	for k in before.keys do moved[k] = "Standard"
	for k in styles.keys where AlecDimensionSettings_origin[k] != "" do moved[AlecDimensionSettings_origin[k]] = k
	local dims = AlecDimensionSettings_dimensions()
	-- the previewed ones first back as they were, so an undo brings back what was there before
	AlecDimensionSettings_restore (AlecDimensionSettings_alive())
	undo "Dimension Settings" on
	(
		(AlecDimension_settingsNode()).alecDimStyles = AlecDimension_toJson styles
		for n in dims do
		(
			local ca = AlecDimension_data n
			local was = ca.styleName
			if hasDictValue moved was do
			(
				local now = moved[was]
				if now != was or AlecDimension_toJson styles[now] != AlecDimension_toJson before[was] do
				(
					ca.styleName = now
					AlecDimension_build n
				)
			)
		)
	)
	AlecDimensionSettings_forget()
	redrawViews()
)

-- Cancel: the previewed dimensions back, the copy dropped
fn AlecDimensionSettings_close =
(
	AlecDimensionSettings_restore (AlecDimensionSettings_alive())
	AlecDimensionSettings_forget()
)

-- the caddy closed (OK or Cancel): the viewport tool ends, the selection goes back
fn AlecDimensionSettings_end =
(
	AlecDimensionSettings_running = false
	if AlecDimensionSettings_toolOn do max select
	local was = for n in AlecDimensionSettings_selection where isValidNode n collect n
	with undo off (if was.count == 0 then clearSelection() else select was)
	AlecDimensionSettings_selection = #()
	AlecTools_restorePanel AlecDimensionSettings_panel
	AlecDimensionSettings_panel = undefined
)

-- the mouse is on the caddy: the tool stops for now, so the caddy gets its clicks
fn AlecDimensionSettings_pause =
(
	if AlecDimensionSettings_toolOn do
	(
		AlecDimensionSettings_pausing = true
		max select
	)
)

-- a viewport while the caddy is open: a left click picks the dimensions that show the copy; a right click, Esc or another command
-- started ends it as Cancel
tool AlecDimensionSettings_tool
(
	on start do
	(
		AlecDimensionSettings_toolOn = true
		AlecDimensionSettings_pausing = false
	)
	on mousePoint clickno do if clickno != 2 and not (AlecTools_overCaddy()) do AlecDimensionSettings_click viewPoint ctrlKey
	on stop do
	(
		AlecDimensionSettings_toolOn = false
		if AlecDimensionSettings_running and not AlecDimensionSettings_pausing do AlecTools_closeCaddy()
		AlecDimensionSettings_pausing = false
	)
)

-- started by the caddy (dimensionSettingsCaddy.py, watch_tool) whenever the mouse is in a viewport; runs until it stops
fn AlecDimensionSettings_startTool =
(
	if AlecDimensionSettings_running and not AlecDimensionSettings_toolOn do
		startTool AlecDimensionSettings_tool prompt:"Dimension Settings: left click = pick dimensions to preview (Ctrl adds), right click or Esc = Cancel"
)

fn AlecDimensionSettings_run =
(
	AlecTools_closeCaddy()
	AlecDimensionSettings_open()
	AlecDimensionSettings_selection = selection as array
	AlecDimensionSettings_panel = AlecTools_createPanel()
	AlecDimensionSettings_shown = for o in selection where AlecDimension_data o != undefined collect o
	AlecTools_runPython "dimension/dimensionSettingsCaddy.py"
	AlecDimensionSettings_running = AlecTools_caddyOpen == "DimensionSettings"
	if not AlecDimensionSettings_running do AlecTools_restorePanel AlecDimensionSettings_panel
)
