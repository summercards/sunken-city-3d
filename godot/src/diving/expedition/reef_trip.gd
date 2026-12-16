extends Node3D
## Home-only dive activity. No input or settlement survives leaving the runtime.
const Encounter = preload("res://src/diving/expedition/reef_encounter.gd")
const ItemDB = preload("res://src/inventory/item_db.gd")
const NET_RADIUS := 3.6
const VAULT := "reef_echo"
const REACH := [14.0, 10.5, 17.0]
const TIMES := [0.38, 0.52, 0.34]
const KEYS := [KEY_1, KEY_2, KEY_3]
var region
var session
var ctrl
var visual
var camera: Camera3D
var echoes
var shells: Array[Node3D]
var animals: Dictionary = {}
var sites: Array[Node3D] = []
var hud
var gear := 0  # First slot is ready on entry; X still stows it.
var salvage
var focus: Node3D
var tracking: Node3D
var casting: Node3D
var elapsed := 0.0
var epoch := -1
var claimed := false
var notice := ""
var hold := 0.0
var scan_time := 0.0
var overlay: CanvasLayer
var _epoch_timer := 0.0
var _chime := AudioStreamPlayer.new()
var _tones: Array[AudioStreamWAV] = []


func setup(map: Node3D, owner_session: Node) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	region = map
	session = owner_session
	camera = region.get_node("Camera")
	visual = region.get_node("DiverVisual")
	ctrl = region.dive_controller
	overlay = region.get_node("DiveMapHUD")
	for kind in Encounter.SPOTS:
		var animal := Encounter.new()
		animal.name = kind
		add_child(animal)
		animal.spawn(kind)
		animals[kind] = animal
		sites.append(animal)
	echoes = preload("res://scenes/underwater/echo_reef/echo_reef.tscn").instantiate()
	echoes.position = Vector3(12, 31, 12)
	add_child(echoes)
	shells = echoes.targets()
	sites.append(echoes)
	echoes.reward_requested.connect(_treasure)
	salvage = preload("res://src/diving/expedition/reef_salvage.gd").new()
	add_child(salvage)
	salvage.setup(self)
	add_child(_chime)
	_chime.volume_db = -13
	for hz in [380, 210, 740, 554, 880]:
		_tones.append(_tone(hz))
	var layer := CanvasLayer.new()
	layer.layer = 19
	add_child(layer)
	hud = preload("res://src/diving/expedition/reef_guide.gd").new()
	hud.set_meta("cozy_skip", true)
	hud.trip = self
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_refresh()


## 声贝共用一个宝箱；裂缝、补给箱无论是否耗尽均占各自的位置。
func pickup_positions() -> PackedVector3Array:
	var positions := PackedVector3Array([echoes.global_position])
	for station: Node3D in salvage.stations:
		positions.append(station.global_position)
	return positions


func _refresh() -> void:
	_cancel()
	tracking = null
	salvage.cancel()
	salvage.vault_ready = false
	epoch = session.current_resource_epoch()
	for animal in animals.values():
		animal.reset(session.reef_taken(animal.key))
	claimed = session.reef_taken(VAULT)
	echoes.set_claimed(claimed)


func available() -> bool:
	return is_instance_valid(session) and session._keepsake_interactive() and region.air.air > 0 and not region.air.emptied and ctrl.machine.current == "swim" \
		and not ctrl.transition_frozen and not ctrl.auto_surfacing() and not get_tree().paused \
		and not region.get_meta("underwater_surface_debug_open", false)


func _process(dt: float) -> void:
	if not available():
		hud.hide()
		salvage.cancel()
		_cancel()
		if gear >= 0: visual.set_capture_pose(-1, false)
		return
	hud.show()
	_epoch_timer -= dt
	if _epoch_timer <= 0:
		_epoch_timer = 0.75
		if epoch != session.current_resource_epoch(): _refresh()
	hold = maxf(0.0, hold - dt)
	scan_time = maxf(0.0, scan_time - dt)
	var pos: Vector3 = region.dive_position()
	for animal in animals.values():
		if animal.advance(dt, pos, ctrl.sprinting) == "wake":
			_say(animal.label + "醒来游走了")
	salvage.advance(dt)
	if casting:
		if not reachable(casting) or epoch != session.current_resource_epoch():
			_say("失去目标，靠近并保持视线")
			_cancel()
		else:
			elapsed += dt
			if elapsed >= TIMES[gear]:
				var hit := casting
				_cancel()
				visual.capture_action("reel")
				_impact(hit)
	focus = casting
	# Keep the feedback on the catch during its reaction and while G is offered.
	# Direct clicks and J still resolve their own targets, even in this interval.
	var reacting: bool = tracking is Encounter and tracking.reaction_progress() < 1.0
	if not focus and not salvage.active and not (salvage.near is Encounter) and not reacting:
		focus = _select(get_viewport().get_visible_rect().size * 0.5, false)
	if gear >= 0 and not salvage.active:
		# Keep the first tool low while swimming; raise it only on player input.
		var aiming := casting != null if gear == 0 else focus != null and reachable(focus)
		visual.set_capture_pose(gear, aiming, focus.global_position if aiming else Vector3.INF)
	hud.queue_redraw()


