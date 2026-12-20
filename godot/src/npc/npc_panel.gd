extends CanvasLayer
## 底部对话 + 右侧小选项；人物资料等只在玩家主动选择后打开。
signal action_requested(npc_id: String, action_id: String)
signal modal_changed(active: bool)
const Clock := preload("res://src/time/world_clock.gd")
const Cozy = preload("res://src/ui/cozy_ui.gd")
const Sheet = preload("res://src/npc/npc_sheet.gd")
var _sheet: Sheet
const Session = preload("res://src/npc/npc_session.gd")
const Runner = preload("res://src/npc/npc_dialogue_runner.gd")
const DialogueView = preload("res://src/ui/character_dialogue.gd")
var session = Session.new()
var dialogue_view
var _owns_dialogue := false
var _paper: PanelContainer
var _shade: ColorRect
var _overlay: Control
var _title: Label
var _identity: Label
var _body: VBoxContainer
var _scroll: ScrollContainer
var _buttons: Array[Button] = []
var _text: Label
var _typing_elapsed := 0.0
var _page_stamp := ""
var _last_event: InputEvent
var _last_event_frame := -1
var _render_serial := 0
var _opened_frame := -1
var _activation_frame := -1
var _held_keys: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 24
	_ensure_ui()
	set_dialogue_view(null)
	session.changed.connect(_render)
	session.modal_changed.connect(_on_modal)
	session.action_requested.connect(_on_action)

func configure(service, home_labels: Dictionary = {}) -> void:
	_ensure_ui()
	session.configure(service, home_labels)

## 正式装配注入HUD已有的底部对话框；独立模块测试使用同一个类的本地实例。
func set_dialogue_view(view) -> void:
	if view != null and view == dialogue_view: return
	if is_instance_valid(dialogue_view):
		dialogue_view.conversation_advance.disconnect(_advance_conversation)
		dialogue_view.conversation_option.disconnect(_conversation_option)
		if _owns_dialogue: dialogue_view.queue_free()
	if view == null:
		dialogue_view = DialogueView.new()
		add_child(dialogue_view)
		_owns_dialogue = true
	else:
		dialogue_view = view
		_owns_dialogue = false
	dialogue_view.conversation_advance.connect(_advance_conversation)
	dialogue_view.conversation_option.connect(_conversation_option)

func _advance_conversation() -> void:
	if not is_modal(): return
	var state: Dictionary = session.service.dialogue_state()
	if state.get("active", false):
		_command("advance", {"npc_id":session.npc_id, "session_id":state.session_id}, _render_serial)

func _conversation_option(action: String, payload: Dictionary) -> void:
	if int(payload.get("render_serial", -1)) != _render_serial: return
	_command(action, payload, _render_serial)

func open_npc(npc_id: String, voice_only := false) -> Dictionary:
	return session.open(npc_id, voice_only)

func cancel_session() -> void:
	session.cancel()

func is_modal() -> bool:
	return session.is_modal()

func panel_snapshot() -> Dictionary:
	return session.snapshot()

func _exit_tree() -> void:
	session.cancel()

func _on_modal(active: bool) -> void:
	_overlay.visible = active
	if active:
		_opened_frame = Engine.get_process_frames()
		_page_stamp = ""
		_typing_elapsed = 0.0
	else:
		for button in _buttons:
			if is_instance_valid(button) and button.is_inside_tree(): button.release_focus()
		if is_instance_valid(dialogue_view) and dialogue_view.conversation_mode: dialogue_view.close_line()
	modal_changed.emit(active)

func _on_action(npc_id: String, action_id: String) -> void:
	action_requested.emit(npc_id, action_id)

func _input(event: InputEvent) -> void:
	if handle_input(event): get_viewport().set_input_as_handled()

