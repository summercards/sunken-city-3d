extends VBoxContainer
## Live controls, deliberately separate from the saved colour/lighting offsets.
const PRESETS := {"clear":"晴", "cloudy":"多云", "fog":"海雾", "rain":"阵雨", "gale":"大风浪", "tempest":"暴风雨"}
const FIELDS := {"cloud":"云量", "mist":"海雾", "rain":"降雨", "wind":"风力", "direction":"吹向", "swell":"浪涌"}
var _query: Callable
var _preset: Callable
var _submit: Callable
var _status: Label
var _badge: Label
var _values := {}
var sliders := {}
var buttons := {}
var _left := 0.0
var _tempest := 0.0

func build(panel) -> void:
	name = "SeaWeather"
	set_meta("island_label", true)
	add_theme_constant_override("separation", 10)
	var line := HBoxContainer.new()
	add_child(line)
	_status = panel._label("当前海域", 15, Color("#154556"))
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_status)
	_badge = panel._label("", 12, Color("#88552b"))
	line.add_child(_badge)
	var row := GridContainer.new()
	row.columns = 3
	add_child(row)
	for id: String in PRESETS:
		var b: Button = panel._button(PRESETS[id], choose.bind(id))
		b.add_theme_font_size_override("font_size", 12)
		b.custom_minimum_size.y = 30
		row.add_child(b)
		buttons[id] = b
	for field: String in FIELDS:
		if field in ["cloud","wind"]: add_child(panel._separator())
		var strip := HBoxContainer.new()
		strip.custom_minimum_size.y = 31
		strip.add_theme_constant_override("separation", 12)
		add_child(strip)
		var title: Label = panel._label(FIELDS[field], 13, Color("#294a56"))
		title.custom_minimum_size.x = 42
		strip.add_child(title)
		var slider := HSlider.new()
		slider.name = field
		slider.focus_mode = Control.FOCUS_NONE
		slider.step = 1
		slider.max_value = 359 if field == "direction" else 100
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slider.value_changed.connect(_adjust.bind(field))
		for key in ["slider", "grabber_area", "grabber_area_highlight"]:
			var bar := StyleBoxFlat.new()
			bar.bg_color = Color("#cccbc0") if key == "slider" else Color("#238777")
			bar.set_corner_radius_all(3)
			bar.content_margin_top = 3.0
			bar.content_margin_bottom = 3.0
			slider.add_theme_stylebox_override(key, bar)
		strip.add_child(slider)
		sliders[field] = slider
		var value: Label = panel._label("", 12, Color("#116359"))
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.custom_minimum_size.x = 74
		_values[field] = value
		strip.add_child(value)
	var resume: Button = panel._button("恢复本海域自动天气", choose.bind(""))
	resume.custom_minimum_size.y = 32
	resume.add_theme_font_size_override("font_size", 13)
	add_child(resume)
	buttons[""] = resume

func bind(query: Callable, preset: Callable, submit: Callable) -> void:
	_query = query
	_preset = preset
	_submit = submit

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_left -= delta
	if _left <= 0.0: refresh()

func refresh() -> void:
	_left = 0.18
	if not _query.is_valid(): return
	var state: Dictionary = _query.call()
	_status.text = "%s  ·  %s" % [state.area_name, state.label]
	_badge.text = "手动" if state.manual else "自动   %d s" % ceili(state.remaining)
	var chance := int(state.get("tempest_chance",0))
	for id in PRESETS:
		buttons[id].disabled = chance == 100 or (id == "tempest" and chance == 0)
	buttons.fog.text = "大雾" if state.get("dense_fog_area",false) else "海雾"
	for slider in sliders.values(): slider.editable = chance != 100
	if chance == 100: _badge.text = "终年风暴"
	if not state.manual: _fill(state)

func _fill(values: Dictionary) -> void:
	_tempest = float(values.get("tempest", 0.0))
	for id: String in sliders:
		if id == "direction":
			var v: Vector2 = values.wind_dir
			sliders[id].set_value_no_signal(posmod(roundi(rad_to_deg(atan2(v.x, -v.y))), 360))
		else:
			sliders[id].set_value_no_signal(roundf(values[id] * 100.0))
		_format(id)

func _format(id: String) -> void:
	var n := int(sliders[id].value)
	var bearings := ["北","东北","东","东南","南","西南","西","西北"]
	_values[id].text = "%s %d°" % [bearings[roundi(n / 45.0) % 8], n] if id == "direction" else "%d%%" % n

func choose(id: String) -> void:
	if not _submit.is_valid(): return
	if id.is_empty():
		_submit.call({})
	elif PRESETS.has(id):
		var values: Dictionary = _preset.call(id)
		values.wind_dir = _query.call().wind_dir
		_fill(values)
		_submit.call(values)
	refresh()

func _adjust(_value: float, field: String) -> void:
	if not _submit.is_valid(): return
	_format(field)
	var data := {"tempest":_tempest}
	for key: String in sliders:
		if key == "direction":
			data.wind_dir = Vector2.UP.rotated(deg_to_rad(sliders[key].value))
		else:
			data[key] = sliders[key].value * 0.01
	_submit.call(data)
	refresh()
