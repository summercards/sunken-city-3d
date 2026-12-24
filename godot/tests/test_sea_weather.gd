extends SceneTree
## Service-level weather contracts. All travel samples use the live sea chart.
const Service = preload("res://src/weather/weather_service.gd")
const Grid = preload("res://src/diving/dive_grid.gd")
var checks := 0
var failures := 0
var config: Dictionary

func _init() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[sea-weather] FAIL ", label)

func _source(point: Vector3) -> String:
	return str(Grid.resolve(point).get("source", ""))

func _same(a: Dictionary, b: Dictionary) -> bool:
	for field in Service.FIELDS:
		if not is_equal_approx(a[field], b[field]): return false
	return a.wind_dir.is_equal_approx(b.wind_dir)

func _valid(state: Dictionary) -> bool:
	if state.kind not in Service.KINDS or state.label.is_empty(): return false
	if not is_equal_approx(state.wind_dir.length(), 1.0): return false
	for key in Service.FIELDS:
		if not is_finite(state[key]) or state[key] < 0.0 or state[key] > 1.0: return false
	return true

func _chart() -> void:
	var weather := Service.new()
	weather.configure(config)
	var chart := Grid.atlas_index()
	check(chart.regions.size() == 29 and config.regions.size() == 29, "29 climates")
	check(weather.kind == "clear" and is_zero_approx(weather.query().rain), "sunny first departure")
	var signatures := {}
	var labels := {}
	for row: Dictionary in chart.regions:
		var point := Vector3(7, 1, 5)
		if row.source != Service.HOME:
			var width := posmod(int(row.azimuth[1]) - int(row.azimuth[0]), 360)
			var angle := deg_to_rad(float(row.azimuth[0]) + width * 0.5)
			var distance := (float(row.radius[0]) + float(row.radius[1])) * 0.5
			var xz := Grid.CENTER + Vector2(sin(angle), -cos(angle)) * distance
			point = Vector3(xz.x, 0, xz.y)
		var source := _source(point)
		check(source == row.source and config.regions.has(source), "sea location " + row.source)
		if not config.regions.has(source): continue
		var climate: Dictionary = config.regions[source]
		var total := 0
		for weight in climate.weights:
			total += int(weight)
			check(weight >= 0, source + " nonnegative probability")
		check(total == 100 and climate.weights.size() == Service.TYPES.size(), source + " 100%")
		signatures[str(climate.weights)] = true
		weather.set_region(source, true)
		var seen := {}
		for i in 48:
			var state := weather.query()
			check(state.region == source and _valid(state) and state.kind == weather.kind, source + " local weather")
			seen[state.label] = true
			labels[state.label] = true
			weather.tick(weather.duration)
			if source == "offshore_e4":
				check(state.tempest == 1.0 and state.label=="暴风雨", "permanent boss storm")
			elif source not in ["offshore_e2","offshore_e3"]:
				check(state.tempest == 0.0,source+" cannot form a tempest")
		if source in ["offshore_n3","offshore_n4","offshore_s3","offshore_s4"]:
			check(seen.has("大雾") and weather.preset("fog").mist==1.0,source+" dense fog")
		else: check(not seen.has("大雾"),source+" ordinary mist only")
		if source in ["offshore_e2","offshore_e3"]: check(seen.has("暴风雨"),source+" intermittent storm")
		if source != "offshore_e4": check(seen.size() > 1, source + " weather varies")
	check(signatures.size() == 29 and labels.size() == 7, "unique profiles and dense fog")
	for point in [Vector3(120, 0, 0), Vector3(2250, 0, 0)]:
		weather.set_region(_source(point), true)
		check(weather.query().region == Service.HOME, "home fallback inside coast and outside chart")

