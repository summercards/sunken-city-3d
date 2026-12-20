extends Node
## Repairs trigger dialogue. Separate player-initiated visits observe the live roof.
## Loading a roof restores its appearance without manufacturing another event.
signal playing_changed(active: bool)
signal introduced
const LINES := [
	["咦，数了三遍，还是少一块砖。你看，底下是土！","从前这儿是座花园。先别封上，让它透透气吧。"],
	["那块没铺砖的地方，竟然发芽了。","你捎的土刚好够盖住根。我在旁边挖了条小沟，雨再大也不怕了。"],
	["那块漂来的木板上……有两只猫！把木梯让给它们吧。","以前鸟儿也有家。海水淹过树林以后，浮标上哪儿搁得住一颗蛋呢？"],
	["慢点儿，别惊着它。瞧，嘴里衔着根树枝。","它们挑中了这根杈。今晚，浮标上能空出两个位置了。"],
	["那小碟海虫，一条也没剩。你听，这回是两个声音。","一只……还有一只！咱们把藤蔓留着，替它们挡挡海风。"],
	["那两朵蓝星花还在风里晃呢。你看，小家伙认得回来的路了。","当初少了那块砖，倒给它们留了个家。"]
]
const LENGTHS := [7.6,7.4,12.0,10.6,7.6,10.8]
var _garden: Node3D
var _hud: CanvasLayer
const Runner = preload("res://src/npc/npc_dialogue_runner.gd")
const Cozy = preload("res://src/ui/cozy_ui.gd")
const OWNER := &"ranch"
var visible := false
var _camera: Camera3D
var _previous: Camera3D
var _beat := 0
var _age := 0.0
var _visit := ""
var _view_index := 0
var _scene := ""
var _runner := Runner.new()
var _celebration: Node
var _dialogue: CanvasLayer
var _elapsed := 0.0
var _activation := -1
var _held := {}

func _ready() -> void:
	set_process(false)

func configure(garden: Node3D, hud: CanvasLayer) -> void:
	_garden = garden
	_hud = hud
	_dialogue = hud.dialogue
	_dialogue.conversation_advance.connect(_advance)
	_dialogue.conversation_option.connect(_choose)
	_dialogue.closed.connect(_on_closed)
	_runner.page_changed.connect(_render)
	_runner.completed.connect(_completed)

func observing() -> bool:
	return visible and not _visit.is_empty()

func _owns() -> bool:
	return visible and _dialogue.conversation_owner == OWNER

func celebrate(host: Node, pages: Array) -> bool:
	if visible or _dialogue.panel.visible or not _hud.visible: return false
	_visit = ""
	_celebration = host
	_previous = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_garden.add_child(_camera)
	_frame()
	_camera.make_current()
	_begin()
	if not _runner.start("festival",pages).ok:
		finish()
		return false
	return true

func _choose(action: String, payload: Dictionary) -> void:
	if action!="festival" or not _owns() or not is_instance_valid(_celebration): return
	if _activation==Engine.get_process_frames(): return
	var id := str(payload.get("id",""))
	var result := _runner.choose(id,int(payload.get("session",-1)))
	if result.ok and not result.get("already",false):
		_activation = Engine.get_process_frames()
		_celebration.react(id)
		_frame()

func _completed(id: String) -> void:
	finish(id=="festival")
	if id == "xiaoman_intro": introduced.emit()

func talk(lines: Array, first: bool) -> void:
	if visible or _dialogue.panel.visible or not _hud.visible: return
	_visit = ""
	_begin()
	_start_lines("xiaoman_intro" if first else "xiaoman_daily",lines)

func _start_lines(id: String, lines: Array) -> void:
	var pages := []
	for text in lines:
		pages.append({"id":str(pages.size()),"speaker":"小满","text":text})
	if not _runner.start(id,pages).ok: finish()

func _begin() -> void:
	_held.clear()
	if Input.is_action_pressed("interact"): _held[KEY_E] = true
	_activation = Engine.get_process_frames()
	visible = true
	set_process(true)
	playing_changed.emit(true)

