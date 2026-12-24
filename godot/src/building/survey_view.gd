extends PanelContainer
const Boundary=preload("res://src/building/survey_boundary.gd")
const Plan=preload("res://src/building/estate_plan.gd")
var preview: Node3D
var editor
var turn:=0
var report: Dictionary={}
var notice:=Label.new()
var rotate:=Button.new()
var accept:=Button.new()
var back:=Button.new()
var refresh_left:=0.0

func setup(controller) -> void:
	editor=controller
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("ffefd3")
	style.set_corner_radius_all(18)
	style.set_content_margin_all(16)
	add_theme_stylebox_override("panel",style)
	var col:=VBoxContainer.new()
	add_child(col)
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_font_size_override("font_size",21)
	col.add_child(notice)
	var tips:=Label.new()
	tips.text="右键拖动或 Q / E 旋转视角    ·    R 旋转图纸"
	tips.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	tips.add_theme_color_override("font_color",Color("605140"))
	col.add_child(tips)
	var line:=HBoxContainer.new()
	line.alignment=BoxContainer.ALIGNMENT_CENTER
	col.add_child(line)
	rotate.text="转图纸  R"
	accept.text="确认围地  Enter"
	back.text="收起  Esc"
	for button in [rotate,accept,back]:
		button.custom_minimum_size=Vector2(190,48)
		button.focus_mode=Control.FOCUS_NONE
		line.add_child(button)
	rotate.pressed.connect(change_direction)
	accept.pressed.connect(stake)
	back.pressed.connect(editor.close)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal=Control.GROW_DIRECTION_BOTH
	grow_vertical=Control.GROW_DIRECTION_BEGIN
	offset_top-=32
	offset_bottom-=32
	hide()

func start() -> void:
	turn=0
	show()
	refresh()

func change_direction() -> void:
	turn=(turn+1)%4
	refresh()

func refresh() -> void:
	refresh_left=0.4
	var next: Dictionary=editor.service.measure(turn)
	if next==report: return
	report=next
	if preview: preview.queue_free()
	var ok: bool=report.reason==""
	accept.disabled=not ok
	notice.text="潮汐小筑  ·  35 × 25 米 + 引桥  ·  "+["东","北","西","南"][turn]+"  /  "+("可选址，暂不扣费" if ok else str(report.reason))
	notice.add_theme_color_override("font_color",Color("166659") if ok else Color("ac3424"))
	if report.mark.is_empty(): return
	preview=Boundary.new()
	editor.add_child(preview)
	preview.global_position=Plan.Catalog.ORIGIN
	preview.draw_site(report.mark,false,ok)

func stake() -> void:
	if accept.disabled: return
	var outcome: Dictionary=editor.service.stake(report.mark)
	if not outcome.ok:
		refresh()
		return
	editor.close()
	editor.hud.toast("围栏已设好 · 按 K 交料后才开始第一期")

func finish() -> void:
	hide()
	report={}
	if preview: preview.queue_free()

func handle(event: InputEvent) -> bool:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		editor.camera.orbit(-event.relative.x*0.006,-event.relative.y*0.004)
		return true
	if not event is InputEventKey: return false
	var key: int=event.physical_keycode if event.physical_keycode else event.keycode
	if event.pressed and key in [KEY_Q,KEY_E]:
		editor.camera.orbit(0.18 if key==KEY_Q else -0.18,0.0)
		return true
	if event.pressed and not event.echo:
		match key:
			KEY_R: change_direction()
			KEY_ENTER,KEY_KP_ENTER: stake()
			KEY_ESCAPE: editor.close()
	return true
