extends SceneTree
## 严格遵守游戏内真实摄像机规则的「不同时间段抬头看天空」实机录屏脚本。
##
## 硬约束（不脱离任何游戏相机规则）：
##   · 镜头沿用主场景 `OrbitCam` 的真实 `surface_profile`（`vertical_fov = 46°`）、
##     真实 `pitch_min_deg = 22.0°`（玩家鼠标右键能抬到的最低合法俯角）、
##     真实 `zoom_min..zoom_max`（13.82–29.0 m）、真实 `far = 1600 m`；
##   · 全程保持 `cam.orbit()` / `cam._keep_pitch_valid()` 合法约束，不解锁俯角、
##     不篡改 FOV、不隐藏场景物体；
##   · 时段按真实游戏一天流转：清晨(06:00) → 上午(09:30) → 正午(13:00) →
##     下午(15:30) → 黄昏(17:30) → 暮色(18:35) → 深夜(22:00)，每个时段停留并伴随
##     缓慢水平环视与真实云层漂移 + 海浪动画，同时左上角挂极简时间戳角标便于对照。
##
## 用法（需图形上下文，不可 --headless）：
##   mkdir -p /tmp/sea_sky_reel/frames
##   /Applications/Godot.app/Contents/MacOS/Godot --path godot --resolution 1600x900 \
##     --fixed-fps 30 --write-movie /tmp/sea_sky_reel/frames/frame.png \
##     --script res://tools/record_sky_daycycle.gd

const FPS := 30
const WARMUP_FRAMES := 24
## 每段停留 + 过渡总时长：28 秒（840 帧 @30fps）
const RECORD_FRAMES := 840

var main: Node
var cam: OrbitCam
var overlay_layer: CanvasLayer
var time_label: Label
var sub_label: Label

# 关键时间段曲线：[相对秒, 游戏内小时, 中文段名]
const SCHEDULE := [
	[0.0,   5.85, "清晨 · 破晓"],
	[4.2,   6.25, "清晨 · 晨霞"],
	[7.2,   9.30, "上午 · 晴空"],
	[11.2,  9.80, "上午 · 晴空"],
	[13.8, 12.80, "正午 · 烈日"],
	[16.8, 13.40, "正午 · 烈日"],
	[19.2, 17.15, "黄昏 · 晚霞"],
	[22.4, 17.95, "黄昏 · 落日"],
	[24.4, 19.30, "入夜 · 星起"],
	[28.0, 22.00, "深夜 · 星空"],
]


func _init() -> void:
	call_deferred("run")


func _hide_game_ui() -> void:
	for layer in root.find_children("*", "CanvasLayer", true, false):
		if layer == overlay_layer:
			continue
		(layer as CanvasLayer).visible = false
	if main.get("start_screen") != null:
		main.start_screen.visible = false
		main.start_screen.process_mode = Node.PROCESS_MODE_DISABLED
	main._title_active = false
	if main.get("hud") != null:
		main.hud.visible = false


func _build_overlay() -> void:
	overlay_layer = CanvasLayer.new()
	overlay_layer.layer = 100
	root.add_child(overlay_layer)

	var panel := PanelContainer.new()
	# 放在左下角，完全不遮挡画面最顶部露出的海平线、天空与云层
	panel.position = Vector2(28, 804)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.11, 0.18, 0.56)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	overlay_layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)

	var font: Font = preload("res://src/ui/ui_font.gd").make(PackedStringArray(["Hiragino Sans GB", "PingFang SC", "Heiti SC", "Microsoft YaHei", "Helvetica Neue"]))
	time_label = Label.new()
	time_label.add_theme_font_size_override("font_size", 24)
	time_label.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0, 0.96))
	if font != null:
		time_label.add_theme_font_override("font", font)
	vbox.add_child(time_label)

	sub_label = Label.new()
	sub_label.add_theme_font_size_override("font_size", 13)
	sub_label.add_theme_color_override("font_color", Color(0.78, 0.89, 0.96, 0.88))
	if font != null:
		sub_label.add_theme_font_override("font", font)
	vbox.add_child(sub_label)


func _sample_schedule(sec: float) -> Dictionary:
	for i in range(SCHEDULE.size() - 1):
		var a: Array = SCHEDULE[i]
		var b: Array = SCHEDULE[i + 1]
		if sec <= float(b[0]) or i == SCHEDULE.size() - 2:
			var span := maxf(float(b[0]) - float(a[0]), 0.001)
			var t := clampf((sec - float(a[0])) / span, 0.0, 1.0)
			var sm := t * t * (3.0 - 2.0 * t)
			var hr := lerpf(float(a[1]), float(b[1]), sm)
			var tag: String = String(a[2]) if t < 0.55 else String(b[2])
			return {"hour": hr, "tag": tag}
	return {"hour": 10.0, "tag": "上午"}


func _format_hour(h: float) -> String:
	var wrapped := fposmod(h, 24.0)
	var hh := int(floor(wrapped))
	var mm := int(floor((wrapped - float(hh)) * 60.0))
	return "%02d:%02d" % [hh, mm]


