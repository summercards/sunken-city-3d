class_name GameHUD
extends CanvasLayer
const Scope = preload("res://src/core/play_scope.gd")
var dialogue: CanvasLayer
var calendar_query: Callable
var weather_query: Callable
var clock_label: Label
var material_shop: RefCounted
## Compatibility shop page delegates to the independent shop owner when composed.
var shop_query: Callable
var shop_buy: Callable
var owned_modal_query: Callable
var owned_modal_close: Callable
var owned_modal_input: Callable
var owned_modal_dim_query: Callable
var owned_modal_camera_query: Callable
var keepsake_options: Callable
var keepsake_command: Callable
var corner: Control
var notebook: Control
const EconomyDependency = preload("res://src/economy/economy.gd")
var economy: EconomyDependency
var zones: Node
var game_state: Node
## 海上地图的「你在哪」：返回 {"zone": String, "position": Vector3}。由 Main 注入。
var player_query: Callable
var ticket_query: Callable
var seed_outlets: Callable
## SEA-QUEST-R09：返回未解锁功能的「原因与下一步」；已解锁或尚未注入时返回空串。由 Main 注入。
var journey_query: Callable
## SEA-QUEST-R10：返回笔记总目录的「入门小任务」卡片（无待办时返回空字典）。由 Main 注入。
var journey_tasks_query: Callable
var festival_query: Callable
signal festival_requested
var sea_lights_query: Callable
signal sea_lights_requested
var ranch_query: Callable
signal ranch_letter_requested
signal gardener_letter_requested
## SEA-QUEST-R10：返回当前显示的入门小任务（无待办时返回空字典）。由 Main 注入。
var journey_task_query: Callable
var _journey_task_card: PanelContainer
var _journey_task_label: Label
signal neighbor_requested(id: String)
signal story_requested(command: String)
## SEA-UI: one physical card; gameplay mutations only through existing commands.
signal dive_pressed
signal build_pressed
signal site_focus_requested(id: String)
signal plot_focus_requested(id: String)
signal command_requested(command: String)
signal rest_requested
signal facility_build_requested(id: String)
signal ship_upgrade_requested
const UiFontLib = preload("res://src/ui/ui_font.gd")
const ItemDBLib = preload("res://src/inventory/item_db.gd")
const Card = preload("res://src/ui/ac_card.gd")
const CloseButton = preload("res://src/ui/close_button.gd")
const Cozy = preload("res://src/ui/cozy_ui.gd")
const INK := Cozy.INK
const DIM := Cozy.DIM
const OXYGEN_FEEDBACK_ENABLED := true
const TAB_BAG := "bag"
const TAB_BUILD := "build"
const TAB_PLANT := "plant"
const DESTINATIONS := [
	{"id":"zone1","name":"太阳房 · 家园"},{"id":"zone2","name":"横滨铁道"},
	{"id":"rooftop_ranch","name":"顶层牧场"},
	{"id":"zone3","name":"圆弧农场"},{"id":"zone5","name":"浅水养殖"},{"id":"zone4","name":"远海街町"}]
var _font: Font
var _root: Control
var _panel: Control
var pockets: Control
var services: Control
var world_actions: CanvasLayer
var _pocket_mode := false
var _service_mode := false
var _tab_body: VBoxContainer
var _panel_open := false
var _tab := "bag"
var _build_rows := {}
var _plant_rows := {}
var command_buttons := {}
var _diving := false
## SEA-ROOM: room actions share the HUD's regular modal visibility rules.
var _room_exit: Button
var _room_decorate: Button
var _room_decoration_view: Control
var _room_mode := false
var _dive_zone := ""
var _depth := -1.0
var _air_ratio := -1.0
var _lamp_on := false
var _found := 0
var _found_total := 0
var _dive_btn: Button
var _dive_controls: HBoxContainer
var _dive_status: Label
var _toast: Label
var _toast_box: PanelContainer
var _toast_left := 0.0
var _res_label: Label
var _hints: Control
var _backdrop: ColorRect
var _open_tween: Tween
var _base_position := Vector2(160,190)
var _counts := {}
var _initialized_counts := false
var _layout_size := Vector2.ZERO
var menu: CanvasLayer
var presenter_sources: Dictionary = {}
var _external_modal := false
## 外部面板打开时是否铺压暗遮罩。调色 / 取景面板会把它关掉，见 `set_external_modal`。
var _external_dim := true
var _launch: Control
var _world_actions: HBoxContainer
var _history: Array[String] = []
var _toast_elapsed := 0.0
var _zoom: Label
var _zoom_left := 0.0
var _toast_tag: Label
var _note_tick:=0.0
var _activation_frame := -1
var _panel_keys := {}
var _panel_feedback: Label
var _refresh_pending := false
var _refresh_deferred := false
## PERF-AUTH: diagnostic counters keep coalescing and synchronous refresh behavior testable.
var _refresh_request_count := 0
var _actual_refresh_count := 0

