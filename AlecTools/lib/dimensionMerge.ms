-- Dimensions merged from another file bring their own "Dimension Settings" helper: its styles go into the scene's helper and it is
-- deleted (AlecDimension_combineHelpers in tools/dimension/dimensionBuild.ms). Registered at load, before any dimension tool ran.

fn AlecTools_dimensionsMerged =
(
	local merged = for n in getLastMergedNodes() where isValidNode n and isProperty n #alecDimStyles collect n
	if merged.count > 0 do
	(
		fileIn (AlecTools_path "tools/dimension/dimensionBuild.ms")
		-- by name: the function did not exist when this one was compiled
		(globalVars.get #AlecDimension_combineHelpers) merged
	)
)

callbacks.removeScripts id:#AlecTools_dimensions
callbacks.addScript #filePostMerge "AlecTools_dimensionsMerged()" id:#AlecTools_dimensions
