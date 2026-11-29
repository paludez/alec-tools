macroScript UseTransformCoordinateCenter
category:"Alec Tools"
toolTip:"Pivot - Transform"
buttonText:"Pivot - Transform"
iconName:":/Icons/MainUI/UseTransformCoordinateCenter_24.png"
(
	on isChecked do getCoordCenter() == #system
	on execute do setCoordCenter #system
)
