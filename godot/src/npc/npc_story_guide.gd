extends RefCounted
## Same prerequisite evaluation for the event gate, schedule and story index.
## Returns a reason code and its input, never a reference into NPC state.
static func unmet(c: Dictionary, ids: Array, world: Dictionary, state: Dictionary, edges: Array) -> Dictionary:
	for id in c.get("events", []):
		if not state.seen_events.has(id): return {"kind":"story", "id":id}
	for id in c.get("requests", []):
		if state.request_states.get(id, {}).get("status") != "completed": return {"kind":"request", "id":id}
	for id in ids:
		var remaining := int(c.get("affinity", 0)) - int(state.graph.affinity.get(id, 0))
		if remaining > 0: return {"kind":"affinity", "id":id, "amount":remaining}
	if c.has("edge"):
		var linked := false
		for edge in edges:
			if edge.id != c.edge.id: continue
			linked = clampi(int(edge.base) + int(state.graph.edge_deltas[edge.id]), -100, 100) >= int(c.edge.min)
			break
		if not linked: return {"kind":"edge"}
	if c.has("weather") and world.get("weather", "clear") not in c.weather: return {"kind":"weather"}
	if c.has("weekdays"):
		var weekday := (int(world.get("day", 1)) - 1) % 7 + 1
		if not c.weekdays.any(func(value): return int(value) == weekday): return {"kind":"weekday"}
	var hour := float(world.get("hour", 8.0))
	if hour < float(c.get("hour_from", 0)) or hour >= float(c.get("hour_to", 24)): return {"kind":"hour"}
	return {}

static func clock(hour: float) -> String:
	var minute := roundi(hour * 60.0)
	return "%02d:%02d" % [floori(minute / 60.0), minute % 60]

static func describe(missing: Dictionary, conditions: Dictionary) -> String:
	match missing.get("kind", ""):
		"weather":
			var labels := PackedStringArray()
			for w in conditions.weather: labels.append({"rain":"雨天", "storm":"风暴天", "cloudy":"多云", "clear":"晴天"}[w])
			return "等到" + "或".join(labels)
		"hour": return "%s–%s 再来" % [clock(conditions.get("hour_from", 0)), clock(conditions.get("hour_to", 24))]
		"weekday": return "等到约好的星期再来"
		"edge": return "再听听两个人的心事"
	return ""
