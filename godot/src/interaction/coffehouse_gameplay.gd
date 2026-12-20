extends Node3D
## 只绑定本设施的四把吧凳与咖啡师。角色控制器拥有唯一坐姿状态。
const SeatSpot = preload("res://src/interaction/bar_seat.gd")
const TalkSpot = preload("res://src/interaction/barista_interactable.gd")
const Barista = preload("res://src/npc/coffehouse_barista.gd")
const DialogueRunner = preload("res://src/npc/npc_dialogue_runner.gd")
const STOOLS := ["bar_stool_025", "bar_stool_026", "bar_stool_027", "bar_stool_028"]
const BARISTA_ID := Barista.ID
const BARISTA_NAME := Barista.DISPLAY_NAME
const DIALOGUE_OWNER := StringName(BARISTA_ID)
const CHOICE_ACTION := "coffee_choose"
const Cozy = preload("res://src/ui/cozy_ui.gd")

signal modal_changed(active: bool)
signal conversation_finished
var _actor
var _dialogue
var _interaction_allowed: Callable
var _read_world: Callable
var _presence_allowed: Callable
var _seats: Array[Node3D] = []
var _barista: Barista
var _barista_spot: Node3D
var _show_stand := false
var _talking := false
var _conversation := DialogueRunner.new()
var _chat_day := -1
var _last_chat_day := -1
var _activation_frame := -1
var _held_keys: Dictionary = {}
var _typing_time := 0.0
var _clock: RefCounted
var _next_story := 0
var _reading_story := false
var _lights := preload("res://src/ambient/coffehouse_lights.gd").new()
const CLOSED := "咖啡屋已打烊 · 营业时间 " + Barista.HOURS


func _ready() -> void:
	set_process(false)

func bind(facility: Node3D, barista: Barista, controller, dialogue, interaction_allowed: Callable,
		world_query: Callable, presence_allowed: Callable, clock: RefCounted) -> void:
	_clock = clock
	_lights.name = "EveningLights"
	add_child(_lights)
	_lights.setup(facility)
	_actor = controller
	_dialogue = dialogue
	_interaction_allowed = interaction_allowed
	_read_world = world_query
	_presence_allowed = presence_allowed
	for stool_name: String in STOOLS:
		var stool := facility.get_node_or_null("Visual/Furnishings/" + stool_name) as Node3D
		if stool == null or not stool.get_node_or_null("Seat") is Marker3D or not stool.get_node_or_null("Stand") is Marker3D:
			continue
		var seat := SeatSpot.new()
		seat.name = "SeatInteraction"
		seat.configure(stool, _can_sit, _sit)
		stool.add_child(seat)
		_seats.append(seat)
	if is_instance_valid(barista):
		_barista = barista
		var talk := barista.get_node_or_null("TalkInteraction") as TalkSpot
		if talk == null:
			talk = TalkSpot.new()
			talk.name = "TalkInteraction"
		talk.configure(barista, BARISTA_ID, "%s · %s" % [BARISTA_NAME, Barista.ROLE], _can_talk, _talk)
		if talk.get_parent() == null: barista.add_child(talk)
		_barista_spot = talk
		barista.visibility_changed.connect(_on_barista_visibility_changed)
	_conversation.page_changed.connect(_render_dialogue)
	_conversation.completed.connect(_on_conversation_completed)
	_dialogue.conversation_advance.connect(_advance_dialogue)
	_dialogue.conversation_option.connect(_choose_dialogue)
	_dialogue.closed.connect(_on_dialogue_closed)
	_actor.state_changed.connect(_on_actor_state_changed)
	visibility_changed.connect(_on_visibility_changed)
	_sync_hours()

func is_open() -> bool:
	return Barista.is_open(_clock.seconds / 3600.0)

func _physics_process(_delta: float) -> void:
	_sync_hours()

func _sync_hours() -> void:
	var hour: float = _clock.seconds / 3600.0
	var serving := Barista.is_open(hour) or _talking
	if is_instance_valid(_barista): _barista.set_on_duty(serving)
	_lights.sync(hour, serving)

func closed_nearby(point: Vector3) -> bool:
	if is_open() or not is_visible_in_tree(): return false
	for seat in _seats:
		if is_instance_valid(seat) and seat.global_position.distance_squared_to(point) < 6.25:
			return true
	return false

func story_progress() -> Dictionary:
	return {"next_story": _next_story}

func restore_stories(data: Dictionary) -> void:
	_next_story = int(data.next_story) % Barista.STORIES.size()

func counter_destination() -> Node3D:
	return _seats.front().stand_marker if not _seats.is_empty() else null

