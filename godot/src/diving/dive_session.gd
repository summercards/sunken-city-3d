extends Node3D
## Stable save owner and transactional surface <-> independent dive-map router.
const Catalog = preload("res://src/diving/dive_map_catalog.gd")
const Grid = preload("res://src/diving/dive_grid.gd")
const DiveKeepsakes = preload("res://src/keepsakes/dive_keepsakes.gd")
const SeabedMaterials = preload("res://src/diving/seabed_materials.gd")
const DiveBag = preload("res://src/diving/dive_bag.gd")
const Items = preload("res://src/inventory/item_db.gd")
const Air = preload("res://src/diving/dive_air.gd")
const Schedule = preload("res://src/time/day_schedule.gd")
const UnderwaterSurfaceDebugScript = preload("res://src/rendering/underwater_surface_debug.gd")
const EXPEDITION_VERSION := 1
const DAILY_CAPS := {"wood": 2, "rope": 1, "parts": 1, "glass": 1, "pearl": 1, "fish": 2,
	"fish_mackerel": 3, "fish_bream": 3, "fish_puffer": 1, "fish_sea_butterfly": 1,
	"fish_surgeon": 3, "fish_ray": 1, "fish_football": 1}
const MAX_CONSUMED_IDS := 256
const MAX_DAILY_NODES := 256
const MAX_PHOTOS := 256
signal depth_changed(depth: float)
signal zone_changed(label: String)
signal air_changed(ratio: float, lamp_on: bool, found: int, total: int)
signal message(text: String)
signal exited
signal catch_returned(entries: Array)
signal bag_changed
signal transition_started(phase: String)
signal transition_phase(phase: String)
signal transition_completed(phase: String)
signal transition_failed(reason: String)
var give_resource: Callable
var give_rewards: Callable
## 三个刷取端口一起装配；丢出端口可选，不接管背包或存档。
var keepsake_taken: Callable
var keepsake_collect: Callable
var keepsake_day: Callable
var keepsake_held: Callable
var keepsake_release: Callable
var keepsake_drops_query: Callable
var keepsake_drops_commit: Callable
## 丢弃电包物品时从现实背包扣除的唯一写入口；不复制 Inventory 或自建第二份库存。
var bag_release_item: Callable
var _dive_keepsakes: DiveKeepsakes
var _seabed_materials: SeabedMaterials
## 本次下潜的 8 格电包；只记录这次捞到什么，返回海面即清空。
var _bag = DiveBag.new()
var _bag_penalty_done := false
## P1 content settlement uses a silent Inventory reservation followed by a
## single publish/rollback boundary; legacy chest rewards keep give_rewards.
var reward_prepare: Callable
var reward_commit: Callable
var reward_rollback: Callable
var curtain: CanvasLayer
var _closing := false
var _transition_pending := false
var _curtain_session := false
var _return_requested := false
var _transition_stage := "idle"
var trace: Dictionary = {"events":[],"load_begin":{},"commit_return":{}}
var source_query: Callable
## 只在进入时读取一次；本潜不随商店/存档变化。
var gear_query: Callable
var runtime: Node3D
var active := false
var switching := false
var source_id := ""
var map_id := ""
var air = Air.new()
var _host: Node3D
var _surface_parent: Node
var _surface_index := 0
var _previous_current: Node
var _surface_camera: Camera3D
var _economy_ticking := true
var _progress := {"found":[],"opened":[]}
## P1远征 durable owner。旧 found/opened 继续独立保存，不能把字符串内容ID塞进整数数组。
var _expedition := {"version": EXPEDITION_VERSION, "resource_epoch": 0,
	"consumed": [], "daily_yield": {}, "photos": []}
## 运行时活动锁只存在于本次潜水，不进入存档。
var _content_busy := false
var _content_serial := 0
var _content_token := ""
var _content_target_id := ""
var _content_action := ""
var _content_epoch := 0
var _content_generation := 0
var _content_settling := false
var _content_reward := {}
var _content_targets: Dictionary = {}
var _session_generation := 0
var _entry_point := Vector3.ZERO
var _surface_connections: Array = []
var _visibility: Array = []
var _top_level_nodes: Array = []
var _native_terrain: Array = []
var _curtain_parent: Node
var _curtain_index := 0
var _curtain_focus: Callable
var _surface_process_mode := Node.PROCESS_MODE_INHERIT
var _surface_frozen := false
var _surface_modes: Array = []
var _air_before_entry: Dictionary = {}
var _closed_draw: Dictionary = {}
var underwater_surface_debug

static func gear_profile(level: int) -> Dictionary:
	level = clampi(level, 1, 3)
	return {"level": level, "max_depth": Air.LIMITS[level], "drain_factor": Air.DRAIN[level]}

func gear_status() -> Dictionary:
	if not active or not is_instance_valid(runtime) or air.gear_level == 0: return {}
	var status := gear_profile(air.gear_level)
	var ctrl = runtime.dive_controller
	status.seconds_left = ceili(air.seconds_left(ctrl.surfacing_depth(), ctrl.velocity.length() > 0.20,
		ctrl.sprinting, ctrl.tool_active))
	return status

func danger_status() -> Dictionary:
	if not active or not is_instance_valid(runtime): return {}
	var fish = runtime.dive_controller.danger
	return fish.status() if is_instance_valid(fish) else {}

func configure(host: Node3D) -> void:
	_host = host
	_sync_expedition_epoch()
	assert(Catalog.validate() == "", Catalog.validate())
	assert(Grid.validate() == "", Grid.validate())
	underwater_surface_debug = UnderwaterSurfaceDebugScript.new()
	underwater_surface_debug.name = "UnderwaterSurfaceDebug"
	add_child(underwater_surface_debug)

func _get(property: StringName) -> Variant:
	if is_instance_valid(runtime): return runtime.get(property)
	if property == &"phase": return "surface"
	return null

func _set(property: StringName, value: Variant) -> bool:
	if is_instance_valid(runtime):
		for field in runtime.get_property_list():
			if field.name == property:
				runtime.set(property,value)
				return true
	return false

func _process(delta: float) -> void:
	if not active and not switching:
		air.update(delta,0.0,false,false)
		_sync_expedition_epoch()

## Public legacy adapter: display labels are never map keys; production injects position resolution.
## `surface_point` is the actor's real dive-in point; world-aligned maps turn it into the entry spot.
func dive(surface_point: Vector3, source := "") -> bool:
	if _closing or active or switching: return false
	_entry_point = surface_point
	var resolved := source
	if resolved.is_empty() and source_query.is_valid():
		resolved = str(source_query.call(surface_point))
	return enter_map(resolved)

## 生产入口：只表示请求已接受；真正的切图在 deferred 协程中执行。
func request_dive(surface_point: Vector3) -> bool:
	var route := Grid.resolve(surface_point)
	return _request_entry(surface_point, str(route.get("source", "")), route)

## Explicit map-ID adapter for transition fixtures, never used by Main.
func request_map_preview(surface_point: Vector3, source: String) -> bool:
	return _request_entry(surface_point, source, {})

func _request_entry(surface_point: Vector3, resolved: String, route: Dictionary) -> bool:
	if _closing or active or switching or not is_instance_valid(_host) or not _host.is_inside_tree(): return false
	if not air.can_dive():
		message.emit("刚上浮，先喘口气（%.0f 秒）" % ceil(air.recover))
		return false
	if is_instance_valid(curtain) and curtain.phase != "idle": return false
	var entry := Catalog.preview_map(resolved) if route.is_empty() else Catalog.get_map(resolved)
	if entry.is_empty():
		message.emit("此海域尚未配置海底地图")
		return false
	_entry_point = surface_point
	switching = true
	_return_requested = false
	if not is_instance_valid(curtain):
		_begin_legacy_request.call_deferred(resolved, route)
	else:
		_transition_pending = true
		_air_before_entry = _air_snapshot()
		_begin_production_dive.call_deferred(resolved, route)
	return true

func _begin_legacy_request(id: String, route: Dictionary) -> void:
	if _closing: return
	if not _enter_legacy_map(id, route): switching = false