func _ready() -> void:
	layer = 60
	# Canvas antialiasing only: leave the project and 3D renderer unchanged.
	get_viewport().msaa_2d = Viewport.MSAA_4X
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = UiFontLib.make(PackedStringArray(["Hiragino Sans GB","PingFang SC","Microsoft YaHei"]))
	_root = Control.new();_root.set_meta("cozy_skip",true)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT);_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_backdrop = ColorRect.new();_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; uniform sampler2D screen_texture : hint_screen_texture, filter_linear; uniform float strength = 0.0; void fragment(){ vec3 c=texture(screen_texture,SCREEN_UV).rgb; float gray=dot(c,vec3(0.299,0.587,0.114)); COLOR=vec4(mix(c,vec3(gray),0.18*strength)*(1.0-0.12*strength),1.0); }"
	var mat := ShaderMaterial.new();mat.shader = shader;_backdrop.material = mat
	_root.add_child(_backdrop);_backdrop.hide()
	_panel = Card.new();_panel.font = _font;_panel.feedback_enabled = OXYGEN_FEEDBACK_ENABLED
	_root.add_child(_panel);_panel.hide();_tab_body = _panel.body
	_panel.activated.connect(_activate)
	_panel.page_changed.connect(func(_page): _tab = "manual")
	pockets = preload("res://src/ui/pocket_inventory.gd").new()
	pockets.font=_font;pockets.actions_query=_pocket_options
	if economy != null: pockets.inventory=economy.inventory
	_root.add_child(pockets);pockets.hide()
	pockets.manual_requested.connect(func(): open_tab("manual"))
	pockets.item_command.connect(_pocket_command)
	pockets.sort_requested.connect(_service_sort)
	services=preload("res://src/ui/pocket_service.gd").new()
	services.font=_font;services.query=_service_snapshot
	_root.add_child(services);services.hide()
	services.operation_requested.connect(_service_command)
	services.sort_requested.connect(_service_sort)
	services.close_requested.connect(close_card)
	notebook=preload("res://src/ui/notebook.gd").new()
	notebook.font=_font;notebook.query=_notebook_snapshot
	_root.add_child(notebook);notebook.hide()
	notebook.close_requested.connect(close_card)
	notebook.requested.connect(_notebook_command)
	world_actions=preload("res://src/ui/world_action_bubbles.gd").new()
	add_child(world_actions);world_actions.notify=toast
	_journey_task_card = PanelContainer.new()
	_journey_task_card.name = "JourneyTaskCard"
	_journey_task_card.set_meta("cozy_skip", true)
	_journey_task_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var task_paper := Cozy.surface(Color("#fff7ddf5"), 18)
	task_paper.border_color = Color("#8bc9b0")
	task_paper.border_width_left = 6
	task_paper.shadow_size = 6
	task_paper.content_margin_left = 20
	task_paper.content_margin_right = 20
	task_paper.content_margin_top = 12
	task_paper.content_margin_bottom = 12
	_journey_task_card.add_theme_stylebox_override("panel", task_paper)
	_journey_task_label = Label.new()
	_journey_task_label.add_theme_font_override("font", _font)
	_journey_task_label.add_theme_font_size_override("font_size", 19)
	_journey_task_label.add_theme_color_override("font_color", Color("#205553"))
	_journey_task_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_journey_task_label.custom_minimum_size = Vector2(360, 0)
	_journey_task_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_journey_task_card.add_child(_journey_task_label)
	_root.add_child(_journey_task_card)
	_journey_task_card.hide()
	for id in ["plant","build","save","load","camera","grade"]: command_buttons[id] = _panel.tiles[id]
	corner=preload("res://src/ui/corner_hud.gd").new();corner.font=_font;_root.add_child(corner)
	_launch=corner.toolbar;_world_actions=corner.actions;_res_label=corner.balance;clock_label=corner.clock_label
	for id in corner.buttons: command_buttons[id]=corner.buttons[id]
	corner.requested.connect(func(id):
		if id=="system": menu.show_menu()
		elif id=="dive":
			if not _feature_allowed("diving"): return
			dive_pressed.emit()
		elif id=="map": open_tab("map")
		else: command_requested.emit(id))
	_dive_btn = _plain_button("潜水",true)
	_root.add_child(_dive_btn);_dive_btn.hide()
	_dive_btn.pressed.connect(func():
		if _feature_allowed("diving"): dive_pressed.emit())
	if Scope.minimal():
		# 潜水已开放；其余未上线入口仍在最小循环里禁用。
		for id in _panel.tiles:
			if not Scope.command_enabled(id) or id in ["shell","pearl"]:
				_panel.tiles[id].disabled = true
				_panel.tiles[id].modulate = Color(0.5,0.5,0.5)
				_panel.tiles[id].tooltip_text = "当前版本未开放"

	_dive_controls = HBoxContainer.new();_dive_controls.position = Vector2(32,88);_dive_controls.add_theme_constant_override("separation",8)
	_root.add_child(_dive_controls)
	for entry in [["rise","↑ 上游"],["descend","↓ 下游"],["lamp","头灯"]]: _dive_controls.add_child(_command_button(entry[1],entry[0],true))
	_dive_status = _label("",14,Color.WHITE)
	_root.add_child(_dive_status);_dive_status.hide()
	Cozy.world_text(_dive_status,Cozy.WORLD_TEXT_DIVE,Color.WHITE)
	_dive_controls.hide()
	# 右下只留一枚关闭键（SEA-UI-R47）：不再摆「返回 Esc / 选择 Enter」两枚胶囊。
	# Esc / Enter 的键盘路径仍在 `_input` / `_activate_selection` 里，这里只是把
	# 屏幕上那排提示收成一个圆按钮。
	#
	# 外层**故意用普通 Control 而不是 HBoxContainer**：Godot 的 Container 在
	# `fit_child_in_rect` 里会把子节点旋转归零，放进 HBox 的按钮永远摆不正那 6° 的歪。
	# 只有一枚按钮，不需要容器排版；`_hints` 这个名字保留，既有布局/显隐调用不用改。
	_panel_feedback=_label("",22,Cozy.INK);_panel_feedback.add_theme_stylebox_override("normal",Cozy.surface(Cozy.CREAM,18))
	_panel_feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;_panel_feedback.size=Vector2(800,64);_root.add_child(_panel_feedback);_panel_feedback.hide()
	_hints = Control.new();_root.add_child(_hints)
	_hints.custom_minimum_size = Vector2(CloseButton.DIAMETER,CloseButton.DIAMETER)
	var close := CloseButton.new();close.position = Vector2.ZERO
	close.pressed.connect(func():
		# 外部模态（商店/职业/建造）打开时，这枚圆键必须关掉**他们**：
		# 旧实现直接落到 back()，而 back() 在 `_external_modal` 下第一句就返回，
		# 于是按钮摆在最显眼的位置却按不动。
		if owned_modal_query.is_valid() and owned_modal_query.call() and owned_modal_close.is_valid():
			owned_modal_close.call();return
		if menu: menu.back()
		else: back())
	command_buttons.close = close;_hints.add_child(close);_hints.hide()
	_room_decorate = _command_button("装饰", "room_decorate", true)
	_room_decorate.name = "RoomDecorate"
	_room_decorate.tooltip_text = "装饰卧室 · I"
	_room_decorate.custom_minimum_size = Vector2(118, 52)
	_room_decorate.add_theme_font_override("font", Cozy.ui_font())
	_room_decorate.add_theme_font_size_override("font_size", 26)
	_room_decorate.add_theme_stylebox_override("normal", Cozy.surface(Cozy.MINT, 21))
	_root.add_child(_room_decorate)
	_room_decorate.hide()
	_room_exit = preload("res://src/ui/launcher_icon.gd").new()
	_room_exit.name = "RoomExit"
	_room_exit.kind = "exit"
	_room_exit.tooltip_text = "离开房间 · X"
	_root.add_child(_room_exit)
	_room_exit.hide()
	_room_exit.pressed.connect(func(): command_requested.emit("room_exit"))
	command_buttons.room_exit = _room_exit
	_toast_box = PanelContainer.new();_toast_box.add_theme_stylebox_override("panel",_pill(true));_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toast_box);_toast_box.hide();_toast = _label("",22,Cozy.CREAM);_toast_box.add_child(_toast)
	_toast.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;_toast.custom_minimum_size.x=440
	_toast_box.custom_minimum_size.x=480
	_toast_box.custom_minimum_size.y=44
	_toast.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_toast_tag=_label("  海上的消息  ",22,Cozy.CREAM)
	_toast_tag.add_theme_stylebox_override("normal",Cozy.surface(Cozy.INK,18))
	_toast_tag.rotation=-0.035;_root.add_child(_toast_tag);_toast_tag.hide()
	_zoom=_label("",16,Cozy.CREAM)
	_zoom.add_theme_stylebox_override("normal",_pill(true));_root.add_child(_zoom);_zoom.hide()
	Cozy.world_text(_zoom,Cozy.WORLD_TEXT_ZOOM,Cozy.CREAM)
	menu = preload("res://src/ui/island_menu.gd").new();add_child(menu)
	menu.command_requested.connect(func(command): command_requested.emit(command))
	menu.oxygen_feedback_changed.connect(func(on): _panel.feedback_enabled=on)
	if economy != null: bind_models()
	_layout()
	_panel.update_context(false,-1,-1)
	_attach_presenters.call_deferred()

