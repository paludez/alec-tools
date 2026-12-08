-- Global preferences, set in the caddies of the toolbar's Settings menu and kept in AlecTools.ini ([Preferences]); read at every load,
-- after the lib files that declare them (overlay.ms)

fn AlecTools_prefsSection = "Preferences"

-- the whole number saved under key, or default when none is saved (or it is no number)
fn AlecTools_readPref key default =
(
	local text = getINISetting (AlecTools_iniFile()) (AlecTools_prefsSection()) key
	local n = text as integer
	if text == "" or n == undefined then default else n
)

AlecTools_labelOutline = AlecTools_readPref "labelOutline" AlecTools_labelOutline
