-- Timeline: moves the start or the end of the animation range (-1s, cursor, 0, cursor, +1s), and the toolbar fields' values

-- the range stays at least one frame long: the moved end pushes the other one. Frames go through "as time": a 1f literal keeps
-- the frame rate the file was loaded at
fn AlecTimeline_setStart t = animationRange = interval t (if animationRange.end > t then animationRange.end else t + (1 as time))

fn AlecTimeline_setEnd t = animationRange = interval (if animationRange.start < t then animationRange.start else t - (1 as time)) t

fn AlecTimeline_run action =
(
	case action of
	(
		#startBack: AlecTimeline_setStart (animationRange.start - 1s)
		#startAtCursor: AlecTimeline_setStart sliderTime
		#startZero: AlecTimeline_setStart 0f
		#endAtCursor: AlecTimeline_setEnd sliderTime
		#endForward: AlecTimeline_setEnd (animationRange.end + 1s)
	)
)

-- the toolbar's Timeline fields (tools/timeline/timelineFields.py): whole frames and frames per second
fn AlecTimeline_start = (animationRange.start as integer) / TicksPerFrame

fn AlecTimeline_end = (animationRange.end as integer) / TicksPerFrame

fn AlecTimeline_fps = frameRate

fn AlecTimeline_setStartFrame f = AlecTimeline_setStart (f as time)

fn AlecTimeline_setEndFrame f = AlecTimeline_setEnd (f as time)

fn AlecTimeline_setFps n = frameRate = n