## 普通交互在行走期间关闭，吧凳仍能从脚下的真实站位直接入座。
## 只查四把凳子，避免每步重扫所有场景交互物。
func approach_seat(sensor: Interactor, exclude: Node3D = null) -> Node3D:
	var nearest: Node3D
	var best := INF
	for spot in _seats:
		if spot == exclude or not is_instance_valid(spot) or not is_instance_valid(spot.stand_marker): continue
		var distance := sensor.global_position.distance_squared_to(spot.stand_marker.global_position)
		if distance >= best or distance > _actor.BAR_ENTRY_RADIUS * _actor.BAR_ENTRY_RADIUS: continue
		if spot.can_interact() and sensor.is_within_reach(spot):
			best = distance
			nearest = spot
	return nearest

func _can_sit(spot: Node3D) -> bool:
	return is_open() and _interaction_allowed.call() and _actor.bar_entry_feet(spot.seat_marker, spot.stand_marker).is_finite()

func _sit(spot: Node3D) -> Dictionary:
	if not is_open(): return {"blocked": CLOSED}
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
	return is_open() and not _talking and not _dialogue.conversation_mode and _presence_allowed.call() \
		and _interaction_allowed.call() and _current_seat() != null

func _talk() -> Dictionary:
	if not is_open(): return {"blocked": CLOSED}
	if not _can_talk(): return {"blocked": "请先坐到吧台座位上"}
	# Freeze the hour, weather and revisit context for this whole conversation.
	var world: Dictionary = _read_world.call()
	_chat_day = int(world.get("day", 1))
	_held_keys.clear()
	if Input.is_action_pressed("interact"): _held_keys[KEY_E] = true
	_reading_story = false
	_talking = true
	_activation_frame = Engine.get_process_frames()
	var opened := _conversation.start(BARISTA_ID, Barista.conversation(world, _chat_day == _last_chat_day, _next_story))
	if not opened.ok:
		_talking = false
		return {"blocked": opened.reason}
	set_process(true)
	_sync_guest()
	modal_changed.emit(true)
	return {"event": "barista_talk"}

func is_talking() -> bool: return _talking

func dialogue_snapshot() -> Dictionary: return _conversation.state()

func _owns_dialogue() -> bool:
	return is_instance_valid(_dialogue) and _dialogue.conversation_owner == DIALOGUE_OWNER

func _dialogue_visible() -> bool:
	return _owns_dialogue() and _dialogue.visible and _dialogue.panel.is_visible_in_tree()

func _render_dialogue(state: Dictionary) -> void:
	if not _talking: return
	var page: Dictionary = state.page
	var options: Array = []
	if not state.typing:
		for choice: Dictionary in page.get("choices", []):
			options.append({"text": choice.text, "action": CHOICE_ACTION,
				"payload": {"owner": DIALOGUE_OWNER, "session": state.session_id, "page": page.id, "choice": choice.id}})
	else:
		_typing_time = 0.0
	var label := "显示全文" if state.typing else ("结束交谈" if page.get("next", "") == "" else "继续")
	var subject := Barista.Visits.line(BARISTA_ID, "program") if state.choices.get("topics") == "program" else Barista.ROLE
	_reading_story = state.choices.get("topics") == "boat"
	if _reading_story: subject = "《%s》" % Barista.STORIES[_next_story][0]
	_dialogue.present_conversation(page.speaker, page.text, subject, state.typing, options, label, DIALOGUE_OWNER)
	var buttons := _visible_buttons()
	if not buttons.is_empty(): buttons[0].grab_focus()

func _process(delta: float) -> void:
	if not _talking: return
	if not _dialogue_visible() or not _presence_allowed.call() or _current_seat() == null:
		close_dialogue()
		return
	var state := _conversation.state()
	if not state.get("typing", false): return
	_typing_time += delta
	var length: int = _dialogue.line_label.text.length()
	_dialogue.line_label.visible_characters = DialogueRunner.visible_letters(state.page.text, _typing_time, Cozy.motion_enabled)
	if _dialogue.line_label.visible_characters >= length and _take_activation():
		_conversation.advance(state.session_id)

func _take_activation() -> bool:
	if not _talking or not _dialogue_visible() or not _presence_allowed.call() \
			or get_tree().paused or _activation_frame == Engine.get_process_frames(): return false
	_activation_frame = Engine.get_process_frames()
	return true

func _advance_dialogue() -> void:
	if not _talking: return
	var state := _conversation.state()
	if state.get("phase", "") != "WAIT_CHOICE" and _take_activation():
		_conversation.advance(state.session_id)