func _clear(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1, [region.collision_runtime.viewer.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# When stowed, preview the first slot without equipping it on a miss.
func effective_gear() -> int:
	return maxi(gear, 0)


func reachable(target: Node3D) -> bool:
	if not target.visible: return false
	if target in shells:
		if gear != 2 or claimed or salvage.vault_ready: return false
	elif target.retired or target.landed: return false
	var point := target.global_position
	var pos: Vector3 = region.dive_position()
	return pos.distance_to(point) <= REACH[effective_gear()] and not camera.is_position_behind(point) \
		and get_viewport().get_visible_rect().has_point(camera.unproject_position(point)) \
		and _clear(pos, point) and _clear(camera.global_position, point)


func _select(screen: Vector2, click: bool) -> Node3D:
	var best: Node3D
	var height := get_viewport().get_visible_rect().size.y
	# Don't steal navigation clicks on empty water when the tools are stowed.
	var click_radius := height * 0.115 if gear >= 0 else 32.0
	var score := INF if click else height * 0.49
	var pos: Vector3 = region.dive_position()
	for obj in animals.values() + shells:
		if not obj.visible or ((claimed or salvage.vault_ready) if obj in shells else obj.retired or obj.landed): continue
		var p: Vector3 = obj.global_position
		if camera.is_position_behind(p) or p.distance_to(pos) > 23.0: continue
		var pixel := camera.unproject_position(p)
		if not get_viewport().get_visible_rect().has_point(pixel): continue
		var cost := pixel.distance_to(screen)
		if cost >= score: continue
		if click:
			if cost >= click_radius and (obj in shells or not obj.covers_pixel(camera, pixel, screen)): continue
			if not reachable(obj): continue
		elif not _clear(pos, p) or not _clear(camera.global_position, p): continue
		elif p.distance_to(pos) > REACH[effective_gear()] or (obj in shells and gear != 2):
			cost += height * 0.15
		if cost < score:
			score = cost
			best = obj
	return best


func _unhandled_input(event: InputEvent) -> void:
	if not available(): return
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed: return
		var target := _select(event.position, true)
		# A pickup badge can overlap a swimming fish. Use the nearer screen hit.
		var gap := camera.unproject_position(target.global_position).distance_to(event.position) if target else INF
		if not salvage.point_at(event.position, gap):
			if not target or salvage.active: return
			_cast(target)
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.keycode if event.keycode else event.physical_keycode
		if not command(key): return
	else: return
	get_viewport().set_input_as_handled()


func command(key: int) -> bool:
	if not available(): return false
	if key == KEY_G:
		if not salvage.interact(): return false
	elif key == KEY_H:
		salvage.interact(true)
	elif key == KEY_C:
		salvage.seek()
	elif key == KEY_X:
		salvage.cancel()
		_cancel()
		gear = -1
		tracking = null
		visual.set_capture_pose(-1, false)
	elif salvage.active: return false
	elif key in KEYS:
		if gear != KEYS.find(key):
			_cancel()
			gear = KEYS.find(key)
			hold = 0.0
	elif key == KEY_V:
		_scan()
	elif key == KEY_J:
		_cast(_select(get_viewport().get_visible_rect().size * 0.5, false))
	else: return false
	return true


func _scan() -> void:
	_sound(2)
	scan_time = 1.35
	var start := sites.find(tracking)
	for step in range(1, sites.size() + 1):
		var site = sites[(start + step) % sites.size()]
		if (claimed if site == echoes else site.retired): continue
		tracking = site
		return
	_say("今日水下发现已收齐，明天再来")


func _cast(target: Node3D) -> void:
	if casting or salvage.active: return
	if not target or not reachable(target):
		_say("对准目标并靠近到 %.1f 米内 · V 寻迹" % REACH[effective_gear()])
		return
	gear = effective_gear()
	casting = target
	ctrl.tool_active = true
	hold = 0.0
	elapsed = 0
	visual.set_capture_pose(gear, true, target.global_position)
	visual.capture_action("cast")
	_sound(gear)


func _cancel() -> void:
	if casting: ctrl.tool_active = false
	casting = null
	elapsed = 0.0


func _impact(target) -> void:
	if target in shells:
		_say(echoes.hit(target) if gear == 2 else "需要用回声铃敲响声贝")
		return
	var landed := net_targets(target)
	for animal in landed:
		animal.immobilize(gear == 1)
	_sound(4)
	tracking = target
	focus = null
	_say(("网住 %d 条" % landed.size() if gear == 1 else "已击晕 · 40 秒后苏醒") + "   游近按 G 拾取")


## Re-evaluate at impact. Never grant a second fish for an empty patch of water.
func net_targets(primary) -> Array:
	var result := [primary]
	if gear != 1 or not primary.ordinary: return result
	for other in animals.values():
		if other == primary or other.landed or other.retired or not other.ordinary: continue
		if other.global_position.distance_to(primary.global_position) > (5.0 if salvage.extended else NET_RADIUS): continue
		if reachable(other) and _clear(primary.global_position, other.global_position):
			result.append(other)
	return result


func _treasure() -> void:
	if claimed: return
	salvage.vault_ready = true
	tracking = echoes
	_say("声贝宝箱已打开 · 游近按 G 取出珍珠")


func _award(finds: Dictionary) -> bool:
	var receipt: Dictionary = session.settle_reef(finds)
	if not receipt.ok:
		_say(receipt.reason)
		return false
	var labels := PackedStringArray()
	for id in receipt.reward:
		labels.append("%s × %d" % [ItemDB.get_item(id).label, receipt.reward[id]])
	_say("  ·  ".join(labels) + "   已收入潜水电包")
	_sound(3)
	visual.capture_action("caught")
	return true


func _say(text: String) -> void:
	notice = text
	hold = 2.25


func _sound(index: int) -> void:
	_chime.stream = _tones[index]
	_chime.play()


func _tone(hz: float) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(17640)
	for i in 8820:
		var t := float(i) / 22050
		var f := TAU * hz * t * (1 + t * 0.38)
		var sample := (sin(f) + sin(f * 1.5) * 0.33) * minf(t * 90, 1) * exp(-12 * t)
		data.encode_s16(i * 2, int(sample * 19600))
	sound.data = data
	return sound
