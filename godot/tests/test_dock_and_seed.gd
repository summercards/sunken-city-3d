extends SceneTree
## 手动靠泊与双向上下船、种植二级选种、分区天气与旧固定天气。
##
## 运行：python scripts/run_verification.py dock-seed
var main: Node
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _init() -> void: call_deferred("run")

## 船壳与泊位 Area3D 的重叠表在物理帧更新。
func place_boat(park: Marker3D, offset := Vector3.ZERO) -> void:
	main.boat.place_at(park.global_position + offset, park.global_rotation.y)
	for frame in 4: await physics_frame

func run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on = false
	main.set_process(false)
	main.set_physics_process(false)
	main._title_active = false
	main._surface_has_focus = true
	var state: Node = root.get_node("GameState")
	state.enter_zone("zone1")
	state.landing_id = "main"

	# ---- 1. 船上点当前泊位标记 → 上岸 ------------------------------------
	main.actor_controller.restore_pose({"mode": state.Mode.ON_BOAT})
	var park := main._current_landing().get_node("BoatPark") as Marker3D
	var hit := {"zone": "zone1", "landing": "main"}
	await place_boat(park)
	main._select_landing(hit)
	check(main.actor_controller.state_id() == "ashore_idle", "船上点标记直接上岸")
	check(main.player.get_parent() == main, "上岸后角色挂在世界而不是船")
	check(main.player.global_position.distance_to(main._current_landing().stand_position()) < 0.05,
		"上岸落在泊位站立点")

	# ---- 2. 岸上点同一标记 → 上船 ----------------------------------------
	check(main._boat_key_action() == "", "交接冷却防止立即反向上船")
	main._update_keyboard_move(main.BOAT_KEY_COOLDOWN)
	main._select_landing(hit)
	check(main.actor_controller.state_id() == "boat_idle", "岸上点标记回到船上")
	check(main.player.get_parent() == main.boat, "上船后角色挂在船下")

	# ---- 3. 远处点击不自动开船，随后手动靠妥仍需确认 ------------------------
	main._update_keyboard_move(main.BOAT_KEY_COOLDOWN)
	await place_boat(park, Vector3(0, 0, 20.0))
	main._select_landing(hit)
	check(main.actor_controller.state_id() == "boat_idle" and not main.boat.starts_sailing(),
		"点远处标记不自动开船或上岸")
	await place_boat(park)
	check(main.actor_controller.state_id() == "boat_idle" and main._boat_key_action() == "leave",
		"手动靠妥后等待玩家确认上岸")

	# ---- 4. 取消后保持船上状态，再次点击才上岸 ----------------------------
	main._cancel_action()
	main.actor_controller.tick(1.0 / 60.0)
	check(main.actor_controller.state_id() == "boat_idle", "取消后不再擅自送人下船")
	main._select_landing(hit)
	check(main.actor_controller.state_id() == "ashore_idle", "重新点击靠妥的泊位可上岸")

	# ---- 5. 只有一种种子也弹二级，且带数量 --------------------------------
	var economy: Node = root.get_node("Economy")
	var cell: Node3D = main.farm_field.find("home_plot")
	var at := cell.global_position + Vector3(0, 0, 0.8)
	main.actor_controller.restore_pose({"mode": state.Mode.ASHORE, "player": [at.x, at.y, at.z]})
	for frame in 3: await physics_frame
	economy.inventory.clear()
	economy.give({"lettuce_seed": 3})
	main._open_spot_bubbles(cell, root.get_visible_rect().get_center())
	var actions = main.hud.world_actions
	check(actions.entries.size() == 3, "地格一级仍是种植/浇水/收获三颗")
	check(not actions.entries.is_empty() and str(actions.entries[0].id) == "plant", "第一颗是种植")
	check(actions.hint_label != null and actions.hint_label.text.contains(str(cell.plot_name))
		and actions.hint_label.text.contains(economy.farm.status_text(str(cell.plot_id))), "一级标题保留正确菜箱名与当前状态")
	actions.activate(0)
	check(actions.entries.size() == 1, "单一种子也弹二级")
	check(not actions.entries.is_empty() and str(actions.entries[0].id) == "seed:lettuce", "二级列出可种种子")
	check(not actions.entries.is_empty() and str(actions.entries[0].get("caption", "")) == "生菜 ×3", "二级标出名称与数量")
	check(actions.hint_label != null and actions.hint_label.text.contains("选择种子")
		and actions.hint_label.text.contains(str(cell.plot_name))
		and actions.hint_label.text.contains("生菜"), "二级保留选择种子标题、正确菜箱名与当前种子名")
	actions.close(true)

	# ---- 6. 正式海况随周期更替。旧 fixed 配置仍可独立回放。
	var live = main.weather_service
	check(not live.fixed and live.region == "home_seabed", "新局家园采用分区天气")
	var old_seed: int = live.seed_value
	live.tick(live.duration)
	check(live.seed_value != old_seed, "正式海域按周期推进天气")
	var weather = preload("res://src/weather/weather_service.gd").new()
	weather.configure({"mode":"fixed", "fixed_kind":"clear"})
	check(weather.fixed, "天气配置为固定模式")
	check(weather.kind == "clear", "固定天气是晴")
	weather.tick(600.0)
	check(weather.kind == "clear", "固定天气不会自己变")
	check(weather.query().rain == 0.0, "晴天不出雨线")
	# 旧档（无 version）里的雨不沿用；新档（version 2）显式设定的雨保留。
	weather.from_dict({"kind": "rain", "remaining": 12.0, "seed": 9, "duration": 240})
	check(weather.kind == "clear", "旧档的随机雨被固定天气覆盖")
	weather.set_weather("rain")
	weather.from_dict(weather.to_dict())
	check(weather.kind == "rain", "显式设定的天气能被存档恢复")
	weather.set_weather("clear")

	print("[dock-seed] %d checks, %d failures" % [checks, failures])
	main.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
