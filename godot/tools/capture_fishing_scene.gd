extends SceneTree
## 钓鱼在**真实主场景**里的目检：一竿到底，逐阶段拍照。
##
## 为什么必须走真实场景：隔离渲染（capture_fishing_poses.gd）没有水面，
## 钓线 / 水花 / 鱼影与水面 shader 的关系（透明物体会被读屏幕深度的水面整片吃掉）
## 只有在真水里才看得到 —— 2026-12-09 用户反馈的「鱼线看不见」正是这一类问题。
##
## 走真实渲染路径（不带 --headless），不读不写任何用户存档。
## 用法：
##   Godot --path godot --resolution 1440x900 \
##     --script res://tools/capture_fishing_scene.gd -- --skip-title --nosave
##
## 两个开关都必须给：`--skip-title` 关掉「SEA / 开始游戏」标题层；
## `--nosave` 让 main 不读用户存档 —— 读档在 `_ready` 里是异步 await 的，
## 本工具的布置（时钟、船位）一旦跑在它前面就会被存档覆盖成夜间/家门口。

var main: Node
var economy: Node
var checks := 0
var failures := 0


func _init() -> void:
	call_deferred("run")


func check(value: bool, label: String) -> void:
	checks += 1
	print("[fishing-scene] ", "PASS " if value else "FAIL ", label)
	if not value:
		failures += 1


func shot(label: String) -> Image:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png("res://outputs/fishing-scene-" + label + ".png")
	return img


## 推帧：规则 tick + 表现采样 + 水面时间同步。
## 水面必须跟着推进（`update_surface`）—— 涟漪槽位按 `time` 算年龄，不推就永远是刚发出的样子。
func push(frames: int, delta := 1.0 / 30.0) -> void:
	for _i in frames:
		economy.fishing.tick(delta)
		# 表现层跟着规则层采样。收竿后（_fishing_engaged 为假）不再采样，
		# 否则 retire() 之后竿又被摆出来。
		if main._fishing_engaged:
			main.fishing_action.sample(main.player, delta)
		main._t += delta
		if main.water_node.has_method("update_surface"):
			main.water_node.update_surface(main._t, main.boat, main.cam.target)


