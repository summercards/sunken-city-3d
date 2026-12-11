extends CanvasLayer
class_name InteractPrompt
## 交互提示：只显示「当前焦点」这一件事。
##
## 旧做法是把每个可点目标都投影到屏幕上（DOM 图标墙），屏幕越挤越难看清。
## 现在世界里只有物件本身，焦点由 Interactor 决定，这里只负责把它说清楚：
##   [E]  采集 · 瓶盖        ▓▓▓▓░░░░

const UiFontLib = preload("res://src/ui/ui_font.gd")
const HINT_COLOR := Color("#354c57")
const BLOCK_COLOR := Color("#995d3d")
const KEY_BG := Color(0.06, 0.30, 0.36, 0.92)
const PANEL_BG := Color(0.03, 0.12, 0.20, 0.74)

var enabled := true
signal action_requested
## 没有交互焦点时也能说的一句话（上船/上岸，SEA-INTERACT-R13）。
## 由 Main 每帧写；这里只负责在「焦点为空」时把它画出来，不判断条件。
var shortcut := ""
## A nearby but unsafe berth can explain why without displaying an E action.
var unavailable_hint := ""
## 只画键位徽标：不画底板、不画文字、不画进度条。
##
## 2026-12-09 用户要求钓鱼时「屏幕上只要有 e 快捷键提醒就好了」。钓鱼的反馈交给
## 水花 / 浮漂 / 鱼影这些世界里的东西，UI 上只留一个 E 字样 —— 底板和文案会把
## 画面下半幅挡掉，正好压住落水点。
var badge_only := false
var _panel: PanelContainer
var _box: VBoxContainer
var _badge: PanelContainer
var _key_label: Button
var _text: Label
var _bar: ProgressBar
var _fill: StyleBoxFlat
var _font: Font
var _blocked_left := 0.0
var _last_text := ""
var _finish_left := 0.0
## badge_only 下徽标放在屏幕底部偏上一点（贴底会被「视野 %」徽标压住）。
const BADGE_ONLY_BOTTOM := -78
## badge_only 下那块面板收成多宽多高（像素）。
##
## 2026-12-10 用户反馈「按 e 的那个对话框太大了，做成小的按钮图标即可」。
## 完整面板是 490×88（`island_presenters` 还会再撑到 720×110），外加一张奶油色的
## 「纸」把整个屏幕下半幅横成一条。徽标模式下把面板收成一个小方块，
## 纸由 `paper_hidden` 撤掉，屏幕上只剩一个 40 px 左右的圆角 E 键。
const BADGE_ONLY_SIZE := 64.0
## badge_only 的键位字号。完整面板里是 12 px（小字配长文案），徽标里没有文案可配，
## 26 px 才读得出「按 E」。
const BADGE_ONLY_FONT := 26
## 当前是否处于徽标布局。用来「进入时记下完整布局、退出时原样还原」——
## 完整布局的偏移量由 `island_presenters` 在 attach 时改过（±360 / -205~-95），
## 这里不能写死成自己的初值。
var _badge_applied := false
var _full_left := -245.0
var _full_top := -252.0
var _full_right := 245.0
var _full_bottom := -164.0

## 主动切换焦点时立刻显示新目标，不让上一格的拒绝/成功提示遮住当前选择。
func focus_changed(_spot: Node3D) -> void:
	_finish_left = 0.0
	_blocked_left = 0.0
	_last_text = ""

func celebrate() -> void:
	if not enabled: return
	_finish_left = 1.4
	visible = true
	_bar.value = 1.0
	_fill.bg_color = Color("#ffce75")
	_text.text = "完成啦！"
	_key_label.text = "好啦"
	_key_label.disabled = true
	load("res://src/ui/cozy_ui.gd").reveal(_panel)