func play(beat: int, observation := "", day := 0, scene := "") -> void:
	if visible or _dialogue.panel.visible or not _hud.visible:
		_garden.settle()
		return
	_visit = observation
	_scene = scene
	if observing():
		match scene:
			"cats":
				_visit = "两只猫的呼噜声，一高一低。" if _garden.birds.hour>=18 else "台阶上很暖，两只猫把脸凑到了一起。"
			"table": _visit = "一张旧船帆，半截做了猫毯，另一角铺在这里。"
			"line": _visit = "晒干的蓝布鼓起来，像一张小小的帆。"
			"windows": _visit = "远远看见一排窗，就知道往哪儿划了。"
			"flowers": _visit = "从梯口一路望下去，花和海水快要接上了。" if beat>=4 else "栏杆上冒出细细小小的花苞。"
	_view_index = 0
	_beat = beat
	_age = 0
	_previous = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.fov = 38
	_garden.add_child(_camera)
	_garden.set_story(true)
	_frame()
	_camera.make_current()
	_begin()
	if observing():
		if _scene=="nest" and beat>=4 and (_garden.birds.hour<6 or _garden.birds.hour>=18):
			_visit = "风吹过枝头，一家四口挨在一起，收起了翅膀。"
		if _scene=="windows" and _garden.birds.hour<18: _visit = "这层窗擦亮了，连海都映进来了。"
		_hud.toast(_visit,6.4)
	else:
		_start_lines("grove_%d"%beat,LINES[beat])

func _render(state: Dictionary) -> void:
	if not visible or observing(): return
	if is_instance_valid(_celebration): _celebration.stage(state.page.id,state.page.speaker)
	_elapsed = 0.0
	var typing: bool = state.typing and Cozy.motion_enabled
	var label := "显示全文" if typing else ("继续" if state.has_next else "结束交谈")
	var options := []
	if not typing:
		for item in state.page.get("choices",[]):
			options.append({"text":item.text,"action":"festival","payload":{"id":item.id,"session":state.session_id}})
	var pages := "%d / %d" % [state.index+1,state.total] if state.linear else ""
	_dialogue.present_conversation(state.page.speaker,state.page.text,pages,typing,options,label,OWNER)
	if options.is_empty(): _dialogue.close_button.grab_focus()
	else: _dialogue.choice_buttons[0].grab_focus()
	if state.typing and not typing: _runner.advance(state.session_id)

func _advance() -> void:
	if not _owns() or _activation == Engine.get_process_frames(): return
	_activation = Engine.get_process_frames()
	_runner.advance()

func _on_closed() -> void:
	if visible and not observing(): finish()

func finish(completed := false) -> void:
	if not visible: return
	var release := _owns()
	visible = false
	set_process(false)
	_runner.cancel()
	if release:
		_dialogue.close_button.release_focus()
		_dialogue.close_line()
	if not _visit.is_empty() and _hud.toast_snapshot().text==_visit: _hud.toast("")
	if is_instance_valid(_camera):
		if _camera.current and is_instance_valid(_previous) and _previous.is_inside_tree():
			_previous.make_current()
		_camera.queue_free()
		_camera = null
		if is_instance_valid(_celebration):
			_celebration.leave(completed)
			_celebration = null
		else: _garden.set_story(false,_visit.is_empty())
	playing_changed.emit(false)

func handle_key(event: InputEventKey) -> bool:
	var key := event.physical_keycode if event.physical_keycode else event.keycode
	if not event.pressed:
		return _held.erase(key)
	if not visible: return event.echo and _held.has(key)
	if event.echo or _held.has(key): return true
	_held[key] = true
	if key==KEY_ESCAPE: finish()
	elif is_instance_valid(_celebration) and _dialogue.choice_panel.visible:
		var buttons: Array = _dialogue.choice_buttons
		var index := maxi(0,buttons.find(get_viewport().gui_get_focus_owner()))
		if key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
			buttons[(index+1)%buttons.size()].grab_focus()
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]:
			_choose("festival",buttons[index].get_meta("npc_payload"))
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]:
		if observing(): finish()
		else: _advance()
	return true

