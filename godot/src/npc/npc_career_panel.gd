extends CanvasLayer
## 纯职业展示适配器；装配层负责查询、授权、扣费、奖励和跨面板路由。
signal closed
const Catalog = preload("res://src/npc/npc_catalog.gd")
const Sheet = preload("res://src/npc/npc_sheet.gd")
var _sheet: Sheet
const CONFIRM_COMMAND := {"ship": "upgrade_ship", "salvage": "do_salvage", "building": "upgrade_home"}

var _query: Callable
var _perform: Callable
var _npc_id := ""
var _action_id := ""
var _view: Dictionary = {}
var _open := false
var _busy := false
var _suspended := false
var _confirming := false
var _submitted := false
var _feedback := ""
var _offer_list := ""  # repairs / buyer 共用列表、确认和退层。
var _offer_id := ""
var _vessel_id := ""
var vessel_preview := Callable()
var _serial := 0
var _opened_frame := -1
var _last_event: InputEvent
var _last_event_frame := -1
var _held_keys: Dictionary = {}
var _overlay: Control
var _title: Label
var _identity: Label
var _body: VBoxContainer
var _scroll: ScrollContainer
var _buttons: Array[Button] = []
var _work_label: Label
var _work_refresh := 0.0

## query(action:String)->Dictionary：公共 display_name/role/description/ok/reason。
## ship：ship_level/cost/item_labels/can_execute 及已知船只 offerings、active_id。
## salvage：cooldown_left:float/can_execute:bool；不在UI倒计时或计算产出。
## cultivation：crops:Array[{display_name,growth_text,status_text}]。
## archive：events:Array[{id,title,completed,npc_id?}]，未完成项不进入回看列表。
## perform(action:String, command:Dictionary)->{ok:bool,reason?:String,message?:String,close?:bool}。
## command固定包含id/npc_id；回看额外含event_id/event_npc_id。
## 可执行的职业与命令组合由 NpcCareers 复核；这里不拥有价格或第二份人物表。
## perform必须同步返回，真实owner在执行时重新校验；query不得产生玩法副作用。
func configure(query: Callable, perform: Callable) -> void:
	close()
	_query = query
	_perform = perform
	_suspended = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 25
	_ensure_ui()

func open_service(npc_id: String, action_id: String) -> Dictionary:
	if _suspended: return {"ok": false, "reason": "职业面板已挂起"}
	if _busy: return {"ok": false, "reason": "职业面板正在处理命令"}
	if npc_id.is_empty() or action_id.is_empty() or Catalog.snapshot_npc(npc_id).get("career_id") != action_id: return {"ok": false, "reason": "未知职业服务"}
	if not _query.is_valid(): return {"ok": false, "reason": "职业查询尚未接入"}
	close()
	_npc_id = npc_id
	_action_id = action_id
	_open = true
	_opened_frame = Engine.get_process_frames()
	_confirming = false
	_submitted = false
	_feedback = ""
	_read_view()
	_render()
	return {"ok": true}

func close() -> void:
	if not _open: return
	_open = false
	_confirming = false
	_submitted = false
	_serial += 1
	_view.clear()
	_offer_list = ""
	_offer_id = ""
	_vessel_id = ""
	_feedback = ""
	_npc_id = ""
	_action_id = ""
	if _overlay != null:
		_overlay.hide()
		for button in _buttons:
			if button.is_inside_tree(): button.release_focus()
	closed.emit()

func is_open() -> bool:
	return _open

func panel_snapshot() -> Dictionary:
	return {"open": _open, "npc_id": _npc_id, "action_id": _action_id,
		"view": _view.duplicate(true), "confirming": _confirming, "offer_list": _offer_list,
		"repair_id": _offer_id if _offer_list == "repairs" else "",
		"sell_id": _offer_id if _offer_list == "buyer" else "",
		"vessel_id": _vessel_id,
		"submitted": _submitted, "busy": _busy, "feedback": _feedback}

func suspend() -> void:
	close()
	_serial += 1
	_suspended = true
	_last_event = null
	_held_keys.clear()

func resume() -> void:
	_suspended = false

func dispose() -> void:
	suspend()
	_query = Callable()
	_perform = Callable()

func _exit_tree() -> void:
	# 出树可能是潜水挂起，命名 Callable 随目标销毁自行失效。
	suspend()

func _read_view() -> void:
	var value: Variant = _query.call(_action_id) if _query.is_valid() else null
	_view = value.duplicate(true) if value is Dictionary else {"ok": false, "reason": "职业查询未返回有效信息"}
	if _action_id == "ship" and _view.has("offerings") and _vessel(_vessel_id).is_empty():
		_vessel_id = str(_view.get("active_id", ""))
		for row in _view.offerings:
			if row.kind == "upgrade_ship":
				_vessel_id = row.id
				break

