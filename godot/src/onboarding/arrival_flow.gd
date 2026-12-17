extends Node
## Lifecycle coordinator: scene-specific movement and suspension arrive as ports.
signal finished
var session: Node
var place_at_dock: Callable
var release_title_camera: Callable
var phase := "idle"

func begin(camera: Camera3D) -> bool:
	if phase!="idle" or session.active(): return false
	phase="arriving"
	var origin:=camera.global_transform; var fov:=camera.fov
	release_title_camera.call()
	place_at_dock.call()
	session.editing_started.connect(_editing,CONNECT_ONE_SHOT)
	session.finished.connect(_finished,CONNECT_ONE_SHOT)
	session.begin(true,origin,fov)
	return true

var _held_for_iris: CanvasLayer
var _held_curtain: Node

func _on_iris_phase(value: String) -> void:
	if value != "idle": return
	if is_instance_valid(_held_curtain) and _held_curtain.phase_changed.is_connected(_on_iris_phase):
		_held_curtain.phase_changed.disconnect(_on_iris_phase)
	if is_instance_valid(_held_for_iris):
		_held_for_iris.process_mode = Node.PROCESS_MODE_INHERIT
	_held_for_iris = null
	_held_curtain = null

var story: CanvasLayer
var dialogue: CanvasLayer
var rooms: Node
var cabin: Node3D
var flock: Node3D

func _editing() -> void: phase="editing"
func reveal_editor() -> void:
	if phase != "arriving" or session == null: return
	session.open_editor()

func _finished(saved: bool) -> void:
	if saved:
		play_story()
	else:
		phase = "idle"
		finished.emit()

func play_story() -> void:
	if is_instance_valid(story): return
	phase = "story"
	story = preload("res://src/onboarding/homecoming.gd").new()
	story.name = "Homecoming"
	story.rooms = rooms
	story.cabin = cabin
	story.flock = flock
	story.place_at_dock = place_at_dock
	add_child(story)
	story.finished.connect(_story_finished, CONNECT_ONE_SHOT)
	story.begin(session.camera, session.player, dialogue, str(session.profile.query().name))
	# When the shared iris is still open/opening over the freshly staged story,
	# hold story time until the circle is fully open so its text starts at 0.
	var curtain = session.curtain if session != null else null
	if is_instance_valid(curtain) and curtain.get("phase") not in [null, "idle"]:
		_held_for_iris = story
		_held_curtain = curtain
		story.process_mode = Node.PROCESS_MODE_DISABLED
		curtain.phase_changed.connect(_on_iris_phase)

func _story_finished() -> void:
	story.queue_free()
	story = null
	phase = "idle"
	finished.emit()

func _exit_tree() -> void:
	if is_instance_valid(_held_curtain) and _held_curtain.phase_changed.is_connected(_on_iris_phase):
		_held_curtain.phase_changed.disconnect(_on_iris_phase)
	_held_for_iris = null
	_held_curtain = null
	place_at_dock=Callable(); release_title_camera=Callable()