func _travel() -> void:
	var a := Service.new()
	var b := Service.new()
	a.configure(config)
	b.configure(config)
	var north := _source(Vector3(6, 0, -1200))
	var west := _source(Vector3(-1200, 0, 2))
	var home := a.query()
	a.set_region(north)
	check(a.query().region == north and _same(home, a.query()), "crossing starts at previous conditions")
	for i in 5:
		a.set_region(north)
		a.tick(1.0)
	b.set_region(north, true)
	b.tick(5.0)
	check(a.query() == b.query(), "same source does not restart a blend")
	var before := a.to_dict()
	a.set_region(west)
	a.tick(2.0)
	var halfway := a.query()
	check(not _same(halfway, b.query()) and _valid(halfway), "wind and waves blend in flight")
	a.set_region(north)
	check(_same(a.query(), halfway), "turning back is continuous")
	a.tick(5.0)
	b.tick(7.0)
	check(a.to_dict() == b.to_dict() and a.query() == b.query() and a.seed_value == before.seed, "crossing cannot reroll")
	a.tick(3.0 * a.duration - 20.0)
	for i in 7: b.tick(100.0)
	check(a.query() == b.query() and a.to_dict() == b.to_dict(), "one long tick matches split ticks")
	var save := a.to_dict()
	check(save.size() == 5 and save.version == 2 and is_equal_approx(save.remaining, 8.0), "v2 inside a transition")
	var c := Service.new()
	c.configure(config)
	c.set_region(north, true)
	c.from_dict(JSON.parse_string(JSON.stringify(save)))
	check(a.query() == c.query(), "mid-transition restore from ship position and saved weather")
	c.set_region(west, true)
	c.from_dict(save)
	c.set_region(north, true)
	check(a.query() == c.query(), "ship restored after weather retains regional transition")
	c.paused = true
	c.tick(500.0)
	check(a.query() == c.query(), "pause freezes transition and seed")
	c.paused = false
	a.tick(7.999)
	var edge := a.query()
	a.tick(0.001)
	c.tick(8.0)
	check(_same(edge, c.query()), "no jump at the forecast boundary")
	a.tick(0.5)
	c.tick(0.5)
	check(_same(a.query(), c.query()) and a.seed_value == c.seed_value, "future weather matches after restore")

func _commands() -> void:
	var weather := Service.new()
	weather.configure(config)
	var before := weather.to_dict()
	var auto := weather.query()
	var rain := weather.preset("rain")
	weather.override_conditions(rain)
	check(weather.query().manual and _same(weather.query(), auto), "preview starts without a jump")
	weather.tick(0.5)
	check(weather.query().rain > 0.0 and weather.query().rain < 1.0, "partial shower")
	weather.tick(0.5)
	check(weather.query().rain == 1.0 and weather.kind == "rain", "rain preset")
	weather.override_conditions({"wind":2.0, "cloud":-1, "wind_dir":Vector2(0, 4)})
	weather.tick(1.0)
	var state := weather.query()
	check(state.wind == 1.0 and state.cloud == 0.0 and state.wind_dir == Vector2.DOWN, "bounded overrides")
	check(weather.to_dict().kind == before.kind and weather.to_dict().seed == before.seed, "manual preview not persisted")
	weather.override_conditions({})
	weather.tick(1.0)
	check(not weather.query().manual and _same(auto, weather.query()), "auto returns to the same forecast")
	weather.override_conditions(weather.preset("gale"))
	weather.from_dict(before)
	check(weather.query() == auto, "loading clears preview")
	weather.override_conditions(weather.preset("fog"))
	check(weather.set_weather("rain") and not weather.query().manual and weather.query().rain == 1.0, "immediate rain command")
	weather.from_dict(weather.to_dict())
	check(weather.kind == "rain" and weather.query().rain == 1.0, "rain command survives save")
	var saved_rain := weather.to_dict()
	var west := _source(Vector3(-1200, 0, 2))
	weather.set_region(west, true)
	var changes := []
	weather.changed.connect(func(snapshot: Dictionary) -> void: changes.append(snapshot.kind))
	weather.from_dict(saved_rain)
	weather.set_region(Service.HOME, true)
	check(weather.kind == "rain" and weather.query().rain == 1.0 and weather.to_dict() == saved_rain,
		"immediate position sync after loading preserves explicit rain")
	check(changes == ["rain"], "restoring the ship does not emit weather twice")
	check(not weather.set_weather("storm") and weather.kind == "rain", "unknown command rejected")
	weather.set_region(west, true)
	weather.set_region(Service.HOME, true)
	check(weather.query() == auto, "only the first position sync uses the saved kind")
	for fps: int in [30, 60, 120]:
		weather.configure(config)
		for step in fps + 1:
			weather.override_conditions({"wind": float(step) / fps})
			weather.tick(1.0 / fps)
		check(weather.query().wind > 0.89, "wind follows a continuous one-second drag at %d fps" % fps)
		weather.tick(0.1)
		check(weather.query().wind == 1.0, "wind settles after release at %d fps" % fps)
	weather.configure({"mode":"fixed", "fixed_kind":"clear"})
	weather.from_dict({"kind":"rain", "remaining":12.0, "duration":240, "seed":123})
	before = weather.to_dict()
	weather.tick(500.0)
	check(weather.fixed and weather.kind == "clear" and weather.to_dict() == before, "legacy fixed override")
	weather.configure({"mode":"cycle", "duration_seconds":10, "seed":1})
	weather.tick(10.0)
	check(weather.kind == "cloudy" and weather.seed_value == 48271, "legacy cycle stream")