func _ready() -> void:
	layer = 11
	_font = UiFontLib.make(PackedStringArray(["Hiragino Sans GB", "PingFang SC", "Heiti SC", "Microsoft YaHei", "Helvetica Neue"]))

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -245
	_panel.offset_right = 245
	# 抬高 14 px：底部的「视野 %」徽标贴在同一水平线上，原本两者的边只差 3 px，
	# 在 1280×800 下读起来像一条被劈成两半的横条。
	_panel.offset_top = -252
	_panel.offset_bottom = -164
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	_box = box

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)

	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", _badge_style())
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(badge)
	_badge = badge
	_key_label = Button.new()
	_key_label.focus_mode = Control.FOCUS_NONE
	_key_label.text = "操作"
	_key_label.add_theme_font_override("font",_font)
	_key_label.add_theme_font_size_override("font_size",12)
	_key_label.pressed.connect(func() -> void: action_requested.emit())
	badge.add_child(_key_label)

	_text = _label("", 13, HINT_COLOR)
	row.add_child(_text)

	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 18)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("background", _bar_bg())
	_fill = StyleBoxFlat.new()
	_fill.bg_color = Color(0.53, 0.95, 0.83, 0.95)
	_fill.corner_radius_top_left = 2
	_fill.corner_radius_top_right = 2
	_fill.corner_radius_bottom_left = 2
	_fill.corner_radius_bottom_right = 2
	_bar.add_theme_stylebox_override("fill", _fill)
	box.add_child(_bar)

	visible = false


func _process(delta: float) -> void:
	_finish_left = maxf(0.0,_finish_left-delta)
	if _blocked_left > 0.0:
		_blocked_left -= delta
		if _blocked_left <= 0.0 and _text != null:
			_text.add_theme_color_override("font_color", HINT_COLOR)
			_text.text = _last_text


## 每帧从 Interactor 同步显示状态。
func update_from(actor: Node) -> void:
	# 关掉时也要把徽标布局还原：下一次以完整面板出现时不能带着上一次的收窄尺寸。
	if not enabled or not badge_only:
		_restore_full_layout()
	if not enabled:
		visible = false
		return
	if badge_only:
		_apply_badge_only()
		return
	if _finish_left > 0.0: return
	_fill.bg_color = Color("#8edbb3")
	if shortcut != "" or actor == null or not actor.active or actor.target == null:
		# Main arbitrates the executable shortcut against any ordinary land focus.
		var hint := shortcut if shortcut != "" else unavailable_hint
		if hint != "":
			visible = true
			if _blocked_left <= 0.0:
				_text.add_theme_color_override("font_color", HINT_COLOR)
				_last_text = hint
				_text.text = hint
			_key_label.disabled = false
			_key_label.text = "E"
			_key_label.visible = shortcut != ""
			_bar.value = 0.0
			_bar.visible = false
			return
		if visible:
			visible = false
			_bar.value = 0.0
		return
	_key_label.visible = true
	if not visible:
		visible = true
	var spot: Node3D = actor.target
	if _blocked_left <= 0.0:
		_text.add_theme_color_override("font_color", HINT_COLOR)
		_last_text = spot.focus_text()
		if spot.is_in_group("farm_plots"): _last_text += "\n按住 E 操作 · Q / Shift+Q 切换附近地格"
		_text.text = _last_text
	_key_label.disabled = actor.progress()>0.0
	# 徽标只写「按哪个键」。以前这里写 `spot.verb`，于是画面上是
	# 「采集  采集 · 贝壳」—— 同一个词出现两次，还看不出要按 E。
	# 动词已经在 `focus_text()` 里了，这里只负责说清键位。
	_key_label.text = "进行中" if actor.progress()>0.0 else "E"
	_bar.value = actor.progress()
	_bar.visible = actor.progress() > 0.0


## 被规则挡住时短暂改色显示原因。
func flash_blocked(reason: String) -> void:
	if not enabled: return
	if _text == null:
		return
	if badge_only:
		# 只有徽标时没有文字可改色，闪一下徽标边框代替 —— 但不强行切回完整面板，
		# 那会把刚清掉的底板又弹回来。
		visible = true
		return
	visible = true
	_blocked_left = 1.6
	_text.add_theme_color_override("font_color", BLOCK_COLOR)
	_text.text = reason
	_bar.value = 0.0


