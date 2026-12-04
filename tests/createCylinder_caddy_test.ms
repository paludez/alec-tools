-- Create Cylinder: the caddy and its keys, the Circle type, the types changed from the caddy.
fileIn (getFilenamePath (getThisScriptFilename()) + "createCylinder_common.ms")

-- the caddy and its keys
AlecTools_createReset()
AlecTools_runPython "create/createCylinderCaddy.py"
AlecTools_createRunning = true
T_check "caddy open" (AlecTools_caddyOpen == "CreateCylinder")
T_check "caddy: 2 size boxes, 3 segment boxes, W and no H" ((CC_py "c = cc_caddy(); rt.CC_value = len(c.lines) == 5 and 'W' in c.chips and 'H' not in c.chips and c.chips['Cylinder'].isChecked()") == true)
T_check "caddy: sides shown" ((CC_py "rt.CC_value = cc_caddy().lines[4].text()") == "24")
CC_py "cc_key(QtCore.Qt.Key_D, '', QtCore.Qt.AltModifier)"
T_check "Alt+D: from R to H" ((CC_py "rt.CC_value = cc_caddy().current") == 1)
CC_py "cc_key(QtCore.Qt.Key_D, '', QtCore.Qt.AltModifier)"
T_check "Alt+D: from H back to R, no UCS pick" ((CC_py "rt.CC_value = cc_caddy().current") == 0 and AlecTools_createSub == undefined)
CC_py "cc_caddy().go_to(4); cc_key(QtCore.Qt.Key_D, '', QtCore.Qt.AltModifier)"
T_check "Alt+D: from a segments box to R" ((CC_py "rt.CC_value = cc_caddy().current") == 0)
CC_py "cc_key(QtCore.Qt.Key_1, '1'); cc_key(QtCore.Qt.Key_2, '2')"
T_check "typed 12 in R" (AlecTools_createTyped[1] == 12)
CC_py "cc_key(QtCore.Qt.Key_O, 'o')"
T_check "O: 12 becomes a diameter of 24, the box is D" (AlecTools_createOptions.diameter and AlecTools_createTyped[1] == 24 and (CC_py "c = cc_caddy(); rt.CC_value = c.lines[0].text() == '24' and c.letters[0][0].text() == 'D' and c.chips['O'].isChecked()") == true)
CC_py "cc_key(QtCore.Qt.Key_O, 'o')"
T_check "O again: radius 12, the box is R" (not AlecTools_createOptions.diameter and AlecTools_createTyped[1] == 12 and (CC_py "rt.CC_value = cc_caddy().letters[0][0].text()") == "R")
T_check "Base: Center lit" ((CC_py "c = cc_caddy(); rt.CC_value = c.chips['Center'].isChecked() and not c.chips['2P'].isChecked()") == true)
CC_py "cc_key(QtCore.Qt.Key_T, 't')"
T_check "T: 2P, its chip lit" (AlecTools_createOptions.baseMode == #twoP and (CC_py "c = cc_caddy(); rt.CC_value = c.chips['2P'].isChecked() and not c.chips['Center'].isChecked()") == true)
CC_py "cc_key(QtCore.Qt.Key_T, 't'); cc_key(QtCore.Qt.Key_T, 't')"
T_check "T twice more: TTR, its chip lit" (AlecTools_createOptions.baseMode == #ttr and (CC_py "rt.CC_value = cc_caddy().chips['TTR'].isChecked()") == true)
CC_py "cc_key(QtCore.Qt.Key_T, 't'); cc_key(QtCore.Qt.Key_T, 't')"
T_check "T twice more: TTT, then Center" (AlecTools_createOptions.baseMode == #center)
CC_py "cc_caddy().chips['3P'].click()"
T_check "3P chip click: 3P" (AlecTools_createOptions.baseMode == #threeP and (CC_py "rt.CC_value = cc_caddy().chips['3P'].isChecked()") == true)
AlecTools_createSetBase #center
CC_py "c = cc_caddy(); c.lines[4].setText('')"
T_check "sides: empty is the default" (AlecCreateCylinder_segs[3] == 24)
CC_py "cc_caddy().reset_field(4)"
T_check "sides: right click = the default" ((CC_py "rt.CC_value = cc_caddy().lines[4].text()") == "24")
CC_py "c = cc_caddy(); c.lines[4].setText('1')"
T_check "sides: at least 3" (AlecCreateCylinder_segs[3] == 3)
CC_py "c = cc_caddy(); c.go_to(0); c.reset_field(4)"
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [5, 0, 0] true
T_check "height step: H takes the keys" ((CC_py "rt.CC_value = cc_caddy().current") == 1)
CC_py "cc_key(QtCore.Qt.Key_Escape, '')"
T_check "Esc closes, no cylinder" (AlecTools_caddyOpen == "" and AlecTools_createRunning == false and objects.count == CC_count)

-- the Circle type, and the types changed from the caddy with the radius kept
AlecTools_createShape = AlecTools_createShapes[3]
AlecCreateCircle_segs = #(6)
AlecTools_createReset()
CC_c = AlecTools_createMake CC_frame [10, 0, 0]
T_check "make: a Circle, radius, steps, centered" (classOf CC_c == Circle and CC_c.radius == 10 and CC_c.steps == 6 and T_near CC_c.pos [10, 20, 0])
delete CC_c
T_check "circle pivot places: 5" ((AlecTools_createShape.pivotFracs()).count == 5)
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [6, 8, 0] true
T_check "circle: the 2nd click defines it" (AlecTools_createStep == #defined and objects.count == CC_count and (AlecTools_createBuildOverlay()).lines.count > 50)
AlecTools_createEnter()
CC_made = selection[1]
T_check "circle made" (CC_made != undefined and classOf CC_made == Circle and CC_made.radius == 10)
if CC_made != undefined do delete CC_made
AlecTools_createReset()
AlecTools_createOptions.baseMode = #threeP
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [10, 0, 0] true
AlecTools_createClick [0, 0] [0, 10, 10] true
T_check "circle 3P: the 3rd point defines it" (AlecTools_createStep == #defined)
AlecTools_createEnter()
CC_made = selection[1]
T_check "circle 3P made in the plane" (CC_made != undefined and classOf CC_made == Circle and abs (CC_made.radius - sqrt 75) < 0.001 and T_near CC_made.pos [5, 5, 5])
if CC_made != undefined do delete CC_made
AlecTools_createOptions.baseMode = #center

AlecTools_createShape = AlecTools_createShapes[1]
AlecTools_createReset()
AlecTools_runPython "create/createCylinderCaddy.py"
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
CC_py "cc_caddy().lines[0].setText('9')"
CC_py "cc_key(QtCore.Qt.Key_E, 'e')"
T_check "E: Sphere, radius kept, its caddy" (AlecTools_createShape.name == "Sphere" and AlecTools_createTyped[1] == 9 and (CC_py "c = cc_caddy(); rt.CC_value = len(c.lines) == 2 and c.lines[0].text() == '9' and 'H' in c.chips") == true)
CC_py "cc_key(QtCore.Qt.Key_E, 'e')"
T_check "E: Circle, steps, no H or W, C and V" (AlecTools_createShape.name == "Circle" and (CC_py "c = cc_caddy(); rt.CC_value = len(c.lines) == 2 and c.lines[1].text() == '6' and 'H' not in c.chips and 'W' not in c.chips and 'B' not in c.chips") == true)
CC_py "cc_key(QtCore.Qt.Key_E, 'e')"
T_check "E: Cylinder again, the tool still on" (AlecTools_createShape.name == "Cylinder" and AlecTools_createRunning and AlecTools_createStep == #base)
CC_py "cc_key(QtCore.Qt.Key_Escape, '')"
T_check "Esc after type changes: closed" (AlecTools_caddyOpen == "" and not AlecTools_createRunning and objects.count == CC_count)

CC_finish()
