-- Dimension - Baseline (tools/dimension/dimension.ms, dimensionBuild.ms): level marks and stacked builds, the create clicks (every
-- further click adds a point), OK keeping the dimension being placed, the look changed in an edit, Reset, the caddy's buttons.
fileIn (getFilenamePath (getThisScriptFilename()) + "dimension_common.ms")

AlecTools_ucs = matrix3 1
viewport.setType #view_top
python.Execute "import AlecTools_caddy\nfrom PySide6 import QtWidgets"
global DB_value = undefined

-- builds
T_check "groups: ordinate and baseline are one" (AlecDimension_group "ordinate" == #baseline and AlecDimension_group "baseline" == #baseline)
T_check "text along X" (D_at (AlecDimension_textAlong "ordinate" #([0, 0, 0], [0, 50, 0]) 1) D_x)
global DB_st = AlecDimension_standard()
T_check "level text: 0 is plus-minus, signs" ((AlecDimension_levelText 0.0 DB_st)[1] == bit.intAsChar 177 \
	and (AlecDimension_levelText -50.0 DB_st)[1] == "-" and (AlecDimension_levelText 50.0 DB_st)[1] == "+")
global DB_o = AlecDimension_create "ordinate" (matrix3 1) #([0, 0, 0], [100, 0, 0], [-50, 0, 0], [250, 0, 0]) offset:30.0
global DB_lines = D_lineVerts DB_o
T_check "ordinate: base line past both ends" (D_minX DB_lines < -50 and D_maxX DB_lines > 250)
T_check "ordinate: marks on the far side of the base line" ((D_rangeY DB_lines)[2] > 30 + DB_st["endSize"] - 0.01)
T_check "ordinate: a text at every point" (D_maxX (D_textVerts DB_o) > 250 and D_minX (D_textVerts DB_o) > -50)
global DB_s = AlecDimension_create "baseline" (matrix3 1) #([0, 0, 0], [250, 0, 0], [100, 0, 0]) offset:20.0
global DB_step = AlecDimension_stackStep (AlecDimension_sizes DB_st (AlecDimension_data DB_s))
T_check "stacked: the second line one step out" ((D_rangeY (D_lineVerts DB_s))[2] > 20 + DB_step)
T_check "stacked: the nearest point on the first line" (D_hasVert (D_lineVerts DB_s) [100, 20 + DB_st["lineThick"] / 2, 0] \
	or D_hasVert (D_lineVerts DB_s) [100, 20 - DB_st["lineThick"] / 2, 0])
delete #(DB_o, DB_s)

-- create: 0, P1, base line, then more points
AlecDimension_session = undefined
AlecDimension_kind = #baseline
AlecDimension_section = "DimensionBaseline"
AlecDimension_createReset 1 1 1
T_check "create: level marks, first stage" (AlecDimension_dimKind == "ordinate" and AlecDimension_stage == #first)
D_click [0, 0, 0]
D_click [100, 0, 0]
T_check "create: preview after P1" (AlecDimension_stage == #offset and isValidNode AlecDimension_preview)
D_hover [50, 30, 0]
D_click [50, 30, 0]
global DB_c = AlecDimension_baseNode
T_check "create: one baseline, then more points" ((D_dims()).count == 1 and AlecDimension_stage == #more and (AlecDimension_data DB_c).pts.count == 2)
D_hover [250, 10, 0]
T_check "create: the next point's overlay" (AlecDimension_overlay.lines.count > 0 and (D_dims()).count == 1)
D_click [250, 10, 0]
T_check "create: a click adds a point" ((AlecDimension_data DB_c).pts.count == 3 and D_at (AlecDimension_data DB_c).pts[3] [250, 10, 0])
D_click [0, 40, 0]
T_check "create: the 0 point again adds nothing" ((AlecDimension_data DB_c).pts.count == 3)

-- OK keeps the stacked baseline being placed
AlecDimension_createReset 1 1 2
D_click [0, 200, 0]
D_click [80, 200, 0]
D_hover [40, 230, 0]
AlecDimension_createFinish()
global DB_f = for n in D_dims() where n != DB_c collect n
T_check "OK: the one being placed is made, stacked" (DB_f.count == 1 and (AlecDimension_data DB_f[1]).dimKind == "baseline" and T_near (AlecDimension_data DB_f[1]).offset 30)
AlecDimension_createFinish()
T_check "OK with nothing being placed makes nothing" ((D_dims()).count == 2)

-- edit: the look, Reset, a button edits only its own kind
global DB_l = D_linear [100, 0, 0] 20
select #(DB_c, DB_l)
T_check "selected: only the baseline for Baseline" ((AlecDimension_selected #baseline).count == 1 and (AlecDimension_selected #linear).count == 1)
clearSelection()
AlecDimension_editOpen #(DB_c)
AlecDimension_editSet "kind" "baseline"
T_check "edit: the look changes live" ((AlecDimension_data DB_c).dimKind == "baseline")
AlecDimension_editSet "textMult" 2.0
AlecDimension_editReset()
T_check "edit Reset: the old values, still open" ((AlecDimension_data DB_c).dimKind == "ordinate" and (AlecDimension_data DB_c).textMult == 1.0 and AlecDimension_session != undefined)
AlecDimension_editEnd()

-- the caddies: Reset, OK, Cancel in the title band
AlecDimension_session = undefined
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
python.Execute "rt.DB_value = '|'.join(sorted(b.objectName() for c in AlecTools_caddy.open_caddies() for b in c.findChildren(QtWidgets.QPushButton) if b.objectName() in ('ok', 'cancel', 'reset')))"
T_check "create caddy: open, Reset OK Cancel" (AlecTools_caddyOpen == "DimensionBaseline" and DB_value == "cancel|ok|reset")
AlecTools_closeCaddy()
AlecDimension_editOpen #(DB_c)
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
python.Execute "rt.DB_value = len([b for c in AlecTools_caddy.open_caddies() for b in c.findChildren(QtWidgets.QPushButton) if b.text() == 'Re-pick points'])"
T_check "edit caddy: no re-pick for a baseline" (DB_value == 0)
AlecTools_closeCaddy()
T_check "edit caddy closed" (AlecDimension_session == undefined and AlecTools_caddyOpen == "")

AlecTools_forgetSettings()
delete (for o in objects where AlecDimension_data o != undefined or isProperty o #alecDimStyles collect o)
T_end()