func _vessel(id: String) -> Dictionary:
	for row in _view.get("offerings", []):
		if row.id == id: return row
	return {}

func _can_execute() -> bool:
	if not _perform.is_valid() or not _view.get("ok", true): return false
	if _action_id == "ship" and _view.has("offerings"):
		var row := _vessel(_vessel_id)
		return not row.is_empty() and not row.active and row.kind != "" and row.reason == ""
	return bool(_view.get("can_execute", false))

func _process(delta: float) -> void:
	if not _open or not is_instance_valid(_work_label) or get_tree().paused: return
	_work_refresh -= delta
	if _work_refresh > 0.0: return
	_work_refresh = 0.25
	_read_view()
	if _action_id == "salvage":
		if float(_view.get("cooldown_left", 0)) > 0.0:
			_work_label.text = _cooldown_text()
		else:
			_submitted = false
			_render()
	elif bool(_view.get("working", false)):
		_work_label.text = _home_progress_text()
	else:
		_submitted = false
		_feedback = "木工做完了，回家看看吧。"
		_render()

func _input(event: InputEvent) -> void:
	if handle_input(event): get_viewport().set_input_as_handled()

## 装配层可优先转发；同帧同事件、长按回声及关闭键的释放都只消费不再执行。
func handle_input(event: InputEvent) -> bool:
	if not event is InputEventKey: return false
	var frame := Engine.get_process_frames()
	if event == _last_event and frame == _last_event_frame: return true
	var key: int = event.keycode if event.keycode != 0 else event.physical_keycode
	if not _open:
		if not _held_keys.has(key): return false
		if not event.pressed: _held_keys.erase(key)
		_last_event = event
		_last_event_frame = frame
		return true
	_last_event = event
	_last_event_frame = frame
	if not event.pressed:
		_held_keys.erase(key)
		return true
	_held_keys[key] = true
	if event.echo or _busy: return true
	if key == KEY_ESCAPE:
		if not _offer_list.is_empty():
			_offer_page(_offer_list if _confirming else "")
		elif _confirming:
			_confirming = false
			_feedback = ""
			_render()
		else: close()
		return true
	if get_tree().paused: return true
	match key:
		KEY_UP, KEY_LEFT: _move_focus(-1)
		KEY_DOWN, KEY_RIGHT: _move_focus(1)
		KEY_TAB: _move_focus(-1 if event.shift_pressed else 1)
		KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			# 打开服务的那次交互不能直接落在新的确认按钮上。
			if frame == _opened_frame: return true
			var focus := get_viewport().gui_get_focus_owner()
			if focus is Button and focus in _buttons and not focus.disabled: focus.pressed.emit()
	return true

func _move_focus(step: int) -> void:
	var index := _buttons.find(get_viewport().gui_get_focus_owner())
	for offset in range(1, _buttons.size() + 1):
		var next := posmod(index + step * offset, _buttons.size())
		if not _buttons[next].disabled:
			_buttons[next].grab_focus()
			if _scroll.is_ancestor_of(_buttons[next]): _scroll.ensure_control_visible(_buttons[next])
			return

func _on_button(id: String, event: Dictionary, stamp: int) -> void:
	if not _open or _busy or stamp != _serial: return
	if id == "close":
		close()
		return
	if get_tree().paused: return
	match id:
		"vessel_select":
			var selected := str(event.get("vessel_id", ""))
			if _action_id != "ship" or _confirming or _vessel(selected).is_empty(): return
			_vessel_id = selected
			_submitted = false
			_feedback = ""
			_render()
		"repairs", "buyer":
			if not _confirming and _view.has(id): _offer_page(id)
		"repair_back", "buyer_back":
			_offer_page("")
		"repair_quote", "sell_quote":
			if not _offer_list.is_empty() and not _confirming: _offer_page(_offer_list, event.item_id)
		"repair_confirm", "sell_confirm":
			if not _confirming or _submitted or not _offer().get("can_execute", false) or not _perform.is_valid(): return
			_submitted = true
			_execute(id)
		"refresh":
			_confirming = false
			_submitted = false
			_feedback = ""
			_read_view()
			_render()
		"prepare":
			if _submitted or not _can_execute(): return
			_confirming = true
			_feedback = ""
			_render()
		"cancel":
			if not _offer_list.is_empty():
				_offer_page(_offer_list)
				return
			_confirming = false
			_feedback = ""
			_render()
		"confirm":
			var command_id := str(CONFIRM_COMMAND.get(_action_id, ""))
			if _action_id == "ship" and _view.has("offerings"):
				command_id = str(_vessel(_vessel_id).get("kind", ""))
			if command_id.is_empty() or not _confirming or _submitted or not _can_execute(): return
			if _action_id != "ship": _confirming = false
			_submitted = true
			_execute(command_id)
		_:
			if not _confirming and bool(_view.get("ok", true)):
				_execute(id, event)