func _label(text: String, pixels: int, color := INK) -> Label:
	var label := Label.new();label.text = text
	label.add_theme_font_override("font",_font);label.add_theme_font_size_override("font_size",maxi(22,pixels))
	label.add_theme_color_override("font_color",color);label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _pill(dark := false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new();style.bg_color = Color(0.15,0.19,0.19,0.68) if dark else Cozy.CREAM
	style.set_corner_radius_all(22);style.content_margin_left = 16;style.content_margin_right = 16
	style.content_margin_top = 10;style.content_margin_bottom = 10
	return style

func _plain_button(text: String, dark := false) -> Button:
	var button := Button.new();button.text=text
	button.add_theme_font_override("font",_font)
	Cozy.style_tree(button)
	if dark:
		for state in ["normal","hover","pressed"]:
			var style := Cozy.surface(Cozy.CREAM if state == "normal" else Cozy.GOLD,24)
			style.shadow_size=0
			button.add_theme_stylebox_override(state,style)
		for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: button.add_theme_color_override(state,Cozy.INK)
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	return button

func _command_button(title: String, command: String, dark := false) -> Button:
	var button := _plain_button(title,dark)
	button.pressed.connect(func(): command_requested.emit(command))
	command_buttons[command] = button
	return button

func _layout() -> void:
	_layout_size = _root.size
	corner.place(_root.size)
	var note_fit:=minf(1.0,minf((_root.size.x-64)/notebook.size.x,(_root.size.y-110)/notebook.size.y))
	notebook.scale=Vector2.ONE*note_fit
	notebook.position=(_root.size-notebook.size*note_fit)/2
	var extent: Vector2 = _panel.size
	var fit := minf(1.0,minf((_root.size.y-160)/extent.y,(_root.size.x-100)/extent.x))
	_base_position = Vector2((_root.size.x-extent.x)/2 if _panel.detail.visible else maxf(48,_root.size.x*0.13),(_root.size.y-extent.y)/2)
	_panel.position = _base_position;_panel.scale=Vector2.ONE*fit
	var pocket_fit := minf(1.0,minf((_root.size.x-100)/pockets.size.x,(_root.size.y-190)/pockets.size.y))
	pockets.scale=Vector2.ONE*pocket_fit
	pockets.position=Vector2((_root.size.x-pockets.size.x)/2,maxf(12,_root.size.y*0.17))
	var service_fit:=minf(1.0,minf((_root.size.x-100)/services.size.x,(_root.size.y-180)/services.size.y))
	services.scale=Vector2.ONE*service_fit
	services.position=Vector2((_root.size.x-services.size.x)/2,(_root.size.y-services.size.y)/2-20)
	# 右下角贴边：留 34px 右边距 / 30px 下边距。圆片 62px，倾斜 6° 后四角外扩约 3px，
	# 仍落在边距里，不会被屏幕裁掉。普通 Control 不会自己撑开 size，这里显式给。
	_hints.size=Vector2(CloseButton.DIAMETER,CloseButton.DIAMETER)
	_hints.position=Vector2(_root.size.x-CloseButton.DIAMETER-34,_root.size.y-CloseButton.DIAMETER-30)
	_panel_feedback.size.x=minf(800,_root.size.x-240)
	_panel_feedback.position=Vector2(32,_root.size.y-90)
	# Retain the established exit anchor; put the labelled room tool beside it.
	if _room_exit != null:
		_room_exit.scale = corner.actions.scale
		_room_exit.position = corner.actions.position - Vector2(72.0 * corner.actions.scale.x + 12.0, 0.0)
		var button_scale := maxf(0.76, corner.actions.scale.x)
		_room_decorate.scale = Vector2.ONE * button_scale
		_room_decorate.position = _room_exit.position + Vector2(-118.0 * button_scale - 12.0, 36.0 * corner.actions.scale.y - 26.0 * button_scale)
	# 潜水状态在潜水按钮排（y=88，高 52）下面一行。
	var dive_h: float = _dive_status.get_theme_font_size("font_size")*1.35
	_dive_status.position=Vector2(34,140+maxf(12,dive_h*0.2))
	_toast_box.size=Vector2(480,0)
	if _journey_task_card != null:
		var task_fit := minf(1.0, minf(_root.size.x / 1600.0, _root.size.y / 1000.0))
		_journey_task_card.scale = Vector2.ONE * task_fit
		_journey_task_card.position = Vector2(36, 170)
	_layout_notice()
	_zoom.position=Vector2((_root.size.x-_zoom.get_combined_minimum_size().x)/2,_root.size.y-80)

func _layout_notice() -> void:
	_toast_box.position = Vector2(maxf(24,_root.size.x-520),24 if _panel_open else 112)

func _attach_presenters() -> void:
	if not is_inside_tree():
		tree_entered.connect(_attach_presenters,CONNECT_ONE_SHOT)
		return
	var adapter := preload("res://src/ui/island_presenters.gd").new()
	add_child(adapter);adapter.attach(self,presenter_sources)

func bind_presenters(views: Dictionary) -> void:
	menu.bind(self,views)

## Indoor actions replace outdoor launchers. Pausing or opening another card must not leak either set.
func set_room_mode(on: bool) -> void:
	if _room_mode == on: return
	_room_mode = on
	corner.stamina.visible = true
	if on:
		corner.set_expanded(false)
		close_card()
	refresh_corner_visibility()

func refresh_corner_visibility() -> void:
	var unobscured: bool = not _panel_open and not _external_modal and (menu == null or not menu.active)
	_launch.visible = unobscured and not _room_mode
	_world_actions.visible = _launch.visible
	if _room_exit != null: _room_exit.visible = unobscured and _room_mode
	if _room_decorate != null: _room_decorate.visible = unobscured and _room_mode and lock_text("room_decorate") == ""
	refresh_feature_locks()
	var editor_has_close := is_instance_valid(_room_decoration_view) and _room_decoration_view.visible
	_hints.visible = (_panel_open or _external_modal) and not editor_has_close and (menu == null or not menu.active)

func mount_room_decoration_panel(view: Control) -> void:
	_root.add_child(view)
	_room_decoration_view = view
	view.visibility_changed.connect(refresh_corner_visibility)

func is_room_mode() -> bool:
	return _room_mode

## `dim` 为 false 时仍然算「有面板挡着」（提示气泡、底部按钮照旧收起），
## 但不铺那层压暗 + 去色的屏幕遮罩。
##
## 单独一个开关是必须的：调色面板和取景面板的全部意义就是让人看清画面本身，
## 任何盖在 3D 上的半透明层都会改它下面每一个像素的色相与亮度 —— 在那上面
## 调出来的数值，一关面板就不成立。
func set_external_modal(on: bool, dim := true) -> void:
	if on and owned_modal_dim_query.is_valid(): dim = dim or owned_modal_dim_query.call()
	if _external_modal == on and _external_dim == dim: return
	_external_modal=on
	if on: corner.set_expanded(false)
	_external_dim=dim
	_sync_backdrop()
	refresh_corner_visibility()


## 遮罩的唯一开关点。`_toggle_panel` 也要走这里，否则两条路径各自改一次
## `visible`，谁最后写谁生效，P 面板关掉后代币卡片的遮罩会跟着消失。
func _sync_backdrop() -> void:
	var dim_external := _external_modal and _external_dim
	_backdrop.visible = dim_external or _panel_open
	if _backdrop.material != null:
		_backdrop.material.set_shader_parameter("strength", 1.0 if _backdrop.visible else 0.0)

func close_card() -> void:
	if _panel_open: _toggle_panel()

func back() -> void:
	if world_actions.is_open(): world_actions.close();return
	if corner != null and corner.expanded:
		corner.set_expanded(false);return
	if not _panel_open: return
	if _pocket_mode:
		if not pockets.back(): close_card()
		return
	if _service_mode:
		if services.back(): return
		if not _history.is_empty():
			_tab=_history.pop_back();_refresh_panel();_layout()
		else: close_card()
		return
	if notebook.visible:
		if notebook.back(): return
		if not _history.is_empty(): _tab=_history.pop_back();_refresh_panel();_layout()
		else: close_card()
		return
	if not _history.is_empty():
		_tab=_history.pop_back();_refresh_panel();_layout()
	elif _panel.detail.visible:
		_tab="manual";_panel.show_grid(1);_layout()
	else: close_card()

func _feature_allowed(feature: String) -> bool:
	var reason := lock_text(feature)
	if reason == "": return true
	toast(reason)
	return false

func open_tab(tab: String) -> void:
	if not Scope.command_enabled(tab): return
	var feature := {"storage": "storage", "shop": "shop_general", "build": "craft"}.get(tab, "") as String
	if feature != "" and not _feature_allowed(feature): return
	corner.set_expanded(false)
	world_actions.close(true)
	if _panel_open and tab != _tab and tab != "bag": _history.append(_tab)
	if tab == "bag": _history.clear()
	_tab=tab
	if tab=="notes" and notebook.category=="letters": notebook.category="overview";notebook.page=0;notebook.selected="ninth_picture"
	if tab=="plant": notebook.category="plant";notebook.page=0;notebook.selected=""
	if not _panel_open: _toggle_panel()
	else: _refresh_panel();_layout()

func _toggle_panel() -> void:
	corner.set_expanded(false)
	_panel_open = not _panel_open
	_panel_feedback.visible=_panel_open
	if _open_tween: _open_tween.kill()
	_panel.visible = _panel_open
	pockets.hide()
	services.hide()
	notebook.hide()
	_sync_backdrop()
	refresh_corner_visibility()
	if not _panel_open:
		_history.clear()
		return
	_refresh_panel();_layout()
	if _pocket_mode or _service_mode or _tab in ["manual","notes","plant"]:
		if _tab in ["manual","notes","plant"]: return
		var grid_view: Control=services if _service_mode else pockets
		if Cozy.motion_enabled:
			grid_view.modulate.a=0
			var pocket_tween:=create_tween()
			pocket_tween.tween_property(grid_view,"modulate:a",1.0,0.18)
		return
	_panel.flush_arrivals()
	if not _backdrop.visible:
		return
	if not Cozy.motion_enabled:
		_backdrop.material.set_shader_parameter("strength",1.0)
		return
	var target_scale := _panel.scale
	_panel.position.y += 64;_panel.scale = target_scale*0.92
	_backdrop.material.set_shader_parameter("strength",0.0)
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(_panel,"position",_base_position,0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_panel,"scale",target_scale,0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_method(func(value): _backdrop.material.set_shader_parameter("strength",value),0.0,1.0,0.22)

func _refresh_panel() -> void:
	var locked_feature: String = str({"storage": "storage", "shop": "shop_general", "build": "craft"}.get(_tab, ""))
	if locked_feature != "" and lock_text(locked_feature) != "":
		for node in _tab_body.get_children():
			_tab_body.remove_child(node);node.queue_free()
		_build_rows.clear();_plant_rows.clear()
		_pocket_mode = false;_service_mode = false
		notebook.visible = false;pockets.visible = false;services.visible = false
		_panel.visible = true
		_panel.show_detail({"storage": "背包与仓储", "shop": "家园补给", "build": "建造计划"}.get(_tab, _tab), true)
		var locked_info := _label(lock_text(locked_feature), 18, INK)
		locked_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		locked_info.custom_minimum_size.x = 560
		_tab_body.add_child(locked_info)
		_layout();return
	if Scope.minimal() and calendar_query.is_valid():
		_panel.status.text = "%s   ·   水壶 %d / 12" % [calendar_query.call().text,economy.farm.watering_can]
	if _tab_body == null: return
	_pocket_mode = _tab == "bag"
	_service_mode = _tab in ["shipping","storage","shop"]
	var note_mode:=_tab in ["manual","notes","plant"]
	notebook.visible=_panel_open and note_mode
	pockets.visible=_panel_open and _pocket_mode
	services.visible=_panel_open and _service_mode
	_panel.visible=_panel_open and not _pocket_mode and not _service_mode and not note_mode
	if note_mode:
		notebook.refresh()
		_layout();return
	if _service_mode:
		services.modulate.a=1;services.refresh(_tab);_layout();return
	if _pocket_mode:
		pockets.modulate.a=1;pockets.refresh()
		_layout()
		return
	if _tab == "manual":
		_panel.show_grid(1);return
	for node in _tab_body.get_children():
		_tab_body.remove_child(node);node.queue_free()
	_build_rows.clear();_plant_rows.clear()
	_tab_body.add_theme_constant_override("separation",6 if _tab == "storage" else 12)
	match _tab:
		"plot_options":
			_panel.show_detail(economy.farm.spec(_context_plot).get("name","种植格"),true)
			preload("res://src/ui/plot_action_panel.gd").build(_tab_body,economy.farm,economy.inventory,_context_plot,func(action,crop): _farm_action(func() -> Dictionary: return _plot_command.call(action,crop)))
		"fishery_options":
			_panel.show_detail("渔场改造",true)
			preload("res://src/ui/fishery_panel.gd").build(_tab_body,economy,func() -> void:
				_farm_action(func() -> Dictionary: return _fishery_command.call()))
		"plant": _panel.show_detail("种植日记");_refresh_plant()
		"build": _panel.show_detail("建造计划");_refresh_build()
		"storage": _panel.show_detail("背包与仓储");_refresh_storage()
		"map":
			_panel.show_detail("海图")
			var atlas := preload("res://src/ui/island_atlas.gd").new();atlas.font=_font;atlas.zones=zones;atlas.game_state=game_state;atlas.player_query=player_query;_tab_body.add_child(atlas)
			_tab_body.add_child(_label("橙点是你现在的位置",16,DIM))
			for entry in DESTINATIONS:
				if not Scope.zone_enabled(entry.id): continue
				var unlocked: bool=zones.is_unlocked(entry.id)
				_tab_body.add_child(_label(entry.name + (" · 已在这里" if entry.id == game_state.current_zone else "" if unlocked else " · 需要升级小船"), 16))
		_:
			_panel.show_detail(ItemDBLib.label(_tab))
			var art := _item_tile(_tab,economy.count(_tab));art.mouse_filter=Control.MOUSE_FILTER_IGNORE;art.size_flags_horizontal=Control.SIZE_SHRINK_CENTER;_tab_body.add_child(art)
			var info := _label(str(ItemDBLib.get_item(_tab).get("desc","")),16)
			info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART;info.custom_minimum_size.x = 560;_tab_body.add_child(info)
			var owned_text := "持有 ×%d" % economy.count(_tab)
			owned_text += " · 单价 %d 瓶盖" % ItemDBLib.sell_price(_tab)
			_tab_body.add_child(_label(owned_text,15))
			if Scope.minimal():
				var store := _plain_button("存入保管仓库")
				store.disabled = economy.count(_tab) == 0 or ItemDBLib.is_currency(_tab)
				var item_id := _tab
				store.pressed.connect(func(): _farm_action(func() -> Dictionary: return economy.storage.deposit(item_id,1)))
				_tab_body.add_child(store)
				if economy.daily.accepts(item_id):
					var ship := _plain_button("放入出货箱 · 07:00 收货")
					ship.disabled = economy.count(item_id) == 0
					ship.pressed.connect(func(): _farm_action(func() -> Dictionary: return economy.daily.deposit(item_id,1)))
					_tab_body.add_child(ship)
			elif _crop_sale_ids().has(_tab):
				var sell := _plain_button("出售全部农产品")
				sell.disabled = economy.count(_tab) == 0
				sell.pressed.connect(func(): _farm_action(economy.farm.sell_produce));_tab_body.add_child(sell)
				var note := _label("会同时出售背包中的蔬菜、番茄和南瓜，
包含订单用料。",13,DIM);_tab_body.add_child(note)
			else:
				_tab_body.add_child(_label("在码头订单中交付，换取瓶盖。",14,DIM))
	_style_details(_tab_body)
	_layout()

func _crop_sale_ids() -> Array:
	var ids: Array = []
	if economy.farm != null:
		for crop in economy.farm.crop_definitions().values():
			for id in crop.get("yield",{}):
				if not ids.has(id): ids.append(id)
	return ids

func _style_details(node: Node) -> void:
	Cozy.style_tree(node)

func _activate(id: String) -> void:
	if not Scope.command_enabled(id): return
	if id == "dive" and not _feature_allowed("diving"): return
	if id == "build" and not _feature_allowed("craft"): return
	match id:
		"load": menu.show_menu("load")
		"plant","build","save","camera","grade": command_requested.emit(id)
		"water": command_requested.emit("plant")
		"hook": toast("打捞钩已随身携带 · 前往绞盘打捞站使用")
		"lamp","dive":
			if _panel_open: _toggle_panel()
			dive_pressed.emit()
		_: open_tab(id)

func _activate_button(button: Button) -> void:
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled: return
	var frame:=Engine.get_process_frames()
	if _activation_frame==frame: return
	_activation_frame=frame
	button.pressed.emit()

func _activate_selection() -> void:
	var frame:=Engine.get_process_frames()
	if _activation_frame==frame: return
	_activation_frame=frame
	if notebook.visible:
		notebook.activate_focused();return
	if _service_mode and _panel_open:
		if services.action_closing: return
		if services.actions.visible:
			var focused:=get_viewport().gui_get_focus_owner()
			if focused is Button and services.actions.is_ancestor_of(focused) and not focused.disabled: focused.pressed.emit()
		else: services.show_actions()
		return
	if _pocket_mode and _panel_open:
		if pockets.actions.visible:
			var focused:=get_viewport().gui_get_focus_owner()
			if focused is Button and pockets.actions.is_ancestor_of(focused) and not focused.disabled: focused.pressed.emit()
		else: pockets.show_actions()
		return
	if _external_modal:
		var focus:=get_viewport().gui_get_focus_owner()
		if focus is Button and focus.is_visible_in_tree() and not focus.disabled and not _hints.is_ancestor_of(focus):
			focus.pressed.emit()
		return
	if _panel.detail.visible or _panel.turning: return
	for tile in _panel.tiles.values():
		if tile.selected and tile.is_visible_in_tree() and not tile.disabled:
			tile.pressed.emit();return

func _input(event: InputEvent) -> void:
	if narrative_active(): return
	if not visible: return
	if menu and menu.active: return
	if owned_modal_query.is_valid() and owned_modal_query.call(): return
	if not event is InputEventKey: return
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	if not event.pressed:
		if _panel_open or _panel_keys.has(key) or key in [KEY_ESCAPE,KEY_B,KEY_TAB,KEY_N]:
			_panel_keys.erase(key);get_viewport().set_input_as_handled()
		return
	if not _panel_open and (_panel_keys.has(key) or (_activation_frame==Engine.get_process_frames() and key in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE])):
		_panel_keys[key]=true;get_viewport().set_input_as_handled();return
	if _panel_open:
		get_viewport().set_input_as_handled()
		if event.echo or _panel_keys.has(key): return
		_panel_keys[key]=true
		if key == KEY_ESCAPE:
			back()
		elif _tab == "map" and key in [KEY_UP, KEY_DOWN]:
			_panel.detail.scroll_vertical += -48 if key == KEY_UP else 48
		elif key in [KEY_B,KEY_TAB]:
			_toggle_panel()
		elif event.shift_pressed and key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN] and (_pocket_mode or _service_mode):
			var step: int={KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-8,KEY_DOWN:8}[key]
			var reason: String=pockets.keyboard_sort(step) if _pocket_mode else services.keyboard_sort(step)
			if reason!="": _panel_feedback.text=reason
		elif _service_mode and services.actions.visible and key in [KEY_LEFT,KEY_RIGHT]:
			if services.is_buying():
				if key==KEY_LEFT: services.adjust_buy_amount(-1)
				else: services.adjust_buy_amount(1)
			else: services.move_action_selection(-1 if key==KEY_LEFT else 1)
		elif _service_mode and services.actions.visible and key >= KEY_0 and key <= KEY_9:
			var action_index:=key-KEY_1
			var actions: Array[Button]=services.action_buttons()
			if services.is_buying(): actions=[services.buy_button()]
			if action_index>=0 and action_index<actions.size() and not services.action_closing: _activate_button(actions[action_index])
		elif _service_mode and key in [KEY_PAGEUP,KEY_PAGEDOWN]:
			if not services.actions.visible: services.turn(services.selected_pool,-1 if key==KEY_PAGEUP else 1)
		elif _service_mode and services.actions.visible and key in [KEY_UP,KEY_DOWN]:
			services.move_action_selection(-1 if key==KEY_UP else 1)
		elif _service_mode and key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			services.move_selection({KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-8,KEY_DOWN:8}[key])
		elif _service_mode and key in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]:
			_activate_selection()
		elif _pocket_mode and pockets.actions.visible and key >= KEY_0 and key <= KEY_9:
			var action_index:=key-KEY_1
			var actions: Array[Button]=pockets.action_buttons()
			if action_index>=0 and action_index<actions.size(): _activate_button(actions[action_index])
		elif _pocket_mode and pockets.actions.visible and key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			pockets.move_action_selection(-1 if key in [KEY_LEFT,KEY_UP] else 1)
		elif _pocket_mode and key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			pockets.move_selection({KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-8,KEY_DOWN:8}[key])
		elif _pocket_mode and key in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]:
			_activate_selection()
		elif key==KEY_N:
			open_tab("notes")
		elif notebook.visible and key in [KEY_PAGEUP,KEY_PAGEDOWN]:
			notebook.turn_page(-1 if key==KEY_PAGEUP else 1)
		elif notebook.visible and key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			notebook.move_selection({KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-3,KEY_DOWN:3}[key])
		elif notebook.visible and key in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]:
			_activate_selection()
		elif key in [KEY_LEFT,KEY_RIGHT] and not _panel.detail.visible: _panel.flip(1-_panel.page)
		elif key == KEY_UP and not _panel.detail.visible and not notebook.visible: _panel.move_selection(-1)
		elif key == KEY_DOWN and not _panel.detail.visible and not notebook.visible: _panel.move_selection(1)
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE] and not _panel.detail.visible: _activate_selection()
		elif key in [KEY_C,KEY_P]:
			command_requested.emit("camera" if key == KEY_C else "grade")
		elif key in [KEY_F5,KEY_F9]:
			if key == KEY_F5: command_requested.emit("save")
			else: menu.show_menu("load")
		else: return
		get_viewport().set_input_as_handled()
	elif key in [KEY_N,KEY_B,KEY_TAB]:
		get_viewport().set_input_as_handled()
		if event.echo or _panel_keys.has(key): return
		_panel_keys[key]=true
		command_requested.emit("notes" if key==KEY_N else "bag")

