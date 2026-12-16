extends RefCounted
## Only transient navigation lives here. The visitor stays with the physical host
## while reading a correspondent's letter or borrowing a story from the archive.
signal changed
signal modal_changed(active: bool)
signal action_requested(npc_id: String, action_id: String)
const Items = preload("res://src/inventory/item_db.gd")
const Catalog = preload("res://src/npc/npc_catalog.gd")
const Visits = preload("res://src/npc/npc_visits.gd")
const NOTES := ["profile", "events", "relationships"]
const SECTIONS := ["home", "topics", "gifts", "requests", "services"] + NOTES
var service
var npc_id := ""
var section := "home"
var feedback := ""
var confirmation: Dictionary = {}
var _home_labels: Dictionary = {}
var _executing := false
var _voice_only := false
var counter_query: Callable
var _relay_host := ""
var _archive := false
# 本次会面各人上次听完的是日常还是节目。捎信双方不共享进度，离开即清空。
var _chat_progress := {}
# 从送礼页返回不算回访；接待人和收信人分开记录。
var _gave_keepsake := {}

func configure(npc_service, home_labels: Dictionary = {}) -> void:
	cancel()
	service = npc_service
	_home_labels = home_labels.duplicate(true)

func open(id: String, voice_only := false) -> Dictionary:
	if service == null: return {"ok": false, "reason": "NPC服务尚未接入"}
	if service.npc_snapshot(id).is_empty(): return {"ok": false, "reason": "未知居民"}
	cancel()
	var result: Dictionary
	if voice_only:
		result = service.start_npc_dialogue(id, "daily" if service.has_talked(id) else "intro")
	else:
		result = service.meet(id)
		if not result.get("ok", false): return result
		result = service.start_conversation(id)
	if not result.get("ok", false): return result
	_voice_only = voice_only
	return _enter(id)

## No meet(), greeting, auto-story, movement or shop on archive replay.
func read_archive(event_id: String) -> Dictionary:
	if service == null or is_modal(): return {"ok":false, "reason":"请先结束交谈"}
	var event := Catalog.get_event(event_id)
	if event.is_empty(): return {"ok":false, "reason":"没有这页记录"}
	var result: Dictionary = service.start_event(event_id, true)
	if not result.ok: return result
	_archive = true
	return _enter(event.npc_ids[0])

func _enter(id: String) -> Dictionary:
	npc_id = id
	section = "home"
	feedback = ""
	modal_changed.emit(true)
	changed.emit()
	return {"ok": true}

func is_modal() -> bool:
	return not npc_id.is_empty()

func in_relay() -> bool:
	return not _relay_host.is_empty()

func cancel() -> void:
	var was_open := is_modal()
	_voice_only = false
	_archive = false
	_chat_progress.clear()
	_gave_keepsake.clear()
	_relay_host = ""
	if service != null and was_open: service.close_dialogue()
	npc_id = ""
	section = "home"
	confirmation.clear()
	feedback = ""
	if was_open:
		modal_changed.emit(false)
		changed.emit()

func back() -> void:
	if _voice_only or _archive:
		cancel()
		return
	if not confirmation.is_empty():
		confirmation.clear()
	elif service != null and service.dialogue_state().get("active", false):
		service.close_dialogue()
		if section == "chat" and not _chat_progress.has(npc_id): section = "home"
	elif section == "topics":
		section = "chat"
	elif section != "home":
		section = "home"
	elif not _relay_host.is_empty():
		npc_id = _relay_host
		_relay_host = ""
		section = "chat"
	else:
		cancel()
		return
	feedback = ""
	changed.emit()

func item_label(id: String) -> String:
	return Items.label(id) if Items.is_keepsake(id) else Items.definition_label(id)

func _recipient() -> String:
	if not _relay_host.is_empty() or not service.has_method("has_talked") or not service.has_talked(npc_id): return ""
	var recipient := Catalog.correspondent(npc_id)
	return recipient if not recipient.is_empty() and service.has_talked(recipient) else ""

func snapshot() -> Dictionary:
	if not is_modal() or service == null: return {"open": false}
	var npc: Dictionary = service.npc_snapshot(npc_id)
	var career := str(npc.get("career_id", ""))
	var dialogue: Dictionary = service.dialogue_state()
	var state := {"open": true, "npc_id": npc_id, "npc": npc, "section": section,
		"home": _home_labels.get(npc.get("residence_id", ""), "暂驻点尚未登记"),
		"dialogue": dialogue, "confirmation": confirmation.duplicate(true), "feedback": feedback,
		"relay": Catalog.snapshot_npc(_relay_host).get("display_name", ""), "recipient":"", "program":"",
		"events":[], "gifts":{}, "requests": npc.get("requests", []), "relationships":[],
		"function": [career, npc.service_label] if not career.is_empty() else []}
	# Don't enumerate the entire bag, stories and relationships on every typed line.
	if dialogue.get("active", false): return state
	match section:
		"home":
			state.can_gift = service.can_offer_gift(npc_id)
			state.greeting = greeting()
			if npc.has("shop_id") and counter_query.is_valid():
				var tip := str(counter_query.call(npc.shop_id, npc_id))
				if not tip.is_empty(): state.greeting += "\n" + tip
		"chat":
			var recipient := _recipient()
			if not recipient.is_empty(): state.recipient = Catalog.snapshot_npc(recipient).display_name
			if _chat_progress.get(npc_id) == "program":
				state.invitation = Visits.line(npc_id, "after_program")
			else:
				state.invitation = Visits.line(npc_id, "invitation")
				state.program = Visits.line(npc_id, "join")
		"profile": state["profile"] = service.character_profile(npc_id)
		"relationships":
			state.relationships = service.relationship_graph()
			state.events = service.list_events(npc_id)
		"topics": state["topics"] = service.conversation_topics(npc_id) if service.has_method("conversation_topics") else []
		"events": state.events = service.list_events(npc_id)
		"gifts": state.gifts = service.gift_options(npc_id)
	return state

