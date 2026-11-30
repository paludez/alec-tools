-- Dimension - Settings: the named styles of the scene (the "Dimension Settings" helper, tools/dimension/dimensionBuild.ms).
-- The caddy (dimensionSettingsCaddy.py) changes a copy of them: New, Rename, Delete, the values of each style, presets in and out.
-- OK writes the copy into the helper and rebuilds the dimensions whose style changed, in one undo step; the dimensions of a deleted
-- style go to Standard. Cancel drops the copy.

fileIn (AlecTools_path "tools/dimension/dimensionBuild.ms")

global AlecDimensionSettings_before           -- the scene's styles when the caddy opened (on top of Standard)
global AlecDimensionSettings_styles           -- the copy being changed: name -> values
global AlecDimensionSettings_origin           -- name in the copy -> its name in the scene ("" for a new one)

fn AlecDimensionSettings_open =
(
	local scene = AlecDimension_styles()
	if not hasDictValue scene "Standard" do scene["Standard"] = AlecDimension_standard()
	AlecDimensionSettings_before = Dictionary #string
	AlecDimensionSettings_styles = Dictionary #string
	AlecDimensionSettings_origin = Dictionary #string
	for k in scene.keys do
	(
		AlecDimensionSettings_before[k] = AlecDimension_merge (AlecDimension_standard()) scene[k]
		AlecDimensionSettings_styles[k] = AlecDimension_merge (AlecDimension_standard()) scene[k]
		AlecDimensionSettings_origin[k] = k
	)
)

fn AlecDimensionSettings_close = AlecDimensionSettings_styles = AlecDimensionSettings_origin = AlecDimensionSettings_before = undefined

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

-- every style of the copy, as JSON (a preset)
fn AlecDimensionSettings_json = AlecDimension_toJson AlecDimensionSettings_styles

-- the styles of a preset (JSON) into the copy: a name it has is replaced, a new one added
fn AlecDimensionSettings_load s =
(
	local loaded = AlecDimension_fromJson s
	for k in loaded.keys where classOf loaded[k] == Dictionary do
	(
		if not hasDictValue AlecDimensionSettings_styles k do AlecDimensionSettings_origin[k] = AlecDimensionSettings_freshOrigin k
		AlecDimensionSettings_styles[k] = AlecDimension_merge (AlecDimension_standard()) loaded[k]
	)
)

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
	AlecDimensionSettings_close()
	redrawViews()
)

fn AlecDimensionSettings_run =
(
	AlecTools_closeCaddy()
	AlecDimensionSettings_open()
	AlecTools_runPython "dimension/dimensionSettingsCaddy.py"
)
