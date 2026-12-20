extends SceneTree
var checks:=0
var failures:=0
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)
func _init() -> void: call_deferred("run")
func run() -> void:
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await process_frame
	await process_frame
	main.set_process(false)
	main._autosave_on=false
	# 启动默认停在标题画面，而 `_process` 在 `_title_active` 时直接 return ——
	# 本测试要手动驱动 `_process` 验证天气与昼夜光照，所以必须先真正进入游戏。
	# 标题自身的接线由 `title-screen` 专项负责，这里只是把它走完。
	if main._title_active:
		main._enter_game()
		for i in 180:
			if not main._title_active: break
			await process_frame
	check(not main._title_active,"integration runs in world, not on the title screen")
	var economy=root.get_node("Economy")
	economy.set_process(false)
	check(economy.coins==98765,"default startup restores prior process")
	check(main.world_clock.day==17 and main.weather_service.kind=="rain","clock and weather persisted")
	var storage=preload("res://src/save/save_game.gd")
	var good: Dictionary=storage.encode(main)
	var invalid: Dictionary=good.duplicate(true)
	invalid.economy.erase("ship_level")
	check(not storage.restore(main,invalid).ok and economy.coins==98765,"truncated v2 cannot reset missing module")
	invalid=good.duplicate(true);invalid.economy.farm={}
	check(not storage.restore(main,invalid).ok and economy.coins==98765,"truncated farm cannot clear crops")
	var malformed: Array=[]
	var malformed_labels: Array=[]
	for key in ["pickups","dive"]:
		var record: Dictionary=good.duplicate(true)
		record[key]={}
		malformed.append(record);malformed_labels.append("empty "+key)
	var record: Dictionary=good.duplicate(true)
	record.version=99
	malformed.append(record);malformed_labels.append("future snapshot bypassing decode")
	record=good.duplicate(true)
	record.economy.farm.plots["home_plot"]={"crop":"lettuce"}
	malformed.append(record);malformed_labels.append("truncated crop row")
	record=good.duplicate(true)
	record.economy.orders.slots=[{"order":"missing-id","left":0.0}]
	malformed.append(record);malformed_labels.append("truncated order")
	record=good.duplicate(true)
	record.economy.orders.slots=[{"refill":1.0,"order":"mixed"}]
	malformed.append(record);malformed_labels.append("mixed order states")
	record=good.duplicate(true)
	record.pickups.crates.append(record.pickups.crates[0].duplicate(true))
	malformed.append(record);malformed_labels.append("duplicate pickup ID")
	record=good.duplicate(true)
	record.pickups.rng="9999999999999999999999999999999999999"
	malformed.append(record);malformed_labels.append("overflow random stream")
	for index in malformed.size():
		check(not storage.restore(main,malformed[index]).ok and economy.coins==98765 and main.props.to_dict()==good.pickups,"reject without mutation: "+malformed_labels[index])
	invalid=good.duplicate(true)
	invalid.economy.inventory.counts.coins=-1
	check(not storage.restore(main,invalid).ok and economy.coins==98765,"bad snapshot cannot mutate any state")
	# Far open sea is legal. Use an actual building obstruction for rejection.
	var obstacle: Dictionary=main._water_shapes()[0]
	invalid=good.duplicate(true);invalid.game.boat=[obstacle.x,1,obstacle.z,0]
	check(not storage.restore(main,invalid).ok and economy.coins==98765,"unsafe world position rejected before economy apply")
	var path: String="user://backup_test.json"
	check(storage.write(path,main).ok,"first generation write")
	economy.coins=12345
	check(storage.write(path,main).ok,"second generation write")
	var f=FileAccess.open(path,FileAccess.WRITE);f.store_string("{broken");f.close()
	var recovered: Dictionary=storage.read(path)
	check(recovered.get("recovered",false) and recovered.snapshot.economy.inventory.counts.coins==98765,"corrupt primary recovers previous valid generation")
	f=FileAccess.open(path,FileAccess.WRITE);f.store_string('{"version":999}');f.close()
	check(storage.read(path).get("future",false) and not storage.write(path,main).ok,"future primary does not fallback or overwrite")
	var backup_only: String="user://future_backup_only.json"
	f=FileAccess.open(backup_only+".bak",FileAccess.WRITE);f.store_string('{"version":999}');f.close()
	check(storage.read(backup_only).get("future",false) and not storage.write(backup_only,main).ok and not FileAccess.file_exists(backup_only),"future backup protected when primary missing")
	check(storage.restore(main,good).ok,"validated restoration")
	var observed_days: Array=[]
	var observe: Callable=func():observed_days.append(main.world_clock.day)
	economy.resources_changed.connect(observe)
	economy.coins=7
	main.world_clock.day=1
	observed_days.clear()
	main.world_clock.set_block_signals(true)
	check(storage.restore(main,good).ok and not observed_days.is_empty() and observed_days.all(func(day):return day==17),"restore publishes economy only after every feature is complete")
	check(main.world_clock.is_blocking_signals(),"restore preserves pre-existing signal block")
	main.world_clock.set_block_signals(false)
	economy.resources_changed.disconnect(observe)
	var cargo: Dictionary=main.props.crates[0]
	main.props.collect_crate(cargo)
	var cargo_state: Dictionary=main.props.to_dict()
	var rewards: Dictionary=economy.inventory.to_dict()
	check(main.props.collect_crate(cargo).is_empty() and economy.inventory.to_dict()==rewards,"stale pickup cannot reward twice")
	main.props.from_dict(cargo_state)
	check(main.props.to_dict()==cargo_state,"pickup entities and pending relative timers round trip")
	check(storage.restore(main,good).ok,"pickup restore resets previous timers")
	main.actor_controller.cancel()
	check(main.actor_controller.state_id()=="boat_idle","cancel stable on boat")
	# Startup presenters and saved lighting are deferred; let the real startup finish.
	await process_frame
	await process_frame
	var session = main.dive
	check(session.runtime==null,"海面不常驻潜水地图")
	var entered: bool=session.enter_map("zone1")
	check(entered,"进入 zone1 潜水地图")
	if not entered:
		main.queue_free()
		await process_frame
		quit(1)
		return
	var uw = session.runtime
	check(current_scene==uw and uw.get_parent()==root and not main.is_inside_tree(),"真实切换至独立潜水地图")
	check(main.dive==session,"潜水期间会话实例稳定")
	check(uw.phase=="enter","dive enter state")
	uw.phase_machine.tick(uw.ENTER_TIME)
	check(uw.phase=="swim","enter to swim")
	uw.surface()
	check(uw.phase=="exit","surface enters exit")
	uw.phase_machine.tick(uw.ENTER_TIME)
	check(uw.phase=="surface" and not uw.active,"exit restores surface")
	await process_frame
	await process_frame
	check(main.is_inside_tree() and current_scene==main,"返回原海面实例")
	check(root.get_camera_3d()==main.cam,"上浮后相机交还海面")
	check(main.dive==session and not session.active and session.runtime==null,"稳定会话已回收潜水 runtime")
	check(not is_instance_valid(uw),"旧潜水 runtime 已销毁")
	main._debug_teleport("zone1")
	main.interactor.set_process(false)
	var plot: Node3D=main.farm_field.find("home_plot")
	var stand: Vector3 = plot.global_position + Vector3(0, 0, 0.9)
	main.actor_controller.restore_pose({"mode": 0, "player": [stand.x, stand.y, stand.z]})
	# Main's process loop is disabled in this replay, so refresh the shore context.
	main.interactor.set_interaction_context("shore")
	await physics_frame
	economy.farm.states["home_plot"]=economy.farm._empty_state()
	economy.farm.select_crop("lettuce")
	var seeds: int=economy.count("lettuce_seed")
	main.interactor.active=true
	check(main.actor_controller.interact_here(plot),"nearby interaction command accepted")
	check(main.actor_controller.state_id()=="interacting","interaction starts in place")
	main.hud.set_external_modal(true)
	main.actor_controller.tick(0.0)
	check(not main.interactor.auto_hold,"modal blocks automatic hold")
	main.hud.set_external_modal(false)
	main.actor_controller.tick(0.0)
	check(main.interactor.auto_hold,"unblocked target begins hold")
	main.interactor.active=true
	# 触发式交互：一次按下只发起动作，动作本身由探测器按 hold_time 推进。
	main.interactor.update(5.0,true)
	main.interactor.update(5.0,true)
	check(economy.count("lettuce_seed")==seeds and main.actor_controller.state_id()=="ashore_idle" and main.hud.world_actions.active,"interaction opens action bubbles without planting")
	main.hud.world_actions.close(true)
	main._queue_plot_action(plot,"plant","lettuce")
	for i in 1200:
		main.actor_controller.tick(1.0/60.0)
		main.interactor.active=not main.actor_controller.walking()
		main.interactor.update(1.0/60.0,main.interactor.auto_hold)
		if i>5 and main.actor_controller.interaction_target==null: break
	check(economy.farm.crop_of("home_plot")=="lettuce" and economy.count("lettuce_seed")==seeds-1,"selected seed plants exactly once")
	main.actor_controller.tick(1.0)
	check(not main.interactor.auto_hold,"completion releases automatic input")
	var invoked: Array=[]
	main.actor_controller.interact_here(plot, func() -> Dictionary:
		invoked.append(true)
		return {})
	main.actor_controller.cancel()
	main.actor_controller.tick(1.0 / 60.0)
	check(invoked.is_empty() and main.actor_controller.interaction_target==null,"cancel clears the selected action")
	check(storage.restore(main,good).ok,"restore clears active control state")
	main.weather_service.set_weather("rain")
	# 用 21:00 而不是 00:00：午夜会触发 `sleep_cycle` 的自动就寝，`_process` 在
	# `sleep_cycle.busy` 时提前 return，天气与光照都不会更新 —— 那测的是就寝流程，
	# 不是本段要验的「查询驱动表现」。21:00 是预设表里太阳已经归零的夜晚关键帧。
	main.world_clock.seconds=75600.0
	main._process(0.0)
	check(main.weather_view.rain==1.0 and main.weather_view.daylight==0.0,"weather presentation consumes queries")
	# 同一份时钟查询必须同时驱动真实光照：夜晚 sun=0、09:00 等于美术基准。
	# 屏幕层不再绘制夜色矩形，时差由 `DaylightRig` 写灯光与水面的天空反射承担。
	# 基准时刻是 09:00（32400 秒），不是正午 —— 12:00 在预设表里比基准亮 12%。
	var sun_node: DirectionalLight3D = main.get_node("World/Lights/Sun")
	var anchor_energy: float = float(main.daylight_rig.base_of("sun","light_energy"))
	check(main.daylight_rig!=null and sun_node.light_energy<=0.001,"night removes sunlight")
	main.world_clock.seconds=32400.0
	main._process(0.0)
	check(sun_node.light_energy > 0.0 and sun_node.light_energy < anchor_energy,"09:00 rain attenuates the sun")
	main.weather_service.set_weather("clear")
	main._process(0.0)
	check(absf(sun_node.light_energy-anchor_energy)<=0.001,"09:00 clear restores authored sunlight")

	check(economy.farm.day==int(good.economy.farm.day),"world clock does not grow crops implicitly")
	main.queue_free()
	await process_frame
	print("[framework-integration] %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
