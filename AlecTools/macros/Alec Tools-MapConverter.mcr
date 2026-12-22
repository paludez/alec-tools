macroScript MapConverter
category:"Alec Tools"
toolTip:"Convert - Maps"
buttonText:"Convert - Maps"
iconName:":/AlecTools/MapConverter.svg"
(
	on execute do AlecTools_runCaddyTool "MapConverter" "convert/mapConverter.ms" "AlecMapConverter_run"
)
