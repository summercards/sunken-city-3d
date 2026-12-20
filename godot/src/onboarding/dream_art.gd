extends Control
## The sheet moves in source pixels; paper labels and type stay on the 1600 × 900 canvas.
const Cozy = preload("res://src/ui/cozy_ui.gd")
const Paper = preload("res://src/onboarding/dream_paper.gd")
const FRAME := Vector2(1600, 900)
const INK := Color("#322f39")
const PAPER := Color("#fff4dcf5")
const VERMILION := Color("#a43524")
var traveler := ""
var beat := ""
var elapsed := 0.0
var _font := Cozy.ui_font()
var _paper := StyleBoxFlat.new()
var _lines: Array[Dictionary] = []
var _times := PackedFloat32Array()
var _ends := PackedInt32Array()
var _shown := 0
var _pen := 0.0
var _characters := RegEx.create_from_string(r"\X")

func _ready() -> void:
	set_meta("cozy_skip",true)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_paper.bg_color = PAPER
	_paper.border_color = Color("#dabe93")
	_paper.border_width_bottom = 3
	_paper.shadow_color = Color("#27192750")
	_paper.shadow_offset = Vector2(4, 6)
	_paper.shadow_size = 6

func start_page(id: String) -> void:
	beat = id
	elapsed = 0.0
	_shown = 0
	_pen = 0.16
	_times.clear()
	_ends.clear()
	_lines.clear()
	match id:
		"office":
			_line("23:59  /  又一个星期一", Vector2(90,108), 29, INK, Rect2(66,64,364,66))
			_line("把这张加班申请表填完，就能下班了。", Vector2(94,831), 35, INK, Rect2(66,777,705,83))
		"letter":
			_line("农场继承通知书", Vector2(1064,212), 37, VERMILION, Rect2(1034,157,524,286))
			_line("亲爱的%s：" % traveler, Vector2(1066,258), 26)
			_line("恭喜！外婆的整座农场归你啦。", Vector2(1066,297), 27)
			_line("良田八十亩，果树一百棵，另附睡猫一只。", Vector2(1066,337), 25)
			_line("※ 每天早上五点，记得起来挤牛奶。", Vector2(1066,399), 24, VERMILION)
			_pen += 0.20
			_line("辞职！我现在就……", Vector2(95,591), 36, INK, Rect2(68,540,396,78))
		"wake":
			_line("昨夜 21:40 的船票   /   目的地：外婆家", Vector2(94,755), 24, VERMILION, Rect2(66,706,593,137))
			_line("我有农场啦！", Vector2(94,811), 37)
	if not Cozy.motion_enabled: _shown = _times.size()
	queue_redraw()

func _line(words: String, at: Vector2, px: int, ink := INK, card := Rect2()) -> void:
	# Schedule once, including the real name. Never split a combining mark or emoji sequence.
	var first := _times.size()
	for glyph in _characters.search_all(words):
		var letter := glyph.get_string()
		_times.append(_pen)
		_ends.append(glyph.get_end())
		_pen += 0.038 if letter.unicode_at(0) < 128 else 0.064
		if letter in "，、：": _pen += 0.075
		if letter in "。！？…": _pen += 0.14
	_lines.append({"words":words, "at":at, "px":px, "ink":ink, "card":card, "first":first, "end":_times.size()})
	_pen += 0.15

func visible_line(index: int) -> String:
	var line := _lines[index]
	if _shown <= line.first: return ""
	return line.words.left(_ends[mini(_shown, line.end) - 1])

func text_complete() -> bool:
	return _shown == _times.size()

func reveal_all() -> void:
	# Do not jump the drawing clock when the reader asks for the rest of the text.
	_shown = _times.size()
	queue_redraw()

func sample(seconds: float) -> void:
	if not Cozy.motion_enabled:
		if elapsed != 0.0 or not text_complete():
			elapsed = 0.0
			reveal_all()
		return
	elapsed = seconds
	while not text_complete() and seconds >= _times[_shown]: _shown += 1
	queue_redraw()

func hits_letter(point: Vector2) -> bool:
	return beat == "office" and Paper.hits_letter(point, size, elapsed, Cozy.motion_enabled)

func letter_point() -> Vector2:
	return Paper.envelope_point(size, elapsed, Cozy.motion_enabled)

func _draw() -> void:
	if _lines.is_empty(): return
	if beat != "wake": Paper.draw(self, beat == "office", elapsed, Cozy.motion_enabled)
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	for i in _lines.size():
		var line := _lines[i]
		var words := visible_line(i)
		if words.is_empty(): break
		if line.card.has_area(): draw_style_box(_paper, line.card)
		draw_string(_font, line.at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, line.px, line.ink)