func _execute(id: String, event: Dictionary = {}) -> void:
	# 先作废本页所有回调，阻止同步owner信号、鼠标双击和延迟旧按钮再次提交。
	_serial += 1
	var stamp := _serial
	var command := {"id": id, "npc_id": _npc_id}
	if id in ["repair_confirm", "sell_confirm"]: command.item_id = _offer_id
	if id in ["build_vessel", "switch_vessel"]: command.vessel_id = _vessel_id
	if id == "upgrade_home":
		command["expected_level"] = int(_view.get("home_level", 0))
	if id == "replay_event":
		command["event_id"] = str(event.get("id", ""))
		command["event_npc_id"] = str(event.get("npc_id", _npc_id))
	_busy = true
	var result: Variant = _perform.call(_action_id, command) if _perform.is_valid() else {"ok": false, "reason": "职业命令尚未接入"}
	_busy = false
	# Main可以在路由过程中主动close；返回后不复活旧面板。
	if not _open or stamp != _serial: return
	if not result is Dictionary: result = {"ok": false, "reason": "职业命令未返回有效结果"}
	var ok := bool(result.get("ok", false))
	_feedback = str(result.get("message", "已完成")) if ok else str(result.get("reason", "暂未完成，请稍后再试"))
	_submitted = ok
	_confirming = false
	if id in ["repair_confirm", "sell_confirm"]:
		_offer_id = ""
	_read_view()
	if ok and bool(result.get("close", false)):
		close()
	else:
		_render()

func _ensure_ui() -> void:
	if _overlay != null: return
	_sheet = Sheet.new(self, "NpcCareerOverlay")
	_overlay = _sheet.overlay
	_title = _sheet.title
	_identity = _sheet.identity
	_scroll = _sheet.scroll
	_body = _sheet.body

func _label(parent: Node, text: String, font_size := 22) -> Label:
	return Sheet.label(parent, text, font_size)

func _button(text: String, id: String, disabled := false, event: Dictionary = {}, placement := Sheet.Placement.BODY) -> Button:
	var button := _sheet.button(text, disabled, id in ["refresh", "close", "cancel", "vessel_select"], placement)
	button.set_meta("career_command", id)
	button.set_meta("career_event", event.duplicate(true))
	button.pressed.connect(_on_button.bind(id, event.duplicate(true), _serial))
	_buttons.append(button)
	return button

func _cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	var labels: Dictionary = _view.get("item_labels", {})
	for item in cost: parts.append("%s × %s" % [labels.get(item, item), cost[item]])
	return "、".join(parts)

