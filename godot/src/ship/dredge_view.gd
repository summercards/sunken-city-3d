extends CanvasLayer
## The presenter only reads the winch snapshot. The hull, prizes, timing and
## cancellation belong to the caller, including when a player taps a button.
signal pressed
signal cancelled

const Outfit := preload("res://src/ship/vessel_outfit.gd")
const Cozy := preload("res://src/ui/cozy_ui.gd")
const Art := preload("res://src/ui/illustrated_icons.gd")
const Items := preload("res://src/inventory/item_db.gd")
const BASE := Vector3(0.71, 0.76, 1.68)
const ELBOW := Vector3(0.74, 2.65, 1.98)
const ARM := Vector3(1.18, 2.91, -0.87) - ELBOW
const DRUM := Vector3(-0.30, 1.08, 1.64)
const RAM := BASE + (ELBOW - BASE) * 0.33
const SEA := Color("#174d53")
const CREAM := Color("#fff6de")
const HONEY := Color("#ffc762")
const MINT := Color("#96e2c7")
const PHASE := {"drop":"下钩", "lift":"起吊", "miss":"脱钩", "locked":"上锁的旧箱", "open":"打捞收获"}

var _rig: Node3D
var _original: Node3D
var _original_visible := true
var _arm: Node3D
var _spool: Node3D
var _ram: Node3D
var _line: Node3D
var _hook: Node3D
var _box: Node3D
var _lid: Node3D
var _lock: Node3D
var _slings: Node3D
var _lamp: OmniLight3D
var _camera: Camera3D
var _previous: Camera3D
var _ui := Control.new()
var _act := Button.new()
var _leave := Button.new()
var _state: Dictionary = {}
var _plate := Rect2()
var _paper := Cozy.surface(CREAM, 34)
var _pill := Cozy.surface(SEA, 24)

func _ready() -> void:
	layer = 29
	hide()
	_ui.name = "DredgeControls"
	_ui.set_meta("cozy_skip", true)
	add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.draw.connect(_draw_controls)
	_paper.shadow_size = 9
	_paper.shadow_color = Color("#143e445c")
	_paper.set_border_width_all(3)
	_paper.border_color = Color("#fffdf5")
	_button(_act, "Haul", HONEY)
	_button(_leave, "Leave", Color("#f2e9cf"))
	_leave.text = "Esc  退出"
	_act.pressed.connect(func() -> void: pressed.emit())
	_leave.pressed.connect(func() -> void: cancelled.emit())

func _button(button: Button, key: String, tint: Color) -> void:
	button.name = key
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", Cozy.ui_font())
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_stylebox_override("normal", Cozy.surface(tint, 24))
	button.add_theme_stylebox_override("hover", Cozy.surface(MINT, 24))
	button.add_theme_stylebox_override("pressed", Cozy.surface(Cozy.GOLD, 24))
	button.add_theme_stylebox_override("disabled", Cozy.surface(Color("#e4ecd9"), 24))
	for key_color in ["font_color","font_hover_color","font_pressed_color","font_disabled_color"]:
		button.add_theme_color_override(key_color, SEA)
	_ui.add_child(button)

func clear_view() -> void:
	hide()
	_state = {}
	if is_instance_valid(_camera) and _camera.is_inside_tree() and _camera.current:
		if is_instance_valid(_previous) and _previous.is_inside_tree():
			_previous.make_current()
		else:
			_camera.clear_current()
	if is_instance_valid(_original): _original.visible = _original_visible
	if is_instance_valid(_rig):
		_rig.hide()
		_rig.queue_free()
	_rig = null
	_camera = null
	_previous = null
	_original = null

func _exit_tree() -> void:
	clear_view()

func show_state(boat: Node3D, s: Dictionary) -> void:
	if not is_inside_tree(): return
	if not is_instance_valid(boat) or not PHASE.has(s.get("phase", "")):
		clear_view()
		return
	var model := boat.get_node_or_null("Model") as Node3D
	if model == null or not model.is_inside_tree():
		clear_view()
		return
	if not is_instance_valid(_rig) or _rig.get_parent() != model:
		clear_view()
		_mount(model)
	_state = s
	_animate(str(s.phase), float(s.depth), float(s.progress))
	_layout()
	show()
	_ui.queue_redraw()

