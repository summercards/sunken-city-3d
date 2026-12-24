extends CanvasLayer
## A separate cutaway room. The live sailor, moored boat and inventory remain
## owned by Main. Only the appearance and the movement rig are reproduced here.
signal hold_requested
signal exited

const Traveler := preload("res://src/player/character.gd")
const Interior := preload("res://src/ship/cabin_interior.gd")
const SPEED := 2.65
const WALK_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]
const TARGETS := {
	"exit": Vector3(0, 2.94, -2.36),
	"hold": Vector3(3.25, 1.28, 0.38),
	"lamp": Vector3(-1.94, 1.58, -1.74),
}
const NAMES := {"exit":"回甲板", "hold":"物资箱", "lamp":"床头灯"}

var walker: Traveler
var _shell: SubViewportContainer
var _view: SubViewport
var _interior: Interior
var _camera: Camera3D
var _hints := {}
var _footer: Label
var _suspended := false
var _keys := {}


func _init() -> void:
	name = "ShipCabin"
	layer = 37
	hide()
	set_physics_process(false)


func open_cabin(player: Node3D) -> void:
	if is_open(): return
	_shell = SubViewportContainer.new()
	_shell.name = "CabinView"
	_shell.stretch = true
	_shell.mouse_filter = Control.MOUSE_FILTER_STOP
	_shell.set_meta("cozy_skip", true)
	add_child(_shell)
	_shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view = SubViewport.new()
	_view.name = "Interior"
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_shell.add_child(_view)
	_interior = Interior.new()
	_view.add_child(_interior)
	_interior.build()
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.environment = _interior.environment
	_view.add_child(_camera)
	_camera.look_at_from_position(Vector3(0, 8.1, 10), Vector3(0, 1.50, 0), Vector3.UP)
	_camera.make_current()

	walker = Traveler.new()
	walker.name = "CabinSailor"
	_view.add_child(walker)
	walker.build()
	if is_instance_valid(player) and player.has_meta("avatar_appearance"):
		walker.apply_avatar({"appearance":player.get_meta("avatar_appearance"),
			"morphs":player.get_meta("avatar_morphs", {})})
	walker.walk_phase_scale = 1.85
	walker.set_grounded_motion(true)
	walker.position = Vector3(0, 0.055, 0.38)
	_label("远洋小屋", 23).position = Vector2(26, 20)
	_footer = _label("", 18)
	for action in TARGETS:
		_hints[action] = _label(NAMES[action], 16)
	_view.size_changed.connect(_layout)
	show()
	set_suspended(false)
	_layout()


func present_sky(hour: float, weather: Dictionary) -> void:
	if is_open(): _interior.set_sky(hour,weather)


func is_open() -> bool:
	return _shell != null


func set_suspended(value: bool) -> void:
	_keys.clear()
	_suspended = value
	set_physics_process(is_open() and not value)
	if not is_open(): return
	walker.set_walking(false)
	walker.walk_speed_ratio = 0.0
	if not value: _refresh_labels()


func close_cabin() -> void:
	if not is_open(): return
	set_suspended(true)
	hide()
	_view.size_changed.disconnect(_layout)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_shell.queue_free()
	_shell = null
	_camera = null
	_interior = null
	_view = null
	walker = null
	_footer = null
	_hints.clear()
	exited.emit()


func near_action() -> String:
	if not is_open(): return ""
	var pos := Vector2(walker.position.x, walker.position.z)
	var nearest := ""
	var best := 1.38
	for key in TARGETS:
		var marker: Vector3 = TARGETS[key]
		var distance := pos.distance_to(Vector2(marker.x, marker.z))
		if distance < best:
			best = distance
			nearest = key
	return nearest


# Main owns U, Esc and O. While the hold is open all input stays with that panel.
func handle_input(event: InputEvent) -> bool:
	if not is_open() or _suspended or not event is InputEventKey: return false
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if code in WALK_KEYS:
		if event.pressed: _keys[code] = true
		else: _keys.erase(code)
		return true
	if code != KEY_E: return false
	if event.pressed and not event.echo:
		match near_action():
			"exit": close_cabin()
			"hold": hold_requested.emit()
			"lamp":
				_interior.toggle_lamp()
				_refresh_labels()
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: _keys.clear()


func _physics_process(delta: float) -> void:
	if not is_open() or _suspended: return
	var x := int(_keys.has(KEY_D) or _keys.has(KEY_RIGHT)) - int(_keys.has(KEY_A) or _keys.has(KEY_LEFT))
	var z := int(_keys.has(KEY_S) or _keys.has(KEY_DOWN)) - int(_keys.has(KEY_W) or _keys.has(KEY_UP))
	var direction := Vector3(x, 0, z).normalized()
	var motion: Dictionary = walker.move_ground(direction * SPEED * delta, delta)
	var moved: Vector3 = motion.moved
	var speed := Vector2(moved.x, moved.z).length() / maxf(delta, 0.0001)
	var moving := speed > 0.03
	if moving != (walker.walk_speed_ratio > 0.0): walker.set_walking(moving)
	walker.walk_speed_ratio = clampf(speed / SPEED, 0.0, 1.0) if moving else 0.0
	if not direction.is_zero_approx():
		walker.body_pivot.rotation.y = lerp_angle(walker.body_pivot.rotation.y,
			atan2(direction.x, direction.z), 1.0 - exp(-17.0 * delta))
	_refresh_labels()


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_meta("cozy_skip", true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("fff3cf"))
	label.add_theme_color_override("font_outline_color", Color("153849"))
	label.add_theme_constant_override("outline_size", 5)
	_shell.add_child(label)
	return label


func _refresh_labels() -> void:
	var current := near_action()
	for key in _hints:
		var tag: Label = _hints[key]
		var active: bool = current == key
		var title: String = NAMES[key]
		if active and key == "lamp":
			title = "关灯" if _interior.lamp.visible else "开灯"
		tag.text = ("E  " if active else "") + title
		tag.modulate = Color("ffdb85") if active else Color.WHITE


func _layout() -> void:
	if not is_open() or _view.size.y == 0: return
	var bounds := Vector2(_view.size)
	_camera.size = maxf(7.05, 9.55 * bounds.y / maxf(1.0, bounds.x))
	for action in _hints:
		var tag: Label = _hints[action]
		var point: Vector3 = TARGETS[action]
		tag.size = Vector2(130, 32)
		tag.position = (_camera.unproject_position(point) - tag.size * 0.5).round()
	_footer.text = "WASD  移动     E  互动     O  船舱     U / Esc  回甲板" if bounds.x >= 520 else "WASD 移动 · E 互动 · U 回甲板"
	_footer.size = Vector2(bounds.x, 36)
	_footer.position = Vector2(0, bounds.y - 52)
