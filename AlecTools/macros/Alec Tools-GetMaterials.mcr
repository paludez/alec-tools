macroScript SME_GetFromSelection
category:"Alec Tools"
toolTip:"Material - Get to SME"
buttonText:"Material - Get to SME"
iconName:":/Icons/MaterialEditor/GetMaterial_24.png"
(
	on execute do
	(
		AlecTools_runTool "material/getMaterials.ms" "AlecGetMaterials_run()"
	)
)