func _choose_dialogue(action: String, payload: Dictionary) -> void:
	if not _talking or action != CHOICE_ACTION or payload.get("owner") != DIALOGUE_OWNER: return
	var state := _conversation.state()
	if state.get("phase", "") != "WAIT_CHOICE" or payload.get("session") != state.session_id \
			or payload.get("page") != state.page.id: return
	if _take_activation(): _conversation.choose(str(payload.get("choice", "")), state.session_id)

func _on_conversation_completed(_id: String) -> void:
	if _reading_story:
		_next_story = (_next_story + 1) % Barista.STORIES.size()
	_last_chat_day = _chat_day
	conversation_finished.emit()
	close_dialogue()

func close_dialogue() -> void:
	if not _talking: return
	if _owns_dialogue():
		for button: Button in _visible_buttons():
			if button.has_focus(): button.release_focus()
		_dialogue.close_line()
	_on_dialogue_closed()

func _on_dialogue_closed() -> void:
	if not _talking: return
	_talking = false
	_conversation.cancel()
	set_process(false)
	_show_stand = true
	_sync_hours()
	_sync_guest()
	modal_changed.emit(false)

func _sync_guest() -> void:
	if is_instance_valid(_barista):
		var spot := _current_seat() if _barista.is_visible_in_tree() and is_visible_in_tree() and _presence_allowed.call() else null
		var seat: Marker3D = spot.get("seat_marker") if spot != null else null
		_barista.set_guest(seat, _talking and seat != null)

func _on_actor_state_changed(previous: String, current: String) -> void:
	if previous == "bar_seated" and current != "bar_seated":
		close_dialogue()
		_show_stand = false
	_sync_guest()

func _on_barista_visibility_changed() -> void:
	if not _barista.is_visible_in_tree(): close_dialogue()
	else: _sync_guest()

func _on_visibility_changed() -> void:
	if not is_visible_in_tree(): suspend()
	else: resume_presence()

func resume_presence() -> void:
	_sync_guest()

func suspend() -> void:
	close_dialogue()
	if is_instance_valid(_barista): _barista.pause_work()

func refresh_after_restore() -> void:
	close_dialogue()
	_last_chat_day = -1
	_show_stand = false
	if is_instance_valid(_barista): _barista.refresh_after_restore()
	_sync_hours()

func _exit_tree() -> void:
	if is_instance_valid(_dialogue) and _dialogue.is_inside_tree(): close_dialogue()
	else: _conversation.cancel()

func clear_dialogue_input() -> void:
	_held_keys.clear()

func remember_opening_key(event: InputEventKey) -> void:
	_held_keys[_key(event)] = true

func _key(event: InputEventKey) -> int:
	return event.physical_keycode if event.physical_keycode != 0 else event.keycode

func handle_dialogue_key(event: InputEventKey) -> bool:
	var key := _key(event)
	var held := _held_keys.has(key)
	if not event.pressed:
		_held_keys.erase(key)
		return _talking or held
	if not _talking: return held
	if held or event.echo: return true
	_held_keys[key] = true
	if key == KEY_ESCAPE:
		close_dialogue()
	elif key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB]:
		_move_dialogue_focus(-1 if key in [KEY_UP, KEY_LEFT] or (key == KEY_TAB and event.shift_pressed) else 1)
	elif event.is_action_pressed("interact") or key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		var buttons := _visible_buttons()
		if not buttons.is_empty():
			var focus := get_viewport().gui_get_focus_owner() as Button
			var target: Button = focus if buttons.has(focus) else buttons[0]
			target.pressed.emit()
	return true

func _visible_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	if not _dialogue_visible(): return buttons
	if _dialogue.close_button.is_visible_in_tree(): buttons.append(_dialogue.close_button)
	for button: Button in _dialogue.choice_buttons:
		if button.is_visible_in_tree() and not button.disabled: buttons.append(button)
	return buttons

func _move_dialogue_focus(step: int) -> void:
	var buttons := _visible_buttons()
	if buttons.is_empty(): return
	var index := buttons.find(get_viewport().gui_get_focus_owner())
	buttons[posmod(index + step, buttons.size()) if index >= 0 else 0].grab_focus()

func cycle_seated_action() -> void:
	if is_open() and _actor.is_bar_seated() and is_instance_valid(_barista_spot): _show_stand = not _show_stand

func seated_action() -> Dictionary:
	if not _actor.is_bar_seated(): return {}
	if not _show_stand and is_instance_valid(_barista_spot) and _barista_spot.can_interact():
		return {"kind": "coffee_talk", "node": _barista_spot, "name": BARISTA_NAME}
	return {"kind": "coffee_stand", "node": _actor.bar_seat(), "closed": not is_open()}

func stand() -> Dictionary:
	if not _interaction_allowed.call() or not _actor.stand_from_bar():
		return {"blocked": "起身位置被挡住了，请等通道让开"}
	return {"event": "bar_stood"}