func enter_map(id: String) -> bool:
	if _closing or active or switching or not is_instance_valid(_host) or not _host.is_inside_tree(): return false
	return _enter_legacy_map(id)

func _enter_legacy_map(id: String, route: Dictionary = {}) -> bool:
	if not air.can_dive():
		message.emit("刚上浮，先喘口气（%.0f 秒）" % ceil(air.recover))
		return false
	var entry := Catalog.preview_map(id) if route.is_empty() else Catalog.get_map(id)
	if entry.is_empty():
		message.emit("此海域尚未配置海底地图")
		return false
	var packed := load(str(entry.scene_path)) as PackedScene
	if packed == null: return false
	var candidate := packed.instantiate() as Node3D
	if not _validate_candidate(candidate,entry):
		if is_instance_valid(candidate): candidate.free()
		return false
	return _enter_map_core(id,entry,candidate,false,route)

func _validate_candidate(candidate: Node3D, entry: Dictionary) -> bool:
	if candidate == null:
		return false
	var aligned := bool(entry.get("world_aligned",false))
	var required: Array = ["Camera","WorldEnvironment","Water"] if aligned else ["Regions","Deco","Chests","DiveCamera","WorldEnvironment"]
	for node_name in required:
		if not candidate.has_node(node_name):
			message.emit("海底地图结构不完整，未离开海面")
			return false
	if candidate.map_id != entry.map_id or candidate.chest_id_base != entry.chest_id_base:
		message.emit("海底地图登记不一致，未离开海面")
		return false
	if aligned and not candidate.has_method("begin_dive"):
		message.emit("海底地图无法按海面坐标入水，未离开海面")
		return false
	if not aligned:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(candidate.swim_data_path))
		if not data is Dictionary or not data.has("chests") or not data.has("solids"):
			message.emit("海底地图数据不可用，未离开海面")
			return false
	return true

func _enter_map_core(id: String, entry: Dictionary, candidate: Node3D, production: bool, route: Dictionary) -> bool:
	switching = true
	_session_generation += 1
	_invalidate_content()
	_bag.clear()
	_bag_penalty_done = false
	bag_changed.emit()
	var aligned := bool(entry.get("world_aligned",false))
	source_id = id
	map_id = str(entry.map_id)
	runtime = candidate
	runtime.set_meta("session_owned", true)
	if production:
		runtime.set_meta("request_surface_transition", Callable(self, "_request_return"))
	var sunlight := _surface_sunlight()
	if runtime.has_method("configure_underwater_light"):
		runtime.configure_underwater_light(sunlight)
	air.gear_level = clampi(int(gear_query.call()), 1, 3) if gear_query.is_valid() else 0
	runtime.air = air
	runtime.give_resource = give_resource
	runtime.give_rewards = give_rewards
	preload("res://src/diving/uw_materials.gd").freeze_time(-1.0)
	preload("res://src/diving/uw_materials.gd").set_lamp(false,Vector3.ZERO,Vector3.FORWARD)
	_surface_parent = _host.get_parent()
	_surface_index = _host.get_index()
	var tree := get_tree()
	_surface_camera = get_viewport().get_camera_3d()
	_previous_current = tree.current_scene
	if not production: _economy_ticking = bool(tree.root.get_node("Economy").ticking)
	_host.set_meta("dive_map_suspended",true)
	if get_parent() != tree.root: reparent(tree.root,false)
	_surface_connections.clear()
	_visibility.clear()
	_top_level_nodes.clear()
	_native_terrain.clear()
	_capture_surface_state(_host)
	for state in _native_terrain: state.parent.remove_child(state.node)
	_surface_parent.remove_child(_host)
	tree.root.get_node("Economy").ticking = false
	tree.root.add_child(runtime)
	tree.current_scene = runtime
	var environment: WorldEnvironment = runtime.get_node("WorldEnvironment")
	if not aligned and not runtime.setup([],environment):
		active = true
		_commit_return(not production,false)
		if not production: switching = false
		message.emit("海底地图校验未通过，已返回海面")
		return false
	var profile = _host.get("avatar_profile")
	if profile != null and profile.has_method("query") and runtime.get("dive_controller") != null:
		runtime.dive_controller.character.apply_avatar(profile.query())
	runtime.from_dict(_progress)
	runtime.depth_changed.connect(func(value: float): depth_changed.emit(value))
	runtime.zone_changed.connect(func(value: String): zone_changed.emit(value))
	runtime.air_changed.connect(func(ratio: float, lamp: bool, found: int, total: int): air_changed.emit(ratio,lamp,found,total))
	runtime.message.connect(func(text: String): message.emit(text))
	runtime.exited.connect(_request_return)
	var overlay := preload("res://src/diving/dive_map_hud.gd").new()
	overlay.name = "DiveMapHUD"
	overlay.session = self
	runtime.add_child(overlay)
	runtime.tree_exited.connect(_runtime_tree_exited,CONNECT_ONE_SHOT)
	active = true
	if production: _set_runtime_transition_frozen(true)
	var accepted := true
	var offshore := bool(entry.get("offshore", false))
	if aligned:
		var start := _entry_point
		if offshore:
			var local: Vector2 = route.get("point", Grid.ENTRY.get_center())
			start = Vector3(local.x, 0, local.y)
		accepted = runtime.begin_dive(start, route.get("bounds", Rect2()))
	elif not route.is_empty():
		accepted = runtime.begin_mapped_dive(route.point, route.bounds, str(entry.label))
	else:
		runtime.dive(Vector3.ZERO,str(entry.label))
	if not accepted:
		if not production: _commit_return(true,false)
		message.emit("这段水下没有可入水的空间，已返回海面")
		return false
	if underwater_surface_debug != null:
		underwater_surface_debug.bind_runtime(runtime)
	if not offshore:
		_install_dive_keepsakes(aligned)
		_install_seabed_materials()
	if aligned and map_id == "dive_home_seabed":
		var trip := preload("res://src/diving/expedition/reef_trip.gd").new()
		trip.name = "ReefTrip"
		runtime.add_child(trip)
		trip.setup(runtime, self)
		if is_instance_valid(_dive_keepsakes): _dive_keepsakes.reserve_sites(trip.pickup_positions())
	elif not aligned and is_instance_valid(_dive_keepsakes):
		_dive_keepsakes.reserve_sites(runtime.chest_positions())
	# Preserve the established local HUD order as additional map owners mount.
	if is_instance_valid(_dive_keepsakes): runtime.move_child(_dive_keepsakes, overlay.get_index())
	if not production: switching = false
	return true

func _install_dive_keepsakes(aligned: bool) -> void:
	if not (keepsake_taken.is_valid() and keepsake_collect.is_valid() and keepsake_day.is_valid()): return
	_dive_keepsakes = DiveKeepsakes.new()
	_dive_keepsakes.name = "DiveKeepsakes"
	var drops: Array[Dictionary] = []
	if keepsake_drops_query.is_valid(): drops = keepsake_drops_query.call(map_id)
	_dive_keepsakes.configure(runtime, map_id, aligned, {"taken": keepsake_taken, "collect": Callable(self, "_collect_keepsake"),
		"day": keepsake_day, "held": keepsake_held, "release": Callable(self, "_release_keepsake"),
		"enabled": _keepsake_interactive, "notify": func(text: String) -> void: message.emit(text)}, drops)
	runtime.add_child(_dive_keepsakes)


## 收藏品拾取先占电包格；电包满或现实背包放不下时整件拒绝，目标留在原处。
func _collect_keepsake(owner_map: String, slot: int, item_id: String, home_key := "") -> Dictionary:
	if not _bag.can_add(item_id, 1):
		return {"ok": false, "reason": "潜水电包已满（%d 格），先丢弃或用 T 丢出" % DiveBag.CAPACITY}
	var result: Dictionary = keepsake_collect.call(owner_map, slot, item_id, home_key)
	if result.get("ok", false) and _bag.add(item_id, 1): bag_changed.emit()
	return result


