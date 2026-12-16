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

var story: CanvasLayer
var dialogue: CanvasLayer
var rooms: Node
var cabin: Node3D
var flock: Node3D

func _editing() -> void: phase="editing"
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

func _story_finished() -> void:
	story.queue_free()
	story = null
	phase = "idle"
	finished.emit()

func _exit_tree() -> void:
	place_at_dock=Callable(); release_title_camera=Callable()