func _tempest() -> void:
	var weather := Service.new()
	weather.configure(config)
	weather.override_conditions(weather.preset("tempest"))
	weather.tick(1)
	check(weather.query().tempest == 0.0 and not weather.query().manual,"no storm at home")
	weather.set_region("offshore_e2",true)
	while weather.query().tempest > 0.0: weather.tick(weather.remaining)
	var natural := weather.query()
	weather.override_conditions(weather.preset("gale"))
	weather.tick(1.0)
	check(weather.query().tempest == 0.0 and weather.query().label == "大风浪", "ordinary gale remains navigable")
	weather.override_conditions(weather.preset("tempest"))
	weather.tick(0.5)
	check(is_equal_approx(weather.query().tempest, 0.5), "continuous onset")
	weather.tick(0.5)
	var state := weather.query()
	check(state.tempest == 1.0 and state.label == "暴风雨" and state.rain == 1.0 and state.kind == "rain",
		"tempest uses the compatible rain category")
	check(weather.to_dict().kind == natural.kind, "manual tempest is transient")
	weather.override_conditions({})
	weather.tick(0.5)
	check(is_equal_approx(weather.query().tempest, 0.5), "continuous clearance")
	weather.tick(0.5)
	check(weather.query().tempest == 0.0 and not weather.query().manual, "returns to regional forecast")
	weather.configure(config)
	weather.set_region("offshore_e4")
	weather.tick(2.5)
	check(weather.query().tempest == 1.0 and is_equal_approx(weather.query().front,0.5),"boss storm immediate, lighting blends")
	weather.tick(2.5)
	state = weather.query()
	var saved := weather.to_dict()
	weather.override_conditions(weather.preset("clear"))
	check(not weather.set_weather("clear") and weather.query().tempest == 1.0, "boss cannot be cleared")
	weather.configure(config)
	weather.from_dict(saved)
	weather.set_region("offshore_e4", true)
	check(state.tempest == 1.0 and weather.query() == state and saved.version == 2 and saved.size() == 5,
		"natural tempest restores from v2 seed and actual ship location")

	saved.kind = "clear"
	weather.from_dict(saved)
	weather.set_region("offshore_e4",true)
	check(weather.query().tempest == 1.0 and weather.query().rain == 1.0,"old sunny save corrected")
	weather.set_region("offshore_n4")
	check(weather.query().tempest == 0.0 and weather.query().label != "暴风雨","leave storm immediately")

func run() -> void:
	config = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/weather.json"))
	_chart()
	_travel()
	_commands()
	_tempest()
	print("[sea-weather] %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