func _joint(parent: Node3D, key: String, origin := Vector3.ZERO) -> Node3D:
	var result := Node3D.new()
	result.name = key
	parent.add_child(result)
	result.position = origin
	return result

func _mount(model: Node3D) -> void:
	_original = model.get_node_or_null("VesselOutfit/DavitAndCableDrum") as Node3D
	if _original != null:
		_original_visible = _original.visible
		_original.hide()
	_rig = _joint(model,"DredgeRig")
	# Use the ship's chamfers, palette, materials and mesh batching on all
	# moving parts. The workboat's fixed deck and pedestal stay in place.
	var g := Outfit.new()
	g._mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	g._rod(BASE, ELBOW, 0.156, Outfit.AMBER)
	g._rod(DRUM - Vector3.RIGHT * 0.64, DRUM + Vector3.RIGHT * 0.64, 0.092, Outfit.INK)
	for side: float in Outfit.SIDES:
		g._block(DRUM + Vector3(side * 0.495,-0.16,0),Vector3(0.11,0.39,0.38),Outfit.AMBER)
	g._rod(DRUM + Vector3(0.22,0.16,0),ELBOW + Vector3.UP * 0.18,0.023,Outfit.TEAK)
	g._finish(_rig,"Kingpost")
	_spool = _joint(_rig,"Reel",DRUM)
	for side: float in Outfit.SIDES:
		var end := Vector3.RIGHT * side * 0.39
		g._rod(end - Vector3.RIGHT * 0.045,end + Vector3.RIGHT * 0.045,0.305,Outfit.SEA,16)
		g._rod(end, end + Vector3.UP * 0.29,0.052,Outfit.BRASS)
	for i in 9:
		var start := Vector3.RIGHT * (i - 4.5) * 0.077
		g._rod(start,start + Vector3.RIGHT * 0.077,0.225 if i % 2 else 0.215,Outfit.HONEY,16)
	g._finish(_spool,"Strands")
	_arm = _joint(_rig,"Boom",ELBOW)
	g._rod(Vector3.ZERO,ARM,0.125,Outfit.AMBER)
	for mark: float in [0.71,0.77,0.83]:
		g._rod(ARM * mark,ARM * (mark + 0.027),0.131,Outfit.INK)
	g._rod(Vector3.UP * 0.18,ARM + Vector3.UP * 0.16,0.024,Outfit.TEAK)
	for pin: Vector3 in [Vector3.ZERO,ARM]:
		g._rod(pin - Vector3.RIGHT * 0.19,pin + Vector3.RIGHT * 0.19,0.19,Outfit.INK,14)
		g._rod(pin - Vector3.RIGHT * 0.21,pin + Vector3.RIGHT * 0.21,0.09,Outfit.BRASS,12)
	g._finish(_arm,"Sheaves")
	_ram = _joint(_rig,"Hydraulic")
	g._rod(Vector3.ZERO,Vector3.DOWN,0.075,Outfit.SILVER)
	g._rod(Vector3.ZERO,Vector3.DOWN * 0.56,0.10,Outfit.ORANGE)
	g._finish(_ram,"Piston")
	_line = _joint(_rig,"Fall")
	g._rod(Vector3.ZERO,Vector3.DOWN,0.034,Outfit.INK)
	g._rod(Vector3.RIGHT * 0.023,Vector3.DOWN + Vector3.RIGHT * 0.023,0.016,Outfit.HONEY)
	g._finish(_line,"Cable")
	_hook = _joint(_rig,"Hook")
	g._block(Vector3.ZERO,Vector3(0.19,0.25,0.21),Outfit.AMBER)
	g._rod(Vector3(0,-0.02,-0.115),Vector3(0,-0.02,0.115),0.054,Outfit.INK)
	var point := Vector3(0,-0.105,0)
	for i in 10:
		var tip := point + Vector3(0,-0.054,0).rotated(Vector3.BACK,i * 0.48)
		g._rod(point,tip,0.036,Outfit.INK)
		point = tip
	g._finish(_hook,"Shackle")
	_make_chest(g)
	_previous = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.name = "WinchCloseup"
	_camera.near = 0.075
	if is_instance_valid(_previous):
		_camera.far = _previous.far
		_camera.environment = _previous.environment
		_camera.cull_mask = _previous.cull_mask
	_rig.add_child(_camera)
	_camera.top_level = true
	_camera.make_current()

