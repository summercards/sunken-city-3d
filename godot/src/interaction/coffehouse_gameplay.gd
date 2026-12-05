extends Node3D
## 只绑定本设施的四把吧凳与咖啡师。角色控制器拥有唯一坐姿状态。
const SeatSpot = preload("res://src/interaction/bar_seat.gd")
const TalkSpot = preload("res://src/interaction/barista_interactable.gd")
const NpcActor = preload("res://src/npc/npc_actor.gd")
const STOOLS := ["bar_stool_025", "bar_stool_026", "bar_stool_027", "bar_stool_028"]
const BARISTA_ID := "coffehouse/barista"
const BARISTA_NAME := "咖啡师"

signal modal_changed(active: bool)
var _actor
var _dialogue
var _interaction_allowed: Callable
var _seats: Array[Node3D] = []
var _barista_spot: Node3D
var _show_stand := false
var _talking := false

func bind(facility: Node3D, controller, dialogue, interaction_allowed: Callable) -> void:
	_actor = controller
	_dialogue = dialogue
	_interaction_allowed = interaction_allowed
	for stool_name: String in STOOLS:
		var stool := facility.get_node_or_null("Visual/Furnishings/" + stool_name) as Node3D
		if stool == null or not stool.get_node_or_null("Seat") is Marker3D or not stool.get_node_or_null("Stand") is Marker3D:
			continue
		var seat := SeatSpot.new()
		seat.name = "SeatInteraction"
		seat.configure(stool, _can_sit, _sit)
		stool.add_child(seat)
		_seats.append(seat)
	var marker := facility.get_node_or_null("BaristaStand") as Marker3D
	if marker != null:
		var body := NpcActor.new()
		body.name = "Barista"
		marker.add_child(body)
		body.configure({"id": BARISTA_ID, "display_name": BARISTA_NAME, "appearance": {
			"hair_style": "bun", "hair_color": "cocoa", "top": "vest", "top_color": "cream", "bottom": "trousers", "bottom_color": "navy", "hat": "none"}})
		var talk := TalkSpot.new()
		talk.name = "TalkInteraction"
		talk.configure(body, _can_talk, _talk)
		marker.add_child(talk)
		_barista_spot = talk
	_dialogue.conversation_advance.connect(close_dialogue)
	_dialogue.closed.connect(_on_dialogue_closed)
	_actor.state_changed.connect(_on_actor_state_changed)

func _can_sit(spot: Node3D) -> bool:
	return _interaction_allowed.call() and _actor.bar_entry_feet(spot.seat_marker, spot.stand_marker).is_finite()

func _sit(spot: Node3D) -> Dictionary:
	if not _seats.has(spot) or not _interaction_allowed.call() or not _actor.sit_at_bar(spot.seat_marker, spot.stand_marker):
		return {"blocked": "请走到吧凳外侧的空地上"}
	_show_stand = false
	return {"event": "bar_seated"}

func _current_seat() -> Node3D:
	var marker: Marker3D = _actor.bar_seat()
	if not is_instance_valid(marker): return null
	for spot: Node3D in _seats:
		if is_instance_valid(spot) and spot.seat_marker == marker and spot.is_visible_in_tree(): return spot
	return null

func _can_talk() -> bool:
	return not _talking and _interaction_allowed.call() and _current_seat() != null

func _talk() -> Dictionary:
	if not _can_talk(): return {"blocked": "请先坐到吧台座位上"}
	_talking = true
	_dialogue.present_conversation(BARISTA_NAME, "欢迎。今天海风正好，坐一会儿再出发吧。", "", false, [], "结束交谈")
	modal_changed.emit(true)
	return {"event": "barista_talk"}

func is_talking() -> bool: return _talking

func close_dialogue() -> void:
	if _talking: _dialogue.close_line()

func _on_dialogue_closed() -> void:
	if not _talking: return
	_talking = false
	_show_stand = true
	modal_changed.emit(false)

func _on_actor_state_changed(previous: String, current: String) -> void:
	if previous == "bar_seated" and current != "bar_seated":
		close_dialogue()
		_show_stand = false

func handle_dialogue_key(event: InputEventKey) -> bool:
	if not _talking: return false
	var key := event.physical_keycode if event.physical_keycode else event.keycode
	if event.pressed and not event.echo and (event.is_action_pressed("interact") or key in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]):
		close_dialogue()
	return true

func cycle_seated_action() -> void:
	if _actor.is_bar_seated() and is_instance_valid(_barista_spot): _show_stand = not _show_stand

func seated_action() -> Dictionary:
	if not _actor.is_bar_seated(): return {}
	if not _show_stand and is_instance_valid(_barista_spot) and _barista_spot.can_interact():
		return {"kind": "coffee_talk", "node": _barista_spot}
	return {"kind": "coffee_stand", "node": _actor.bar_seat()}

func stand() -> Dictionary:
	if not _interaction_allowed.call() or not _actor.stand_from_bar():
		return {"blocked": "起身位置被挡住了，请等通道让开"}
	return {"event": "bar_stood"}
