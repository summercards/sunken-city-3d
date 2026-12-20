extends CanvasLayer
## One traveler, one camera. Main keeps the world suspended until the dialogue closes.
signal finished
const Cozy = preload("res://src/ui/cozy_ui.gd")
const Push = preload("res://src/player/animation/door_push.gd")
const SpeechBubble = preload("res://src/ui/speech_bubble.gd")
const PUNCHLINE := "对哦！海水已经把世界都淹没好多年了呢！太好了！不用工作了！"
const TOUR := ["behind", "house", "sea", "birds", "reaction"]
const LENGTH := {"behind": 2.8, "house": 5.8, "sea": 3.1, "birds": 3.0, "reaction": 1.5}
const RISE_SECONDS := 1.85
## Closer indoor camera once the traveler gets out of bed; it then follows them to the door.
const ROOM_FOLLOW_RATIO := 0.52
var _in_bed := false
const PACE := 1.95
const TURN_SECONDS := 0.52
const READ_PAGES := {"office":"拆开家书", "letter":"笑醒", "wake":"去门口看看"}
const WAKE_SHOUT := "我的猫呢？"
const SHOUT_SECONDS := 2.2
var beat := ""
var elapsed := 0.0
var next_button: Button
var skip_button: Button
var shout_panel: Control
var _shout_pending := false
var _art = preload("res://src/onboarding/dream_art.gd").new()
var _rig = preload("res://src/onboarding/arrival_camera.gd").new()
var _camera: Camera3D
var _player: Node3D
var _dialogue: CanvasLayer
var _back_from: Transform3D
var _back_fov: float
var _returning := false
var rooms: Node
var cabin: Node3D
var flock: Node3D
var place_at_dock: Callable
var _away_from_dock := false
var _gull: Node3D
var _door = preload("res://src/room/room_controller.gd").DoorLeaf.new()
var _steps: Array = []
var _walk_start: Vector3
var _start_yaw: float
var _walk_time := 0.0
var _walk_duration := 0.0
var _stalled := 0.0
var _curtain_mode := -1

func begin(camera: Camera3D, player: Node3D, dialogue: CanvasLayer, traveler: String) -> void:
	layer = 105
	process_priority = player.process_priority + 1
	_camera = camera
	_player = player
	_dialogue = dialogue
	_rig.begin(_camera, _player)
	_art.traveler = traveler
	add_child(_art)
	next_button = _button(Vector2(1120,771), Vector2(286,68), Cozy.GOLD)
	next_button.pressed.connect(advance)
	skip_button = _button(Vector2(1330,63), Vector2(204,52), Cozy.CREAM)
	skip_button.text = "跳过故事  Esc"
	skip_button.pressed.connect(skip)
	_build_shout()
	get_viewport().size_changed.connect(_layout)
	_stage("office")

func _build_shout() -> void:
	# 复用游戏内角色头顶通用气泡（speech_bubble.gd）：同一张奶白纸面、圆角和指向头顶的小尾巴。
	shout_panel = SpeechBubble.new()
	shout_panel.name = "WakeShoutBubble"
	add_child(shout_panel)

func _show_shout() -> void:
	if not is_instance_valid(shout_panel): return
	shout_panel.speak(WAKE_SHOUT, _player, _camera, SHOUT_SECONDS)

func _hide_shout() -> void:
	if is_instance_valid(shout_panel):
		shout_panel.dismiss()

func _layout() -> void:
	var scale_factor := get_viewport().get_visible_rect().size / Vector2(1600,900)
	# Let the paper envelope and its red seal remain clickable as the panel moves.
	next_button.position = Vector2(1248, 813 if beat == "office" else 775) * scale_factor
	skip_button.position = Vector2(1330,63) * scale_factor
	for button in [next_button,skip_button]:
		button.scale = Vector2.ONE * minf(scale_factor.x,scale_factor.y)

func _button(at: Vector2, extent: Vector2, color: Color) -> Button:
	var button := Button.new()
	button.set_meta("cozy_skip",true)
	button.position = at
	button.size = extent
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", Cozy.ui_font())
	button.add_theme_font_size_override("font_size", 23)
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color", Color("#1d3a44"))
		button.add_theme_stylebox_override(state, Cozy.surface(color if state == "normal" else Cozy.MINT, 25))
	add_child(button)
	return button

func _reading_button() -> void:
	# Don't reuse the stamp click that just closed character creation.
	next_button.visible = beat != "office" or not Cozy.motion_enabled or elapsed >= 0.16
	var caption: String = READ_PAGES[beat] if _art.text_complete() else "显示全文"
	next_button.text = caption + "    ↵"