func _make_chest(g: Outfit) -> void:
	_box = _joint(_rig,"SeaChest")
	# Hollow, plank-built case, rounded lid and front brass lock. The collar
	# and lifting ropes belong to the load, not the hinges.
	g._block(Vector3(0,0.06,0),Vector3(1.02,0.12,0.7),Outfit.TEAK)
	for side: float in Outfit.SIDES:
		g._block(Vector3(side * 0.475,0.29,0),Vector3(0.07,0.42,0.67),Outfit.OAK)
		for i in 3:
			g._block(Vector3(0,0.161+i*0.134,side*0.31),Vector3(1.02,0.132,0.08),Outfit.TEAK if i == 1 else Outfit.OAK)
		for x: float in [-0.37,0.37]:
			g._block(Vector3(x,0.277,side*0.35),Vector3(0.085,0.48,0.045),Outfit.BRASS)
			for y: float in [0.11,0.42]:
				g._rod(Vector3(x,y,side*0.369),Vector3(x,y,side*0.385),0.021,Outfit.INK)
		g._rod(Vector3(-0.52,0.49,side*0.325),Vector3(0.52,0.49,side*0.325),0.038,Outfit.BRASS)
	g._block(Vector3(0,0.39,0),Vector3(0.88,0.07,0.52),Outfit.NAVY)
	g._finish(_box,"Planks")
	_lid = _joint(_box,"HingedLid",Vector3(0,0.51,-0.34))
	var prev := Vector3(0,0,0.68)
	for i in 10:
		var t := PI * (i+1) / 10.0
		var next := Vector3(0,sin(t)*0.225,0.34+cos(t)*0.34)
		var across := Vector3.RIGHT*0.515
		g._quad(prev-across,prev+across,next+across,next-across,Outfit.OAK if i % 2 else Outfit.HONEY)
		for side: float in Outfit.SIDES:
			g._tri(Vector3(0,0,0.34)+across*side,prev+across*side,next+across*side,Outfit.OAK)
			var band := Vector3.RIGHT * 0.37 * side
			g._rod(prev+band,next+band,0.036,Outfit.BRASS)
		prev = next
	g._block(Vector3(0,0.02,0.35),Vector3(1.04,0.056,0.7),Outfit.TEAK)
	g._block(Vector3(0,-0.03,0.703),Vector3(0.117,0.2,0.05),Outfit.BRASS)
	g._finish(_lid,"BarrelTop")
	_lock = _joint(_box,"Padlock",Vector3(0,0.33,0.41))
	g._block(Vector3.ZERO,Vector3(0.24,0.201,0.084),Outfit.AMBER)
	g._rod(Vector3(0,0.014,0.038),Vector3(0,0.014,0.052),0.037,Outfit.INK)
	g._block(Vector3(0,-0.03,0.05),Vector3(0.04,0.07,0.013),Outfit.INK)
	for i in 8:
		var a := Vector3.LEFT.rotated(Vector3.BACK,-i*PI/8.0) * 0.086
		var b := Vector3.LEFT.rotated(Vector3.BACK,-(i+1)*PI/8.0) * 0.086
		g._rod(a+Vector3.UP*0.096,b+Vector3.UP*0.096,0.019,Outfit.INK)
	g._finish(_lock,"Keyhole")
	_slings = _joint(_box,"LiftingSling")
	for side: float in Outfit.SIDES:
		for z: float in [-0.28,0.28]:
			g._rod(Vector3(0,0.986,0),Vector3(side*0.51,0.32,z),0.024,Outfit.HONEY)
	g._finish(_slings,"Ropes")
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0,0.61,0.07)
	_lamp.light_color = Color("#ffdc8f")
	_lamp.omni_range = 2.0
	_lamp.light_energy = 0
	_box.add_child(_lamp)

