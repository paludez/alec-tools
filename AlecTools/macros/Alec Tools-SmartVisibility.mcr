macroScript SmartHide
category:"Alec Tools"
toolTip:"Visibility - Hide"
buttonText:"Visibility - Hide"
iconName:":/Icons/Common/Toggle/Visible_off_24.png"
(
	on execute do
	(
		AlecTools_runTool "scene/smartVisibility.ms" "AlecSmartVis_run #hide"
	)
)

macroScript SmartHideUnselected
category:"Alec Tools"
toolTip:"Visibility - Hide Unselected"
buttonText:"Visibility - Hide Unselected"
iconName:":/Icons/MainUI/HideNonselectedCurves_24.png"
(
	on execute do
	(
		AlecTools_runTool "scene/smartVisibility.ms" "AlecSmartVis_run #hideUnselected"
	)
)

macroScript SmartUnhideAll
category:"Alec Tools"
toolTip:"Visibility - Unhide All"
buttonText:"Visibility - Unhide All"
iconName:":/Icons/Common/Toggle/Visible_on_24.png"
(
	on execute do
	(
		AlecTools_runTool "scene/smartVisibility.ms" "AlecSmartVis_run #unhideAll"
	)
)