func _release_keepsake(item_id: String) -> bool:
	var released := bool(keepsake_release.call(item_id)) if keepsake_release.is_valid() else false
	if released and _bag.take_one(item_id): bag_changed.emit()
	return released


func dive_bag_entries() -> Array[Dictionary]:
	return _bag.entries()


func dive_bag_slots() -> int:
	return _bag.slots_used()


func dive_bag_capacity() -> int:
	return _bag.capacity()


func dive_bag_total() -> int:
	return _bag.total_items()


func dive_bag_signature() -> String:
	return _bag.signature()


## 电包里的丢弃：先从同一份背包扣除，再把收藏品实体留在当前海域（材料只消失）。
## 整个堆一次丢出，避免一格格点；UI 在操作前已让玩家明确选中这一格。
func discard_bag_entry(index: int) -> Dictionary:
	if not active or switching or _closing or not is_instance_valid(runtime):
		return {"ok": false, "reason": "当前不能丢弃电包物品"}
	var row: Dictionary = _bag.entries()[index] if index >= 0 and index < _bag.slots_used() else {}
	if row.is_empty(): return {"ok": false, "reason": "这格已经是空的"}
	var id := str(row.id)
	var amount := int(row.count)
	if bag_release_item.is_valid() and not bool(bag_release_item.call(id, amount)):
		return {"ok": false, "reason": "背包里已经没有这件物品"}
	_bag.remove_at(index)
	if is_instance_valid(_dive_keepsakes): _dive_keepsakes.spawn_discard(id)
	message.emit("已丢弃：%s ×%d" % [Items.label(id), amount])
	bag_changed.emit()
	return {"ok": true, "id": id, "count": amount}

func _keepsake_interactive() -> bool:
	return active and not switching and not _closing and not _content_busy and not _return_requested

## 隔离夹具可访问当前地图的状态与同输入链命令，不强制刷取或绕过拾取验证。
func keepsake_runtime() -> DiveKeepsakes:
	return _dive_keepsakes if is_instance_valid(_dive_keepsakes) else null

func _install_seabed_materials() -> void:
	var layout := runtime.get_node_or_null("MaterialLayout") as Node3D
	if layout == null: return
	_seabed_materials = SeabedMaterials.new()
	_seabed_materials.name = "SeabedMaterials"
	_seabed_materials.configure(runtime, map_id, layout, {"enabled": _keepsake_interactive,
		"taken": material_taken, "collect": collect_material,
		"notify": func(text: String) -> void: message.emit(text)})
	runtime.add_child(_seabed_materials)
	if is_instance_valid(_dive_keepsakes): _dive_keepsakes.reserve_sites(_seabed_materials.pickup_positions())

func material_runtime() -> SeabedMaterials:
	return _seabed_materials if is_instance_valid(_seabed_materials) else null

## 每个定点每天只采一次；状态跟远征同一日界，随潜水快照保存。
func material_taken(owner_map: String, key: String) -> bool:
	if owner_map != map_id or key.is_empty(): return true
	var rows: Dictionary = _expedition.get("materials", {})
	return int(rows.get(key, -1)) == _clock_day(_clock_snapshot())

func _begin_production_dive(id: String, route: Dictionary) -> void:
	if _closing: return
	_curtain_session = true
	_borrow_curtain()
	# Session 与幕先留在 root，海面整棵树才可以冻结且不影响圆幕 tween。
	reparent(get_tree().root,false)
	_freeze_surface()
	_transition_started("dive")
	await curtain.cover_blank()
	if _closing: return
	await _await_curtain_draw()
	if _closing: return
	_trace("load_begin")
	var entry := Catalog.preview_map(id) if route.is_empty() else Catalog.get_map(id)
	var path := str(entry.scene_path)
	var error := ResourceLoader.load_threaded_request(path,"PackedScene")
	if error != OK:
		await _fail_transition("海底地图加载失败，未离开海面")
		return
	var deadline := Time.get_ticks_msec() + 30000
	var status: int = ResourceLoader.load_threaded_get_status(path)
	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		if _closing: return
		status = ResourceLoader.load_threaded_get_status(path)
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		await _fail_transition("海底地图加载失败或超时，未离开海面")
		return
	var packed := ResourceLoader.load_threaded_get(path) as PackedScene
	var candidate := packed.instantiate() as Node3D if packed != null else null
	if not _validate_candidate(candidate,entry):
		if is_instance_valid(candidate): candidate.free()
		await _fail_transition("海底地图校验未通过，已返回海面")
		return
	if not _enter_map_core(id,entry,candidate,true,route):
		await _fail_transition("海底地图或本格入水通道不可用，已返回海面")
		return
	_transition_phase("preparing")
	var ready := await _await_runtime_ready()
	if _closing: return
	if not ready:
		await _fail_transition("海底入口准备失败或超时，已返回海面")
		return
	# 碰撞与入口选点已准备，但尚未播放下沉；提交初始角色/相机后展开。
	await get_tree().process_frame
	if _closing: return
	await _await_curtain_draw()
	if _closing: return
	_trace("entry_ready")
	_transition_phase("opening")
	await curtain.uncover_blank()
	if _closing: return
	# 圆幕完全打开才释放可见入水；仍属于同一 enter 阶段和切图事务。
	# 玩家能看见扑通/下沉，期间输入、日期、耗氧和写盘继续冻结。
	_transition_phase("entering")
	var controller: Node = runtime.get("dive_controller") if is_instance_valid(runtime) else null
	if controller != null: controller.release_entry()
	if not await _await_entry_complete():
		if _closing: return
		await curtain.cover_blank()
		await _await_curtain_draw()
		await _fail_transition("入水动作未完成，已返回海面")
		return
	if _closing: return
	_set_runtime_transition_frozen(false)
	_air_before_entry.clear()
	_transition_pending = false
	switching = false
	_transition_complete("dive")
	if _return_requested: _request_return()

func _await_runtime_ready() -> bool:
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		if _closing or not is_instance_valid(runtime) or not runtime.is_inside_tree(): return false
		var controller: Node = runtime.get("dive_controller")
		var phase := str(controller.machine.current) if controller != null else str(runtime.get("phase"))
		if phase in ["surface","exit"]: return false
		var ready: bool = controller.entry_is_prepared() if controller != null else phase == "swim"
		var verified: Variant = runtime.get("entry_verified")
		if verified != null: ready = ready and bool(verified)
		if ready: return true
		await get_tree().process_frame
	trace.events.append({"event":"runtime_ready_timeout","phase":str(runtime.get("phase")) if is_instance_valid(runtime) else "freed"})
	return false

func _await_entry_complete() -> bool:
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		if _closing or not is_instance_valid(runtime) or not runtime.is_inside_tree(): return false
		var controller: Node = runtime.get("dive_controller")
		if controller == null or controller.machine.current in ["surface", "exit"]: return false
		if controller.machine.current == "swim": return true
		await get_tree().process_frame
	return false

func _await_curtain_draw() -> void:
	_closed_draw.clear()
	var before := Engine.get_process_frames()
	var drawn_before := Engine.get_frames_drawn()
	if DisplayServer.get_name() == "headless": await get_tree().process_frame
	else: await RenderingServer.frame_post_draw
	if _closing or not is_instance_valid(curtain): return
	if curtain.visible and curtain.phase == "closed" and is_zero_approx(curtain.openness):
		_closed_draw = {"barrier":"process_frame" if DisplayServer.get_name() == "headless" else "frame_post_draw",
			"process_before":before,"process_after":Engine.get_process_frames(),
			"frames_drawn_before":drawn_before,"frames_drawn":Engine.get_frames_drawn(),"curtain_id":curtain.get_instance_id()}
	# Return to a normal process-frame boundary before loading, detaching scenes,
	# restoring Terrain3D or rebaking navigation. Never mutate the render world
	# inside the RenderingServer post-draw signal dispatch stack.
	await get_tree().process_frame

func _set_runtime_transition_frozen(value: bool) -> void:
	if not is_instance_valid(runtime): return
	var controller: Node = runtime.get("dive_controller")
	if controller != null: controller.transition_frozen = value

