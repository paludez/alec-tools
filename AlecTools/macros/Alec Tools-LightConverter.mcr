macroScript LightConverter
category:"Alec Tools"
toolTip:"Convert - Lights"
buttonText:"Convert - Lights"
iconName:":/AlecTools/LightConverter.svg"
(
	on execute do AlecTools_runCaddyTool "LightConverter" "convert/lightConverter.ms" "AlecLightConverter_run"
)