## 只画徽标：整块面板收成一个小方块，文字与进度条收起，奶油色的「纸」撤掉。
##
## 2026-12-10 用户反馈「按 e 的那个对话框太大了，做成小的按钮图标即可」：
## 完整面板是 490×88（`island_presenters` 还会再撑到 720×110），外面还套一张奶油纸，
## 屏幕下半幅被横成一条。这里把面板收成 `BADGE_ONLY_SIZE` 见方、纸用
## `paper_hidden` 撤掉，屏幕上只剩一个圆角 E 键。
func _apply_badge_only() -> void:
	if not _badge_applied:
		# 完整布局的偏移量由 `island_presenters` 在 attach 时改过，这里不能写死初值 ——
		# 进入徽标前先记下当前值，退出时原样还原。
		_full_left = _panel.offset_left
		_full_top = _panel.offset_top
		_full_right = _panel.offset_right
		_full_bottom = _panel.offset_bottom
		_badge_applied = true
	_panel.add_theme_stylebox_override("panel", _ghost_style())
	_panel.set_meta("paper_hidden", true)
	_panel.offset_left = -BADGE_ONLY_SIZE * 0.5
	_panel.offset_right = BADGE_ONLY_SIZE * 0.5
	_panel.offset_top = BADGE_ONLY_BOTTOM - BADGE_ONLY_SIZE
	_panel.offset_bottom = BADGE_ONLY_BOTTOM
	_text.visible = false
	_bar.visible = false
	if _badge != null:
		_badge.add_theme_stylebox_override("panel", _badge_only_style())
	# 键位本身退成「只有一个字」：它自己那块默认的灰按钮底板留在里面，
	# 外面再套一个圆角键帽就成了「按钮里还有个按钮」。
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		_key_label.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_key_label.visible = true
	_key_label.disabled = false
	_key_label.text = "E"
	_key_label.add_theme_font_size_override("font_size", BADGE_ONLY_FONT)
	_key_label.add_theme_color_override("font_color", Color("#fff9e7"))
	if not visible:
		visible = true


## 从 badge_only 回到完整面板：位置、纸、键位字号与键位底板全部还原。
##
## 只在真的从徽标退出来时动一次（`_badge_applied`），不是每帧重刷 ——
## 完整布局归 `island_presenters` 与本文件 `_ready()` 管，反复覆盖会把别人的样式刷掉。
func _restore_full_layout() -> void:
	if not _badge_applied:
		return
	_badge_applied = false
	_panel.add_theme_stylebox_override("panel", _panel_style())
	_panel.set_meta("paper_hidden", false)
	_panel.offset_left = _full_left
	_panel.offset_top = _full_top
	_panel.offset_right = _full_right
	_panel.offset_bottom = _full_bottom
	_text.visible = true
	if _badge != null:
		_badge.add_theme_stylebox_override("panel", _badge_style())
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		_key_label.remove_theme_stylebox_override(state)
	_key_label.remove_theme_color_override("font_color")
	_key_label.add_theme_font_size_override("font_size", 12)


## badge_only 用的全透明底板：PanelContainer 仍然占位（保持锚点与居中），
## 但不再画任何东西，屏幕上就只剩一个徽标。内容边距归零，让徽标占满整个小方块。
func _ghost_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0)
	s.border_color = Color(0, 0, 0, 0)
	s.set_border_width_all(0)
	s.set_corner_radius_all(0)
	s.content_margin_left = 0
	s.content_margin_right = 0
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	return s


## badge_only 用的键帽：大圆角 + 奶油描边，读起来是「一个按钮」而不是「一条底板上的一块」。
func _badge_only_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = KEY_BG
	s.border_color = Color(1.0, 0.976, 0.906, 0.92)
	s.set_border_width_all(3)
	s.set_corner_radius_all(22)
	s.corner_detail = 12
	s.anti_aliasing = true
	s.anti_aliasing_size = 1.5
	s.content_margin_left = 0
	s.content_margin_right = 0
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	return s


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = PANEL_BG
	s.border_color = Color(0.42, 0.88, 0.82, 0.34)
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _badge_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = KEY_BG
	s.border_color = Color(0.55, 0.95, 0.86, 0.55)
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.content_margin_left = 7
	s.content_margin_right = 7
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s


func _bar_bg() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.10, 0.24, 0.30, 0.85)
	s.set_corner_radius_all(2)
	return s