func _await_exit_presentation() -> bool:
	if not is_instance_valid(runtime): return false
	var controller: Node = runtime.get("dive_controller")
	if controller == null or controller.machine.current != "exit": return false
	if controller.has_method("grant_exit_presentation"): controller.grant_exit_presentation()
	var deadline := Time.get_ticks_msec() + 2200
	while is_instance_valid(runtime) and controller.machine.current == "exit" \
			and Time.get_ticks_msec() < deadline and not _closing:
		if bool(controller.get("exit_presentation_finished")):
			if controller.has_method("revoke_exit_presentation"): controller.revoke_exit_presentation()
			return true
		await get_tree().physics_frame
	var finished := is_instance_valid(controller) and bool(controller.get("exit_presentation_finished"))
	if is_instance_valid(controller) and controller.has_method("revoke_exit_presentation"):
		controller.revoke_exit_presentation()
	return finished

func _transition_started(kind: String) -> void:
	_closed_draw.clear()
	trace.events.append({"event":"transition_started","phase":kind})
	transition_started.emit(kind)
	_transition_phase("closing")

func _transition_phase(value: String) -> void:
	_transition_stage = value
	trace.events.append({"event":"transition_phase","phase":value})
	transition_phase.emit(value)

func _transition_complete(kind: String) -> void:
	_transition_stage = "idle"
	trace.events.append({"event":"transition_completed","phase":kind})
	transition_completed.emit(kind)

func _trace(event: String) -> void:
	var closed: bool = is_instance_valid(curtain) and curtain.visible and curtain.phase == "closed" and is_zero_approx(curtain.openness)
	var evidence := {"event":event,"curtain_closed":closed,"curtain_drawn":closed and not _closed_draw.is_empty(),
		"draw_evidence":_closed_draw.duplicate(),"process_frame":Engine.get_process_frames()}
	trace.events.append(evidence)
	trace[event] = evidence

func _borrow_curtain() -> void:
	if not is_instance_valid(curtain) or is_instance_valid(_curtain_parent): return
	_curtain_parent = curtain.get_parent()
	_curtain_index = curtain.get_index()
	_curtain_focus = curtain.focus_query
	curtain.focus_query = _curtain_runtime_focus
	curtain.reparent(get_tree().root,false)

func _curtain_runtime_focus() -> Vector2:
	if is_instance_valid(runtime) and runtime.is_inside_tree():
		var controller: Node = runtime.get("dive_controller")
		if controller != null and is_instance_valid(controller.camera):
			return controller.camera.unproject_position(runtime.dive_position() + Vector3.UP * 0.4)
	# 只在 Main 仍在树中时调用原来的海面取景端口。
	if is_instance_valid(_host) and _host.is_inside_tree() and _curtain_focus.is_valid(): return _curtain_focus.call()
	return get_viewport().get_visible_rect().size * 0.5

func _restore_curtain() -> void:
	if not _curtain_session: return
	if is_instance_valid(curtain):
		curtain.focus_query = _curtain_focus
		if is_instance_valid(_curtain_parent):
			curtain.reparent(_curtain_parent,false)
			_curtain_parent.move_child(curtain,mini(_curtain_index,_curtain_parent.get_child_count()-1))
	_curtain_parent = null
	_curtain_focus = Callable()
	_curtain_session = false

func _freeze_surface() -> void:
	if _surface_frozen: return
	_surface_frozen = true
	_surface_process_mode = _host.process_mode
	_economy_ticking = bool(get_tree().root.get_node("Economy").ticking)
	_freeze_surface_nodes(_host)
	_host.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().root.get_node("Economy").ticking = false

func _freeze_surface_nodes(node: Node) -> void:
	# HUD 等 ALWAYS 子节点不继承 Main 的禁用，须逐一保存并冻结。
	for child in node.get_children():
		if child.process_mode != Node.PROCESS_MODE_INHERIT:
			_surface_modes.append({"node":child,"mode":child.process_mode})
			child.process_mode = Node.PROCESS_MODE_DISABLED
		_freeze_surface_nodes(child)

func _thaw_surface() -> void:
	if not _surface_frozen: return
	for state in _surface_modes:
		if is_instance_valid(state.node): state.node.process_mode = state.mode
	_surface_modes.clear()
	if is_instance_valid(_host): _host.process_mode = _surface_process_mode
	if is_inside_tree(): get_tree().root.get_node("Economy").ticking = _economy_ticking
	_surface_frozen = false

## Capture the existing daylight source before Main is detached. No second clock.
func _surface_sunlight() -> Dictionary:
	var profile := {"direction":Vector3(0.5191,0.7787,-0.3523), "color":Color(1.0,0.955,0.8), "strength":1.0}
	var sun := _host.get_node_or_null("World/Lights/Sun") as DirectionalLight3D
	if sun != null:
		profile.direction = sun.global_basis.z.normalized()
		profile.color = sun.light_color
		profile.strength = clampf(sun.light_energy, 0.0, 1.0)
	# Read the active surface before detaching Main. Only optical inputs cross
	# the boundary; never share the live material or shore/depth dependencies.
	var water := _host.get_node_or_null("World/Water") as MeshInstance3D
	if water != null:
		var surface := {}
		if water.get("ocean_waves") != null: surface.ocean_waves = water.get("ocean_waves")
		if water.get("wave_scale") != null: surface.wave_scale = water.get("wave_scale")
		var material := water.material_override as ShaderMaterial
		if material != null:
			var normal_texture: Variant = material.get_shader_parameter("large_wave_normals")
			if normal_texture is Texture2D: surface.large_wave_normals = normal_texture
		profile.surface = surface
	return profile

func _air_snapshot() -> Dictionary:
	var data := {}
	for field in ["air","lamp","low_warned","crit_warned","emptied","recover","surface_depth","surface_refill_enabled","gear_level","regulator"]: data[field] = air.get(field)
	return data

func _fail_transition(text: String) -> void:
	if _closing: return
	if active and is_instance_valid(runtime):
		# 入口异步校验可能仍在等待 physics_frame；先让控制器收束到 surface，
		# 避免直接 free 后地图协程访问已脱树的 SceneTree。
		_set_runtime_transition_frozen(true)
		if runtime.has_method("abort_to_surface"): runtime.abort_to_surface()
		# 即使 begin 被拒绝，地图 ready 安排的物理校验也必须先完成。
		for _i in 3:
			await get_tree().physics_frame
			if _closing: return
		await get_tree().process_frame
		if _closing: return
		if active and is_instance_valid(runtime): _commit_return(false,false)
	for field in _air_before_entry: air.set(field,_air_before_entry[field])
	_air_before_entry.clear()
	_transition_phase("opening")
	await curtain.uncover_blank()
	if _closing: return
	_restore_curtain()
	_thaw_surface()
	if get_parent() != _host: reparent(_host,false)
	_transition_pending = false
	_return_requested = false
	switching = false
	_transition_stage = "idle"
	trace.events.append({"event":"transition_failed","message":text})
	transition_failed.emit(text)
	message.emit(text)

func _capture_surface_state(node: Node) -> void:
	# Live singleton/viewport signals must never invoke detached controls. Keep the
	# precise callable and flags, then restore once, without replaying _ready.
	if node is Node3D or node is CanvasLayer or node is CanvasItem:
		_visibility.append({"node":node,"visible":node.visible})
	if node.get_class() == "Terrain3D":
		_native_terrain.append({"node":node,"parent":node.get_parent(),"index":node.get_index()})
	if node is Node3D and node.top_level:
		_top_level_nodes.append(node)
		node.top_level = false
	var scripted_methods := {}
	if node.get_script() != null:
		for method in node.get_script().get_script_method_list(): scripted_methods[method.name] = true
	# Terrain3D wires its own C++ signals on native enter-tree; detaching and
	# re-adding it restores them natively, so hand-capturing would duplicate.
	var self_managed := node.get_class() == "Terrain3D"
	for connection in node.get_incoming_connections():
		if self_managed: continue
		# Native Control/Label/Font links reconnect automatically on tree entry.
		var method: StringName = connection.callable.get_method()
		if not scripted_methods.has(method) and not (connection.callable.is_custom() and str(method).is_empty()): continue
		# Object-less lambdas cannot be reconnected by hand; leave them alone.
		var receiver: Object = connection.callable.get_object()
		if receiver == null or not is_instance_valid(receiver): continue
		var signal_ref: Signal = connection.signal
		var emitter: Object = signal_ref.get_object()
		if emitter is Node and (emitter == _host or _host.is_ancestor_of(emitter)): continue
		if signal_ref.is_connected(connection.callable):
			_surface_connections.append({"signal":signal_ref,"callable":connection.callable,"flags":connection.flags,
				"receiver_id":receiver.get_instance_id(),"emitter_id":emitter.get_instance_id()})
			signal_ref.disconnect(connection.callable)
	for child in node.get_children(): _capture_surface_state(child)