func _render() -> void:
	_ensure_ui()
	_serial += 1
	_buttons.clear()
	_work_label = null
	_sheet.clear()
	_overlay.visible = _open
	if not _open: return
	_title.text = str(Catalog.snapshot_npc(_npc_id).service_label)
	_identity.text = "%s · %s" % [_view.get("display_name", _npc_id), _view.get("role", _title.text)]
	if not _feedback.is_empty(): Sheet.label(_body, _feedback, 22, Color("#285e53"))
	if _action_id == "ship" and _view.has("offerings"):
		_render_vessels()
		_focus_first()
		return
	if not _offer_list.is_empty():
		if _offer_list == "buyer": _render_buyer()
		else: _render_repairs()
		_focus_first()
		return
	if str(_view.get("description", "")) != "": _label(_body, str(_view.description))
	match _action_id:
		"ship":
			_label(_body, "当前船只等级  %s" % _view.get("ship_level", "—"))
			if not _view.get("cost", {}).is_empty(): _label(_body, "升级所需：" + _cost_text(_view.cost))
			if not _view.get("maxed", false): _render_confirmation("请船匠升级船只", "确认按以上费用升级船只？", "确认升级")
		"salvage":
			if _view.has("cooldown_left"):
				var remaining := _label(_body, _cooldown_text())
				if float(_view.cooldown_left) > 0.0: _work_label = remaining
			_render_confirmation("委托一次打捞", "确认委托本次打捞？收获以实际结果为准。", "确认打捞")
			if not _confirming and _view.has("repairs"): _button("修理旧物", "repairs")
		"cultivation":
			_route_button("查看种植记录", "open_plant")
			_route_button("菜种与土壤 · 综合商店", "shop_general")
			if _view.get("flower_vendor", false): _route_button("花种与花礼 · 花店", "shop_flower")
			for crop in _view.get("crops", []):
				_label(_body, "%s   ·   %s   ·   %s" % [crop.get("display_name", "作物"), crop.get("growth_text", "—"), crop.get("status_text", "")])
		"building":
			if _view.has("home_level"):
				_label(_body, "太阳能木屋 · Lv.%d   |   持有 %d 瓶盖" % [_view.home_level, _view.get("coins", 0)])
				if bool(_view.get("working", false)):
					_work_label = _label(_body, _home_progress_text())
					_work_refresh = 0.25
				elif not _view.get("cost", {}).is_empty():
					_label(_body, "扩建至 Lv.%d · 主卧预计净深 %.2f 米%s" % [int(_view.home_level) + 1, _view.get("next_room_depth", 0.0), " · 新增两间房" if int(_view.home_level) == 2 else ""])
					_label(_body, "费用：%s\n工期：%d 秒" % [_cost_text(_view.cost), _view.get("seconds", 0)])
					_render_confirmation("请木头叔扩建", "按以上报价付费开工？竣工后才能使用新空间。", "确认付费开工")
			if not _confirming:
				_route_button("潮汐小筑 · 领取测量器", "survey_cottage")
				_route_button("打开自建平台手册", "open_building")
		"archive":
			if _view.has("buyer"): _button("收购收藏品", "buyer")
			var completed := 0
			for event in _view.get("events", []):
				if not event.get("completed", false): continue
				completed += 1
				_button("回看 · " + str(event.get("title", event.get("id", "故事"))) + str(event.get("byline", "")), "replay_event", not _perform.is_valid() or not bool(_view.get("ok", true)), event)
			_label(_body, "已收录 %d 段故事" % completed)
			_route_button("听档案员自己的故事", "open_events")
	if str(_view.get("reason", "")) != "": _label(_body, str(_view.reason))
	if not _perform.is_valid(): _label(_body, "职业命令尚未接入")
	if not _confirming: _button("再看看", "refresh")
	_button("告别", "close")
	_focus_first()

func _render_vessels() -> void:
	var row := _vessel(_vessel_id)
	if row.is_empty():
		_label(_body, "图纸还没理好，稍后再来看看吧。")
		_button("再看看", "refresh")
		_button("告别", "close")
		return
	var active := _vessel(str(_view.active_id))
	if not active.is_empty(): _identity.text += "　·　当前用船　" + str(active.title)
	var change: bool = row.kind == "switch_vessel"
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	_body.add_child(columns)
	# Keep the primary button first in keyboard order and fixed below the
	# scroll area. Choosing a drawing never submits a command.
	if _confirming:
		_button("确认换船" if change else "确认建造", "confirm", not _can_execute(), {}, Sheet.Placement.FOOTER)
		_button("再想想", "cancel", false, {}, Sheet.Placement.FOOTER)
	else:
		if not row.active and not _submitted and row.kind != "":
			_button("免费换用" if change else "委托建造", "prepare", not _can_execute(), {}, Sheet.Placement.FOOTER)
		var choices := VBoxContainer.new()
		choices.custom_minimum_size.x = 216
		choices.add_theme_constant_override("separation", 6)
		columns.add_child(choices)
		for offer in _view.offerings:
			var status := "在用" if offer.active else ("已造" if offer.owned else "图纸")
			var selected: bool = offer.id == _vessel_id
			var choice := _button("%s  ·  %s" % [status, offer.title], "vessel_select", selected,
				{"id":offer.id, "vessel_id":offer.id})
			choice.reparent(choices)
			choice.add_theme_font_size_override("font_size", 18)
			if selected:
				choice.add_theme_stylebox_override("disabled", Sheet.Cozy.surface(Color("#347669"), 16))
				choice.add_theme_color_override("font_disabled_color", Color("#fff9e8"))
		_button("更新报价", "refresh", false, {}, Sheet.Placement.FOOTER)
	_button("告别", "close", false, {}, Sheet.Placement.FOOTER)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", Sheet.Cozy.surface(Color("#eef2e4"), 18))
	columns.add_child(card)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 9)
	card.add_child(details)
	Sheet.label(details, "%s　 %.1f × %.1f 米　 %s" % [row.title,row.length_m,row.beam_m,row.handling], 21, Color("#285e53"))
	if vessel_preview.is_valid(): vessel_preview.call(details, row.id)
	_label(details, row.story, 19)
	var stats := "航程 %d 米　航速 ×%.2f　抗浪 %d%%\n船舱 %d 件　器械位 %d　%s" % [
		row.range_m, row.speed, roundi(float(row.resistance) * 100.0), row.capacity, row.racks,
		"R 自动前进" if row.cruise else "手动驾驶"]
	Sheet.label(details, stats, 19, Color("#285e53"))
	if not row.owned:
		_label(details, "建造报价　" + _cost_text(row.cost), 19)
	if _confirming:
		_label(details, "这就把船换过来？不用花瓶盖。" if change else "照这张单子收料，开工吗？", 22)
	elif row.reason != "":
		Sheet.label(details, row.reason, 19, Color("#9c472d"))
	elif _feedback.is_empty():
		_label(details, str(_view.description), 19)

