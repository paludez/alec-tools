macroScript TimelineStartBack
category:"Alec Tools"
toolTip:"Timeline - Start -1s"
buttonText:"Timeline - Start -1s"
iconName:":/Icons/TrackView/TrackSet/Substract_24.png"
(
	on execute do
	(
		AlecTools_runTool "timeline/timeline.ms" "AlecTimeline_run #startBack"
	)
)

macroScript TimelineStartAtCursor
category:"Alec Tools"
toolTip:"Timeline - Start at Cursor"
buttonText:"Timeline - Start at Cursor"
iconName:":/Icons/TrackView/Extra/ExtraLeft_24.png"
(
	on execute do
	(
		AlecTools_runTool "timeline/timeline.ms" "AlecTimeline_run #startAtCursor"
	)
)

macroScript TimelineStartZero
category:"Alec Tools"
toolTip:"Timeline - Start at 0"
buttonText:"Timeline - Start at 0"
iconName:":/Icons/StatusBar/ViewControlPanel/HotSpot_24.png"
(
	on execute do
	(
		AlecTools_runTool "timeline/timeline.ms" "AlecTimeline_run #startZero"
	)
)

macroScript TimelineEndAtCursor
category:"Alec Tools"
toolTip:"Timeline - End at Cursor"
buttonText:"Timeline - End at Cursor"
iconName:":/Icons/TrackView/Extra/ExtraRight_24.png"
(
	on execute do
	(
		AlecTools_runTool "timeline/timeline.ms" "AlecTimeline_run #endAtCursor"
	)
)

macroScript TimelineEndForward
category:"Alec Tools"
toolTip:"Timeline - End +1s"
buttonText:"Timeline - End +1s"
iconName:":/Icons/TrackView/TrackSet/Add_24.png"
(
	on execute do
	(
		AlecTools_runTool "timeline/timeline.ms" "AlecTimeline_run #endForward"
	)
)