func toast(text: String, seconds := 2.4) -> void:
	if menu and menu.active:
		menu.note(text)
		return
	_toast.text = text;_toast_left = seconds;_toast_elapsed=0
	_toast.visible_characters=-1
	_toast_box.reset_size();_layout_notice()
	_toast_box.visible = text != "";_toast_box.modulate.a = 1

func set_diving(on: bool) -> void:
	_diving = on;_dive_controls.visible = on;_dive_status.visible = on;_dive_btn.text = "上浮" if on else "潜水"
	if not on: _dive_zone = "";_depth = -1;_air_ratio = -1
	_panel.update_context(_diving,_air_ratio,_depth)

func set_dive_air(ratio: float, lamp_on: bool, found: int, total: int) -> void:
	_air_ratio = clampf(ratio,0,1);_lamp_on = lamp_on;_found = found;_found_total = total
	_panel.update_context(_diving,_air_ratio,_depth)
	_dive_status.text = "氧气 %d%% · 水深 %s · 头灯%s · 发现 %d/%d" % [roundi(_air_ratio*100),"%.0fm" % _depth if _depth >= 0 else "—","开" if lamp_on else "关",found,total]
	_dive_status.add_theme_color_override("font_color",air_color(_air_ratio) if _air_ratio <= 0.30 else Color.WHITE)

