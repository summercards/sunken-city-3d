extends RefCounted
## Static conversation material, shared with the café. No simulated clock, bag or save fields.
const PATH := "res://assets/data/npc/visits.json"
const BARISTA := "coffehouse/barista"
static var _visits: Dictionary = {}

static func _load() -> void:
	if not _visits.is_empty(): return
	var content: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if content is Dictionary and content.get("schema") == "sea.npc_visits" and content.get("visits") is Dictionary:
		_visits = content.visits

static func line(id: String, key: String) -> String:
	_load()
	return str(_visits.get(id, {}).get(key, ""))

## Only saved choices count. Later days win; same-day ties use the authored
## order (the save format records days, not the order of visits within a day).
static func recollection(id: String, seen: Dictionary, together := false) -> String:
	_load()
	var last := -1
	var text := ""
	for event_id in _visits[id].echoes:
		if not seen.has(event_id) or seen[event_id].day < last: continue
		if together and not event_id.begins_with("relation_"): continue
		var answer: String = seen[event_id].choices.get("choice", "")
		text = _visits[id].echoes[event_id].get(answer, "")
		last = seen[event_id].day
	return text

static func program(id: String, speaker: String, day: int) -> Array:
	_load()
	var rounds: Array = _visits.get(id, {}).get("rounds", [])
	if rounds.is_empty(): return []
	var today: Dictionary = rounds[posmod(day - 1, rounds.size())]
	var choices: Array = []
	var pages := [{"id":"show", "speaker":speaker, "text":today.ask, "choices":choices}]
	for option in today.options:
		var key := "reply_%d" % choices.size()
		choices.append({"id":key, "text":option[0], "next":key})
		pages.append({"id":key, "speaker":speaker, "text":option[1], "next":""})
	return pages

static func _text(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty()

static func validate(ids: Array, events: Array) -> String:
	_load()
	var hosts := ids.duplicate()
	hosts.append(BARISTA)
	if _visits.size() != hosts.size(): return "街坊节目人数不符"
	var titles := {}
	for id in hosts:
		var visit: Variant = _visits.get(id)
		if not visit is Dictionary or not _text(visit.get("program")) or titles.has(visit.program): return "节目缺失或重名"
		titles[visit.program] = true
		if not visit.get("rounds") is Array or visit.rounds.size() < 2: return "缺少轮换节目"
		for part in visit.rounds:
			if not part is Dictionary or not _text(part.get("ask")) or not part.get("options") is Array or part.options.size() != 2: return "节目需要两个选项"
			for option in part.options:
				if not option is Array or option.size() != 2 or not _text(option[0]) or not _text(option[1]): return "节目缺少回答"
			if part.options[0][0] == part.options[1][0]: return "节目选项重复"
		if id == BARISTA: continue
		for key in ["greeting", "birthday", "thanks", "favorite", "decline", "plan", "invitation", "join", "after_program"]:
			if not _text(visit.get(key)): return "回访台词缺失：" + str(id)
		if not visit.get("echoes") is Dictionary: return "缺少往事"
		var expected := 0
		for event in events:
			if id not in event.npc_ids: continue
			for page in event.pages:
				if not page.has("choices"): continue
				expected += 1
				var lines: Variant = visit.echoes.get(event.id)
				if page.id != "choice" or not lines is Dictionary or lines.size() != page.choices.size(): return "往事与选择页不一致：" + str(event.id)
				for choice in page.choices:
					if not _text(lines.get(choice.id)): return "选择没有后续：" + str(event.id)
		if visit.echoes.size() != expected: return "多余的往事引用"
	return ""
