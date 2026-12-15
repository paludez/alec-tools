-- Dimension - Styles: the named styles of the scene (the "Dimension Settings" helper, tools/dimension/dimensionBuild.ms).
-- The caddy (dimensionSettingsCaddy.py) changes a style copy (AlecDimension_StyleCopy): New, Rename, Delete, the values of each
-- style, Apply to selected / to all, Clear overrides; every dimension of a changed style shows it live (unrecorded). OK writes the
-- copy and rebuilds what it touches in one undo step, Cancel puts them back, Reset makes the copy again. No viewport tool runs: the
-- viewports select as usual while the caddy is open.

fileIn (AlecTools_path "tools/dimension/dimensionBuild.ms")

global AlecDimensionSettings_copy             -- the style copy being changed
global AlecDimensionSettings_panel            -- the command panel's tab when the caddy opened (Create while it is open)

fn AlecDimensionSettings_open = AlecDimensionSettings_copy = AlecDimension_styleCopyOpen()

fn AlecDimensionSettings_names = AlecDimension_styleCopyNames AlecDimensionSettings_copy

-- the values of a style, as JSON
fn AlecDimensionSettings_values name = AlecDimension_toJson AlecDimensionSettings_copy.styles[name]

-- every style of the copy, as JSON (Save as default)
fn AlecDimensionSettings_json = AlecDimension_toJson AlecDimensionSettings_copy.styles

fn AlecDimensionSettings_show names = AlecDimension_styleCopyPreview AlecDimensionSettings_copy names

fn AlecDimensionSettings_set name key value =
(
	AlecDimensionSettings_copy.styles[name][key] = value
	AlecDimensionSettings_show #(name)
)

fn AlecDimensionSettings_add name source =
	AlecDimension_styleCopyAdd AlecDimensionSettings_copy name AlecDimensionSettings_copy.styles[source]

fn AlecDimensionSettings_rename old new = AlecDimension_styleCopyRename AlecDimensionSettings_copy old new

fn AlecDimensionSettings_delete name =
(
	AlecDimension_styleCopyDelete AlecDimensionSettings_copy name
	AlecDimensionSettings_show #("Standard")
)

-- the dimensions of the scene that have a style of the copy
fn AlecDimensionSettings_users name = AlecDimension_styleCopyUsers AlecDimensionSettings_copy name

fn AlecDimensionSettings_usedBy name = (AlecDimensionSettings_users name).count

-- the style of the copy the first selected dimension has, or undefined
fn AlecDimensionSettings_selectedStyle =
(
	local dims = AlecDimension_selectedDimensions()
	if dims.count > 0 then AlecDimension_styleCopyStyleFor AlecDimensionSettings_copy dims[1]
)

-- dimensions given the style, their overrides cleared
fn AlecDimensionSettings_assign nodes name =
(
	AlecDimension_styleCopyAssign AlecDimensionSettings_copy nodes name
	AlecDimensionSettings_show #(name)
	nodes.count
)

-- Apply to selected; gives how many
fn AlecDimensionSettings_applySelected name = AlecDimensionSettings_assign (AlecDimension_selectedDimensions()) name

-- Apply to all; gives how many
fn AlecDimensionSettings_applyAll name = AlecDimensionSettings_assign (AlecDimension_dimensions()) name

-- Clear overrides on the style's dimensions; gives how many
fn AlecDimensionSettings_clearOverrides name = AlecDimensionSettings_assign (AlecDimensionSettings_users name) name

-- Select dimensions: the style's dimensions become the selection (it stays after the caddy closes); gives how many
fn AlecDimensionSettings_select name =
(
	local nodes = AlecDimensionSettings_users name
	if nodes.count == 0 then clearSelection() else select nodes
	nodes.count
)

-- Reset: the copy as the scene's styles again, the dimensions as the scene has them
fn AlecDimensionSettings_reset =
(
	AlecDimension_styleCopyRestore AlecDimensionSettings_copy
	AlecDimension_styleCopyReset AlecDimensionSettings_copy
)

-- OK: the copy into the helper and the dimensions it touches rebuilt, one undo step
fn AlecDimensionSettings_apply =
(
	local c = AlecDimensionSettings_copy
	AlecDimension_styleCopyRestore c
	undo "Dimension - Styles" on AlecDimension_styleCopyWrite c
	AlecDimensionSettings_copy = undefined
	redrawViews()
)

-- the caddy closed: without OK the dimensions go back; the panel comes back
fn AlecDimensionSettings_end =
(
	if AlecDimensionSettings_copy != undefined do
	(
		AlecDimension_styleCopyRestore AlecDimensionSettings_copy
		AlecDimensionSettings_copy = undefined
	)
	AlecTools_restorePanel AlecDimensionSettings_panel
	AlecDimensionSettings_panel = undefined
)

fn AlecDimensionSettings_run =
(
	AlecTools_closeCaddy()
	AlecDimensionSettings_open()
	AlecDimensionSettings_panel = AlecTools_createPanel()
	AlecTools_runPython "dimension/dimensionSettingsCaddy.py"
	if AlecTools_caddyOpen != "DimensionSettings" do AlecTools_restorePanel AlecDimensionSettings_panel
)
