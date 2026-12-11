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
##
## 钓点是**流式随机生成**的（`ocean_enabled` 后由 `sync_population` 按船所在格生成），
## 所以「船旁 9 m 内有没有鱼影」是碰运气 —— 本工具必须自己找一片真实生成的钓点、
## 把船停到它旁边，不能指望原地恰好有（HEAD 上就是这一条红着）。

const RigScript = preload("res://src/fishing/fishing_rig.gd")

var main: Node
var economy: Node
var checks := 0
var failures := 0
## 结算结果快照（见 `_on_resolved`）。
var _seen_result: Dictionary = {}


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
	# 流式生成的钓点是随机的：船旁 9 m 内**碰巧**有鱼影才抛得出去。
	# 这里主动找一片真实生成的钓点，把船停到它旁边 —— 本工具测的是「一竿的表现」，
	# 不是「运气」。四个方向逐个试，挑第一个落水点确实是开阔水面的。
	var school: Dictionary = main.props.nearest_school(Vector3(220, 1.12, 220), 500.0)
	check(not school.is_empty(), "附近有真实生成的钓点（实测 %d 个）" % main.props.schools.size())
	if school.is_empty():
		_finish()
		return
	var school_base: Vector3 = school.get("base")
	var parked := false
	# 逐个方向试：既要人在船上，也要「落水点确实是开阔水面」且船心在钓点 9 m 内。
	for offset in [Vector3(6.0, 0.0, 0.0), Vector3(-6.0, 0.0, 0.0), Vector3(0.0, 0.0, 6.0), Vector3(0.0, 0.0, -6.0),
			Vector3(4.0, 0.0, 4.0), Vector3(-4.0, 0.0, -4.0), Vector3(4.0, 0.0, -4.0), Vector3(-4.0, 0.0, 4.0)]:
		main.boat.place_at(school_base + offset, 0.0)
		# 人上船必须等场景走完几帧再摆 —— restore_pose 走的是 board.execute，
		# 船与角色的挂接关系要一帧才建立（test_fishing 的 boat_pose 也是同一顺序）。
		main.actor_controller.restore_pose({"mode": 1})
		for i in 4:
			await process_frame
		if main.actor_controller.mode() != 1 or main._fishing_anchor() == Vector3.INF:
			continue
		if not main.props.nearest_school(main.boat.global_position, main.props.FISH_PICKUP_RADIUS).is_empty():
			parked = true
			break
	check(parked, "船停在钓点旁且落水点是开阔水面（船心离鱼影 %.1f m）"
		% Vector2(school_base.x - main.boat.global_position.x, school_base.z - main.boat.global_position.z).length())
	if not parked:
		_finish()
		return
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
	# 鱼情 0 潜伏：水里**什么都没有**（2026-12-11 用户要求「不要一下杆就有鱼跑过来」）。
	push(10)
	await shot("06-lurk-empty")
	check(str(economy.fishing.mood()) == "lurk" and not main.fishing_rig.shadow.visible,
		"落水后先是潜伏，水里没有鱼影")
	# 鱼情 1 游过：鱼影从远处游来。
	var guard := 0
	while str(economy.fishing.mood()) == "lurk" and guard < 900:
		push(1)
		guard += 1
	push(6)
	await shot("07-pass-shadow")
	check(str(economy.fishing.mood()) == "pass" and main.fishing_rig.shadow.visible,
		"潜伏结束：鱼影出现并游向浮漂")
	# 鱼情 2 探饵：凑到漂边一下一下地试。
	guard = 0
	while str(economy.fishing.mood()) == "pass" and guard < 900:
		push(1)
		guard += 1
	push(5)
	await shot("08-nibble")
	check(str(economy.fishing.mood()) == "nibble" and economy.fishing.nibbles_left() >= 1,
		"游过之后进入探饵（还剩 %d 次轻点）" % economy.fishing.nibbles_left())
	# 鱼情 3 咬饵。硬上限 30 秒：这里给 1500 帧 = 50 秒，够慢节奏走完。
	guard = 0
	while str(economy.fishing.phase) != "biting" and guard < 1500:
		push(1)
		guard += 1
	check(str(economy.fishing.phase) == "biting", "走到咬钩")
	push(6)
	await shot("09-bite")

	# 提竿：出水那一下（landing 0.30）与举鱼。
	economy.fishing.strike()
	guard = 0
	while economy.fishing.progress() < 0.30 and guard < 300:
		push(1)
		guard += 1
	await shot("10-emerge")
	guard = 0
	while economy.fishing.progress() < 0.66 and guard < 300:
		push(1)
		guard += 1
	await shot("11-rise")
	# 举鱼（landing 0.66 → 1.0）：线放长、鱼从竿梢下往身侧落。
	#
	# 「鱼挂在线上」只能在**这一格**验：`_place_catch` 的 `pull` 从 0 起步，鱼嘴此刻严格在
	# 竿梢正下方 HANG_DROP 处；一进 hold 鱼就换到左手、竿也收起来了，再查「挂在竿梢下」
	# 必然不成立 —— 那是用户 2026-12-10 拍板的「上来后收起鱼竿，单手拿着鱼」。
	var rig_catch: Node3D = main.fishing_rig.catch
	check(rig_catch != null and rig_catch.visible, "提竿到位时渔获节点可见")
	if rig_catch == null:
		_finish()
		return
	check(rig_catch.global_position.y < main.fishing_rig.tip_position().y,
		"渔获挂在竿梢下方（鱼嘴在竿梢下 %.2f m）" % (main.fishing_rig.tip_position().y - rig_catch.global_position.y))
	check(not main.fishing_rig.is_held(), "提竿到位时竿与线还在（尚未换成单手拿鱼）")

	guard = 0
	while str(economy.fishing.phase) == "landing" and guard < 400:
		push(1)
		guard += 1
	check(str(economy.fishing.phase) == "hold", "提竿结束进入举鱼待选")
	# 收竿过渡 STOW_SECONDS = 0.35 秒（约 11 帧），等它走完竿才真的收起来。
	push(20)
	await shot("12-show")
	check(main.fishing_rig.is_held(), "举鱼期已换成单手拿鱼（竿与线收起）")
	# 举鱼那一帧必须真的有一条鱼在手上：截图目检太粗（鱼可能小到几个像素、
	# 也可能被人物挡住），这里直接读运行时的节点状态与尺寸，把「看不到」的原因落到数值上。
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
	# 2026-12-11 换模型后体长归一 1.0 m：展示尺寸 = 节点缩放 × 1.0，必须与体长档位对得上。
	# 世界包围盒会被举鱼姿势转斜而略涨，所以只比节点缩放（精确），包围盒只查可读范围。
	var expect_span := RigScript._display_span(main.fishing_rig._catch_length)
	check(absf(rig_catch.scale.x - expect_span) < 0.001,
		"渔获缩放 = 体长档位（%.1f cm → %.3f m）" % [main.fishing_rig._catch_length, expect_span])
	check(longest >= 0.25 and longest <= RigScript.CATCH_SPAN_MAX * 1.35,
		"渔获世界尺寸在可读范围内（%.2f m，上限 %.2f m 的包围盒余量内）"
		% [longest, RigScript.CATCH_SPAN_MAX])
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
	await shot("13-catch-closeup")
	# 鱼身中心在嘴后方约半个体长处（挂点把模型原点挪到了嘴上）。
	var side := rig_catch.global_basis.x.normalized()
	var spine := rig_catch.global_basis.z.normalized()
	var mid := focus + spine * 0.46 * expect_span
	# 鱼的两个侧面各拍一张：眼睛 / 鳍 / 背腹渐变只有正对侧面才看得全。
	# 2026-12-11 第一版近景从斜后方拍，整条鱼读成一片纯色 —— 分不清是「配色太接近」
	# 还是「那一面本来就没什么可看的」，所以正侧面必须单独拍。
	closeup.global_position = mid + side * 1.6 + Vector3.UP * 0.25
	closeup.look_at(mid, Vector3.UP)
	await shot("14-catch-side-a")
	closeup.global_position = mid - side * 1.6 + Vector3.UP * 0.25
	closeup.look_at(mid, Vector3.UP)
	await shot("15-catch-side-b")
	print("[fishing-scene] catch basis x=%s z=%s mid=%s side=%s" % [
		str(side), str(spine), str(mid), str(side)])
	closeup.queue_free()

	# 举鱼期规则层**不自动超时**（用户拍板「一直等玩家选」），所以这里必须显式选一次才
	# 走得到结算 —— 工具不能干等。选「放生」：不进背包、不扣体力，抓图不该改玩家存档。
	#
	# ⚠️ 结算结果必须在 `release()` **之前**挂好监听：`release()` 同步发 `resolved`，
	# 主场景当场 `_end_fishing()` → `Economy.fishing.reset()`，规则层直接回到 idle、
	# `result()` 也被清空 —— 事后再读 phase / result 必然读不到。
	# ⚠️ 回调必须写成员函数而不是 lambda 赋值局部变量：GDScript 的 lambda **按值捕获**
	# 局部变量，`seen = r` 只改 lambda 自己那份副本，外面读到的还是空字典。
	_seen_result = {}
	economy.fishing.resolved.connect(_on_resolved, CONNECT_ONE_SHOT)
	check(economy.fishing.release(), "举鱼期选「放生」被规则层接受")
	check(str(_seen_result.get("reason", "")) == "released", "结算是放生（未改存档）")
	check(not economy.fishing.is_active(), "这一竿已结束（规则层回到空闲）")
	check(not main._fishing_engaged, "主场景已收竿")
	_finish()


func _on_resolved(result: Dictionary) -> void:
	_seen_result = result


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