func _request_return() -> void:
	if _transition_pending or switching:
		_return_requested = true
		return
	if not active or not is_instance_valid(runtime): return
	_apply_air_penalty()
	_invalidate_content()
	_return_requested = true
	switching = true
	if is_instance_valid(runtime):
		var materials_runtime := runtime.get_node_or_null("SeabedMaterials")
		if materials_runtime != null: materials_runtime.suspend_interaction()
	if is_instance_valid(_dive_keepsakes): _dive_keepsakes.suspend_interaction()
	if not _curtain_session:
		_commit_return.call_deferred()
	else:
		get_tree().paused = false
		_transition_pending = true
		_set_runtime_transition_frozen(true)
		_return_with_curtain.call_deferred()

## 氧气耗尽返航：电包按件数只保留不超过一半（向下取整），后获得的一半遗落。
## 正常上浮不清包；只有 emptied 且尚未结算过才执行一次。
func _apply_air_penalty() -> void:
	if _bag_penalty_done or not bool(air.emptied): return
	_bag_penalty_done = true
	var lost: Array[Dictionary] = _bag.halve()
	if lost.is_empty(): return
	var names := PackedStringArray()
	for row: Dictionary in lost:
		if bag_release_item.is_valid(): bag_release_item.call(str(row.id), int(row.count))
		names.append("%s×%d" % [Items.label(str(row.id)), int(row.count)])
	bag_changed.emit()
	message.emit("氧气耗尽 · 电包只保住一半，%s 遗落在海里" % "、".join(names))

func _return_with_curtain() -> void:
	if _closing: return
	_set_runtime_transition_frozen(true)
	_transition_started("return")
	# Freeze player input/Air/reward/save, but let the same controller finish the
	# short, collision-backed exit presentation before the curtain covers the view.
	var exit_finished := await _await_exit_presentation()
	if _closing: return
	if not exit_finished:
		trace.events.append({"event":"exit_presentation_timeout"})
	await curtain.cover_blank()
	if _closing: return
	await _await_curtain_draw()
	if _closing: return
	# The runtime remains visibly underwater until the black frame is real. Only
	# now may the controller enter surface and let dive_end restore its map view.
	if is_instance_valid(runtime):
		var controller: Node = runtime.get("dive_controller")
		if controller != null and controller.machine.current == "exit" \
				and controller.has_method("complete_exit_presentation"):
			controller.complete_exit_presentation()
	_commit_return(false)
	await get_tree().process_frame
	if _closing: return
	_transition_phase("opening")
	await curtain.uncover_blank()
	if _closing: return
	_restore_curtain()
	_thaw_surface()
	reparent(_host,false)
	_transition_pending = false
	_return_requested = false
	switching = false
	_transition_complete("return")
	exited.emit()

func _commit_return(finish := true, merge := true) -> void:
	if not active or not is_instance_valid(runtime): return
	if merge: _apply_air_penalty()
	if underwater_surface_debug != null:
		underwater_surface_debug.clear_runtime()
	if _curtain_session: _trace("commit_return")
	if merge: _merge_progress(runtime.to_dict())
	if merge and is_instance_valid(_dive_keepsakes) and keepsake_drops_commit.is_valid():
		keepsake_drops_commit.call(map_id, _dive_keepsakes.dropped_items())
	_dive_keepsakes = null
	var tree := get_tree()
	var previous := runtime
	runtime = null
	tree.current_scene = null
	tree.root.remove_child(previous)
	previous.queue_free()
	_surface_parent.add_child(_host)
	_surface_parent.move_child(_host,mini(_surface_index,_surface_parent.get_child_count()-1))
	if is_instance_valid(_surface_camera): _surface_camera.make_current()
	for state in _native_terrain:
		state.parent.add_child(state.node)
		state.parent.move_child(state.node,mini(state.index,state.parent.get_child_count()-1))
	_native_terrain.clear()
	for node in _top_level_nodes:
		if is_instance_valid(node): node.top_level = true
	_top_level_nodes.clear()
	if is_instance_valid(_previous_current) and _previous_current.is_inside_tree(): tree.current_scene = _previous_current
	else: tree.current_scene = _host
	for connection in _surface_connections:
		# A long dive can free deferred nodes; reconnect only live pairs and never
		# probe a dead callable (that is what raises "Parameter obj is null").
		if not is_instance_id_valid(int(connection.receiver_id)) or not is_instance_id_valid(int(connection.emitter_id)): continue
		var signal_ref: Signal = connection.signal
		if signal_ref.is_null(): continue
		if signal_ref.is_connected(connection.callable): continue
		signal_ref.connect(connection.callable,connection.flags)
	_surface_connections.clear()
	for state in _visibility:
		if is_instance_valid(state.node): state.node.visible = state.visible
	_visibility.clear()
	_host.remove_meta("dive_map_suspended")
	_host.resume_after_dive_map()
	if not _surface_frozen: tree.root.get_node("Economy").ticking = _economy_ticking
	if is_instance_valid(_surface_camera): _surface_camera.make_current()
	active = false
	_invalidate_content()
	if merge: catch_returned.emit(_bag.entries())
	_bag.clear()
	_bag_penalty_done = false
	bag_changed.emit()
	# 回到海面是唯一恢复换气的生命周期边界，即使是异常/兼容返回也不能把
	# 正式潜水的 surface_refill_enabled=false 留在共享 Air 上。
	air.surface_refill_enabled = true
	air.gear_level = 0
	source_id = ""
	map_id = ""
	if finish:
		switching = false
		_return_requested = false
		reparent(_host,false)
		exited.emit()

func can_surface() -> bool:
	if not is_instance_valid(runtime): return false
	var controller: Node = runtime.get("dive_controller")
	return controller == null or not controller.has_method("can_request_surface") \
		or bool(controller.call("can_request_surface"))


## 玩家上浮：浅水直接进入 exit 的可见上浮；深处不瞬移，先自动向水面游，
## 进入水面约 6 米范围后由同一控制器自动交接 exit。幕布只在 exit 真正开始时拉。
func surface() -> bool:
	if switching:
		_return_requested = true
		return true
	if not is_instance_valid(runtime): return false
	var controller: Node = runtime.get("dive_controller")
	if controller != null and controller.has_method("request_auto_surface"):
		return bool(controller.call("request_auto_surface"))
	if not bool(runtime.surface()): return false
	if _curtain_session: _request_return()
	return true

## 本次潜水是否正在自动往水面游（HUD 用它显示「上浮中」）。
func auto_surfacing() -> bool:
	if not is_instance_valid(runtime): return false
	var controller: Node = runtime.get("dive_controller")
	return controller != null and controller.has_method("auto_surfacing") \
		and bool(controller.call("auto_surfacing"))


## 夹具/工具专用：绕过玩家 5 米门禁，返回事务与正式路径相同。
func debug_surface() -> void:
	if switching:
		_return_requested = true
		return
	if not is_instance_valid(runtime): return
	runtime.surface()
	if _curtain_session: _request_return()
func abort_to_surface() -> void:
	if not is_instance_valid(runtime) or switching: return
	if runtime.has_method("abort_to_surface"): runtime.abort_to_surface()
	else: runtime.phase_machine.change("surface",{},true)
	if _curtain_session: _request_return()
