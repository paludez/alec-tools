-- Timeline: the five range buttons, the range kept at least one frame long, the Start / End / FPS fields (values, typed values,
-- refresh on a range or frame rate change, placed around the buttons on a saved toolbar); the user's range, rate and cursor are put back
fileIn (AlecTools_path "tools/timeline/timeline.ms")

global TL_range = animationRange
global TL_slider = sliderTime
global TL_fps = frameRate
global TL_is = fn tlIs s e = animationRange.start == s and animationRange.end == e

animationRange = interval 10f 100f
AlecTimeline_run #startBack
T_check "Start -1s" (TL_is (10f - 1s) 100f)
AlecTimeline_run #startBack
T_check "Start -1s again" (TL_is (10f - 2s) 100f)
AlecTimeline_run #startZero
T_check "Start at 0" (TL_is 0f 100f)
sliderTime = 40f
AlecTimeline_run #startAtCursor
T_check "Start at cursor" (TL_is 40f 100f)
sliderTime = 70f
AlecTimeline_run #endAtCursor
T_check "End at cursor" (TL_is 40f 70f)
AlecTimeline_run #endForward
T_check "End +1s" (TL_is 40f (70f + 1s))

animationRange = interval 10f 50f
sliderTime = 50f
AlecTimeline_run #startAtCursor
T_check "Start at the end pushes the end" (TL_is 50f 51f)
animationRange = interval 10f 50f
sliderTime = 10f
AlecTimeline_run #endAtCursor
T_check "End at the start pushes the start" (TL_is 9f 10f)
animationRange = interval -100f -50f
AlecTimeline_run #startZero
T_check "Start at 0 past the end" (TL_is 0f 1f)

-- the fields' values
animationRange = interval -30f 120f
T_check "Field values" (AlecTimeline_start() == -30 and AlecTimeline_end() == 120)
AlecTimeline_setStartFrame 200
T_check "Start field past the end pushes it" (TL_is 200f 201f)
AlecTimeline_setEndFrame 150
T_check "End field before the start pushes it" (TL_is 149f 150f)
AlecTimeline_setFps 25
T_check "FPS field" (AlecTimeline_fps() == 25)
AlecTimeline_setEndFrame 300
T_check "End field after a rate change: whole frames" (AlecTimeline_end() == 300)
frameRate = TL_fps  -- the time literals here were read at this rate

python.Execute @"
from qtmax import GetQMaxMainWindow
import timelineFields, AlecToolbar
def tl_text(name):
    for f in GetQMaxMainWindow().findChildren(timelineFields.TimelineField):
        if f.spec is timelineFields.FIELDS[name]:
            return f.box.text()
    return 'missing'
def tl_type(name, text):
    for f in GetQMaxMainWindow().findChildren(timelineFields.TimelineField):
        if f.spec is timelineFields.FIELDS[name]:
            f.box.setText(text)
            f.box.edited = True
            f.box.typed()
def tl_place():
    buttons = ['TimelineStartBack', 'TimelineStartAtCursor', 'TimelineStartZero', 'TimelineEndAtCursor', 'TimelineEndForward']
    rest = AlecToolbar.place_new(buttons, ['TimelineStart', 'TimelineEnd', 'TimelineFps'])
    return ','.join(buttons) + '|' + ','.join(rest)
"
global TL_py = fn tlPy expr = python.Execute ("import pymxs\npymxs.runtime.TL_out = " + expr)
global TL_out = undefined
animationRange = interval 5f 60f
TL_py "tl_text('TimelineStart') + ' ' + tl_text('TimelineEnd') + ' ' + tl_text('TimelineFps')"
T_check ("Toolbar fields follow the range and rate: " + TL_out as string) (TL_out == "5 60 " + TL_fps as string)
TL_py "tl_type('TimelineEnd', '60+40') or ''"
T_check "Typed end with arithmetic" (TL_is 5f 100f)
frameRate = 24
TL_py "tl_text('TimelineFps')"
T_check "FPS field follows a rate change" (TL_out == "24")
TL_py "tl_place()"
T_check ("New fields placed around the buttons: " + TL_out as string) \
	(TL_out == "TimelineStart,TimelineStartBack,TimelineStartAtCursor,TimelineStartZero,TimelineEndAtCursor,TimelineEndForward,TimelineEnd,TimelineFps|")

frameRate = TL_fps
animationRange = TL_range
sliderTime = TL_slider
T_end()