func greeting() -> String:
	return service.welcome(npc_id, not _gave_keepsake.has(npc_id)) if service.has_method("welcome") else "你好呀，要一起聊会儿吗？"

func _chat() -> Dictionary:
	if not service.has_talked(npc_id): return service.start_npc_dialogue(npc_id, "intro")
	var result := {"ok": true}
	if not _chat_progress.has(npc_id): result = service.start_npc_dialogue(npc_id, "daily")
	if result.ok: section = "chat"
	return result

func _answer(result: Dictionary, action: String) -> String:
	if not result.get("ok", false): return str(result.get("reason", "这会儿不方便。"))
	if action != "confirm" or result.get("already", false): return ""
	var reply: String
	if result.has("keepsake_reply"):
		reply = result.keepsake_reply
	elif result.has("taste"):
		match result.taste:
			"love": reply = Visits.line(npc_id, "favorite")
			"dislike", "hate": reply = Visits.line(npc_id, "decline")
			_: reply = "谢谢你，特地给我带了%s。" % item_label(result.item_id)
	else: reply = Visits.line(npc_id, "thanks")
	return "%s\n%s  ·  亲近度 %+d" % [reply, "礼物已送达" if result.has("taste") else "请求已交付", int(result.delta)]

func command(action: String, payload: Dictionary = {}) -> Dictionary:
	if not is_modal() or service == null or _executing: return {"ok": false, "reason": "会话不可用"}
	if payload.has("npc_id") and payload.npc_id != npc_id: return {"ok": false, "reason": "过期面板"}
	if action in ["back", "close"]:
		if action == "back": back()
		else: cancel()
		return {"ok": true}
	if _voice_only and action != "advance": return {"ok": false, "reason": "这里只能隔水说话"}
	if _archive and action not in ["advance", "choice"]: return {"ok":false, "reason":"档案只供回看"}
	var dialogue: Dictionary = service.dialogue_state()
	if dialogue.get("active", false) and (action in SECTIONS or action == "event"):
		service.close_dialogue()
		dialogue = service.dialogue_state()
	var result := {"ok": false, "reason": "当前操作不可用"}
	_executing = true
	if dialogue.get("active", false):
		var serial := int(payload.get("session_id", -1))
		if serial != int(dialogue.session_id): result = {"ok": false, "reason": "过期对白"}
		elif action == "advance": result = service.advance_dialogue(serial)
		elif action == "choice": result = service.choose_dialogue(str(payload.get("id", "")), serial)
	elif not confirmation.is_empty():
		if action == "confirm":
			var pending := confirmation.duplicate(true)
			confirmation.clear()
			if pending.kind == "gift":
				result = service.give_gift(npc_id, pending.id)
				if result.ok and result.has("keepsake_reply"): _gave_keepsake[npc_id] = true
			elif pending.kind == "request": result = service.fulfill_request(pending.id, pending.alternative)
	elif action == "chat" and section == "home":
		result = _chat()
	elif action in SECTIONS:
		section = "home" if action == "services" else action
		result = {"ok": true}
	elif action == "relay" and section == "chat":
		var recipient := _recipient()
		if not recipient.is_empty():
			_relay_host = npc_id
			npc_id = recipient
			section = "home"
			result = {"ok":true}
	elif action == "program" and section == "chat" and _chat_progress.get(npc_id) != "program" and service.has_method("start_program"):
		result = service.start_program(npc_id)
	elif action == "topic" and section == "topics":
		result = service.start_topic(npc_id, str(payload.get("id", "")))
	elif action == "talk":
		var npc: Dictionary = service.npc_snapshot(npc_id)
		result = service.start_npc_dialogue(npc_id, "intro" if int(npc.runtime.last_talk_day) < 1 else "daily")
	elif action == "event":
		for event in service.list_events(npc_id):
			if event.id == str(payload.get("id", "")): result = service.start_event(event.id, bool(event.completed))
	elif action == "gift":
		var options: Dictionary = service.gift_options(npc_id)
		for item in options.get("items", []):
			if item.item_id == str(payload.get("id", "")) and item.available:
				confirmation = {"kind":"gift", "id":item.item_id,
					"text":"送给%s：%s × 1？" % [Catalog.snapshot_npc(npc_id).display_name, item_label(item.item_id)]}
				result = {"ok": true}
	elif action == "request":
		for request in service.list_requests(npc_id):
			if request.id != payload.get("id"): continue
			for option in request.options:
				if not option.available or option.alternative != payload.get("alternative", false): continue
				confirmation = {"kind":"request", "id":request.id, "alternative":option.alternative,
					"text":"「%s」\n交付 %s？" % [request.title, option.price]}
				result = {"ok": true}
	elif action == "vendor":
		var id := npc_id
		if service.npc_snapshot(id).has("shop_id"):
			cancel()
			result = service.request_vendor(id)
	elif action == "function":
		var career := str(service.npc_snapshot(npc_id).get("career_id", ""))
		if not career.is_empty():
			var id := npc_id
			cancel()
			action_requested.emit(id, career)
			result = {"ok": true}
	_executing = false
	if result.get("completed", false):
		if _voice_only or _archive: cancel()
		elif result.get("kind") in ["daily", "program"]: _chat_progress[npc_id] = result.kind
	if is_modal():
		feedback = _answer(result, action)
		changed.emit()
	return result