func swim_to(destination: Vector3) -> bool:
	return runtime.swim_to(destination) if is_instance_valid(runtime) and not switching else false
func cancel_navigation() -> void:
	if is_instance_valid(runtime) and not switching: runtime.cancel_navigation()
func toggle_lamp() -> void:
	if is_instance_valid(runtime) and not switching: runtime.toggle_lamp()
func uses_underwater_environment() -> bool:
	return runtime.uses_underwater_environment() if is_instance_valid(runtime) else false
func debug_teleport(point: Vector3) -> void:
	if is_instance_valid(runtime): runtime.debug_teleport(point)
func debug_discover(index: int) -> void:
	if is_instance_valid(runtime) and runtime.has_method("debug_discover"): runtime.debug_discover(index)
func freeze_time(value: float) -> void:
	if is_instance_valid(runtime) and runtime.has_method("freeze_time"): runtime.freeze_time(value)
func set_facing_debug(on: bool) -> void:
	if is_instance_valid(runtime) and runtime.has_method("set_facing_debug"): runtime.set_facing_debug(on)
func chest_count() -> int:
	return runtime.chest_count() if is_instance_valid(runtime) else 0
func opened_chests() -> int:
	return runtime.opened_chests() if is_instance_valid(runtime) else 0
func discovered_count() -> int:
	return runtime.discovered_count() if is_instance_valid(runtime) else 0
func region_nodes() -> Array:
	return runtime.region_nodes() if is_instance_valid(runtime) and runtime.has_method("region_nodes") else []
func region_node(id: String) -> Node3D:
	return runtime.region_node(id) if is_instance_valid(runtime) and runtime.has_method("region_node") else null
func search_state() -> Dictionary:
	return runtime.search_state() if is_instance_valid(runtime) and runtime.has_method("search_state") else {}

func _merge_progress(data: Dictionary) -> void:
	for key in ["found","opened"]:
		for id in data.get(key,[]):
			if not _progress[key].has(int(id)): _progress[key].append(int(id))
		_progress[key].sort()

func _clock_snapshot() -> Dictionary:
	if is_instance_valid(_host):
		var clock: Variant = _host.get("world_clock")
		if clock != null and clock.has_method("to_dict"):
			return clock.to_dict()
	return {"day": 1, "seconds": Schedule.MORNING_SECONDS}

static func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _is_integer(value: Variant, low: int, high: int) -> bool:
	return _is_number(value) and float(value) == floor(float(value)) and int(value) >= low and int(value) <= high

static func _resource_epoch_from_clock(snapshot: Dictionary) -> int:
	var day_value: Variant = snapshot.get("day", 1)
	var seconds_value: Variant = snapshot.get("seconds", Schedule.MORNING_SECONDS)
	if not _is_integer(day_value, 1, 2147483647) or not _is_number(seconds_value): return 0
	var day := int(day_value)
	var seconds := clampf(float(seconds_value), 0.0, 86399.999999)
	return day if seconds >= Schedule.MORNING_SECONDS else day - 1

static func _clock_day(snapshot: Dictionary) -> int:
	var value: Variant = snapshot.get("day", 1)
	return int(value) if _is_integer(value, 1, 2147483647) else 1

func current_resource_epoch() -> int:
	return _resource_epoch_from_clock(_clock_snapshot())

func _empty_expedition(epoch := 0) -> Dictionary:
	return {"version": EXPEDITION_VERSION, "resource_epoch": maxi(epoch, 0),
		"consumed": [], "daily_yield": {}, "photos": [], "materials": {}}

func _sync_expedition_epoch() -> void:
	var epoch := current_resource_epoch()
	var saved_value: Variant = _expedition.get("resource_epoch", 0)
	if not _is_integer(saved_value, 0, 2147483647): return
	var saved := int(saved_value)
	if epoch > saved:
		_expedition.resource_epoch = epoch
		_expedition.consumed = []
		_expedition.daily_yield = {}
		_expedition.materials = {}
	elif epoch < saved:
		# A clock cannot legally move backwards through the live owner. Keep the
		# persisted watermark until the save validator rejects a future snapshot.
		return

func _invalidate_content() -> void:
	_content_busy = false
	_content_settling = false
	_content_token = ""
	_content_target_id = ""
	_content_action = ""
	_content_epoch = 0
	_content_generation = 0
	_content_reward = {}

func content_state() -> Dictionary:
	return {"busy": _content_busy, "settling": _content_settling, "token": _content_token,
		"target_id": _content_target_id, "action": _content_action,
		"resource_epoch": int(_expedition.get("resource_epoch", 0)),
		"daily_yield": _expedition.get("daily_yield", {}).duplicate(true),
		"remaining": _remaining_daily_caps()}

func _remaining_daily_caps() -> Dictionary:
	var out := {}
	var yielded: Dictionary = _expedition.get("daily_yield", {})
	for id in DAILY_CAPS:
		var current: Variant = yielded.get(id, 0)
		var amount := int(current) if _is_integer(current, 0, 2147483647) else 0
		out[id] = maxi(0, int(DAILY_CAPS[id]) - amount)
	return out

static func _valid_content_id(value: String, maximum: int) -> bool:
	return not value.is_empty() and value.length() <= maximum and not value.contains(":") \
		and not value.contains("\\") and not value.contains("/") and not value.contains("..") \
		and not value.contains("\n") and not value.contains("\r")

## Reserve one transient activity token. This is only a protocol boundary;
## rewards are not committed here, so starting/cancelling cannot consume content.
func configure_content_target(target_id: String, action: String, owner_map_id: String, reward: Dictionary = {}) -> bool:
	if not _valid_content_id(target_id, 128) or not _valid_content_id(action, 64) \
			or not _valid_content_id(owner_map_id, 128): return false
	var normalized := {}
	for id in reward:
		if not id is String or not DAILY_CAPS.has(id) or not _is_integer(reward[id], 1, 1000000): return false
		normalized[id] = int(reward[id])
	_content_targets[target_id] = {"action":action,"map_id":owner_map_id,"reward":normalized}
	return true

func content_target_known(target_id: String) -> bool:
	return _content_targets.has(target_id)

func begin_content(target_id: String, action := "") -> Dictionary:
	if _closing or not active or switching or _content_busy or _content_settling or not _content_targets.has(target_id) \
			or not _valid_content_id(target_id, 128) or (not action.is_empty() and not _valid_content_id(action, 64)):
		return {"ok": false, "reason": "潜水内容当前不可用"}
	var target: Dictionary = _content_targets[target_id]
	if (not action.is_empty() and action != str(target.action)) or str(target.map_id) != map_id:
		return {"ok": false, "reason": "目标不属于当前海域或动作不匹配"}
	if not is_instance_valid(runtime): return {"ok": false, "reason": "潜水地图不可用"}
	var controller: Node = runtime.get("dive_controller")
	if controller == null or controller.machine.current != "swim" or controller.transition_frozen:
		return {"ok": false, "reason": "请在稳定游泳阶段操作"}
	_sync_expedition_epoch()
	_content_serial += 1
	_content_token = "%d.%d" % [_session_generation, _content_serial]
	_content_target_id = target_id
	_content_action = str(target.action)
	_content_epoch = current_resource_epoch()
	_content_generation = _session_generation
	_content_reward = target.reward.duplicate(true)
	_content_busy = true
	return {"ok": true, "token": _content_token, "target_id": target_id,
		"action": _content_action, "resource_epoch": int(_expedition.resource_epoch),
		"generation": _session_generation}

func content_token_valid(token: String, target_id := "", action := "") -> bool:
	if not _content_busy or _content_settling or token.is_empty() or token != _content_token: return false
	if not target_id.is_empty() and target_id != _content_target_id: return false
	if not action.is_empty() and action != _content_action: return false
	if _content_generation != _session_generation or _content_epoch != current_resource_epoch(): return false
	if not active or switching or not is_instance_valid(runtime): return false
	var controller: Node = runtime.get("dive_controller")
	return controller != null and controller.machine.current == "swim" and not controller.transition_frozen

