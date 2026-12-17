extends Node
## Injected transaction boundary. Owns temporary presentation and disposable UI.
signal finished(saved: bool)
signal editing_started
const CameraRig = preload("res://src/onboarding/arrival_camera.gd")
const CreationStage = preload("res://src/avatar/creation_stage.gd")
var profile: RefCounted
var player: Node3D
var camera: Camera3D
var save: Callable
var first_save: Callable
## Optional injected port: hide/restore live-world presentation for the studio stage.
var stage_world: Callable
## Shared black iris curtain for first-creation enter/exit transitions.
var curtain: Node
var editor: CanvasLayer
var phase := "idle"
var first_creation := false
var _rig = CameraRig.new()
var _tween: Tween
var _focus_tween: Tween
var _yaw_tween: Tween
var _focus_mode := "body"
var _stage: Node3D

func active() -> bool: return phase!="idle"

func _open_stage() -> void:
	if not first_creation or is_instance_valid(_stage): return
	# The studio is a standalone solid backdrop: suspend the live world while
	# it is shown and restore the exact world presentation when leaving.
	if stage_world.is_valid(): stage_world.call(true)
	_stage = CreationStage.new()
	_stage.name = "CreationStage"
	add_child(_stage)
	_stage.build(player, CreationStage.view_from_player(player))
	_stage.attach_camera(camera)

func _clear_stage() -> void:
	if is_instance_valid(_stage):
		_stage.detach_camera()
		_stage.visible = false
		_stage.queue_free()
	_stage = null
	if stage_world.is_valid(): stage_world.call(false)

func stage() -> Node3D:
	return _stage if is_instance_valid(_stage) else null

func begin(first: bool, origin := Transform3D.IDENTITY, origin_fov:=31.0) -> bool:
	if active(): return false
	first_creation=first; phase="arriving"
	_focus_mode="body"
	_rig.begin(camera,player)
	if first:
		# First creation enters under the black iris: snap the studio camera
		# directly (no camera-move transition); the editor opens after uncover.
		_open_stage()
		player.set_preview_yaw(PI - 0.24)
		_rig.portrait(camera,player,1.0,camera.global_transform,camera.fov,"body")
		return true
	# Turn character's preview body to face the portrait camera (which stands on the
	# seaward side so the solar cabin is framed behind the traveler). When leaving,
	# preview yaw resets to 0.0 so the traveler faces the solar cabin!
	_rotate_preview(PI - 0.24, 0.4)
	var from: Transform3D=camera.global_transform
	var fov: float=camera.fov
	_tween=create_tween()
	_tween.tween_method(func(t: float): _rig.portrait(camera,player,t,from,fov),0.0,1.0,0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_open_editor)
	return true

func open_editor() -> void:
	if phase != "arriving" or is_instance_valid(editor): return
	_open_editor()

func _open_editor() -> void:
	# New travelers are photographed on the standalone studio built in begin();
	# editing an existing traveler keeps the live-world portrait backdrop.
	phase="editing"
	editor=preload("res://src/avatar/avatar_editor.gd").new()
	editor.draft=profile.query(); editor.first_creation=first_creation
	editor._rotation = PI - 0.24
	editor.draft_preview_requested.connect(_preview)
	editor.focus_requested.connect(_focus)
	editor.rotate_requested.connect(_rotate_preview)
	editor.expression_requested.connect(player.preview_expression)
	editor.cancel_requested.connect(cancel)
	editor.save_requested.connect(_commit)
	add_child(editor)
	editing_started.emit()

func _rotate_preview(angle: float, duration:=0.2) -> void:
	if _yaw_tween and _yaw_tween.is_valid(): _yaw_tween.kill()
	var from: float = player.body_pivot.rotation.y
	_yaw_tween=create_tween()
	_yaw_tween.tween_method(func(t: float): player.set_preview_yaw(lerp_angle(from,angle,t)),0.0,1.0,duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_yaw_tween.tween_callback(func(): player.set_preview_yaw(angle))

func _preview(draft: Dictionary) -> void:
	player.apply_avatar(draft)
	if player.has_method("trigger_customize_pulse"): player.trigger_customize_pulse()
	if _focus_mode=="face": _focus(_focus_mode)

func _focus(mode: String) -> void:
	if phase!="editing": return
	_focus_mode=mode
	if _focus_tween and _focus_tween.is_valid(): _focus_tween.kill()
	var origin:=camera.global_transform; var fov:=camera.fov
	_focus_tween=create_tween()
	_focus_tween.tween_method(func(t: float): _rig.portrait(camera,player,t,origin,fov,mode),0.0,1.0,0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _commit(draft: Dictionary) -> void:
	if phase!="editing": return
	var before: Dictionary=profile.query()
	var result: Dictionary=profile.commit(draft)
	if result.ok:
		result = first_save.call(save) if first_creation and first_save.is_valid() else save.call()
	if not result.get("ok",false):
		profile.from_dict(before)
		player.apply_avatar(draft)
		editor.save_failed(str(result.get("reason","存储失败")))
		return
	leave(true)

func cancel() -> void:
	if phase!="editing" or first_creation: return
	player.apply_avatar(profile.query())
	leave(false)

func leave(saved: bool) -> void:
	phase="leaving"
	player.preview_expression("auto")
	if _focus_tween and _focus_tween.is_valid(): _focus_tween.kill()
	if _yaw_tween and _yaw_tween.is_valid(): _yaw_tween.kill()
	if first_creation and is_instance_valid(curtain) and curtain.has_method("cover_blank"):
		# Finish character creation with the shared black iris: close over the
		# studio (editor still visible), swap to the restored world/story under
		# black, then open. No camera-move blend.
		_focus_mode="body"
		await curtain.cover_blank()
		if is_instance_valid(editor): editor.queue_free()
		editor=null
		player.set_preview_yaw(0.0)
		_clear_stage()
		_rig.finish(camera)
		finished.emit(saved)
		await curtain.uncover_blank()
		phase="idle"
		return
	_rotate_preview(0.0, 0.6)
	_focus_mode="body"
	if is_instance_valid(editor): editor.queue_free()
	editor=null
	var origin:=camera.global_transform; var fov:=camera.fov
	_tween=create_tween()
	_tween.tween_method(func(t: float): _rig.blend_back(camera,t,origin,fov),0.0,1.0,1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func():
		_clear_stage()
		_rig.finish(camera); phase="idle"; finished.emit(saved))

func _exit_tree() -> void:
	if _tween and _tween.is_valid(): _tween.kill()
	if _focus_tween and _focus_tween.is_valid(): _focus_tween.kill()
	if _yaw_tween and _yaw_tween.is_valid(): _yaw_tween.kill()
	_clear_stage()
	if is_instance_valid(camera): _rig.finish(camera)
	save=Callable()