static func air_color(ratio: float) -> Color:
	if ratio <= 0.15: return Color("#D4573F")
	if ratio <= 0.30: return Color("#E08B4A")
	return Color("#4E9FC4")

func set_dive_zone(name: String) -> void:
	_dive_zone = name

func set_dive_depth(depth: float) -> void:
	_depth = depth
	_panel.update_context(_diving,_air_ratio,_depth)

func note_zoom(ratio: float) -> void:
	if not _diving:
		_zoom.text="  视野 %d%%  " % roundi(ratio*100)
		_zoom_left=1.2

func set_follow_locked(on: bool) -> void:
	corner.set_follow_locked(on)

## 按主线解锁进度刷新入口状态：侧栏图标置灰并写明线索，面板内点未解锁页签给出原因。
func refresh_feature_locks() -> void:
	# 主线未解锁的功能入口整体隐藏，解锁后才出现；不显示灰色占位按钮。
	if corner != null and corner.buttons != null:
		var base_hints := {"shop": "商店", "storage": "仓库", "craft": "建造手册", "dive": "潜水"}
		for pair in [["shop", "shop_general"], ["storage", "storage"], ["craft", "craft"], ["dive", "diving"]]:
			var kind := str(pair[0])
			if not corner.buttons.has(kind): continue
			var button: BaseButton = corner.buttons[kind]
			var locked := lock_text(str(pair[1])) != ""
			button.visible = not locked
			button.modulate = Color.WHITE
			button.tooltip_text = str(base_hints.get(kind, ""))
	if _panel != null and _panel.tiles != null:
		for pair in [["build", "craft"], ["storage", "storage"], ["dive", "diving"]]:
			var tile_id := str(pair[0])
			if not _panel.tiles.has(tile_id): continue
			_panel.tiles[tile_id].visible = lock_text(str(pair[1])) == ""
	if _room_decorate != null:
		_room_decorate.disabled = false
		_room_decorate.modulate = Color.WHITE
		_room_decorate.tooltip_text = "装饰卧室 · I"
	if _dive_btn != null:
		# 该按钮初始即隐藏（旧调试用），这里只同步可用性，不改它的显隐。
		_dive_btn.disabled = lock_text("diving") != ""
		_dive_btn.tooltip_text = ""
	refresh_journey_task()

func refresh_journey_task() -> void:
	if _journey_task_card == null or _journey_task_label == null: return
	if not journey_task_query.is_valid():
		_journey_task_card.hide()
		return
	var value: Variant = journey_task_query.call()
	if not value is Dictionary or (value as Dictionary).is_empty():
		_journey_task_card.hide()
		return
	var task: Dictionary = value
	var pending := int(task.get("pending", 1))
	var text := "小任务 · %s" % str(task.get("title", ""))
	if pending > 1: text += "（共 %d 项待完成）" % pending
	text += "\n" + str(task.get("guide", ""))
	_journey_task_label.text = text
	_journey_task_card.reset_size()
	_journey_task_card.visible = not _panel_open and not _external_modal and not _diving and not narrative_active()

func lock_text(feature: String) -> String:
	if journey_query.is_valid():
		var value: Variant = journey_query.call(feature)
		if value is String: return value
	return ""

## Read-only presentation snapshot for diagnostics; never exposes mutable owner state.
func presentation_snapshot() -> Dictionary:
	return {"open":_panel_open,"page":_panel.page,"diving":_diving,"depth":_depth,"oxygen":_air_ratio,"clock":"—","tide":"—","turning":_panel.turning}

func _refresh() -> void:
	_refresh_pending = false
	_actual_refresh_count += 1
	if _res_label == null: return
	_res_label.text = "瓶盖 %d" % economy.count("coins")
	corner.capacity.text="背包 %d / %d" % [economy.inventory.slots_used(),economy.inventory.capacity()]
	for entry in _panel.harvest_specs:
		var id: String = entry[0]
		var count: int = economy.count(id)
		_panel.tiles[id].set_amount(count,_initialized_counts)
		if _initialized_counts and count > int(_counts.get(id,0)): _panel.fly_in(id)
		_counts[id] = count
	_initialized_counts = true
	if _panel_open: _refresh_panel()

func _queue_refresh() -> void:
	_refresh_request_count += 1
	_refresh_pending = true
	if _refresh_deferred: return
	_refresh_deferred = true
	call_deferred("_flush_refresh")