func cancel_content(token: String) -> bool:
	if not content_token_valid(token): return false
	_invalidate_content()
	return true

func complete_content(token: String, reward: Dictionary, action := "") -> Dictionary:
	return _commit_content(token, reward, action, [])


func _commit_content(token: String, reward: Dictionary, action: String, extra_targets: Array) -> Dictionary:
	if not content_token_valid(token, "", action):
		return {"ok":false,"reason":"潜水内容已失效"}
	if _expedition.consumed.has(_content_target_id):
		_invalidate_content()
		return {"ok":false,"reason":"目标已经耗尽"}
	if reward.is_empty(): return {"ok":false,"reason":"奖励为空"}
	if _content_reward.is_empty(): return {"ok":false,"reason":"目标奖励未配置"}
	var normalized := {}
	for expected_id in _content_reward:
		if not reward.has(expected_id) or int(reward[expected_id]) != int(_content_reward[expected_id]):
			return {"ok":false,"reason":"奖励与目标配置不一致"}
	if reward.size() != _content_reward.size(): return {"ok":false,"reason":"奖励与目标配置不一致"}
	var additions := {}
	for id in reward:
		if not id is String or not DAILY_CAPS.has(id):
			return {"ok":false,"reason":"奖励物品不在潜水配额内"}
		var amount: Variant = reward[id]
		if not _is_integer(amount, 1, 1000000):
			return {"ok":false,"reason":"奖励数量无效"}
		var old_yield: Variant = _expedition.daily_yield.get(id, 0)
		if not _is_integer(old_yield, 0, int(DAILY_CAPS[id])):
			return {"ok":false,"reason":"当前日配额损坏"}
		if int(old_yield) + int(amount) > int(DAILY_CAPS[id]):
			return {"ok":false,"reason":"今日该资源已达配额"}
		normalized[id] = int(amount)
		additions[id] = int(old_yield) + int(amount)
	if reward_prepare.is_valid() and reward_commit.is_valid() and reward_rollback.is_valid():
		var reservation: Variant = reward_prepare.call(normalized)
		if not reservation is Dictionary or not reservation.get("ok", false):
			return {"ok":false,"reason":str(reservation.get("reason", "背包装不下整份奖励")) if reservation is Dictionary else "背包装不下整份奖励"}
		var previous := _expedition.duplicate(true)
		_content_settling = true
		_expedition.consumed.append(_content_target_id)
		_expedition.consumed.append_array(extra_targets)
		for id in additions: _expedition.daily_yield[id] = additions[id]
		var committed: bool = bool(reward_commit.call(reservation))
		if not committed:
			_expedition = previous
			_content_settling = false
			reward_rollback.call(reservation)
			return {"ok":false,"reason":"奖励提交失败，目标未耗尽"}
	else:
		# The old isolated-map contract remains available for chests. New content
		# must not silently downgrade to per-item writes.
		return {"ok":false,"reason":"潜水内容未装配原子奖励事务"}
	var target_id := _content_target_id
	_invalidate_content()
	return {"ok":true,"target_id":target_id,"reward":normalized.duplicate(true),
		"daily_yield":_expedition.daily_yield.duplicate(true)}

func reef_taken(key: String) -> bool:
	_sync_expedition_epoch()
	return _expedition.consumed.has(key)


## Map each actual animal to one item. Validate every key and slot before one commit.
func settle_reef(finds: Dictionary) -> Dictionary:
	if finds.is_empty() or map_id != "dive_home_seabed":
		return {"ok": false, "reason": "未知的水下发现"}
	var keys := finds.keys()
	var key := str(keys.pop_front())
	var action := "echo" if key == "reef_echo" else "capture"
	var reward := {}
	var preview := DiveBag.new()
	for row in _bag.entries(): preview.add(row.id, row.count)
	for site in finds:
		if not str(site).begins_with("reef_") or reef_taken(site):
			return {"ok": false, "reason": "今日已收取"}
		var id := str(finds[site])
		if not preview.add(id, 1):
			return {"ok": false, "reason": "电包空间不足，腾出空格后可重试"}
		reward[id] = int(reward.get(id, 0)) + 1
	if not configure_content_target(key, action, map_id, reward):
		return {"ok": false, "reason": "无法辨认这份发现"}
	var start := begin_content(key, action)
	if not start.ok: return start
	var result := _commit_content(start.token, reward, action, keys)
	if result.ok:
		for id in reward: _bag.add(id, reward[id])
		bag_changed.emit()
	else:
		cancel_content(start.token)
	return result


## 海底定点采集：产出既有海上物品，整份原子入包；每个节点每天一次。
func collect_material(owner_map: String, key: String, item_id: String, amount: int) -> Dictionary:
	if owner_map != map_id or not active or switching or _closing or not is_instance_valid(runtime):
		return {"ok": false, "reason": "当前海域无法采集"}
	if key == "soil_roof" or item_id == "nutrient_mud":
		if owner_map != "dive_home_seabed" or key != "soil_roof" or item_id != "nutrient_mud" or amount != 1:
			return {"ok": false, "reason": "这处采集点无效"}
	elif owner_map != "dive_home_seabed" or not _is_integer(amount, 1, 8) \
			or not _valid_content_id(key, 64) or not is_instance_valid(_seabed_materials) \
			or not _seabed_materials.matches_site(key, item_id, amount):
		return {"ok": false, "reason": "这处采集点无效"}
	if material_taken(owner_map, key): return {"ok": false, "reason": "今天已经采过这里了"}
	if not _bag.can_add(item_id, amount):
		return {"ok": false, "reason": "潜水电包已满（%d 格），先丢弃或上浮" % DiveBag.CAPACITY}
	if not (reward_prepare.is_valid() and reward_commit.is_valid() and reward_rollback.is_valid()):
		return {"ok": false, "reason": "采集未装配背包事务"}
	var reward := {item_id: int(amount)}
	var reservation: Variant = reward_prepare.call(reward)
	if not reservation is Dictionary or not reservation.get("ok", false):
		return {"ok": false, "reason": str(reservation.get("reason", "背包装不下")) if reservation is Dictionary else "背包装不下"}
	if not bool(reward_commit.call(reservation)):
		reward_rollback.call(reservation)
		return {"ok": false, "reason": "背包装不下，物品留在原处"}
	_bag.add(item_id, amount)
	bag_changed.emit()
	var rows: Variant = _expedition.get("materials", {})
	if not rows is Dictionary: rows = {}
	rows[key] = _clock_day(_clock_snapshot())
	_expedition.materials = rows
	return {"ok": true, "reward": reward}

static func _valid_image_ref(value: String) -> bool:
	return value.length() <= 256 and not value.is_empty() and not value.begins_with("/") \
		and not value.begins_with("\\") and not value.contains("\\") and not value.contains("..") \
		and not value.contains(":") and not value.contains("\n") and not value.contains("\r")

static func _photo_best(best: Dictionary) -> Dictionary:
	var allowed := {"score": [0.0, 100.0], "subject_id": null, "target_id": null,
		"distance_m": [0.0, 1000.0], "visibility": [0.0, 1.0], "framing": [0.0, 1.0],
		"light": [0.0, 1.0], "heading": [-360.0, 360.0], "pitch": [-90.0, 90.0]}
	if not best.has("score") or not _is_number(best.score): return {}
	var result := {}
	for key in best:
		if not allowed.has(str(key)): return {}
		var value: Variant = best[key]
		if key in ["subject_id", "target_id"]:
			if not value is String or not _valid_content_id(value, 128): return {}
		else:
			var bounds: Array = allowed[key]
			if not _is_number(value) or float(value) < bounds[0] or float(value) > bounds[1]: return {}
		result[str(key)] = value
	if not result.has("score"): return {}
	return result