func _stage(id: String) -> void:
	beat = id
	elapsed = 0.0
	_art.start_page(id)
	next_button.visible = id in READ_PAGES
	if next_button.visible:
		_layout()
		_reading_button()
	skip_button.visible = id not in ["closing", "opening"]
	match id:
		"wake":
			_hide_shout()
			_shout_pending = false
			rooms.enter(true)
			if not rooms.is_inside():
				_finish()
				return
			_away_from_dock = true
			rooms.wake_in_room()
			_steps = rooms.path_to_exit()
			if not _steps.is_empty(): _door.close_in(rooms.room)
			_player.preview_expression("happy", 60.0)
			_in_bed = not _steps.is_empty()
			if _in_bed:
				# 起床时面向要走的出口路线（房间/门一侧）坐起下地，不再面向床头背对镜头。
				var toward: Vector3 = _steps.back() - _player.global_position if not _steps.is_empty() else Vector3.ZERO
				toward.y = 0.0
				if toward.length() > 0.05:
					_player.global_rotation.y = atan2(toward.x, toward.z)
				_bed_pose(0.0)
		"rise":
			_begin_room_follow()
			if not Cozy.motion_enabled or not _in_bed: _stage("walk")
		"walk":
			_leave_bed()
			if _shout_pending:
				_shout_pending = false
				_show_shout()
			_begin_walk()
		"door":
			_hide_shout()
			rooms.actor_controller.story_face(rooms.room.global_basis.z)
			_player.play_action(Push.ID)
		"closing":
			_hide_shout()
			# Hand the camera back to the scripted porch tour: the indoor follow
			# rig stops ticking once the traveler reaches the glass door.
			if is_instance_valid(_camera): _camera.process_mode = Node.PROCESS_MODE_DISABLED
			# This is the same layer hidden by the title, not a second iris above it.
			_curtain_mode = rooms.curtain.process_mode
			rooms.curtain.process_mode = Node.PROCESS_MODE_ALWAYS
			rooms.exit(false, _under_black)
			if not rooms.busy: _finish()
		"opening", "behind", "house", "sea", "birds", "reaction":
			if id == "sea":
				# Cut away to open water before resetting the offscreen actor for daily play.
				_return_to_dock()
				_player.set_preview_yaw(PI)
			if id == "birds" and flock.is_visible_in_tree() and flock.get_child_count() > 0:
				_gull = flock.get_child(0) as Node3D
			if id == "reaction": _player.preview_expression("surprised", 10.0)
			_tour(0.0)
		"lines":
			_player.preview_expression("happy", 60.0)
			if Cozy.motion_enabled: _player.celebrate()
			_frame_reaction()
			_dialogue.process_mode = Node.PROCESS_MODE_ALWAYS
			_dialogue.show()
			_dialogue.page_shown.connect(_page_changed)
			_dialogue.closed.connect(_finish, CONNECT_ONE_SHOT)
			var who: String = _art.traveler
			_dialogue.show_sequence([
				{"speaker":who, "text":PUNCHLINE},
				{"speaker":who, "text":"外婆寄来的明明是船票。‘累了，就回来睡一觉。’咦，背面还有一幅画，怎么连船老大的绳结都画上了？"},
				{"speaker":who, "text":"把船票夹进笔记，去跟邻居们打声招呼吧。咕——想吃外婆的生菜卷了。四面全是水，我还得去浇水？！"}
			])

func _begin_walk() -> void:
	_walk_start = _player.global_position
	_start_yaw = _player.body_pivot.rotation.y
	_player.preview_expression("auto")
	var at := _walk_start
	for point: Vector3 in _steps:
		_walk_duration += point.distance_to(at) / PACE
		at = point
	_walk_duration += TURN_SECONDS
	if _steps.is_empty():
		# Legacy layouts without a safe approach: close on the actual wake point.
		_stage("closing")

func _physics_process(delta: float) -> void:
	if beat != "walk": return
	_walk_time += delta
	var here := _player.global_position
	var offset := Vector3.ZERO
	while not _steps.is_empty():
		offset = _steps.front() - here
		offset.y = 0.0
		if offset.length() > (0.035 if _steps.size() == 1 else 0.12): break
		_steps.pop_front()
	var control = rooms.actor_controller
	if _walk_time < TURN_SECONDS and not _steps.is_empty():
		var yaw := atan2(offset.x, offset.z) - _player.global_rotation.y
		_player.set_preview_yaw(lerp_angle(_start_yaw, yaw, smoothstep(0.0, TURN_SECONDS, _walk_time)))
		return
	if not _steps.is_empty():
		if not control.walking(): control.story_face(offset)
		var speed := minf(PACE, offset.length() * 4.0) if _steps.size() == 1 else PACE
		control.story_step(offset, speed, delta)
		_stalled = _stalled + delta if here.distance_to(_player.global_position) < 0.12 * delta else 0.0
		if _stalled > 0.65 or _walk_time > _walk_duration + 2.0:
			# A newly blocked route must not trap the player or warp through furniture.
			control.cancel()
			_stage("closing")
		return
	control.story_step(Vector3.ZERO, 0.0, delta)
	if not control.walking(): _stage("door")