func _connect_ends(part: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	part.transform = Transform3D(Basis(Quaternion(Vector3.DOWN,d.normalized())).scaled_local(Vector3(1,d.length(),1)),a)

func _animate(phase: String, depth: float, p: float) -> void:
	var landed := phase in ["locked","open"]
	var loaded := landed or phase == "lift"
	var lift := 1.0 if landed else (p if loaded else 0.0)
	var slew := smoothstep(0.0,0.21,depth) if phase == "drop" else 1.0
	if phase == "miss": slew = smoothstep(0.0,0.21,depth)
	var travel := smoothstep(0.45,0.80,lift)
	var seat := smoothstep(0.79,0.91,lift)
	var release := smoothstep(0.91,1.0,lift)
	# Swing out before paying out line. Hoist clear of the gunwale before
	# turning the boom inboard, support the load on deck, then unhook.
	_arm.rotation = Vector3(-0.17*slew + 0.25*smoothstep(0.0,0.45,lift) + 0.30*release,
		lerpf(-0.86*slew,0.25,travel) + 0.12*release,0)
	var tip := _arm.transform * ARM
	_connect_ends(_ram,RAM,_arm.transform * (ARM * 0.52))
	var length := 1.22 + 4.85 * depth
	if loaded:
		length = lerpf(length,0.67,smoothstep(0.0,0.455,lift)) + 0.69*seat - 1.07*release
	var gravity := (_rig.global_basis.inverse() * Vector3.DOWN).normalized().lerp(Vector3.DOWN,travel)
	var sway := 0.105 * sin(5.0*PI*lift) * sin(PI*lift) * (1.0-seat)
	var hook := tip + gravity*length + Vector3(sway,0,sway*0.38)
	_hook.position = hook
	_connect_ends(_line,tip,hook)
	_spool.rotation.x = -(length-1.22) / 0.22
	_box.visible = loaded
	_slings.visible = lift < 0.915
	var deck := Vector3(0.46,0.60,-0.87)
	_box.position = (hook + Vector3(0.104,-1.23,0)).lerp(deck,seat)
	_box.rotation = Vector3(sway*0.49,2.60-0.43*seat+sway*1.8,-sway*0.76)
	var reveal := p if phase == "open" else 0.0
	var unsnap := smoothstep(0.0,0.28,reveal)
	_lock.visible = unsnap < 1.0
	_lock.position = Vector3(0.16*unsnap,0.33+0.20*sin(unsnap*PI),0.41+0.16*unsnap)
	_lock.rotation.z = -0.85 * unsnap
	_lock.scale = Vector3.ONE * maxf(0.01,1.0-smoothstep(0.55,1.0,unsnap))
	var opening := smoothstep(0.19,0.76,reveal)
	_lid.rotation.x = -1.84*opening + 0.15*smoothstep(0.75,1.0,reveal)
	_lamp.light_energy = 0.71 * opening + 0.87 * sin(PI * opening)
	# A level horizon during the haul, followed by a restrained deck close-up.
	var close := smoothstep(0.52,1.0,lift)
	var eye := Vector3(5.1,5.9,-7.8).lerp(Vector3(4.78,3.50,-2.30),close)
	var aim := Vector3(1.03,0.60,0.05).lerp(deck+Vector3(-0.15,0.68,0.25),close)
	var frame := _rig.global_transform.orthonormalized()
	var level := frame.basis.z.slide(Vector3.UP).normalized()
	var horizon := Basis(Vector3.UP.cross(level),Vector3.UP,level)
	var follow := Transform3D(horizon,frame.origin).interpolate_with(frame,close)
	_camera.fov = lerpf(41.0,37.0,close)
	_camera.look_at_from_position(follow * eye,follow * aim,Vector3.UP)

func _layout() -> void:
	var gauge: bool = _state.phase in ["drop","lift","miss"]
	var area := get_viewport().get_visible_rect().size
	var size := Vector2(694,135 if gauge else 80)
	_plate = Rect2(((area-size)*Vector2(0.5,1)-Vector2(0,area.y*0.055)).round(),size)
	_act.disabled = _state.phase in ["lift","miss"] or (_state.phase == "open" and _state.progress < 1.0)
	_act.text = str(_state.hint)
	_act.add_theme_font_size_override("font_size",18 if _act.text.length() > 14 else 20)
	_act.position = _plate.end - Vector2(459,65)
	_act.size = Vector2(312,50)
	_leave.position = _plate.end - Vector2(136,65)
	_leave.size = Vector2(121,50)

func _caption(s: String, center: Vector2, width: float, size: int, tint: Color) -> void:
	var font := Cozy.ui_font()
	var baseline := (font.get_ascent(size)-font.get_descent(size))*0.5
	_ui.draw_string(font,center+Vector2(-width*0.5,baseline),s,HORIZONTAL_ALIGNMENT_CENTER,width,size,tint)

func _draw_controls() -> void:
	if _state.is_empty(): return
	_ui.draw_style_box(_paper,_plate)
	var phase: String = _state.phase
	var y := _plate.end.y - 40
	var text := str(PHASE[phase])
	if phase == "lift" and _state.rating != "": text = str(_state.rating) + " · 起吊"
	var emblem := Art.texture("anchor",true)
	if emblem != null: _ui.draw_texture_rect(emblem,Rect2(_plate.position.x+23,y-17,34,34),false,SEA)
	_caption(text,Vector2(_plate.position.x+143,y),160,22,SEA)
	if phase in ["drop","lift","miss"]:
		_draw_gauge()
	elif phase == "open":
		_draw_rewards(float(_state.progress),_state.reward)

func _draw_gauge() -> void:
	var start := _plate.position + Vector2(39,38)
	var span := _plate.size.x - 78.0
	_ui.draw_style_box(_pill,Rect2(start-Vector2(19,18),Vector2(span+38,36)))
	var zone := Vector2(float(_state.target)*span,0)
	var tolerance := float(_state.width) * span
	for i in 41:
		var tick := start + Vector2(i*span/40,0)
		var size := 9.0 if i%5 == 0 else 4.0
		_ui.draw_line(tick-Vector2(0,size),tick+Vector2(0,size),Color("#7daaa4"),2.0)
	_ui.draw_line(start+zone-Vector2(tolerance,0), start+zone+Vector2(tolerance,0),HONEY,26.0)
	_ui.draw_line(start+zone-Vector2(0,13), start+zone+Vector2(0,13),CREAM,3.0)
	var at := start + Vector2(float(_state.depth)*span,0)
	var inside := absf(float(_state.depth)-float(_state.target)) <= float(_state.width)
	_ui.draw_line(at-Vector2(0,20),at+Vector2(0,20),CREAM,7.0)
	_ui.draw_circle(at,13,SEA)
	_ui.draw_circle(at,10,MINT if inside else Color("#ff9274"))
	_ui.draw_circle(at,4,CREAM)

func _draw_rewards(p: float, reward: Dictionary) -> void:
	if p < 0.35 or reward.is_empty(): return
	var area := _ui.size
	var spacing := minf(149.0,(area.x-128.0)/reward.size())
	var origin := _camera.unproject_position(_box.to_global(Vector3(0,0.48,0)))
	var i := 0
	for id in reward:
		var t := smoothstep(0.35+0.12*i/reward.size(),0.96,p)
		var x := (i - (reward.size()-1)*0.5)*spacing
		var at := origin.lerp(Vector2(minf(area.x*0.65,area.x-0.5*spacing*(reward.size()-1)-70.0)+x,area.y*0.178+absf(x)*0.075),t)
		at.y -= sin(t*PI) * 48
		i += 1
		if t < 0.02: continue
		var r := 42.0 * (t+0.36*sin(t*PI))
		_ui.draw_circle(at+Vector2(0,5),r+4,Color("#14404455"),true,-1,true)
		_ui.draw_circle(at,r+4,HONEY,true,-1,true)
		_ui.draw_circle(at,r,CREAM,true,-1,true)
		var image := Art.texture(str(id))
		if image != null: _ui.draw_texture_rect(image,Rect2(at-Vector2.ONE*r*0.8,Vector2.ONE*r*1.6),false)
		if t <= 0.62: continue
		_ui.draw_style_box(_pill,Rect2(at+Vector2(-59,34),Vector2(118,34)))
		_caption("%s ×%d" % [Items.label(id),reward[id]],at+Vector2(0,51),116,18,CREAM)
		for j in 3:
			var ray := at + Vector2.RIGHT.rotated(-0.41-j*1.27) * (58+19*(1.0-t))
			var size := 4.0 if j%2 == 0 else 6.0
			_ui.draw_colored_polygon(PackedVector2Array([ray-Vector2(0,size*1.6),ray+Vector2(size,0),ray+Vector2(0,size*1.6),ray-Vector2(size,0)]),HONEY)