func handle_input(event: InputEvent) -> bool:
	if not event is InputEventKey: return false
	# 自身_input与装配层转发同一个事件时只消费一次。
	var frame := Engine.get_process_frames()
	if event == _last_event and frame == _last_event_frame: return true
	var key: int = event.keycode if event.keycode != 0 else event.physical_keycode
	if not is_modal():
		if not _held_keys.has(key): return false
		if not event.pressed: _held_keys.erase(key)
		return true
	_last_event = event
	_last_event_frame = frame
	if not event.pressed:
		_held_keys.erase(key)
		return true
	var held := _held_keys.has(key)
	_held_keys[key] = true
	if event.echo or held: return true
	if get_tree().paused and key != KEY_ESCAPE: return true
	match key:
		KEY_ESCAPE:
			if frame == _activation_frame: return true
			_activation_frame = frame
			if session.section == "home" and not session.in_relay(): session.cancel()
			else: session.back()
		KEY_UP, KEY_LEFT:
			_move_focus(-1)
		KEY_DOWN, KEY_RIGHT:
			_move_focus(1)
		KEY_PAGEUP, KEY_PAGEDOWN:
			if _paper.visible and session.section in Session.NOTES:
				var page := maxi(1, int(_scroll.size.y) - 36)
				_scroll.scroll_vertical += page if key == KEY_PAGEDOWN else -page
		KEY_TAB:
			_move_focus(-1 if event.shift_pressed else 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE:
			if frame == _opened_frame: return true
			var focus := get_viewport().gui_get_focus_owner()
			if focus is Button and focus in _buttons and not focus.disabled: focus.pressed.emit()
	return true

func _move_focus(step: int) -> void:
	var index := _buttons.find(get_viewport().gui_get_focus_owner())
	for offset in range(1, _buttons.size() + 1):
		var next := posmod(index + step * offset, _buttons.size())
		if not _buttons[next].disabled:
			_buttons[next].grab_focus()
			if _scroll.is_ancestor_of(_buttons[next]): _scroll.ensure_control_visible(_buttons[next])
			return

func _process(delta: float) -> void:
	if not is_modal(): return
	# 暂停状态只接受取消，不在后台自动补全或结算。
	if get_tree().paused: return
	var state: Dictionary = session.service.dialogue_state()
	if not state.get("active", false) or not state.get("typing", false) or _text == null: return
	_typing_elapsed += delta
	_text.visible_characters = Runner.visible_letters(_text.text, _typing_elapsed, Cozy.motion_enabled)
	if _text.visible_characters >= _text.text.length() and _activation_frame != Engine.get_process_frames():
		_activation_frame = Engine.get_process_frames()
		session.command("advance", {"session_id": state.session_id})

func _ensure_ui() -> void:
	if _overlay != null: return
	_sheet = Sheet.new(self, "NpcOverlay")
	_overlay = _sheet.overlay
	_paper = _sheet.paper
	_shade = _sheet.shade
	_title = _sheet.title
	_identity = _sheet.identity
	_scroll = _sheet.scroll
	_body = _sheet.body

func _label(parent: Node, value: String, font_size := 22) -> Label:
	return Sheet.label(parent, value, font_size)

func _button(text: String, action: String, payload: Dictionary = {}, disabled := false) -> Button:
	var placement := Sheet.Placement.BODY
	if action in Session.NOTES: placement = Sheet.Placement.TAB
	elif action == "back" and session.confirmation.is_empty(): placement = Sheet.Placement.FOOTER
	var button := _sheet.button(text, disabled, action == "back", placement)
	button.set_meta("npc_action", action)
	button.set_meta("npc_payload", payload.duplicate(true))
	var stamped := payload.duplicate(true)
	stamped["npc_id"] = session.npc_id
	button.pressed.connect(_command.bind(action, stamped, _render_serial))
	_buttons.append(button)
	return button

func _command(action: String, payload: Dictionary, serial: int) -> void:
	if serial != _render_serial or not is_modal(): return
	if get_tree().paused and action not in ["back", "close"]: return
	var frame := Engine.get_process_frames()
	if frame == _activation_frame: return
	_activation_frame = frame
	session.command(action, payload)

func _render() -> void:
	_ensure_ui()
	_render_serial += 1
	_buttons.clear()
	_text = null
	_sheet.clear()
	var state: Dictionary = session.snapshot()
	_overlay.visible = state.get("open", false)
	if not state.get("open", false): return
	var npc: Dictionary = state.npc
	_title.text = "%s · %s" % [npc.display_name, npc.role]
	_identity.text = "%d / 10 心   ·   亲近度 %d   ·   常在  %s" % [npc.runtime.hearts, npc.runtime.affinity, state.home]
	if not state.relay.is_empty(): _identity.text += "   ·   由%s捎信" % state.relay
	var dialogue: Dictionary = state.dialogue
	var conversational: bool = dialogue.get("active", false) or (state.section in ["home", "chat", "topics"] and state.confirmation.is_empty())
	_paper.visible = not conversational
	_shade.visible = not conversational
	if conversational:
		_render_conversation(state)
		return
	if is_instance_valid(dialogue_view) and dialogue_view.conversation_mode: dialogue_view.close_line()
	if not state.feedback.is_empty(): Sheet.label(_body, state.feedback, 22, Color("#285e53"))
	if not state.confirmation.is_empty():
		_label(_body, state.confirmation.text, 26)
		_button("确认送出" if state.confirmation.kind == "gift" else "确认交付", "confirm")
		_button("暂不送出" if state.confirmation.kind == "gift" else "暂不交付", "back")
	else:
		if state.section in Session.NOTES:
			for tab in [["人物", "profile"], ["故事", "events"], ["关系", "relationships"]]:
				_button(tab[0], tab[1], {}, state.section == tab[1])
		match state.section:
			"profile": _render_profile(state.profile)
			"events": _render_events(state.events)
			"gifts": _render_gifts(state.gifts)
			"requests": _render_requests(state.requests)
			"relationships": _render_relationships(state.relationships, state.events)
		_button("返回", "back")
	for button in _buttons:
		if not button.disabled:
			button.grab_focus()
			break
	_scroll.set_deferred("scroll_vertical", 0)

func _render_conversation(state: Dictionary) -> void:
	var dialogue: Dictionary = state.dialogue
	var options: Array = []
	var text := ""
	var speaker := str(state.npc.display_name)
	var page_label := ""
	var typing := false
	var advance_label := "继续 ▸"
	if dialogue.get("active", false):
		var stamp := "%s:%s" % [dialogue.session_id, dialogue.index]
		if stamp != _page_stamp:
			_typing_elapsed = 0.0
			_page_stamp = stamp
		text = str(dialogue.page.text)
		speaker = str(dialogue.page.speaker)
		typing = bool(dialogue.typing)
		if dialogue.get("replay", false): page_label = "回看"
		elif str(dialogue.get("dialogue_id", "")).ends_with("_program"): page_label = Session.Visits.line(session.npc_id, "program")
		elif not dialogue.get("linear", true): page_label = "居民故事"
		else: page_label = "%d / %d" % [int(dialogue.index) + 1, int(dialogue.total)]
		if not typing and dialogue.page.has("choices"):
			for choice in dialogue.page.choices:
				options.append({"text":choice.text, "action":"choice", "payload":{"id":choice.id, "session_id":dialogue.session_id}})
		advance_label = "显示全文" if typing else ("继续 ▸" if dialogue.get("has_next", int(dialogue.index) + 1 < int(dialogue.total)) else "嗯，听完了")
	elif state.section == "topics":
		text = "想聊点什么？"
		for topic in state.topics: options.append({"text":topic.title, "action":"topic", "payload":{"id":topic.id}})
		options.append({"text":"返回", "action":"back", "footer":true})
	elif state.section == "chat":
		text = state.invitation
		if not state.program.is_empty(): options.append({"text":state.program, "action":"program"})
		options.append({"text":"想问你点事", "action":"topics"})
		if not state.recipient.is_empty():
			options.append({"text":"给%s捎信" % state.recipient, "action":"relay"})
		options.append({"text":"返回", "action":"back", "footer":true})
	else:
		text = state.greeting
		page_label = str(state.npc.role)
		if state.npc.has("shop_id"): options.append({"text":state.npc.get("service_label", "商店"), "action":"vendor"})
		elif not state.function.is_empty(): options.append({"text":state.function[1], "action":"function"})
		options.append({"text":"聊聊", "action":"chat"})
		for request in state.requests:
			if request.runtime.status == "open":
				options.append({"text":"交付委托" if request.can_fulfill else "查看委托", "action":"requests"})
				break
		options.append({"text":"邻居小记", "action":"profile", "footer":true})
		if state.can_gift: options.append({"text":"送礼", "action":"gifts", "footer":true})
		if not state.relay.is_empty(): options.append({"text":"回到" + str(state.relay), "action":"back", "footer":true})
	if not state.relay.is_empty(): speaker += " · %s捎来的信" % state.relay
	if not dialogue.get("active", false) and not state.feedback.is_empty(): text = state.feedback
	for option in options:
		var payload: Dictionary = option.get("payload", {}).duplicate(true)
		payload["npc_id"] = session.npc_id
		payload["render_serial"] = _render_serial
		option["payload"] = payload
	dialogue_view.present_conversation(speaker, text, page_label, typing, options, advance_label, &"resident")
	_text = dialogue_view.line_label
	if dialogue_view.close_button.visible: _buttons.append(dialogue_view.close_button)
	_buttons.append_array(dialogue_view.choice_buttons)
	_buttons.append_array(dialogue_view.footer_buttons)
	for button in _buttons:
		if not button.disabled:
			button.grab_focus()
			break

func _render_events(events: Array) -> void:
	if events.is_empty(): _label(_body, "暂时没有故事。")
	for kind in ["personal", "relationship"]:
		var index := 0
		for event in events:
			if event.kind != kind: continue
			if index == 0: _label(_body, "自己的故事" if kind == "personal" else "两个人的故事", 24)
			index += 1
			var title := str(event.title) if event.available else "第 %d 段" % index
			if kind == "relationship" and not event.available:
				for person in event.npc_ids:
					if person == session.npc_id: continue
					var partner: Dictionary = session.service.npc_snapshot(person)
					if partner.get("runtime", {}).get("met", false): title = "和" + str(partner.display_name)
			var status := "回看" if event.completed else ("可以听了" if event.available else str(event.reason))
			_button(title + "   ·   " + status, "event", {"id":event.id}, not event.available)

func _render_gifts(gifts: Dictionary) -> void:
	if not gifts.get("ok", false):
		_label(_body, str(gifts.get("reason", "礼物暂不可用")))
		return
	var allowance: Dictionary = gifts.allowance
	_label(_body, "本周普通礼物剩余 %d / 2%s" % [allowance.normal_remaining, " · 生日专用礼物可用" if allowance.birthday_available else ""])
	if not allowance.ok: _label(_body, str(allowance.reason))
	var owned := 0
	for item in gifts.items:
		if int(item.get("count", 0)) <= 0: continue
		owned += 1
		_button("%s  ·  持有 %d" % [session.item_label(item.item_id), item.count], "gift", {"id": item.item_id}, not item.available)
	if owned == 0: _label(_body, "背包里还没有可赠送的物品。")

func _render_requests(requests: Array) -> void:
	if requests.is_empty(): _label(_body, "暂时没有开启的请求，先听听居民的故事吧。")
	for request in requests:
		_label(_body, request.title, 26)
		if request.runtime.status == "completed":
			_label(_body, "%s已交付。下次再来听听后续吧。" % Clock.date_text(request.runtime.completed_day))
			continue
		_label(_body, request.description)
		for option in request.options:
			var text := "交付 · " + str(option.price) if option.available else "%s   /   %s" % [option.price, option.need]
			_button(text, "request", {"id":request.id, "alternative":option.alternative}, not option.available)

func _render_profile(character: Dictionary) -> void:
	var profile: Dictionary = character.get("profile", {})
	if profile.is_empty(): _label(_body, "还没来得及细聊。")
	_label(_body, "认识一下", 26)
	for field in [["age_range", "年纪"], ["personality", "性格"], ["past", "以前"],
		["arrival_reason", "为什么来这里"], ["short_term_wish", "眼下的愿望"],
		["habit", "平时的习惯"], ["catchphrase", "常说的话"]]:
		var value := str(profile.get(field[0], ""))
		if not value.is_empty(): _label(_body, "%s   ·   %s" % [field[1], value])
	# secret_or_regret 属于剧情内容，不作为初次认识时的公开资料。
	_render_social_notes(character.get("social_notes", []))

func _render_social_notes(notes: Array) -> void:
	if notes.is_empty(): return
	_label(_body, "说起大家", 24)
	var unknown := false
	for note in notes:
		var other: Dictionary = session.service.npc_snapshot(str(note.get("npc_id", "")))
		if not other.get("runtime", {}).get("met", false):
			unknown = true
			continue
		_label(_body, "%s   ·   %s" % [other.display_name, note.get("text", "")])
	if unknown: _label(_body, "还没认识的人 · 等见过面再聊。")

func _render_relationships(edges: Array, events: Array) -> void:
	var unknown := false
	for edge in edges:
		if session.npc_id not in [edge.from, edge.to]: continue
		if not edge.known:
			unknown = true
			continue
		var left: Dictionary = session.service.npc_snapshot(edge.from)
		var right: Dictionary = session.service.npc_snapshot(edge.to)
		_label(_body, "%s — %s\n%s · 原有关系 %d · 现在 %d" % [left.display_name, right.display_name, edge.type, edge.base, edge.effective], 24)
		for field in [["summary", "平日相处"], ["history", "以前的事"], ["tension", "还没说开的话"]]:
			if not str(edge.get(field[0], "")).is_empty(): _label(_body, "%s\n%s" % [field[1], edge[field[0]]])
		var reconciled := bool(edge.get("reconcile_known", false))
		for event in events:
			var participants: Array = event.get("npc_ids", [])
			if event.get("kind", "") == "relationship" and event.get("completed", false) and edge.from in participants and edge.to in participants:
				reconciled = true
		if reconciled and not str(edge.get("reconcile", "")).is_empty():
			_label(_body, "后来商量的办法\n" + str(edge.reconcile))
		elif not str(edge.get("reconcile", "")).is_empty():
			_label(_body, "以后怎么办 · 还没听他们说起。")
	if unknown: _label(_body, "尚未相识的关系 · 等待了解")
