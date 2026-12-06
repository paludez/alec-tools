-- Dimension edit of angles and radii (info, place, re-pick, cancel), their caddies, Face view and Match style.
fileIn (getFilenamePath (getThisScriptFilename()) + "dimension_common.ms")

viewport.setType #view_front
global D_front = viewport.getTM()
viewport.setType #view_top

-- edit an angle and a radius: info, place, re-pick, cancel
global D_ea = AlecDimension_create "angle" (matrix3 1) #([0, 0, 0], D_p 0 100, D_p 60 80) offset:40.0
global D_er = AlecDimension_create "diameter" (matrix3 1) #([0, 0, 0], D_p 0 50) offset:70.0
global D_erad = AlecDimension_create "radius" (transMatrix [300, 0, 0]) #([0, 0, 0], D_p 0 50) offset:25.0
select D_ea
T_check "selected: an angle alone" ((AlecDimension_selected #angle).count == 1 and (AlecDimension_selected #linear).count == 0)
select #(D_er, D_erad)
T_check "selected: radius and diameter together" ((AlecDimension_selected #radius).count == 2)
clearSelection()
AlecDimension_editOpen #(D_ea)
AlecDimension_stage = #moveOffset
AlecDimension_overlay = AlecTools_Overlay()
AlecDimension_editClick [10, 10] (D_p 210 55) true
T_check "angle edit: radius and angle by the click" (T_near (AlecDimension_data D_ea).offset 55 and (AlecDimension_data D_ea).direction == 2)
AlecDimension_editEnd()
T_check "angle edit cancel" (T_near (AlecDimension_data D_ea).offset 40 and (AlecDimension_data D_ea).direction == 1)
AlecDimension_editOpen #(D_ea)
AlecDimension_stage = #repick
AlecDimension_picked = #()
for p in #([5, 5, 0], [105, 5, 0], [5, 105, 0]) do AlecDimension_editClick [10, 10] p true
T_check "angle re-pick: new vertex and sides" (D_at D_ea.transform.row4 [5, 5, 0] and T_near (D_value D_ea) 90)
AlecDimension_editEnd()
T_check "angle re-pick cancel" (D_at D_ea.transform.row4 [0, 0, 0] and T_near (D_value D_ea) 60)
AlecDimension_editOpen #(D_er, D_erad)
AlecDimension_stage = #moveOffset
AlecDimension_editClick [10, 10] [0, 90, 0] true
T_check "radius edit: leader and text by the click" (D_at (AlecDimension_data D_er).pts[2] [0, 50, 0] and T_near (AlecDimension_data D_er).offset 90)
AlecDimension_editEnd()
AlecDimension_editOpen #(D_er)
AlecDimension_stage = #repick
AlecDimension_picked = #()
for p in #([100, 0, 0], [0, 100, 0], [-100, 0, 0]) do AlecDimension_editClick [10, 10] p true
T_check "radius re-pick: new circle, same direction and distance out" (T_near (length (AlecDimension_data D_er).pts[2]) 100 and T_near (AlecDimension_data D_er).offset 120)
AlecDimension_editEnd()

-- the new caddies open, create and edit
for k in #(#linear, #angle, #radius) do
(
	AlecDimension_kind = k
	AlecDimension_section = "DimensionRadius"
	AlecDimension_session = undefined
	python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
	T_check ("create caddy " + k as string) (AlecTools_caddyOpen == "DimensionRadius")
	AlecTools_closeCaddy()
)
for pair in #(#(#angle, D_ea), #(#radius, D_er)) do
(
	AlecDimension_kind = pair[1]
	AlecDimension_editOpen #(pair[2])
	python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
	python.Execute "import AlecTools_caddy as _c\n_d = _c.open_caddies()[0]\n_d.styles_button.click()\n[r for r in _d.style_rows if r.key == 'textHeight'][0].field.enter(9.0)"
	T_check ("edit caddy " + pair[1] as string) (findItem (AlecDimension_data pair[2]).overridesOn "textHeight" > 0)
	AlecTools_closeCaddy()
	T_check ("edit caddy cancel " + pair[1] as string) ((AlecDimension_data pair[2]).overridesOn.count == 0)
)

-- Face view: the text turns to the view's eye and reads left to right there
delete (D_dims())
-- one polygon per glyph
global D_facing = fn facing n eye = (for f = 1 to polyop.getNumFaces n where dot (polyop.getFaceNormal n f) eye > 0.99 collect f).count
global D_fv = D_linear [100, 0, 0] 20
global D_fs = AlecDimension_facedState (AlecDimension_stateOf D_fv) D_front
T_check "face view front: not flipped, tilted up" (not D_fs.textFlip and T_near D_fs.textTilt 90)
AlecDimension_write D_fv D_fs
T_check "face view front: text faces the view" (D_facing D_fv (AlecDimension_toEye D_front) >= 3 and D_facing D_fv D_z > 0)
viewport.setType #view_back
global D_backTM = viewport.getTM()
D_fs = AlecDimension_facedState (AlecDimension_stateOf D_fv) D_backTM
T_check "face view back: flipped" (D_fs.textFlip)
AlecDimension_write D_fv D_fs
T_check "face view back: text faces the view" (D_facing D_fv (AlecDimension_toEye D_backTM) >= 3)
global D_fa = AlecDimension_create "angle" (matrix3 1) #([0, 0, 0], D_p 45 100, D_p 135 80) offset:40.0  -- text along X
global D_persp = (rotateXMatrix -60) * (transMatrix [0, -300, 200])
AlecDimension_write D_fa (AlecDimension_facedState (AlecDimension_stateOf D_fa) (inverse D_persp))
T_check "face view: an angle faces a tilted view" (D_facing D_fa (AlecDimension_toEye (inverse D_persp)) >= 2)
viewport.setType #view_top

-- Match style: style, overrides, sizes and text turn copied, across kinds; the points stay
global D_src = D_linear [100, 0, 0] 20
global D_srcCa = AlecDimension_data D_src
D_srcCa.overrides = AlecDimension_toJson (Dictionary #string #("endType", "dot"))
D_srcCa.overridesOn = #("endType")
D_srcCa.textMult = 2.0
D_srcCa.textTilt = 30.0
global D_mt = AlecDimension_create "radius" (transMatrix [0, 300, 0]) #([0, 0, 0], D_p 0 50) offset:25.0
AlecDimension_editOpen #(D_mt)
AlecDimension_session.pending = AlecDimension_matchedStates AlecDimension_session.pending (AlecDimension_stateOf D_src)
AlecDimension_editAccept()
global D_mtCa = AlecDimension_data D_mt
T_check "match: copied" (D_mtCa.overridesOn as string == #("endType") as string and D_mtCa.textMult == 2.0 and D_mtCa.textTilt == 30.0 and (AlecDimension_fromJson D_mtCa.overrides)["endType"] == "dot")
T_check "match: own kind and points kept" (D_mtCa.dimKind == "radius" and T_near (length D_mtCa.pts[2]) 50 and T_near D_mtCa.offset 25)
AlecDimension_session = undefined
global D_sourceOk = fn sourceOk = (AlecDimension_editOpen #(D_mt); local r = #(AlecDimension_isSource D_src, AlecDimension_isSource D_mt); AlecDimension_session = undefined; r)
T_check "match: a source is another dimension" ((D_sourceOk()) as string == #(true, false) as string)

delete (for o in objects where AlecDimension_data o != undefined or isProperty o #alecDimStyles collect o)
T_end()