func _offer_page(list: String, id := "") -> void:
	_offer_list = list
	_offer_id = id
	_submitted = false
	_feedback = ""
	_read_view()
	if not id.is_empty() and _offer().is_empty():
		_offer_id = ""
		_feedback = "这件不在了。再选一件吧。"
	_confirming = not _offer_id.is_empty()
	_render()

func _offer() -> Dictionary:
	for row in _view.get(_offer_list, []):
		if row.item_id == _offer_id: return row
	return {}

func _render_buyer() -> void:
	_title.text = "收购收藏品"
	if _confirming:
		var row := _offer()
		_label(_body, "把这一件卖给灯伯？", 24)
		_label(_body, "%s × 1　·　%d 瓶盖" % [row.label, row.price], 25)
		_button("确认出售", "sell_confirm", not row.can_execute or not _perform.is_valid())
		_button("先不卖", "cancel")
	else:
		var offers: Array = _view.get("buyer", [])
		_label(_body, "随身有 %d 瓶盖" % _view.get("coins", 0))
		if offers.is_empty():
			_label(_body, "背包里没有收藏品。完好的、修好的，我都收。")
		else:
			_label(_body, "完好、已修复的我按原价收。老旧、破损的先拿到打捞台，找阿海修理。")
		for row in offers:
			if row.can_execute:
				_button("%s × %d　·　每件 %d 瓶盖" % [row.label, row.count, row.price], "sell_quote", false, {"item_id":row.item_id})
			else:
				_label(_body, "%s × %d　·　暂不收\n%s" % [row.label, row.count, row.inspect])
		_button("返回档案", "buyer_back")
	_button("告别", "close")

func _render_repairs() -> void:
	_title.text = "修理旧物"
	if _confirming:
		var row := _offer()
		_label(_body, row.label + "  × 1", 25)
		_label(_body, row.inspect)
		_label(_body, "随身用料：" + row.stock)
		_label(_body, row.after)
		if not row.can_execute: Sheet.label(_body, row.reason, 22, Color("#9c472d"))
		_button("确认修理", "repair_confirm", not row.can_execute or not _perform.is_valid())
		_button("先不修", "cancel")
	else:
		var offers: Array = _view.get("repairs", [])
		if _feedback.is_empty(): _label(_body, "把旧物放这儿，我先看看。零件不够，绞盘那边能分你一些。")
		if offers.is_empty() and _feedback.is_empty(): _label(_body, "背包里没有老旧或破损的收藏品。")
		for row in offers:
			var caption: String = "帮你修那只公用壶" if row.output.is_empty() else row.label
			_button(caption + ("" if row.can_execute else "  ·  缺料"), "repair_quote", false, {"item_id":row.item_id})
		_button("返回打捞台", "repair_back")
	_button("告别", "close")

func _focus_first() -> void:
	for button in _buttons:
		if not button.disabled:
			button.grab_focus()
			break

func _cooldown_text() -> String:
	return "绞盘收线还需  %.1f 秒" % float(_view.cooldown_left)

func _home_progress_text() -> String:
	return "正在扩建到 Lv.%d · 还剩 %d 秒\n可以先去忙别的，关掉对话不会停工。" % [int(_view.home_level) + 1, ceili(float(_view.get("seconds_left", 0.0)))]

func _render_confirmation(prepare_text: String, question: String, confirm_text: String) -> void:
	if _confirming:
		_label(_body, question, 24)
		_button(confirm_text, "confirm", not _can_execute())
		_button("暂不委托", "cancel")
	elif not _submitted:
		_button(prepare_text, "prepare", not _can_execute())

func _route_button(text: String, id: String) -> void:
	_button(text, id, not _perform.is_valid() or not bool(_view.get("ok", true)))
