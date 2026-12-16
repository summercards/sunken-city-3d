extends Node3D
## 只驱动视觉。每份实例独立持有变色参数，位置和交互由外部控制器持有。
const MaterialLib = preload("res://src/diving/uw_materials.gd")
var _skin: ShaderMaterial
var _player: AnimationPlayer
var _motion := "swim"
var _rate := 1.0
var _enraged := false


func _ready() -> void:
	_skin = ShaderMaterial.new()
	_skin.shader = preload("res://shaders/fauna/pelagic.gdshader")
	MaterialLib.register_external(_skin)
	for mesh: MeshInstance3D in $Visual.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _skin
		mesh.extra_cull_margin = 0.34
	set_enraged(_enraged)
	_player = $Visual.find_child("*AnimationPlayer*", true, false) as AnimationPlayer
	if _player == null:
		push_error("缺少生物动画播放器 " + name)
		return
	# 动作资源在所有实例间共享，同一剪辑始终采用同一循环方式。
	for clip in ["swim", "idle"]:
		if _player.has_animation(clip):
			_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	set_motion(_motion, _rate)


func set_motion(state: String, speed: float = 1.0) -> void:
	_motion = state if state in ["idle", "swim", "attack"] else "swim"
	_rate = clampf(speed, 0.0, 6.0)
	if _player == null:
		return
	_player.speed_scale = _rate
	if _player.current_animation != _motion:
		_player.play(_motion, 0.13)


func set_enraged(active: bool) -> void:
	_enraged = active
	if _skin != null:
		_skin.set_shader_parameter("rage", 1.0 if active else 0.0)


func _exit_tree() -> void:
	if _skin != null:
		MaterialLib.unregister_external(_skin)