func _flush_refresh() -> void:
	_refresh_deferred = false
	if not _refresh_pending: return
	_refresh_pending = false
	_refresh()

func _process(delta: float) -> void:
	if _root.size != _layout_size: _layout()
	corner.status.visible=not _panel_open and not _external_modal and not menu.active and not _diving
	_panel_feedback.visible=_panel_open and not notebook.visible and not _panel_feedback.text.is_empty() and not menu.active and not _external_modal
	corner.place(_root.size)
	if notebook.visible:
		_note_tick+=delta
		if _note_tick>=1.0: _note_tick=0.0;notebook.refresh()
	if _toast_left > 0:
		_toast_box.visible=not corner.expanded
		_toast_elapsed += delta
		_toast.visible_characters = -1
		_toast_left -= delta;_toast_box.modulate.a = clampf(_toast_left/0.9,0,1)
		if _toast_left <= 0: _toast_box.hide()
	_toast_tag.visible=false
	_toast_tag.modulate=_toast_box.modulate
	_zoom_left=maxf(0,_zoom_left-delta)
	_zoom.visible=_zoom_left>0 and not _panel_open and not _external_modal and not menu.active and not narrative_active()
	_tick_build_rows();_tick_plant_rows();refresh_journey_task()

func _item_tile(id: String, count: int) -> Button:
	var tile := preload("res://src/ui/ac_icon.gd").new()
	tile.font=_font;tile.kind=id;tile.caption=ItemDBLib.label(id)
	tile.tint=ItemDBLib.color(id).lerp(Cozy.CREAM,0.38)
	tile.amount=count;tile.shown_amount=count
	return tile

