extends SceneTree
## Production world, 24 fps. Change the boat's test position, not the shader or the ocean clock.
const OUT := "res://outputs/fleet"
const TAG := "[fleet-film]"
var main
var sea
var page
var camera: Camera3D
var caption := Label.new()
var frame := 0
var checks := 0
var failures := 0
var stages := {}
var home: Vector3
var shots := []
var panel_shift := 0.0
var caption_layer := CanvasLayer.new()

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr(TAG, " FAIL ", message)
	return ok

func _stage(id: String, title: String) -> void:
	stages[id] = frame
	caption.text = title
	print(TAG, " ", frame, " ", id)

func _view(angle: float, radius: float, h: float, aim: float) -> void:
	var p: Vector3 = main.boat.global_position
	main.cam.target = p
	camera.global_position = p + Vector3(sin(angle) * radius, h, cos(angle) * radius)
	camera.look_at(p + Vector3.UP * aim)
	camera.h_offset = panel_shift

func _capture(count: int, azimuth: float, turn: float, radius: float, h: float, aim: float) -> void:
	for i in count:
		_view(azimuth + turn * float(i) / count, radius, h, aim)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.save_jpg(OUT.path_join("%05d.jpg" % frame), 0.96) != OK:
			_check(false, "frame export")
			return
		var state: Dictionary = sea.query()
		var pose: Vector3 = main.boat.model.rotation
		var point: Vector3 = main.boat.global_position
		var wave: Vector3 = main.water_node.sample_surface(Vector2(point.x, point.z))
		shots.append([frame, state.region, state.label, state.wind, state.rain, state.swell, state.mist, wave.x,
			main.boat.model.position.y, pose.x, pose.z, state.manual, state.remaining])
		frame += 1
		await process_frame

func _station(x: float, z: float) -> void:
	main.boat.global_position = Vector3(x, home.y, z)
	main.cam.target = main.boat.global_position
	await process_frame

