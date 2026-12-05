extends SceneTree
## 只拍正式 main.tscn，保留设施世界变换；通过隔离 runner 传 --skip-title --nosave（需要真实渲染）。

const Verify = preload("res://tools/verify_coffehouse_scene.gd")
const Transfer = preload("res://src/navigation/berth_transfer.gd")
const OUT_DIR := "res://outputs/coffehouse"
const SITE := "World/SeaStructures/coffehouse"

var main: Node
var checks := 0
var errors := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	checks += 1
	print(("  OK   " if ok else "  FAIL ") + label)
	if not ok:
		errors += 1
	return ok


func _frame(site: Node3D, target: Vector3, offset: Vector3, fov: float) -> void:
	var cam := main.cam as Camera3D
	cam.suspend_follow()
	cam.set_process(false)
	cam.fov = fov
	cam.target = site.to_global(target)
	cam.global_position = site.to_global(target + offset)
	cam.look_at(cam.target, Vector3.UP)
	cam.reset_physics_interpolation()
	main.water_node.update_surface(main._t, main.boat, cam.target)
	for i in 8:
		await process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not _check(image != null and not image.is_empty(), "抓到真实渲染 " + tag):
		return
	var path := "%s/%s.png" % [OUT_DIR, tag]
	var result := image.save_png(path)
	_check(result == OK, "写入 %s（%dx%d）：%s" % [path, image.get_width(), image.get_height(), error_string(result)])


func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func _tap_e() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.pressed = pressed
		root.push_input(event, true)
		await _physics_frames(2)


func _run() -> void:
	if not _check(DisplayServer.get_name() != "headless", "截图需要非 headless 渲染"):
		_finish()
		return
	if not _check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR)) == OK, "截图输出目录可写"):
		_finish()
		return
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	await _physics_frames(8)
	var site := main.get_node_or_null(SITE) as Node3D
	var data := Verify.layout()
	if not _check(not main.get("_title_active") and not main.room_service.inside
			and site != null and site.is_visible_in_tree() and data.has("dock_outer_z")
			and Verify.has_v002_ramp(data), "全新室外开局，正式 v002 咖啡屋可见"):
		_finish()
		return
	_check(absf(site.global_position.y - Boat.WATER_LEVEL) <= 0.001, "设施原点等于水线")
	main.world_clock.paused = true
	main.world_clock.seconds = 12.0 * 3600.0
	main.daylight_rig.set_preview(12.0)
	main.hud.hide()
	main.hover.hide()
	main.prompt.hide()
	main.set_process(false)
	var bounds := Verify.mesh_bounds(site.get_node("Visual") as Node3D, site)
	var center := bounds.get_center()
	var deck := float(data.deck_top)
	var ramp_z := Verify.ramp_z(data)
	var berth := Vector3(float(data.dock_center_x), float(data.platform_top) + 0.5,
		(ramp_z.x + float(data.dock_outer_z)) * 0.5)
	var barista := site.get_node_or_null("BaristaStand") as Marker3D
	var bar := site.to_local(barista.global_position) if barista != null else Vector3(0.0, deck, 0.0)
	var roof := Verify.mesh_bounds(Verify.component(site, "roof_slab"), site)
	var roof_target := Vector3(roof.get_center().x, roof.end.y + 0.7, roof.get_center().z)
	var front := Vector3(center.x, deck + 1.3, center.z)
	var views := [
		["01_overview", center, Vector3(-22.0, 14.0, 25.0), 50.0],
		["02_front", front, Vector3(0.0, 3.0, 27.0), 48.0],
		["03_bar_close", bar + Vector3(0.0, 0.9, 2.4), Vector3(-8.0, 3.0, 10.0), 52.0],
		["04_berth", berth, Vector3(8.0, 5.2, 13.0), 50.0],
		["05_roof_garden", roof_target, Vector3(-7.0, 14.0, 11.0), 46.0],
		["06_stern", center, Vector3(24.0, 5.0, 9.0), 50.0],
	]
	for view: Array in views:
		await _frame(site, view[1], view[2], view[3])
		await _shot(view[0])
	await _seated(site, barista)
	_finish()


func _seated(site: Node3D, barista: Marker3D) -> void:
	var stool := "Visual/Furnishings/" + String(Verify.STOOLS[1])
	var seat := site.get_node_or_null(stool + "/Seat") as Marker3D
	var stand := site.get_node_or_null(stool + "/Stand") as Marker3D
	var spot := site.get_node_or_null(stool + "/SeatInteraction") as Interactable
	if not _check(seat != null and stand != null and spot != null and barista != null
			and is_instance_valid(main.coffehouse_gameplay), "实际场景附带咖啡师及可用座位"):
		return
	# 仅此截图夹具定位角色。坐下、交谈仍走 E 输入和实际 HUD，不伪造姿态或面板。
	var feet := Transfer.new().safe_feet(main.player, stand.global_position, 0.14, 0.14)
	if not _check(feet.is_finite(), "截图起点有真实站立支撑"):
		return
	main.actor_controller.restore_pose({"mode": 0, "player": [feet.x, feet.y, feet.z]})
	main.player.global_rotation.y = seat.global_rotation.y
	main.player.reset_physics_interpolation()
	main.set_process(true)
	await _physics_frames(16)
	if not _check(main._near_action().get("node") == spot, "实际交互仲裁选中截图座位"):
		return
	await _tap_e()
	if not _check(main.actor_controller.bar_seat() == seat, "正式角色通过 E 坐到实际座位"):
		return
	var focus := site.to_local(seat.global_position.lerp(barista.global_position, 0.5)) + Vector3.UP * 0.70
	await _frame(site, focus, Vector3(-4.5, 1.9, 5.4), 49.0)
	await _shot("07_seated")
	main.hud.show()
	await _tap_e()
	await _physics_frames(4)
	if _check(main.coffehouse_gameplay.is_talking() and main.hud.dialogue.panel.is_visible_in_tree()
			and main.actor_controller.bar_seat() == seat, "真实咖啡师对话面板打开，玩家仍坐在吧凳"):
		await _frame(site, focus - Vector3.UP * 0.6, Vector3(-5.4, 2.3, 6.6), 49.0)
		await _shot("08_barista_dialogue")


func _finish() -> void:
	print("[capture-cfh] checks=%d errors=%d" % [checks, errors])
	quit(0 if errors == 0 else 1)
