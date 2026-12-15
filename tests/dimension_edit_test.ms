-- Dimension edit of linear dimensions: live values, cancel and OK, offset and re-pick, selection, the caddy open and close.
fileIn (getFilenamePath (getThisScriptFilename()) + "dimension_common.ms")

viewport.setType #view_top
AlecTools_ucs = matrix3 1
AlecDimension_kind = #linear
AlecDimension_section = "DimensionLinear"

-- edit
global D_e = D_linear [100, 0, 0] 20
global D_e2 = D_linear [60, 0, 0] 10 frame:(transMatrix [0, 100, 0])
global D_eCount = polyop.getNumVerts D_e
global D_eTm = D_e.transform
AlecDimension_editOpen #(D_e, D_e2)
AlecDimension_editSet "textRotate" 30.0
AlecDimension_editSet "textOverride" "a <>\nb"
AlecDimension_editOverride "endType" true "none"
T_check "edit: live on all" ((AlecDimension_data D_e).textRotate == 30.0 and (D_overrides D_e2)["endType"] == "none" and T_near (D_maxX (D_lineVerts D_e2)) 60.125)
T_check "edit: info for the caddy" ((AlecDimension_fromJson (AlecDimension_editInfo()))["style"]["endType"] == "none" and (AlecDimension_fromJson (AlecDimension_editInfo()))["on"] == "endType")
AlecDimension_editClearOverrides()
T_check "edit: Clear overrides on both" ((D_overrides D_e).keys.count == 0 and (D_overrides D_e2).keys.count == 0 and (AlecDimension_data D_e).textRotate == 30.0)
AlecDimension_editEnd()
T_check "cancel edit: old values and mesh" ((AlecDimension_data D_e).textRotate == 0.0 and (AlecDimension_data D_e).textOverride == "" and (D_overrides D_e).keys.count == 0 and polyop.getNumVerts D_e == D_eCount and AlecDimension_session == undefined)
AlecDimension_editOpen #(D_e)
AlecDimension_editOverride "endType" true "dot"
AlecDimension_editOverride "scale" true 2.0
T_check "edit: overrides set" ((D_overrides D_e)["endType"] == "dot" and (D_overrides D_e)["scale"] == 2.0)
AlecDimension_editOverride "endType" false "dot"
T_check "edit: one override removed" (not hasDictValue (D_overrides D_e) "endType" and hasDictValue (D_overrides D_e) "scale")
AlecDimension_editOverride "scale" false 2.0
AlecDimension_editSet "prefix" "P "
AlecDimension_editAccept()
T_check "OK edit: kept" ((AlecDimension_data D_e).prefix == "P " and AlecDimension_session == undefined)

-- edit picks
AlecDimension_editOpen #(D_e, D_e2)
AlecDimension_stage = #moveOffset
AlecDimension_overlay = AlecTools_Overlay()
T_check "offset pick: done in one click" (AlecDimension_editClick [10, 10] [0, 150, 0] true == #stop)
T_check "offset pick: each on its plane, one line" (T_near (AlecDimension_data D_e).offset 150 and T_near (AlecDimension_data D_e2).offset 50)
AlecDimension_editEnd()
T_check "cancel after offset: old offsets" (T_near (AlecDimension_data D_e).offset 20 and T_near (AlecDimension_data D_e2).offset 10)
AlecDimension_editOpen #(D_e)
AlecDimension_stage = #repick
AlecDimension_picked = #()
AlecDimension_editClick [10, 10] [10, 10, 0] true
T_check "re-pick: waits for the second point" (AlecDimension_picked.count == 1)
AlecDimension_editTrack (AlecTools_Overlay()) [10, 10] [10, 90, 0] true
T_check "re-pick: shown live" (D_at D_e.transform.row4 [10, 10, 0] and D_at D_e.transform.row1 D_y)
AlecDimension_editShow AlecDimension_session.pending
T_check "re-pick dropped half way: back" (D_at D_e.transform.row4 D_eTm.row4 and D_at D_e.transform.row1 D_x)
AlecDimension_editClick [10, 10] [10, 90, 0] true
T_check "re-pick: new points, distance from P1 kept" (D_at (AlecDimension_data D_e).pts[2] [80, 0, 0] and T_near (AlecDimension_data D_e).offset 20)
AlecDimension_editEnd()
T_check "cancel after re-pick: old transform and points" (D_at D_e.transform.row4 D_eTm.row4 and D_at D_e.transform.row1 D_x and D_at (AlecDimension_data D_e).pts[2] [100, 0, 0])
global D_h2 = D_linear [100, 0, 0] 20
(AlecDimension_data D_h2).direction = 2
global D_rp = AlecDimension_repick (AlecDimension_stateOf D_h2) #([0, 5, 0], [50, 40, 0])
T_check "re-pick horizontal: axis and line stay" (D_at D_rp.tm.row1 D_x and T_near (D_rp.tm.row4.y + D_rp.offset) 20)

-- selection decides: edit or create
select #(D_e, D_h2)
T_check "selected dimensions are edited" ((AlecDimension_selected #linear).count == 2)
clearSelection()

-- the caddies open and close
AlecDimension_session = undefined
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
T_check "create caddy opens" (AlecTools_caddyOpen == "DimensionLinear")
AlecTools_closeCaddy()
AlecDimension_editOpen #(D_e)
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
T_check "edit caddy opens" (AlecTools_caddyOpen == "DimensionLinear")
global D_orange = #()
python.Execute "import AlecTools_caddy as _c\nfrom pymxs import runtime as _rt\n_d = _c.open_caddies()[0]\n_d.styles_button.click()\n_d.style_rows[1].field.enter(1.0)\n_d.style_rows[2].chips['dot'].click()\n_rt.D_orange = ['ffa028' in _d.style_rows[1].name.styleSheet()]"
T_check "edit caddy: a value overrides, live, name orange" ((D_overrides D_e)["lineThick"] == 1.0 and (D_overrides D_e)["endType"] == "dot" and D_orange[1] == true)
python.Execute "import AlecTools_caddy as _c\nfrom pymxs import runtime as _rt\n_d = _c.open_caddies()[0]\n_d.style_rows[1].name.on_right()\n_rt.D_orange = ['ffa028' in _d.style_rows[1].name.styleSheet()]"
T_check "edit caddy: right click on the name removes the override" (not hasDictValue (D_overrides D_e) "lineThick" and hasDictValue (D_overrides D_e) "endType" and D_orange[1] == false)
python.Execute "import AlecTools_caddy as _c\n_c.open_caddies()[0].clear_button.click()"
T_check "edit caddy: Clear overrides" ((D_overrides D_e).keys.count == 0)
AlecDimension_editOverride "endType" true "dot"
AlecTools_closeCaddy()
T_check "edit caddy closed: Cancel" (AlecDimension_session == undefined and (D_overrides D_e).keys.count == 0)

delete (for o in objects where AlecDimension_data o != undefined or isProperty o #alecDimStyles collect o)
T_end()
