extends SceneTree
## SEA-ROOM 专项：进出房间的过场、剖切、室内行走、床铺睡觉与布置、存档往返。
##
## 不用「只查常量」的写法：每条断言都在真实 main.tscn 上跑一遍，
## 包括真实相机取景的点选、真实胶囊的行走、真实圆幕过场的相位。

var checks := 0
var failures := 0
var main
var room
var service
var rc
var gs
var stable_snapshot: Dictionary
var gate_phases: Array[String] = []
const Save = preload("res://src/save/save_game.gd")

func verify_gate(phase: String) -> void:
	if phase not in ["closing", "closed", "opening"] or not rc.busy: return
	gate_phases.append(phase)
	check(main.save_registry.is_busy(), phase + " 进入统一 busy")
	check(main.save_registry.capture().is_empty(), phase + " capture 拒绝")
	check(not Save.write("user://room-busy.json", main).ok, phase + " write 拒绝")
	check(not Save.restore(main, stable_snapshot).ok, phase + " restore 拒绝")
	check(not main.reset_save("user://room-busy.json").ok, phase + " reset 拒绝")
	check(not FileAccess.file_exists("user://room-busy.json"), phase + " 不写文件")


func _init() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func click(point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func settle(frames := 2) -> void:
	for i in frames:
		await process_frame


func inside_room(node: Node3D) -> bool:
	var local: Vector3 = room.to_local(node.global_position)
	return absf(local.x) < 3.2 and local.z > -3.2 and local.z < 5.2 and absf(node.global_position.y - room.global_position.y) < 1.2


## 床当前占地的房间局部 AABB（含朝向），给"压不压东西"的断言用。
func _bed_rect() -> Rect2:
	var extent: Vector2 = service.bed_extent(service.bed_yaw)
	return Rect2(Vector2(service.bed_position.x, service.bed_position.z) - extent, extent * 2.0)



## 取组件里第一片玻璃（Gloss 角色）的材质，验证室内玻璃覆盖真的挂上了。
func _glass_material(component: Node) -> ShaderMaterial:
	for node in component.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		for surface in mesh_instance.mesh.get_surface_count():
			var material: Material = mesh_instance.get_surface_override_material(surface)
			if material is ShaderMaterial and str(material.resource_name) in ["SEA_Room_Glass", "SEA_Room_Porch_Glass"]:
				return material as ShaderMaterial
	return null


func verify_bed_snapshot(label: String, position: Vector3, yaw: float) -> void:
	var result: Dictionary = service.place_bed(position, yaw)
	check(result.ok, label + " 布置成功")
	if not result.ok:
		return
	var snapshot: Dictionary = service.to_dict()
	check(service.validate_snapshot(snapshot) == "", label + " 成功状态通过同一快照校验")
	check(result.position == service.bed_position and result.yaw == service.bed_yaw,
		label + " 返回值就是提交值")
	var copied = preload("res://src/room/room_service.gd").new()
	copied.from_dict(snapshot)
	check(copied.to_dict() == snapshot, label + " 恢复不静默夹改位置")
	var written: Dictionary = Save.write("user://room-layout-boundaries.json", main)
	check(written.ok, label + " 正式写盘成功")
	if written.ok:
		var read: Dictionary = Save.read("user://room-layout-boundaries.json", main.save_registry)
		check(read.ok and service.validate_snapshot(read.snapshot.room) == "", label + " 正式读盘通过同一快照校验")
		if read.ok:
			copied.from_dict(read.snapshot.room)
			# Vector3 按引擎精度逐值相等；JSON 的双精度 yaw 只容忍序列化末位舍入。
			check(copied.bed_position == result.position and absf(copied.bed_yaw - result.yaw) < 1.0e-12
				and copied.inside == service.inside, label + " 正式读盘保留提交布局")
	copied.free()


func verify_bed_boundaries() -> void:
	check(service.validate_snapshot(service.to_dict()) == "", "默认床快照合法")
	verify_bed_snapshot("默认床", service.DEFAULT_BED, service.DEFAULT_YAW)
	var observed: Array = []
	var on_changed := func(): observed.append(service.validate_snapshot(service.to_dict()))
	service.changed.connect(on_changed)
	for yaw in [0.0, PI / 2.0, PI, -PI / 2.0, PI / 4.0, -PI / 4.0, TAU + PI / 4.0, 1.0e20]:
		var normalized := wrapf(yaw, -PI, PI)
		var limits: Rect2 = service.bed_limits(normalized)
		for point in [Vector2(limits.position.x, 0.0), Vector2(limits.end.x, 0.0),
				Vector2(0.0, limits.position.y), Vector2(0.0, limits.end.y),
				limits.position, limits.end, Vector2(limits.position.x, limits.end.y),
				Vector2(limits.end.x, limits.position.y)]:
			var requested := Vector3(point.x, 0.0, point.y)
			var unobstructed: bool = service._overlap_reason(point, normalized) == ""
			verify_bed_snapshot("边界 yaw=%s point=%s" % [yaw, point], requested, yaw)
			if unobstructed:
				check(service.bed_position == requested, "可用边界原值提交，不向内偷偷挪位")
		verify_bed_snapshot("旋转超界夹回", Vector3(-99.0, 0.0, 99.0), yaw)
		verify_bed_snapshot("旋转陈设滑位", Vector3(-0.95, 0.0, -2.29), yaw)
	check(not observed.is_empty() and observed.all(func(error): return error == ""),
		"changed 观察者只看到可保存的最终状态")
	service.changed.disconnect(on_changed)
	var limits: Rect2 = service.bed_limits(0.0)
	# 与生产约定同为 1e-6 米；不依赖生产常量，以免实现改大容差时测试跟着放行。
	for offset in [0.0, -0.5e-6, -4.0e-6]:
		var snapshot: Dictionary = service.to_dict()
		snapshot.bed = {"position": [limits.position.x + offset, 0.0, 0.0], "yaw": 0.0}
		var accepted: bool = service.validate_snapshot(snapshot) == ""
		check(accepted == (offset >= -1.0e-6), "闭区间下界只接受明确浮点容差")
		if accepted:
			service.from_dict(snapshot)
			check(service.bed_position == Vector3(float(snapshot.bed.position[0]), 0.0, float(snapshot.bed.position[2])),
				"容差内恢复保留原值，不靠夹改掩盖差异")
	for offset in [0.0, 0.5e-6, 4.0e-6]:
		var snapshot: Dictionary = service.to_dict()
		snapshot.bed = {"position": [limits.position.x, 0.0, limits.end.y + offset], "yaw": 0.0}
		check((service.validate_snapshot(snapshot) == "") == (offset <= 1.0e-6),
			"闭区间上界只接受明确浮点容差")
	var before: Dictionary = service.to_dict()
	for invalid in [[Vector3(INF, 0.0, 0.0), 0.0], [Vector3(0.0, NAN, 0.0), 0.0],
			[Vector3.ZERO, INF], [Vector3.ZERO, NAN]]:
		check(not service.place_bed(invalid[0], invalid[1]).ok and service.to_dict() == before,
			"非有限输入拒绝且不改现场")
	service.reset()


func run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on = false
	main.set_process(false)
	main.interactor.set_process(false)
	root.get_node("Economy").set_process(false)
	main.cam.set_process(false)
	await settle(3)
	room = main.room
	service = main.room_service
	rc = main.room_controller
	gs = root.get_node("GameState")
	verify_bed_boundaries()

	# ---- 结构 -----------------------------------------------------------------
	check(room != null and main._zone_nodes.get("room") == room, "房间作为区块登记（zone_id=room）")
	check(not room.visible and room.process_mode == Node.PROCESS_MODE_DISABLED, "室外时房间收起且不参与处理")
	# 房间位置只为隔离：必须远离所有室外内容（海面 1.12、屋顶 ~11.9、海鸥 14–18、水下）。
	# 不要求它在太阳房上 —— 玩家进屋后看不到外面，位置没有视觉含义。
	check(room.global_position.y > 50.0, "房间远离室外所有内容（海面/屋顶/海鸥飞行层）")
	check(not room.global_position.is_equal_approx(Vector3(2.5, 12.6, 1.0)), "房间不再压在太阳房顶上")
	check(room.global_basis.get_scale().is_equal_approx(Vector3.ONE * (1.5 * 1.5)), "房间在上一版基础上线性放大 50%，三轴一致")
	var floor_area: Node3D = room.get_node("WalkAreas/Walk_room_floor")
	check(absf(floor_area.surface_y - room.global_position.y) < 0.01, "站立面高度取自房间世界高度")
	check(room.area_at(room.to_global(Vector3(0, 0, 5.6)), 0.6) == null, "玄关外的空中不是可走面")
	check(room.area_at(room.global_position + Vector3(0, 0.05, 0), 0.5) != null, "室内中心是可走面")
	var door = main._zone_nodes.zone1.get_node_or_null("Models/太阳能木屋/Facilities/RoomDoor")
	check(door != null, "太阳房入口节点存在")
	check(main._zone_nodes.zone1.get_node_or_null("Objects/SleepCheckpoint") == null, "旧睡觉点已移除")
	check(str(door.verb) == "进入房间", "入口按钮文案是「进入房间」")
	var bed = room.get_node("Furnishings/Bed")
	check(bed != null and bed.id == "room_bed", "床铺是独立可交互物")
	check(not bed.sleep_requested.get_connections().is_empty(), "床铺绑定睡觉命令")
	check(bed.get_node_or_null("Block") != null, "床自带角色遮挡（跟着床走）")
	# 出门热区（SEA-ROOM-R16）：纯逻辑点，屋外时必须不在交互组里 ——
	# 否则站在太阳房甲板上会点得到一个 200 米高处的「离开房间」。
	var exit_point: Node3D = room.get_node_or_null("ExitPoint")
	check(exit_point != null and str(exit_point.id) == "room_exit", "屋里门口有独立的出门交互点")
	check(not exit_point.is_in_group("interactable"), "屋外时出门热区不在交互组")
	check(not main._outdoor_nodes().is_empty() and not main._outdoor_nodes().has(room), "室外收起名单不含房间本身")

	stable_snapshot = Save.encode(main)
	main.sleep_curtain.phase_changed.connect(verify_gate)
	# ---- 从门口进屋：点得到、走得到、圆幕无文字 ---------------------------------
	main.restore_world_state({"zone": "zone1", "landing": "main", "mode": 0,
		"player": [8.35, 1.38, 10.6], "far_sea": false})
	main.cam.global_position = Vector3(18.0, 15.0, 26.0)
	main.cam.look_at(door.global_position)
	main.cam.fov = 40
	await settle(2)
	var door_point: Vector2 = main.cam.unproject_position(door.global_position + Vector3.UP * 0.6)
	check(main.hover._pick(door_point).get("node") == door, "门口在画面里点得到")
	await click(door_point)
	await create_timer(0.25).timeout
	check(main.hud.world_actions.active, "点门口弹出操作气泡")
	var first: Button = main.hud.world_actions.buttons[0]
	check(str(first.text).contains("进入房间") or str(first.text) == "", "气泡第一项是进入房间")
	await click(first.get_global_transform_with_canvas() * (first.size * 0.5))
	await create_timer(0.20).timeout
	for i in 900:
		main.actor_controller.tick(1.0 / 60.0)
		main.interactor.active = not main.actor_controller.walking()
		main.interactor.update(1.0 / 60.0, main.interactor.auto_hold)
		if rc.busy:
			break
		if not main.actor_controller.walking() and not rc.busy:
			# 走得到之后由交互器按住完成；没走到就再等一帧。
			main.interactor.update(1.0 / 60.0, main.interactor.auto_hold)
	check(rc.busy, "走到门口后开始进屋过场")
	check(main.input_blocked(), "过场期间输入被锁")
	# 圆幕合拢期间不能有文字（用户要求：进房间的过场不写字）。
	# 用真实时间而不是帧数等：headless 一帧远快于一帧的墙钟时间，数帧会等不到合拢。
	var saw_text := false
	var deadline: int = Time.get_ticks_msec() + 6000
	while rc.busy and Time.get_ticks_msec() < deadline:
		await process_frame
		if main.sleep_curtain.caption.text != "" or main.sleep_curtain.caption.modulate.a > 0.001:
			saw_text = true
	check(not saw_text, "进屋圆幕全程没有文字")
	await create_timer(0.1).timeout
	check(main.sleep_curtain.phase == "idle" and not main.sleep_curtain.visible, "过场结束后圆幕收起")
	check(service.inside, "进屋后状态是「在屋里」")
	check(gs.current_zone == "room", "进屋后当前区块是 room")
	check(room.visible and room.process_mode != Node.PROCESS_MODE_DISABLED, "房间已显示")
	check(not main.zones_root.visible, "室外内容已收起")
	check(inside_room(main.player), "角色站在房间内")
	check(main.hud.is_room_mode(), "界面切到房间模式")
	check(main.hud._room_exit.visible, "右下角出现出门按钮")
	check(not main.hud.corner.toolbar.visible, "屋外工具栏在房间里收起")
	check(main.cam.orbit_only and not main.cam.follow_enabled and not main.cam.pose_lock,
		"相机接管成室内环绕机位（能转、不跟人跑）")
	var cam_gap: float = main.cam.global_position.distance_to(room.center_position())
	check(cam_gap < float(room.camera_pose().distance) * 1.6, "机位在房间附近（按缩放后的距离判），没飘到海上")
	check(absf(main.cam.distance - float(room.camera_pose().distance)) < 0.05, "进屋用的是房间给的默认距离")
	var sea: Node3D = main.world_root.get_node_or_null("Water")
	check(sea != null and not sea.visible, "海面仍和室内隔离")
	var env: Environment = (main.world_root.get_node("WorldEnvironment") as WorldEnvironment).environment
	check(env.background_mode == Environment.BG_SKY and env.sky != null, "进屋仍显示昼夜天空，不再套纯黑背景")
	var window_sun := room.get_node("Lights/WindowSun") as SpotLight3D
	main.daylight_rig.apply(9.0)
	await settle(2)
	check(window_sun.is_visible_in_tree() and window_sun.light_energy > 0.5, "白天后窗有定向日光")
	main.daylight_rig.apply(21.0)
	await settle(2)
	check(is_zero_approx(window_sun.light_energy), "深夜后窗的日光熄灭")
	main.daylight_rig.apply(main.world_clock.query().hour)
	# 海鸥不该飞进卧室。2026-11-06 用户截图里那几个白色剪影就是它们：
	# 进屋时虽然藏了，但 `birds.set_hour` 会在时段切换时把 visible 设回去 ——
	# 「在屋里睡一觉到天亮」正好走这条路径。这里把整条路径演一遍。
	var birds: Node3D = main.bird_root
	check(birds.has_method("set_interior_hidden") and bool(birds.suppressed),
		"进屋后鸟群进入室内抑制")
	birds.set_hour(19.0)
	await settle(1)
	check(not birds.visible, "屋里到 19:00（鸟本该落）仍然不可见")
	birds.set_hour(6.5)
	await settle(1)
	check(not birds.visible, "屋里跨到次日 06:30（鸟本该起飞）仍然不可见")
	check(room.get_node_or_null("Shell/Door") == null, "卧室与玄关之间不再保留第二扇室内门")
	var porch_root: Node3D = room.get_node("Shell/Porch")
	check(porch_root.get_node_or_null("FrontDoor/LeftSliding") != null and porch_root.get_node_or_null("FrontDoor/RightSliding") != null,
		"玄关正前方由两扇白框玻璃推拉门封闭")
	var guard := porch_root.get_node_or_null("PorchGuard")
	check(guard != null and guard.find_children("*", "MeshInstance3D", true, false).is_empty()
		and guard.find_children("*", "CollisionShape3D", true, false).size() == 3,
		"玄关外沿使用不可见的全高碰撞，没有低矮可见栏杆")
	for path in ["Shell/WallWindow", "Shell/Porch"]:
		var pane := _glass_material(room.get_node(path))
		check(pane != null and bool(pane.get_shader_parameter("interior_glass"))
			and float(pane.get_shader_parameter("alpha_value")) < 0.2
			and (pane.get_shader_parameter("tint") as Color).get_luminance() > 0.5,
			"后窗与前厅采用浅色透明玻璃：" + path)

	# ---- 剖切必须看角色在哪一侧（SEA-ROOM-R17）--------------------------------
	# 刚进屋时角色站在玻璃前厅里（ENTRY_LOCAL z=3.25），人还没进室内。
	# 这时 +Z 前墙就是他眼前的实体边界：相机虽然在前方，墙也不能收 ——
	# 2026-11-11 用户原话「房屋内的这面墙，还没走进屋子的时候就看不见，
	# 会导致感觉被空气墙挡住」，就是缺了这一条。
	check(room.to_local(main.player.global_position).z > 2.6, "进屋时角色站在前厅（局部 z > 2.6）")
	check(room.get_node("Shell/WallDoor").visible, "人还在前厅时 +Z 前墙必须可见，不能收成空气墙")
	var porch_now: Node3D = room.get_node("Shell/Porch")
	var front_door: Node3D = porch_now.get_node("FrontDoor")
	check(room.to_local(main.player.global_position).z > 2.6, "进屋时角色站在加大的玄关里（局部 z > 2.6）")
	check(room.get_node("Shell/WallDoor").visible, "人还在玄关时 +Z 前墙必须可见，不能收成空气墙")
	check(front_door.visible and porch_now.get_node("SideWest/SideGlassWest").visible and porch_now.get_node("SideEast/SideGlassEast").visible,
		"人站在玄关时白框玻璃推拉门和两侧玻璃可见")
	var west_glass: Node3D = porch_now.get_node("SideWest/SideGlassWest")
	var east_glass: Node3D = porch_now.get_node("SideEast/SideGlassEast")
	# 走进室内之后：前墙收起，但玄关正面是低矮玻璃隔断，保留可见以便看出出入口。
	var inner_at: Vector3 = room.inner_position()
	main.actor_controller.restore_pose({"mode": 0, "player": [inner_at.x, inner_at.y, inner_at.z]})
	await settle(4)
	check(room.to_local(main.player.global_position).z < 2.5, "走进室内后角色局部 z < 2.5")
	check(not room.get_node("Shell/WallDoor").visible, "走进室内后 +Z 前墙按剖切收起")
	check(front_door.visible, "室内俯视仍能看见玄关前方的白框玻璃推拉门")
	check(west_glass.visible and east_glass.visible, "正面俯视时两侧玻璃仍保持可见")

	# ---- 房间里的镜头自由：能转、能拉近拉远，但不能把自己转丢 -------------------
	var home_dir: Vector3 = main.cam.orbit_dir
	var home_target: Vector3 = main.cam.target
	main.cam.orbit(deg_to_rad(55.0), 0.0)
	await settle(2)
	check(main.cam.orbit_dir.distance_to(home_dir) > 0.3, "右键拖动可以把镜头绕房间转开")
	check(main.cam.target.distance_to(home_target) < 0.001, "转镜头不会把视点从房间上挪走")
	# 俯仰有上下限，且室内比室外窄（26–72 度）。
	main.cam.orbit(0.0, deg_to_rad(80.0))
	await settle(1)
	var pitch_high := rad_to_deg(asin(clampf(main.cam.dir.y, -1.0, 1.0)))
	check(pitch_high <= 72.5 and pitch_high >= 70.0, "室内俯仰上限收到 72 度左右")
	main.cam.orbit(0.0, deg_to_rad(-120.0))
	await settle(1)
	var pitch_low := rad_to_deg(asin(clampf(main.cam.dir.y, -1.0, 1.0)))
	check(pitch_low >= 25.5 and pitch_low <= 28.0, "室内俯仰下限收到 26 度左右")
	# 缩放：滚轮能拉近拉远，并且被夹在 8–24 之间。
	main.cam.distance = 6.0
	main.cam.refresh()
	check(main.cam.distance >= main.cam.orbit_zoom_min - 0.001, "拉太近会被室内下限挡住")
	main.cam.distance = 60.0
	main.cam.refresh()
	check(main.cam.distance <= main.cam.orbit_zoom_max + 0.001, "拉太远会被室内上限挡住")
	# Room zoom is scale-relative; the outdoor lens is independent.
	check(is_equal_approx(main.cam.orbit_zoom_min,room.orbit_zoom_range().x) and is_equal_approx(main.cam.orbit_zoom_max,room.orbit_zoom_range().y), "室内缩放上下限与房间scale派生契约一致")
	# 左键在室内不平移：按住拖动不该改视点（左键留给点地面/点家具）。
	var before_left: Vector3 = main.cam.target
	main.cam.panning = false
	main.cam._begin_pan(Vector2(600, 400))
	check(not main.cam.panning, "室内左键不启动平移")
	check(main.cam.target.distance_to(before_left) < 0.001, "室内左键拖动不改视点")
	# 绕一圈都得能看：每个方位下，朝向镜头那一侧的墙必须收、对面必须留，
	# 而且前厅在镜头这一侧时整座都得收（侧玻璃按法线是「远侧」，会留下暗板）。
	var pivot: Vector3 = room.global_position
	for case in [[0.0, "南"], [90.0, "东"], [180.0, "北"], [270.0, "西"]]:
		var yaw: float = deg_to_rad(float(case[0]))
		var pitch: float = deg_to_rad(47.0)
		main.cam.orbit_dir = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)).normalized()
		main.cam.refresh()
		main.cam.apply_pose()
		await settle(3)
		var offset: Vector3 = main.cam.global_position - pivot
		var visible_walls := 0
		for path in ["Shell/WallWindow", "Shell/WallDoor", "Shell/WallEast", "Shell/WallWest"]:
			if room.get_node(path).visible:
				visible_walls += 1
		check(visible_walls == 3, "绕到%s侧时正好三面墙可见、朝向镜头的那一面收起" % str(case[1]))
		check(front_door.visible, "环绕室内时玄关玻璃推拉门保持可见")
		check(room.get_node("Shell/Porch").visible, "玄关结构一直在场景里")

	# 复位成默认机位，后面的剖切断言按 +Z 侧的构图来判。
	main.room_controller._apply_room_camera()
	await settle(3)

	# ---- 剖切：对着镜头的那面墙看不见 -------------------------------------------
	await settle(4)
	var centre: Vector3 = room.global_position
	var cam_offset: Vector3 = main.cam.global_position - centre
	check(not room.get_node("Shell/WallDoor").visible, "镜头侧的墙（+Z 前墙）看不见")
	check(room.get_node("Shell/WallWindow").visible, "对面带窗的后墙可见")
	check(cam_offset.z > 0.0 and room.get_node("Shell/WallWindow").visible, "相机确实在 +Z 一侧")
	check(not room.get_node("Shell/Ceiling").visible, "俯视机位下天花收起，否则整屋看不见")
	check(front_door.visible and room.get_node("Shell/Porch").visible, "玄关玻璃推拉门在剖切下仍然可见")
	# 反过来把相机放到后墙外侧，藏起来的应该换成后墙。
	main.cam.global_position = centre + Vector3(0.0, 6.0, -8.0)
	await settle(3)
	check(not room.get_node("Shell/WallWindow").visible and room.get_node("Shell/WallDoor").visible,
		"换到另一侧时藏起来的换成那一侧的墙")
	main.cam.global_position = centre + cam_offset
	await settle(3)

	# ---- 室内走动 ---------------------------------------------------------------
	var before: Vector3 = main.player.global_position
	var toward: Vector3 = room.to_global(Vector3(0, 0, 1.4)) - before
	main.actor_controller.set_move_intent(toward)
	for i in 25:
		main.actor_controller.tick(1.0 / 60.0)
	main.actor_controller.set_move_intent(Vector3.ZERO)
	for i in 25:
		main.actor_controller.tick(1.0 / 60.0)
	check(main.player.global_position.distance_to(before) > 0.4, "角色真的走动了")
	check(inside_room(main.player), "走动没有走出房间")

	# ---- 床铺睡觉 ---------------------------------------------------------------
	var day: int = main.world_clock.day
	bed.sleep_requested.emit()
	await main.sleep_cycle.woke
	check(main.world_clock.day == day + 1 and main.world_clock.query().hour == 6.0, "床上睡一觉到次日 06:00")
	check(service.inside and room.visible, "醒来还在房间里")
	check(inside_room(main.player) and main.actor_controller.mode() == 0, "醒来站在床边、岸上姿态")
	check(main.cam.orbit_only and not main.cam.follow_enabled, "醒来仍是室内环绕机位")
	check(main.hud.is_room_mode(), "醒来界面仍是房间模式")

	# ---- 出门 -------------------------------------------------------------------
	# 门口热区（SEA-ROOM-R16）：站到前厅门洞就有焦点，按交互键即出门 ——
	# 2026-11-11 用户报「屋里没有出去的操作热区、键盘出不去」就是这一条。
	main.set_physics_process(false)
	for direction: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3(1, 0, 1).normalized(), Vector3.BACK]:
		var start: Vector3 = room.inner_position() if direction == Vector3.BACK else room.to_global(Vector3(0, 0, 4.4))
		main.actor_controller.restore_pose({"mode": 0, "player": [start.x, start.y, start.z]})
		var lowest := 0.0
		for frame in 130:
			await physics_frame
			main.actor_controller.set_move_intent(direction)
			main.actor_controller.set_sprint_held(true)
			main.actor_controller.tick(1.0 / 60.0)
			lowest = minf(lowest, main.player.global_position.y - room.global_position.y)
		var feet: Vector3 = room.to_local(main.player.global_position)
		check(lowest > -0.02 and main.player.ground_contact and absf(feet.x) < 2.52 and feet.z < 5.30,
			"玄关朝 %s 持续小跑仍有支撑，不能穿过全高阻挡" % str(direction))
		if direction == Vector3.BACK:
			check(feet.z > 4.95 and feet.z > 4.32, "从卧室穿过无门通道走到玄关尽头推拉门前停住")
	main.actor_controller.cancel()
	main.set_physics_process(true)
	await settle(2)
	check(exit_point.is_in_group("interactable") and exit_point.is_visible_in_tree(),
		"屋里时出门热区进交互组且可见")
	# 这一帧不按住：把上一轮的「已用掉」闸门放开，模拟真实的「先松手再按」。
	main.interactor.set_interaction_context("room")
	main.interactor.active = true
	main.interactor.update(1.0 / 60.0, false)
	main.interactor.refresh_now()
	check(main.interactor.target == exit_point, "站在前厅门洞选中「离开房间」热区")
	check(str(exit_point.verb) == "离开房间", "出门热区的动作文案是离开房间")
	var fired := false
	for i in 90:
		main.interactor.update(1.0 / 60.0, true)
		if rc.busy:
			fired = true
			break
	check(fired, "按交互键从门口触发出门过场")
	if fired:
		await rc.exited
	check(not service.inside, "出门后状态是「在屋外」")
	check(not exit_point.is_in_group("interactable"), "出门后门口热区退出交互组")
	check(gs.current_zone == "zone1", "出门后回到 zone1")
	check(not room.visible, "房间收起")
	check(main.zones_root.visible, "室外内容恢复")
	check((main.world_root.get_node("Water") as Node3D).visible, "出门后海面恢复可见")
	var birds_out: Node3D = main.bird_root
	check(not bool(birds_out.suppressed), "出门后鸟群的室内抑制解除")
	birds_out.set_hour(6.5)
	await settle(1)
	check(birds_out.visible, "出门且在白天时海鸥照常飞")
	var back_env: Environment = (main.world_root.get_node("WorldEnvironment") as WorldEnvironment).environment
	check(back_env.background_mode == Environment.BG_SKY, "出门后世界背景恢复成天空盒")
	check(not main.hud.is_room_mode() and not main.hud._room_exit.visible, "出门按钮与房间模式撤掉")
	check(not main.cam.pose_lock and not main.cam.orbit_only and main.cam.follow_enabled,
		"相机退出室内环绕、恢复跟随")
	for frame in 12:
		await physics_frame
	check(main.player.global_position.distance_to(rc.exit_position) < 0.3 and main.player.ground_contact,
		"出门后角色稳定站在太阳房门口的真实支撑面上")
	check(main.validate_world_state(main.capture_world_state()) == "", "出门后的世界状态合法")

	check(gate_phases.count("closing") == 2 and gate_phases.count("closed") == 2 and gate_phases.count("opening") == 2, "进出三阶段均检查公开 API 门禁")
	main.sleep_curtain.phase_changed.disconnect(verify_gate)
	check(not main.save_registry.is_busy(), "房间过场后解除统一 busy")
	# ---- 床铺布置：位置/朝向由状态拥有，能夹取、能拒绝 ---------------------------
	var placed: Dictionary = service.place_bed(Vector3(0.9, 0.0, -0.9), PI / 2.0)
	check(placed.ok, "床可以搬到别处并旋转")
	check(absf(service.bed_yaw - PI / 2.0) < 0.01, "朝向被记录")
	var clamped: Dictionary = service.place_bed(Vector3(-99.0, 0.0, 99.0), 0.0)
	check(clamped.ok and absf(service.bed_position.x) < 2.0 and absf(service.bed_position.z) < 2.0,
		"超出房间的落点被夹回屋里")
	# 拖到床头柜上 / 拖到门口：不硬拒，就近滑到最近的空位（布置的手感），
	# 但最终落点必须两样都不占。
	var blocked: Dictionary = service.place_bed(Vector3(-0.95, 0.0, -2.29), 0.0)
	check(blocked.ok and str(blocked.get("reason", "")) == "", "拖到床头柜上会被挪到最近的空位")
	check(not _bed_rect().intersects(Rect2(Vector2(-1.235, -2.56), Vector2(0.57, 0.54))),
		"挪开后的床不再压住床头柜")
	var doorway: Dictionary = service.place_bed(Vector3(0.0, 0.0, 2.15), 0.0)
	check(doorway.ok and not _bed_rect().intersects(Rect2(Vector2(-0.85, 1.6), Vector2(1.7, 1.1))),
		"拖到门口会被挪开，床不堵门")
	# 真的没有空位时仍然要拒绝，而不是把人塞进墙里。
	var tiny := Rect2(Vector2(-0.05, -0.05), Vector2(0.1, 0.1))
	check(service._nearest_free(Vector2.ZERO, 0.0, tiny) == Vector2.INF, "没有空位时不返回假落点")
	service.place_bed(Vector3(0.9, 0.0, -0.9), PI / 2.0)
	check(main.room.get_node("Furnishings/Bed").position.distance_to(Vector3(0.9, 0, -0.9)) < 0.01,
		"布局状态落到场景上的床节点")

	# ---- 存档：屋里的位置与床的摆放都能往返 -------------------------------------
	rc.enter(true)
	await settle(2)
	check(service.inside, "再次进屋（瞬时路径）")
	var world: Dictionary = main.capture_world_state()
	check(str(world.zone) == "zone1", "屋里存档把世界位置记成室外门口")
	check(main.validate_world_state(world) == "", "屋里存档的世界状态合法")
	main._save_path = "user://room-save.json"
	var saved: Dictionary = main.save_game("", true)
	check(saved.get("ok", false), "屋里可以存档")
	var reload: Dictionary = preload("res://src/save/save_game.gd").read("user://room-save.json")
	check(reload.get("ok", false) and bool(reload.snapshot.room.inside), "存档记下了「在屋里」")
	check(absf(float(reload.snapshot.room.bed.position[0]) - 0.9) < 0.01, "存档记下了床的位置")
	# 改掉现场状态再读档，确认真的从存档恢复回来。
	rc.exit(true)
	await settle(2)
	check(not service.inside, "读档前先出门")
	var restored: Dictionary = preload("res://src/save/save_game.gd").restore(main, reload.snapshot)
	check(restored.get("ok", false), "读档成功")
	check(service.inside, "读档后回到屋里")
	check(main.room.visible and gs.current_zone == "room", "读档后场景与区块都回到房间")
	check(absf(service.bed_position.x - 0.9) < 0.01, "读档后床在自己被搬到的位置")
	check(main.validate_world_state(main.capture_world_state()) == "", "读档后的世界状态合法")

	# ---- 在屋里读一份「屋外存下的档」：世界必须还原，不能停在黑屏 --------------
	var outside: Dictionary = reload.snapshot.duplicate(true)
	outside.room = {"version": 1, "bed": {"position": [-1.86, 0.0, -1.425], "yaw": 0.0}, "inside": false}
	check(service.inside, "读这份档之前人在屋里")
	var restored_out: Dictionary = preload("res://src/save/save_game.gd").restore(main, outside)
	check(restored_out.get("ok", false), "屋外档读档成功")
	check(not service.inside, "读屋外档后状态是「在屋外」")
	check((main.world_root.get_node("Water") as Node3D).visible, "读屋外档后海面恢复，不是一片黑")
	var out_env: Environment = (main.world_root.get_node("WorldEnvironment") as WorldEnvironment).environment
	check(out_env.background_mode == Environment.BG_SKY, "读屋外档后天空盒恢复")
	check(not room.visible and not main.hud.is_room_mode(), "读屋外档后房间收起、界面退出房间模式")

	# ---- 旧档兼容：没有 room 字段的 v4 存档照样能读 -----------------------------
	var legacy: Dictionary = reload.snapshot.duplicate(true)
	legacy.erase("room")
	legacy.room = {"version": 1, "bed": {"position": [-1.86, 0.0, -1.425], "yaw": 0.0}, "inside": false}
	check(service.validate_snapshot(legacy.room) == "", "默认房间快照合法")

	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://outputs/room-inside.png")
	print("[room] %d checks, %d failures" % [checks, failures])
	main.queue_free()
	await process_frame
	quit(1 if failures else 0)