func _under_black() -> void:
	if beat != "closing": return
	_door.restore()
	rooms.actor_controller.story_face(cabin.global_basis * cabin.get_meta("front_godot", Vector3.BACK))
	_stage("opening") # set the shoulder view before uncover_blank samples the actor

func _release_curtain() -> void:
	if _curtain_mode == -1: return
	if rooms.busy: rooms.cancel_transition()
	rooms.curtain.process_mode = _curtain_mode
	_curtain_mode = -1

func _return_to_dock() -> void:
	if not _away_from_dock: return
	_release_curtain()
	_leave_bed()
	_door.restore()
	if rooms.is_inside(): rooms.exit(true)
	place_at_dock.call()
	_camera.refresh()
	_away_from_dock = false

func _view(target: Vector3, offset: Vector3, lens: float) -> void:
	_camera.near = 0.05
	_camera.fov = lens
	_camera.global_transform = Transform3D(Basis.looking_at(-offset), target + offset)

# The collision body stays on the legal bedside tile. Pose the same traveler
# around the hips until the feet are planted there, then resume normal strides.
func _bed_pose(t: float) -> void:
	var bed: Node3D = rooms.room.bed
	var axes := bed.global_basis.orthonormalized()
	var landing := _player.global_position
	var local := bed.to_local(landing)
	var side := signf(local.x)
	var sit := smoothstep(0.0, 0.47, t)
	var swing := smoothstep(0.24, 0.75, t)
	var stand := smoothstep(0.71, 1.0, t)
	var hip: float = _player.left_leg.position.y
	var head: float = _player.head_pivot.position.y
	var pillow := bed.to_global(Vector3(side * 0.255, 0.62, -0.72))
	var rest := pillow + axes.z * (head - hip)
	rest.y = bed.to_global(Vector3(0, 0.53, 0)).y + 0.15
	var edge := bed.to_global(Vector3(local.x, 0.53, local.z))
	edge.y = rest.y
	var center := rest.lerp(edge, swing)
	center.y = lerpf(center.y, landing.y + hip, stand)
	var yaw := lerp_angle(axes.get_euler().y, _player.global_rotation.y, swing)
	var pitch := lerpf(-1.36, 0.10, sit) * (1.0 - stand)
	var torso := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	_player.body_pivot.global_transform = Transform3D(torso, center - torso.y * hip)
	for leg in [_player.left_leg, _player.right_leg]:
		leg.rotation.x = -1.48 * (1.0 - swing) - pitch
	for knee in [_player.left_knee, _player.right_knee]:
		knee.rotation.x = 0.65 * sin(PI * swing)
	_player.sync_visual_pose()

func _leave_bed() -> void:
	if not _in_bed: return
	_in_bed = false
	_bed_pose(1.0)

## Getting off the bed uses a closer indoor lens than the wide room overview,
## and from then on the camera follows the traveler until the curtain closes.
func _begin_room_follow() -> void:
	if not Cozy.motion_enabled or not is_instance_valid(_camera) or not is_instance_valid(_player):
		return
	if not rooms.is_inside():
		return
	var pose: Dictionary = rooms.room.camera_pose()
	var close: float = float(pose.distance) * ROOM_FOLLOW_RATIO
	_camera.orbit_dir = pose.dir
	_camera.orbit_only = false
	_camera.pose_lock = false
	_camera.distance = close
	_camera.process_mode = Node.PROCESS_MODE_INHERIT
	_camera.restore_follow(_player)
	_camera.fov = _camera.cam_fov
	_camera.near = _camera.cam_near

func _frame_porch() -> void:
	# One unbroken arc: a low shoulder reveal, then a rising pullback past the deck.
	var p := _player.global_position
	var axes := _player.global_basis.orthonormalized()
	var seconds := float(rooms.curtain.OPEN_SECONDS)
	var span := seconds + float(LENGTH.behind) + float(LENGTH.house)
	var time := elapsed
	if beat != "opening": time += seconds
	if beat == "house": time += float(LENGTH.behind)
	var u := clampf(time / span, 0.0, 1.0) if Cozy.motion_enabled else (1.0 if beat == "house" else 0.0)
	# Start on the deck side of the glazing, swing clear of the awning before
	# pulling out. Interpolate distance logarithmically for an even change in scale.
	var angle := lerpf(-0.17, 2.94, smoothstep(0.0, 1.0, pow(u, 1.22)))
	var pull := smoothstep(0.31, 0.98, u)
	var radius := 2.12 * pow(11.5, pull)
	var widen := inverse_lerp(2.12, 2.12 * 11.5, radius)
	var center := p.lerp(cabin.global_position.lerp(p, 0.5), widen)
	var rise := 0.48 * smoothstep(0.0, 0.65, u) + 10.2 * widen
	var eye := center + axes * Vector3(-sin(angle)*radius, 1.90 + rise, -cos(angle)*radius)
	var aim := center + axes * Vector3(-0.40, 1.62, 0.25).lerp(Vector3.UP * 4.05, widen)
	_view(aim, eye - aim, lerpf(48.0, 39.0, pull))