func _run() -> void:
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	if not _check(user.begins_with("sea-verification/") and user.ends_with("/visual-fleet") and DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--nosave"), "isolated renderer") or not _check(DirAccess.make_dir_recursive_absolute(OUT) == OK, "frame folder"):
		quit(1)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.world_clock.paused = true
	main.world_clock.seconds = 10.0 * 3600.0
	main.world_clock.changed.emit(main.world_clock.query())
	sea = main.weather_service
	page = main.grade.sea_page
	for i in 20: await process_frame
	if main.actor_controller.mode() == 0: main.actor_controller.board_player()
	home = main.boat.global_position
	print(TAG, " berth ", home, " home ", main._sea_home)
	main.cam.set_process(false)
	main.cam.follow_enabled = false
	main.hud.visible = false
	camera = Camera3D.new()
	camera.fov = 46
	camera.near = 0.12
	camera.far = 1750
	root.add_child(camera)
	camera.make_current()
	root.add_child(caption_layer)
	caption_layer.layer = 62
	caption_layer.add_child(caption)
	caption.position = Vector2(32, 26)
	caption.add_theme_font_size_override("font_size", 23)
	caption.add_theme_constant_override("outline_size", 6)
	caption.add_theme_color_override("font_outline_color", Color("152f3b"))
	_view(-0.45, 11, 5, 0.45)
	for i in 10: await process_frame
	await _tour()
	var f := FileAccess.open(OUT.path_join("capture.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"fps":24,"frames":frame,"marks":stages,"checks":checks,"failures":failures,
		"columns":["frame","region","weather","wind","rain","swell","mist","keel_sample","heave","pitch","roll","manual","remaining"], "samples":shots}))
	f.close()
	camera.free()
	caption_layer.free()
	current_scene = null
	main.dive.dispose()
	main.free()
	await process_frame
	await process_frame
	print(TAG, " %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


const CAPTAIN := "npc_luo_yan"
var eco
var panel

func _press(id: String, target := "") -> bool:
	for b: Button in panel._buttons:
		if b.get_meta("career_command","") != id or b.disabled: continue
		if target != "" and b.get_meta("career_event",{}).get("vessel_id","") != target: continue
		b.pressed.emit()
		return true
	print(TAG," no button ",id, " feedback ",panel.panel_snapshot().feedback, " selected ",panel.panel_snapshot().vessel_id)
	return _check(false,"button " + id + target)

func _order(id: String, title: String) -> bool:
	_stage("quote_"+id,title)
	main._surface_has_focus = true
	var actor: Node3D = main.npc_world_presenter.actor(CAPTAIN)
	var park := Vector3.INF
	for i in 32:
		var test := actor.global_position + Vector3.BACK.rotated(Vector3.UP,TAU * i/32.0)*13.0
		test.y = home.y
		if main.navigation.is_geometric_water(test.x,test.z) and main.boat.hull_clear_at(Transform3D(Basis.IDENTITY,test)) and main.props.nearest_crate(test,4.0).is_empty():
			park = test
			break
	if not _check(park.is_finite(),"captain berth"): return false
	main.boat.place_at(park,0.0)
	main.cam.target = park
	for i in 20: await process_frame
	if not _check(main._can_hail(CAPTAIN) and main._captain_ready(), "shipyard access"): return false
	if id == "sail":
		main.hud.visible = true
		caption.hide()
		await _capture(46,1.2,0.2,13,5,1)
		caption.show()
		main.hud.visible = false
	await _key(KEY_Y)
	await process_frame
	if not _check(panel.is_open(),"career panel"): return false
	if panel.panel_snapshot().vessel_id != id and not _press("vessel_select",id): return false
	await _capture(36,1,0,11,5,1)
	if not _press("prepare"): return false
	await _capture(24,1,0,11,5,1)
	if not _press("confirm"): return false
	await process_frame
	print(TAG, " ",panel.panel_snapshot().feedback)
	panel.close()
	await process_frame
	var aabb: AABB = main.boat.get_node("HullCollision").shape.get_debug_mesh().get_aabb()
	_check(absf(aabb.size.z-6.07*main.boat.model.scale.z)<0.02 and absf(aabb.size.x-3.14*main.boat.model.scale.x)<0.02,"visible profile matches hull " + id)
	return _check(eco.ship.active_id == id and main._vessel_spec.id == id, "actual boat "+id)

func _button(id: String) -> void:
	var b := main.hold_panel.find_child(id,true,false) as Button
	if _check(b != null and not b.disabled,"hold "+id): b.pressed.emit()
	await process_frame

func _key(key: Key) -> void:
	main._surface_has_focus = true
	var e := InputEventKey.new()
	e.keycode = key
	e.physical_keycode = key
	e.pressed = true
	root.push_input(e,true)
	await process_frame
	e.pressed = false
	root.push_input(e,true)
	await process_frame

func _steer(count: int, angle: float, turn: float, radius: float, h: float, aim: float) -> void:
	# Feed the same world-space direction and Shift flag as the surface controller.
	main.set_physics_process(false)
	var id: String = eco.ship.active_id
	var start: Vector3 = main.boat.position
	var worst := 0.0
	var span := 0.0
	var start_grip: Vector3 = main.boat.rowing_pose().right_grip
	start_grip = main.boat.to_local(start_grip)
	var forward: Vector2 = main.boat._forward(main.boat.rotation.y)
	for i in count:
		var assist := id == "swift" and i >= 12
		var direction := forward.rotated(0.75*sin(float(i)*0.081))
		main.boat.set_drive(direction,assist)
		caption.text = "%s    /    %s    ·    %.1f 米/秒" % [main._vessel_spec.title,
			eco.ship.Catalog.HANDLING[id], main.boat.velocity.length()]
		if i < 15:
			await _capture(1,angle+turn*float(i)/count,0,radius,h,aim)
		else:
			var side := -1.0 if id in ["sail","work"] else 1.0
			await _capture(1,main.boat.rotation.y+side*(1.74+0.68*sin(PI*(i-15)/(count-15.0))),0,3.25,2.36,1.11)
		var pose: Dictionary = main.boat.rowing_pose()
		span = maxf(span,start_grip.distance_to(main.boat.to_local(pose.right_grip)))
		for hand in ["left","right"]:
			var elbow: Node3D = main.player.left_elbow if hand=="left" else main.player.right_elbow
			var wrist: Node3D = elbow.get_node("Hand")
			worst = maxf(worst,wrist.global_position.distance_to(pose[hand+"_grip"]))
	print(TAG, " grip ",id," max ",worst," span ",span)
	_check(worst<0.05 and span>0.025 and not main.boat.model.get_node("OarL").visible, "helm pose "+id)
	_check(start.distance_to(main.boat.position)>1.0,"manual "+id)
	main.boat.release_drive()
	main.set_physics_process(true)
	for i in 240:
		await process_frame
		if main.boat.is_still() and not main.boat.starts_sailing(): break
	_check(main.boat.is_still(), "settled "+id)

func _tour() -> void:
	eco = root.get_node("Economy")
	panel = main.npc_career_panel
	main.npc_service.meet(CAPTAIN)
	main.npc_service.talk(CAPTAIN,1)
	main.journey.unlock_for_npc(CAPTAIN)
	for id in ["coins","wood","rope","parts"]: eco.inventory.set_count(id,420 if id=="coins" else 56)
	eco.inventory.set_count("vegetable",8)
	eco.energy.spend("build")
	main._surface_has_focus = true
	_check(not main._hail_shipyard(),"out of range rejected")
	for ship_id in ["skiff","sail","work","swift","storm","cargo"]:
		var clear: bool = main._fit.mooring(main.boat.global_transform,ship_id).is_finite()
		print(TAG, " home berth ",ship_id, " ", clear)
		_check(clear, "home berth "+ship_id)
	_stage("home","屋前木舟    /    阳光小屋  ·  300 米")
	await _capture(45,0.72,0.46,10,4.5,0.65)
	if not await _order("sail","船老大    /    交付材料，造第一艘新船"): return
	_stage("sail","双舷帆舟    /    航程 1,000 米")
	await _station(185,-139)
	sea.override_conditions({"wind_dir":Vector2.UP,"wind":0.85,"swell":0.2})
	await _steer(80,1.58,1.31,11,4.8,2.0)
	sea.override_conditions(sea.preset("clear"))
	_stage("load","帆舟备货    /    装入蔬菜，补充体力，带上手绞盘")
	print(TAG, " hold context ", main.input_blocked(), " ", main.actor_controller.state_id(), " ",main._pick_phase," ",main.boat.is_still())
	await _key(KEY_O)
	if not _check(main.hold_panel.visible,"O hold"): return
	await _button("Batch")
	await _button("deposit_vegetable")
	await _capture(30,1,0,11,5,1)
	await _button("eat_vegetable")
	await _button("gear_winch")
	await _capture(44,1,0,11,5,1)
	await _button("Close")
	_check(eco.ship.hold_snapshot().used==7 and eco.ship.extra_reach()==2.0,"provisions")
	if not await _order("work","船老大    /    补强船骨，准备远航"): return
	_stage("work","远航工作船    /    R 沿船头自动前进  ·  方向键接管")
	await _station(632,-75)
	await _key(KEY_R)
	var start: Vector3 = main.boat.position
	await _capture(90,1.8,1.23,10,4.5,1.2)
	_check(main.boat.cruising and start.distance_to(main.boat.position)>6.0,"cruise displacement")
	await _key(KEY_R)
	for i in 100: await process_frame
	_stage("pivot","工作船微调")
	await _steer(53,1.2,0.6,11.6,6.3,1.1)
	if not await _order("swift","六百米外的浪标    /    船老大捎来了快艇图纸"): return
	await _station(645, -120)
	_stage("swift","逐风快艇    /    双机推进  ·  基础航速 ×2.0")
	await _steer(86,-1.48,1.06,9,3.8,0.7)
	await _key(KEY_R)
	_stage("weather","航行中遭遇风浪    /    回港后请船老大造救援艇")
	sea.override_conditions(sea.preset("gale"))
	await _capture(72,0.55,0.72,11,4.2,1.0)
	_check(main._storm_strength>=0.45,"weather active")
	await _key(KEY_R)
	for i in 130: await process_frame
	if not await _order("storm","风浪里的新船图    /    加高挡浪舱和护舷"): return
	await _station(655, -125)
	_stage("storm","守潮救援艇    /    抵消 95% 风浪减速")
	await _steer(91,1.0,1.77,12.6,5.1,1.1)
	for i in 48: await process_frame
	sea.override_conditions(sea.preset("clear"))
	if not await _order("cargo","运过六件物资    /    再请船老大造补给船"): return
	await _station(780, -137)
	_stage("cargo","丰仓补给船    /    加宽甲板  ·  120 件物资  ·  3 个器械位")
	await _steer(98,-2.62,1.29,17.8,8.4,1.55)
	_stage("hold","补给船整备    /    同时装上三件船用器械")
	await _key(KEY_O)
	await _button("gear_fin")
	await _button("gear_motor")
	await _button("Batch")
	await _button("deposit_wood")
	await _capture(71,1,0,11,5,1)
	await _button("Close")
	_check(eco.ship.to_dict().fleet.gear.size()==3,"three devices")
	var before: Dictionary = eco.ship.to_dict()
	var path := "user://fleet_check.json"
	var saved: Dictionary = main.save_game(path,true)
	if _check(saved.ok,"write " + str(saved.get("reason",""))):
		eco.ship.from_dict({"ship_level":1})
		var loaded: Dictionary = main.load_game(path)
		_check(loaded.ok and before==eco.ship.to_dict() and main._vessel_spec.id=="cargo" and not main.boat.cruising,"read actual fleet")
	_stage("loaded","再次出航    /    读档后船舱与器械随船保留")
	await _capture(62,0.59,0.86,13,5.9,0.97)
	await _key(KEY_O)
	await _button("Batch")
	await _button("withdraw_wood")
	await _button("gear_fin")
	await _button("gear_motor")
	await _button("Close")
	var coins: int = eco.inventory.count("coins")
	if not await _order("swift","船老大    /    卸货后免费换回已造好的船"): return
	_check(eco.inventory.count("coins")==coins and eco.ship.hold_snapshot().used==7,"free swap")
	_stage("again","逐风快艇    /    带上余粮，再次出发")
	await _station(560,-40)
	await _key(KEY_R)
	await _capture(59,-1.4,0.79,9,3.4,0.7)
	main.boat.stop_drive()
	var final_state: Dictionary = eco.ship.to_dict()
	eco.ship.from_dict({"ship_level":1})
	for i in 6: await process_frame
	_check(main.boat.model.get_node("OarL").visible and not main.boat.rowing_pose().has("helm"),"skiff oars restored")
	eco.ship.from_dict(final_state)