func _process(delta: float) -> void:
	if not _hud.visible or not observing() and not _owns():
		finish()
		return
	_age += delta
	if observing():
		if _age>=6.4:
			if _beat>=4 and _view_index<_beat-3 and _garden.birds.hour>=6 and _garden.birds.hour<18:
				_age = 0
				_view_index += 1
				_visit = "燕子把巢搭在更高的枝杈间。" if _view_index==1 else "底下这对金雀，挑了个背风的地方。"
				_hud.toast(_visit,6.4)
			else:
				finish()
				return
	elif _runner.state().get("typing",false):
		_elapsed += delta
		var line: String = _dialogue.line_label.text
		var shown := Runner.visible_letters(line,_elapsed,Cozy.motion_enabled)
		_dialogue.line_label.visible_characters = shown
		if shown>=line.length(): _advance()
	if is_instance_valid(_camera): _frame()

func _frame() -> void:
	if is_instance_valid(_celebration):
		_celebration.frame(_camera)
		return
	var t := smoothstep(0.0,6.4 if observing() else LENGTHS[_beat],_age)
	var root: Vector3 = _garden.ROOT
	var fork: Vector3 = _garden.anchor()
	if observing():
		if _view_index>0:
			var point: Vector3 = _garden.ROOT+_garden.colony.get_child(_view_index-1).position
			_garden.watch_nest(point)
			_look(point+Vector3(.47-.23*t,.97,2.25),point+Vector3.UP*.24)
			return
		match _scene:
			"line","table","windows":
				_look(_garden.porch.shot_eye(_scene),_garden.porch.shot_target(_scene))
				return
			"cats":
				_look(_garden.cats.shot_eye(),_garden.cats.shot_target())
				return
			"flowers":
				_look(_garden.trellis.eye(),_garden.trellis.target())
				return
		if _beat>=3:
			_look(fork+Vector3(-.43+.82*t,1.64-.42*t,1.93-.24*t),fork+Vector3.UP*.3)
			return
		if _beat==0 and _garden.soil==2:
			_look(root+Vector3(-.75+.6*t,.89,1.49),root+Vector3.UP*.22)
			return
	match _beat:
		0: _look(root+Vector3(2.4-.75*t,3.1-.75*t,3.4-.4*t),root-Vector3.UP*.17)
		1: _look(root+Vector3(-1.9-t,1.4+t,3.1+1.3*t),root+Vector3.UP*(.42+.34*t))
		2:
			if observing():
				_look(root+Vector3(-6+4*t,4.3,10+t),root+Vector3.UP*1.75)
			else:
				_camera.fov = 45
				_look(_garden.cats.shot_eye(),_garden.cats.shot_target()-Vector3.UP*.24)
		3:
			var u := smoothstep(1.9,7.5,_age)
			_look(fork+Vector3(2.8,1.9,4.2).lerp(Vector3(.62,1.05,2.05),u),
				fork+Vector3(.6,.75,.35).lerp(Vector3(0,.24,0),u))
		4:
			var u := smoothstep(.5,4.8,_age)
			_look(fork+Vector3(-1.4,1.46,2.95).lerp(Vector3(.36,.96,1.79),u),fork+Vector3.UP*.29)
		5:
			_camera.fov = 44.0
			var u := smoothstep(1.9,5.9,_age)*(1.0-smoothstep(6.4,10.7,_age))
			_look(fork+Vector3(.4-.54*u,1.5+1.0*u,3.35+.77*u),fork+Vector3(.84*u,.26+.73*u,.71*u))

func _look(eye: Vector3, target: Vector3) -> void:
	_camera.global_position = _garden.to_global(eye)
	_camera.look_at(_garden.to_global(target))