func _tour(t: float) -> void:
	var p := _player.global_position
	var axes := _player.global_basis.orthonormalized()
	match beat:
		"opening", "behind", "house": _frame_porch()
		"sea":
			var eye := p + axes * Vector3(-4.0 - 2.0 * t, 3.2 + t, -6.0)
			var across := axes * Vector3(lerpf(9.0, 2.0, t), -3.8, -21.0)
			_view(eye + across, -across, 48.0)
		"birds":
			if is_instance_valid(_gull) and _gull.is_visible_in_tree():
				var aim := _gull.global_position
				aim.y = flock.global_position.y + _gull.altitude
				_view(aim, axes * Vector3(-2.5 + t, 1.6 + t, 6.6), 32.0)
			else:
				_view(cabin.global_position + Vector3.UP * 8.0, axes * Vector3(9, 4, -19), 39.0)
		"reaction": _frame_reaction()

func _frame_reaction() -> void:
	var center: Vector3 = _player.head_pivot.global_position - Vector3.UP * 0.21
	_view(center, _player.global_basis * Vector3(-0.36, 0.12, -3.55), 35.0)

func _page_changed(index: int) -> void:
	if index != 1: return
	_returning = true
	elapsed = 0.0
	_back_from = _camera.global_transform
	_back_fov = _camera.fov
	_player.preview_expression("auto")

func _process(delta: float) -> void:
	if beat.is_empty(): return
	elapsed += delta
	var motion := Cozy.motion_enabled
	match beat:
		"office", "letter", "wake":
			var reading: bool = not _art.text_complete()
			_art.sample(elapsed)
			if not next_button.visible or (reading and _art.text_complete()): _reading_button()
			if beat == "wake" and _in_bed: _bed_pose(0.0)
		"rise":
			_bed_pose(elapsed / RISE_SECONDS)
			if elapsed >= RISE_SECONDS: _stage("walk")
		"door":
			var progress: float = _player.action_progress() if not _player.action_playback().is_empty() else 1.0
			_door.open_to(smoothstep(Push.CONTACT, 1.0, progress))
			if progress >= 1.0: _stage("closing")
		"walk":
			pass
		"closing": pass
		"opening":
			if motion: _frame_porch()
			if not rooms.busy:
				_release_curtain()
				_stage("behind")
		"lines":
			if _returning:
				var t := smoothstep(0.0,1.15,elapsed) if motion else 1.0
				_rig.blend_back(_camera,t,_back_from,_back_fov)
				if t >= 1.0: _returning = false
		_:
			var length: float = LENGTH[beat] if motion else 0.85
			if motion: _tour(smoothstep(0.0, length, elapsed))
			if elapsed >= length:
				var next := TOUR.find(beat) + 1
				_stage(TOUR[next] if next < TOUR.size() else "lines")

func _input(event: InputEvent) -> void:
	if beat.is_empty(): return
	if event is InputEventKey:
		if event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			skip()
		elif beat != "lines":
			get_viewport().set_input_as_handled()
			if event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]: advance()
	elif event is InputEventMouseButton and beat == "office" and next_button.visible and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _art.hits_letter(event.position):
			get_viewport().set_input_as_handled()
			advance()

func advance() -> void:
	if beat not in READ_PAGES or not next_button.visible: return
	if not _art.text_complete():
		_art.reveal_all()
		_reading_button()
		return
	match beat:
		"office": _stage("letter")
		"letter": _stage("wake")
		"wake":
			_shout_pending = true
			_stage("rise")

func skip() -> void:
	if beat == "lines": _dialogue.close_line()
	else: _finish()

func _restore() -> void:
	_hide_shout()
	if is_instance_valid(_camera): _rig.finish(_camera)
	if is_instance_valid(_player):
		_player.set_preview_yaw(0.0)
		_player.preview_expression("auto")
		_player.end_celebration()
	if is_instance_valid(_dialogue) and _dialogue.page_shown.is_connected(_page_changed):
		_dialogue.page_shown.disconnect(_page_changed)

func _finish() -> void:
	if beat.is_empty(): return
	beat = ""
	hide()
	_return_to_dock()
	_restore()
	finished.emit()

func _exit_tree() -> void:
	if beat.is_empty(): return
	if is_instance_valid(rooms) and rooms.is_inside_tree() and not rooms.get_parent().is_queued_for_deletion():
		_return_to_dock()
	else:
		_door.restore()
	_restore()
