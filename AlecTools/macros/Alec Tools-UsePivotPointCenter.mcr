macroScript UsePivotPointCenter
category:"Alec Tools"
toolTip:"Pivot - Center"
buttonText:"Pivot - Center"
iconName:":/Icons/MainUI/UsePivotPointCenter_24.png"
(
	on isChecked do getCoordCenter() == #local
	on execute do setCoordCenter #local
)
