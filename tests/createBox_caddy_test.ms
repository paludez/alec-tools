-- Create Box: the caddy and its keys (the caddy keeping the keyboard is a hand check).
fileIn (getFilenamePath (getThisScriptFilename()) + "createBox_common.ms")

-- the caddy and its keys
AlecTools_createReset()
AlecTools_runPython "create/createBoxCaddy.py"
AlecTools_createRunning = true
T_check "caddy open" (AlecTools_caddyOpen == "CreateBox")
CB_py "cb_key(QtCore.Qt.Key_A, 'a')"
T_check "A: AutoGrid on" (AlecTools_createOptions.autoGrid == true)
CB_py "cb_key(QtCore.Qt.Key_A, 'a')"
T_check "A again: AutoGrid off" (AlecTools_createOptions.autoGrid == false)
CB_py "cb_key(QtCore.Qt.Key_Y, 'y')"
T_check "Y: axis pick, chip lit" (AlecTools_createSub == #axis and AlecTools_createSubAxis == 2 and (CB_py "rt.CB_value = cb_caddy().chips['Y'].isChecked()") == true)
AlecTools_createRightClick()
CB_py "cb_key(QtCore.Qt.Key_X, '', QtCore.Qt.AltModifier)"
T_check "Alt+X: measure X" (AlecTools_createSub == #measure and AlecTools_createSubAxis == 1)
T_check "Alt+X: no align chip lit" ((CB_py "rt.CB_value = cb_caddy().chips['X'].isChecked()") == false)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [12, 0, 0] true
T_check "measured X shown in the caddy" (AlecTools_createTyped[1] == 12 and (CB_py "rt.CB_value = cb_caddy().lines[0].text()") == "12")
CB_py "cb_key(QtCore.Qt.Key_Tab, '\\t')"
T_check "Tab: next box" ((CB_py "rt.CB_value = cb_caddy().current") == 1)
CB_py "cb_key(QtCore.Qt.Key_D, '', QtCore.Qt.AltModifier)"
T_check "Alt+D: next size box" ((CB_py "rt.CB_value = cb_caddy().current") == 2)
CB_py "cb_key(QtCore.Qt.Key_D, '', QtCore.Qt.AltModifier); cb_key(QtCore.Qt.Key_D, '', QtCore.Qt.AltModifier)"
T_check "Alt+D: wraps after Z, then Y, no UCS pick" ((CB_py "rt.CB_value = cb_caddy().current") == 1 and AlecTools_createSub == undefined)
CB_py "cb_key(QtCore.Qt.Key_2, '2'); cb_key(QtCore.Qt.Key_Plus, '+'); cb_key(QtCore.Qt.Key_3, '3')"
T_check "typed 2+3 in Y" (AlecTools_createTyped[2] == 5)
CB_py "cb_key(QtCore.Qt.Key_Return, '\\r')"
T_check "Enter before A: nothing" (AlecTools_createStep == #corner)
CB_py "cb_key(QtCore.Qt.Key_C, 'c')"
T_check "C before A: refused" (AlecTools_createPivot == [0.5, 0.5, 0])
T_check "before the origin: pivot and move origin greyed, auto not" ((CB_py "c = cb_caddy(); rt.CB_value = (not c.chips['B'].isEnabled()) and (not c.chips['Q'].isEnabled()) and c.chips['A'].isEnabled()") == true)
CB_py "cb_key(QtCore.Qt.Key_M, 'm')"
AlecTools_createRightClick()
T_check "right click in a pick: the pick ends, the caddy stays" (AlecTools_createSub == undefined and AlecTools_caddyOpen == "CreateBox")
CB_py "cb_key(QtCore.Qt.Key_D, 'd')"
T_check "D: define by 3 points, its chip lit" (AlecTools_createSub == #three and (CB_py "rt.CB_value = cb_caddy().chips['D'].isChecked() and not cb_caddy().chips['R'].isChecked()") == true)
AlecTools_createRightClick()
CB_py "cb_key(QtCore.Qt.Key_M, 'm')"
T_check "M: mid pick, its chip lit" (AlecTools_createSub == #mid and (CB_py "rt.CB_value = cb_caddy().chips['M'].isChecked()") == true)
AlecTools_createRightClick()
CB_py "cb_key(QtCore.Qt.Key_I, 'i')"
T_check "I: intersection pick, its chip lit" (AlecTools_createSub == #cross and (CB_py "rt.CB_value = cb_caddy().chips['I'].isChecked()") == true)
AlecTools_createRightClick()
AlecTools_ucs = transMatrix [0, 0, 10]
CB_py "cb_key(QtCore.Qt.Key_R, 'r')"
T_check "R: UCS world" (AlecTools_ucs == matrix3 1 and AlecTools_ucsKind == #world)
CB_py "cb_caddy().chips['Front'].click()"
T_check "Plane Front: the UCS stays, Front and R lit" (AlecTools_ucs == matrix3 1 and AlecTools_ucsPlane == #front and (CB_py "rt.CB_value = cb_caddy().chips['Front'].isChecked() and cb_caddy().chips['R'].isChecked()") == true)
T_check "Plane Front: the box's plane is world XZ" (T_near (AlecTools_createPlane()).row3 [0, -1, 0])
CB_py "cb_caddy().chips['Left'].click()"
T_check "Plane Left: world YZ" (T_near (AlecTools_ucsDrawFrame()).row3 [-1, 0, 0] and AlecTools_ucsPlane == #left)
CB_py "cb_caddy().chips['Top'].click()"
CB_py "cb_key(QtCore.Qt.Key_R, 'r')"
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [20, 20, 0] true
T_check "after B: Z takes the keys" ((CB_py "rt.CB_value = cb_caddy().current") == 2)
T_check "Box caddy: 3 sizes, 3 segments, its chip lit" ((CB_py "c = cb_caddy(); rt.CB_value = len(c.lines) == 6 and c.chips['Box'].isChecked() and not c.chips['N'].isEnabled()") == true)
CB_py "cb_key(QtCore.Qt.Key_E, 'e')"
T_check "E at the height step: Plane, its own caddy, defined" (AlecTools_createShape.name == "Plane" and AlecTools_createStep == #defined and AlecTools_createRunning and AlecTools_caddyOpen == "CreateBox")
T_check "Plane caddy: X and Y only, C and V, N on" ((CB_py "c = cb_caddy(); rt.CB_value = len(c.lines) == 4 and c.chips['Plane'].isChecked() and 'B' not in c.chips and c.chips['N'].isEnabled()") == true)
CB_py "cb_key(QtCore.Qt.Key_E, 'e')"
T_check "E: Rectangle, Rad takes the keys, in teal" (AlecTools_createShape.name == "Rectangle" and (CB_py "c = cb_caddy(); rt.CB_value = len(c.lines) == 4 and c.current == 2 and c.letters[2][0].text() == 'Rad' and c.letters[2][1] == AlecTools_caddy.AXIS_COLORS['teal']") == true)
CB_py "cb_caddy().chips['Box'].click()"
T_check "Box chip: Box again, the height step back" (AlecTools_createShape.name == "Box" and AlecTools_createStep == #height and (CB_py "rt.CB_value = cb_caddy().current") == 2)
T_check "after B: pivot and move origin on, auto greyed" ((CB_py "c = cb_caddy(); rt.CB_value = c.chips['B'].isEnabled() and c.chips['Q'].isEnabled() and not c.chips['A'].isEnabled()") == true)
CB_py "cb_key(QtCore.Qt.Key_Q, 'q')"
T_check "Q: move origin, its chip lit" (AlecTools_createSub == #moveA and (CB_py "rt.CB_value = cb_caddy().chips['Q'].isChecked()") == true)
AlecTools_createRightClick()
CB_py "cb_key(QtCore.Qt.Key_W, 'w')"
T_check "W: cube, Y and Z follow X" (AlecTools_createEven and abs (AlecTools_createSizeNow()).y == abs (AlecTools_createSizeNow()).x and abs (AlecTools_createSizeNow()).z == abs (AlecTools_createSizeNow()).x and (CB_py "rt.CB_value = cb_caddy().chips['W'].isChecked()") == true)
CB_py "cb_key(QtCore.Qt.Key_W, 'w')"
CB_py "c = cb_caddy(); c.field_clicked(c.lines[4]); cb_key(QtCore.Qt.Key_3, '3')"
T_check "segs: clicked box takes the keys, Y segments 3" (AlecCreateBox_segs[2] == 3 and (CB_py "rt.CB_value = cb_caddy().current") == 4)
CB_py "c = cb_caddy(); c.lines[4].setText('999')"
T_check "segs: at most 200" (AlecCreateBox_segs[2] == 200)
CB_py "cb_caddy().go_to(0)"
T_check "segs: the box left shows 200" ((CB_py "rt.CB_value = cb_caddy().lines[4].text()") == "200")
CB_py "c = cb_caddy(); c.lines[4].setText('')"
T_check "segs: empty is 1" (AlecCreateBox_segs[2] == 1)
CB_py "c = cb_caddy(); c.lines[0].setText('20'); c.lines[0].drag_start(); c.lines[0].drag_preview([1], 3)"
T_check "ladder on X: 20 + 3" (AlecTools_createTyped[1] == 23)
CB_py "c = cb_caddy(); c.lines[3].drag_start(); c.lines[3].drag_preview([1], -5)"
T_check "ladder on segs: never below 1" (AlecCreateBox_segs[1] == 1)
CB_py "cb_caddy().reset_field(0)"
T_check "right click on X: follows the mouse again" (AlecTools_createTyped[1] == undefined)
CB_py "c = cb_caddy(); c.lines[0].setText('15'); c.lines[2].setText('7')"
CB_py "cb_caddy().chips['Plane'].click()"
T_check "type change: X kept and shown" (AlecTools_createTyped[1] == 15 and (CB_py "rt.CB_value = cb_caddy().lines[0].text()") == "15")
CB_py "cb_caddy().chips['Box'].click()"
T_check "back to Box: its height kept and shown" (AlecTools_createTyped[3] == 7 and (CB_py "rt.CB_value = cb_caddy().lines[2].text()") == "7")
CB_py "c = cb_caddy(); c.reset_field(0); c.reset_field(2)"
CB_py "cb_key(QtCore.Qt.Key_C, 'c')"
T_check "C: pivot center" (AlecTools_createPivot == [0.5, 0.5, 0.5])
T_check "live size shown" ((CB_py "rt.CB_value = cb_caddy().lines[0].placeholderText().strip()") == "20")
T_check "OK and Cancel in the title band" ((CB_py "rt.CB_value = '|'.join(sorted(b.objectName() for b in cb_caddy().findChildren(QtWidgets.QPushButton) if b.objectName() in ('ok', 'cancel', 'reset')))") == "cancel|ok")
T_check "keyboard watcher runs" ((CB_py "rt.CB_value = cb_caddy().keep_timer.isActive()") == true)
CB_py "cb_key(QtCore.Qt.Key_Escape, '')"
T_check "Esc closes, no box" (AlecTools_caddyOpen == "" and AlecTools_createRunning == false and objects.count == CB_count)

CB_finish()
