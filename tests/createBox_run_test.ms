-- Create Box: real runs with a timer in place of the mouse, Esc in a pick.
fileIn (getFilenamePath (getThisScriptFilename()) + "createBox_common.ms")

-- a real run: a timer in place of the mouse. Once the tool runs, the origin click ends it as a real click does (restart);
-- once it runs again, the rest of the box and a click outside it
global CB_driver = undefined
global CB_step = 0
global CB_tick = fn tick = if CB_driver != undefined do CB_driver()
global CB_drive = fn drive =
(
	if AlecTools_createToolOn do
	(
		CB_step += 1
		if CB_step == 1 then
		(
			AlecTools_createClick [0, 0] [0, 0, 0] true
			AlecTools_createRestart = true
			max select
		)
		else
		(
			CB_driver = undefined
			AlecTools_createClick [0, 0] [20, 10, 0] true
			AlecTools_createClick [0, 0] [20, 10, 5] true
			AlecTools_createRightClick()
		)
	)
)
CB_driver = CB_drive
python.Execute "cb_timer.start()"
global CB_err = try (AlecCreateBox_run(); "") catch (getCurrentException())
python.Execute "cb_timer.stop()"
CB_driver = undefined
T_check ("real run returns without an error " + CB_err) (CB_err == "")
CB_made = selection[1]
T_check "real run: one box made" (objects.count == CB_count + 1 and CB_made != undefined and CB_made.width == 20 and CB_made.length == 10 and CB_made.height == 5)
T_check "real run: caddy closed, tool ended" (AlecTools_caddyOpen == "" and not AlecTools_createToolOn and not AlecTools_createRunning)
if CB_made != undefined do delete CB_made

-- a real run ended by Esc on the caddy after the origin: no box, the tool stops
CB_step = 0
CB_drive = fn drive =
(
	if AlecTools_createToolOn do
	(
		CB_step += 1
		if CB_step == 1 then
		(
			AlecTools_createClick [0, 0] [0, 0, 0] true
			AlecTools_createRestart = true
			max select
		)
		else
		(
			CB_driver = undefined
			CB_py "cb_key(QtCore.Qt.Key_Escape, '')"
		)
	)
)
CB_driver = CB_drive
python.Execute "cb_timer.start()"
CB_err = try (AlecCreateBox_run(); "") catch (getCurrentException())
python.Execute "cb_timer.stop()"
CB_driver = undefined
T_check ("Esc run returns without an error " + CB_err) (CB_err == "")
T_check "Esc run: no box, caddy closed, tool ended" (objects.count == CB_count and AlecTools_caddyOpen == "" and not AlecTools_createToolOn and not AlecTools_createRunning)

AlecTools_createShape = AlecTools_createShapes[1]
AlecTools_createReset()
AlecTools_runPython "create/createBoxCaddy.py"
AlecTools_createRunning = true
CB_py "cb_key(QtCore.Qt.Key_M, 'm'); cb_key(QtCore.Qt.Key_Escape, '')"
T_check "Esc in a pick: cancel" (AlecTools_caddyOpen == "" and not AlecTools_createRunning and objects.count == CB_count)
AlecTools_createLeaveSub()

CB_finish()