func _set_legal_camera(yaw_deg: float, pitch_deg: float, dist: float) -> void:
	# 严格走 OrbitCam 合法范围：
	#   pitch >= cam.pitch_low() (22.0°)，distance ∈ [zoom_min, zoom_max] (13.82..29.0)
	var legal_pitch := clampf(pitch_deg, cam.pitch_low(), cam.pitch_high())
	var legal_dist := clampf(dist, cam.zoom_min, cam.zoom_max)
	var pr := deg_to_rad(legal_pitch)
	var yr := deg_to_rad(yaw_deg)
	cam.dir = Vector3(sin(yr) * cos(pr), sin(pr), cos(yr) * cos(pr)).normalized()
	cam._keep_pitch_valid()
	cam.distance = legal_dist
	cam._cur_distance = legal_dist
	cam._apply()


func run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main._autosave_on = false
	cam = main.cam as OrbitCam
	if main.get("world_clock") != null:
		main.world_clock.paused = true

	_build_overlay()
	_hide_game_ui()

	# 预热：等待岸线距离图、场景与渲染管线稳定
	for i in WARMUP_FRAMES:
		await process_frame

	# 正常退出标题界面（恢复游戏真实室外镜头：surface_profile FOV=46°、process_mode 正常、
	# 真正解除标题 31° 锁定镜头）。
	if main.get("_title_active"):
		if main.get("title_camera") != null:
			main.title_camera.finish(cam)
		if main.has_method("_resume_after_avatar_or_title"):
			main._resume_after_avatar_or_title()
	for i in 4:
		await process_frame

	# 停用自动跟随以便缓慢水平环视，但不改任何俯角上限/FOV/far/缩放规则
	cam.suspend_follow()
	cam.refresh()
	# 保持在游戏开局焦点位置（家园中心），不飞到海面外
	var anchor: Vector3 = cam._cur_target
	cam.target = anchor
	cam._cur_target = anchor

	# 确认并打印游戏内真实相机约束（正常游玩为 fov=46.0, pitch_low=22.0, zoom=[13.82,29.00]）
	print("[sky-reel] legal_camera fov=%.1f pitch_low=%.1f zoom=[%.2f,%.2f] far=%.1f" % [
		cam.fov, cam.pitch_low(), cam.zoom_min, cam.zoom_max, cam.far])

	# 初始机位：游戏内合法最低俯角 22.0°（玩家右键抬起头看到最多天空的合法角度），
	# 距离取游戏合法最远缩放 zoom_max (29.0 m)
	# 方位角选在家园正对开阔远海的干净区间（-154° → -108°），避开近景电线杆遮挡，
	# 顶部稳定露出完整海平线、清透天空与远海厚积云群
	var start_yaw := -154.0
	var end_yaw := -108.0
	_set_legal_camera(start_yaw, cam.pitch_low(), cam.zoom_max)

	# 逐帧录制 840 帧（28 秒 @30fps）：
	#   · 前 1.8 秒：模拟玩家从默认 38° 俯角平滑右键抬头到合法下限 22.0°，
	#     直观展示「游戏内视角抬起看到天空」的真实操作体验；
	#   · 随后 26.2 秒：保持在 22.0° 合法抬头视角缓慢水平环视（-132° → -68°），
	#     遍历清晨 → 上午 → 正午 → 黄昏 → 入夜 → 深夜星空全天变化。
	for f in RECORD_FRAMES:
		var sec := float(f) / float(FPS)
		var info := _sample_schedule(sec)
		var hr: float = float(info.hour)
		var tag: String = String(info.tag)

		# 驱动真实游戏时钟与昼夜装置
		if main.get("world_clock") != null:
			main.world_clock.seconds = hr * 3600.0
		if main.get("daylight_rig") != null:
			main.daylight_rig.apply(hr)

		# 抬头动作（0..1.8s: 36° → 22.0° 合法下限；之后稳停在 22.0° 合法抬头角）
		var tilt_t := clampf(sec / 1.8, 0.0, 1.0)
		var tilt_s := tilt_t * tilt_t * (3.0 - 2.0 * tilt_t)
		var pitch := lerpf(36.0, cam.pitch_low(), tilt_s)

		# 缓慢水平环视，展示 360° 远海厚积云群的立体感与实时法线光影变化
		var pan_t := clampf(sec / (float(RECORD_FRAMES) / float(FPS)), 0.0, 1.0)
		var yaw := lerpf(start_yaw, end_yaw, pan_t)

		cam.target = anchor
		cam._cur_target = anchor
		_set_legal_camera(yaw, pitch, cam.zoom_max)

		# 更新左上角简洁信息条
		time_label.text = "%s  %s" % [_format_hour(hr), tag]
		sub_label.text = "游戏内合法机位 · 俯角 %.1f° · FOV %.0f° · 视距 %.0fm" % [
			rad_to_deg(asin(cam.dir.y)), cam.fov, cam._cur_distance]

		_hide_game_ui()
		await process_frame

	print("[sky-reel] complete frames=%d" % RECORD_FRAMES)
	main.queue_free()
	await process_frame
	quit(0)