func _refresh_storage() -> void:
	_tab_body.add_child(_label("口袋里的宝贝   ·   %d / %d 格" % [economy.inventory.slots_used(),economy.inventory.capacity()],21))
	var selected_name := _label("选择一件随身物品",22,Cozy.CREAM)
	selected_name.set_meta("island_label",true)
	selected_name.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	var tag_style:=Cozy.surface(Cozy.TEAL,22);tag_style.content_margin_top=5;tag_style.content_margin_bottom=5
	selected_name.add_theme_stylebox_override("normal",tag_style)
	_tab_body.add_child(selected_name)
	var grid := GridContainer.new();grid.name="PocketSlots";grid.columns=8
	grid.add_theme_constant_override("h_separation",10);grid.add_theme_constant_override("v_separation",10)
	_tab_body.add_child(grid)
	for id in ItemDBLib.all_ids():
		if ItemDBLib.is_currency(id) or economy.count(id) <= 0: continue
		var remaining: int=economy.count(id)
		while remaining > 0:
			var count_in_slot:=mini(remaining,ItemDBLib.stack_limit(id))
			var item := _item_tile(id,count_in_slot);item.pocket=true;grid.add_child(item)
			item.tooltip_text=ItemDBLib.label(id)
			item.mouse_entered.connect(func(): selected_name.text=ItemDBLib.label(id))
			item.focus_entered.connect(func(): selected_name.text=ItemDBLib.label(id))
			item.pressed.connect(func(): open_tab(id))
			remaining-=count_in_slot
	for slot in maxi(0,economy.inventory.capacity()-grid.get_child_count()):
		var empty:=preload("res://src/ui/ac_icon.gd").new()
		empty.pocket=true;empty.empty_slot=true;empty.disabled=true;empty.focus_mode=Control.FOCUS_NONE
		empty.mouse_filter=Control.MOUSE_FILTER_IGNORE;grid.add_child(empty)

	# 货币单独一行：它不占格，但需要随时可见。
	var purse := _label("瓶盖  %d" % economy.coins, 12, INK)
	_tab_body.add_child(purse)
	var tip := _label("点击物件查看用途；建设材料可以存入仓库。", 10, DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(300, 0)
	_tab_body.add_child(tip)

	if lock_text("storage") != "":
		var locked := _row(lock_text("storage"), "尚未解锁", false)
		_tab_body.add_child(locked.box)
	elif economy.facility_unlocked("warehouse"):
		var deposit := _row("材料仓库 %d/48 格 · 建设自动取料" % economy.warehouse.slots_used(), "材料一键入库", true)
		deposit.button.pressed.connect(func() -> void: _farm_action(economy.deposit_materials))
		_tab_body.add_child(deposit.box)
		for item in economy.warehouse.all():
			var id := str(item)
			var row := _row("%s ×%d" % [ItemDBLib.label(id), economy.warehouse.count(id)], "取回背包", true)
			row.button.pressed.connect(func() -> void: _farm_action(func() -> Dictionary: return economy.withdraw_material(id)))
			_tab_body.add_child(row.box)
	else:
		var storage := _row("建造材料仓库，腾出背包空间", "前往建设", true)
		storage.button.pressed.connect(func() -> void: open_tab(TAB_BUILD))
		_tab_body.add_child(storage.box)


## 种植页：选作物 + 每块地的实时状态。
func _refresh_plant() -> void:
	_plant_rows.clear()
	if economy.farm == null: return
	var farm = economy.farm
	_tab_body.add_child(_label("%s · 水壶 %d/%d · 瓶盖 %d" % [preload("res://src/time/world_clock.gd").date_text(farm.day), farm.watering_can, farm.WATER_CAPACITY, economy.coins], 12, INK))
	var rest := _row("睡一觉即换天：浇过水的作物醒来长一天，07:00 出货箱收货", "睡到06:00", true)
	rest.button.pressed.connect(func() -> void: rest_requested.emit())
	_tab_body.add_child(rest.box)
	var refill := _row("岸上补给 · 免费淡水", "补满水壶", true)
	refill.button.pressed.connect(func() -> void: _farm_action(func() -> Dictionary: return farm.refill()))
	_tab_body.add_child(refill.box)
	var crops := HBoxContainer.new();crops.add_theme_constant_override("separation",16);_tab_body.add_child(crops)
	for crop_id in farm.available_crops():
		var crop: Dictionary=farm.crop_def(crop_id)
		var chosen := str(crop_id)
		var panel := PanelContainer.new();panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var style := Cozy.surface(Color("#edf0d9"),24);style.shadow_size=0
		panel.add_theme_stylebox_override("panel",style);crops.add_child(panel)
		var row := VBoxContainer.new();row.add_theme_constant_override("separation",12);panel.add_child(row)
		var yield_id: String=str(crop.get("yield",{}).keys()[0])
		var select := _item_tile(yield_id,0);select.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		select.caption=str(crop.name);select.selected=farm.selected_crop==chosen
		select.pressed.connect(func(): farm.select_crop(chosen);_refresh_panel())
		row.add_child(select)
		var days := _label("%d 个浇水日" % int(crop.get("grow_days",0)),16);days.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;row.add_child(days)
		var seeds := _label("种子 ×%d" % economy.count(str(crop.seed)),15,DIM);seeds.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;row.add_child(seeds)
		var buy := _plain_button("购买 · %d瓶盖" % int(crop.seed_price))
		buy.tooltip_text="购买"+str(crop.name)+"种子"
		buy.pressed.connect(func(): _farm_action(func() -> Dictionary: return farm.buy_seed(chosen)))
		row.add_child(buy)
	if Scope.minimal():
		var shipping := _row("收获放进出货箱，每天 07:00 收货", "查看出货箱", true)
		shipping.button.pressed.connect(func(): open_tab("shipping"))
		_tab_body.add_child(shipping.box)
	else:
		var sell := _row("出售背包内全部农产品", "出售农产品", true)
		sell.button.pressed.connect(func(): _farm_action(economy.farm.sell_produce))
		_tab_body.add_child(sell.box)
	if economy.count("seed") > 0:
		var exchange := _row("旧种子 ×%d" % economy.count("seed"), "换生菜种子", true)
		exchange.button.pressed.connect(func() -> void: _farm_action(func() -> Dictionary: return farm.exchange_seed()))
		_tab_body.add_child(exchange.box)
	_tab_body.add_child(_label("走近菜箱，按 E 选种或浇水。每天浇一次，缺水只停长。", 10, INK))
	for spec_row in farm.plot_specs():
		if not Scope.zone_enabled(str(spec_row.zone)): continue
		var id := str(spec_row.id)
		var line := _row(_plot_line(id), "就近操作", true)
		line.button.pressed.connect(func() -> void:
			_toggle_panel()
			plot_focus_requested.emit(id))
		_tab_body.add_child(line.box)
		_plant_rows[id] = {"info":line.label,"button":line.button}

func _farm_action(action: Callable) -> void:
	if game_state.mode != game_state.Mode.ASHORE:
		toast("请先上岸使用补给服务")
		if _panel_open: _panel_feedback.text="请先上岸使用补给服务"
		return
	var result: Dictionary = action.call()
	var feedback:=str(result.get("blocked",result.get("message",result.get("reason","已完成"))))
	toast(feedback)
	if _panel_open: _panel_feedback.text=feedback
	_refresh_panel()


## 种植页一行：菜箱名 + 状态（未解锁时说明前置）。
func _plot_line(id: String) -> String:
	var row: Dictionary = economy.farm.spec(id)
	var name := str(row.get("name", id))
	var reason: String = economy.farm.access_reason(id)
	if reason != "": return "%s · %s" % [name, reason]
	return "%s  %s" % [name, economy.farm.status_text(id)]


func _site_name(id: String) -> String:
	var spec: Dictionary = economy.SITES.get(id, {})
	return str(spec.get("name", id))


func _refresh_build() -> void:
	_build_rows.clear()
	var goal: Dictionary = economy.goal_info()
	var heading := _label("小目标 · " + str(goal.name), 14)
	_tab_body.add_child(heading)
	var progress := _label(economy.construction_progress(goal.cost), 12)
	progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	progress.custom_minimum_size.x = 560
	_tab_body.add_child(progress)
	_tab_body.add_child(_label("数量合计背包与仓库；建好后自动推荐下一目标。", 11))
	var source := _label("木料／缆绳：sea采集 · 零件／玻璃：横滨铁道\n瓶盖：农产品出售或码头交单；打捞也能补充木料与零件。", 11)
	source.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tab_body.add_child(source)
	for id in economy.SITES.keys():
		var row := _row(_site_line(id), "前往", true)
		row.button.pressed.connect(func():
			_toggle_panel()
			site_focus_requested.emit(id))
		_tab_body.add_child(row.box)
		_build_rows[id] = {"info": row.label, "button": row.button}
		_add_goal_button(str(id))
	var tip := _label("点击建造牌即可前往交付；走开也不会停工。",
		10, DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(300, 0)
	_tab_body.add_child(tip)

	for id in economy.FACILITIES.keys():
		var f: Dictionary = economy.FACILITIES[id]
		var built := economy.facility_unlocked(id)
		var requirement: String = economy.facility_requirement_text(id)
		var text := "%s  %s" % [f.name, "已建成" if built else economy.construction_progress(f.cost)]
		if requirement != "": text += "\n" + requirement
		text += "\n" + str(f.description)
		var row2 := _row(text, "建造" if not built else "—", not built and economy.can_build_facility(id))
		row2.button.pressed.connect(func(): facility_build_requested.emit(id))
		_tab_body.add_child(row2.box)
		_add_goal_button(str(id))

	var ship_text := "小船 Lv.%d · %s\n2 级开放远海与平台种植床；3 级航速提高 15%%" % [economy.ship_level, economy.construction_progress(economy.ship_cost()) if economy.ship_level < 3 else "满级"]
	var row3 := _row(ship_text, "升级", economy.can_upgrade_ship())
	row3.button.pressed.connect(func(): ship_upgrade_requested.emit())
	_tab_body.add_child(row3.box)
	_add_goal_button("ship" if economy.ship_level < 2 else "ship3")


## 建造页一行：等级 / 下一级费用 / 施工进度。
func _site_line(id: String) -> String:
	var spec: Dictionary = economy.SITES[id]
	var level := economy.site_level(id)
	if economy.is_building(id):
		return "%s  Lv.%d → 施工中 %d%%（剩 %ds）" % [
			spec.name, level,
			int(economy.site_work_progress(id) * 100.0),
			int(ceil(economy.site_work_left(id)))]
	if economy.site_maxed(id):
		return "%s  Lv.%d（满级）" % [spec.name, level]
	return "%s  Lv.%d → Lv.%d  %s" % [
		spec.name, level, level + 1, economy.construction_progress(economy.site_next_cost(id))]


func _cost_text(cost: Dictionary) -> String:
	return economy.cost_text(cost)


func _row(text: String, action: String, enabled: bool) -> Dictionary:
	var panel := PanelContainer.new()
	var style := Cozy.surface(Color("#f1ecd9"),22);style.shadow_size=0
	style.content_margin_left=20;style.content_margin_right=20;style.content_margin_top=16;style.content_margin_bottom=16
	panel.add_theme_stylebox_override("panel",style)
	var box := HBoxContainer.new();box.add_theme_constant_override("separation",18);panel.add_child(box)
	var info := _label(text,17,INK);info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.x=330;info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_child(info)
	var button := _plain_button(action);button.custom_minimum_size.x=156;button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	button.disabled=not enabled;box.add_child(button)
	return {"box":panel,"button":button,"label":info}


## 种植页：只改文案，不重建（重建会丢按钮焦点、作物选择也会跳）。
func _tick_plant_rows() -> void:
	if not _panel_open or _tab != TAB_PLANT or _plant_rows.is_empty():
		return
	for id in _plant_rows.keys():
		var ref: Dictionary = _plant_rows[id]
		var text := _plot_line(str(id))
		if ref.info.text != text:
			ref.info.text = text


## 只有建造页打开时才刷新文案；不做整页重建，按钮焦点不会丢。
func _tick_build_rows() -> void:
	if not _panel_open or _tab != TAB_BUILD or _build_rows.is_empty():
		return
	for id in _build_rows.keys():
		var ref: Dictionary = _build_rows[id]
		var text := _site_line(id)
		if ref.info.text != text:
			ref.info.text = text
			var b: Button = ref.button
			b.text = "查看" if economy.is_building(id) else "前往"


func _add_goal_button(id: String) -> void:
	if economy.goal_complete(id): return
	var button := Button.new()
	button.text = "正在追踪" if str(economy.goal_info().id) == id else "设为小目标"
	button.disabled = str(economy.goal_info().id) == id
	button.pressed.connect(func() -> void: economy.track_goal(id))
	_tab_body.add_child(button)

func is_modal(ignore_world_actions := false) -> bool:
	return narrative_active() or _panel_open or _external_modal or (corner!=null and corner.expanded) or (not ignore_world_actions and world_actions != null and world_actions.is_open()) or (menu != null and menu.visible and get_tree().paused)

func camera_modal() -> bool:
	if owned_modal_camera_query.is_valid() and owned_modal_camera_query.call():
		return _panel_open or (menu!=null and menu.active)
	return is_modal()

func refresh_after_restore() -> void:
	refresh_view()

func bind_models() -> void:
	if pockets != null: pockets.inventory=economy.inventory
	if not economy.sites_changed.is_connected(_refresh_panel): economy.sites_changed.connect(_refresh_panel)
	if not economy.resources_changed.is_connected(_queue_refresh): economy.resources_changed.connect(_queue_refresh)
	if not economy.daily.changed.is_connected(_queue_refresh): economy.daily.changed.connect(_queue_refresh)
	if not economy.farm.plots_changed.is_connected(_queue_refresh): economy.farm.plots_changed.connect(_queue_refresh)
	_refresh()

## Public command/query boundary for scene composition and input routing.
func is_panel_open() -> bool: return _panel_open
func toggle_panel() -> void: _toggle_panel()
func refresh_view() -> void:
	_refresh()
	if _panel_open: _refresh_panel()
func toast_snapshot() -> Dictionary:
	return {"text":_toast.text if _toast != null else "none",
		"rect":_toast_box.get_global_rect() if _toast_box != null else Rect2(),
		"alpha":_toast_box.modulate.a if _toast_box != null else 0.0}

func show_dialogue(speaker: String, text: String) -> void:
	if dialogue == null:
		dialogue = preload("res://src/ui/character_dialogue.gd").new()
		add_child(dialogue)
	dialogue.show_line(speaker,text)

func narrative_active() -> bool:
	return is_instance_valid(dialogue) and dialogue.is_blocking()

func show_dialogue_sequence(lines: Array) -> void:
	if dialogue == null:
		dialogue = preload("res://src/ui/character_dialogue.gd").new()
		add_child(dialogue)
	_zoom_left=0.0
	_zoom.hide()
	dialogue.show_sequence(lines)

var _context_plot := ""
var _plot_command: Callable
## 渔场改造页的动作（2026-11-01 SEA-AQUA-R04）。
var _fishery_command: Callable

func open_plot(plot_id: String, command: Callable) -> void:
	_context_plot = plot_id
	_plot_command = command
	open_tab("plot_options")

## 打开「渔场改造」页。与种植页同一张卡片、同一套行列表。
func open_aqua_upgrade(command: Callable) -> void:
	_fishery_command = command
	open_tab("fishery_options")

func _pocket_options(id: String) -> Array:
	var options: Array = keepsake_options.call(id) if keepsake_options.is_valid() else []
	if str(ItemDBLib.get_item(id).get("category",""))=="seed": options.append({"id":"plant","label":"去种植"})
	if economy.daily.accepts(id): options.append({"id":"ship","label":"放入出货箱"})
	if lock_text("storage") == "": options.append({"id":"store","label":"存入保管仓库"})
	return options

func _pocket_command(id: String, action: String) -> void:
	if action.begins_with("keepsake_") and keepsake_command.is_valid():
		var result: Dictionary = keepsake_command.call(id, action)
		if result.get("ok", false):
			close_card()
			toast(str(result.get("message", "")))
		else: toast(str(result.get("reason", "暂时无法操作")))
		return
	match action:
		"plant": command_requested.emit("plant")
		"ship": _farm_action(func() -> Dictionary: return economy.daily.deposit(id,1))
		"store":
			if not _feature_allowed("storage"): return
			_farm_action(func() -> Dictionary: return economy.storage.deposit(id,1))

func _notebook_snapshot() -> Dictionary:
	var data: Dictionary = preload("res://src/ui/notebook_data.gd").entries(economy,
		calendar_query.call() if calendar_query.is_valid() else {}, ticket_query.call() if ticket_query.is_valid() else {},
		seed_outlets.call() if seed_outlets.is_valid() else {})
	# 未解锁功能的卡片/按钮不在笔记里出现；已解锁后原有内容原样恢复。
	if lock_text("shop_general") != "":
		for key in ["overview", "life", "plant"]:
			var kept: Array = []
			for row in data.get(key, []):
				if str(row.get("action", "")) == "shop":
					if str(row.get("id", "")) == "trade": continue
					row["action"] = ""; row["button"] = ""
				kept.append(row)
			data[key] = kept
	if lock_text("storage") != "":
		for key in ["overview", "life"]:
			data[key] = data.get(key, []).filter(func(row): return str(row.get("action", "")) != "storage")
	if festival_query.is_valid():
		var invitation: Dictionary = festival_query.call()
		data["life"].push_front(invitation)
		data["overview"].insert(1,invitation)
	if sea_lights_query.is_valid():
		var lights: Dictionary = sea_lights_query.call()
		if not lights.is_empty():
			data["life"].insert(1,lights)
			data["overview"].insert(2,lights)
	if ranch_query.is_valid():
		var ranch_card: Dictionary = ranch_query.call()
		if not ranch_card.is_empty():
			data["life"].push_front(ranch_card)
			data["overview"].append(ranch_card)
	if lock_text("fishery") == "" and economy.fishery.unlocked:
		data["life"].append(preload("res://src/ui/notebook_data.gd").card(
			"fishery", "家园渔场", "fish", "可收 %d / %d 条" % [economy.fishery.pending,economy.fishery.CAPACITY],
			"家园打捞台", "每四个游戏小时增加三条鱼。收满就会停下，记得带够背包空间。",
			["整批带走，背包装不下就先留在渔场。"], "map","打开航海图"))
	if journey_tasks_query.is_valid():
		var tasks: Variant = journey_tasks_query.call()
		if tasks is Dictionary and not (tasks as Dictionary).is_empty():
			data["overview"].append(tasks)
	return data

func _notebook_command(command: String) -> void:
	if command.begins_with("story:"):
		story_requested.emit(command.trim_prefix("story:"))
		notebook.refresh()
	elif command.begins_with("visit:"):
		close_card()
		neighbor_requested.emit(command.trim_prefix("visit:"))
	elif command.begins_with("plot:"):
		close_card();plot_focus_requested.emit(command.trim_prefix("plot:"))
	elif command=="gardener_letter":
		close_card()
		gardener_letter_requested.emit()
	elif command=="sea_lights":
		close_card()
		sea_lights_requested.emit()
	elif command=="festival":
		close_card()
		festival_requested.emit()
	elif command=="ranch_letter":
		close_card()
		ranch_letter_requested.emit()
	elif command=="map": open_tab("map")
	else: command_requested.emit(command)

func open_world_actions(anchor: Callable, options: Array, hint := "", screen_fallback := Vector2.INF) -> void:
	close_card()
	world_actions.open(anchor,options,hint,screen_fallback)

func _service_snapshot(service: String) -> Dictionary:
	var pending: Dictionary=economy.daily.query()
	var coins:=economy.count("coins")
	var catalog: Array=[]
	var shop_snapshot: Dictionary={}
	if service=="shop":
		if shop_query.is_valid():
			shop_snapshot=shop_query.call()
			catalog=shop_snapshot.catalog
			coins=int(shop_snapshot.coins)
		else:
			# 未注入时仅保留孤立测试使用的旧路径。
			for crop in economy.farm.crop_definitions():
				if economy.farm.has_method("crop_access_reason") and economy.farm.crop_access_reason(crop) != "": continue
				var definition: Dictionary=economy.farm.crop_def(crop)
				var seed_id:=str(definition.seed)
				var price:=int(definition.seed_price)
				catalog.append({"id":seed_id,"crop":str(crop),"count":0,"price":price,
					"max_buy":_buy_limit(seed_id,price,coins)})
			catalog.append({"id":"soil","crop":"soil","count":0,"price":preload("res://src/building/material_shop.gd").PRICE,
				"max_buy":_buy_limit("soil",preload("res://src/building/material_shop.gd").PRICE,coins)})
	var accepted: Array=[]
	for id in ItemDBLib.all_ids():
		if economy.daily.accepts(id): accepted.append(id)
	var snapshot: Dictionary={"bag":economy.inventory.all(),"bag_capacity":economy.inventory.capacity(),
		"other":pending.items if service=="shipping" else economy.warehouse.all(),
		"other_capacity":int(pending.capacity) if service=="shipping" else economy.warehouse.capacity(),
		# 玩家拖拽整理出的次序。界面据此排格子，拖完立即重排。
		"bag_order":economy.inventory.ordered_ids(),
		"other_order":[] if service=="shipping" else economy.warehouse.ordered_ids(),
		"coins":coins,"expected":int(pending.expected),"catalog":catalog,"accepts":accepted}
	if not shop_snapshot.is_empty():
		snapshot["shop_name"]=shop_snapshot.display_name
		snapshot["caption"]=shop_snapshot.caption
	return snapshot

## 一次最多能买几个：瓶盖够多少份、背包又还放得下多少，取小的那个。
##
## 界面上的 + 按钮靠这个封顶。封顶而不是"点过头再报错"：
## 让玩家能一直点到买不起，是最容易让人误会的交互。
func _buy_limit(id: String, price: int, coins: int) -> int:
	var by_coin:=999 if price<=0 else int(coins/price)
	return maxi(0,mini(by_coin,economy.inventory.room_for(id)))


## 口袋里拖拽整理：把 from 放到 to 的位置（to 为空串=挪到末尾）。
##
## 顺序是 Inventory 的状态，界面只是发起方；改完直接重开同一页，
## 让玩家立刻看到结果，不必关掉面板再开一次。
func _service_sort(from_id: String, to_id: String) -> void:
	# 拆成两行：`var moved: bool = a if c else b` 在 4.6 里推断不出类型，
	# 会直接变成脚本解析错误（整份 hud.gd 无法加载），不是行为问题。
	var moved: bool = false
	if to_id == "":
		moved = economy.inventory.move_to_end(from_id)
	else:
		moved = economy.inventory.move_item(from_id, to_id)
	if not moved:
		_panel_feedback.text="位置未改变"
		return
	if _pocket_mode: pockets.refresh()
	elif _service_mode: services.refresh(_tab)
	_panel_feedback.text="已整理 %s%s · 焦点跟随物品" % [ItemDBLib.label(from_id),"到末尾" if to_id=="" else "，与%s换位" % ItemDBLib.label(to_id)]


func _service_command(id: String, action: String, amount: int) -> void:
	var service:=_tab
	_farm_action(func() -> Dictionary:
		if action=="buy":
			if shop_buy.is_valid(): return shop_buy.call(id,amount)
			return material_shop.buy_soil(amount) if id=="soil" else economy.farm.buy_seed(id,amount)
		if service=="shipping": return economy.daily.deposit(id,amount) if action=="deposit" else economy.daily.withdraw(id,amount)
		return economy.storage.deposit(id,amount) if action=="deposit" else economy.storage.withdraw(id,amount))