func run() -> void:
	check(DisplayServer.get_name() != "headless", "real renderer required")
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	root.size = Vector2i(1440, 900)
	root.content_scale_size = Vector2i(1440, 900)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on = false
	main.set_process(false)
	main.props.set_process(false)
	main.boat.set_process(false)
	main.interactor.set_process(false)
	economy = root.get_node("Economy")
	economy.set_process(false)
	main.world_clock.paused = true
	main.world_clock.from_dict({"day": 1, "seconds": 9 * 3600, "day_length": 1200})
	main.daylight_rig.apply(9)
	# 标题层靠命令行 `-- --skip-title` 关掉（main.gd 读的引擎用户参数）——
	# 不要自己调 `_resume_after_avatar_or_title()`：那条路径会用 world_clock 重刷光照，
	# 本工具把时钟暂停在上午 9 点，被它一刷就变夜间了。
	check(not main._title_active, "标题层未启动（--skip-title）")
	main.cam.follow_enabled = false
	main.cam.suspend_follow()

	# 开阔水面：离家远一点，保证落水点四周都是水。
	main.boat.place_at(Vector3(220, 1.12, 220), 0.0)
	main.props.sync_population(main.world_clock.query(), Vector3(220, 1.12, 220))
	for i in 6:
		await process_frame
	# 人上船必须等场景走完几帧再摆 —— restore_pose 走的是 board.execute，
	# 船与角色的挂接关系要一帧才建立（test_fishing 的 boat_pose 也是同一顺序）。
	main.actor_controller.restore_pose({"mode": 1})
	for i in 4:
		await process_frame
	check(main.actor_controller.mode() == 1, "角色在船上")
	# restore_pose 走 board.execute，会 notify("回到船上") —— 那是「玩家从水里回船」的提示，
	# 正式玩法里玩家早就在船上，看不到它。抓图要目检钓鱼反馈本身，先把它清掉。
	main.hud.toast("")

	# 正式机位：跟随相机默认的约 38° 俯视。稍微拉近到 16 m，看得清竿与线，
	# 但仍远到能判断「在正式距离下读不读得出」。
	main.cam.target = main.player.global_position + Vector3(0.0, 0.9, -1.2)
	main.cam.distance = 16.0
	main.cam.orbit_dir = Vector3(-0.42, 0.72, -0.55)
	main.cam.refresh()

	var reason: String = main._start_fishing({})
	check(reason == "", "抛竿入口可用（%s）" % reason)
	if reason != "":
		_finish()
		return

	# 一竿连续推进：抛竿 1.35 秒（0.52 处出手，浮漂飞 0.62 秒）→ 等待 → 咬钩 → 提竿 → 举鱼。
	# 中途不能 cancel —— resolved 会触发主场景收竿，_fishing_engaged 变假后表现层不再采样。
	_push_to("casting", 0.20)
	await shot("01-cast-windup")
	_push_to("casting", 0.46)
	await shot("02-cast-whip")
	_push_to("casting", 0.66)
	await shot("03-cast-follow")
	# 浮漂还在空中：出手在 0.52、飞行 0.62 秒（占抛竿进度的 0.46），所以落水在 0.98。
	_push_to("casting", 0.80)
	await shot("04-flight")
	_push_to("casting", 1.0)
	check(str(economy.fishing.phase) == "waiting", "抛竿结束进入等待")
	# 落水后的前几帧：水花还在飞。
	push(4)
	await shot("05-splash")
	push(10)
	await shot("06-waiting-early")
	var guard := 0
	while str(economy.fishing.phase) == "waiting" and economy.fishing.progress() < 0.80 and guard < 600:
		push(1)
		guard += 1
	await shot("07-waiting-shadow")

	guard = 0
	while str(economy.fishing.phase) != "biting" and guard < 600:
		push(1)
		guard += 1
	check(str(economy.fishing.phase) == "biting", "走到咬钩")
	push(6)
	await shot("08-bite")

	# 提竿：出水那一下（landing 0.30）与举鱼。
	economy.fishing.strike()
	guard = 0
	while economy.fishing.progress() < 0.30 and guard < 300:
		push(1)
		guard += 1
	await shot("09-emerge")
	guard = 0
	while economy.fishing.progress() < 0.66 and guard < 300:
		push(1)
		guard += 1
	await shot("10-rise")
	guard = 0
	while str(economy.fishing.phase) != "done" and guard < 400:
		push(1)
		guard += 1
	check(str(economy.fishing.phase) == "done", "走到结算")
	push(20)
	await shot("11-show")
	# 举鱼那一帧必须真的有一条鱼挂在竿梢下：截图目检太粗（鱼可能小到几个像素、
	# 也可能被人物挡住），这里直接读运行时的节点状态与尺寸，把「看不到」的原因落到数值上。
	var rig_catch: Node3D = main.fishing_rig.catch
	check(rig_catch != null and rig_catch.visible, "举鱼期渔获节点可见")
	if rig_catch != null:
		# 世界尺寸要量真实包围盒，不是 `global_basis.z.length()` ——
		# 那个是节点缩放系数（place_catch 用 basis.scaled(catch.scale)），不是鱼的米数。
		var box := AABB()
		var first := true
		for mesh in rig_catch.find_children("*", "MeshInstance3D", true, false):
			var child_box: AABB = (mesh as MeshInstance3D).global_transform * (mesh as MeshInstance3D).get_aabb()
			box = child_box if first else box.merge(child_box)
			first = false
		var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
		print("[fishing-scene] catch item=%s length=%.1fcm world_span=%.3fm box=%s pos=%s tip=%s" % [
			main.fishing_rig.catch_item(), main.fishing_rig._catch_length, longest,
			str(box.size), str(rig_catch.global_position), str(main.fishing_rig.tip_position())])
		check(longest >= 0.25 and longest <= 1.0, "渔获世界尺寸在可读范围内（%.2f m）" % longest)
		check(rig_catch.global_position.y < main.fishing_rig.tip_position().y,
			"渔获挂在竿梢下方（鱼嘴在竿梢下 %.2f m）" % (main.fishing_rig.tip_position().y - rig_catch.global_position.y))
		check(rig_catch.global_position.distance_to(main.player.global_position) < 2.5,
			"渔获离人物足够近（%.2f m）" % rig_catch.global_position.distance_to(main.player.global_position))
		# 屏幕坐标：目检时按这个位置裁图，别靠猜。
		var screen: Vector2 = main.cam.unproject_position(rig_catch.global_position)
		print("[fishing-scene] catch screen=%s (viewport %s)" % [str(screen), str(root.size)])
		# 近景机位：正式距离下鱼只剩一个色块，造型对不对要拉近看。
		# 不能改 main.cam.distance —— 跟随相机的手动距离被钳在 13.82–29 m（用户拍板的
		# 正式机位范围），设 3.2 会被拉回下限。这里另起一台临时相机，只用于这一次抓图。
		var closeup := Camera3D.new()
		closeup.fov = 40.0
		root.add_child(closeup)
		var focus := rig_catch.global_position
		closeup.global_position = focus + Vector3(-1.5, 0.9, -2.0)
		closeup.look_at(focus, Vector3.UP)
		closeup.make_current()
		await shot("12-catch-closeup")
		closeup.queue_free()
	_finish()


## 推进到「当前阶段」的指定进度。阶段一旦切换就停 —— 跨阶段后 progress() 会归零，
## 不设这道闸会一路推过整个阶段，把后面的图全拍在错误的时刻。
func _push_to(phase: String, progress: float) -> void:
	var guard := 0
	while str(economy.fishing.phase) == phase and economy.fishing.progress() < progress and guard < 600:
		push(1)
		guard += 1


func _finish() -> void:
	print("[fishing-scene] %d checks, %d failures" % [checks, failures])
	if is_instance_valid(main):
		main.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
