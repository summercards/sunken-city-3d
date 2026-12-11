extends SceneTree
## 鱼类图鉴的实机目检：打开笔记 → 鱼类页 → 逐页拍照。
##
## 为什么需要它：图鉴是本轮（2026-12-09）新增的页面，80 种鱼只有程序化图标。
## 「格子非空」「节点存在」这类断言都测不出图标有没有真的画出来 ——
## 上一轮就是把绘制绑在 Button 子类里，图鉴页拿不到，断言全绿但页面是空白图标。
## 所以这里除了拍照，还要读每个格子图标的真实绘制状态。
##
## 走真实渲染路径（不带 --headless），不读不写任何用户存档。
## 用法：
##   Godot --path godot --resolution 1600x1000 \
##     --script res://tools/capture_fish_codex.gd -- --skip-title --nosave

const FishCatalog = preload("res://src/fishing/fish_catalog.gd")

var main: Node
var economy: Node
var checks := 0
var failures := 0


func _init() -> void:
	call_deferred("run")


func check(value: bool, label: String) -> void:
	checks += 1
	print("[fish-codex] ", "PASS " if value else "FAIL ", label)
	if not value:
		failures += 1


func shot(label: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://outputs/fish-codex-" + label + ".png")


func run() -> void:
	check(DisplayServer.get_name() != "headless", "real renderer required")
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	root.size = Vector2i(1600, 1000)
	root.content_scale_size = Vector2i(1600, 1000)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on = false
	main.set_process(false)
	main.props.set_process(false)
	main.boat.set_process(false)
	main.interactor.set_process(false)
	main.cam.set_process(false)
	main.cam.follow_enabled = false
	economy = root.get_node("Economy")
	economy.set_process(false)
	main.world_clock.paused = true
	main.world_clock.from_dict({"day": 1, "seconds": 9 * 3600, "day_length": 1200})
	main.daylight_rig.apply(9)
	for i in 4:
		await process_frame

	# 先让图鉴里有一条真记录，否则整页都是「？？？」，看不出已钓到的条目长什么样。
	var fishing = economy.fishing
	var some := FishCatalog.roll(RandomNumberGenerator.new(), {"habitat": "sea", "month": 1, "hour": 9.0})
	check(some != "", "能按 1 月上午 9 点的开阔海面 roll 出一条鱼（%s）" % some)
	if some != "":
		var specimen: Dictionary = FishCatalog.roll_specimen(some, RandomNumberGenerator.new())
		fishing.records[some] = {
			"count": 3,
			"best_length_cm": float(specimen.get("length_cm", 0.0)),
			"best_weight_g": float(specimen.get("weight_g", 0.0)),
		}

	main.hud._toast_left = 0.0
	main.hud._toast_box.hide()
	var note: Control = main.hud.notebook
	note.show()
	note.show_category("fish")
	for i in 4:
		await process_frame

	check(note.category == "fish", "笔记切到鱼类分类")
	var total: int = note.entries.size()
	check(total == 80, "图鉴列出全部 80 种（实测 %d）" % total)
	check(note.page_count() == ceili(80.0 / 6.0), "按每页 6 条分页（%d 页）" % note.page_count())

	# 逐页拍照 + 读每格的图标绘制状态。
	var blank: Array = []
	var wrong_silhouette: Array = []
	var pages: int = note.page_count()
	for page in pages:
		note.page = page
		note.refresh()
		for i in 4:
			await process_frame
		await shot("p%02d" % (page + 1))
		for tile in note.cards:
			if not tile.visible:
				continue
			# 图标宿主是 IconTile（TextureRect 子类），认 `kind` 属性而不是位置 ——
			# 格子里的 TextureRect 不止一个，按顺序取第一个会取错。
			var icon: TextureRect = null
			for node in tile.find_children("*", "TextureRect", true, false):
				var candidate := node as TextureRect
				if candidate != null and candidate.get("kind") != null:
					icon = candidate
					break
			if icon == null:
				blank.append(str(tile.get_meta("entry_id", "?")) + " 无图标节点")
				continue
			# 贴图与程序化自绘二选一：两者都没有才是空白。
			if icon.texture == null and str(icon.get("kind")) == "":
				blank.append(str(tile.get_meta("entry_id", "?")) + " 空白")
			# 剪影标志要真的传到宿主上：未钓到的条目只给体型、不给花色。
			var entry_id := str(tile.get_meta("entry_id", ""))
			var want_silhouette := entry_id != "fish/" + some
			if bool(icon.get("silhouette")) != want_silhouette:
				wrong_silhouette.append("%s 剪影=%s" % [entry_id, str(icon.get("silhouette"))])
	check(blank.is_empty(), "图鉴格子图标都非空（%s）" % str(blank.slice(0, 6)))
	check(wrong_silhouette.is_empty(), "未钓到的格子走剪影、已钓到的走彩色（%s）" % str(wrong_silhouette.slice(0, 6)))

	# 详情页：已钓到的那条要有「最大体长 / 最大克数」与出没条件。
	if some != "":
		for i in note.entries.size():
			if str(note.entries[i].id) == "fish/" + some:
				note.page = i / 6
				note.selected = str(note.entries[i].id)
				note.refresh()
				break
		for i in 4:
			await process_frame
		await shot("detail-caught")
		check(note.detail_facts.text.contains("最大体长"), "已钓到：详情有最大体长（%s）" % note.detail_facts.text)
		check(note.detail_facts.text.contains("最大克数"), "已钓到：详情有最大克数")
		check(note.detail_title.text != "？？？", "已钓到：标题是鱼名（%s）" % note.detail_title.text)

	# 未钓到的那条：标题是「？？？」，且不给精确体长范围（不剧透）。
	note.page = 0
	note.selected = ""
	note.refresh()
	for i in 4:
		await process_frame
	var unknown := 0
	for row in note.entries:
		if str(row.title) == "？？？":
			unknown += 1
			check(not str(row.body).contains("厘米"), "未钓到：正文不剧透体长范围（%s）" % str(row.id))
	check(unknown == 79, "未钓到的 79 种显示为「？？？」（实测 %d）" % unknown)

	# 分类按钮：5 个分类时宽度现算，不挤出面板。
	var widths: Array = []
	for id in note.categories:
		widths.append(int(note.categories[id].size.x))
	check(widths.size() == 5 and widths.all(func(w: int) -> bool: return w == 192),
		"5 个分类按钮各 192 px（实测 %s）" % str(widths))

	print("[fish-codex] %d checks, %d failures" % [checks, failures])
	if is_instance_valid(main):
		main.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