func record_photo(token: String, photo_id: String, best: Dictionary, image_ref := "") -> Dictionary:
	if not content_token_valid(token, "", "photo"):
		return {"ok": false, "reason": "照片操作已失效"}
	if not _valid_content_id(photo_id, 128): return {"ok": false, "reason": "照片记录无效"}
	if not image_ref.is_empty() and not _valid_image_ref(image_ref):
		return {"ok": false, "reason": "图片引用非法"}
	var normalized := _photo_best(best)
	if normalized.is_empty(): return {"ok": false, "reason": "构图数据无效"}
	var score := float(normalized.score)
	var photos: Array = _expedition.get("photos", [])
	var found := -1
	var old_score := -1.0
	for i in photos.size():
		var old: Variant = photos[i]
		if old is Dictionary and str(old.get("photo_id", "")) == photo_id:
			found = i
			old_score = float(old.get("best_score", -1.0))
			break
	var day := _clock_day(_clock_snapshot())
	if found >= 0 and score <= old_score:
		_invalidate_content()
		return {"ok": true, "photo_id": photo_id, "improved": false}
	var row := {"photo_id": photo_id, "first_day": day, "best_score": score,
		"best": normalized}
	if found >= 0:
		row.first_day = int(photos[found].get("first_day", day))
		if image_ref.is_empty() and photos[found].has("image_ref"): row.image_ref = photos[found].image_ref
		photos[found] = row
	else:
		if photos.size() >= MAX_PHOTOS: return {"ok": false, "reason": "照片档案已满"}
		if not image_ref.is_empty(): row.image_ref = image_ref
		photos.append(row)
	_invalidate_content()
	return {"ok": true, "photo_id": photo_id, "improved": true}

func validate_snapshot(data: Dictionary, clock_data: Dictionary = {}) -> String:
	if not data.has("expedition"): return ""
	var expedition: Variant = data.expedition
	if not expedition is Dictionary: return "dive.expedition 必须为对象"
	for key in ["version", "resource_epoch", "consumed", "daily_yield", "photos"]:
		if not expedition.has(key): return "dive.expedition.%s 缺失" % key
	if not _is_integer(expedition.version, EXPEDITION_VERSION, EXPEDITION_VERSION): return "dive.expedition.version 不受支持"
	if not _is_integer(expedition.resource_epoch, 0, 2147483647): return "dive.expedition.resource_epoch 非法"
	var has_candidate_clock := not clock_data.is_empty()
	var candidate_epoch := _resource_epoch_from_clock(clock_data) if has_candidate_clock else 0
	if has_candidate_clock and int(expedition.resource_epoch) > candidate_epoch:
		return "dive.expedition.resource_epoch 领先候选时钟"
	if not expedition.consumed is Array or expedition.consumed.size() > MAX_CONSUMED_IDS:
		return "dive.expedition.consumed 类型或长度非法"
	if not expedition.daily_yield is Dictionary or not expedition.photos is Array or expedition.photos.size() > MAX_PHOTOS:
		return "dive.expedition 字段类型或长度非法"
	var ids := {}
	for raw in expedition.consumed:
		if not raw is String or not _valid_content_id(raw, 128) or ids.has(raw): return "dive.expedition.consumed 重复或非法"
		ids[raw] = true
	for id in expedition.daily_yield:
		if not id is String or not DAILY_CAPS.has(id): return "dive.expedition.daily_yield 未知物品"
		var amount: Variant = expedition.daily_yield[id]
		if not _is_integer(amount, 0, int(DAILY_CAPS[id])): return "dive.expedition.daily_yield 数量非法"
	if expedition.has("materials"):
		var materials: Variant = expedition.materials
		if not materials is Dictionary or materials.size() > MAX_DAILY_NODES:
			return "dive.expedition.materials 类型或长度非法"
		for key in materials:
			if not key is String or not _valid_content_id(key, 64): return "dive.expedition.materials 节点名非法"
			if not _is_integer(materials[key], 1, 2147483647): return "dive.expedition.materials 日期非法"
	var photo_ids := {}
	var candidate_day := _clock_day(clock_data) if has_candidate_clock else 2147483647
	for photo in expedition.photos:
		if not photo is Dictionary: return "dive.expedition.photos 条目非法"
		for key in ["photo_id", "first_day", "best_score", "best"]:
			if not photo.has(key): return "dive.expedition.photos.%s 缺失" % key
		if not photo.photo_id is String or not _valid_content_id(photo.photo_id, 128) or photo_ids.has(photo.photo_id):
			return "dive.expedition.photos 重复或非法ID"
		photo_ids[photo.photo_id] = true
		if not _is_integer(photo.first_day, 1, 2147483647) or int(photo.first_day) > candidate_day:
			return "dive.expedition.photos 日期非法"
		if not _is_number(photo.best_score) or float(photo.best_score) < 0.0 or float(photo.best_score) > 100.0:
			return "dive.expedition.photos 分数非法"
		if not photo.best is Dictionary or _photo_best(photo.best).is_empty(): return "dive.expedition.photos 构图非法"
		if absf(float(photo.best_score) - float(photo.best.score)) > 0.000001: return "dive.expedition.photos 分数不一致"
		if photo.has("image_ref") and (not photo.image_ref is String or not _valid_image_ref(photo.image_ref)):
			return "dive.expedition.photos 图片引用非法"
	return ""

func to_dict() -> Dictionary:
	# Snapshot capture is pure. Morning rollover is driven by the live process
	# boundary, never as a side effect of save capture/validation.
	if is_instance_valid(runtime): _merge_progress(runtime.to_dict())
	var result := _progress.duplicate(true)
	result.expedition = _expedition.duplicate(true)
	return result

func from_dict(data: Dictionary) -> bool:
	var probe := {"found": data.get("found", []), "opened": data.get("opened", [])}
	if data.has("expedition"): probe.expedition = data.expedition
	var error := validate_snapshot(probe)
	if error != "": return false
	_progress = {"found":[],"opened":[]}
	_merge_progress(data)
	_expedition = data.get("expedition", _empty_expedition(current_resource_epoch())).duplicate(true)
	if not data.has("expedition"): _expedition = _empty_expedition(current_resource_epoch())
	if not _expedition.get("materials") is Dictionary: _expedition.materials = {}
	_invalidate_content()
	if is_instance_valid(runtime): runtime.from_dict(_progress)
	return true

func underwater_surface_debug_is_open() -> bool:
	return underwater_surface_debug != null and underwater_surface_debug.is_open()

func _runtime_tree_exited() -> void:
	# Unexpected scene replacement must not leave a detached live Main or owner.
	if active and is_instance_valid(runtime) and not _closing: dispose()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: _release_suspended_host()

func _release_suspended_host() -> void:
	for state in _native_terrain:
		if is_instance_valid(state.node) and not state.node.is_inside_tree(): state.node.free()
	_native_terrain.clear()
	var host := _host
	_host = null
	# 正常 Main 退树时 Session 仍是它的子节点，不能在 PREDELETE 中递归 free 宿主。
	if is_instance_valid(host) and not host.is_inside_tree() and bool(host.get_meta("dive_map_suspended",false)):
		host.remove_meta("dive_map_suspended")
		if host.actor_controller != null:
			host.actor_controller.ports.clear()
		host.save_registry.clear()
		host.navigation.shape_query = Callable()
		if host.npc_service != null: host.npc_service.dispose()
		host.free()

func dispose() -> void:
	if _closing: return
	_closing = true
	_invalidate_content()
	var was_active := active
	var detached_session := get_parent() != _host
	active = false
	switching = true
	if is_instance_valid(runtime) and runtime.is_inside_tree(): runtime.queue_free()
	runtime = null
	_dive_keepsakes = null
	_seabed_materials = null
	_bag.clear()
	_restore_curtain()
	_thaw_surface()
	if is_inside_tree() and is_instance_valid(curtain) and curtain.get_parent() == get_tree().root:
		curtain.focus_query = Callable()
		curtain.queue_free()
	curtain = null
	if was_active and is_inside_tree():
		get_tree().paused = false
		get_tree().root.get_node("Economy").ticking = _economy_ticking
	_release_suspended_host()
	_surface_connections.clear()
	_visibility.clear()
	_top_level_nodes.clear()
	source_query = Callable()
	give_resource = Callable()
	give_rewards = Callable()
	if detached_session and is_inside_tree(): queue_free()
