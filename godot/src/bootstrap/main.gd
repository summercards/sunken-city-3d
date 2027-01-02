extends Node3D
## sea Godot 版主场景。
##
## 结构（装配式：场景内容都在 tscn 里，代码只负责接线）：
##   Environment/Lights  —— 对齐网页版的灯光与雾
##   World/Environment   —— scenes/world/environment.tscn（外围沉没街区）
##   World/Zones/<区块>  —— scenes/zones/*.tscn，每个区块一个场景
##   Water               —— 原生水面着色器
##   Boat / Birds        —— 原生动画
##   Camera / HUD / 锚标 —— 原生交互
##
## 调试：`Godot --path . -- --capture` 会在 outputs/godot-preview.png 落一张图后退出。

const BodyScale = preload("res://src/avatar/avatar_dimensions.gd")
var navigation = preload("res://src/navigation/water_navigation.gd").new()
const WATER_LEVEL := 1.12
## 渲染后端差异（Reverse-Z 只存在于 Forward+），详见该脚本。
const RenderFlagsLib = preload("res://src/rendering/render_flags.gd")
const OrbitCamScript = preload("res://src/camera/orbit_camera.gd")
const WaterSurfaceScript = preload("res://src/rendering/water_surface.gd")
const GullFlockScript = preload("res://src/ambient/building_gull_flock.gd")
const GullGroupScript = preload("res://src/ambient/gull_flock_group.gd")
const HUDScript = preload("res://src/ui/hud.gd")
const Cozy = preload("res://src/ui/cozy_ui.gd")
const MarkersScript = preload("res://src/ui/landing_markers.gd")
const CharacterScript = preload("res://src/player/character.gd")
const PropsScript = preload("res://src/pickups/sea_props.gd")
const DiveSession = preload("res://src/diving/dive_session.gd")
const KeepsakeService = preload("res://src/keepsakes/keepsake_service.gd")
const KeepsakeSnapshot = preload("res://src/keepsakes/keepsake_snapshot.gd")
const RoomDecoration = preload("res://src/room/room_decoration_controller.gd")
const GatherFieldScript = preload("res://src/gathering/gather_field.gd")
const BuildFieldScript = preload("res://src/construction/build_field.gd")
const FarmFieldScript = preload("res://src/farming/farm_field.gd")
const InteractorScript = preload("res://src/interaction/interactor.gd")
const PromptScript = preload("res://src/interaction/interact_prompt.gd")
const ColorGradeScript = preload("res://src/rendering/color_grade_panel.gd")
const CameraPanelScript = preload("res://src/camera/camera_panel.gd")
const HoverCardScript = preload("res://src/interaction/hover_card.gd")
const SalvagePanelScript = preload("res://src/salvage/salvage_panel.gd")
const OrderPanelScript = preload("res://src/orders/order_panel.gd")
const SalvageModelLib = preload("res://src/salvage/salvage.gd")
const FishingRigScript = preload("res://src/fishing/fishing_rig.gd")
const FishingActionScript = preload("res://src/player/animation/fishing_action.gd")
const FishCatalog = preload("res://src/fishing/fish_catalog.gd")
const ItemDB = preload("res://src/inventory/item_db.gd")
const SaveGameLib = preload("res://src/save/save_game.gd")
const NpcServiceScript = preload("res://src/npc/npc_service.gd")
const NpcCatalog = preload("res://src/npc/npc_catalog.gd")
const ShopServiceScript = preload("res://src/shop/shop_service.gd")
const WorkshopHostScript = preload("res://src/workshop/host.gd")

## 自动存档间隔（秒）：太勤会在航行中反复写盘，太稀又容易丢进度。
const AUTOSAVE_SECONDS := 120.0

var cam: Camera3D
var boat: Node3D
var pelagic_life := preload("res://src/ambient/pelagic_life.gd").new()
var bird_root: Node3D
var world_root: Node3D
var environment: Node3D
var zones_root: Node3D
var hud: CanvasLayer
var markers: CanvasLayer
var water_mat: ShaderMaterial
var water_node: MeshInstance3D
var world_env: WorldEnvironment
var player: Node3D
var building = preload("res://src/building/building_service.gd").new()
var building_world: Node3D
var building_boundary: RefCounted
var building_controller: Node3D
var building_access: Node
var props: Node3D
var build_field: Node3D
var farm_field: Node3D
var dive: Node
var gather: Node3D
var interactor: Node3D
## 故意不加静态类型：ColorGradePanel 的 set_open/set_values 在 CanvasLayer 基类上不存在。
var grade = null
## 相机面板（C 键）：一键把镜头送到最近/最远，便于观察细节与全景。
var cam_panel = null
var prompt: CanvasLayer
## 悬停铭牌 / 落点环 / 打捞面板：网页版里都是「操作反馈」，这里各自一个节点。
var hover = null
var salvage_panel = null
var salvage_winch: Node3D
## 码头订单板：世界里的板子 + 面板。规则在 `Economy.orders`（OrderBoard）。
var trade_board: Node3D
## Authored fishery projection, driven only by FisheryModel.unlocked.
var _fishery_visual: Node3D
var _fishery_harvest: Node3D
var _fishery_marker: CanvasLayer
var _fishery_schools: Node3D
var order_panel = null
## 岸线占用缓存，供漂流物和建造查询。
var _shore_shapes: Array = []
## 上一帧的相机距离（判断是否在缩放）。
var _zoom_seen := 0.0
var actor_controller = preload("res://src/player/actor_controller.gd").new()
## SEA-ROOM：房间状态（床的摆放 / 在不在屋里）与进出过场。
## 房间是 `World/Interior` 下的一个区块（zone_id="room"），和其它区块共用行走接口。
var room_service = preload("res://src/room/room_service.gd").new()
var room_controller = preload("res://src/room/room_controller.gd").new()
var room: Node3D
var room_decoration: RoomDecoration
var keepsakes: KeepsakeService
var sunroom_surface: Node3D
var sunroom_view: Node3D
## 截图/回归用：把鼠标「钉」在某个屏幕位置（真实鼠标在 headless 截图里永远在 0,0）。
var _debug_mouse := ""
var _surface_lights: Array = []

var _zone_nodes: Dictionary = {}
var _walking: bool:
	get: return actor_controller.walking()
## 岸上「朝谁操作」的仲裁带宽（与 Interactor.FACING_TIE 同值，见那里注释）。
const FACING_TIE := 0.08
## 按 E 上/下船后的冷却（秒）。切换是一次性动作：按住不放时键盘只会补 echo 事件，
## 但「走位到一半再按一下」会立刻反向 —— 表现为刚上船又上岸。0.35 秒足够过场起势，
## 又不会让有意连按失效（真连按通常是误触，本来就该被吞掉）。
const BOAT_KEY_COOLDOWN := 0.35
var _boat_key_left := 0.0
var _boat_wait_for_neutral := false
var _surface_has_focus := true

var _t := 0.0
var _ripples := PackedVector4Array()
var _press_pos := Vector2.ZERO
var _world_press := false
var _dragged := false
var _pending_pick := {}
## 拾取进度条（漂流浮木 / 鱼群）。故意不加静态类型：
## PickupProgress 的 begin/set_ratio/refresh 等方法不在 CanvasLayer 基类上。
var pickup_progress = null
## 打捞从船已停稳且目标在范围内时开始计时。
const PICK_PHASE_IDLE := 0
const PICK_PHASE_GATHERING := 2

## 打捞耗时（秒）。这是本轮新增的玩法时长（原先到站瞬收）。
##   浮木 1.2 秒：木头捆就在船舷边，弯腰一捞。
## 只决定「停下之后捞多久」，不影响航速、奖励数量与掉率。
const PICK_GATHER_CRATE := 1.2

var _pick_phase := PICK_PHASE_IDLE
## 当前阶段剩余秒数（只有 GATHERING 用）。
var _pick_left := 0.0
## 当前这次打捞的总时长（用来算比例，避免每帧再查类型）。
var _pick_span := 1.0

## ---- 钓鱼（SEA-FISHING）----------------------------------------------------
##
## 入口只有两个：Alt 环「钓鱼」与 E 键近距 / 点击鱼群。两者最终都走 `_start_fishing()`。
## 2026-12-10 用户要求「钓鱼只能在原来的采集鱼的地方进行钓鱼」「进入这个区域才能钓鱼」
## 「每个鱼的区域只能钓到一只鱼」：没有鱼群区域时**不抛竿**，只给一句原因。
## 表现（手臂 / 竿 / 线 / 浮漂 / 渔获）由 fishing_action.gd + fishing_rig.gd 负责，
## 规则（阶段、咬钩、结算）由 Economy.fishing 负责；主场景只做接线与提示。
var fishing_rig: Node3D
var fishing_action: RefCounted
## 这一竿锁定的鱼群（结算成功后要把它从 props 里移除）。空 = 不在任何鱼群上钓。
var _fishing_school: Dictionary = {}
## 钓鱼进行中（含 hold 举鱼待选）—— 期间挡住方向键、上下船、潜水与再抛竿。
var _fishing_engaged := false
## 落水点要离船多远才算「开阔水面」。船尾凳在 z=1.50、船半宽约 1.1 m。
const FISHING_ANCHOR_REACH := 3.4
const FISHING_ANCHOR_SIDE := -1.6
## 举鱼待选的两个气泡（放生 / 收回包裹）是否已经弹出来。
## 规则层 hold 不自动超时（用户拍板「一直等玩家选」），所以气泡必须由主场景开一次，
## 并且不能因为「气泡开着 = modal」被 `_update_fishing` 误判成「输入被占」而强制收竿。
var _fishing_choice_open := false
## 存档：当前槽位路径、自动存档倒计时、是否允许自动存档（截图/自检时关掉）。
var _save_path := SaveGameLib.SLOT_PATH
var _autosave_left := AUTOSAVE_SECONDS
var _autosave_on := true
var _save_protected := false
var save_registry = preload("res://src/save/snapshot_registry.gd").new()
var festivals := preload("res://src/facilities/season_gathering.gd").new()
var world_clock = preload("res://src/time/world_clock.gd").new()
var weather_service = preload("res://src/weather/weather_service.gd").new()
var npc_service = NpcServiceScript.new()
var shop_service = ShopServiceScript.new()
var npc_world_presenter
var coffehouse_gameplay
## 菜园桥招呼：台词表、气泡节点、当天是否已经喊过。
## 「今天喊过」只活在本次运行里：NPC 存档有严格字段校验，塞新字段会让旧档拒绝加载，
## 存档是核心资产，这里宁可不持久化。读档后当天可再喊一次，属已知取舍。
const GARDEN_GREETINGS := "res://assets/data/npc/greetings.json"
## 招呼触发半径（水平 XZ，米）。
##
## 原来 16 米要求把船贴到楼下才触发，玩家基本看不到。改为 32 米：
## 主航道正常经过就能触发，配合放大后的气泡在远处也读得清。
const Ticket = preload("res://src/goals/return_ticket.gd")
const GARDEN_GREETING_RADIUS: float = Ticket.HAIL_RADIUS[Ticket.GARDENER]
var _ticket := Ticket.new()
var _guide := preload("res://src/ui/neighbor_guide.gd").new()
var _tracked_neighbor := ""
var _new_greeting := ""
## 气泡停留秒数：从「远处看到」到「读完一句」需要更久，4.5 秒在 32 米外偏短。
const GARDEN_GREETING_HOLD := 7.5
var _garden_lines: Array = []
var _garden_bubble: Control
var _garden_spoken_day := -1
var _garden_probe_cooldown := 0.0
var shop_panel
var npc_career_panel
var npc_careers
var keepsake_repairs
var tide_post = preload("res://src/goals/tide_post.gd").new()
var receiver = preload("res://src/ui/tide_receiver.gd").new()
var mail_key := Button.new()
var _mail_day := 0
var ninth_picture = preload("res://src/goals/ninth_picture.gd").new()
## 新手旅程功能解锁进度（SEA-QUEST-R09）。默认为既有旅程全解锁；新旅程建档成功时重置并按主线随行解锁。
var home_projects = preload("res://src/building/home_projects.gd").new()
var ranch = preload("res://src/facilities/ranch_controller.gd").new()
var journey = preload("res://src/goals/journey_progress.gd").new()
var workshop_host
var _npc_previous_modal_query: Callable
var _npc_previous_modal_close: Callable
var _npc_previous_modal_input: Callable
var _npc_previous_modal_camera_query: Callable
var weather_view: Node2D
var _sea_home: Vector2
var _outfit = preload("res://src/ship/vessel_outfit.gd").new()
var hold_panel = preload("res://src/ship/hold_panel.gd").new()
var ship_cabin = preload("res://src/ship/cabin.gd").new()
var dredge_view = preload("res://src/ship/dredge_view.gd").new()
var _vessel_spec := {}
var _fit = preload("res://src/ship/vessel_fit.gd").new()
var _voyage_label := Label.new()
var _storm_strength := 0.0
## 昼夜光照。时段不再靠屏幕叠加伪造，而是真的去动太阳、环境光、天空与水面反射；
## 资源里的值是它的09:00基准，见 `src/rendering/daylight_rig.gd`。
## 不写 `DaylightRig` 类型注解：新脚本首次导入前全局类名还没注册，
## 带注解会让整个主场景在这一帧解析失败。
var daylight_rig
var sleep_cycle: Node
var sleep_curtain: CanvasLayer
## 「体力见底」的强制休息正在进行（台词 → 黑幕过场）。期间吞掉全部输入，
## 也不再重复触发第二遍。SEA-ENERGY-R04。
var _exhausted_rest := false
var _exhausted_generation := 0
## 黑幕里那句「啊，太累了…」停留多久再收幕（秒）。
const EXHAUSTED_LINE_SECONDS := 2.6
var _sleep_ui_layers: Array = []
var _sleep_calendar_visible := false
var _calendar_label: Label


const CozyUI = preload("res://src/ui/cozy_ui.gd")
func _cozy_node_added(node: Node) -> void:
	if node is Control and is_ancestor_of(node): CozyUI.apply_instance.call_deferred(node.get_instance_id())

func _apply_cozy_ui() -> void:
	CozyUI.apply_tree(self)

var start_screen: CanvasLayer
var avatar_profile = preload("res://src/avatar/avatar_profile.gd").new()
var avatar_session: Node
var arrival_flow: Node
var first_days = preload("res://src/goals/first_days.gd").new()
var _first_note = preload("res://src/goals/first_days_note.gd").new()
var _note_refresh := 0.0
var title_camera = preload("res://src/camera/title_camera.gd").new()
var _title_active := false
var _title_layers: Array = []
var _title_props: Dictionary = {}
var _title_economy_ticking := true
const Scope = preload("res://src/core/play_scope.gd")
const MaterialParamGuard = preload("res://src/rendering/material_param_guard.gd")
var quick_tools: Node

func _ready() -> void:
	# 材质参数只存在 .tres 里，编辑器保存时可能整批被清空且不报错（详见该脚本注释）。
	# 先把缺的补回内存，任何几何都不会因此变白。
	MaterialParamGuard.enforce()
	# 水面是接近纯色的大渐变，8 位输出会出现一圈圈可见色阶（网页版有轻微噪声盖住）。
	# 开启去色带比往 shader 里掺噪点干净，也不会让静态截图变脏。
	get_viewport().use_debanding = true
	navigation.shape_query = func(): return _water_shapes() + (building_world.water_shapes() if building_world!=null else [])
	Zones.zone_enabled_query = Scope.zone_enabled
	# Free ocean construction shares an unbounded sea with sailing. HOME_WATER
	# remains the pickup population area, not a build/sail/camera fence.
	navigation.allowed_area=Rect2()
	Zones.far_sea_query = func() -> bool: return GameState.far_sea_unlocked
	_setup_environment()
	_setup_lights()
	_setup_scene()
	_setup_sunroom()
	_setup_gather()
	_setup_build()
	_setup_farm()
	_setup_water()
	_setup_boat()
	_setup_birds()
	_setup_camera()
	_setup_camera_panel()
	_setup_markers()
	_setup_player()
	var subject := _surface_camera_subject()
	cam.follow_subject = subject
	cam.target = subject.global_position + Vector3.UP*BodyScale.CAMERA_FOCUS
	cam.apply_pose()
	_setup_props()
	_setup_pickup_progress()
	_setup_fishing()
	_setup_dive()
	_setup_hud()
	_setup_shipping_box()
	_setup_prompt()
	_setup_grade()
	_setup_salvage()
	_setup_trade()
	_setup_hover()
	_apply_play_scope()
	hud.presenter_sources = {"camera":cam_panel,"grade":grade,"orders":order_panel,"salvage":salvage_panel,"prompt":prompt,"hover":hover}
	_setup_actor_controller()
	_setup_ladders()
	ensure_move_keys()
	get_window().focus_exited.connect(_on_surface_focus_exited)
	get_window().focus_entered.connect(_on_surface_focus_entered)
	_setup_calendar()
	_setup_sleep()
	_setup_room()
	_setup_building()
	_setup_npc_systems()
	_setup_coffehouse()
	_setup_workshop()
	_setup_quick_tools()
	_setup_keepsakes()
	_setup_room_decoration()
	_setup_first_days()
	_setup_ranch()
	_setup_save_registry()
	_setup_avatar()
	# 提前准备漂流物和建造所需的水域占用查询。
	call_deferred("_warm_water_shapes")
	get_tree().node_added.connect(_cozy_node_added)
	call_deferred("_apply_cozy_ui")
	_log_render_settings()
	var args := OS.get_cmdline_user_args()
	# 读档必须在 --zone / --grant 这些调试参数之前：
	# 否则存档会把调试参数覆盖掉（或者反过来，看起来像「存档丢了」）。
	for a in args:
		if a.begins_with("--savepath="):
			# 槽位也要先定：--saveshot 在同一条参数表里可能排在它前面。
			_save_path = a.trim_prefix("--savepath=")
	var explicit_load := false
	for a in args:
		if a == "--load" or a.begins_with("--load="):
			explicit_load = true
			if a.begins_with("--load="): _save_path = a.trim_prefix("--load=")
	if explicit_load or (not args.has("--nosave") and not args.has("--capture") and (FileAccess.file_exists(_save_path) or FileAccess.file_exists(_save_path+".bak") or SaveGameLib.ResetTransaction.new().pending(_save_path))):
		# Publish the scene bodies to PhysicsServer before validating saved poses.
		set_physics_process(false)
		await get_tree().physics_frame
		await get_tree().process_frame
		var loaded := load_game("", true)
		set_physics_process(true)
		# 失败只暂停原槽写入，不改用户/截图/测试选择的自动保存开关。
		_save_protected = not loaded.get("ok",false)
	if args.has("--capture"):
		_autosave_on = false
		_capture_after_settle()
	# 先处理作物选择：--farm=… 会立刻播种，晚一步就会种成默认作物。
	for a in args:
		if a.begins_with("--crop=") and Economy.farm != null:
			Economy.farm.selected_crop = a.trim_prefix("--crop=")
	for a in args:
		if a.begins_with("--zoom="):
			# 数字=米数；也可以写 near / mid / far / farthest / default / 40%
			# 这些都是「相机定位」：测试工具需要一键到最近或最远再截图。
			# 玩家上限是 38 m（SEA-CAMERA-R11）；调试参数显式要更远时临时抬高上限，
			# 否则 set_distance 会把请求静默夹回 38，截图看不出是被夹了。
			var spec := a.trim_prefix("--zoom=")
			if spec.is_valid_float():
				var z := float(spec)
				if z < cam.zoom_min:
					cam.zoom_min = maxf(6.0, z * 0.8)
				if z > cam.zoom_max:
					cam.zoom_max = z
				cam.set_distance(z)
			elif cam_panel != null:
				cam_panel.snap_to(spec)
		if a == "--panel":
			hud.toggle_panel()
		if a.begins_with("--tab="):
			hud.open_tab(a.trim_prefix("--tab="))
		if a == "--dive":
			_on_dive()
		if a == "--salvage":
			_try_salvage()
		if a.begins_with("--salvage="):
			# 调试：把打捞推进到指定阶段（drop / reel / done），截图核对用。
			_try_salvage()
			if salvage_panel != null and salvage_panel.is_open():
				_debug_salvage_to(a.trim_prefix("--salvage="))
		if a.begins_with("--mouse="):
			_debug_mouse = a.trim_prefix("--mouse=")
		if a == "--nosave":
			_autosave_on = false
		if a == "--saveshot":
			# 调试：立刻存一次并弹提示（截图核对存档反馈用）。
			# 提示给 12 秒：截图前要等画面稳定，默认 2.6 秒会先淡出，截到的是空药丸。
			_autosave_on = false
			save_game("", false, 12.0)
		if a == "--orders":
			# 调试：启动就打开订单板面板（截图核对用）。
			_open_orders(trade_board)
		if a == "--winchinfo":
			_dump_winch()
		if a.begins_with("--focusboat"):
			cam.target = boat.position
			cam.apply_pose()
		if a.begins_with("--zone="):
			_debug_teleport(a.trim_prefix("--zone="))
		if a.begins_with("--uwat="):
			var xyz := a.trim_prefix("--uwat=").split(",")
			if xyz.size() == 3 and dive != null:
				dive.debug_teleport(Vector3(float(xyz[0]), float(xyz[1]), float(xyz[2])))
		if a == "--uwfreeze":
			# 诊断：把焦散/闪光冻住。帧间差异如果消失，说明「闪」来自时间动画而不是深度竞争。
			dive.freeze_time(3.0)
		if a.begins_with("--uwnear="):
			# 诊断：改水下相机近裁剪面。深度精度 ∝ far/near，near 越小越容易 z-fighting。
			if dive != null and dive.camera != null:
				dive.camera.near = float(a.trim_prefix("--uwnear="))
		if a == "--uwfacing":
			# 诊断：海底几何画成「正面绿 / 背面红」。大片红 = 绕序反了。
			if dive != null:
				dive.set_facing_debug(true)
		if a.begins_with("--uwhide="):
			# 诊断：按类别藏掉动态装饰（fish / beam / bubble / mote / ceiling / all）。
			# 用来分清「闪 / 穿模」到底来自静态几何还是这些会动的东西。
			if dive != null and dive.deco != null:
				for kind in a.trim_prefix("--uwhide=").split(","):
					dive.deco.hide_kind(kind)
		if a.begins_with("--uwair="):
			# 调试：把氧气设到某个比例（截图核对告警配色用）。
			if dive != null:
				dive.air.air = dive.air.MAX * clampf(float(a.trim_prefix("--uwair=")), 0.0, 1.0)
		if a == "--uwlamp=off":
			if dive != null:
				dive.air.lamp = false
		if a == "--uwlamp=on":
			if dive != null:
				dive.air.lamp = true
		if a.begins_with("--uwchest="):
			# 调试：直接把第 N 个宝箱标成已发现（截图核对标签用）。
			if dive != null:
				dive.debug_discover(int(a.trim_prefix("--uwchest=")))
		if a.begins_with("--orbit="):
			# 调试：--orbit=0.9,-0.2（水平/俯角增量，弧度）
			var rot := a.trim_prefix("--orbit=").split(",")
			if rot.size() == 2:
				cam.orbit(float(rot[0]), float(rot[1]))
				cam.apply_pose()
		if a.begins_with("--look="):
			# 调试：把镜头对准世界坐标（截图核对采集点/建筑细节用）。
			var look := a.trim_prefix("--look=").split(",")
			if look.size() == 3:
				cam.target = Vector3(float(look[0]), float(look[1]), float(look[2]))
				cam.apply_pose()
		if a == "--campanel" and cam_panel != null:
			# 调试：启动就打开相机面板（截图核对面板本身用）。
			cam_panel.set_open(true)
		if a == "--grade" and grade != null:
			# 调试：启动就打开滤镜面板（截图核对用）。
			grade.set_open(true)
		if a.begins_with("--grade=") and grade != null:
			# 调试：--grade=0.96,1.05,1.06,1.08（曝光,亮度,对比度,饱和度）
			var parts := a.trim_prefix("--grade=").split(",")
			if parts.size() == 4:
				grade.set_values(float(parts[0]), float(parts[1]), float(parts[2]), float(parts[3]))
		if a == "--light" and grade != null:
			# 调试：直接翻到「光照」页（环境 + 太阳），截图核对用。
			grade.set_open(true)
			grade.set_tab("light")
		if a == "--water" and grade != null:
			# 调试：直接翻到「水面」页，省得每次按 P 再点一下。
			grade.set_open(true)
			grade.set_tab("water")
		if a == "--water-abs" and grade != null:
			# 调试：起手就切到吸收式那套水，并翻到同一页。
			grade.set_water_scheme("absorption")
			grade.set_open(true)
			grade.set_tab("water")
		if a == "--test" and grade != null:
			# 调试：直接打开「测试」页（加资源/改时间/换天气），截图核对用。
			grade.set_open(true)
			grade.set_tab("test")
		if a.begins_with("--grant="):
			# 调试：给物品（截图/演示用）。格式 --grant=wood:12,parts:5
			for pair in a.trim_prefix("--grant=").split(","):
				if pair == "":
					continue
				var kv := pair.split(":")
				if kv.size() == 2:
					Economy.give({kv[0]: int(kv[1])})
		if a.begins_with("--build="):
			# 调试：直接开工某个建造点（截图核对脚手架/进度条用）。
			# 可再给 --buildp=0.45 指定进度。
			var bid := a.trim_prefix("--build=")
			Economy.give({"coins": 60, "wood": 20, "parts": 12})
			Economy.begin_site_upgrade(bid)
		if a.begins_with("--sites="):
			# 调试：把所有建造点提到同一等级（截图/演示用）。
			var lv := int(a.trim_prefix("--sites="))
			for sid in Economy.SITES.keys():
				Economy.site_levels[str(sid)] = lv
			_sync_zone_levels()
		if a == "--farm=ready" or a == "--farm=mid":
			# 调试：把所有菜箱直接推到某个生长阶段（截图/演示用）。
			if Economy.farm != null:
				Economy.give({str(Economy.farm.crop_def(Economy.farm.selected_crop).seed): 18})
				for row in Economy.farm.plot_specs():
					var pid := str(row.get("id", ""))
					Economy.farm.plant(pid, Economy.farm.selected_crop)
					Economy.farm.debug_set_growth(pid,0.0 if a == "--farm=ready" else 0.45,a != "--farm=mid")
		if a.begins_with("--buildp="):
			var ratio := clampf(float(a.trim_prefix("--buildp=")), 0.0, 0.99)
			for bid in Economy.site_work.keys():
				var w: Dictionary = Economy.site_work[bid]
				w.left = float(w.total) * (1.0 - ratio)
		if a.begins_with("--stand="):
			# 调试：把小人直接放到世界坐标（核对采集点是否真的落在甲板上）。
			var pos := a.trim_prefix("--stand=").split(",")
			if pos.size() == 3:
				player.reparent(self, true)
				player.position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
				player.set_rowing(false)
				player.set_walking(false)
				actor_controller.reconcile_mode(GameState.Mode.ASHORE)

	if not args.has("--skip-title") and not args.has("--capture"):
		_begin_title()


func _setup_environment() -> void:
	# 场景里有就照用，运行时一个数都不改 —— 否则在编辑器里调的灯光/环境会被代码覆盖。
	world_env = get_node_or_null("World/WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		return
	world_env = _make_world_environment()


## 兜底：场景里没有 WorldEnvironment 时（老场景 / 测试）才程序化建一份。
## 数值与 assets/materials/world_env.tres 保持一致，改一边记得改另一边。
func _make_world_environment() -> WorldEnvironment:
	var world := WorldEnvironment.new()
	var env := (load("res://assets/materials/world_env.tres") as Environment).duplicate() as Environment
	world.environment = env
	add_child(world)
	return world


## 启动时把「这次到底用了什么渲染设置」打一行出来。
## 从编辑器启动和从命令行启动曾出现观感不一致，有这行就能一眼看出跑的是不是同一份设置
## （灯值/色调映射/渲染后端/去色带/视口尺寸）。
func _log_render_settings() -> void:
	var sun := get_node_or_null("World/Lights/Sun") as DirectionalLight3D
	if sun == null:
		sun = get_node_or_null("Sun") as DirectionalLight3D
	print("[render] method=%s adapter=%s size=%s debanding=%s" % [
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_video_adapter_name(),
		str(get_viewport().get_visible_rect().size),
		str(get_viewport().use_debanding)])
	print("[render] tonemap=%d exposure=%.2f sun=%.2f ambient=%.2f ambient_color=%s" % [
		world_env.environment.tonemap_mode,
		world_env.environment.tonemap_exposure,
		sun.light_energy if sun != null else -1.0,
		world_env.environment.ambient_light_energy,
		world_env.environment.ambient_light_color.to_html(false)])
	print("[render] water_shader_mtime=%d" % FileAccess.get_modified_time("res://shaders/water.gdshader"))


# ---------------------------------------------------------------- 存档 / 读档

## 存档（F5）。潜水 / 打捞进行中不存：这两套状态没有比赛状态可以序列化，
## 硬存会把玩家丢在一个「面板没了但钩子还在水里」的缝里。
func save_game(path := "", quiet := false, toast_seconds := 2.6) -> Dictionary:
	if dive != null and dive.active:
		if not quiet:
			hud.toast("潜水时不能存档，先上浮")
		return {"ok": false, "reason": "潜水时不能存档"}
	if salvage_panel != null and salvage_panel.is_open():
		if not quiet:
			hud.toast("收线时不能存档，先结算这一趟")
		return {"ok": false, "reason": "打捞进行中不能存档"}
	var target := path if path != "" else _save_path
	if _save_protected and target == _save_path:
		return {"ok":false,"reason":"原存档读取失败，已保护旧档不被覆盖；按 F9 可重试读档，或重置存档（旧档会归档保留）"}
	if actor_controller.is_bar_seated() and not actor_controller.bar_standing_feet().is_finite():
		if not quiet: hud.toast("起身位置被挡住了，暂时无法存档")
		_autosave_left = AUTOSAVE_SECONDS
		return {"ok": false, "reason": "起身位置被挡住了，暂时无法存档"}
	var res: Dictionary = SaveGameLib.write(target, self, Callable(self, "_repair_world_pose"))
	_autosave_left = AUTOSAVE_SECONDS
	if not quiet:
		if res.get("ok", false):
			hud.toast("已存档 · %s · 背包 %d/%d 格" % [
				Time.get_time_string_from_system().substr(0, 5),
				Economy.inventory.slots_used(), Economy.inventory.capacity()], toast_seconds)
		else:
			hud.toast(str(res.get("reason", "存档失败")), toast_seconds)
	print("[save] %s -> %s (%d bytes)" % [target, "ok" if res.get("ok", false) else res.get("reason", ""), int(res.get("bytes", 0))])
	return res


## 读档（F9）。失败时保留当前局面，只弹提示，不把玩家踢回主菜单。
func load_game(path := "", startup := false) -> Dictionary:
	if _title_active or save_registry.is_busy(): return {"ok": false, "reason": "正在结算或过场"}
	if dive != null and dive.active:
		hud.toast("潜水时不能读档，先上浮")
		return {"ok": false, "reason": "潜水时不能读档"}
	var target := path if path != "" else _save_path
	# 启动加载必须用完整注册表做语义校验；仅通过 wire/schema 的主档不能挤掉可恢复备份。
	# 设施被搬动导致的老姿态由宿主修复，修完仍走同一套完整校验。
	var doc: Dictionary = SaveGameLib.read_recoverable(target, save_registry, Callable(self, "_repair_world_pose"))
	if not doc.get("ok", false):
		hud.toast(str(doc.get("reason", "读档失败")))
		print("[save] load %s failed: %s" % [target, doc.get("reason", "")])
		return doc
	var res: Dictionary = SaveGameLib.restore(self, doc.get("snapshot", {}))
	if not res.get("ok",false):
		hud.toast(str(res.reason))
		return res
	_save_protected = false
	# 显式替代档成功后接管该槽；不能回头自动覆盖受保护的坏槽。
	_save_path = target
	_autosave_left = AUTOSAVE_SECONDS
	# 修好的姿态要立刻落盘：否则每次启动都重算一遍，而且下一次普通写盘
	# 会把「校验不过的旧文件」当坏档拒绝。写失败不否定本次内存读档。
	if doc.get("repaired", false):
		var written: Dictionary = SaveGameLib.write(target, self, Callable(self, "_repair_world_pose"))
		print("[save] repaired world pose persisted=%s %s" % [str(written.get("ok", false)), str(written.get("reason", ""))])
	# 读档后如果人已经在岸上，同样按「岸上免费补满」给满水壶。
	# 存档里可能存着 0 滴水 —— 那是旧版本卡死局留下的，不该让它继续卡住。
	if actor_controller != null and actor_controller.mode() == 0 and Economy.farm != null:
		Economy.farm.refill()
	# A manual load (including recovery from a backup) has no title click to
	# dispatch the unfinished story. Never leave a pending traveler in free play.
	if not startup and first_days.story_pending():
		_suspend_for_avatar_or_title()
		_place_new_traveler()
		arrival_flow.play_story()
		return res
	var message := "已读档 · %s" % str(doc.get("snapshot", {}).get("saved_at", "上次进度"))
	if doc.get("repaired", false):
		message += " · " + str(doc.get("repair_note", "场景已改动，角色已移到安全位置"))
	hud.toast(message, 5.0 if doc.get("repaired", false) else 2.6)
	print("[save] load %s ok (v%d%s%s)" % [target, int(doc.get("version", 0)),
		", migrated" if doc.get("migrated", false) else "",
		", repaired: " + str(doc.get("repair_note", "")) if doc.get("repaired", false) else ""])
	return res


## 重置存档：把这一局退回开局，**旧进度改名归档后保留**。
##
## B2：先准备并读回校验新档，持久化 reset intent，再复制校验原字节归档。
## 随后用装配期 defaults 恢复内存并提交新槽；中途失败回滚，启动按 intent 收尾。
## 不能靠重载场景重置 Autoload；普通读写不越过未完成事务。
##
## 恢复走 `save_registry.restore()`，和读档同一条路：先校验全部模块再改任何
## 模块，中间事件被屏蔽，最后发一次 `restored` —— 所以 HUD、相机、昼夜、
## 海面浮标都按原来的接线自动跟上。
func reset_save(path := "") -> Dictionary:
	if dive != null and dive.active:
		hud.toast("潜水时不能重置存档，先上浮")
		return {"ok": false, "reason": "潜水时不能重置存档"}
	if save_registry.is_busy():
		hud.toast("正在结算或过场，稍等一下再重置")
		return {"ok": false, "reason": "正在结算或过场"}
	var target := path if path != "" else _save_path
	# 存储事务先准备新档，再保留原字节、提交内存并替换；失败可回滚，启动可收尾 intent。
	var result: Dictionary = SaveGameLib.reset(target, self)
	if not result.get("ok", false):
		hud.toast("重置失败：" + str(result.get("reason", "")), 5.0)
		print("[save] reset %s aborted: %s" % [target, result.get("reason", "")])
		return result
	_save_protected = false
	_save_path = target
	# 不重新开启用户、截图或测试明确关闭的自动存档。
	_autosave_left = AUTOSAVE_SECONDS
	var archive_view := {"files":result.get("archived", [])}
	hud.toast("已重置存档 · 回到第一天早晨" + _archive_hint(archive_view), 4.0)
	print("[save] reset %s ok (archived %d file(s))" % [target, result.get("archived", []).size()])
	return result


## 归档文件的存放位置，给提示语用。取文件名而不是全路径：
## `user://` 的真实路径很长，一屏提示塞不下，写全了反而看不清。
func _archive_hint(archived: Dictionary) -> String:
	var files: Array = archived.get("files", [])
	if files.is_empty():
		return ""
	return " · 旧进度已备份为 %s" % String(files[0]).get_file()


## 把归档挪回原槽位。只在「归档成功、内存恢复失败」这一种情况下用。
func _unarchive(target: String, archived: Dictionary) -> bool:
	var files: Array = archived.get("files", [])
	var mark := String(archived.get("mark", ""))
	var ok := true
	for item in files:
		var from := String(item)
		var to := from.replace("_pre_reset-" + mark, "")
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) != OK:
			ok = false
	return ok


func _setup_lights() -> void:
	var holder := get_node_or_null("World/Lights")
	if holder != null:
		_surface_lights.clear()
		for c in holder.get_children():
			if c is DirectionalLight3D:
				_surface_lights.append(c)
		if not _surface_lights.is_empty():
			# 灯光是场景资产：位置/朝向/颜色都在 .tscn 里，运行时不再重建。
			return
	var hemi := DirectionalLight3D.new()
	_surface_lights.append(hemi)
	hemi.name = "HemisphereFill"
	hemi.light_color = Color("#a3d9cf")
	hemi.light_energy = 0.10
	hemi.shadow_enabled = false
	hemi.light_specular = 0.0
	hemi.position = Vector3(-25, 14, -18)
	add_child(hemi)
	hemi.look_at(Vector3.ZERO, Vector3.UP)

	var violet := DirectionalLight3D.new()
	_surface_lights.append(violet)
	violet.name = "VioletShadow"
	violet.light_color = Color("#8b91c6")
	violet.light_energy = 0.07
	violet.shadow_enabled = false
	violet.light_specular = 0.0
	violet.position = Vector3(-18, 20, 22)
	add_child(violet)
	violet.look_at(Vector3.ZERO, Vector3.UP)

	# 半球光的「地面色」：从下往上的冷蓝补光
	var ground := DirectionalLight3D.new()
	_surface_lights.append(ground)
	ground.name = "GroundBounce"
	ground.light_color = Color("#184fb8")
	ground.light_energy = 0.10
	ground.shadow_enabled = false
	ground.light_specular = 0.0
	ground.position = Vector3(0, -40, 0)
	add_child(ground)
	ground.look_at(Vector3.ZERO, Vector3.FORWARD)

	var sun := DirectionalLight3D.new()
	_surface_lights.append(sun)
	sun.name = "Sun"
	sun.light_color = Color("#fff1be")
	sun.light_energy = 0.58
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	# 相机在 108m 外，阴影正交框要覆盖到场景，否则整个街区都落在框外。
	sun.directional_shadow_max_distance = 220.0
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 0.8
	sun.position = Vector3(28, 42, -19)
	sun.light_angular_distance = 1.2
	add_child(sun)
	sun.look_at(Vector3.ZERO, Vector3.UP)
	sun.shadow_enabled = true


## 区块与环境都来自场景实例，这里只建立索引。
## 缺节点直接报错，避免"改了 tscn 忘了保存"变成静默空白画面。
func _setup_scene() -> void:
	world_root = get_node_or_null("World")
	if world_root == null:
		push_error("main.tscn 缺少 World 节点")
		return
	environment = world_root.get_node_or_null("Environment")
	zones_root = world_root.get_node_or_null("Zones")
	if zones_root == null:
		push_error("main.tscn 缺少 World/Zones")
		return
	_zone_nodes.clear()
	for child in zones_root.get_children():
		if "zone_id" in child and not str(child.zone_id).is_empty():
			_zone_nodes[child.zone_id] = child
			Zones.bind_scene(child)
	_register_sea_structures(world_root.get_node_or_null("SeaStructures"))
	room = world_root.get_node_or_null("Interior") as Node3D
	_register_interior()
	if _zone_nodes.is_empty():
		push_error("World/Zones 下没有区块场景实例")
	_sync_zone_levels()


## 区块之外的结构物如果自己声明了 zone_id，就按「最小区块」登记。
##
## 为什么要破例：浮店原来只是景观 + 水面阻挡，玩家上不去也停不了船。
## 现在它是一个海上补给站 —— 甲板要走得上去、船要靠得进来，就需要
## 与区块同一套 WalkArea / LandingPoint / GroundSpace。与其在 main 里
## 另造一条并行的靠岸通道，不如让它满足区块那几条接口，登记进同一张表。
##
## 边界：仍然只有 `world_root/Zones` 是「有植物的生活区」；这里登记的结构物
## 不带 Plants / StaticBatch / 建造等级，`_sync_zone_levels` 对它们调
## `set_zone_level` 也只是空转。
func _register_sea_structures(root: Node) -> void:
	if root == null:
		return
	for child in root.get_children():
		if not ("zone_id" in child) or str(child.zone_id).is_empty():
			continue
		if _zone_nodes.has(child.zone_id):
			push_error("Structure zone id collides with a zone: " + str(child.zone_id))
			continue
		if not (child.has_method("landing_points") and "walk_areas" in child):
			continue
		_zone_nodes[child.zone_id] = child
		Zones.bind_scene(child)


## 室内房间也登记为区块，供室内交接、家具布置和存档识别。
func _register_interior() -> void:
	if room == null:
		push_error("main.tscn 缺少 World/Interior 房间实例")
		return
	if not ("zone_id" in room) or not (room.has_method("landing_points") and "walk_areas" in room):
		push_error("World/Interior 缺 zone_id / walk_areas，房间无法作为区块登记")
		return
	var id := str(room.zone_id)
	if id.is_empty() or _zone_nodes.has(id):
		push_error("房间区块 id 为空或与既有区块冲突: " + id)
		return
	_zone_nodes[id] = room
	Zones.bind_scene(room)


## 建造等级 → 植物生长进度
func _sync_zone_levels() -> void:
	var site_of := {
		"zone1": "home_cabin",
		"zone2": "yokohama_station",
		"zone3": "rooftop_planter",
		"zone5": "shallow_aquaculture",
	}
	for zid in _zone_nodes.keys():
		var node: Node3D = _zone_nodes[zid]
		var site: String = site_of.get(zid, "")
		var level: int = Economy.site_level(site) if site != "" else 2
		node.set_zone_level(maxi(level, 1))
	if is_instance_valid(room):
		room.set_home_upgrade_level(Economy.site_level("home_cabin"))


func _current_landing() -> Node3D:
	if building_access!=null and building_access.is_dynamic(GameState.landing_id):
		return building_access.landing_node(GameState.landing_id)
	var zone: Node3D = _zone_nodes.get(GameState.current_zone)
	return zone.landing_point(GameState.landing_id) if zone != null else null

## 可航行水面的测试/工具入口。
##
## 唯一判定在 `navigation.is_open_water()`；本函数只是薄委托。2026-12-04 的一次重构把
## 它连同相邻代码删掉，12 个测试与探针仍在调用，导致它们崩在 “Nonexistent function”
## 上、跑满超时才算失败。恢复原实现，不改断言，也不放宽水面判定。
func _is_open_water(x: float, z: float) -> bool:
	return navigation.is_open_water(x,z)

## 水面阻挡形状的唯一入口。
##
## 组成分两段，各自有明确所有者：
##   1. 区块内：场景里每个组件自己的 BlockerSet 派生（替换模型即替换阻挡）；
##   2. 远景：shore_environment.json —— 只有烘焙几何、没有组件场景的水街区。
## 旧的 shore.json 只在这两段都为空时兜底（离线工具/测试环境可能没实例化场景）。
func _warm_water_shapes() -> void:
	_water_shapes()


## 水面接触轮廓：区块内的地形靠岸线图（几何真的跨过水面才有截面），
## 而**漂浮在水平面上方**的结构（甲板底面高出水面几厘米）永远切不出截面，
## 于是整块东西一点白色波纹都没有，读起来像贴纸浮在图上。
##
## 这里把这类结构的占地并进运行时接触矩形（着色器里逐像素算距离，
## 不需要重烘岸线图），与玩家自建木板走同一条通路。
## 数据来源优先用结构自己的水面阻挡矩形（`BlockerSet` 从几何派生的真实轮廓），
## 没有阻挡时退回它的可行走矩形，再取总包围盒。
func _water_shapes(fishery_state: Variant = null) -> Array:
	if not _shore_shapes.is_empty():
		return _shore_shapes + (_fishery_visual.water_shapes(fishery_state) if _fishery_visual != null else [])
	_collect_water_shapes(get_node_or_null("World/Zones"))
	# 区块之外的海上结构物（World/SeaStructures）同样挡船：它们没有 ZoneScene，
	# 但有自己的 BlockerSet 与 rebuild_blockers，这里走同一个入口。
	_collect_water_shapes(get_node_or_null("World/SeaStructures"))
	var env: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/baked/shore_environment.json"))
	if env is Dictionary and env.has("shapes"):
		_shore_shapes.append_array(env.shapes)
	if _shore_shapes.is_empty():
		var legacy: Variant = JSON.parse_string(
			FileAccess.get_file_as_string("res://assets/baked/shore.json"))
		if legacy is Dictionary and legacy.has("shapes"):
			_shore_shapes = legacy.shapes
	return _shore_shapes + (_fishery_visual.water_shapes(fishery_state) if _fishery_visual != null else [])


## 把一棵子树里每个带 rebuild_blockers 的节点派生成的水面矩形并进 _shore_shapes。
func _collect_water_shapes(root: Node) -> void:
	if root == null:
		return
	for item in root.get_children():
		if not item.has_method("rebuild_blockers"):
			continue
		item.rebuild_blockers(WATER_LEVEL, 1.6)
		var rects: Array = item.water_block_rects
		for r in rects:
			_shore_shapes.append({"x": (r as Rect2).get_center().x,
				"z": (r as Rect2).get_center().y,
				"hx": (r as Rect2).size.x * 0.5, "hz": (r as Rect2).size.y * 0.5,
				"round": false})


func _physics_process(delta: float) -> void:
	if is_instance_valid(_rescuer): _approach_rescue(delta)
	if boat != null and boat.cruising and (input_blocked() or get_tree().paused or dive.active or not _surface_has_focus or building_controller.active or actor_controller.mode() != GameState.Mode.SAILING):
		boat.cancel_cruise()
	if _title_active or sleep_cycle.busy or room_controller.busy or _exhausted_rest or (dive != null and dive.switching) or actor_controller.actor == null: return
	_update_keyboard_move(delta)
	actor_controller.tick(delta)
	_tick_voyage()
	if actor_controller.mode() == GameState.Mode.ASHORE and player.global_position.y < WATER_LEVEL - 2.0:
		actor_controller.restore_pose({"mode": GameState.Mode.ON_BOAT})
		cam.restore_follow(boat)
		player.reset_physics_interpolation()


## ---- 键盘移动（SEA-MOVE-R20 / SEA-NAV-R15）---------------------------------
##
## 键位在代码里注册（同 `Interactor.ensure_input_map`）：project.godot 的
## InputEvent 序列化对版本敏感，旧工程/旧档不该因为缺动作就整个人不能走。
## WASD 与方向键指向同一组动作，两者都能用；不兼容「方向键移镜头」的旧行为。
const MOVE_KEYS := {
	"move_left":[KEY_A, KEY_LEFT],
	"move_right":[KEY_D, KEY_RIGHT],
	"move_forward":[KEY_W, KEY_UP],
	"move_back":[KEY_S, KEY_DOWN]}

func ensure_move_keys() -> void:
	for action in MOVE_KEYS.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for code in MOVE_KEYS[action]:
			var exists := false
			for event in InputMap.action_get_events(action):
				if event is InputEventKey and (event as InputEventKey).physical_keycode == code:
					exists = true
					break
			if exists:
				continue
			var key := InputEventKey.new()
			key.physical_keycode = code
			InputMap.action_add_event(action, key)


## 屏幕相对方向：镜头朝向就是「上」。俯角再大也不影响，前向先投影到水平面。
func _camera_relative(axis: Vector2) -> Vector3:
	if axis.length_squared() < 0.000001 or cam == null:
		return Vector3.ZERO
	var forward := -cam.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.001:
		forward = Vector3(0.0, 0.0, -1.0)
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP).normalized()
	return (right * axis.x + forward * -axis.y).normalized()


func _surface_camera_subject() -> Node3D:
	return boat if is_instance_valid(boat) and is_instance_valid(player) and player.get_parent() == boat else player

func _surface_movement_held() -> bool:
	# Opposite keys can cancel the vector, but they have not been released.
	for action in MOVE_KEYS:
		if Input.is_action_pressed(action): return true
	return Input.is_physical_key_pressed(KEY_SHIFT)

func _can_finish_stop_press() -> bool:
	return _surface_has_focus and not _boat_wait_for_neutral and not _surface_movement_held() \
		and not input_blocked() and not building_controller.active and not room_service.inside \
		and actor_controller.state_id() in ["strolling", "ashore_idle"] and not get_tree().paused

func _on_surface_focus_exited() -> void:
	_surface_has_focus = false
	if is_instance_valid(interactor): interactor.discard_stop_press()
	_boat_wait_for_neutral = true
	if is_instance_valid(coffehouse_gameplay): coffehouse_gameplay.clear_dialogue_input()
	if is_instance_valid(room_decoration): room_decoration.close()
	if not is_inside_tree(): return
	if is_instance_valid(cam):
		cam.rotating = false
		if cam.panning: cam.restore_follow(_surface_camera_subject())
	if is_instance_valid(boat):
		boat.cancel_cruise()
		boat.release_drive()

func _on_surface_focus_entered() -> void:
	_surface_has_focus = true

## 每物理帧把「按键」折成世界方向，分派给角色或船。
## 面板打开/过场/模态时整体不读键：方向键在背包页里是选格子，不是走路。
func _update_keyboard_move(delta: float) -> void:
	_boat_key_left = maxf(0.0, _boat_key_left - maxf(delta, 0.0))
	var axis := Vector2.ZERO
	# 建造模式使用方向键操作施工光标。
	var building_busy: bool = building_controller != null and building_controller.active
	if _boat_wait_for_neutral and _surface_has_focus and not _surface_movement_held():
		_boat_wait_for_neutral = false
	elif _surface_has_focus and not _boat_wait_for_neutral and not input_blocked() and not building_busy:
		axis = Input.get_vector("move_left","move_right","move_forward","move_back")
	if actor_controller.is_bar_seated():
		if input_blocked() and _surface_movement_held():
			# 对话或面板里按下的方向键，关闭后也不能触发起身。
			_boat_wait_for_neutral = true
		elif axis != Vector2.ZERO:
			# 一次方向输入只尝试起身；先落脚，松手后再接受步行。
			_activate_coffee_action({"kind": "coffee_stand"})
			_boat_wait_for_neutral = true
		return
	var world := _camera_relative(axis)
	var mode := actor_controller.mode()
	var shift_held := axis != Vector2.ZERO and Input.is_physical_key_pressed(KEY_SHIFT)
	if mode == 0:
		if actor_controller.climbing():
			actor_controller.set_move_intent(Vector3.ZERO)
			actor_controller.set_sprint_held(false)
			return
		actor_controller.set_move_intent(world)
		# 先让 set_move_intent 进入 strolling，再写入 Shift；否则从站立
		# 起步的第一帧会因为状态还没切换而丢掉小跑意图。
		actor_controller.set_sprint_held(shift_held)
		return
	actor_controller.set_sprint_held(false)
	if boat == null or (dive != null and dive.active):
		return
	if mode == 1 or mode == 2:
		if _returning:
			if quick_tools != null and quick_tools.is_open():
				boat.stop_drive()
				return
			if axis != Vector2.ZERO or input_blocked() or not _surface_has_focus or building_busy or boat.stormbound():
				_stop_homeward()
			else:
				_drive_home(delta)
				return
		if boat.stormbound() and axis != Vector2.ZERO:
			_boat_wait_for_neutral = true
		if axis == Vector2.ZERO or boat.stormbound():
			boat.release_drive()
			# 松手滑行停稳后回到「船上待机」：HUD 与交互都以 mode 为准，
			# 挂在 SAILING 会让船明明停了还显示在航行。
			if mode == 2 and not boat.driving():
				actor_controller.request_mode(GameState.Mode.ON_BOAT)
			return
		if mode == 1:
			actor_controller.request_mode(GameState.Mode.SAILING)
		boat.set_drive(Vector2(world.x, world.z), shift_held)

## Input and icons share the same nearby action.
func _near_action() -> Dictionary:
	if hover == null or hud == null or input_blocked():
		return {}
	if building_controller != null and building_controller.active:
		return {}
	if actor_controller.is_bar_seated():
		if _on_home_stool():
			return {"kind":"coffee_stand", "node":actor_controller.bar_seat(), "home":true}
		return coffehouse_gameplay.seated_action() if is_instance_valid(coffehouse_gameplay) and _coffehouse_input_available() else {}
	# 交互焦点是上下船仲裁的对手方。它每 0.12 秒才重扫一次，而这里可能正好
	# 落在两次扫描之间（菜单刚关、过场刚结束）—— 那时 target 还是 null，
	# `_boat_key_action()` 会以为「旁边没有可操作的东西」而直接判上船。
	# 先同步要一次最新焦点，保证图标/按键和玩家眼睛看到的一致。
	if interactor != null and interactor.active and not is_instance_valid(interactor.target):
		interactor.refresh_now()
	# 上下船与泊位先排：它们和交互物是同一次仲裁（谁赢 E 谁出图标）。
	var boat_action := _boat_key_action()
	if boat_action != "":
		if boat_action == "leave":
			var landing: Node3D = _formal_berth_result(true).get("node")
			if landing != null:
				return {"kind": "boat_leave", "node": landing}
		elif is_instance_valid(boat):
			return {"kind": "boat_board", "node": boat}
	# 收步和停稳的第一帧，普通探测器可能仍关闭。坐席独立复核脚下的真实位置。
	if (_walking or not interactor.active) and actor_controller.mode() == GameState.Mode.ASHORE \
			and is_instance_valid(coffehouse_gameplay) and not room_service.inside:
		var seat: Node3D = coffehouse_gameplay.approach_seat(interactor)
		if seat != null: return {"kind": "coffee_sit", "node": seat}
	if interactor.active and is_instance_valid(interactor.target):
		var spot: Node3D = interactor.target
		if spot.get_meta("coffehouse_action", false):
			if spot.can_interact() and interactor.is_within_reach(spot): return {"kind": "coffee_sit", "node": spot}
		else:
			return {"kind": "spot", "node": spot}
	var pick := _sea_pick_candidate()
	if not pick.is_empty() and bool(pick.get("near", false)):
		var item: Dictionary = pick.item
		var root: Node3D = item.get("root")
		if is_instance_valid(root):
			return {"kind": "pick", "node": root, "pick": pick}
	return {}


var _near_kind := ""

## 只在玩家已接近、输入可用时出现原悬停图标，不显示教程或按键说明。
##
## 图标 = 「这里现在能操作」的唯一提示，所以**每一个可执行的入口都要出图标**：
## 岸上贴着船、船上开进泊位、站在采集点旁、海面上够得着漂流物。缺了哪一处，
## 玩家就只会读到「东西在那儿但我点不动」。
func _update_near_interaction(arbitrated: Variant = null) -> void:
	if hover == null:
		return
	var action: Dictionary = _near_action() if arbitrated == null else arbitrated
	_near_kind = str(action.get("kind", ""))
	if action.is_empty():
		hover.hide_near_focus()
		return
	var kind := str(action.get("kind", ""))
	var node: Node3D = action.get("node")
	match kind:
		"boat_board":
			# 图标贴在船上：点击即上船。
			hover.keyboard_focus = node
			hover.show_near_action(node.global_position + Vector3.UP * 1.05, "anchor")
		"boat_leave":
			# 图标贴在落脚的岸边：点击即靠妥并上岸。
			hover.keyboard_focus = node
			hover.show_near_action(node.stand_position() + Vector3.UP * 0.55, "anchor")
		"pick":
			hover.keyboard_focus = node
			hover.show_near_action(node.global_position + Vector3.UP * 0.5,
				"fish" if str(action.get("pick", {}).get("type", "")) == "fish" else "hand")
		"coffee_sit":
			hover.show_near_focus(node)
		"coffee_talk":
			hover.show_near_focus(node)
		"coffee_stand":
			if is_instance_valid(node): hover.show_near_action(node.global_position + Vector3.UP * 0.95, "back")
			else: hover.hide_near_focus()
		"spot":
			hover.show_near_focus(node, interactor.progress())
		_:
			hover.hide_near_focus()

func _setup_water() -> void:
	water_node = get_node_or_null("World/Water") as MeshInstance3D
	if water_node == null:
		# 兜底：老场景没有水面节点时现建一块（尺寸与场景里的 PlaneMesh 一致）。
		var plane := PlaneMesh.new()
		plane.size = Vector2(640, 640)
		var water := WaterSurfaceScript.new()
		water.name = "Water"
		water.mesh = plane
		water.position = Vector3(0, WATER_LEVEL, 0)
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)
		water_node = water

	# 材质是 assets/materials/water.tres，可以在编辑器里调水色/雾/岸线强度。
	water_mat = water_node.material_override as ShaderMaterial
	if water_mat == null:
		water_mat = ShaderMaterial.new()
		water_mat.shader = load("res://shaders/water.gdshader")
		water_mat.render_priority = 2
		water_node.material_override = water_mat
	# 两套水都注册到这个节点：`material_override` 永远是当前生效的那份，
	# P 面板的「方案」和 `--water-abs` 都只调 `use_scheme()`。
	_ripples.resize(8)
	for i in 8:
		_ripples[i] = Vector4(0, 0, -100, 0)
	if water_node.has_method("register_scheme"):
		water_node.register_scheme("original", water_mat, false)
		var absorption: ShaderMaterial = load("res://assets/materials/water_absorption.tres") as ShaderMaterial
		if absorption != null:
			water_node.register_scheme("absorption", absorption)
		for id in water_node.schemes:
			_runtime_water_params(water_node.schemes[id], String(id))
	else:
		_runtime_water_params(water_mat)
	# 这张距离图要遍历场景几何（本机约 4 秒），是 _ready 里最长的一段；
	# 期间 HUD 还没建好，_unhandled_input 必须自己挡住输入（见那里的早退）。
	_set_shore_uniforms()
	if water_node.has_method("update_surface"):
		water_node.wake = get_node_or_null("World/BoatWake")


## 「每帧/每次启动都不同」的参数。静态外观交给资源文件，这里只处理运行时量。
## 两套材质都要写一遍：漏了的那套切过去会是一帧黑水。
## `scheme` 只影响兼容后端的发光补偿：两套水的发光量级不同，系数各拟合各的。
func _runtime_water_params(mat: ShaderMaterial, scheme := "original") -> void:
	if mat == null:
		return
	mat.set_shader_parameter("u_time", 0.0)
	mat.set_shader_parameter("water_level", WATER_LEVEL)
	# 深度纹理的 NDC 约定随渲染后端不同，Web(gl_compatibility) 必须换算。
	mat.set_shader_parameter("u_reverse_z", RenderFlagsLib.reverse_z())
	# 水面是纯自发光材质，兼容后端对 EMISSION 的解码比 Forward+ 暗一档多。
	mat.set_shader_parameter("emission_gain", RenderFlagsLib.water_emission_gain(scheme))
	mat.set_shader_parameter("u_ripples", _ripples)
	mat.set_shader_parameter("u_ripple_count", 0)


## 当前生效的那份水面材质。切换方案后统一从这里取，别抓着 `water_mat` 不放。
func _active_water_mat() -> ShaderMaterial:
	if water_node != null and water_node.has_method("current_material"):
		var live: ShaderMaterial = water_node.current_material()
		if live != null:
			return live
	return water_mat


func _set_shore_uniforms() -> void:
	# Slice actual visible scene geometry at sea level; no hand-authored shore boxes.
	var shore_region: Rect2 = get_node("Camera").pan_bounds.grow(24.0)
	var shore_roots: Array = [_zone_nodes["zone1"],_zone_nodes["zone5"]] if Scope.minimal() else [get_node("World/Environment"),get_node("World/Zones")]
	# 区块之外的海上结构也要有吃水线（SEA-OCEAN-R24）。
	#
	# `World/SeaStructures` 里的东西没有 ZoneScene：船的水面阻挡早就单独收集了
	# （`_water_shapes()`），但岸线图只扫 zone 根节点 —— 于是「船知道这块东西
	# 存在，水却不知道」。新加进去的模型因此一点白色波纹都没有，在水面上像贴纸。
	#
	# 这里不能只把根节点塞进 `shore_roots`：漂浮结构是**整块浮在水平面上方**的
	# （甲板底面高出水面几厘米），竖直方向没有任何面跨过水面，几何切片切不出东西
	# （实测：塞进去之后切面反而从 9950 降到 2978）。所以改成把它的占地轮廓
	# 作为显式种子交给距线图，与几何截面走同一张图、同一套泡沫。
	var structures := get_node_or_null("World/SeaStructures")
	var outlines: Array = []
	if structures != null:
		for item in structures.get_children():
			var geometry := _structure_shore_geometry(item)
			if geometry != null:
				shore_roots.append(geometry)
			else:
				outlines.append_array(_structure_outline(item))
		var extent := _subtree_xz_bounds(structures)
		if extent.has_area(): shore_region = shore_region.merge(extent)
	water_node.rebuild_shoreline(shore_roots,shore_region,outlines)


## 有真实水线几何的设施显式声明采样子树，不再用导航轮廓兜底。
func _structure_shore_geometry(item: Node) -> Node3D:
	var path: NodePath = item.get_meta("shore_geometry_path", NodePath())
	return null if path.is_empty() else item.get_node_or_null(path) as Node3D


## 一个海上结构在水面处的占地轮廓（世界 XZ）。
##
## 优先用 `BlockerSet` 从几何派生的阶梯条带（真实外沿，随模型替换与旋转跟随）；
## 还没派生过就现算一次；结构没有可派生几何时退回它的可行走矩形（环廊贴着甲板边）。
func _structure_outline(item: Node) -> Array:
	var blocks: Array = item.get("water_block_rects") if "water_block_rects" in item else []
	if blocks.is_empty() and item.has_method("rebuild_blockers"):
		item.rebuild_blockers(WATER_LEVEL,1.6)
		blocks = item.get("water_block_rects") if "water_block_rects" in item else []
	var result: Array = []
	for rect: Rect2 in blocks: result.append(rect)
	if not result.is_empty(): return result
	var stack: Array = [item]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if "rects" in node and node.get("rects") is Array:
			var offset: Vector3 = (node as Node3D).global_position
			for rect: Rect2 in node.get("rects"):
				result.append(Rect2(Vector2(rect.position.x+offset.x,rect.position.y+offset.z),rect.size))
		stack.append_array(node.get_children())
	return result


## 一棵子树里所有可见网格的世界 XZ 包围盒。只用来定岸线取样范围。
func _subtree_xz_bounds(root: Node) -> Rect2:
	var result := Rect2()
	var first := true
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Node3D and not (node as Node3D).is_visible_in_tree(): continue
		var box := AABB()
		var has := false
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			box = (node as Node3D).global_transform * (node as MeshInstance3D).get_aabb()
			has = true
		elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
			box = (node as Node3D).global_transform * (node as MultiMeshInstance3D).get_aabb()
			has = true
		if has:
			var part := Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
			result = part if first else result.merge(part)
			first = false
		stack.append_array(node.get_children())
	return result


func _setup_boat() -> void:
	boat = $Boat
	boat.build()
	boat.configure_formal_hull()
	boat.berth_query = _formal_berth_position
	if water_node.has_method("sample_surface"):
		boat.water_surface = water_node
		# 水面装饰鱼群与船、漂流物共用同一套波浪采样：鱼要跟着浪面走，
		# 沉深才是相对浪面的恒定值（否则浪峰浪谷会把鱼顶出水面或压得太深）。
		var animals := get_node_or_null("World/Environment/Animals")
		if animals != null:
			for school in animals.get_children():
				if school.has_method("set_water"):
					school.set_water(water_node)
	boat.navigation_blocked.connect(func() -> void:
		if hud != null: hud.toast("前方是岸"))
	var l := Zones.landing("zone1", "main")
	boat.place_at(Vector3(l.boatPark[0], WATER_LEVEL, l.boatPark[2]), float(l.boatYaw))


func _setup_birds() -> void:
	bird_root = get_node_or_null("Birds") as Node3D
	if bird_root == null:
		bird_root = Node3D.new()
		bird_root.name = "Birds"
		bird_root.set_script(load("res://src/ambient/birds.gd"))
		add_child(bird_root)
	bird_root.build()
	# 海鸥只在 06:00–18:00 出现（SEA-AMBIENT-R05）。小时从唯一时钟读，
	# 鸟群自己不记时间；读档/睡觉/跨日都走同一条 `changed` 通道。
	var hour := float(world_clock.query().get("hour", 12.0))
	for node in find_children("*", "Node", true, false):
		if node.has_method("set_hour") and node.get_script() == GullGroupScript:
			if node.get_parent() != null and node.get_parent().get_script() == GullGroupScript:
				continue
			node.set_hour(hour)
			var groupclock: Callable = func(snapshot: Dictionary, flock: Node) -> void:
				if is_instance_valid(flock): flock.set_hour(float(snapshot.get("hour", 12.0)))
			world_clock.changed.connect(groupclock.bind(node))
		elif node.has_method("set_hour") and node.get_script() == GullFlockScript:
			if node.get_parent() != null and node.get_parent().get_script() == GullGroupScript:
				continue
			node.set_hour(hour)
			var gullclock: Callable = func(snapshot: Dictionary, flock: Node) -> void:
				if is_instance_valid(flock): flock.set_hour(float(snapshot.get("hour", 12.0)))
			world_clock.changed.connect(gullclock.bind(node))
	world_clock.changed.connect(func(snapshot: Dictionary) -> void:
		bird_root.set_hour(float(snapshot.get("hour", 12.0))))
	bird_root.set_hour(hour)


func _setup_camera() -> void:
	cam = get_node_or_null("Camera") as Camera3D
	if cam == null:
		cam = OrbitCamScript.new()
		cam.name = "Camera"
		add_child(cam)
		cam.setup(Vector3(-53.55, 78.12, 53.35), Vector3(0.45, 1.75, -0.65))
	else:
		# 场景里的机位（target / orbit_dir / distance）就是真源，按它铺一次。
		cam.call("refresh")


func _setup_markers() -> void:
	markers = get_node_or_null("LandingMarkers") as CanvasLayer
	if markers == null:
		markers = MarkersScript.new()
		markers.name = "LandingMarkers"
		add_child(markers)
	markers.zones = Zones
	markers.build(cam)
	markers.pointer_query=_pointer_pos
	markers.world_query = _landing_icon_world
	markers.suppress_query = _marker_suppressed
	markers.set_highlight(GameState.current_zone)


## 靠岸图标贴在哪（每帧由 LandingMarkers 调用）。
##
## 同一个图标承担两个方向，所以它得贴在「点下去会被操作的那个东西」上：
##   · 人在岸上、船正停在这个泊位 → 点它等于上船，图标贴到船上；
##   · 其余情况（人在船上 / 船不在泊位）→ 点它等于靠岸或换泊位，留在码头边缘。
## 以前一律钉在 dockEdge，而船就停在旁边 2.5 米处，视觉上图标像压在船上：
## 于是「点船」看起来像「点了码头的图标」，动作来源说不清。
func _landing_icon_world(zone_id: String, landing_id: String, fallback: Vector3) -> Vector3:
	if GameState.mode != GameState.Mode.ASHORE or boat == null:
		return fallback
	if zone_id != GameState.current_zone or landing_id != GameState.landing_id:
		return fallback
	var landing := _current_landing()
	if landing == null or not _berth_transfer.hull_at_berth(boat, landing):
		return fallback
	# 抬到船舱上方，和 dockEdge 的 +0.55 观感一致，不被船体挡住。
	return boat.global_position + Vector3.UP * 1.35


## 码头锚点标记要不要给近距图标让位。
##
## 岸上船停在泊位时，标记会被 `_landing_icon_world` 挂到船上；新的上船图标也
## 贴在同一艘船上 —— 两个 teal 圆圈叠在一起，读起来像渲染重影。此时只留近距
## 图标（它带「现在按 E 就上船」的语境），标记让位。
##
## 反过来不行：标记是常驻路标，近距图标只在热区里出现，让标记消失会让远处
## 的玩家找不到船。所以只在这一档让位。
func _marker_suppressed(zone_id: String, landing_id: String) -> bool:
	if _near_kind != "boat_board":
		return false
	return zone_id == GameState.current_zone and landing_id == GameState.landing_id


## 点船体 = 上船。
##
## 只有「船正停在当前泊位、人还在岸上」才成立 —— 其余情况点船不该改变航路，
## 否则站在岸上点到一搜停远的船会被莫名其妙送过去。
## 动作本身复用 _select_landing 的上船分支，避免两套上船路径跑出不同结果。
func _click_boat(screen: Vector2) -> bool:
	if actor_controller.mode() != GameState.Mode.ASHORE or boat == null or not boat.pick_hull(screen, cam): return false
	if _boat_key_action() != "board" or not _toggle_boat_by_key():
		hud.toast(str(_formal_berth_result(false).get("reason", "请走近泊位，松开方向键再上船")))
	return true


func _setup_player() -> void:
	# 小人挂在船锚下：船走人走，船转人转（网页版同理）。
	# 场景里已经有 Explorer 时沿用它（编辑器里摆的初始站位生效）。
	player = boat.get_node_or_null("Explorer") as Node3D
	if player == null:
		player = CharacterScript.new()
		player.name = "Explorer"
		boat.add_child(player)
		player.position = boat.boarding_position()
	player.build()
	player.scale = Vector3(1.0, 1.0, 1.0)
	player.set_rowing(true)
	# 交互探测器跟着人走：它只认世界里的 Interactable，与相机/屏幕无关。
	interactor = InteractorScript.new()
	interactor.name = "Interactor"
	interactor.active = false
	player.add_child(interactor)


func _setup_sunroom() -> void:
	var zone: Node = _zone_nodes.get("zone1")
	if zone == null:
		return
	sunroom_surface = zone.get_node_or_null("Models/太阳能木屋/太阳能木屋-海上区域") as Node3D
	if sunroom_surface == null:
		return
	# Interaction helpers use the anchors on the solar-room module.
	var runtime_parent: Node3D = sunroom_surface.get_node_or_null("前部倾斜太阳能房") as Node3D
	if runtime_parent == null:
		runtime_parent = sunroom_surface
	sunroom_view = _ensure_sunroom_runtime_node(runtime_parent, "SunroomView", "res://src/facilities/sunroom_view.gd")
	if sunroom_view != null and sunroom_view.has_method("configure"):
		sunroom_view.configure(sunroom_surface)
	var refresh := func() -> void: _apply_sunroom_state()
	# 端点和交互锚点由阳光房场景保存；Bootstrap 只负责注入状态服务与角色命令。
	# 这样用户调整太阳房实例/楼板时，不会留下一套脱离场景的隐形坐标。
	var repair_anchor := runtime_parent.get_node_or_null("SunroomRepairAnchor") as Node3D
	var bottom_anchor := runtime_parent.get_node_or_null("SunroomLadderBottomAnchor") as Node3D
	var top_anchor := runtime_parent.get_node_or_null("SunroomLadderTopAnchor") as Node3D
	var upper_anchor := runtime_parent.get_node_or_null("SunroomUpperRestoreAnchor") as Node3D
	var damage_anchor := runtime_parent.get_node_or_null("SunroomDamageAnchor") as Node3D
	if repair_anchor == null or bottom_anchor == null or top_anchor == null or upper_anchor == null or damage_anchor == null:
		push_error("solar_cabin_surface 缺少阳光房玩法锚点")
		return
	var repair: Node = _ensure_sunroom_runtime_node(runtime_parent, "SunroomRepair", "res://src/facilities/sunroom_repair_interactable.gd")
	if repair != null and repair.has_method("configure"):
		repair.position = repair_anchor.position
		repair.configure(Economy.sunroom, refresh)
	var upper: Node = _ensure_sunroom_runtime_node(runtime_parent, "SunroomUpperRestore", "res://src/facilities/sunroom_upper_interactable.gd")
	if upper != null and upper.has_method("configure"):
		upper.position = upper_anchor.position
		upper.configure(Economy.sunroom, refresh)
	var bottom: Node = _ensure_sunroom_runtime_node(runtime_parent, "SunroomLadderBottom", "res://src/facilities/sunroom_ladder_interactable.gd")
	var top: Node = _ensure_sunroom_runtime_node(runtime_parent, "SunroomLadderTop", "res://src/facilities/sunroom_ladder_interactable.gd")
	var ladder := sunroom_surface.find_child("ladder_022", true, false)
	var damage_parent: Node3D = ladder.get_node_or_null("ConstructionPose") if ladder != null else null
	if damage_parent == null:
		damage_parent = runtime_parent
	var damage: Node3D = _ensure_sunroom_runtime_node(damage_parent, "SunroomDamage", "res://src/facilities/sunroom_damage_visual.gd")
	if damage != null:
		damage.global_position = damage_anchor.global_position
	var base: Vector3 = bottom_anchor.global_position
	var roof: Vector3 = top_anchor.global_position
	if bottom != null and bottom.has_method("configure"):
		bottom.position = bottom_anchor.position
		bottom.configure(Economy.sunroom, Callable(actor_controller, "climb_ladder"), "up", base, roof)
	if top != null and top.has_method("configure"):
		top.position = top_anchor.position
		top.configure(Economy.sunroom, Callable(actor_controller, "climb_ladder"), "down", base, roof)
	if not Economy.sunroom.changed.is_connected(_apply_sunroom_state):
		Economy.sunroom.changed.connect(_apply_sunroom_state)
	_apply_sunroom_state()

func _sunroom_facility(name: String) -> Node3D:
	if sunroom_surface == null:
		return null
	var root := sunroom_surface.get_parent() as Node3D
	return root.get_node_or_null("Facilities/" + name) as Node3D if root != null else null

func _ensure_sunroom_runtime_node(parent: Node3D, node_name: String, script_path: String) -> Node3D:
	var existing: Node3D = parent.get_node_or_null(node_name) as Node3D
	if existing != null:
		return existing
	var node := Node3D.new()
	node.name = node_name
	node.set_script(load(script_path))
	parent.add_child(node)
	return node
	Economy.sunroom.changed.connect(_apply_sunroom_state)

func _apply_sunroom_state() -> void:
	if Economy.sunroom == null:
		return
	var day := int(world_clock.day) if world_clock != null else 1
	Economy.sunroom.set_calendar_day(day)
	if sunroom_view != null and sunroom_view.has_method("apply_stage"):
		sunroom_view.apply_stage(Economy.sunroom.stage, Economy.sunroom.season())
	var repair: Node = sunroom_surface.find_child("SunroomRepair", true, false) if sunroom_surface != null else null
	var upper: Node = sunroom_surface.find_child("SunroomUpperRestore", true, false) if sunroom_surface != null else null
	var bottom: Node = sunroom_surface.find_child("SunroomLadderBottom", true, false) if sunroom_surface != null else null
	var top: Node = sunroom_surface.find_child("SunroomLadderTop", true, false) if sunroom_surface != null else null
	for node in [repair, upper, bottom, top]:
		if node == null:
			continue
		if node.has_method("set_sunroom_stage"):
			node.set_sunroom_stage(Economy.sunroom.stage)
		if node == repair:
			node.visible = Economy.sunroom.stage == "ruined"
		elif node == upper:
			node.visible = Economy.sunroom.stage == "ladder_fixed"
		else:
			node.visible = Economy.sunroom.ladder_repaired()
	var damage: Node = sunroom_surface.find_child("SunroomDamage", true, false) if sunroom_surface != null else null
	if damage != null:
		damage.visible = Economy.sunroom.stage == "ruined"
	var zone: Variant = _zone_nodes.get("zone1")
	if zone != null:
		for area in zone.walk_areas:
			if str(area.area_id) == "sunroom_upper_deck":
				var accessible: bool = Economy.sunroom.ladder_repaired()
				if area.active != accessible:
					area.active = accessible
					zone.rebuild_ground()

func _setup_gather() -> void:
	gather = get_node_or_null("World/Gameplay/GatherField") as Node3D
	if gather == null:
		gather = GatherFieldScript.new()
		gather.name = "GatherField"
		add_child(gather)
	gather.construction = Economy.construction
	gather.energy_reason = Economy.energy.reason
	gather.build()
	gather.collected.connect(_on_gathered)
	gather.blocked.connect(func(reason: String) -> void:
		if hud != null:
			hud.toast(reason))


## 世界里的建造牌：从 assets/data/build_sites.json 生成。
func _setup_build() -> void:
	build_field = get_node_or_null("World/Gameplay/BuildField") as Node3D
	if build_field == null:
		build_field = BuildFieldScript.new()
		build_field.name = "BuildField"
		add_child(build_field)
	build_field.construction = Economy.construction
	build_field.build()
	build_field.work_started.connect(func(_id: String, site: String, seconds: float) -> void:
		hud.toast("开工 · %s（%d 秒）" % [site, int(round(seconds))]))
	build_field.finished.connect(func(_id: String, level: int) -> void:
		_sync_zone_levels()
		hud.toast("竣工 · %s 升到 Lv.%d" % [_id_name(_id), level], 2.6))


## 世界里的菜箱：区块中独立场景负责位置，FarmField 登记，规则在 Economy.farm。
func _setup_farm() -> void:
	farm_field = get_node_or_null("World/Gameplay/FarmField") as Node3D
	if farm_field == null:
		farm_field = FarmFieldScript.new()
		farm_field.name = "FarmField"
		add_child(farm_field)
	farm_field.farm_model = Economy.farm
	farm_field.build()
	farm_field.acted.connect(_on_farm_acted)
	for plot in farm_field.plots:
		plot.use_action_menu = true
		plot.interaction_requested.connect(_open_plot_options)
	if Economy.farm != null and not Economy.farm.became_ready.is_connected(_on_crop_ready):
		Economy.farm.became_ready.connect(_on_crop_ready)


func _on_farm_acted(plot_id: String, event: String, payload: Dictionary) -> void:
	# FarmPlot emits only after a successful business command, including E.
	# One success event owns presentation; starting a hold must not fake a reward.
	if event in ["planted","watered","harvested"]:
		var plot: Node3D = farm_field.find(plot_id)
		var visual := payload.duplicate()
		if is_instance_valid(plot) and actor_controller.mode() == GameState.Mode.ASHORE:
			var soil: Vector3 = plot.crop_view().global_position
			var offset: Vector3 = soil - player.global_position
			if Vector2(offset.x, offset.z).length() > 0.05:
				player.rotation.y = atan2(offset.x, offset.z)
			visual["soil"] = soil
		player.play_farm_action(event,visual)
		_note_refresh = 0.0
	match event:
		"planted":
			hud.toast("播下 · %s（需 %d 个浇水日）" % [
				str(payload.get("name", "")), int(payload.get("days", 0))])
		"enriched":
			hud.toast("施了营养泥 · 还需 %d 个浇水日" % payload.days)
		"watered":
			hud.toast("浇水 · %s" % str(payload.get("name", "")))
		"harvested":
			var reward: Dictionary = payload.get("reward", {})
			var bits: Array = []
			for id in reward.keys():
				var item: Dictionary = ItemDB.get_item(str(id))
				bits.append("%s×%d" % [str(item.get("icon", "•")), int(reward[id])])
			hud.toast("收获 · %s  %s" % [str(payload.get("name", "")), " ".join(bits)], 2.2)
		_:
			pass


func _on_crop_ready(plot_id: String, crop_id: String) -> void:
	# 只在玩家当前所在区块提示，别在别的岛上喊「菜熟了」。
	var zone := ""
	if farm_field != null:
		var node: Node3D = farm_field.find(plot_id)
		if node != null:
			zone = str(node.zone_id)
	if zone != "" and zone != GameState.current_zone:
		return
	var name := str(Economy.farm.crop_def(crop_id).get("name", crop_id))
	hud.toast("熟了 · %s（%s）" % [name, _plot_name(plot_id)], 2.4)


func _plot_name(plot_id: String) -> String:
	var spec: Dictionary = Economy.farm.spec(plot_id) if Economy.farm != null else {}
	return str(spec.get("name", plot_id))


func _id_name(id: String) -> String:
	var spec: Dictionary = Economy.SITES.get(id, {})
	return str(spec.get("name", id))


func _setup_prompt() -> void:
	prompt = get_node_or_null("InteractPrompt") as CanvasLayer
	if prompt == null:
		prompt = PromptScript.new()
		prompt.name = "InteractPrompt"
		add_child(prompt)
	# 2026-11-06 重新打开。这条提示在「服务口袋」那次改版里被整体关掉了，
	# 理由是菜箱改成点击冒泡菜单、不需要底部条 —— 但采集点、出货箱、房门、
	# 订单板、绞盘都没有冒泡菜单，于是「站在东西前面该按什么」在画面上完全没有提示。
	# 玩家原话：「还有很多交互位置没有 E 键可以用的地方，导致没有鼠标就无法操作」。
	# 现在它只承担一件事：有焦点时显示 `E 动作 · 名称` + 按住进度。
	# 近距交互改为原悬停图标；底部文字操作说明不再显示。
	prompt.enabled = false
	interactor.target_changed.connect(prompt.focus_changed)
	prompt.action_requested.connect(_activate_near_action)
	if interactor != null:
		interactor.blocked.connect(func(reason: String) -> void:
			interactor.auto_hold = false
			hud.toast(reason)
			if prompt != null:
				prompt.flash_blocked(reason))
		# 自动接近的流程里，动作一旦成功就不要再按着 E（否则会连采同一个点）。
		interactor.completed.connect(func(_spot: Node3D, _reward: Dictionary) -> void:
			# 展开选择不是成功结算，不能提前播放“完成啦”。
			if str(_reward.get("event", "")) != "options": prompt.celebrate()
			interactor.auto_hold = false)


## ---- 打捞绞盘 ---------------------------------------------------------------

@onready var _salvage_site: Node3D = $World/Zones/Zone1HomeHarbor/Models/绞盘打捞台

func _setup_salvage() -> void:
	salvage_winch = _salvage_site.get_node("Facilities/SalvageWinch")
	salvage_winch.rewards = Economy.salvage
	salvage_winch.opened.connect(_open_salvage)

	salvage_panel = get_node_or_null("SalvagePanel")
	if salvage_panel == null:
		salvage_panel = SalvagePanelScript.new()
		salvage_panel.name = "SalvagePanel"
		add_child(salvage_panel)
	salvage_panel.finished.connect(_on_salvage_finished)


func _setup_trade() -> void:
	trade_board = _salvage_site.get_node("Facilities/TradeBoard")
	trade_board.opened.connect(_open_fishery_construction)
	order_panel = get_node_or_null("OrderPanel")
	if order_panel == null:
		order_panel = OrderPanelScript.new()
		order_panel.name = "OrderPanel"
		order_panel.inventory = Economy.inventory
		add_child(order_panel)
	order_panel.inventory = Economy.inventory
	order_panel.model = Economy.orders
	order_panel.fulfill_requested.connect(_on_order_fulfill)
	order_panel.reroll_requested.connect(_on_order_reroll)
	if Economy.orders != null:
		Economy.orders.fulfilled.connect(_on_order_fulfilled)
		Economy.orders.changed.connect(func() -> void:
			if order_panel != null and order_panel.is_open():
				order_panel.refresh())
	_bind_supply_counter()
	_bind_occlusion_reveals()
	var fishery_zone: Node3D = _zone_nodes.get("zone1")
	_fishery_visual = _salvage_site.get_node("WildFishery")
	_fishery_visual.configure(fishery_zone, water_node)
	_fishery_visual.projection_changed.connect(_on_fishery_projection_changed)
	_fishery_schools = _fishery_visual.get_node("FisherySchools")
	for school in _fishery_schools.get_children(): school.set_water(water_node)
	_fishery_harvest = _fishery_visual.get_node("Facilities/FisheryHarvest")
	_fishery_harvest.configure(Economy.fishery,_harvest_fishery)
	_fishery_marker = preload("res://src/ui/fishery_marker.gd").new()
	add_child(_fishery_marker)
	_fishery_marker.configure(cam,_fishery_harvest,func() -> Dictionary: return {"pending":Economy.fishery.pending},func() -> bool: return not input_blocked() and not dive.active and not cam.panning)
	_fishery_marker.harvest_requested.connect(_request_fishery_harvest)
	# Upgrade state projects the authored shore and net; no duplicate business owner.
	Economy.fishery.changed.connect(_on_fishery_changed)
	_on_fishery_changed()


## 家园补给站 → 渔场（SEA-AQUA-R04）。只转发一次命令，规则在 FisheryModel。
func _upgrade_fishery() -> Dictionary:
	if not journey.is_unlocked("fishery"): return {"blocked": journey.lock_reason("fishery")}
	return Economy.fishery.upgrade()

func _open_fishery_construction(_board: Node3D) -> void:
	if not _journey_allows("fishery"): return
	if not Economy.fishery.unlocked:
		actor_controller.complete_interaction()
		hud.open_aqua_upgrade(_upgrade_fishery)

func _request_fishery_harvest() -> void:
	if input_blocked(): return
	if not _journey_allows("fishery"): return
	var reason: String = Economy.fishery.harvest_reason()
	if reason == "": reason = _land_reach_reason(_fishery_harvest)
	if reason != "":
		hud.toast(reason)
		return
	_interact_here(_fishery_harvest,_harvest_fishery)

func _harvest_fishery() -> Dictionary:
	if not journey.is_unlocked("fishery"): return {"blocked": journey.lock_reason("fishery")}
	var result: Dictionary = Economy.fishery.harvest()
	if result.has("fish"):
		pickup_progress.receive({"fish":int(result.fish)})
		hud.toast(str(result.message))
	return result

## Upgrade/restore swaps only the authorized surface; the utility pole stays intact.
func _on_fishery_changed() -> void:
	var unlocked: bool = Economy.fishery.unlocked
	if trade_board != null:
		trade_board.visible = not unlocked and journey.is_unlocked("fishery")
	if salvage_winch != null:
		salvage_winch.visible = not unlocked and Scope.command_enabled("salvage") and journey.is_unlocked("salvage")
	if _fishery_visual != null: _fishery_visual.apply_upgrade(unlocked)
	if _fishery_schools != null: _fishery_schools.visible = unlocked
	if _fishery_harvest != null: _fishery_harvest.refresh()
	if _fishery_marker != null: _fishery_marker.refresh()

func _on_fishery_projection_changed() -> void:
	navigation.invalidate()
	Zones.bind_scene(_zone_nodes.zone1)
	if props != null:
		props.ocean.invalidate()
		props.sync_population(world_clock.query(),boat.position)


## 海上补给站：正面招牌下的交互点 → 打开补给页。
##
## 只做「把点击接到已有的商店页」这一件事：种子价格来自 Crop 定义、
## 土壤价格来自 material_shop，扣钱与库存检查走 Farm / Inventory 的公开端口。
## 这里不持有一份商品表，也不新增数值。
func _bind_supply_counter() -> void:
	var shop: Node = _zone_nodes.get("sea_supply")
	if shop == null:
		return
	if shop.has_method("configure_view_subject"):
		var ashore_query := func() -> bool: return actor_controller.mode() == 0
		shop.configure_view_subject(player, ashore_query, cam)
	var counter := shop.get_node_or_null("Objects/SupplyCounter")
	if counter != null and counter.has_signal("opened"):
		counter.opened.connect(_open_supply)


## 街区级遮挡透视：室内 / 隧道 / 船在建筑背面，都要能看见人。
##
## 礼品商店那套（RoofReveal + SightlineReveal）只认单间店铺，街区有 452 个实例、
## 66 种组件，逐个列 asset_id 不现实。这里由 `occlusion_reveal.gd` 按类别后缀自己选件，
## Main 只负责两件事：把玩家与相机交进去、别在编辑器里插手。
func _bind_occlusion_reveals() -> void:
	for zone_id in _zone_nodes:
		var zone: Node = _zone_nodes[zone_id]
		var reveal := zone.get_node_or_null("OcclusionReveal")
		if reveal != null and reveal.has_method("configure_subject"):
			reveal.configure_subject(player, cam)
			if reveal.has_method("configure_story_mode"):
				reveal.configure_story_mode(func() -> int: return actor_controller.mode())


func _open_supply(_counter: Node3D) -> void:
	_on_click_command("shop")


func _open_orders(_board: Node3D) -> void:
	if Scope.minimal():
		_on_click_command("shop")
		return
	if order_panel == null or order_panel.is_open():
		return
	order_panel.set_open(true)
	if interactor != null:
		interactor.auto_hold = false


func _on_order_fulfill(uid: String) -> void:
	if Scope.minimal(): return
	if Economy.orders == null:
		return
	var res: Dictionary = Economy.orders.fulfill(uid)
	if not res.get("ok", false):
		order_panel.note(str(res.get("reason", "交付失败")))
		return
	order_panel.refresh()


func _on_order_reroll() -> void:
	if Scope.minimal(): return
	if Economy.orders == null:
		return
	var res: Dictionary = Economy.orders.reroll()
	if not res.get("ok", false):
		order_panel.note(str(res.get("reason", "换不了")))
		return
	order_panel.refresh()
	order_panel.note("换了一批新单子")


func _on_order_fulfilled(order: Dictionary, reward: Dictionary) -> void:
	var parts: Array = []
	for k in reward.keys():
		parts.append("%s×%d" % [ItemDB.label(str(k)), int(reward[k])])
	hud.toast("交单 · %s · %s" % [str(order.get("customer", "")), "  ".join(parts)], 3.2)


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("找不到数据表：%s" % path)
		return {}
	var data: Variant = JSON.parse_string(f.get_as_text())
	return data if data is Dictionary else {}


func _open_salvage(_winch: Node3D) -> void:
	if Scope.minimal(): return
	if not _journey_allows("salvage"): return
	if salvage_panel == null or salvage_panel.is_open():
		return
	salvage_panel.begin()
	if interactor != null:
		interactor.auto_hold = false
	hud.toast("已下钩")


func _on_salvage_finished(haul: Dictionary, ok: bool) -> void:
	if not ok and haul.is_empty():
		return  # 中途 ESC 退出：不结算、不进冷却，也不吓人
	if not ok:
		# 断线有代价：短冷却，但不至于让人干等（重试本身就是玩法的一部分）。
		Economy.salvage_ready_at = Time.get_ticks_msec() / 1000.0 + 8.0
		if salvage_winch != null:
			salvage_winch.play_snap()
		hud.toast("这一趟断了线 · 8 秒后才能再下钩")
		return
	var now := Time.get_ticks_msec() / 1000.0
	var result: Dictionary = Economy.commit_salvage_result(now, haul)
	if not result.get("ok", false):
		hud.toast(str(result.get("reason", "材料仓放不下这整笔打捞")))
		return
	if salvage_winch != null:
		salvage_winch.play_reel()
	var parts := PackedStringArray()
	for k in result.get("added", {}).keys():
		parts.append("%s +%d" % [ItemDB.label(str(k)), int(result.added[k])])
	hud.toast("打捞上来 · " + "  ".join(parts))


func _setup_hover() -> void:
	hover = get_node_or_null("HoverCard")
	if hover == null:
		hover = HoverCardScript.new()
		hover.name = "HoverCard"
		add_child(hover)
	hover.camera = cam
	hover.markers = markers
	hover.props = props
	hud.world_actions.opened.connect(hover.hide_near_focus)
	# 交互器在 Main 之后更新焦点，同帧刷新图标，避免菜单关闭时落后一帧。
	interactor.target_changed.connect(func(_spot): _update_near_interaction())
	interactor.progress_changed.connect(func(ratio: float):
		if ratio <= 0.0 and hover._near_progress != null: hover._near_progress.hide())
	hover.near_requested.connect(_activate_near_action)
	# 走不到的目标不给悬停图标、不改指针 —— 有图标就等于「这里能点」，
	# 玩家点了却弹不出东西，只会觉得界面坏了。判定与点击提示共用同一个函数。
	hover.reach_gate = _land_reach_reason


## 点近距图标：读 `_near_action()` 的同一份仲裁结果，绝不另判一次。
##
## 以前这里写的是 `if _boat_key_action() == "board": ... elif 交互物: ...`，
## 于是「船上·泊位」这一支（boat_action == "leave"）掉进了 else 分支，
## 点图标走的是海面打捞判定 —— 玩家在泊位点「上岸」图标，船却在捞东西。
func _activate_near_action() -> void:
	if hud != null and hud.world_actions != null and hud.world_actions.is_open():
		return
	# 钓鱼进行中提示条上的 E 键归钓鱼（提竿 / 收竿）。
	if _fishing_engaged:
		_fishing_press()
		return
	var action := _near_action()
	if action.is_empty():
		return
	match str(action.get("kind", "")):
		"boat_board", "boat_leave":
			_toggle_boat_by_key()
		"pick":
			_press_sea_pick(action.get("pick", {}))
		"coffee_sit", "coffee_talk", "coffee_stand":
			_activate_coffee_action(action)
		"spot":
			_open_spot_bubbles(action.get("node"))


## 悬停与自动交互每帧更新：面板打开 / 潜水时整体关掉，避免抢指针。
func _update_pointer_ui() -> void:
	if hover == null:
		return
	if markers != null: markers.visible = hud.visible and not hud.is_modal() and not hud.menu.active and not hud.menu.external_open()
	var panel_open: bool = (hud != null and hud.is_modal()) \
		or (hud != null and hud.world_actions.is_open()) \
		or (salvage_panel != null and salvage_panel.is_open()) \
		or (order_panel != null and order_panel.is_open()) \
		or (cam_panel != null and cam_panel.is_open()) \
		or (grade != null and grade.visible)
	hover.enabled = not dive.active and not panel_open \
		and (cam == null or not cam.panning)
	hover.current_zone = GameState.current_zone
	if hover.enabled:
		hover.update_hover(_pointer_pos())
	elif cam == null or not cam.panning:
		# 拖动镜头时别清指针：相机会把指针设成「抓取」，这里一清就抖成箭头。
		hover.clear()



## 调试：把打捞小游戏推进到某个阶段。只在截图/回归里用，不影响真实输入。
func _debug_salvage_to(stage: String) -> void:
	var m = salvage_panel.model
	if m == null:
		return
	if stage == "reel" or stage == "done":
		# Phase 从 IDLE=0 开始，DROP 是 1；按值写容易漏，这里用常量。
		while m.phase == SalvageModelLib.Phase.DROP and m.depth < 1.0:
			m.update(0.05, false)
		m.press()
		var guard := 0
		var target := 0.55 if stage == "reel" else 1.0
		while m.progress < target and not m.is_finished() and guard < 4000:
			m.update(0.016, m.tension < 0.60)
			guard += 1
		salvage_panel._sync()


## 调试：打印绞盘的实际世界包围盒（核对尺寸/落点用）。
func _dump_winch() -> void:
	var box := AABB()
	var first := true
	var stack: Array = [salvage_winch]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			var b: AABB = mi.global_transform * mi.mesh.get_aabb()
			print("[winch] ", mi.get_path(), " size=", b.size, " pos=", b.position)
			box = b if first else box.merge(b)
			first = false
		stack.append_array(n.get_children())
	print("[winch] total ", box.position, " size=", box.size,
		" node=", salvage_winch.position, " scale=", salvage_winch.scale)


## 缩放时给一句「缩放 62%」的反馈；手动航行时把已走过的航段从虚线上裁掉。
func _update_camera_feedback() -> void:
	if cam != null and hud != null:
		hud.set_follow_locked(cam.follow_enabled)
		var d: float = cam.distance
		if absf(d - _zoom_seen) > maxf(0.4, _zoom_seen * 0.004):
			_zoom_seen = d
			hud.note_zoom(cam.zoom_ratio())
## 鼠标位置：正常取真实指针；调试参数可以钉在绞盘或指定像素上。
func _pointer_pos() -> Vector2:
	if _debug_mouse.is_empty():
		return get_viewport().get_mouse_position()
	if _debug_mouse == "winch" and salvage_winch != null:
		return cam.unproject_position(salvage_winch.global_position + Vector3.UP * 0.75)
	var parts := _debug_mouse.split(",")
	if parts.size() >= 2:
		return Vector2(float(parts[0]), float(parts[1]))
	return get_viewport().get_mouse_position()


func _interact_here(node: Node3D, command := Callable()) -> void:
	if not actor_controller.interact_here(node, command):
		hud.toast("请走近后互动")

## 点中悬停目标时分派交互、上下船或近距拾取。
func _activate_hover(hit: Dictionary) -> bool:
	match str(hit.get("type", "")):
		"spot":
			# 把命中点的屏幕位置一并带过去：目标远到投影出屏时，
			# 气泡靠它钉在玩家点下去的地方，而不是「开一帧就关」。
			var at: Variant = hit.get("screen", Vector2.INF)
			_open_spot_bubbles(hit.node, at if at is Vector2 else Vector2.INF)
			return true
		"landing":
			_select_landing(hit.hit)
			return true
		"prop":
			_handle_prop_click(hit.hit)
			return true
	return false


## 滤镜面板（P 键开关）。场景里已经挂好时直接复用，别重复加一层。
## 相机面板：调试/观察用，不影响玩法。场景里挂好就复用。
func _setup_camera_panel() -> void:
	cam_panel = get_node_or_null("CameraPanel") as CanvasLayer
	if cam_panel == null:
		cam_panel = CameraPanelScript.new()
		cam_panel.name = "CameraPanel"
		add_child(cam_panel)
	cam_panel.bind_camera(cam)


func _setup_grade() -> void:
	grade = get_node_or_null("ColorGrade") as CanvasLayer
	if grade == null:
		grade = ColorGradeScript.new()
		grade.name = "ColorGrade"
		add_child(grade)
	# 面板的「测试」页（SEA-TOOL）不会自己去摸 Economy / 世界时间 / 天气 ——
	# 那几个状态各有所有者，测试工具只拿到一份端口。缺哪个，页面就把那一组禁用。
	grade.sea_page.bind(_sea_weather_readout, weather_service.preset, weather_service.override_conditions)
	grade.set_test_ports({
		"catalog": Callable(self, "_debug_catalog"),
		"count": func(id: String) -> int: return Economy.count(id),
		"give": func(amounts: Dictionary) -> void: Economy.give(amounts),
		"clock": func() -> Dictionary: return world_clock.query(),
		"set_time": Callable(self, "_debug_set_clock"),
		"weather": func() -> String: return weather_service.kind,
		"set_weather": func(kind: String) -> bool: return weather_service.set_weather(kind),
		"energy": func() -> Dictionary: return {"current": Economy.energy.current, "maximum": Economy.energy.maximum},
		"refill_energy": func() -> void: Economy.energy.refill(),
		"journey": func() -> Dictionary: return journey.summary(),
		"unlock_all": Callable(self, "_debug_unlock_all"),
	})


## 测试页「一键解锁全部」（SEA-TOOL）：只调用 SEA-QUEST 的公开 grant_all → 触发同一套入口刷新。
func _debug_unlock_all() -> void:
	journey.grant_all()


## 测试页的可加物品清单。直接读物品表，不另立一份「测试专用资源列表」——
## 表里加了新物品，这一页下次打开就有了。
func _debug_catalog() -> Array:
	var rows := []
	for id in ItemDB.all_ids():
		var item: Dictionary = ItemDB.get_item(id)
		rows.append({"id": str(id), "label": str(item.get("label", id))})
	return rows


## 测试页的时间入口（SEA-TOOL-R03）。
##
## 只改 WorldClock 已经存在的两个公开字段，然后照常广播一次变化事件 ——
## 07:00 晨次结算、HUD 日历、昼夜与天气表现都由原来的订阅者接着处理。
## 这里**没有**第二条时间实现，也没有新增存档字段：存档照旧从 clock 取快照。
func _debug_set_clock(day: int, seconds: float) -> void:
	var next_day := maxi(1, day)
	var next_seconds := fposmod(seconds, 86400.0)
	var jumped: bool = next_day != int(world_clock.day)
	world_clock.day = next_day
	world_clock.seconds = next_seconds
	if jumped:
		world_clock.day_changed.emit(next_day)
	world_clock.changed.emit(world_clock.query())


func _setup_props() -> void:
	props = get_node_or_null("World/Gameplay/SeaProps") as Node3D
	if props == null:
		props = PropsScript.new()
		props.name = "SeaProps"
		add_child(props)
	props.water_surface = water_node
	props.water_point_clear = func(p: Vector2) -> bool: return navigation.is_open_water(p.x, p.y)
	props.zones = Zones
	props.give_resource = Economy.add_resource
	props.receive_all = Economy.inventory.add_all
	props.can_receive = Economy.inventory.can_add
	# 每个钓点区域只产一条鱼（用户 2026-12-10 要求）：鱼群生成时就经这个端口把
	# 「这一竿能钓到的那一条」定下来，水下黑影按它的体长缩放，抛竿时原样交给规则层。
	# props 不该知道世界时钟，也不该知道「离岸多远」怎么算 —— 与 zones 同一原则。
	props.catch_for = _fishing_catch_for
	props.blocked.connect(func(reason: String): hud.toast(reason))
	if Scope.minimal():
		props.crate_count = 6
		props.planks_only = true
		props.school_count = 4
	props.ocean_enabled = true
	props.build()
	props.sync_population(world_clock.query(),boat.position)
	props.collected.connect(_on_crate_collected)


## 一个钓点区域预锁的渔获：`{"species": 鱼种ID, "length_cm": 体长}`。
##
## 栖息地看这个点「背离船」方向往外探到第一处岸有多远（与 `_fishing_spot_context` 同一算式），
## 季节与时段取世界时钟此刻。池为空（这一档此刻没有鱼出没）时返回空字典 ——
## 规则层会退回抛竿时现 roll，黑影按中等体型给，不会凭空造一条不存在的鱼。
##
## 鱼群位置是固定的、船可以停在任意一侧，所以「背离船」取**离船心最远的那个方向**：
## 贴着栈桥停船时栈桥在另一侧，判定才对得上（与 `_fishing_anchor` 的设计一致）。
func _fishing_catch_for(point: Vector2, _slot: String) -> Dictionary:
	var away := point - Vector2(boat.global_position.x, boat.global_position.z) \
		if is_instance_valid(boat) else Vector2(0, 1)
	var clock: Dictionary = world_clock.query()
	var context := {
		"habitat": FishCatalog.habitat_at(point.x, point.y, away, navigation.is_open_water),
		"season": clock.season,
		"hour": float(clock.get("hour", 12.0)),
	}
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var id := FishCatalog.roll(rng, context)
	if id == "":
		return {}
	return {"species": id, "length_cm": FishCatalog.roll_length_cm(id, rng)}


## 海上拾取的进度条与成功收获浮层：角色头顶，停稳后才打捞。
##
## 单独一个模块（src/pickups/pickup_progress.gd），主场景只负责接线：
## 什么时候开始、进度是多少、什么时候收。
##
## 挂角色而不是挂目标：镜头跟着角色走，目标一偏出取景框条就一起消失，
## 玩家在最需要看进度的那几秒反而什么都没有。角色永远在画面里。
func _setup_pickup_progress() -> void:
	pickup_progress = preload("res://src/pickups/pickup_progress.gd").new()
	pickup_progress.name = "PickupProgress"
	add_child(pickup_progress)
	pickup_progress.camera = cam
	pickup_progress.subject = player


## 钓鱼的装配：rig（竿 / 线 / 漂 / 渔获）+ 动作（手臂 IK）注册进 Character。
##
## 为什么 rig 挂在主场景而不是角色上：竿不跟手骨走（见 fishing_rig.gd 文件头），
## 它每帧由动作按姿势表摆到 body_pivot 的全局变换上；挂角色身上反而多一层无用父子关系。
## 但动作必须注册进 Character —— 只有它才知道现在该播哪一段（`_actions[_action].sample`）。
##
## `register_action` 的 duration 只是「一次性动作时钟」的上限：钓鱼的时长由玩法决定
## （等待随机 1.8–5.5 秒），这里给一个足够长的值，结束时由 `_end_fishing()` 主动取消，
## 不靠时钟走完。
func _setup_fishing() -> void:
	fishing_rig = FishingRigScript.new()
	fishing_rig.name = "FishingRig"
	add_child(fishing_rig)
	fishing_rig.water = water_node
	fishing_action = FishingActionScript.new()
	fishing_action.rig = fishing_rig
	fishing_action.state_query = _fishing_state
	if not player.register_action("fishing", fishing_action, 600.0):
		push_error("钓鱼动作注册失败：Character 已有同名动作")
		return
	# 一竿结束（无论成败）时给反馈；结算已经由 FishingService 原子完成。
	Economy.fishing.resolved.connect(_on_fishing_resolved)


## 海面只装配稳定会话所有者；海底PackedScene按来源海域真正切换，不常驻几何。
func _setup_dive() -> void:
	dive = DiveSession.new()
	dive.name = "DiveSession"
	add_child(dive)
	dive.configure(self)
	dive.give_resource = Economy.add_resource
	dive.give_rewards = Economy.inventory.add_all
	dive.reward_prepare = Economy.inventory.begin_add_all
	dive.reward_commit = Economy.inventory.commit_add_all
	dive.reward_rollback = Economy.inventory.rollback_add_all
	dive.source_query = _dive_source_at
	dive.depth_changed.connect(_on_depth_changed)
	dive.zone_changed.connect(_on_dive_zone)
	dive.air_changed.connect(_on_dive_air)
	dive.message.connect(func(text: String) -> void: hud.toast(text))
	dive.exited.connect(_on_dive_exited)


func _setup_hud() -> void:
	hud = get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		hud = HUDScript.new()
		hud.economy = Economy
		hud.zones = Zones
		hud.game_state = GameState
		add_child(hud)
	hud.economy = Economy
	hud.zones = Zones
	hud.game_state = GameState
	# 地图上的「你」要真实世界坐标，不能拿区块中心糊弄：船开到两块之间时中心环会撒谎。
	hud.player_query = func() -> Dictionary:
		if player == null: return {}
		return {"zone":GameState.current_zone,"position":player.global_position}
	hud.journey_query = _journey_lock_text
	hud.journey_task_query = _journey_active_task
	hud.journey_tasks_query = _journey_tasks_card
	hud.bind_models()
	hud.command_requested.connect(_on_click_command)
	hud.dive_pressed.connect(_on_dive)
	hud.site_focus_requested.connect(_on_focus_site)
	hud.plot_focus_requested.connect(_on_focus_plot)
	hud.rest_requested.connect(_rest_for_day)
	hud.facility_build_requested.connect(_on_build_facility)
	hud.ship_upgrade_requested.connect(_on_upgrade_ship)
	# 背包满时只提示一次，连着刷同一句会盖住别的反馈。
	Economy.overflow.connect(func(id: String, amount: int) -> void:
		hud.toast("背包已满 · %s×%d 没能装下" % [ItemDB.label(id), amount], 3.0))
	# 体力条（SEA-ENERGY）：右下角常驻，体力每次变动直接推给角标 HUD。
	Economy.energy.changed.connect(func(current: float, maximum: float) -> void:
		hud.corner.set_stamina(current, maximum))
	hud.corner.set_stamina(Economy.energy.current, Economy.energy.maximum)
	Economy.energy.tired.connect(func() -> void:
		hud.toast("有点累了 · 回家睡一觉会好起来", 3.0))
	Economy.energy.exhausted.connect(_on_energy_exhausted)


## 所有按钮和快捷键共享命令入口，取消不留下待执行动作。
## 命令/入口到主线功能的映射；未列出的命令属于基础生活或工程入口，不受随行解锁限制。
func _command_feature(command: String) -> String:
	match command:
		"craft": return "craft"
		"shop": return "shop_general"
		"storage": return "storage"
		"room_decorate": return "room_decorate"
	return ""

func _journey_lock_text(feature: String) -> String:
	return journey.lock_reason(feature)

func _journey_allows(feature: String) -> bool:
	var reason: String = journey.lock_reason(feature)
	if reason.is_empty(): return true
	if hud != null: hud.toast(reason)
	return false

func _after_journey_changed() -> void:
	if building_controller != null and building_controller.book != null: building_controller.refresh_recipe_access()
	if hud != null:
		if hud.has_method("refresh_corner_visibility"): hud.refresh_corner_visibility()
		elif hud.has_method("refresh_feature_locks"): hud.refresh_feature_locks()
	_on_fishery_changed()

## 同一帧里首谈可能同时触发 NPC 本领与来信解锁；合并成一条提示，避免互相覆盖。
var _pending_unlocks: Array[String] = []
var _unlock_notice_queued := false

func _queue_unlock_notice(ids: Array) -> void:
	if ids.is_empty(): return
	for raw in ids:
		var id := str(raw)
		if not _pending_unlocks.has(id): _pending_unlocks.append(id)
	if not _unlock_notice_queued:
		_unlock_notice_queued = true
		call_deferred("_flush_unlock_notice")

func _flush_unlock_notice() -> void:
	_unlock_notice_queued = false
	if _pending_unlocks.is_empty(): return
	var ids: Array = _pending_unlocks.duplicate()
	_pending_unlocks.clear()
	if hud != null and not _title_active and not save_registry.is_restoring():
		hud.toast(_unlocked_text(ids), 3.4)

func _unlock_for_npc(npc_id: String) -> void:
	_queue_unlock_notice(journey.unlock_for_npc(npc_id))

func _unlock_for_letter(letter_id: String) -> void:
	_queue_unlock_notice(journey.unlock_for_letter(letter_id))

func _unlocked_text(ids: Array) -> String:
	var names: PackedStringArray = []
	for id in ids:
		var row: Dictionary = journey.FEATURES.get(str(id), {})
		names.append(str(row.get("label", id)))
	var message := "解锁：" + "、".join(names)
	if ids.has("craft") and not journey.is_unlocked("ranch"):
		message += "\n小满寄来一封信，夹在海岛笔记（N）的生活页。"
	return message

## SEA-QUEST-R10：解锁后附带的入门小任务——HUD 常驻卡片与笔记总目录卡片。
func _journey_active_task() -> Dictionary:
	var task: Dictionary = journey.active_task()
	if task.is_empty(): return {}
	task["pending"] = journey.pending_tasks().size()
	return task

func _journey_tasks_card() -> Dictionary:
	var rows: Array = journey.pending_tasks()
	if rows.is_empty(): return {}
	var current: Dictionary = rows[0]
	var body := "刚解锁的「%s」先试一次：%s" % [str(current.get("label", "")), str(current.get("guide", ""))]
	var facts: Array = ["小任务 · %s" % str(current.get("title", "")), "完成后自动收起，接着提示下一项。"]
	if rows.size() > 1:
		body += "\n\n之后还有：" + "、".join(PackedStringArray(rows.slice(1, rows.size()).map(func(r): return str(r.get("title", "")))))
		facts.append("待完成 %d 项" % rows.size())
	return preload("res://src/ui/notebook_data.gd").card("journey_tasks", "小任务", "hand",
		str(current.get("title", "入门小任务")), "主线随行解锁",
		body, facts, "", "")

func _complete_journey_task(feature: String) -> void:
	if not journey.complete_task(feature): return
	var row: Dictionary = journey.TASKS.get(feature, {})
	if hud != null and not _title_active and not save_registry.is_restoring():
		hud.toast("小任务完成 · %s" % str(row.get("title", feature)), 3.0)
	if hud != null and hud.has_method("refresh_corner_visibility"): hud.refresh_corner_visibility()

func _setup_journey_tasks() -> void:
	# 每个完成条件都只读所属所有者的公开事件；失败、未解锁或重复都不凑数。
	if Economy.fishing != null:
		Economy.fishing.resolved.connect(func(result: Dictionary) -> void:
			if not str(result.get("caught", "")).is_empty(): _complete_journey_task("fishing"))
	dive.exited.connect(func() -> void: _complete_journey_task("diving"))
	if building != null:
		building.completed.connect(func(_id: String) -> void: _complete_journey_task("craft"))
	if Economy.storage != null:
		Economy.storage.resources_changed.connect(func() -> void:
			if not Economy.warehouse.all().is_empty(): _complete_journey_task("storage"))
	if keepsakes != null:
		keepsakes.room_item_placed.connect(func(_item_id: String) -> void: _complete_journey_task("room_decorate"))
	if is_instance_valid(coffehouse_gameplay):
		coffehouse_gameplay.conversation_finished.connect(func() -> void: _complete_journey_task("coffeehouse"))
	if shop_service != null:
		shop_service.purchase_completed.connect(func(shop_id: String, _product_id: String, _amount: int, _cost: int) -> void:
			if shop_id == "shop_flower": _complete_journey_task("shop_flower")
			elif shop_id == "shop_general": _complete_journey_task("shop_general"))
	if Economy.salvage != null:
		Economy.salvage.salvage_ready.connect(func() -> void: _complete_journey_task("salvage"))
	if npc_careers != null:
		npc_careers.keepsake_sold.connect(func(_item_id: String) -> void: _complete_journey_task("archive"))
	if Economy.construction != null:
		Economy.construction.site_work_finished.connect(func(id: String, _level: int) -> void:
			if id == "home_cabin": _complete_journey_task("home_expand"))
	if Economy.ship != null:
		Economy.ship.upgraded.connect(func(_level: int) -> void: _complete_journey_task("ship_upgrade"))
	if Economy.fishery != null:
		Economy.fishery.changed.connect(func() -> void:
			if Economy.fishery.unlocked: _complete_journey_task("fishery"))
	journey.task_completed.connect(func(_feature: String) -> void:
		if hud != null and hud.has_method("refresh_corner_visibility"): hud.refresh_corner_visibility())

func _cancel_action() -> void:
	if hud != null: hud.world_actions.close(true)
	actor_controller.cancel()
	_cancel_pending_pick()
	_end_fishing()
	if dive.active: dive.cancel_navigation()
	hud.toast("已停止")

func _on_click_command(command: String) -> void:
	if _title_active or (sleep_cycle != null and sleep_cycle.busy): return
	if building_controller!=null and building_controller.active and command not in ["craft","save"]: building_controller.close()
	if not Scope.command_enabled(command): return
	var locked_feature := _command_feature(command)
	if locked_feature != "" and not _journey_allows(locked_feature): return
	if actor_controller.is_bar_seated() and command in ["craft", "building_workshop", "appearance"]:
		hud.toast(_stand_up_note())
		return
	if is_instance_valid(room_decoration) and room_decoration.is_open() and command not in ["room_exit", "save", "load_menu", "load", "reset"]:
		if command == "cancel": room_decoration.close()
		return
	if command != "cancel" and (salvage_panel.is_open() or order_panel.is_open()):
		hud.toast("请先关闭当前操作面板")
		return
	match command:
		"building_workshop":
			if workshop_host != null:
				var opened: Dictionary = workshop_host.open()
				if not opened.get("ok", false): hud.toast(str(opened.get("reason", "当前状态不允许打开楼房工坊")))
		"craft":
			cam_panel.set_open(false);grade.set_open(false);building_controller.open()
		"follow":
			cam.resume_follow()
			hud.toast("镜头跟随角色")
		"close":
			if hud.is_panel_open(): hud.toggle_panel()
		"shop":
			hud.close_card()
			var result: Dictionary = _open_journey_shop("shop_general")
			if not result.get("ok", false): hud.toast(str(result.get("reason", "")))
		"bag", "notes", "plant", "build", "storage", "shipping":
			interactor.auto_hold = false
			cam_panel.set_open(false)
			grade.set_open(false)
			hud.open_tab(command)
		"cancel":
			if salvage_panel.is_open(): salvage_panel.cancel()
			elif order_panel.is_open(): order_panel.set_open(false)
			else: _cancel_action()
		"room_decorate":
			if is_instance_valid(room_decoration) and not input_blocked(): room_decoration.open()
		"room_exit":
			if room_service.inside:
				if is_instance_valid(room_decoration): room_decoration.close()
				actor_controller.cancel()
				interactor.require_release()
				hover.hide_near_focus()
				room_controller.exit()
		"save": save_game()
		"load_menu": hud.menu.show_menu("load")
		"load":
			_cancel_action()
			load_game()
		"reset":
			# 确认页由暂停菜单负责；走到这里已经是「确认过」的那一次点击。
			_cancel_action()
			var result := reset_save()
			if result.get("ok",false):
				_begin_title()
				start_screen.root_control.hide()
				_enter_game()
		"appearance":
			_begin_avatar_edit()
		"camera":
			if hud.is_panel_open(): hud.toggle_panel()
			grade.set_open(false)
			cam_panel.set_open(not cam_panel.is_open())
		"grade":
			if hud.is_panel_open(): hud.toggle_panel()
			cam_panel.set_open(false)
			grade.set_open(not grade.visible)
		"rise": dive.swim_to(dive.diver_pos + Vector3.UP*3.0)
		"descend": dive.swim_to(dive.diver_pos + Vector3.DOWN*3.0)
		"lamp": dive.toggle_lamp()


## 按下必须发生在世界里；拖出去再拖回来也仍是拖动。
func _input(event: InputEvent) -> void:
	if is_instance_valid(interactor): interactor.observe_interact_release(event)
	if event is InputEventKey and not event.pressed and ship_cabin.is_open():
		ship_cabin.handle_input(event)
	if event is InputEventKey and (not event.pressed or event.echo) and ranch.story.handle_key(event):
		get_viewport().set_input_as_handled()
		return
	# IslandMenu routes fresh modal presses; this path also sees releases and echoes.
	if event is InputEventKey and is_instance_valid(coffehouse_gameplay):
		if coffehouse_gameplay.is_talking() and _surface_movement_held(): _boat_wait_for_neutral = true
		if coffehouse_gameplay.handle_dialogue_key(event):
			get_viewport().set_input_as_handled()
			return
	if is_instance_valid(room_decoration): room_decoration.track_pointer(event)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_world_press = false
		_dragged = false
	elif event is InputEventMouseMotion and _world_press:
		_dragged = _dragged or _press_pos.distance_to(event.position) >= 11.0

func _unhandled_input(event: InputEvent) -> void:
	if receiver.visible: return
	if _title_active: return
	# 启动早期（场景/水面还在初始化）输入可能比 HUD 先到：这时没有任何可交互界面，
	# 直接放行，别把点击/按键丢给一个还不存在的节点。
	if hud == null or not is_instance_valid(hud):
		return
	if hud.narrative_active():
		_world_press=false
		return
	if is_instance_valid(room_decoration) and room_decoration.is_open():
		if room_decoration.handle_world_input(event): get_viewport().set_input_as_handled()
		return
	if workshop_host != null and workshop_host.is_open():
		_world_press = false
		return
	# 潜水时输入归海底世界（游动 / 环视 / 宝箱），海面这边一律不响应。
	if dive != null and dive.active:
		return
	# 打捞面板打开时，E / 空格 / ESC 都归它。
	if salvage_panel != null and salvage_panel.is_open():
		return
	# 订单面板同理：它自己按 ESC 关，别的键点击都不该穿透到世界里。
	if order_panel != null and order_panel.is_open():
		return
	if building_controller!=null and building_controller.handle_input(event):
		get_viewport().set_input_as_handled();return
	# Tab / B 打开背包（建造也在这个面板里，切换页签即可）。
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).physical_keycode
		# F5 存档 / F9 读档：不占面板，随手就能按（面板开着也照样能用）。
		if key == KEY_F5:
			save_game()
			get_viewport().set_input_as_handled()
			return
		if key == KEY_F9:
			load_game()
			get_viewport().set_input_as_handled()
			return
		if key == KEY_TAB or key == KEY_B:
			hud.toggle_panel()
			get_viewport().set_input_as_handled()
			return
		# ESC 先关面板，再取消当前交互。
		if key == KEY_ESCAPE:
			if hud.is_panel_open(): hud.toggle_panel()
			else: _cancel_action()
			get_viewport().set_input_as_handled()
			return
	if hud.is_panel_open():
		return
	if cam_panel != null and cam_panel.is_open():
		return
	if grade != null and grade.visible:
		return
	# 世界操作气泡打开时，键位全部归它（SEA-INTERACT-R17）。
	#
	# 菜箱、出货箱、渔场这类目标按 E 只弹出气泡菜单；菜单本身原来只能用鼠标点，
	# 于是「键盘玩家站在菜箱前，除了走开什么也做不了」。
	# 现在：数字 1…9 直接选对应项，E 选第一个可用项，ESC 关掉。
	# 这里必须**先于**上下船/打捞分支返回，否则按 E 会同时触发「气泡确认」和「上岸」。
	if hud.world_actions != null and hud.world_actions.is_open():
		if hud.world_actions.handle_key(event):
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			var bubble_key := (event as InputEventKey).physical_keycode
			if bubble_key == KEY_ESCAPE:
				hud.world_actions.close()
				get_viewport().set_input_as_handled()
				return
			if bubble_key == KEY_E:
				if not hud.world_actions.press_default():
					hud.toast("这一格现在做不了什么")
				get_viewport().set_input_as_handled()
				return
			var slot: int = int(hud.world_actions.index_for_key(bubble_key))
			if slot >= 0:
				hud.world_actions.activate(slot)
				get_viewport().set_input_as_handled()
				return
		return
	if event is InputEventKey and event.pressed and not event.echo and not input_blocked():
		var world_key: int = event.physical_keycode if event.physical_keycode else event.keycode
		if world_key == KEY_Y and _hail_shipyard():
			get_viewport().set_input_as_handled()
			return
		if world_key in [KEY_M, KEY_O, KEY_R, KEY_U, KEY_G] and _vessel_key(world_key):
			get_viewport().set_input_as_handled()
			return
		if world_key == KEY_L:
			_open_receiver()
			get_viewport().set_input_as_handled()
			return
		if world_key in [KEY_H, KEY_J] and _hail_neighbor(Ticket.GARDENER if world_key == KEY_H else Ticket.CAPTAIN):
			get_viewport().set_input_as_handled()
			return
		if world_key in [KEY_T, KEY_V] and keepsakes != null and _keepsake_controls_available():
			keepsakes.request_release(world_key == KEY_V)
			get_viewport().set_input_as_handled()
			return
		if world_key == KEY_ALT:
			_world_press = false
			if quick_tools != null: quick_tools.toggle()
			get_viewport().set_input_as_handled()
			return
		if world_key in [KEY_I, KEY_X] and room_service.inside:
			_on_click_command("room_decorate" if world_key == KEY_I else "room_exit")
			get_viewport().set_input_as_handled()
			return
		if world_key == KEY_K:
			if not actor_controller.is_bar_seated():
				if _journey_allows("craft"): building_controller.open_keyboard()
			get_viewport().set_input_as_handled()
			return
		if world_key == KEY_Q and actor_controller.mode() == 0:
			if actor_controller.is_bar_seated():
				if not _on_home_stool(): coffehouse_gameplay.cycle_seated_action()
			elif interactor.cycle_target(-1 if event.shift_pressed else 1):
				if prompt != null: prompt._finish_left = 0.0
			else: hud.toast("附近没有可操作物件")
			get_viewport().set_input_as_handled()
			return
		if world_key == KEY_F:
			var subject := _surface_camera_subject()
			cam.restore_follow(subject)
			hud.toast("镜头已回到小船" if subject == boat else "镜头已回到角色")
			get_viewport().set_input_as_handled()
			return
	# E：与可点击的近距提示共用仲裁；普通采集仍由 Interactor 处理。
	if event is InputEventKey and event.is_action_pressed("interact"):
		if _walking and _can_finish_stop_press() and interactor.remember_stop_press():
			get_viewport().set_input_as_handled()
			return
		var action := _near_action()
		if str(action.get("kind", "")).begins_with("coffee_"):
			if not interactor.waiting_for_release():
				_activate_coffee_action(action)
				if is_instance_valid(coffehouse_gameplay) and coffehouse_gameplay.is_talking(): coffehouse_gameplay.remember_opening_key(event)
			get_viewport().set_input_as_handled()
			return
		if _press_boat_key(action):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_press_pos = mb.position
			_world_press = true
		elif _world_press and not _dragged and _press_pos.distance_to(mb.position) < 11.0:
			_world_press = false
			if dive.active or (actor_controller.is_bar_seated() and input_blocked()):
				return
			# 点击角色身边的交互图标。
			if hover != null:
				# 在释放点重新命中，避免读取拖动前的旧目标。
				if _activate_hover(hover._pick(mb.position)):
					return
				# 走不到的可交互物：不弹菜单，只说明为什么过不去。
				# 这不是「多此一举的提示」—— 少了它，玩家点了远处箱子什么都没发生。
				var barred: Dictionary = hover._pick(mb.position, true)
				if str(barred.get("type", "")) == "spot":
					var why := str(barred.get("barred", ""))
					if why != "":
						hud.toast(why)
						return
			# 在屋里：只认房间里的东西（家具/床/门）。海上的漂流物、登陆点、
			# 船、水面航行全部不参与 —— 屋里没有一片海，点了也不该有反应。
			if room_service.inside: return
			var prop: Dictionary = props.pick(mb.position, cam)
			if not prop.is_empty():
				_handle_prop_click(prop)
				return
			var hit: Dictionary = markers.pick(mb.position)
			if not hit.is_empty():
				_select_landing(hit)
				return
			# 点船体也上船：图标只覆盖一小圈，船比它大得多，
			# 点船头船尾都该算「要上这条船」。放在图标之后，
			# 让精确点图标的行为保持优先。
			if _click_boat(mb.position):
				return
## Choose the same physical berth for click and keyboard handoffs.
func _select_landing(hit: Dictionary) -> void:
	var afloat := actor_controller.mode() in [GameState.Mode.ON_BOAT, GameState.Mode.SAILING]
	var candidate := _formal_berth_candidate(afloat, 3.0)
	if candidate.get("zone") == hit.get("zone") and candidate.get("landing") == hit.get("landing"):
		if _toggle_boat_by_key(): return
	var result := _formal_berth_result(afloat)
	hud.toast(str(result.get("reason", "请靠近这个泊位")))

## ---- 上下船热区（SEA-INTERACT-R13 / R25，2026-11-07）------------------------
##
## 与点击登陆标记是同一对动作，只是入口从「点图标」换成「走进热区按 E / 点图标」：
##   · 岸上·船边：船停在本泊位，人走进船旁 → 上船；
##   · 水面·泊位：船开进泊位附近的水面 → 靠岸并上岸；
##   · 船上·船壳进入泊位：满足方向、净空和落脚安全 → 上岸。
##
## 朝向**不再是**上船的硬门槛。旧规则要求正对船 0.60，背对船哪怕只差一米也上不去，
## 玩家读成「船就在旁边却点不动」。现在它只用于**仲裁**：岸上同时够得着种植格
## 和上船口时，面朝谁就选谁（SEA-INTERACT-R24）。单人单目标时直接可选。
func _boat_key_action() -> String:
	var mode := actor_controller.mode()
	if mode not in [GameState.Mode.ASHORE, GameState.Mode.ON_BOAT, GameState.Mode.SAILING]: return ""
	var afloat := mode in [GameState.Mode.ON_BOAT, GameState.Mode.SAILING]
	if not _formal_berth_result(afloat).has("point"): return ""
	if afloat: return "leave"
	if interactor != null and interactor.active and is_instance_valid(interactor.target):
		var spot: Node3D = interactor.target
		if interactor.keyboard_target == spot: return ""
		var spot_pos: Vector3 = spot.focus_position() if spot.has_method("focus_position") else spot.global_position
		if _actor_facing_alignment(boat.global_position) < _actor_facing_alignment(spot_pos) + FACING_TIE: return ""
	return "board"

var _berth_transfer = preload("res://src/navigation/berth_transfer.gd").new()

func _formal_berth_candidate(afloat: bool, radius: float, for_transfer := true) -> Dictionary:
	if boat == null: return {}
	var best := {}
	var best_distance := INF
	var best_overlaps := false
	for key in _zone_nodes:
		var zone_id := str(key)
		if not afloat and zone_id != GameState.current_zone: continue
		if not Scope.zone_enabled(zone_id) or not Zones.is_unlocked(zone_id): continue
		var zone: Node = _zone_nodes[key]
		var points: Array = zone.landing_points() if zone.has_method("landing_points") else []
		if zone_id == "zone5" and building_access != null:
			for id in building_access.berth_ids():
				var candidate: Node3D = building_access.landing_node(id)
				if is_instance_valid(candidate) and not points.has(candidate): points.append(candidate)
		for point: Node3D in points:
			if not is_instance_valid(point): continue
			var park := point.get_node_or_null("BoatPark") as Marker3D
			if park == null: continue
			var dist: float = _berth_transfer.planar(park.global_position - boat.global_position)
			var overlaps: bool = afloat and for_transfer and _berth_transfer.hull_at_berth(boat, point)
			# A long hull may reach the dock while its origin is outside the
			# search radius, or nearer to a different marker.
			if not overlaps and (dist > radius or best_overlaps): continue
			if overlaps == best_overlaps and dist >= best_distance: continue
			best_distance = dist
			best_overlaps = overlaps
			best = {"zone": zone_id,"landing":str(point.landing_id),"node":point,"park":park.global_position}
	return best

func _formal_berth_position(_location: Vector3) -> Vector3:
	return _formal_berth_candidate(true, 4.5, false).get("park", Vector3.INF)

func _formal_berth_result(afloat: bool) -> Dictionary:
	if boat == null or player == null or actor_controller.is_bar_seated() or _boat_key_left > 0.0 or input_blocked() or (dive != null and dive.active):
		return {}
	if building_controller != null and building_controller.active: return {}
	if _pick_phase != PICK_PHASE_IDLE or not _surface_has_focus: return {}
	var candidate := _formal_berth_candidate(afloat, 3.0)
	if candidate.is_empty(): return {}
	# Entering the authored hull trigger is enough to expose E. The accepted
	# handoff stops propulsion and snaps the hull to BoatPark exactly once.
	var neutral := afloat or (not _boat_wait_for_neutral and not _surface_movement_held())
	var result: Dictionary = _berth_transfer.inspect(boat, player, candidate.node, afloat, neutral)
	if afloat and result.has("dock_position") and Economy.ship.active_id in ["storm","cargo"]:
		var pose := Transform3D(Basis(Vector3.UP, result.dock_yaw), result.dock_position)
		var park: Vector3 = _fit.mooring(pose,Economy.ship.active_id)
		if park.is_finite(): result.dock_position = park
		else: result = {"reason":"大船没有足够的停靠空间。"}
	result.merge(candidate)
	return result

func _actor_facing_alignment(point: Vector3) -> float:
	var body: Node3D = actor_controller.actor
	if not is_instance_valid(body): return -1.0
	var to := Vector3(point.x - body.global_position.x, 0.0, point.z - body.global_position.z)
	if to.length() < 0.00001: return 1.0
	var forward := body.global_transform.basis.z
	forward.y = 0.0
	return forward.normalized().dot(to.normalized())


func _toggle_boat_by_key() -> bool:
	var action := _boat_key_action()
	if action == "": return false
	return actor_controller.transfer_berth(action == "leave")

func _on_berth_completed(afloat: bool, result: Dictionary) -> void:
	if not afloat: first_days.mark("board")
	_note_refresh = 0.0
	if not _first_note.showing_gift(): _first_note.reset()
	if afloat:
		GameState.landing_id = result.landing
		GameState.enter_zone(result.zone)
		markers.set_highlight(result.zone)
	player.reset_physics_interpolation()
	_boat_wait_for_neutral = true
	cam.follow_subject = _surface_camera_subject()
	cam.rotating = false
	cam.resume_follow()
	_boat_key_left = BOAT_KEY_COOLDOWN
	if interactor != null:
		interactor.require_release()

## 船靠近漂流物或鱼群后，键盘和点击共用拾取命令。
const SEA_PICK_FAR := 12.0

func _sea_pick_candidate() -> Dictionary:
	if props == null or boat == null:
		return {}
	if dive != null and dive.active:
		return {}
	var mode := actor_controller.mode()
	if mode != 1 and mode != 2:
		return {}
	# 正在赶路、正在捞或正在钓鱼：等这一轮结束，别用 E 打断自己。
	if boat.starts_sailing() or _pick_phase != PICK_PHASE_IDLE or _fishing_engaged:
		return {}
	var best := {}
	var best_d := SEA_PICK_FAR
	for c in props.crates:
		var root: Node3D = c.get("root")
		if not is_instance_valid(root):
			continue
		var d := Vector2(root.position.x - boat.position.x, root.position.z - boat.position.z).length()
		if d < best_d:
			best_d = d
			best = {"type": "crate", "item": c, "dist": d,
				"near": d <= props.crate_reach(c) + Economy.ship.extra_reach()}
	for s in props.schools:
		var root2: Node3D = s.get("root")
		if not is_instance_valid(root2):
			continue
		var d2 := Vector2(root2.position.x - boat.position.x, root2.position.z - boat.position.z).length()
		if d2 < best_d:
			best_d = d2
			best = {"type": "fish", "item": s, "dist": d2,
				"near": d2 <= props.FISH_PICKUP_RADIUS}
	return best


## E 的总入口：读近距仲裁的同一份结果。
##
## 提示、图标和按键分派共用 `_near_action()` 的结果。
func _press_boat_key(action: Dictionary) -> bool:
	if input_blocked(): return false
	# 钓鱼进行中，E 归钓鱼（提竿 / 收竿），不再去仲裁上下船或打捞。
	if _fishing_engaged:
		return _fishing_press()
	match str(action.get("kind", "")):
		"boat_board", "boat_leave": return _toggle_boat_by_key()
		"pick": return _press_sea_pick(action.get("pick", {}))
	return false

func _press_sea_pick(c: Dictionary) -> bool:
	var kind := str(c.get("type", ""))
	if kind == "fish":
		# 鱼群不再是「停船 1.6 秒捞一条」——改为进入真正的钓鱼（SEA-FISHING）。
		# 浮木打捞（crate）保持原样。
		var reason := _start_fishing(c.get("item", {}))
		if reason != "":
			hud.toast(reason)
		return true
	_handle_prop_click({"type": kind, "item": c.get("item")})
	return true


## 提示条上的「现在按 E 会做什么」。
##
## 读 `_near_action()` 的同一份仲裁：提示、图标、按键分派三处共用一个结果，
## 不会再出现「写着上岸、按下去在打捞」。
##
func _boat_shortcut_text(arbitrated: Variant = null) -> String:
	if hud == null or input_blocked(): return ""
	var action: Dictionary = _near_action() if arbitrated == null else arbitrated
	match str(action.get("kind", "")):
		"boat_board": return "上船"
		"boat_leave": return "上岸"
		"pick": return "钓鱼" if str(action.get("pick", {}).get("type", "")) == "fish" else "打捞"
		"coffee_sit":
			if interactor.active and not _walking and coffehouse_gameplay.approach_seat(interactor, action.node) != null:
				return "坐下 · Q 切换座位"
			return "坐下 · 吧台座位"
		"coffee_talk": return "与%s交谈 · Q 切换起身" % action.get("name", "咖啡师")
		"coffee_stand":
			if action.get("home",false): return "起身"
			return "起身 · 咖啡屋已打烊" if action.get("closed", false) else "起身 · Q 切换交谈"
		"spot": return ""
	return ""

func _handle_prop_click(prop: Dictionary) -> void:
	if str(prop.get("type", "")) == "fish":
		# 点击鱼群 = 进入钓鱼（SEA-FISHING）。点击浮木仍然是打捞。
		var reason := _start_fishing(prop.get("item", {}))
		if reason != "":
			hud.toast(reason)
		return
	if actor_controller.mode() != GameState.Mode.ON_BOAT or not boat.is_still() or _pick_phase != PICK_PHASE_IDLE or _fishing_engaged: return
	_pending_pick = prop
	if not _pick_in_reach():
		_pending_pick = {}
		hud.toast("请先手动划近")
		return
	_begin_pick_gather()

## 船停稳且目标够得着：进入「打捞」阶段。
##
## 这里才是「开始拾取」的时刻 —— 进度条从这一帧起出现在角色头顶，
## 从 0 走到 1，走满才结算。鱼群不再走这条链（2026-12-10 起鱼群是**钓点**，
## 靠近即进 `_start_fishing()`，不再有「停船 1.6 秒捞一条」）。
func _begin_pick_gather() -> void:
	_pick_phase = PICK_PHASE_GATHERING
	_pick_span = PICK_GATHER_CRATE
	_pick_left = _pick_span
	if pickup_progress != null:
		pickup_progress.begin()
		pickup_progress.set_ratio(0.0)
		pickup_progress.refresh()


## 打捞走完：真正结算（记账、移除目标、补货计时都在 props 里）。
##
## 只有结算成功才让条停在满格；背包满等失败情况直接收条，
## 不然玩家会看到一条满格的条却什么都没进包。
func _finish_pick() -> void:
	var pick: Dictionary = _pending_pick
	_pending_pick = {}
	_pick_phase = PICK_PHASE_IDLE
	_pick_left = 0.0
	var got := false
	if props != null:
		# 打捞也是一份体力活：结算前先问一句，够体力才收，收完再扣。
		# 扣在「成功那一条路」上，捞空了不会白掉体力。
		var tired: String = Economy.energy.reason("pickup")
		if tired != "":
			hud.toast(tired, 3.0)
			if pickup_progress != null: pickup_progress.clear()
			return
		got = not props.collect_crate(pick.item).is_empty()
		if got: Economy.energy.spend("pickup")
	if pickup_progress != null:
		if got:
			pickup_progress.complete()
		else:
			pickup_progress.clear()


## 船停稳之后，目标是否真的在打捞范围内。
##
## 必须查这一下：船半路被岸线挡住也会「停」，那时候离目标还有几十米，
## 不校验就会在原地对着空气捞 1.2 秒，然后什么都没收到。
## 浮木按该束尺寸取范围。
func _pick_in_reach() -> bool:
	if props == null: return false
	var item: Dictionary = _pending_pick.get("item", {})
	if not props.crates.has(item): return false
	var root = item.get("root")
	if not (root is Node3D) or not is_instance_valid(root): return false
	var d: float = Vector2(root.position.x - boat.position.x,
		root.position.z - boat.position.z).length()
	return d <= props.crate_reach(item) + Economy.ship.extra_reach()


## 取消一次待拾取：清掉待办、退回空闲并收起进度条。
##
## 进度条必须跟着一起收：目标没了还挂着一条永远不走的条，比不画更误导。
func _cancel_pending_pick() -> void:
	_pending_pick = {}
	_pick_phase = PICK_PHASE_IDLE
	_pick_left = 0.0
	if pickup_progress != null:
		pickup_progress.clear()


## 停船且目标仍在范围内时推进打捞进度。
func _update_pickup_progress(delta: float) -> void:
	if pickup_progress == null: return
	pickup_progress.tick(delta)
	if _pick_phase != PICK_PHASE_GATHERING: return
	if boat.starts_sailing() or not _pick_in_reach():
		_cancel_pending_pick()
		return
	# 潜水时暂停打捞（人不该一边下潜一边捞木头），进度也冻住。
	if dive.active: return
	_pick_left = maxf(_pick_left - delta, 0.0)
	pickup_progress.set_ratio(1.0 - _pick_left / maxf(_pick_span, 0.001))
	pickup_progress.refresh()
	if _pick_left <= 0.0:
		_finish_pick()


## 没有点击、船自己停在浮木旁边：同样走「停下 → 打捞」。
##
## 原先这里是 try_pickup 一停就瞬收。两条路径必须同一套语义：
## 只有停下来才捞得到东西，否则「点过去」要打捞、「自己划过去」瞬收，
## 玩家会觉得规则自相矛盾。
func _start_idle_pick() -> void:
	if _pick_phase != PICK_PHASE_IDLE: return
	if props == null or actor_controller.mode() != GameState.Mode.ON_BOAT or boat.starts_sailing() or dive.active: return
	var near: Dictionary = props.nearest_crate(boat.position, props.PICKUP_RADIUS + Economy.ship.extra_reach())
	if near.is_empty(): return
	_pending_pick = {"type": "crate", "item": near}
	_begin_pick_gather()


func _on_crate_collected(_kind: String, label: String, reward: Dictionary) -> void:
	if pickup_progress != null: pickup_progress.receive(reward)
	var parts: Array = []
	for k in reward.keys():
		parts.append("%s +%d" % [Economy.COLLECTIONS.get(k, {}).get("label", k), int(reward[k])])
	hud.toast("%s · %s" % [label, "  ".join(parts)])


## ---- 钓鱼（SEA-FISHING）----------------------------------------------------
##
## 轻度玩法：停船 → 抛竿 → 等咬钩（随机）→ 按键提竿 → 钓到鱼。不做张力小游戏。
##
## 分层：
##   · 规则（阶段、咬钩窗口、原子入账、体力）在 Economy.fishing（fishing_service.gd）；
##   · 表现（手臂 IK、竿、线、浮漂、渔获）在 fishing_action.gd + fishing_rig.gd；
##   · 主场景只接线：什么时候能抛、按键怎么分派、提示说什么、结算后怎么收尾。

## 动作层只读这一份，不 import 玩法模块（架构门禁不允许 src/fishing 反向依赖 Economy）。
func _fishing_state() -> Dictionary:
	var fishing = Economy.fishing
	return {
		"phase": str(fishing.phase),
		"progress": float(fishing.progress()),
		"bob_depth": float(fishing.bob_depth()),
		"hooked": str(fishing.hooked()),
		"caught": str(fishing.result().get("caught", "")),
		# 体长与克数：鱼影大小与举鱼时的渔获模型都按它缩放（咬钩后才有值）。
		"length_cm": float(fishing.hooked_spec().get("length_cm", 0.0)),
		"weight_g": float(fishing.hooked_spec().get("weight_g", 0.0)),
		# 鱼情五段（潜伏 / 游过 / 探饵 / 咬饵 / 挣扎）与挣扎强度：鱼影、钓线甩动、甩尾都读它们。
		"mood": str(fishing.mood()),
		"thrash": float(fishing.thrash()),
		# 鱼情档案（力气 / 各项反馈强度）与还剩几次探饵：表现层按它们做差异化反馈
		# —— 小鱼轻点、大鱼把漂拽下去；每次探饵都发一下水花。键都不进存档。
		"temper": fishing.temper(),
		"nibbles_left": int(fishing.nibbles_left()),
	}


## 现在能不能抛竿。空串 = 能，否则是给玩家看的原因。
##
## 落水点必须是开阔水面：按「身前 3.4 m / 左侧 1.6 m」算出落点（人在船上面朝船尾），
## 落在陆地或平台上就换个方向再试，四个方向都不行才拒绝 —— 否则玩家会在船尾对着
## 木栈桥抛竿，浮漂穿进木板里。
##
## 2026-12-10 用户要求「钓鱼只能在原来的采集鱼的地方进行钓鱼」「进入这个区域才能钓鱼」：
## 船心离最近的钓点区域超过 `props.FISH_PICKUP_RADIUS`（9 m）就直接拒绝 ——
## 原来是「哪儿都能钓，只是没有鱼群可钓走」。
func _fishing_block_reason() -> String:
	if fishing_rig == null or fishing_action == null:
		return "渔具还没准备好"
	if dive != null and dive.active:
		return "潜水时不能钓鱼"
	if actor_controller.mode() != GameState.Mode.ON_BOAT:
		return "上船之后才能钓鱼"
	if boat == null or boat.starts_sailing() or not boat.is_still():
		return "先停稳小船再抛竿"
	if _pick_phase != PICK_PHASE_IDLE:
		return "手上正忙着打捞"
	if _fishing_school_in_reach().is_empty():
		return "附近没有鱼影，划到水下的黑影旁边再抛竿"
	return str(Economy.fishing.cast_reason())


## 船心够得着的那个钓点区域（空 = 附近没有）。
##
## 传了 `school` 且它就在范围内就用它（点击 / E 键近距已经指明是哪一片）；
## 传空或它够不着（Alt 环随便开的、点了远处那一片）就退回「范围内最近的一片」。
## 只认范围内最近的一片：玩家永远钓的是自己船边那群黑影，不会隔着水钓到 20 米外。
func _fishing_school_in_reach(school: Dictionary = {}) -> Dictionary:
	if props == null or not is_instance_valid(boat):
		return {}
	var reach: float = props.FISH_PICKUP_RADIUS
	if not school.is_empty() and props.schools.has(school):
		var root = school.get("root")
		if root is Node3D and is_instance_valid(root):
			var d := Vector2((root as Node3D).position.x - boat.global_position.x,
				(root as Node3D).position.z - boat.global_position.z).length()
			if d <= reach:
				return school
	return props.nearest_school(boat.global_position, reach)


## 落水点：与 fishing_action._cast_anchor 同一套算式，但这里先探测四个方向找开阔水面。
##
## 返回 Vector3.INF 表示四个方向都落在陆地/平台上。
func _fishing_anchor() -> Vector3:
	if not is_instance_valid(player):
		return Vector3.INF
	var origin: Vector3 = player.global_position
	var basis: Basis = player.global_basis
	for side in [FISHING_ANCHOR_SIDE, -FISHING_ANCHOR_SIDE, FISHING_ANCHOR_SIDE * 2.2, -FISHING_ANCHOR_SIDE * 2.2]:
		var p := origin + basis.z * FISHING_ANCHOR_REACH + basis.x * float(side)
		if navigation.is_open_water(p.x, p.z):
			return Vector3(p.x, fishing_rig.surface_height(p.x, p.z), p.z)
	return Vector3.INF


## 开始钓鱼（抛竿）。三个入口（Alt 环 / E 键近距 / 点击鱼群）都走这里。
##
## `school` 是这一竿锁定的钓点区域。2026-12-10 起**不能为空**：不在区域里就不抛竿。
## 区域在生成时已经经 `props.catch_for` 预锁了「这一竿能钓到的那一条」，
## 这里原样交给规则层 —— 玩家看到的那片黑影多大，钓上来的就是多大那条。
## 成功返回空串，失败返回原因。
func _start_fishing(school: Dictionary = {}) -> String:
	if not journey.is_unlocked("fishing"): return journey.lock_reason("fishing")
	var reason := _fishing_block_reason()
	if reason != "":
		return reason
	var target := _fishing_school_in_reach(school)
	if target.is_empty():
		return "附近没有鱼影，划到水下的黑影旁边再抛竿"
	var anchor := _fishing_anchor()
	if anchor == Vector3.INF:
		return "这里离岸太近，划到开阔水面再抛竿"
	# 出没条件按这一竿的落水点与此刻的时钟定：栖息地看落水点离岸多远，
	# 季节与时段取世界时钟。区域没有预锁渔获（旧档）时规则层按它现 roll。
	Economy.fishing.spot_context = _fishing_spot_context(anchor)
	Economy.fishing.lock_catch(str(target.get("species", "")), float(target.get("length_cm", 0.0)))
	var blocked: String = Economy.fishing.cast()
	if blocked != "":
		return blocked
	_fishing_school = target
	_fishing_engaged = true
	_fishing_choice_open = false
	fishing_action.resume()
	# 一次性动作时钟：只要 token 非 0 动作就在播；结束由 `_end_fishing` 主动取消。
	player.play_action("fishing")
	return ""


## 这一竿的出没条件：栖息地（落水点离岸距离）+ 季节 + 时段。
##
## 落水点已经在 `_fishing_anchor()` 里确认是开阔水面，所以「往外探到第一处不是水」
## 得到的是船对面那一侧的岸 —— 贴着栈桥停船时栈桥就在船另一侧，判定才对得上。
func _fishing_spot_context(anchor: Vector3) -> Dictionary:
	var away := Vector2(anchor.x - boat.global_position.x, anchor.z - boat.global_position.z)
	var clock: Dictionary = world_clock.query()
	return {
		"habitat": FishCatalog.habitat_at(anchor.x, anchor.z, away, navigation.is_open_water),
		"season": clock.season,
		"hour": float(clock.get("hour", 12.0)),
	}


## 收竿：取消动作、收起竿与线、回到空闲。
##
## 幂等：ESC 取消、读档、睡觉、潜水四条路径都会走到这里。
func _end_fishing() -> void:
	if fishing_action != null:
		fishing_action.retire()
	if is_instance_valid(player) and player.action_playback().get("id", "") == "fishing":
		player.cancel_action("fishing")
	_fishing_engaged = false
	_fishing_choice_open = false
	if hud != null and hud.world_actions != null and hud.world_actions.is_open():
		hud.world_actions.close(true)
	if Economy.fishing.is_active():
		# 还在进行中：cancel 会结算（hold 阶段按放生算），`_on_fishing_resolved`
		# 收到结果后自己清 `_fishing_school` 并收尾 —— 所以这里不能先清，
		# 否则放生那一竿找不到是哪一片区域被钓过了。
		Economy.fishing.cancel()
	else:
		_fishing_school = {}
		if Economy.fishing.phase == "done":
			Economy.fishing.reset()


## 钓鱼中按 E / 空格：咬饵期 = 提竿；探饵期 = 把鱼吓跑；游过期 = 没反应。
##
## 举鱼待选（hold）时 E 归气泡（气泡自己接管键位），这里直接返回 false ——
## 选「收回包裹」还是「放生」必须由玩家看着鱼做决定，不能由一次顺手按 E 决定。
func _fishing_press() -> bool:
	if not _fishing_engaged:
		return false
	var phase := str(Economy.fishing.phase)
	if phase == "hold":
		return false
	if phase == "done" or phase == "idle":
		# 结算之后还留着（表现层还没收完）：再按一次就收竿。
		_end_fishing()
		return true
	Economy.fishing.strike()
	return true


## 一竿结束（无论成败）。结算已由 FishingService 原子完成，这里只做收尾与反馈。
func _on_fishing_resolved(result: Dictionary) -> void:
	var species := str(result.get("species", ""))
	var caught := str(result.get("caught", ""))
	var reason := str(result.get("reason", ""))
	# 每个钓点区域只能钓到一只鱼（用户 2026-12-10 要求）：这条鱼真的被带出水面之后，
	# 这一片黑影就整群消失 —— 放生也算「钓过了」，鱼已经离水，不能再钓第二次。
	# 跑鱼 / 探饵时吓跑 / 抛空 / 背包满 / 体力见底都还没有把鱼带出水面，鱼群必须留在水里。
	if species != "" and not _fishing_school.is_empty() and props != null:
		props.deplete_school(_fishing_school)
	_fishing_school = {}
	var detail := ""
	if species != "":
		var rarity := FishCatalog.rarity_label(species)
		if rarity != "":
			detail += " · " + rarity
		var size := FishCatalog.weight_text(float(result.get("weight_g", 0.0)))
		if size != "—":
			detail += "  " + size
	match reason:
		"caught":
			if pickup_progress != null:
				pickup_progress.receive({caught: 1})
			hud.toast("钓到 %s%s！" % [ItemDB.label(caught), detail], 3.0)
		"released":
			# 放生不进背包、不扣体力，但图鉴照记（用户拍板）—— 说一句让玩家知道没白钓。
			hud.toast("放生了 %s%s · 图鉴已记" % [ItemDB.label(species), detail], 3.0)
		"full", "tired":
			hud.toast(str(result.get("message", "这一竿没能带上来")), 3.0)
	# 2026-12-09 用户要求「不需要提示，直接使用水花的提示」：跑鱼 / 收竿太早这类
	# **教学性**文案全部去掉，咬钩与出水的水花、浮漂下沉本身就是反馈。
	# 只有玩家真的被规则挡住（背包满 / 体力不够）才说一句 —— 那是拒绝原因，不是提示。
	_end_fishing()
	# 鱼逃走的水花必须在收竿**之后**发：`_end_fishing()` → `retire()` → `clear_effects()`
	# 会把还在播的水花清掉，先发后收等于白发。水花节点挂在主场景下（不是 rig 下），
	# 所以竿与线收起来之后它还在水面播完 —— 玩家看到的是「漂没了，水面留一圈动静」。
	# 只有「鱼自己跑了」与「探饵时把鱼吓跑」两种才发；玩家自己收竿（cancelled）没有。
	if reason in ["escaped", "early"] and fishing_rig != null:
		fishing_rig.escape_splash()


## 每帧推进钓鱼：规则 tick、举鱼待选气泡、强制收竿条件。
##
## 强制收竿的四种情况：
##   · 船开始移动（玩家按了方向键 —— 抛竿时已经要求停稳，开船就是「不钓了」）；
##   · 人不在船上了（上岸 / 进屋）；
##   · 潜水；
##   · 输入被别的面板占了（菜单、订单、对话）。
##
## 举鱼待选气泡自己开着时**不算**「输入被占」：`hud.is_modal()` 会因为
## `world_actions.is_open()` 变真，这里必须用 `_gameplay_input_blocked(true)` 忽略它，
## 否则气泡一弹出来就把自己判成「别的面板占了输入」而强制收竿。
func _update_fishing(delta: float) -> void:
	if not _fishing_engaged:
		return
	if dive != null and dive.active or actor_controller.mode() != GameState.Mode.ON_BOAT \
			or (boat != null and boat.starts_sailing()) or _gameplay_input_blocked(true):
		_end_fishing()
		return
	Economy.fishing.tick(delta)
	var holding := str(Economy.fishing.phase) == "hold"
	if not holding:
		if _fishing_choice_open:
			_fishing_choice_open = false
			if hud != null and hud.world_actions != null:
				hud.world_actions.close(true)
		return
	if not _fishing_choice_open:
		_open_fishing_choice()
	elif hud != null and hud.world_actions != null and not hud.world_actions.is_open():
		# 气泡被关掉了却没选（点空白处 / 被别的面板挤掉）—— 鱼已经出水，按放生收尾。
		Economy.fishing.release()


## 举鱼待选：头顶两枚圆按钮 —— 收回包裹 / 放生（用户 2026-12-10 要求）。
##
## 规则层 hold 不自动超时（用户拍板「一直等玩家选」），所以气泡只开一次、一直等。
## ESC 走气泡自己的 back：按放生算 —— 鱼已经出水了，不能凭空没收。
##
## 「收回包裹」放左边并作为默认项：按 E 是最顺手的一键操作，默认不该是「把鱼扔了」。
func _open_fishing_choice() -> void:
	if hud == null or hud.world_actions == null:
		return
	_fishing_choice_open = true
	var options: Array = [
		{"id": "keep", "icon": "bag", "label": "收回包裹", "caption": "收回包裹",
			"command": func() -> void: Economy.fishing.keep()},
		{"id": "release", "icon": "fish", "label": "放生", "caption": "放生",
			"command": func() -> void: Economy.fishing.release()},
	]
	var fishing = Economy.fishing
	var id := str(fishing.hooked())
	var label := ItemDB.label(id) if id != "" else "渔获"
	var size := FishCatalog.weight_text(float(fishing.hooked_spec().get("weight_g", 0.0)))
	hud.open_world_actions(_fishing_bubble_anchor(), options,
		label if size == "—" else "%s · %s" % [label, size])
	# `open()` 会把 back_action 清空，所以必须在它之后赋。
	hud.world_actions.back_action = func() -> void: Economy.fishing.release()


## 举鱼气泡的锚点：角色头顶。投影出屏时返回 null，由气泡自己夹进视口。
func _fishing_bubble_anchor() -> Callable:
	return func() -> Variant:
		if not is_instance_valid(player) or not is_instance_valid(cam):
			return null
		var world: Vector3 = player.global_position + Vector3.UP * BodyScale.SCALE * 1.55
		if cam.is_position_behind(world):
			return null
		var screen: Vector2 = cam.unproject_position(world)
		if not get_viewport().get_visible_rect().grow(24).has_point(screen):
			return null
		return screen


## 钓鱼期间是否只需要一个 E 徽标（不要文字、不要底板）。
##
## 2026-12-09 用户要求：「不需要提示。直接使用水花的提示……屏幕上只要有 e 快捷键提醒就好了」。
## 2026-12-10 进一步要求「按 e 的那个对话框太大了，做成小的按钮图标即可」——
## 徽标模式下整块面板收成一个小方块，奶油色的「纸」撤掉，屏幕上只剩一个圆角 E 键。
## 只有「现在按 E 有意义」的阶段才亮：抛竿和提竿过程中按什么都没用，举鱼待选时 E 归气泡。
func _fishing_badge_only() -> bool:
	if not _fishing_engaged:
		return false
	return str(Economy.fishing.phase) in ["waiting", "biting"]


## 屏幕上的 E 徽标此刻该不该亮。
##
## 2026-12-11 起多了潜伏段：浮漂落水后水里**还没有鱼**，此时按 E 没反应，亮着徽标会
## 骗玩家去按。只有鱼真的到了漂边（探饵 / 咬饵）才亮 —— 潜伏与游过期靠水面读。
func _fishing_badge_visible() -> bool:
	if not _fishing_badge_only():
		return false
	return str(Economy.fishing.mood()) in ["nibble", "bite"]


## 采集点进账：统一走背包，装不下的部分会被拦下并提示。
##
## 体力的拦截在 `GatherSpot.blocked_reason()` 里就已经发生（按住 E 直接提示），
## 这里只在真的收下之后扣费，采空/放不下都不会白掉体力。
func _on_gathered(kind: String, amount: int, label: String, _spot: Node3D) -> void:
	var added: Dictionary = Economy.give({kind: amount})
	var got := int(added.get(kind, 0))
	if got <= 0:
		hud.toast("背包装不下 %s" % label)
		return
	Economy.energy.spend("gather")
	var icon := ItemDB.icon(kind)
	hud.toast("%s  %s +%d" % [icon, label, got])


func _on_depth_changed(depth: float) -> void:
	hud.set_dive_depth(depth)


func _on_dive_air(ratio: float, lamp_on: bool, found: int, total: int) -> void:
	hud.set_dive_air(ratio, lamp_on, found, total)


func _on_dive_zone(name: String) -> void:
	hud.set_dive_zone(name)


func _on_dive_exited() -> void:
	# Session restored the same actor/boat scene and its original mode, not a new save.
	hud.set_diving(false)
	hud.toast("回到水面")

func _dive_source_at(position: Vector3) -> String:
	return str(preload("res://src/diving/dive_grid.gd").resolve(position).get("source", ""))


## 阳光房的真实海面位置由手摆场景决定，不写死在脚本里；挪动木屋会一起挪动入水归属。
func _home_seabed_anchor() -> Vector3:
	var zone = _zone_nodes.get("zone1")
	if zone == null: return Vector3.ZERO
	var cabin: Node3D = zone.find_child("太阳能木屋",true,false) as Node3D
	if cabin != null: return cabin.global_position
	return zone.global_position


## 调试入口（`--salvage`）：忽略距离，直接开面板。
func _try_salvage() -> void:
	if Scope.minimal(): return
	if not _journey_allows("salvage"): return
	var now := Time.get_ticks_msec() / 1000.0
	if not Economy.can_salvage(now):
		hud.toast("绞盘还在收线 · %.0f 秒" % Economy.salvage_cooldown_left(now))
		return
	_open_salvage(salvage_winch)


func _on_dive() -> void:
	if _title_active or dive.switching or actor_controller.is_bar_seated(): return
	if not _journey_allows("diving"): return
	if boat.starts_sailing():
		hud.toast("先靠岸或停船再潜水")
		return
	if dive.active:
		dive.surface()
		return
	if room_service != null and room_service.inside:
		hud.toast("请先离开房间再潜水")
		return
	if input_blocked(): return
	_cancel_action()
	if hud.is_panel_open(): hud.toggle_panel()
	cam_panel.set_open(false)
	grade.set_open(false)
	# The surface actor keeps its original mode and position while removed from tree.
	# The separate dive map owns its diver, camera, environment and HUD.
	# 世界对齐地图要用角色的真实落水点：岸上取人、船上取船。
	var entry := boat.global_position
	if actor_controller.mode() == GameState.Mode.ASHORE: entry = player.global_position
	dive.request_dive(entry)


## 建造页直接进入前往和自动交付流程。
func _on_focus_site(id: String) -> void:
	if Scope.minimal(): return
	if build_field == null:
		return
	var node: Node3D = build_field.find(id)
	if node == null:
		hud.toast("找不到建造点：%s" % id)
		return
	if node.zone_id != GameState.current_zone:
		hud.toast("请先前往 " + Zones.label(node.zone_id))
		return
	_interact_here(node)


func _on_build_facility(id: String) -> void:
	if Scope.minimal(): return
	if not _journey_allows("storage"): return
	var r: Dictionary = Economy.build_facility(id)
	if r.ok:
		hud.toast("建成 · %s" % r.name)
	else:
		hud.toast(str(r.reason))


## 种植页的「前往」：把镜头挪到菜箱旁。
func _on_focus_plot(plot_id: String) -> void:
	if farm_field == null:
		return
	var node: Node3D = farm_field.find(plot_id)
	if node == null:
		hud.toast("找不到菜箱：%s" % plot_id)
		return
	if node.zone_id != GameState.current_zone:
		hud.toast("请先划船前往 " + Zones.label(node.zone_id))
		return
	_interact_here(node)


func _rest_for_day() -> void:
	if _title_active or sleep_cycle.busy or room_controller.busy or _exhausted_rest: return
	if dive.active or boat.starts_sailing() or _walking or GameState.mode != GameState.Mode.ASHORE:
		hud.toast("请在岸上站定后休息")
		return
	sleep_cycle.request()


## 体力归零：先念一句，再走黑幕过场。
##
## 顺序固定成「台词 → 收幕」，不是「收幕 → 台词」：玩家是在做某件事的半路上
## 突然动不了的，需要先被告知发生了什么，黑幕才有意义。台词期间输入被吞
## （`input_blocked()`），避免玩家在等过场时把角色又拖走。
func _on_energy_exhausted() -> void:
	if _title_active or _exhausted_rest or sleep_cycle.busy or not Economy.energy.is_empty(): return
	if room_controller.busy: return
	_exhausted_generation += 1
	var generation := _exhausted_generation
	var energy_generation: int = Economy.energy.generation
	_exhausted_rest = true
	_cancel_action()
	if is_instance_valid(coffehouse_gameplay): coffehouse_gameplay.close_dialogue()
	_stop_homeward()
	var offshore: bool = not dive.active and not room_service.inside and actor_controller.mode() in [1,2] and Vector2(boat.position.x,boat.position.z).distance_to(_sea_home)>300.
	if offshore:
		boat.stop_drive()
		_voyage_label.hide()
		_rescuer = Node3D.new()
		add_child(_rescuer)
		preload("res://src/ship/rescue_launch.gd").new().build(_rescuer)
		_rescuer.rotation.y = boat.rotation.y
		_rescue_time = 0.
		_approach_rescue(0.)
		hud.show_dialogue("船老大", "撑住，我来接你！你的船我也一起拖回去。")
	else:
		hud.show_dialogue("我", "啊，太累了，今天需要休息了。")
	await get_tree().create_timer(EXHAUSTED_LINE_SECONDS).timeout
	if generation != _exhausted_generation or not is_inside_tree(): return
	if energy_generation != Economy.energy.generation or not Economy.energy.is_empty():
		_cancel_exhausted_rest()
		return
	if hud.dialogue != null and hud.dialogue.has_method("close_line"): hud.dialogue.close_line()
	if not sleep_cycle.busy:
		await sleep_cycle.request_forced()
	if generation == _exhausted_generation:
		_clear_rescue()
		_exhausted_rest = false


func _cancel_exhausted_rest() -> void:
	_clear_rescue()
	_stop_homeward()
	_exhausted_generation += 1
	if _exhausted_rest and hud != null and hud.dialogue != null:
		hud.dialogue.close_line()
	_exhausted_rest = false


func _on_upgrade_ship() -> void:
	if Scope.minimal(): return
	if not _journey_allows("ship_upgrade"): return
	hud.back()
	if _tracked_neighbor != Ticket.CAPTAIN: _track_neighbor(Ticket.CAPTAIN)
	hud.toast("去霓虹花园找船老大，停稳后按 J 问好，再按 Y 谈船务。")


func _process(delta: float) -> void:
	if _title_active or _exhausted_rest or room_controller.busy or sleep_cycle.busy or dive.switching:
		if ship_cabin.is_open() or dredge_view.visible: _close_vessel_activity()
	if _guide.visible and (_title_active or _exhausted_rest or room_controller.busy or sleep_cycle.busy or dive.switching): _guide.hide()
	if dive != null and dive.switching: return
	_t += delta
	# The public CPU wave clock remains continuous even with hidden rendering.
	if water_node != null: water_node.time = _t
	# 云用自己的时钟慢慢漂，不跟游戏内时间走：睡觉、暂停、看面板时云照旧在动，
	# 这比「一切静止时云也冻住」更像真的天。着色器里 `cloud_speed` 已经很慢，
	# 这里只推进相位，不改速度。
	if world_env != null and world_env.environment != null \
			and world_env.environment.sky != null:
		var sky_mat := world_env.environment.sky.sky_material as ShaderMaterial
		if sky_mat != null:
			sky_mat.set_shader_parameter("cloud_time", _t)
	if weather_view != null: weather_view.advance_time(delta)
	if _title_active:
		if water_node.has_method("update_surface"): water_node.update_surface(_t,boat,cam.target)
		return
	if not _exhausted_rest and not room_controller.busy and not sleep_cycle.busy and Economy.energy.is_empty():
		_on_energy_exhausted()
	if room_controller.busy or _exhausted_rest: return
	if not festivals.visiting(): sleep_cycle.advance(delta)
	if sleep_cycle.busy:
		if building_controller!=null and building_controller.active: building_controller.close()
		return
	# SleepCycle.advance owns this frame's single, bedtime-capped clock tick.
	var clock_snapshot: Dictionary = world_clock.query()
	var inside_room: bool = room_service != null and room_service.inside
	props.sync_population(clock_snapshot,boat.position)
	_tick_garden_greeting(delta)
	_tick_post()
	_tick_first_days(delta, clock_snapshot)
	_tick_neighbor_guide()
	if building_controller!=null: building_controller.tick(delta)
	weather_service.set_region(_weather_source())
	weather_service.tick(delta)
	if weather_view != null:
		var weather_snapshot: Dictionary = weather_service.query()
		_present_sea_weather(clock_snapshot, weather_snapshot, delta)
		if dredge_view.visible: _update_dredge(delta)
		# 连续时间仍驱动屋内日照；HUD 仅在显示文字改变时提交。
		if daylight_rig != null:
			daylight_rig.apply(clock_snapshot.hour)
		var calendar_text: String = clock_snapshot.text + " · " + weather_snapshot.label
		if _calendar_label.text != calendar_text: _calendar_label.text = calendar_text
		_calendar_label.visible = not dive.active
	if _autosave_on and not _save_protected:
		_autosave_left -= delta
		if _autosave_left <= 0.0:
			# 自动存档静默执行，不打断操作；F5 手动存档才有提示。
			save_game("", true)
	if not inside_room:
		if environment != null and environment.has_method("update_time"):
			environment.update_time(_t)
		for zone in _zone_nodes.values():
			if zone.has_method("update_time"):
				zone.update_time(_t)
	# 交互只在岸上、站定时开放：船上/航行中/潜水都不该出现采集提示。
	if interactor != null:
		interactor.set_interaction_context("room" if inside_room else ("shore" if actor_controller.mode() == GameState.Mode.ASHORE else "sea"))
		interactor.active = (not dive.active) and (not _walking) and not actor_controller.is_bar_seated() \
			and GameState.mode == GameState.Mode.ASHORE and not input_blocked()
	# One read-only arbitration per presentation update; actual input paths still
	# re-query immediately and never consume a cross-frame target cache.
	if interactor.has_stop_press():
		if not _can_finish_stop_press(): interactor.discard_stop_press()
		elif interactor.active: interactor.refresh_now()
	var near_action := _near_action()
	if interactor.has_stop_press(): interactor.finish_stop_press(delta, near_action.get("node"))
	if prompt != null:
		# 钓鱼期间只需要一个 E 徽标：不带文字、不带底板（用户 2026-12-09 要求）。
		# 钓鱼的反馈交给水花 / 浮漂 / 鱼影这些世界里的东西。
		# 其余时候提示条仍只服务咖啡馆（近距交互走悬停图标）。
		prompt.enabled = _fishing_engaged or str(near_action.get("kind", "")).begins_with("coffee_")
		prompt.badge_only = _fishing_badge_visible()
		# 钓鱼期间不给文字：shortcut 留空，badge_only 负责把 E 徽标单独亮出来。
		prompt.shortcut = "" if _fishing_engaged else _boat_shortcut_text(near_action)
		prompt.unavailable_hint = ""
		if not _fishing_engaged and near_action.is_empty() and actor_controller.mode() in [0, 1, 2]:
			var berth_denial := _formal_berth_result(actor_controller.mode() != 0)
			prompt.unavailable_hint = str(berth_denial.get("reason", ""))
			if is_instance_valid(coffehouse_gameplay) and actor_controller.mode() == 0 and _coffehouse_input_available() \
					and coffehouse_gameplay.closed_nearby(player.global_position):
				prompt.enabled = true
				prompt.unavailable_hint = coffehouse_gameplay.CLOSED
		prompt.update_from(interactor)
	_update_pointer_ui()
	_update_near_interaction(near_action)
	_update_camera_feedback()
	if water_node.has_method("update_surface") and not dive.active and not inside_room:
		water_node.update_surface(_t, boat, cam.target)
	# 拾取：推进当前这一轮（航行→打捞→结算都在里面）。
	_update_pickup_progress(delta)
	# 钓鱼：规则 tick + 举鱼倒计时 + 强制收竿条件。
	_update_fishing(delta)
	# 没有点击、船自己停在浮木旁边：也走同一套「停下才打捞」。
	# 顺序在推进之后：先让上一轮结算/收条，再考虑开新一轮。
	if props != null and not dive.active:
		_start_idle_pick()


## 调试用：直接把船摆到指定区块的泊位并对齐镜头（回归截图用，不影响玩法）。
func _debug_teleport(zone_id: String) -> void:
	if not _zone_nodes.has(zone_id):
		return
	var l := Zones.landing(zone_id, "main")
	boat.place_at(Vector3(l.boatPark[0], WATER_LEVEL, l.boatPark[2]), float(l.boatYaw))
	GameState.enter_zone(zone_id)
	actor_controller.restore_pose({"mode":1})
	cam.focus_zone(Zones.get_zone(zone_id))
	cam.target = Vector3(l.boatPark[0], l.boatPark[1], l.boatPark[2])
	cam.apply_pose()
	markers.set_highlight(zone_id)
	_sync_zone_levels()


## 调试用：自动开往指定区块，方便回归截图。
func _reward_parts(reward: Dictionary) -> Array:
	var parts: Array = []
	for k in reward.keys():
		parts.append("%s +%d" % [Economy.COLLECTIONS.get(k, {}).get("label", k), int(reward[k])])
	return parts


func _capture_after_settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var frames := 90
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--frames="):
			frames = int(a.trim_prefix("--frames="))
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("[capture] camera=", get_viewport().get_camera_3d().name if get_viewport().get_camera_3d() else "none",
		" env_is_uw=", dive.uses_underwater_environment() if dive != null else "n/a",
		" fov=", get_viewport().get_camera_3d().fov if get_viewport().get_camera_3d() else -1)
	if dive != null and dive.active:
		print("[capture] uw phase=", dive.phase,
			" diver=", dive.diver_pos,
			" cam=", dive.camera.global_position,
			" dir=", -dive.camera.global_transform.basis.z)
	if hud != null:
		# 提示条是唯一会「用完就消失」的 UI，截图回归时先确认它真的画得出来。
		var toast_info: Dictionary = hud.toast_snapshot()
		print("[capture] toast=%s rect=%s alpha=%.2f" % [toast_info.text,str(toast_info.rect),toast_info.alpha])
	var dir := ProjectSettings.globalize_path("res://outputs")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join("godot-preview.png"))
	print("[capture] saved ", dir.path_join("godot-preview.png"))
	if OS.get_cmdline_user_args().has("--flicker"):
		await _probe_flicker(img, dir)
	get_tree().quit()


## 闪动取证：同一相机连拍两张（中间只隔一帧），交给 tools/compare_flicker.py 求差。
##
## 深度竞争（z-fighting）在相邻帧之间会「整块换颜色」，而鱼群/气泡/草的动画
## 是沿运动方向的小位移。两者的差异分布形态不同，所以只看统计量不够，
## 还要看差异图长什么样——渲染侧只负责可靠地把两张图落盘。
func _probe_flicker(first: Image, dir: String) -> void:
	first.save_png(dir.path_join("flicker-a.png"))
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var second := get_viewport().get_texture().get_image()
	second.save_png(dir.path_join("flicker-b.png"))
	print("[flicker] captured a/b %s" % str(second.get_size()))

func input_blocked() -> bool:
	return _gameplay_input_blocked(false)

func _gameplay_input_blocked(ignore_world_actions: bool) -> bool:
	return _title_active or _exhausted_rest or (workshop_host != null and workshop_host.is_open()) or (dive != null and dive.switching) or actor_controller.climbing() or (sleep_cycle != null and sleep_cycle.busy) or (room_controller.busy if room_controller != null else false) or (hud != null and hud.is_modal(ignore_world_actions)) or (salvage_panel != null and salvage_panel.is_open()) or (order_panel != null and order_panel.is_open()) or (cam_panel != null and cam_panel.is_open()) or (grade != null and grade.visible)

func _setup_quick_tools() -> void:
	quick_tools = preload("res://src/quick_tools/quick_tools.gd").new()
	quick_tools.name = "QuickTools"
	quick_tools.menu = hud.world_actions
	quick_tools.context_query = _quick_tools_context
	quick_tools.execute = _execute_quick_tool
	quick_tools.notify = func(text: String): hud.toast(text)
	quick_tools.option_enabled = func(feature: String) -> bool: return journey.is_unlocked(feature)
	add_child(quick_tools)

func _quick_tools_context() -> Dictionary:
	var own_menu: bool = quick_tools != null and quick_tools.is_open()
	var blocked := _gameplay_input_blocked(own_menu) or actor_controller.is_bar_seated()
	if building_controller != null and building_controller.active: blocked = true
	if dive != null and (dive.active or dive.switching): blocked = true
	if room_service != null and room_service.inside: blocked = true
	if _pick_phase != PICK_PHASE_IDLE: blocked = true
	# 钓鱼进行中：Alt 环不抢 E（E 归提竿 / 收竿），也不能再开一轮。
	if _fishing_engaged: blocked = true
	var context := ""
	var state: String = actor_controller.state_id()
	if state in ["ashore_idle", "strolling"]: context = "land"
	elif state in ["boat_idle", "sailing"]: context = "boat"
	var anchor := Vector2.INF
	if is_instance_valid(player) and is_instance_valid(cam):
		var point: Vector3 = player.global_position + Vector3.UP * BodyScale.SCALE * 1.55
		if not cam.is_position_behind(point): anchor = cam.unproject_position(point)
	return {"context":context, "blocked":blocked, "anchor":anchor, "returning":_returning}

func _execute_quick_tool(action_id: String) -> void:
	_world_press = false
	var snapshot := _quick_tools_context()
	if snapshot.blocked: return
	if action_id=="homeward":
		if snapshot.context=="boat": _vessel_key(KEY_M)
		return
	if _returning: _stop_homeward()
	match action_id:
		"build":
			if snapshot.context == "land": _on_click_command("craft")
		"demolish":
			if snapshot.context == "land" and _journey_allows("craft"): building_controller.open_demolition()
		"fish":
			if snapshot.context != "boat": return
			# Alt 环「钓鱼」= 抛竿。2026-12-10 起**必须**在钓点区域内：附近没有鱼影
			# 就只给一句原因，不抛竿（用户要求「进入这个区域，才能钓鱼」）。
			var reason := _start_fishing()
			if reason != "": hud.toast(reason)
		"dive":
			if snapshot.context == "boat": _on_dive()

func _setup_actor_controller() -> void:
	player.rowing_pose_query = boat.rowing_pose
	actor_controller.mode_changed.connect(GameState.set_mode)
	actor_controller.configure(player,boat,self,interactor,{
		"notify":func(text): hud.toast(text), "input_blocked":input_blocked,
		"story_active":func(): return _title_active and arrival_flow != null and arrival_flow.phase == "story",
		"berth":_formal_berth_result,"berth_completed":_on_berth_completed})
	var push = preload("res://src/player/animation/door_push.gd").new()
	player.register_action(push.ID, push, push.DURATION)
	GameState.mode_changed.connect(actor_controller.reconcile_mode)
	cam.input_blocked = func(): return _title_active or _exhausted_rest or (dive!=null and dive.switching) or (sleep_cycle!=null and sleep_cycle.busy) or hud.camera_modal() or (salvage_panel!=null and salvage_panel.is_open()) or (order_panel!=null and order_panel.is_open()) or (cam_panel!=null and cam_panel.is_open()) or (grade!=null and grade.visible)
	player.rowing_query = boat.rowing_state
	Economy.ship.upgraded.connect(func(_level): GameState.far_sea_unlocked=true)
	interactor.completed.connect(func(_spot,_reward): actor_controller.complete_interaction())
	interactor.blocked.connect(func(_reason): actor_controller.complete_interaction())

	# SEA-FARM-R02「水壶12份，岸上免费补满」：上岸那一刻补满。
	#
	# 这条以前只有文字没有实现，水壶见底后所有种下的格子都变成死局：
	# 浇水被拒、种植被拒、收获被拒，而界面上没有任何补水按钮。
	# 只认「非岸上 → 岸上」这一次跃迁：浇水后回到待机也是 mode 0，
	# 若按 mode==0 补，等于每浇一次就回满，水壶变成无限。
	var _last_mode := {"value": -1}
	actor_controller.mode_changed.connect(func(mode: int) -> void:
		var was: int = int(_last_mode.value)
		_last_mode.value = mode
		if mode == 0 and was != 0 and Economy.farm != null: Economy.farm.refill())

## 街区里的既有直梯（目前只有霓虹花园左楼检修梯脚下那一架）。
##
## 为什么必须由 Bootstrap 注入：climb_ladder 是 ActorController 的方法，而
## ActorController 是主场景持有的 RefCounted、不在节点树上 —— 交互物顺着
## parent 找不到它。阳光房那架梯子同样是在这里 configure 的。
##
func _setup_ladders() -> void:
	var quarter: Node = _zone_nodes.get("neon_garden_quarter")
	if quarter == null:
		return
	var bottom: Node = quarter.get_node_or_null("Visual/StairFoot/Ladders/StairFootBottom")
	var top: Node = quarter.get_node_or_null("Visual/StairFoot/Ladders/StairFootTop")
	if bottom == null or top == null:
		return
	if not bottom.has_method("attach") or not top.has_method("attach"):
		return
	var climb := Callable(actor_controller, "climb_ladder")
	bottom.attach(climb, top)
	top.attach(climb, bottom)

func _weather_source() -> String:
	if room_service != null and room_service.inside: return "home_seabed"
	var point: Vector3 = player.global_position if actor_controller.mode() == GameState.Mode.ASHORE else boat.global_position
	return _dive_source_at(point)

func _sea_weather_readout() -> Dictionary:
	var reading: Dictionary = weather_service.query()
	var region := preload("res://src/diving/dive_map_catalog.gd").get_map(reading.region)
	reading.area_name = "阳光小屋" if reading.region == "home_seabed" else region.get("label", "外海")
	return reading

func _present_sea_weather(clock: Dictionary, snapshot: Dictionary, delta: float) -> void:
	var hidden: bool = dive.active or (room_service != null and room_service.inside)
	var tempest := float(snapshot.get("tempest",0.0))
	if snapshot.get("front",tempest) != tempest:
		snapshot = snapshot.duplicate()
		snapshot.tempest = snapshot.front
	weather_view.present(clock, snapshot, hidden)
	if ship_cabin.is_open(): ship_cabin.present_sky(clock.hour,snapshot)
	_storm_strength = smoothstep(0.32, 0.92, float(snapshot.wind)) * smoothstep(0.20, 0.75, float(snapshot.swell))
	boat.set_storm(_storm_strength)
	if tempest >= 0.5 and boat.driving() and not boat.is_still() and not hidden:
		Economy.ship.record_passage(Vector2(boat.position.x,boat.position.z).distance_to(_sea_home),1.0)
	boat.set_tempest(tempest)
	if daylight_rig != null: daylight_rig.set_sea_weather(snapshot, delta)
	if water_node != null and water_node.has_method("set_sea_state"):
		water_node.set_sea_state(snapshot, snapshot.wind_dir, _sea_home, daylight_rig.lightning_intensity() if daylight_rig else 0.0,
			daylight_rig.lightning_index() if daylight_rig else 0.0)
		pelagic_life.present(delta, snapshot, clock.hour, hidden or ship_cabin.is_open(), water_node, boat)

func _setup_calendar() -> void:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/world_time.json"))
	world_clock.configure(config.get("clock",{}))
	world_clock.changed.connect(func(snapshot: Dictionary):
		props.sync_population(snapshot,boat.position)
		Economy.sunroom.set_calendar_day(int(snapshot.get("day", 1)))
		if daylight_rig != null and daylight_rig.season()!=snapshot.season:
			daylight_rig.set_scene_context(snapshot.season, weather_service.kind))
	Economy.fishery.observe(world_clock.query())
	world_clock.changed.connect(Economy.fishery.observe)
	if Scope.minimal():
		Economy.daily.observe(world_clock.query())
		world_clock.changed.connect(Economy.daily.observe)
		Economy.daily.settled.connect(func(receipt: Dictionary): hud.toast("收货员已收走货物 · 瓶盖 +%d" % receipt.income if receipt.income>0 else "%s · 新的一天，记得照料作物" % world_clock.date_text(receipt.day),4.0))
	weather_service.configure(_load_json("res://assets/data/weather.json"))
	hud.calendar_query=world_clock.query
	hud.weather_query=weather_service.query
	var layer := CanvasLayer.new()
	layer.name = "WorldWeather"
	layer.layer = 0
	add_child(layer)
	weather_view = preload("res://src/weather/weather_presenter.gd").new()
	layer.add_child(weather_view)
	weather_view.mount_surface(self, WATER_LEVEL)
	pelagic_life.name = "OffshoreLife"
	add_child(pelagic_life)
	_sea_home = preload("res://src/diving/dive_grid.gd").CENTER
	_setup_fleet()
	_calendar_label = hud.clock_label
	_calendar_label.text = world_clock.query().text + " · " + weather_service.query().label
	_setup_daylight()


## 昼夜光照装置。必须在 `_setup_water` 之后建 —— 它要把水面材质的天空反射
## 与太阳高光一起抄成基准，水面还没建就抄了个空。
##
## 抄完按存档时刻输出；开始画面与正式入场共用恢复后的同一世界时刻。
func _setup_daylight() -> void:
	daylight_rig = preload("res://src/rendering/daylight_rig.gd").new()
	daylight_rig.name = "DaylightRig"
	add_child(daylight_rig)
	# 水面会换方案，所以给的是查询而不是材质本身；换过之后装置自己重抄基准。
	daylight_rig.capture(self, _active_water_mat)
	# 分时段偏移按「季节 + 天气」分组：天气一变就换一套偏移，不用等面板开着。
	daylight_rig.set_scene_context(world_clock.query().season, weather_service.kind)
	weather_service.changed.connect(func(_snapshot: Dictionary) -> void:
		if daylight_rig != null:
			daylight_rig.set_scene_context(world_clock.query().season, weather_service.kind))
	_present_sea_weather(world_clock.query(), weather_service.query(), 0.0)
	daylight_rig.apply(world_clock.query().hour)

func _on_home_stool() -> bool:
	var seat: Marker3D = actor_controller.bar_seat()
	return is_instance_valid(seat) and seat.get_meta("home_stool", false)

func _stand_up_note() -> String:
	return "请先从座位起身" if _on_home_stool() else "请先从吧凳起身"

func _use_home_furniture(spot: Node3D) -> Dictionary:
	if input_blocked() or room_service.inside or get_tree().paused or building_controller.active \
			or actor_controller.is_bar_seated() or actor_controller.mode() != GameState.Mode.ASHORE:
		return {"blocked":"现在不方便使用家具"}
	if not spot.is_inside_tree() or building_world.node_for(spot.instance_id) != spot \
			or not interactor.is_within_reach(spot) or absf(player.global_position.y - spot.global_position.y) > 0.45:
		return {"blocked":"请走近后互动"}
	match spot.content_id:
		"cottage_paint":
			building_controller.call_deferred("paint_from",spot.instance_id)
			return {"event":"paint_open"}
		"cottage_bed":
			if actor_controller.state_id()=="interacting": actor_controller.complete_interaction()
			if sleep_cycle.busy or _walking: return {"blocked":"站稳后再睡吧"}
			_cottage_wake = player.global_position
			sleep_cycle.request()
			return {"event":"bed_rest"}
		"cottage_kitchen":
			if Economy.energy.current>=Economy.energy.maximum or Economy.energy.is_empty(): return {"blocked":"稍后再喝汤吧"}
			if not Economy.inventory.pay({"vegetable":1}): return {"blocked":"煮汤需要一份蔬菜"}
			var gain: float=Economy.energy.have_meal(20)
			return {"event":"hot_soup","message":"蔬菜汤 · 体力 +%d"%int(gain)}
		"cottage_purifier":
			var hour: float=world_clock.query().hour
			if hour<6.0 or hour>=18.0: return {"blocked":"夜里没有阳光，清晨再来吧"}
			for panel in building.query():
				if panel.kind!="cottage_solar" or panel.left>0 or int(panel.get("ambience",0))!=1: continue
				if building_world.position_for(panel).distance_to(spot.global_position)>30: continue
				Economy.farm.refill()
				return {"event":"desalinated","message":"海水已净化 · 水壶已满"}
			return {"blocked":"请先接通 30 米内的太阳能板"}
	if spot.content_id not in ["stool","cottage_sofa"]:
		return building_world.change_ambience(spot)
	var result := preload("res://src/building/home_furnishing.gd").sit(spot, actor_controller)
	if result.get("event") == "home_seated":
		interactor.require_release()
		if _surface_movement_held(): _boat_wait_for_neutral = true
	return result

func _setup_building() -> void:
	building_world=preload("res://src/building/building_world.gd").new()
	building_world.home_action = _use_home_furniture
	building_world.name="BuildingWorld";add_child(building_world)
	var boundary=preload("res://src/building/building_boundary.gd").new()
	building_boundary=boundary
	boundary.world=building_world
	boundary.actor_query=func(): return {"mode":actor_controller.mode(),"zone":GameState.current_zone,"position":player.global_position,"state":actor_controller.state_id()}
	boundary.boat_query=func(): return boat.global_position
	boundary.obstacles_query=_construction_obstacles
	boundary.protected_query=_construction_protected
	boundary.farm_query=Economy.farm.state
	boundary.active_landing_query=func(): return GameState.landing_id if actor_controller.mode()==0 else ""
	building.configure({"actor":_construction_actor_state,"eligibility":boundary.eligibility,"space_reason":boundary.space_reason,
		"layout_reason":_construction_layout_reason,"pay":Economy.inventory.pay,"refund":_construction_refund,
		"capacity_reason":_construction_capacity_reason,
		"energy_reason":Economy.energy.reason,"spend_energy":Economy.energy.spend},
		preload("res://src/building/building_catalog.gd").starter_rows())
	building.from_dict(building.empty_snapshot())
	building.take_introduced_planters()
	building.set_recipe_access(journey.recipe_access_reason)
	building_world.configure(building,_zone_nodes.zone5,_zone_nodes.zone5.walk_areas[0],farm_field,_bind_constructed_plot,func():
		navigation.invalidate()
		props.ocean.invalidate()
		_zone_nodes.zone5.rebuild_ground(_zone_nodes.zone5.walk_areas[0])
		water_node.set_runtime_contact_rects(building_world.contact_rects()))
	building_world.prop_action=func(action):
		if action=="storage": hud.open_tab("storage")
		elif action=="water": Economy.farm.refill();hud.toast("水壶已补满")
	building_access=preload("res://src/building/building_access.gd").new();add_child(building_access)
	building_access.configure(building,building_world,markers)
	building.changed.connect(func():
		if actor_controller.mode()!=0 and building_access.is_dynamic(GameState.landing_id) and building_access.landing_data(GameState.landing_id).is_empty():
			GameState.landing_id="main")
	cam.pan_bounds=Rect2()
	building.completed.connect(func(id):
		var item: Dictionary = building.row(id)
		if preload("res://src/building/building_catalog.gd").role(item.kind) == "planter":
			Economy.farm.restore_retired_workshop_crop("dynamic/" + id)
		props.apply_population_scope())
	building_controller=preload("res://src/building/building_controller.gd").new();add_child(building_controller)
	building_controller.configure(building,building_world,cam,hud,Economy.inventory.all,actor_controller.cancel,
		_construction_in_reach, _construction_actor_state)
	building_controller.book.set_recipe_hint(journey.recipe_hint)
	var interior := preload("res://src/building/home_cutaway.gd").new()
	interior.name = "HomeCutaway"
	interior.projection = building_world
	interior.viewer = func() -> Vector3:
		if actor_controller.mode() != 0 or GameState.current_zone != "zone5": return Vector3.INF
		if building_controller.active and building_controller.recipe == "remove": return Vector3.INF
		return player.global_position
	building_world.add_child(interior)
	# 拆除（锤子）钮在屋里收起：房间里既有建造也没有可拆的东西，
	# 一颗点不出任何结果的锤子只是噪声（2026-11-06 用户截图右上角那颗）。
	building_controller.demolition.launcher_visibility_query=func(): return not _title_active and not get_tree().paused and not _exhausted_rest and not room_service.inside and (sleep_cycle==null or not sleep_cycle.busy) and building_controller.active and actor_controller.mode()!=3
	hud.material_shop=preload("res://src/building/material_shop.gd").new();hud.material_shop.inventory=Economy.inventory

func _bind_constructed_plot(plot: Node3D) -> void:
	plot.use_action_menu=true
	if not plot.interaction_requested.is_connected(_open_plot_options): plot.interaction_requested.connect(_open_plot_options)

func _construction_in_reach(request: Dictionary) -> bool:
	var catalog = preload("res://src/building/building_catalog.gd")
	var afloat: bool = actor_controller.mode() in [1, 2]
	var origin: Vector3 = boat.global_position if afloat else player.global_position
	var local: Vector3 = origin - catalog.ORIGIN
	var distance: float = catalog.rect_distance(catalog.footprint_rect(request), Vector2(local.x, local.z))
	if distance > (3.0 if afloat else 2.0): return false
	if absf(local.y - catalog.elevation(request)) <= 3.1: return true
	if afloat: return false
	var support: Dictionary = building.row(str(request.get("support","")))
	return preload("res://src/building/assembly_rules.gd").reachable_from_below(request,support,local.y)

func _construction_actor_state() -> Dictionary:
	var mode: int = actor_controller.mode()
	return {"position": boat.global_position if mode in [1, 2] else player.global_position, "mode": mode}

func _construction_refund(cost: Dictionary) -> bool:
	return Economy.inventory.add_all(cost)

func _construction_layout_reason(before: Array,after: Array,request: Dictionary) -> String:
	var reason: String=building_boundary.layout_reason(before,after,request)
	if reason!="": return reason
	if actor_controller.mode()==0 and building_access!=null and building_access.is_dynamic(GameState.landing_id):
		if not building_access.has_berth(GameState.landing_id,after): return "请保留当前上下船的位置"
	return ""

func _construction_capacity_reason(rows: Array) -> String:
	if save_registry==null or save_registry.is_busy(): return "正在结算或恢复，请稍后建造"
	var snapshot: Dictionary=SaveGameLib.encode(self)
	if snapshot.is_empty() or not snapshot.has("building"): return ""
	snapshot.building.instances=rows
	# Include the future Farm records of unfinished furnishings before charging.
	var states: Dictionary=snapshot.economy.farm.plots
	var live: Dictionary={}
	for row in rows:
		if preload("res://src/building/building_catalog.gd").role(str(row.kind))!="planter": continue
		var id: String="dynamic/"+str(row.id)
		live[id]=true
		if not states.has(id): states[id]={"crop":"pumpkin","remaining":3.0,"total":3.0,"water":1.0,"harvests":1000000000}
	for id in states.keys():
		if str(id).begins_with("dynamic/") and not live.has(id): states.erase(id)
	return "存档已达到安全容量，请先整理已有建造" if JSON.stringify(snapshot,"\t").to_utf8_buffer().size()>SaveGameLib.MAX_BYTES-65536 else ""

func _construction_obstacles() -> Array:
	var result: Array=[]
	var catalog = preload("res://src/building/building_catalog.gd")
	# 脚下这块固定浮台自身的水下底座不是「别人家的建筑」（SEA-BUILDING-R25）。
	#
	# 底座从水面线往下沉了十几米，它的水面阻挡矩形正好跟平台轮廓一样大；
	# 而木板网格 2.15×2.575 与平台 6.45×5.15 不同步，贴着平台接的新格子必然
	# 与底座矩形重叠 0.2 米左右 —— 结果就是四面都报「这里有既有建筑」，
	# 只剩原本已经拼好的那一侧能接，等于把扩建堵死。
	# 平台自己在建造判定里已经由「必须贴边」管住（`_platform_join_reason`），
	# 这里把与它重叠的阻挡全部放行；远处别的区块、别的建筑照旧拦。
	var base := Rect2(Vector2(catalog.ORIGIN.x,catalog.ORIGIN.z)+catalog.BASE.position,catalog.BASE.size)
	for shape in _water_shapes():
		if _shape_overlaps(shape,base): continue
		result.append(shape)
	for zone in _zone_nodes.values():
		if zone.zone_id=="zone5": continue
		for ground in zone.walk_areas:
			for rect: Rect2 in ground.rects:
				var point: Vector3=ground.to_global(Vector3(rect.position.x,0,rect.position.y))
				result.append(Rect2(Vector2(point.x,point.z),rect.size))
	return result


## 水面阻挡项（矩形或 {x,z,hx,hz,round} 形状）是否压到给定矩形。
static func _shape_overlaps(shape: Variant, area: Rect2) -> bool:
	if shape is Rect2:
		return (shape as Rect2).grow(-0.01).intersects(area.grow(-0.01))
	if shape is Dictionary:
		var data: Dictionary = shape
		var centre := Vector2(float(data.get("x",0)),float(data.get("z",0)))
		var hx := float(data.get("hx",0))
		var hz := float(data.get("hz",hx))
		if bool(data.get("round",false)):
			var nearest := Vector2(clampf(centre.x,area.position.x,area.end.x),clampf(centre.y,area.position.y,area.end.y))
			return nearest.distance_squared_to(centre) < hx*hx
		return Rect2(centre-Vector2(hx,hz),Vector2(hx,hz)*2).grow(-0.01).intersects(area.grow(-0.01))
	return false

func _construction_protected() -> Array:
	var result: Array=[]
	for zone in _zone_nodes.values():
		for landing in zone.landing_points():
			if str(landing.landing_id).begins_with("built:"): continue
			var data: Dictionary=landing.data()
			var park:=Vector2(data.boatPark[0],data.boatPark[2])
			var stand:=Vector2(data.landStand[0],data.landStand[2])
			result.append(Rect2(park-Vector2.ONE*1.3,Vector2.ONE*2.6))
			result.append(Rect2(stand,Vector2.ZERO).expand(park).grow(0.45))
	return result

func _restore_building(data: Dictionary) -> bool:
	if not building.from_dict(data): return false
	building_controller.close()
	building_world.reset_projection()
	# Registry suppresses owner signals; the projection must exist before Farm restores.
	building_world.sync()
	building_access.refresh_markers()
	return true

func _validate_dive_snapshot(data: Dictionary) -> String:
	# The per-owner validator receives the candidate dive record. The cross-module
	# clock check is performed by _validate_building_world below.
	return "" if not data.has("expedition") else dive.validate_snapshot(data)

func _validate_building_world(snapshot: Dictionary) -> String:
	# Dive's durable expedition fields are validated against the candidate save
	# clock, never against the already-running world clock.
	var dive_error: String = dive.validate_snapshot(snapshot.get("dive", {}), snapshot.get("time", {}))
	if dive_error != "": return dive_error
	var party_error := festivals.Festivals.validate(snapshot.festivals,int(snapshot.time.day))
	if party_error!="": return party_error
	var ranch_error: String = ranch.Service.validate(snapshot.ranch, int(snapshot.time.day))
	if ranch_error != "": return ranch_error
	var host_error: String = ranch.Service.validate_host(snapshot.ranch, snapshot.building.instances)
	if host_error != "": return host_error
	return validate_world_state(snapshot.game, snapshot.building.instances,
		bool(snapshot.economy.get("fishery",{}).get("unlocked",false)), snapshot.ranch.completed,
		int(snapshot.ranch.get("grove",{}).get("stage",0)),_fit.saved_id(snapshot))

func _setup_npc_systems() -> void:
	# NPC 与商店仍各自持有业务，Main 只注入端口与转发公开事件。
	shop_service.configure(Economy.inventory)
	Economy.farm.set_crop_access(journey.crop_access_reason)
	shop_service.set_crop_access(Economy.farm.crop_access_reason)
	hud.shop_query = _legacy_shop_snapshot
	hud.shop_buy = _legacy_shop_buy
	hud.seed_outlets = shop_service.seed_outlets
	npc_service.configure(_npc_world_query, Economy.inventory.exchange, Economy.inventory.remove, Economy.inventory.count)
	shop_panel = preload("res://src/shop/shop_panel.gd").new()
	shop_panel.name = "ShopPanel"
	add_child(shop_panel)
	shop_panel.configure(shop_service, Economy.inventory)
	shop_panel.opened.connect(_on_shop_panel_opened)
	shop_panel.closed.connect(_on_shop_panel_closed)
	npc_career_panel = preload("res://src/npc/npc_career_panel.gd").new()
	npc_career_panel.vessel_preview = func(parent: Control, id: String):
		if DisplayServer.get_name() == "headless": return
		var preview := preload("res://src/ship/vessel_preview.gd").new()
		parent.add_child(preview)
		preview.show_vessel(id)
	npc_career_panel.name = "NpcCareerPanel"
	add_child(npc_career_panel)
	keepsake_repairs = preload("res://src/keepsakes/keepsake_repair_service.gd").new(Economy.inventory, ninth_picture.practice_done)
	keepsake_repairs.repaired.connect(ninth_picture.repaired)
	npc_careers = preload("res://src/npc/npc_careers.gd").new(npc_service, Economy.inventory, Economy.farm,
		Economy.ship, Economy.construction, Economy.salvage, SaveGameLib.now_seconds, room.bedroom_depth_for_level, keepsake_repairs)
	npc_career_panel.configure(npc_careers.query, _npc_career_command)
	npc_career_panel.closed.connect(func(): _on_npc_modal_changed(false))
	npc_service.vendor_requested.connect(_on_npc_vendor_requested)
	assert(NpcCatalog.validate() == "", NpcCatalog.validate())
	npc_world_presenter = preload("res://src/npc/npc_world_presenter.gd").new()
	npc_world_presenter.name = "NpcWorldPresenter"
	npc_world_presenter.npc_interaction_requested.connect(_on_npc_interaction_requested)
	add_child(npc_world_presenter)
	_npc_previous_modal_query = hud.owned_modal_query
	_npc_previous_modal_close = hud.owned_modal_close
	_npc_previous_modal_input = hud.owned_modal_input
	_npc_previous_modal_camera_query = hud.owned_modal_camera_query
	hud.owned_modal_query = _npc_owned_modal
	hud.owned_modal_close = _npc_close_modal
	hud.owned_modal_input = _npc_modal_input
	hud.owned_modal_camera_query = _npc_owned_modal_camera_query
	npc_world_presenter.modal_changed.connect(_on_npc_modal_changed)
	npc_world_presenter.action_requested.connect(_on_npc_career_requested)
	var stations: Node3D = get_node_or_null("World/SeaStructures/rooftop_ranch/NpcStations") as Node3D
	var anchor_hub = preload("res://src/npc/npc_anchor_hub.gd").new()
	anchor_hub.name = "NpcAnchorHub"
	add_child(anchor_hub)
	anchor_hub.configure([stations,
		get_node_or_null("World/SeaStructures/tunnel_floor_01/StreetResidentStations"),
		get_node_or_null("World/SeaStructures/tunnel_floor_01/UpperResidentStations"),
		get_node_or_null("World/SeaStructures/floating_shop/Objects/NpcStations"),
		get_node_or_null("World/SeaStructures/neon_garden_quarter/Visual/GardenBridge/NpcStations"),
		# 霓虹花园屋顶：船员站在派生屋顶面上，不能复用花园桥那一个站点。
		get_node_or_null("World/SeaStructures/neon_garden_quarter/RoofNpcStations")])
	npc_world_presenter.configure(npc_service, anchor_hub, _npc_world_query, _on_npc_interaction_requested)
	npc_world_presenter.setup_gardener(stations)
	npc_world_presenter.setup_barista(get_node_or_null("World/SeaStructures/coffehouse/BaristaStand") as Marker3D,
		_coffehouse_world_query, _coffehouse_presence_allowed)
	if hud.dialogue == null:
		hud.dialogue = preload("res://src/ui/character_dialogue.gd").new()
		hud.add_child(hud.dialogue)
	npc_world_presenter.panel.set_dialogue_view(hud.dialogue)
	npc_world_presenter.panel.session.counter_query = _npc_counter_tip
	world_clock.changed.connect(_on_npc_clock_changed)
	_setup_garden_greetings()

func _setup_coffehouse() -> void:
	var facility := get_node_or_null("World/SeaStructures/coffehouse") as Node3D
	if facility == null: return
	coffehouse_gameplay = preload("res://src/interaction/coffehouse_gameplay.gd").new()
	coffehouse_gameplay.name = "CoffehouseGameplay"
	facility.add_child(coffehouse_gameplay)
	coffehouse_gameplay.bind(facility, npc_world_presenter.actor(coffehouse_gameplay.BARISTA_ID),
		actor_controller, hud.dialogue, _coffehouse_input_available,
		_coffehouse_world_query, _coffehouse_presence_allowed, world_clock)
	coffehouse_gameplay.modal_changed.connect(_on_npc_modal_changed)

func _coffehouse_world_query() -> Dictionary:
	var world := _npc_world_query()
	world.knows_barista = first_days.seen("barista") or ninth_picture.legacy_cafe()
	world.unread_ticket = (first_days.active() or ninth_picture.legacy_ticket()) and not world.knows_barista
	world.letter_reply = ninth_picture.cafe_line()
	return world

func _coffehouse_presence_allowed() -> bool:
	return not _title_active and not room_service.inside and not dive.active and not dive.switching

func _coffehouse_input_available() -> bool:
	if not journey.is_unlocked("coffeehouse"): return false
	return _surface_has_focus and _coffehouse_presence_allowed() and not get_tree().paused \
		and not input_blocked() and not building_controller.active

func _activate_coffee_action(action: Dictionary) -> void:
	if action.kind == "coffee_stand" and _on_home_stool():
		if input_blocked() or get_tree().paused: return
		if not actor_controller.stand_from_bar(): hud.toast("请先腾出起身的位置")
		interactor.require_release()
		if prompt != null: prompt.focus_changed(null)
		return
	if not journey.is_unlocked("coffeehouse"):
		hud.toast(journey.lock_reason("coffeehouse"))
		return
	if not _coffehouse_input_available(): return
	var result: Dictionary
	if action.kind == "coffee_stand":
		result = coffehouse_gameplay.stand()
	else:
		var spot: Node3D = action.get("node")
		if not is_instance_valid(spot): return
		result = spot.interact(interactor)
		if result.get("event") == "bar_seated" and _surface_movement_held():
			# 入座前按住的方向不能让角色下一帧直接起身。
			_boat_wait_for_neutral = true
	interactor.require_release()
	if result.has("blocked"): hud.toast(str(result.blocked))
	if prompt != null: prompt.focus_changed(null)

func _setup_workshop() -> void:
	workshop_host = WorkshopHostScript.new()
	workshop_host.name = "WorkshopHost"
	add_child(workshop_host)
	workshop_host.configure({
		"hud": hud,
		"parentNode": self,
		"can_open": _workshop_can_open,
		"before_open": _workshop_before_open,
		"after_close": _workshop_after_close})

func _workshop_can_open() -> String:
	if actor_controller.is_bar_seated(): return _stand_up_note()
	if _title_active: return "标题或开场流程进行中"
	if sleep_cycle != null and sleep_cycle.busy: return "睡觉过场进行中"
	if dive != null and (dive.active or dive.switching): return "潜水或地图切换进行中"
	if avatar_session != null and avatar_session.active(): return "角色档案编辑进行中"
	if hud != null and hud.narrative_active(): return "对话或新手引导进行中"
	if arrival_flow != null and arrival_flow.phase != "idle": return "登岸流程进行中"
	if room_service != null and room_service.inside: return "室内不能打开楼房工坊"
	if save_registry != null and save_registry.is_busy(): return "正在结算或恢复，请稍后再试"
	if building != null and building.busy(): return "建筑状态正在处理"
	if _npc_owned_modal(): return "请先关闭当前操作面板"
	return ""

func _workshop_before_open() -> void:
	_world_press = false
	_dragged = false
	actor_controller.cancel()
	interactor.require_release()
	interactor.active = false
	if hud != null:
		hud.close_card()
	if cam_panel != null: cam_panel.set_open(false)
	if grade != null: grade.set_open(false)
	if hover != null: hover.clear()
	if hud != null and hud.menu != null and hud.menu.active: hud.menu.close_menu()

func _workshop_after_close() -> void:
	_world_press = false
	if hud != null:
		hud.set_external_modal(_npc_owned_modal() or hud.menu.external_open(), false)

func _legacy_shop_snapshot() -> Dictionary:
	var view: Dictionary = shop_service.shop_snapshot("shop_general")
	var catalog: Array = []
	for row in view.get("products", []):
		catalog.append({"id":row.item, "crop":row.id, "count":0, "price":row.price, "max_buy":row.max_buy})
	return {"catalog":catalog, "coins":view.get("coins", 0), "display_name":view.get("display_name", "综合商店"), "caption":"种子、土壤与日常补给"}

func _legacy_shop_buy(product_id: String, amount: int) -> Dictionary:
	var result: Dictionary = shop_service.buy("shop_general", shop_service.product_for("shop_general", product_id), amount)
	if result.ok:
		result["event"] = "bought"
		result["message"] = "已购入 %s ×%d" % [result.label, amount]
	else: result["blocked"] = result.get("reason", "购买未完成")
	return result

func _on_npc_clock_changed(_snapshot: Dictionary) -> void:
	# High-frequency clock signals only publish context; NPC owns bounded schedule work.
	if npc_world_presenter != null: npc_world_presenter.notify_world(_npc_world_query())

func _npc_world_query() -> Dictionary:
	var snapshot: Dictionary = world_clock.query()
	snapshot["weather"] = weather_service.query().get("kind", "clear")
	return snapshot

func _npc_owned_modal() -> bool:
	if ship_cabin.is_open() or (dredge_view.is_inside_tree() and dredge_view.visible): return true
	if hold_panel.is_inside_tree() and hold_panel.visible: return true
	if ranch.modal_active(): return true
	if receiver.visible and receiver.is_inside_tree(): return true
	return (is_instance_valid(coffehouse_gameplay) and coffehouse_gameplay.is_talking()) or (npc_world_presenter != null and npc_world_presenter.is_modal()) or (shop_panel != null and shop_panel.is_open()) or (npc_career_panel != null and npc_career_panel.is_open()) or (_npc_previous_modal_query.is_valid() and _npc_previous_modal_query.call())

func _npc_close_modal() -> void:
	if hold_panel.visible: hold_panel.hide(); return
	if ship_cabin.is_open() or dredge_view.visible: _close_vessel_activity(); return
	if ranch.modal_active(): ranch.close_modal(); return
	if receiver.visible: receiver.close(); return
	if is_instance_valid(coffehouse_gameplay) and coffehouse_gameplay.is_talking(): coffehouse_gameplay.close_dialogue()
	elif shop_panel != null and shop_panel.is_open(): shop_panel.close()
	elif npc_career_panel != null and npc_career_panel.is_open(): npc_career_panel.close()
	elif npc_world_presenter != null and npc_world_presenter.is_modal(): npc_world_presenter.cancel_session()
	elif _npc_previous_modal_close.is_valid(): _npc_previous_modal_close.call()

func _npc_modal_input(event: InputEvent) -> bool:
	if hold_panel.visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE,KEY_O] or event.physical_keycode == KEY_O:
			hold_panel.hide()
			return true
	if hold_panel.visible: return false
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		if ship_cabin.is_open():
			if code in [KEY_U,KEY_ESCAPE]: ship_cabin.close_cabin()
			elif code == KEY_O: hold_panel.open_hold(Economy.ship.hold_snapshot())
			else: ship_cabin.handle_input(event)
			return true
		if dredge_view.visible:
			if code == KEY_ESCAPE: _finish_dredge()
			elif code in [KEY_E,KEY_SPACE]: _press_dredge()
			return true
	if ranch.modal_active(): return ranch.handle_input(event)
	if receiver.visible: return false # receiver owns its key events
	if event is InputEventKey and is_instance_valid(coffehouse_gameplay) and coffehouse_gameplay.is_talking():
		if _surface_movement_held(): _boat_wait_for_neutral = true
		return coffehouse_gameplay.handle_dialogue_key(event)
	if shop_panel != null and shop_panel.is_open(): return shop_panel.handle_input(event)
	if npc_career_panel != null and npc_career_panel.is_open(): return npc_career_panel.handle_input(event)
	if npc_world_presenter != null and npc_world_presenter.is_modal(): return npc_world_presenter.handle_input(event)
	return _npc_previous_modal_input.is_valid() and _npc_previous_modal_input.call(event)

func _npc_owned_modal_camera_query() -> bool:
	return (workshop_host != null and workshop_host.is_open()) or (_npc_previous_modal_camera_query.is_valid() and _npc_previous_modal_camera_query.call())

func _on_npc_modal_changed(active: bool) -> void:
	hud.set_external_modal(active or _npc_owned_modal() or hud.menu.external_open(), false)
	_world_press = false
	if active:
		hud.close_card()
		actor_controller.cancel()
		interactor.require_release()
		interactor.active = false
		if hover != null: hover.clear()

func _set_hud_close_visible(on: bool) -> void:
	if hud == null: return
	var button: Variant = hud.command_buttons.get("close")
	if button is Button: button.visible = on

## 商店是全屏图标面板，自己带右下圆键；打开期间收起 HUD 那一枚，
## 避免同一角落并排两枚关闭键（SEA-UI-R47 只留一枚可见关闭入口）。
func _on_shop_panel_opened(_shop_id: String) -> void:
	_on_npc_modal_changed(true)
	_set_hud_close_visible(false)

func _on_shop_panel_closed(_shop_id: String) -> void:
	_on_npc_modal_changed(false)
	_set_hud_close_visible(true)

func _setup_garden_greetings() -> void:
	var file := FileAccess.open(GARDEN_GREETINGS, FileAccess.READ)
	if file == null:
		push_warning("菜园桥招呼台词表读取失败：" + GARDEN_GREETINGS)
		return
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not data is Dictionary:
		push_warning("菜园桥招呼台词表格式不对：" + GARDEN_GREETINGS)
		return
	for row in data.get("npcs", []):
		if row is Dictionary and str(row.get("npc_id", "")) == Ticket.GARDENER:
			for line in row.get("lines", []):
				if str(line).strip_edges() != "":
					_garden_lines.append(str(line))
	if _garden_lines.is_empty():
		return
	_garden_bubble = preload("res://src/ui/speech_bubble.gd").new()
	_garden_bubble.name = "GardenSpeechBubble"
	hud.add_child(_garden_bubble)
	_garden_bubble.hide()


## 玩家在楼下的船上靠近霓虹花园时，楼顶种菜的豆豆抬头喊一句。
##
## 距离只算水平 XZ：她站在 28 米高的菜园桥上，用三维距离判定会让
## 船正好从楼底下经过时反而「太远」。
func _tick_garden_greeting(delta: float) -> void:
	if _garden_bubble == null or _garden_lines.is_empty():
		return
	if _title_active:
		return
	# 任何模态（对话、商店、职业面板）期间都不喊，别和正在进行的谈话打架。
	if npc_world_presenter == null or npc_world_presenter.is_modal():
		if _garden_bubble.is_speaking():
			_garden_bubble.dismiss()
		return
	if int(world_clock.day) == _garden_spoken_day:
		return
	_garden_probe_cooldown -= delta
	if _garden_probe_cooldown > 0.0:
		return
	_garden_probe_cooldown = 0.2
	var body = npc_world_presenter.actor(Ticket.GARDENER)
	if not is_instance_valid(body):
		return
	var traveler: Node3D = player if player != null else boat
	if not is_instance_valid(traveler):
		return
	var a: Vector3 = traveler.global_position
	var b: Vector3 = body.global_position
	if Vector2(a.x - b.x, a.z - b.z).length() > GARDEN_GREETING_RADIUS:
		return
	_garden_spoken_day = int(world_clock.day)
	var index := posmod(_garden_spoken_day - 1, _garden_lines.size())
	_garden_bubble.speak(str(_garden_lines[index]), body, cam, GARDEN_GREETING_HOLD)


func _npc_counter_tip(shop_id: String, npc_id: String) -> String:
	for shop in shop_service.shops():
		if shop.id == shop_id and shop.vendor_npc_id == npc_id: return npc_careers.counter_tip(shop)
	return ""

func _shop_feature(shop_id: String) -> String:
	return "shop_flower" if shop_id == "shop_flower" else "shop_general"

func _open_journey_shop(shop_id: String, npc_id := "") -> Dictionary:
	var feature := _shop_feature(shop_id)
	if not _journey_allows(feature): return {"ok": false, "reason": journey.lock_reason(feature)}
	if npc_id == "": return shop_panel.open_shop(shop_id)
	return shop_panel.open_shop(shop_id, npc_id)

func _on_npc_vendor_requested(npc_id: String, shop_id: String) -> void:
	var row: Dictionary = NpcCatalog.get_npc(npc_id)
	if shop_id.is_empty() or row.get("shop_id", "") != shop_id: return
	npc_world_presenter.cancel_session()
	if npc_career_panel != null: npc_career_panel.close()
	var opened: Dictionary = _open_journey_shop(shop_id, npc_id)
	if not opened.ok: hud.toast(opened.reason)

func _career_feature(action_id: String) -> String:
	match action_id:
		"ship": return "ship_upgrade"
		"salvage": return "salvage"
		"building": return "home_expand"
		"archive": return "archive"
	return ""

func _on_npc_career_requested(npc_id: String, action_id: String) -> void:
	var feature := _career_feature(action_id)
	if feature != "" and not _journey_allows(feature): return
	var result: Dictionary = npc_career_panel.open_service(npc_id, action_id)
	if result.ok: _on_npc_modal_changed(true)
	else: hud.toast(result.reason)

func _npc_career_command(action_id: String, command: Dictionary) -> Dictionary:
	if _title_active or get_tree().paused or save_registry.is_busy() or sleep_cycle.busy or dive.active:
		return {"ok":false, "reason":"现在不便办理，请稍后再试。"}
	var feature := _career_feature(action_id)
	if feature != "" and not journey.is_unlocked(feature):
		return {"ok": false, "reason": journey.lock_reason(feature)}
	if action_id == "archive" and not journey.is_unlocked("archive"):
		return {"ok": false, "reason": journey.lock_reason("archive")}
	if action_id == "salvage" and not journey.is_unlocked("salvage"):
		return {"ok": false, "reason": journey.lock_reason("salvage")}
	var result: Dictionary = npc_careers.execute(action_id, command, npc_career_panel.panel_snapshot(), _visit_destination)
	if result.ok and _autosave_on and command.id in ["upgrade_home", "upgrade_ship", "switch_vessel", "build_vessel", "repair_confirm", "sell_confirm"]: save_game("", true)
	return result

func _visit_destination(id: String, command: Dictionary) -> Dictionary:
	if id=="survey_cottage":
		var order: Dictionary=building.take_surveyor()
		if order.ok:
			npc_career_panel.close()
			hud.toast(order.message)
		return order
	npc_career_panel.close()
	var result := {"ok":true}
	match id:
		"shop_general", "shop_flower": result = _open_journey_shop(id)
		"open_plant": hud.open_tab("plant")
		"open_building": _on_click_command("craft")
		"replay_event":
			if not _journey_allows("archive"): return {"ok": false, "reason": journey.lock_reason("archive")}
			result = npc_world_presenter.read_archive(command.event_id)
			if result.get("ok", false): _complete_journey_task("archive")
		"open_events":
			if not _journey_allows("archive"): return {"ok": false, "reason": journey.lock_reason("archive")}
			result = npc_world_presenter.open_npc(command.npc_id)
			if result.ok: result = npc_world_presenter.panel.session.command("events")
		_: result = {"ok":false, "reason":"没有这项服务。"}
	if not result.ok: hud.toast(result.reason)
	return result

func _on_npc_interaction_requested(npc_id: String = "") -> Dictionary:
	# 无参调用是弱引用 ports 的命名门禁；有参通知只清世界输入，不再重复启动 NPC 业务。
	if not npc_id.is_empty():
		actor_controller.cancel()
		_world_press = false
		var resident = npc_world_presenter.actor(npc_id)
		if is_instance_valid(resident):
			npc_world_presenter.face_player(npc_id, player.global_position)
			var offset: Vector3 = resident.global_position - player.global_position
			if actor_controller.mode() == 0 and Vector2(offset.x, offset.z).length_squared() > 0.0001:
				player.rotation.y = atan2(offset.x, offset.z)
	return {
		"enabled": not _title_active and not _exhausted_rest and not actor_controller.climbing() and not actor_controller.is_bar_seated()
			and not room_controller.busy and (dive == null or not dive.active)
			and (building_controller == null or not building_controller.active)
			and not hud.is_panel_open() and not hud.menu.active and not hud.menu.external_open()
			and not hud.world_actions.is_open() and not hud.corner.expanded
			and not shop_panel.is_open() and not npc_career_panel.is_open(),
		"paused": get_tree().paused,
		"sleeping": sleep_cycle.busy,
		"player_indoors": room_service.inside,
		"dialogue_active": hud.narrative_active()
	}

func _keepsake_controls_available() -> bool:
	return _surface_has_focus and not get_tree().paused and not _title_active and not _exhausted_rest \
		and not workshop_host.is_open() and not sleep_cycle.busy and not room_controller.busy \
		and not dive.active and not dive.switching and not building_controller.active \
		and actor_controller.state_id() in ["ashore_idle", "strolling", "interacting"]

func _setup_keepsakes() -> void:
	keepsakes = KeepsakeService.new()
	keepsakes.name = "Keepsakes"
	keepsakes.room_query = func() -> bool: return room_service.inside
	keepsakes.register_use_action("read_clock", _read_collectible_clock)
	keepsakes.register_use_action("spin_globe", _spin_collectible_globe)
	keepsakes.carry_query = func() -> bool: return _keepsake_controls_available() and (not is_instance_valid(room_decoration) or not room_decoration.is_open())
	keepsakes.enabled_query = func() -> bool: return _keepsake_controls_available() and not input_blocked()
	keepsakes.release_query = func() -> bool: return actor_controller.state_id() == "ashore_idle"
	keepsakes.day_query = func() -> int: return int(world_clock.day)
	keepsakes.notify = func(text: String) -> void: hud.toast(text)
	keepsakes.sea_level = WATER_LEVEL
	keepsakes.configure(Economy.inventory, player, world_root, room)
	add_child(keepsakes)
	hud.keepsake_options = _keepsake_pocket_options
	hud.keepsake_command = _keepsake_pocket_command
	dive.keepsake_taken = keepsakes.dive_taken
	dive.keepsake_collect = keepsakes.collect_dive
	dive.keepsake_day = keepsakes.day_query
	dive.keepsake_held = keepsakes.held_id
	dive.keepsake_release = keepsakes.release_dive
	dive.keepsake_drops_query = keepsakes.dive_drops
	dive.keepsake_drops_commit = keepsakes.store_dive_drops
	# 潜水电包的丢弃/缺氧扣减只经 Inventory 唯一写入口，不建第二份库存。
	dive.bag_release_item = func(id: String, amount: int) -> bool: return Economy.inventory.remove(id, amount)

func _setup_room_decoration() -> void:
	if not is_instance_valid(room): return
	room_decoration = RoomDecoration.new()
	room_decoration.name = "RoomDecoration"
	add_child(room_decoration)
	var view := preload("res://src/ui/room_decoration_panel.gd").new()
	view.name = "RoomDecorationPanel"
	hud.mount_room_decoration_panel(view)
	room_decoration.configure(room, cam, view, {"available": _room_decoration_available,
		"items": keepsakes.decoration_items, "problem": keepsakes.decoration_problem,
		"commit": keepsakes.place_room_decoration, "reclaim": keepsakes.reclaim_room_decoration,
		"label": ItemDB.label, "notify": hud.toast})
	keepsakes.room_decoration_query = func() -> bool: return room_decoration.is_open() and _room_decoration_available()
	keepsakes.room_decoration_plan = room_decoration.placement_plan
	keepsakes.room_quick_place_plan = room_decoration.quick_placement_plan
	room_decoration.active_changed.connect(_on_room_decoration_changed)
	room_decoration.command_requested.connect(_on_click_command)
	room_controller.exited.connect(room_decoration.close)
	Economy.inventory.changed.connect(func(_id: String, _delta: int) -> void: room_decoration.catalog_changed())
	Economy.inventory.order_changed.connect(room_decoration.catalog_changed)
	# Chain into the same owned modal arbiter as the building, workshop and shop panels.
	var previous_query: Callable = hud.owned_modal_query
	var previous_close: Callable = hud.owned_modal_close
	var previous_input: Callable = hud.owned_modal_input
	var previous_camera: Callable = hud.owned_modal_camera_query
	hud.owned_modal_query = func() -> bool: return room_decoration.is_open() or (previous_query.is_valid() and previous_query.call())
	hud.owned_modal_close = func() -> void:
		if room_decoration.is_open(): room_decoration.close()
		elif previous_close.is_valid(): previous_close.call()
	hud.owned_modal_input = func(event: InputEvent) -> bool:
		return room_decoration.handle_key(event) if room_decoration.is_open() else (previous_input.is_valid() and previous_input.call(event))
	hud.owned_modal_camera_query = func() -> bool:
		return room_decoration.allows_camera() if room_decoration.is_open() else (previous_camera.is_valid() and previous_camera.call())

func _room_decoration_available() -> bool:
	return room_service.inside and _keepsake_controls_available() and not hud.narrative_active() \
		and actor_controller.state_id() in ["ashore_idle", "strolling"]

func _read_collectible_clock(_item_id: String, _body: RigidBody3D) -> Dictionary:
	return {"ok": true, "message": "现在是 · " + str(world_clock.query().text)}

## 只转球体：底座、半环和刚体都不动，也不写存档、不碰库存。
func _spin_collectible_globe(_item_id: String, body: RigidBody3D) -> Dictionary:
	if not is_instance_valid(body) or not bool(body.call("has_rotor")):
		return {"ok": false, "reason": "这个地球仪不能转动"}
	var running: Variant = body.get_meta("rotor_tween", null)
	if running is Tween and running.is_valid(): running.kill()
	if not Cozy.motion_enabled:
		body.call("spin", TAU)
		body.call("spin", 0.0)
		return {"ok": true, "message": "地球仪转过一圈"}
	var turn: Tween = body.create_tween()
	body.set_meta("rotor_tween", turn)
	turn.tween_method(func(angle: float) -> void:
		if is_instance_valid(body): body.call("spin", angle), 0.0, TAU, 1.25) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# 转满一圈后归零，纹理接缝不会跳；球体是球面，外观与 TAU 完全相同。
	turn.tween_callback(func() -> void:
		if is_instance_valid(body): body.call("spin", 0.0))
	return {"ok": true, "message": "地球仪转过一圈"}

func _on_room_decoration_changed(active: bool) -> void:
	_world_press = false
	_dragged = false
	if active:
		_cancel_pending_pick()
		_end_fishing()
		actor_controller.cancel()
		interactor.active = false
		if hover != null: hover.clear()
	else:
		_boat_wait_for_neutral = true
	interactor.require_release()
	hud.set_external_modal(hud.owned_modal_query.call() or hud.menu.external_open(), false)

func _keepsake_pocket_options(id: String) -> Array:
	if ItemDB.collectible_mount(id) != "right_hand": return []
	if keepsakes.held_id() != id:
		return [{"id": "keepsake_hold", "label": "拿在手上", "disabled": not _keepsake_controls_available()}]
	var options := []
	var action := keepsakes.held_action(id)
	if not action.is_empty():
		options.append({"id": "keepsake_use", "label": action.label, "disabled": not keepsakes.can_use_held(id)})
	options.append({"id": "keepsake_stow", "label": "收起手持物"})
	return options

func _keepsake_pocket_command(id: String, command: String) -> Dictionary:
	if command == "keepsake_stow" and not id.is_empty() and keepsakes.held_id() == id:
		keepsakes.stow()
		interactor.require_release()
		return {"ok": true, "message": "已收起收藏品"}
	if command == "keepsake_use":
		var used := keepsakes.use_held(id)
		if used.get("ok", false): interactor.require_release()
		return used
	if command != "keepsake_hold": return {"ok": false, "reason": "这项操作不可用"}
	var result := keepsakes.equip(id)
	if result.get("ok", false):
		interactor.require_release()
		var message := "手持：" + ItemDB.label(id)
		if ItemDB.collectible_can(id, "throw"): message += " · T 丢出"
		if room_service.inside and ItemDB.collectible_can(id, "place_room"): message += " · V 摆放"
		result.message = message
	return result

func _setup_ranch() -> void:
	add_child(ranch)
	ranch.configure(_zone_nodes.rooftop_ranch, hud, {
		"crop_access":journey.crop_access_reason,
		"grove_view":func():
			var at: Vector3 = player.global_position
			return Vector4(at.x,at.y,at.z,world_clock.seconds/3600.0),
		"day":func(): return world_clock.day,
		"allowed":func(): return journey.is_unlocked("ranch"),
		"craft":func(): return journey.is_unlocked("craft"),
		"at_desk":func(): return _land_reach_reason(_zone_nodes.rooftop_ranch.get_node("RepairPrompts/construction")) == "",
		"roof_ready":func(id: String):
			var row: Dictionary = building.row(id)
			return row.get("kind","") == "roof_flat_5x5" and row.left <= 0,
		"count":Economy.inventory.count, "can_add":Economy.inventory.can_add,
		"exchange":Economy.inventory.exchange}, Economy.farm.crop_definitions())
	hud.owned_modal_dim_query = func(): return ranch.panel.visible
	ranch.repaired.connect(_complete_journey_task.bind("ranch"))
	ranch.roots_set.connect(journey.found_in_attic)
	ranch.notice.connect(hud.toast)
	ranch.modal_changed.connect(func(active: bool):
		_on_npc_modal_changed(active)
		_set_hud_close_visible(not active or ranch.story.observing()))
	add_child(home_projects)
	home_projects.configure(building_controller, ranch, _zone_nodes.rooftop_ranch, Economy.fishery, {
		"unlocked":journey.is_unlocked, "count":Economy.inventory.count, "near":func(spot): return _land_reach_reason(spot) == "",
		"fish_spot":func(): return _fishery_harvest if Economy.fishery.unlocked else trade_board,
		"upgrade":func(): hud.open_aqua_upgrade(_upgrade_fishery),
		"collect":_harvest_fishery})
	save_registry.restored.connect(home_projects.refresh)
	world_clock.day_changed.connect(func(_day): home_projects.refresh())
	hud.ranch_query = ranch.card
	hud.ranch_letter_requested.connect(home_projects.read_letter)
	npc_world_presenter.ranch_requested.connect(ranch.greet)
	ranch.story.introduced.connect(_unlock_for_npc.bind("npc_xiaoman"))
	hud.gardener_letter_requested.connect(ranch.greet)
	journey.changed.connect(ranch.refresh)
	world_clock.day_changed.connect(ranch.new_day)

	add_child(festivals)
	festivals.configure(_zone_nodes.rooftop_ranch,_zone_nodes.zone1,water_node,world_clock,ranch.story,hud,_festival_available,ranch.service)
	save_registry.restored.connect(festivals.refresh)

func _festival_available() -> bool:
	return not _title_active and not sleep_cycle.busy and not dive.active and not dive.switching \
		and not room_service.inside and not room_controller.busy and not building_controller.active \
		and not get_tree().paused and not save_registry.is_restoring() and not ranch.modal_active()

func _setup_save_registry() -> void:
	save_registry.busy_query = func():
		# 登记和还权两笔保存都在 story 之外；床边和门前只是临时演出站位。
		return (arrival_flow != null and arrival_flow.phase == "story") or first_days.busy() \
			or ranch.busy() or dive.active or dive.switching or Economy.daily.is_settling() or Economy.is_busy() \
			or npc_service.is_busy() or npc_careers.is_busy() or tide_post.is_busy() or keepsake_repairs.is_busy() or props.is_busy() or keepsakes.is_busy() or sleep_cycle.busy \
			or room_controller.busy or _exhausted_rest or building.busy() or actor_controller.climbing()
	var schemas: Dictionary = preload("res://src/save/save_schema.gd").schemas()
	save_registry.register("profile",avatar_profile.to_dict,avatar_profile.from_dict,schemas.profile,avatar_profile.to_dict(),avatar_profile.validate_snapshot,[avatar_profile])
	save_registry.register("first_days",first_days.to_dict,first_days.from_dict,schemas.first_days,first_days.to_dict(),first_days.validate,[first_days])
	save_registry.register("tide_post", tide_post.to_dict, tide_post.from_dict, schemas.tide_post,
		tide_post.to_dict(), tide_post.validate, [tide_post])
	if is_instance_valid(coffehouse_gameplay):
		save_registry.register("cafe", coffehouse_gameplay.story_progress, coffehouse_gameplay.restore_stories,
			schemas.cafe, {"next_story": 0})
	save_registry.register("progress", journey.to_dict, journey.from_dict, schemas.progress,
		preload("res://src/goals/journey_progress.gd").fresh(), journey.validate, [journey])
	save_registry.register("ninth_picture", ninth_picture.to_dict, ninth_picture.from_dict, schemas.ninth_picture,
		ninth_picture.to_dict(), ninth_picture.validate, [ninth_picture])
	save_registry.snapshot_validator = _validate_building_world
	save_registry.register("building",building.to_dict,_restore_building,schemas.building,building.to_dict(),building.validate_layout_snapshot,[building])
	var owners := {"economy":Economy,"gather":gather,"pickups":props,"dive":dive,"salvage":Economy.salvage,"time":world_clock,"weather":weather_service}
	for id in owners:
		var owner = owners[id]
		var sources: Array = owner.snapshot_event_sources() if owner.has_method("snapshot_event_sources") else [owner]
		var validator: Callable = Callable(self, "_validate_dive_snapshot") if id == "dive" else Callable()
		save_registry.register(id,owner.to_dict,owner.from_dict,schemas[id],owner.to_dict(),validator,sources)
	# The shoot depends on the restored calendar. The deck must exist before placing the actor.
	save_registry.register("festivals",festivals.events.to_dict,festivals.events.from_dict,schemas.festivals,{})
	save_registry.register("ranch", ranch.service.to_dict, ranch.restore, schemas.ranch,
		ranch.Service.empty(), Callable(), [ranch.service])
	save_registry.register("game",capture_world_state,restore_world_state,schemas.game,capture_world_state(),Callable(),[GameState])
	save_registry.register("room",room_service.to_dict,room_service.from_dict,schemas.room,room_service.to_dict(),room_service.validate_snapshot,[room_service])
	save_registry.register("npc",npc_service.to_dict,npc_service.from_dict,schemas.npc,npc_service.to_dict(),npc_service.validate_snapshot,[npc_service])
	save_registry.register("keepsakes", keepsakes.to_dict, keepsakes.from_dict, schemas.keepsakes,
		KeepsakeSnapshot.empty(), KeepsakeSnapshot.validate, [keepsakes])
	save_registry.restored.connect(_after_restore)

func capture_world_state() -> Dictionary:
	# 在屋里存档：世界位置记成太阳房门口的落点。室内状态（床的摆放、在屋里）
	# 由 room 模块自己记，读档时先按门口恢复世界，再进屋里。
	if room_service.inside:
		var door_pose: Vector3 = room_controller.exit_position
		var parked := boat.position
		return {"zone":"zone1","landing":"main","mode":0,"far_sea":GameState.far_sea_unlocked,
			"boat":[parked.x,parked.y,parked.z,boat.rotation.y],
			"player":[door_pose.x,door_pose.y,door_pose.z]}
	var p := player.global_position
	if actor_controller.is_bar_seated(): p = actor_controller.bar_standing_feet()
	var b := boat.position
	return {"zone":GameState.current_zone,"landing":GameState.landing_id,"mode":actor_controller.mode(),"far_sea":GameState.far_sea_unlocked,"boat":[b.x,b.y,b.z,boat.rotation.y],"player":[p.x,p.y,p.z] if actor_controller.mode()==0 else []}

func restore_world_state(data: Dictionary) -> void:
	_stop_homeward()
	_cancel_exhausted_rest()
	room_controller.cancel_transition()
	if quick_tools != null: quick_tools.close(true)
	data = data.duplicate(true)
	# Economy is already applied while owner signals are blocked. Build its
	# matching support before restoring the actor onto the upgraded shore.
	_on_fishery_changed()
	if Scope.minimal() and not Scope.zone_enabled(str(data.get("zone","zone1"))):
		data.merge({"zone":"zone1","landing":"main","mode":1,"boat":[],"player":[]},true)
	_cancel_pending_pick()
	_end_fishing()
	actor_controller.cancel()
	GameState.far_sea_unlocked = bool(data.get("far_sea",false))
	var zone_id := str(data.get("zone","zone1"))
	if not _zone_nodes.has(zone_id): zone_id="zone1"
	GameState.landing_id = str(data.get("landing","main"))
	var catalog = preload("res://src/building/building_catalog.gd")
	var retired_berth := false
	if building_access!=null and building_access.is_dynamic(GameState.landing_id) and building_access.landing_data(GameState.landing_id).is_empty():
		GameState.landing_id="main"
		retired_berth = true
	if zone_id == "rooftop_ranch":
		data = _zone_nodes.rooftop_ranch.relocate_v016(data)
	var pose: Array = data.get("boat",[])
	if zone_id == "zone5" and GameState.landing_id == "main" and pose.size() == 4:
		var park := _zone_nodes.zone5.landing_point("main").get_node("BoatPark") as Marker3D
		retired_berth = retired_berth or Vector2(pose[0], pose[2]).distance_to(Vector2(park.global_position.x, park.global_position.z)) > 0.25
		if _is_retired_workshop_park(pose): pose = []
	if retired_berth and zone_id == "zone5" and int(data.get("mode",1)) == GameState.Mode.ASHORE:
		var previous: Array = data.get("player", [])
		if previous.size() == 3:
			var previous_feet := Vector3(previous[0], previous[1], previous[2])
			if catalog.was_on_previous_starter(previous_feet) and not building_world.contains_saved(previous_feet, building.layout()):
				var shifted: Vector3 = previous_feet + catalog.STARTER_MOVE
				data.player = [shifted.x, shifted.y, shifted.z]
	if retired_berth and zone_id == "zone5" and int(data.get("mode",1)) == GameState.Mode.ASHORE:
		# A legacy platform-edge landing cannot board the saved boat. Return
		# the vessel to the initial berth if the player stood on connected ground.
		var player_pose: Array = data.get("player", [])
		if player_pose.size() == 3:
			var feet := Vector3(player_pose[0], player_pose[1], player_pose[2])
			var starter: Node3D = _zone_nodes.zone5.landing_point("main")
			var space = preload("res://src/building/building_space.gd")
			var walk: Array = building_world.area.rects
			var groups: Array = space.components(walk)
			var a: Vector3 = feet - catalog.ORIGIN
			var b: Vector3 = starter.global_position - catalog.ORIGIN
			var linked: bool = absf(a.y) < 0.25 and not space.intersect_ids(
				space.point_components(walk, groups, Vector2(a.x,a.z)),
				space.point_components(walk, groups, Vector2(b.x,b.z))).is_empty()
			if linked or not _zone_nodes.zone5.ground_space.native_route(feet, starter.global_position).is_empty():
				pose = []
			else:
				# A formerly berthless island has no return route after this upgrade.
				data.mode = GameState.Mode.ON_BOAT
	if pose.size()==4: boat.place_at(Vector3(pose[0],pose[1],pose[2]),pose[3])
	else:
		var landing: Dictionary = Zones.landing(zone_id,"main")
		var target := _landing_pose(landing,Economy.ship.active_id)
		if target.is_finite(): boat.place_at(target,landing.boatYaw)
		elif Economy.ship.active_id not in ["storm","cargo"]:
			boat.place_at(Vector3(landing.boatPark[0],WATER_LEVEL,landing.boatPark[2]),landing.boatYaw)
	var saved_player: Array = data.get("player",[])
	if int(data.get("mode",1)) == GameState.Mode.ASHORE and saved_player.size()==3:
		var saved_point := Vector3(saved_player[0],saved_player[1],saved_player[2])
		var support := _berth_transfer.safe_feet(player, saved_point, 0.45, 0.45)
		var site: Node3D = _zone_nodes.get(zone_id)
		if not support.is_finite() and site != null and site.has_method("restored_footing"):
			support = site.restored_footing(saved_point, player)
			if not support.is_finite():
				data.mode = GameState.Mode.ON_BOAT
		if support.is_finite():
			data.player = [support.x,support.y,support.z]
	actor_controller.restore_pose(data)
	GameState.enter_zone(zone_id)

func _after_restore() -> void:
	_mail_day = 0
	if receiver.visible: receiver.close()
	_tracked_neighbor = ""
	_new_greeting = ""
	_guide.hide()
	_first_note.reset()
	_note_refresh = 0.0
	if is_instance_valid(room_decoration): room_decoration.close()
	for id: String in building.take_introduced_planters():
		Economy.farm.restore_retired_workshop_crop("dynamic/" + id)
	player.apply_avatar(avatar_profile.query())
	props.sync_population(world_clock.query(),boat.position)
	if Scope.minimal(): Economy.daily.observe(world_clock.query())
	Economy.fishery.observe(world_clock.query())
	Economy.sunroom.set_calendar_day(int(world_clock.day))
	Economy.publish_restored()
	# NPC movement/visual refresh is intentionally deferred until the world has restored.
	ranch.close_modal()
	if shop_panel != null: shop_panel.close()
	if npc_career_panel != null: npc_career_panel.close()
	if npc_world_presenter != null: npc_world_presenter.refresh_after_restore()
	if is_instance_valid(coffehouse_gameplay): coffehouse_gameplay.refresh_after_restore()
	_sync_zone_levels()
	cam.restore_follow(_surface_camera_subject())
	markers.set_highlight(GameState.current_zone)
	if room_service.inside:
		# 读档时已经在屋里的人：直接把世界收起来、把机位搬进房间，不再播第二次过场。
		room_controller.resync_inside()
	else:
		# 反向：在屋里读了一份「屋外存下的档」，`inside` 已经变回 false，
		# 室外内容仍处于进屋时的隐藏状态；在这里恢复。
		room_controller.resync_outside()
	hud.refresh_after_restore()
	_after_journey_changed()
	_sync_restored_consumers()
	# 所有 owner 和投影恢复完毕才续接，不在 Energy.from_dict 重放 exhausted。
	if Economy.energy.is_empty(): _on_energy_exhausted()

## 只刷新表现消费者，不重发 clock.changed / weather.changed 触发经营结算。
func _sync_restored_consumers() -> void:
	weather_service.set_region(_weather_source(), true)
	var clock: Dictionary = world_clock.query()
	var weather: Dictionary = weather_service.query()
	if weather_view != null: _present_sea_weather(clock, weather, 0.0)
	if bird_root != null: bird_root.set_hour(float(clock.hour))
	for node in find_children("*", "Node", true, false):
		if node.get_script() == GullGroupScript:
			if node.get_parent() == null or node.get_parent().get_script() != GullGroupScript:
				node.set_hour(float(clock.hour))
		elif node.get_script() == GullFlockScript and (node.get_parent() == null or node.get_parent().get_script() != GullGroupScript):
			node.set_hour(float(clock.hour))
	if daylight_rig != null:
		daylight_rig.set_scene_context(clock.season, str(weather.kind))
		daylight_rig.apply(float(clock.hour))
	if _calendar_label != null: _calendar_label.text = str(clock.text) + " · " + str(weather.label)


func resume_after_dive_map() -> void:
	# Exit-tree cleanup for projections/editors is real, so restore only those ports
	# and projections; do not rerun Main._ready or load/reset any player snapshot.
	for zone in _zone_nodes.values():
		if zone.ground_space != null: zone.ground_space.configure(zone.walk_areas)
	npc_career_panel.resume()
	avatar_session.save = func(): return save_game("",true)
	arrival_flow.place_at_dock = _place_new_traveler
	arrival_flow.release_title_camera = func(): title_camera.finish(cam)
	if npc_world_presenter != null:
		npc_world_presenter.sync_world(_npc_world_query())
	get_tree().call_group("dive_resume_listener","resume_after_map_switch")

func _exit_tree() -> void:
	if get_meta("dive_map_suspended",false): return
	_cancel_exhausted_rest()
	if dive != null: dive.dispose()
	if npc_service != null: npc_service.dispose()
	if npc_career_panel != null: npc_career_panel.dispose()
	actor_controller.ports.clear()
	save_registry.clear()
	navigation.shape_query = Callable()

func validate_world_state(data: Dictionary, layout: Variant = null, fishery_state: Variant = null, repairs: Array = [], grove_stage := 0, saved_vessel := "") -> String:
	if data.get("zone") == "rooftop_ranch" and _zone_nodes.has("rooftop_ranch"):
		data = _zone_nodes.rooftop_ranch.relocate_v016(data)
	var landing: String=str(data.get("landing","main"))
	if building_access!=null and building_access.is_dynamic(landing):
		if str(data.get("zone",""))!="zone5":
			return "Saved constructed landing is invalid"
		var rows: Array = building.query() if layout == null else layout
		if not building_access.has_berth(landing, rows):
			var parts := landing.split(":")
			var catalog = preload("res://src/building/building_catalog.gd")
			if parts.size() != 3 or parts[2] not in ["0", "1", "2", "3"] or not rows.any(func(row): return row.id == parts[1] and row.left <= 0 and catalog.is_platform(row.kind) and catalog.same_level(catalog.elevation(row), 0.0)):
				return "Saved constructed landing is invalid"
	var pos: Array = data.get("player",[])
	if int(data.get("mode",1))==0 and pos.size()==3:
		var zone_id := str(data.get("zone","zone1"))
		if not _zone_nodes.has(zone_id): return "Unknown saved zone"
		var point := Vector3(pos[0],pos[1],pos[2])
		var supported := _berth_transfer.safe_feet(player, point, 0.45, 0.45).is_finite()
		# Restore validates before the saved build and upgrade are instantiated.
		if not supported and zone_id == "zone5" and layout != null and layout != building.query():
			supported = building_world.contains_saved(point, preload("res://src/building/building_catalog.gd").starter_rows() + layout)
		if not supported and zone_id == "zone5" and landing == "main" and layout != null:
			var old_park: Array = data.get("boat", [])
			supported = old_park.size() == 4 and _is_retired_workshop_park(old_park) and preload("res://src/building/building_catalog.gd").was_on_previous_starter(point)
		if not supported and zone_id == "rooftop_ranch":
			supported = _zone_nodes.rooftop_ranch.supports_saved(point, repairs) \
				or (grove_stage>0 and ranch.garden.deck.supports_saved(point))
		if not supported and zone_id == "zone1" and _fishery_visual != null and fishery_state != null and bool(fishery_state) != Economy.fishery.unlocked:
			supported = _fishery_visual.supports(point, bool(fishery_state))
		if not supported: return "Saved player is outside walkable ground"
	var pose: Array = data.get("boat",[])
	if pose.size() == 4:
		var hull_pose := Transform3D(Basis(Vector3.UP, pose[3]), Vector3(pose[0], WATER_LEVEL, pose[2]))
		if not _fit.fits(hull_pose, saved_vessel if saved_vessel != "" else Economy.ship.active_id):
			var retired_park := str(data.get("zone","")) == "zone5" and landing == "main" and _is_retired_workshop_park(pose)
			if not retired_park: return "Saved boat intersects a structure"
	return ""

static func _is_retired_workshop_park(pose: Array) -> bool:
	var center := Vector2(pose[0], pose[2])
	return center.distance_to(Vector2(16.42,15.91)) < 0.25 or center.distance_to(Vector2(17.725,27.725)) < 0.25

## 场景设施被手工搬走后，旧档保存的站位会落在「已经搬走的地面」上。
## 这是场景改动造成的姿态失效，不是进度损坏：只把角色/船迁回同区现存泊位，
## 其他模块原样保留；迁移后仍由注册表完整校验，其他失败原因不在此放行。
const POSE_ERRORS := ["Saved player is outside walkable ground", "Saved boat intersects a structure"]

func _repair_world_pose(snapshot: Dictionary, error: String) -> Dictionary:
	if not POSE_ERRORS.has(error): return {"ok": false, "changed": false}
	if not snapshot.get("game") is Dictionary: return {"ok": false, "changed": false}
	var game: Dictionary = snapshot["game"]
	var zone: Variant = _zone_nodes.get(str(game.get("zone", "zone1")))
	if zone == null: return {"ok": false, "changed": false}
	var points: Array = zone.landing_points()
	if points.is_empty(): return {"ok": false, "changed": false}
	var notes: Array = []
	var preferred := str(game.get("landing", "main"))
	var boat_moved := false
	# 岸上：脚下必须有实体支撑。船上模式 player 本来就是空的，不参与。
	if int(game.get("mode", 1)) == 0:
		var saved: Array = game.get("player", [])
		var supported := saved.size() == 3 and _berth_transfer.safe_feet(player,
			Vector3(saved[0], saved[1], saved[2]), 0.45, 0.45).is_finite()
		if not supported:
			var stand_point: Node3D = _repair_landing(points, preferred, false)
			if stand_point == null: return {"ok": false, "changed": false}
			var stand: Vector3 = stand_point.stand_position()
			game.player = [stand.x, stand.y, stand.z]
			game.landing = str(stand_point.landing_id)
			notes.append("角色已移到「%s」安全落脚点" % str(stand_point.landing_label))
			# 泊位随设施一起移动：人搬回新码头，船必须停在同一个泊位，
			# 否则船会留在旧位置、与角色隔着一整段水面。
			var parked: Array = game.get("boat", [])
			if parked.size() == 4:
				var berth: Dictionary = stand_point.data()
				var berthing := _landing_pose(berth,_fit.saved_id(snapshot))
				if berthing.is_finite():
					game.boat = [berthing.x, berthing.y, berthing.z, berth.boatYaw]
					boat_moved = true
	# 船：船壳不能压在岸或结构里。
	var pose: Array = game.get("boat", [])
	if pose.size() == 4 and not boat_moved:
		var hull := Transform3D(Basis(Vector3.UP, float(pose[3])), Vector3(pose[0], WATER_LEVEL, pose[2]))
		if not _fit.fits(hull, _fit.saved_id(snapshot)):
			var park_point: Node3D = _repair_landing(points, str(game.get("landing", preferred)), true, _fit.saved_id(snapshot))
			if park_point == null: return {"ok": false, "changed": false}
			var park: Dictionary = park_point.data()
			var adjusted := _landing_pose(park,_fit.saved_id(snapshot))
			game.boat = [adjusted.x, adjusted.y, adjusted.z, park.boatYaw]
			notes.append("船已回到「%s」泊位" % str(park_point.landing_label))
	if notes.is_empty(): return {"ok": false, "changed": false}
	return {"ok": true, "changed": true, "note": "；".join(notes)}

func _landing_pose(data: Dictionary, id: String) -> Vector3:
	var park := Vector3(data.boatPark[0], WATER_LEVEL, data.boatPark[2])
	return _fit.mooring(Transform3D(Basis(Vector3.UP, float(data.boatYaw)),park),id)

## 优先用存档里原来的泊位 ID；它不存在或自身不安全时，用同区第一个真正能站/能停的泊位。
func _repair_landing(points: Array, preferred_id: String, for_boat: bool, saved_vessel := "") -> Node3D:
	var fallback: Node3D = null
	for point in points:
		if not point is Node3D: continue
		if for_boat:
			var data: Dictionary = point.data()
			if not _landing_pose(data,saved_vessel if saved_vessel != "" else Economy.ship.active_id).is_finite(): continue
		elif not _berth_transfer.safe_feet(player, point.stand_position(), 0.45, 0.45).is_finite():
			continue
		if str(point.landing_id) == preferred_id: return point
		if fallback == null: fallback = point
	return fallback

func _apply_play_scope() -> void:
	if not Scope.minimal(): return
	for id in _zone_nodes:
		if not Scope.zone_enabled(id):
			_zone_nodes[id].hide()
			_zone_nodes[id].process_mode = Node.PROCESS_MODE_DISABLED
	var distant := environment.get_node_or_null("StaticBatch")
	if distant: distant.hide()
	# 只关掉「本范围里没有入口」的两个场：建造牌（建造命令已禁用）与打捞绞盘。
	#
	# 采集点**不能**跟着一起藏。2026-11-06 之前的写法是
	#   for field in [gather, build_field, salvage_winch]: field.hide()
	#   for node in group("interactable"): if not visible: remove_from_group(...)
	# 结果 10 个采集点在默认范围里全部隐藏并永久离组 —— 键盘和鼠标都聚不到焦，
	# 「海边的贝壳/木料采不了」就是这个。而且离组是单向的，读档/回场景也救不回来。
	# 现在：采集点按所属区块启停，交给可见性判断；离组那一步整段删掉
	# （Interactor 与 HoverCard 本来就会跳过不可见节点）。
	for field in [build_field,salvage_winch]:
		field.hide()
		field.process_mode = Node.PROCESS_MODE_DISABLED
	_apply_gather_scope()
	# Camera remains locked; P is an available lighting/debug tool in this scope.
	cam_panel.process_mode = Node.PROCESS_MODE_DISABLED


## 采集点按所属区块启停（SEA-GATHER-R05）。
##
## 判据是「这个点所在的区块在当前范围里开着吗」，不是「整个场要不要藏」：
## 最小范围仍有 zone1 / zone2 / zone5，那三处的贝壳木料本来就是要采的。
## 未启用区块（zone3/zone4）的点随区块一起隐藏，避免站在启用区块里还能
## 看见隔壁关闭区块的采集物。
func _apply_gather_scope() -> void:
	if gather == null: return
	gather.visible = true
	gather.process_mode = Node.PROCESS_MODE_INHERIT
	for spot in gather.spots:
		if not is_instance_valid(spot): continue
		var zone_id := str(spot.get_meta("zone", ""))
		var on := zone_id == "" or not Scope.minimal() or Scope.zone_enabled(zone_id)
		spot.visible = on
		if on and not spot.is_in_group("interactable"):
			spot.add_to_group("interactable")

func _begin_title() -> void:
	# 从屋里回到标题（重置存档等）：先恢复室外内容的显隐。
	if room_service != null and room_controller != null:
		if bool(room_service.inside):
			room_controller.exit(true)
		else:
			room_controller.resync_outside()
	if is_instance_valid(sleep_curtain): sleep_curtain.cancel_blank()
	_suspend_for_avatar_or_title()
	title_camera.begin(cam)
	start_screen = preload("res://src/ui/start_screen.gd").new()
	start_screen.name = "StartScreen"
	add_child(start_screen)
	start_screen.start_requested.connect(_enter_game)

func _suspend_for_avatar_or_title() -> void:
	if is_instance_valid(room_decoration): room_decoration.close()
	interactor.discard_stop_press()
	_title_active = true
	if is_instance_valid(coffehouse_gameplay): coffehouse_gameplay.suspend()
	daylight_rig.apply(world_clock.query().hour)
	(_sunroom_facility("RoomDoor") as Node3D).hide() if _sunroom_facility("RoomDoor") != null else null
	_title_economy_ticking = Economy.ticking
	Economy.ticking = false
	interactor.active = false
	for node in find_children("*","CanvasLayer",true,false):
		# The shared black iris stays alive on top of the title so game entry
		# can close/open it; it is hidden while idle.
		if node == sleep_curtain: continue
		_title_layers.append({"node":node,"visible":node.visible,"process_mode":node.process_mode})
		node.hide()
		node.process_mode = Node.PROCESS_MODE_DISABLED
	_title_props = {"visible":props.visible,"process_mode":props.process_mode}
	props.hide()
	props.process_mode = Node.PROCESS_MODE_DISABLED

var _entering_game := false

func _enter_game() -> void:
	if not _title_active or _entering_game: return
	if avatar_session.active() or arrival_flow.phase != "idle": return
	_entering_game = true
	if is_instance_valid(start_screen): start_screen.process_mode = Node.PROCESS_MODE_DISABLED
	# Enter with the shared black iris (no camera-move transition): the circle
	# closes over the title, the destination is switched under black, then the
	# circle opens onto the new screen.
	var use_iris := is_instance_valid(sleep_curtain) and sleep_curtain.has_method("cover_blank")
	if use_iris:
		await sleep_curtain.cover_blank()
	var fresh_creation: bool = not _save_protected and not bool(avatar_profile.query().completed)
	var pending_story: bool = not _save_protected and first_days.story_pending() and bool(avatar_profile.query().completed)
	if is_instance_valid(start_screen):
		start_screen.hide()
		start_screen.process_mode = Node.PROCESS_MODE_DISABLED
	if fresh_creation:
		# arrival_flow.begin() calls release_title_camera (restores camera) and
		# starts the standalone creation stage with no camera-move tween.
		arrival_flow.begin(cam)
	elif pending_story:
		title_camera.finish(cam)
		_place_new_traveler()
		arrival_flow.play_story()
	else:
		title_camera.finish(cam)
		_resume_after_avatar_or_title()
	if use_iris:
		await sleep_curtain.uncover_blank()
	if fresh_creation:
		# The editor appears once the circle is fully open; phase becomes editing
		# only then, so real mouse/key input cannot land while the iris is visible.
		arrival_flow.reveal_editor()
	_entering_game = false

func _resume_after_avatar_or_title() -> void:
	for entry in _title_layers:
		if not is_instance_valid(entry.node): continue
		entry.node.visible = entry.visible
		entry.node.process_mode = entry.process_mode
	_title_layers.clear()
	props.visible = _title_props.visible
	props.process_mode = _title_props.process_mode
	_title_props.clear()
	_title_active = false
	if is_instance_valid(coffehouse_gameplay): coffehouse_gameplay.resume_presence()
	(_sunroom_facility("RoomDoor") as Node3D).show() if _sunroom_facility("RoomDoor") != null else null
	daylight_rig.apply(world_clock.query().hour)
	Economy.ticking = _title_economy_ticking
	if is_instance_valid(start_screen): start_screen.queue_free()
	start_screen = null

func _setup_avatar() -> void:
	avatar_profile.changed.connect(func(): player.apply_avatar(avatar_profile.query()))
	avatar_session=preload("res://src/avatar/avatar_session.gd").new()
	avatar_session.name="AvatarSession"
	avatar_session.profile=avatar_profile; avatar_session.player=player; avatar_session.camera=cam
	avatar_session.save=func(): return save_game("",true)
	avatar_session.stage_world=Callable(self,"_set_creation_world_hidden")
	avatar_session.curtain=sleep_curtain
	add_child(avatar_session)
	avatar_session.first_save = func(save: Callable) -> Dictionary:
		var before_journey: Dictionary = journey.to_dict()
		journey.begin_new_journey()
		var result: Dictionary = first_days.commit_traveler(save)
		if not result.get("ok", false): journey.from_dict(before_journey)
		return result
	avatar_session.finished.connect(func(saved: bool):
		if avatar_session.first_creation: return
		_resume_after_avatar_or_title()
		if saved: hud.toast("已保存你的新模样，%s。" % avatar_profile.query().name, 4.0))
	arrival_flow=preload("res://src/onboarding/arrival_flow.gd").new()
	arrival_flow.name="ArrivalFlow"; arrival_flow.session=avatar_session
	arrival_flow.dialogue = hud.dialogue
	arrival_flow.rooms = room_controller
	arrival_flow.cabin = sunroom_surface
	arrival_flow.flock = bird_root
	arrival_flow.finished.connect(_finish_homecoming)
	arrival_flow.release_title_camera=func(): title_camera.finish(cam)
	arrival_flow.place_at_dock=_place_new_traveler
	add_child(arrival_flow)

## First-creation studio isolation: suspend visible live-world nodes while the
## standalone backdrop is shown and restore their exact visible/process state.
## Only presentation is touched; gameplay state, clock and save stay untouched.
var _creation_hidden_world: Array = []

func _set_creation_world_hidden(hidden: bool) -> void:
	if hidden:
		if not _creation_hidden_world.is_empty(): return
		if world_root != null:
			for child in world_root.get_children():
				if child.name in ["Interior","VegetationWind"]: continue
				if child is Node3D or child is CanvasLayer:
					_creation_hidden_world.append({"node":child,"visible":child.visible,"process":child.process_mode})
					child.visible = false
		for child in get_children():
			if child is not Node3D or child == cam or child == player or child == world_root: continue
			if child == player or child.is_ancestor_of(player): continue
			_creation_hidden_world.append({"node":child,"visible":child.visible,"process":child.process_mode})
			child.visible = false
	else:
		for entry in _creation_hidden_world:
			var node = entry.node
			if is_instance_valid(node):
				node.visible = bool(entry.visible)
				node.process_mode = int(entry.process)
		_creation_hidden_world.clear()

func _place_new_traveler() -> void:
	var landing = _zone_nodes.zone1.landing_point("main")
	var arrival := landing.get_node("Arrival") as Marker3D
	var pos := arrival.global_position
	actor_controller.restore_pose({"mode":0,"player":[pos.x,pos.y,pos.z]})
	player.global_rotation = arrival.global_rotation
	GameState.landing_id="main"; GameState.enter_zone("zone1")
	cam.restore_follow(player); cam.apply_pose()

func _finish_homecoming() -> void:
	first_days.begin_life()
	_resume_after_avatar_or_title()
	_boat_wait_for_neutral = _surface_movement_held()
	if Input.is_action_pressed("interact"): interactor.require_release()
	_world_press = false
	if _autosave_on and not avatar_session.save.call().get("ok", false):
		hud.toast("开场进度没能保存。旅人档案还在，请稍后再存一次。", 5.0)

func _setup_post() -> void:
	tide_post.configure(Economy.inventory, func(): return world_clock.day, func(): return Economy.construction.site_level("home_cabin"))
	dive.gear_query = tide_post.level
	dive.transition_completed.connect(func(kind):
		if kind == "dive": tide_post.equip())
	dive.catch_returned.connect(tide_post.landed)
	npc_service.first_conversation_finished.connect(tide_post.greeted)
	if is_instance_valid(coffehouse_gameplay): coffehouse_gameplay.conversation_finished.connect(tide_post.greeted.bind("cafe"))
	Economy.farm.planted.connect(tide_post.planted)
	Economy.farm.harvested.connect(tide_post.harvested)
	Economy.daily.settled.connect(tide_post.settled)
	npc_careers.keepsake_sold.connect(tide_post.sold)
	npc_careers.keepsake_sold.connect(ninth_picture.sold)
	keepsakes.room_item_placed.connect(tide_post.placed)
	mail_key.set_meta("cozy_skip",true)
	mail_key.focus_mode = Control.FOCUS_NONE
	mail_key.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mail_key.add_theme_font_override("font", CozyUI.ui_font())
	mail_key.add_theme_font_size_override("font_size", 18)
	for state in ["normal", "hover", "pressed"]:
		mail_key.add_theme_stylebox_override(state, CozyUI.surface(Color("234a46ee") if state == "normal" else Color("32655e"), 9))
		mail_key.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color",Color("e0f7bd"))
	mail_key.hide()
	hud.add_child(mail_key)
	mail_key.pressed.connect(_open_receiver)
	hud.add_child(receiver)
	receiver.hide()
	receiver.requested.connect(_mail_command)
	receiver.closed.connect(func():
		_on_npc_modal_changed(false)
		_set_hud_close_visible(true))

func _tick_post() -> void:
	if _mail_day != world_clock.day and not first_days.story_pending():
		_mail_day = world_clock.day
		tide_post.reminders(first_days.active(), first_days.seen("plant"), _ticket_snapshot().count > 0, first_days.seen("harvest"))
		if receiver.visible: receiver.refresh(tide_post.rows())
	mail_key.visible = not input_blocked() and not dive.active and not building_controller.active and not _fishing_engaged and not actor_controller.is_bar_seated()
	if not mail_key.visible: return
	var count: int = tide_post.unread()
	var caption := " L  收件箱" + ("  ·  %d " % count if count else " ")
	if mail_key.text != caption:
		mail_key.text = caption
		mail_key.reset_size()
	mail_key.position = Vector2(24, hud.corner.status.position.y - mail_key.size.y - 8)

func _open_receiver() -> void:
	if input_blocked() or dive.active or first_days.story_pending() or building_controller.active or _fishing_engaged or actor_controller.is_bar_seated(): return
	if is_instance_valid(room_decoration) and room_decoration.is_open(): return
	mail_key.hide()
	receiver.open(tide_post.rows())
	_on_npc_modal_changed(true)
	_set_hud_close_visible(false)

func _mail_command(command: String) -> void:
	if not receiver.visible or _title_active or dive.active or get_tree().paused or save_registry.is_busy(): return
	var result: Dictionary = tide_post.act(command)
	if not result.ok: hud.toast(result.reason)
	elif _autosave_on: save_game("",true)
	receiver.refresh(tide_post.rows())

func _setup_first_days() -> void:
	_setup_post()
	hud.add_child(_first_note)
	hud.add_child(_guide)
	hud.ticket_query = _ticket_snapshot
	hud.story_requested.connect(_story_command)
	dive.catch_returned.connect(ninth_picture.landed)
	keepsakes.room_item_placed.connect(ninth_picture.placed)
	npc_service.keepsake_given.connect(ninth_picture.given)
	Economy.daily.settled.connect(ninth_picture.settled)
	room_controller.entered.connect(_story_entered_home)
	actor_controller.state_changed.connect(_story_landed_on_deck)
	hud.neighbor_requested.connect(_track_neighbor)
	_guide.unpin_requested.connect(_track_neighbor.bind(""))
	_guide.reply.pressed.connect(_hail_neighbor.bind(Ticket.GARDENER))
	_guide.hail.pressed.connect(_hail_neighbor.bind(Ticket.CAPTAIN))
	npc_world_presenter.voice_available = _can_hail
	npc_service.first_conversation_finished.connect(_greeted)
	if is_instance_valid(coffehouse_gameplay):
		coffehouse_gameplay.conversation_finished.connect(_coffee_finished)
	Economy.farm.planted.connect(func(_id, _crop): first_days.mark("plant"))
	Economy.farm.watered.connect(func(_id): first_days.mark("water"))
	Economy.farm.harvested.connect(func(_id, _rewards): first_days.mark("harvest"))
	Economy.daily.settled.connect(first_days.settled)
	Economy.fishing.resolved.connect(first_days.landed_fish)
	props.collected.connect(first_days.collected)
	dive.exited.connect(func(): first_days.mark("surface"))
	# SEA-QUEST-R09：主线随行解锁。只读各所有者公开事件，不改其规则或结算。
	npc_service.first_conversation_finished.connect(func(id: String) -> void: _unlock_for_npc(id))
	tide_post.letter_sent.connect(func(id: String) -> void: _unlock_for_letter(id))
	if is_instance_valid(coffehouse_gameplay):
		coffehouse_gameplay.conversation_finished.connect(func() -> void: _unlock_for_letter("order"))
	journey.garden_letter.connect(tide_post.garden_note)
	Economy.farm.watered.connect(journey.tended)
	Economy.farm.harvested.connect(journey.gathered)
	Economy.daily.settled.connect(journey.sold_crops)
	dive.catch_returned.connect(journey.came_ashore)
	building.completed.connect(func(id: String):
		journey.built_piece(str(building.row(id).get("kind",""))))
	journey.changed.connect(_after_journey_changed)
	_setup_journey_tasks()
	_after_journey_changed()

func _story_entered_home() -> void:
	if not save_registry.is_restoring() and room_service.inside:
		ninth_picture.visited_home(Economy.construction.site_level("home_cabin"))

func _story_landed_on_deck(previous: String, current: String) -> void:
	if previous != "climbing" or current != "ashore_idle" or save_registry.is_restoring(): return
	if GameState.current_zone != "zone1" or not Economy.sunroom.ladder_repaired(): return
	var area: Node3D = _zone_nodes.zone1.ground_space.area_at(player.global_position)
	if area != null and area.area_id == "sunroom_upper_deck": ninth_picture.visited_deck()

func _story_command(command: String) -> void:
	if not hud.notebook.visible or _title_active or first_days.story_pending() or get_tree().paused or save_registry.is_busy(): return
	if ninth_picture.act(command, _ticket_snapshot(), room_service.inside, Economy.inventory):
		if _autosave_on: save_game("", true)
	else: hud.toast("这页变了，再看一眼吧。")

func _ticket_snapshot() -> Dictionary:
	var data := _ticket.snapshot(npc_service, first_days, ninth_picture.legacy_ticket(), ninth_picture.legacy_cafe())
	data.picture = ninth_picture.note(data, room_service.inside, Economy.inventory, Economy.construction, first_days.seen("sale"))
	data.tracked = _tracked_neighbor
	return data

func _track_neighbor(id: String) -> void:
	if not id.is_empty() and not Ticket.STOPS.has(id): return
	_tracked_neighbor = "" if id == _tracked_neighbor else id
	_world_press = false
	if room_service.inside and not _tracked_neighbor.is_empty(): hud.toast("出门后就能看到指路便笺。")
	_tick_neighbor_guide()

func _greeted(id: String) -> void:
	# NPC 还在提交交谈；只记下待展示的名字，不在信号内保存或重入业务。
	if _tracked_neighbor == id: _tracked_neighbor = ""
	if first_days.active(): _new_greeting = id

func _coffee_finished() -> void:
	ninth_picture.coffee_finished(first_days.active())
	if first_days.seen("barista") or not first_days.active(): return
	first_days.mark("barista")
	_greeted(Ticket.Cafe.ID)

func _neighbor_target(id: String) -> Node3D:
	var zone_id: String = Ticket.STOPS[id].zone
	var site: Node3D = _zone_nodes.get(zone_id)
	if not is_instance_valid(site): return null
	if actor_controller.mode() == 0:
		if GameState.current_zone != zone_id or id == Ticket.GARDENER: return _current_landing()
		if id == Ticket.Cafe.ID:
			return coffehouse_gameplay.counter_destination() if is_instance_valid(coffehouse_gameplay) else null
	elif not Ticket.HAIL_RADIUS.has(id):
		var dock: Node3D = site.landing_point("tunnel_floor_01" if zone_id == "tunnel_floor_01" else "main")
		return dock.get_node_or_null("BoatPark") if dock != null else null
	return npc_world_presenter.actor(id)

func _guide_allowed() -> bool:
	return not get_tree().paused and not input_blocked() and not room_service.inside \
		and not dive.active and not building_controller.active and not actor_controller.is_bar_seated() \
		and not _fishing_engaged and _pick_phase == PICK_PHASE_IDLE and actor_controller.state_id() != "boarding"

func _can_hail(id: String) -> bool:
	if not Ticket.HAIL_RADIUS.has(id) or actor_controller.state_id() != "boat_idle": return false
	if not boat.is_still() or boat.starts_sailing() or _surface_movement_held() \
		or interactor.acting or not _surface_has_focus or not _guide_allowed(): return false
	var resident: Node3D = npc_world_presenter.actor(id)
	if not is_instance_valid(resident): return false
	var offset := resident.global_position - player.global_position
	return Vector2(offset.x, offset.z).length() <= Ticket.HAIL_RADIUS[id] and npc_world_presenter.can_address(id)

func _hail_neighbor(id: String) -> bool:
	# The presenter rechecks the live range and controls even for a stale button.
	var result: Dictionary = npc_world_presenter.open_npc(id, true)
	if not result.ok: return false
	_guide.hide()
	if _garden_bubble != null: _garden_bubble.dismiss()
	return true

func _tick_neighbor_guide() -> void:
	if (_tracked_neighbor.is_empty() and actor_controller.state_id() != "boat_idle") or not _guide_allowed():
		_guide.hide()
		return
	var text := ""
	var id := _tracked_neighbor
	if not id.is_empty():
		var target := _neighbor_target(id)
		if is_instance_valid(target):
			text = _ticket.bearing(id, player.global_position, target.global_position, _camera_relative(Vector2.UP),
				actor_controller.mode() != 0, GameState.current_zone == Ticket.STOPS[id].zone)
		else: text = "暂时找不到泊位 · 按 N 看邻居住址"
	var speech := _garden_bubble.get_global_rect() if _garden_bubble != null and _garden_bubble.visible else Rect2()
	var can_reply := _can_hail(Ticket.GARDENER)
	var can_hail := _can_hail(Ticket.CAPTAIN)
	if id == Ticket.GARDENER and can_reply: text = "已到菜园桥 · 豆豆在桥上"
	if id == Ticket.CAPTAIN and can_hail: text = "已到左楼 · 船老大在楼顶"
	_guide.present(text, can_reply, can_hail, speech, can_hail and _captain_ready())

func _captain_ready() -> bool:
	return npc_service.has_talked(Ticket.CAPTAIN) and journey.is_unlocked("ship_upgrade")

func _hail_shipyard() -> bool:
	if not _can_hail(Ticket.CAPTAIN) or not _captain_ready(): return false
	_guide.hide()
	_on_npc_career_requested(Ticket.CAPTAIN,"ship")
	return true

func _tick_first_days(delta: float, clock: Dictionary) -> void:
	if not first_days.active(): return
	var allowed: bool = not input_blocked() and not dive.active and not building_controller.active \
		and not actor_controller.is_bar_seated() and not _fishing_engaged and not get_tree().paused
	# 先听桥上的招呼，便笺保留剩余时长，待气泡收起再显示。
	if _garden_bubble != null and _garden_bubble.visible: allowed = false
	_first_note.tick(delta,allowed)
	_note_refresh -= delta
	if not allowed or _note_refresh > 0.0 or _first_note.showing_gift() or save_registry.is_busy(): return
	_note_refresh = 0.45
	if first_days.pending():
		var gift: String = first_days.deliver(Economy.inventory.add_all)
		if gift != "":
			_first_note.show_note(gift,true)
			if _autosave_on: save_game("",true)
			return
	# A full bag may postpone supplies, never the greeting or its save.
	if not _new_greeting.is_empty():
		var visit := _ticket_snapshot()
		_new_greeting = ""
		var message := "船票背面  %d / %d   ·   下一位：%s   [N]" % [visit.count, visit.rows.size(), visit.suggestion]
		if visit.next.is_empty(): message = "八个人，八颗糖。外婆托大家带的话，我听懂了。\n“回来啦？汤还热着呢。”   [N] 外婆的船票"
		_first_note.show_note(message, true)
		if _autosave_on: save_game("", true)
		return
	if clock.day > 4 and not first_days.pending():
		_first_note.reset()
		return
	var hint: String = first_days.suggestion(_first_day_view(clock))
	if not first_days.pending() and not room_service.inside and first_days.seen("plant") and not first_days.seen("board") \
			and actor_controller.mode() == 0 and _tracked_neighbor.is_empty() and GameState.current_zone == "zone1":
		hint = (hint + "\n" if not hint.is_empty() else "") + "按 N 看「邻居」去打招呼，按 L 读来信。"
	if not room_service.inside and tide_post.order_available():
		hint = "阿汐等一份蔬菜。按 L 看委托，或去屋前出货箱交给她。"
	_first_note.show_note(hint)

func _first_day_view(clock: Dictionary) -> Dictionary:
	var farm = Economy.farm
	var dry := false
	var ready := false
	var growing := false
	var lettuce_ready := false
	for plot in farm.plot_specs():
		if str(plot.zone) != "zone1" or not farm.access_reason(plot.id).is_empty(): continue
		var phase: String = farm.phase(plot.id)
		if phase == "ready":
			ready = true
			lettuce_ready = lettuce_ready or farm.crop_of(plot.id) == "lettuce"
		elif phase == "growing":
			growing = true
			dry = dry or farm.is_dry(plot.id)
	var shippable := false
	for id in Economy.inventory.all():
		if Economy.daily.accepts(id) and Economy.inventory.count(id) > 0:
			shippable = true
			break
	return {"day":clock.day, "hour":clock.hour, "inside":room_service.inside,
		"home":GameState.current_zone == "zone1", "afloat":actor_controller.mode() in [1,2],
		"seeds":Economy.inventory.count("lettuce_seed") > 0, "dry":dry, "ready":ready, "growing":growing,
		"lettuce_ready":lettuce_ready, "lettuce":Economy.inventory.count("vegetable"),
		"cargo":Economy.daily.query().expected > 0, "shippable":shippable,
		"ladder":Economy.sunroom.ladder_repaired(), "can_fix":Economy.sunroom.can_repair_ladder(),
		"missing":maxi(0,Economy.sunroom.LADDER_COST.wood - Economy.construction_count("wood"))}

func _begin_avatar_edit() -> void:
	if avatar_session.active() or actor_controller.mode()==3 or actor_controller.is_bar_seated(): return
	_cancel_action()
	cam_panel.set_open(false); grade.set_open(false)
	if hud.is_panel_open(): hud.toggle_panel()
	_suspend_for_avatar_or_title()
	avatar_session.begin(false)


func _open_plot_options(plot_id: String) -> void:
	var plot: Node3D = farm_field.find(plot_id)
	if plot == null or _title_active: return
	_open_spot_bubbles(plot)

## 气泡锚点：和判定、悬浮图标同一个 `focus_position()`，只是抬到物体上半身。
##
## 以前这里用 `global_position`（节点原点），而判定用视觉包围盒中心 —— 出货箱两者
## 差 2 米，菜单会开在箱子旁边的空地上。目标整块投影出屏时返回 null，
## 由 `_open_spot_bubbles` 的屏幕兜底接住。
func _bubble_anchor(spot: Node3D) -> Callable:
	return func() -> Variant:
		if not is_instance_valid(spot) or not spot.is_visible_in_tree(): return null
		var base: Vector3 = spot.focus_position() if spot.has_method("focus_position") else spot.global_position
		var world: Vector3 = base+Vector3.UP*0.45
		if cam.is_position_behind(world): return null
		var screen: Vector2=cam.unproject_position(world)
		if not get_viewport().get_visible_rect().grow(24).has_point(screen): return null
		return screen

## 展开一处可交互物的操作菜单。
##
## 走不到就不弹（2026-10-29 二次修订）。上一版是「照弹菜单、把每一项涂灰写原因」，
## 玩家的反馈很直接：一个能点、能展开、全是灰的菜单，读起来就是界面坏了，
## 而且它出现的位置本身就在告诉玩家「这个东西现在能操作」。
## 现在的规则：
##   1. 陆地状态下走不到的目标，点它只 toast 一句原因，不弹菜单、不显示悬浮图标；
##   2. 够得着的目标照常弹，选项只反映业务规则（缺种子 / 已浇水）。
func _open_spot_bubbles(spot: Node3D, screen: Variant = Vector2.INF) -> void:
	if not is_instance_valid(spot): return
	var unreachable: String = _land_reach_reason(spot)
	if unreachable != "":
		hud.toast(unreachable)
		return
	if spot.get_meta("coffehouse_action", false):
		_activate_coffee_action({"kind": "coffee_spot", "node": spot})
		return
	# 居民对话及收藏品的单个拾取／使用操作不另开菜单。
	var spot_id := str(spot.id)
	if spot.has_signal("npc_requested") or spot_id.begins_with("keepsake/") or spot_id.begins_with("keepsake_use/"):
		_interact_here(spot)
		return
	actor_controller.cancel()
	var options: Array = []
	if spot.is_in_group("farm_plots"):
		var id := str(spot.plot_id)
		var phase: String = Economy.farm.phase(id)
		var access: String = Economy.farm.access_reason(id)
		if phase == "empty":
			var owned: Array = _owned_seeds()
			# 背包里有种子就一定弹二级：选哪一包、还剩几包，必须由玩家确认。
			# 以前「只有一种就直接种」会让手里拿着三包生菜的人点一下就没得选，
			# 也看不出刚才种掉的是哪一包。
			options.append({"id":"plant","icon":"plant","label":"种植","blocked":access if access!="" else (Economy.farm.empty_seed_hint() if owned.is_empty() else ""),"command":func(): _open_seed_bubbles(spot, screen)})
			# 空地才摆出「浇水 / 收获」两颗灰项，说明这格还能做什么。
			options.append({"id":"water","icon":"water","label":"浇水","blocked":access if access!="" else "种下种子后再浇水"})
			options.append({"id":"harvest","icon":"harvest","label":"收获","blocked":access if access!="" else "还没有成熟的作物"})
		elif phase == "ready":
			options.append({"id":"harvest","icon":"harvest","label":"收获","blocked":Economy.farm.blocked_reason(id),"command":func(): _queue_plot_action(spot,"harvest","")})
		else:
			# 已种植的格子只给「这一格现在该做的事」。
			# 从前这里也摆「种植」，灰着但排在第一个，玩家明明想浇水却先读到「种植」，
			# 会以为这格是空的、还要再种一次。
			var reason := access
			if reason=="" and not Economy.farm.is_dry(id): reason="今天已经浇过水了"
			if reason=="" and Economy.farm.watering_can<=0:
				# 水壶见底：这一格直接换成「补水并浇水」，一步到位，不再让玩家去翻页面。
				options.append({"id":"water","icon":"water","label":"补水并浇水","blocked":"",
					"command":func(): _queue_refill_and_water(spot)})
			else:
				options.append({"id":"water","icon":"water","label":"浇水","blocked":reason,"command":func(): _queue_plot_action(spot,"water","")})
			if Economy.farm.can_enrich(id):
				options.append({"id":"enrich","icon":"plant","label":"施营养泥","caption":"施营养泥 ×1",
					"command":func(): _queue_plot_action(spot,"enrich","")})
	elif spot == _fishery_harvest or spot == trade_board:
		if not _journey_allows("fishery"): return
		if spot == _fishery_harvest:
			options.append({"id":"harvest","icon":"fish","label":"收获鱼类","caption":"收获 ×%d" % Economy.fishery.pending,
				"blocked":Economy.fishery.harvest_reason(),"command":func(): _interact_here(spot,_harvest_fishery)})
		elif not Economy.fishery.unlocked:
			options.append({"id":"fishery","icon":"fish","label":"建造渔场","blocked":Economy.fishery.reason(),
				"command":func(): _interact_here(spot,func() -> Dictionary:
					hud.open_aqua_upgrade(_upgrade_fishery);return {"event":"fishery_opened"})})
	else:
		var icon := "hand"
		if spot.is_in_group("shipping_boxes"): icon="shipping"
		elif str(spot.id)=="room_bed": icon="sleep"
		elif str(spot.id)=="room_exit": icon="back"
		elif str(spot.verb).contains("采"): icon="harvest"
		elif str(spot.verb).contains("挖"): icon="dig"
		var blocked := str(spot.blocked_reason()) if spot.has_method("blocked_reason") else ""
		options.append({"id":"interact","icon":icon,"label":str(spot.verb),"blocked":blocked,"command":func(): _interact_here(spot)})
		if spot.is_in_group("shipping_boxes") and tide_post.order_available():
			options.append({"id":"first_delivery","icon":"shipping","label":"给阿汐送菜","caption":"交蔬菜 ×1 · 12 瓶盖 + 零件",
				"command":func(): _interact_here(spot,_deliver_roll)})
	var title := str(spot.label)
	if spot.is_in_group("farm_plots"): title += " · " + Economy.farm.status_text(str(spot.plot_id))
	hud.open_world_actions(_bubble_anchor(spot),options,title,screen)

func _land_reach_reason(spot: Node3D) -> String:
	if not is_instance_valid(spot) or actor_controller.mode() != GameState.Mode.ASHORE:
		return "请先上岸"
	if spot.get_meta("coffehouse_action", false):
		if not journey.is_unlocked("coffeehouse"): return journey.lock_reason("coffeehouse")
		if not coffehouse_gameplay.is_open(): return coffehouse_gameplay.CLOSED
		if actor_controller.is_bar_seated():
			return "" if spot.can_interact() else _stand_up_note()
		return "" if spot.can_interact() and interactor.is_within_reach(spot) else "请先到吧台座位外侧"
	if actor_controller.is_bar_seated(): return _stand_up_note()
	if not interactor.is_within_reach(spot): return "请走近后互动"
	return ""

func _owned_seeds() -> Array:
	var result: Array=[]
	for id in Economy.farm.available_crops():
		if Economy.inventory.count(str(Economy.farm.crop_def(id).seed))>0: result.append(id)
	return result

## 二级：选种子。每个气泡下面挂「生菜 ×3」这样的胶囊，
## 免得三个种子只剩图标 —— 生菜/番茄/南瓜的种子图标在小尺寸下几乎分不出。
func _open_seed_bubbles(plot: Node3D, screen: Variant = Vector2.INF) -> void:
	var options: Array=[]
	for raw in _owned_seeds():
		var crop := str(raw)
		var definition: Dictionary=Economy.farm.crop_def(crop)
		var count: int = Economy.inventory.count(str(definition.seed))
		options.append({"id":"seed:"+crop,"icon":"plant","item_icon":str(definition.seed),
			"label":str(definition.name),"caption":"%s ×%d" % [str(definition.name),count],
			"command":func(): _queue_plot_action(plot,"plant",crop)})
	hud.open_world_actions(_bubble_anchor(plot),options,"选择种子 · " + str(plot.plot_name),screen)
	hud.world_actions.back_action = func(): _open_spot_bubbles(plot,screen)

func _queue_plot_action(plot: Node3D, action: String, crop: String) -> void:
	_interact_here(plot,func() -> Dictionary:
		if not is_instance_valid(plot): return {"blocked":"种植格已不可用"}
		var result: Dictionary=plot.perform(action,crop)
		return result)

## 水壶见底时的一步操作：补满淡水 → 立刻浇这一格。
##
## 拆分会有两种情况出问题：只补水不浇水，玩家还以为点失败了；先浇水再补水，
## 中间会弹一次「水壶空了」。合成一条命令，走完只掉一块水。
func _queue_refill_and_water(plot: Node3D) -> void:
	_interact_here(plot,func() -> Dictionary:
		if not is_instance_valid(plot): return {"blocked":"种植格已不可用"}
		Economy.farm.refill()
		var result: Dictionary=plot.perform("water","")
		return result)

func _deliver_roll() -> Dictionary:
	var result: Dictionary = tide_post.act("deliver")
	if not result.ok: return {"blocked":result.reason}
	hud.toast("送到咖啡屋 · 12 瓶盖、零件 ×1")
	if _autosave_on: save_game("",true)
	return {"event":"delivered"}

func _setup_shipping_box() -> void:
	var box := _sunroom_facility("ShippingBox")
	if box != null and box.has_signal("opened"):
		box.opened.connect(func(): hud.open_tab("shipping"))


func _setup_sleep() -> void:
	sleep_curtain = preload("res://src/ui/sleep_curtain.gd").new()
	sleep_curtain.name = "SleepCurtain"
	add_child(sleep_curtain)
	sleep_curtain.focus_query = func(): return cam.unproject_position(player.global_position+Vector3.UP*BodyScale.CAMERA_FOCUS)
	sleep_cycle = preload("res://src/time/sleep_cycle.gd").new()
	sleep_cycle.name = "SleepCycle"
	add_child(sleep_cycle)
	sleep_cycle.clock = world_clock
	sleep_cycle.curtain = sleep_curtain
	if dive != null: dive.curtain = sleep_curtain
	sleep_cycle.prepare = _prepare_sleep
	sleep_cycle.return_home = _wake_at_home
	# Sleeping again before 07:00 can make shipping run the growth pass first.
	# Listen to the actual pass, not the result of the last (possibly skipped) call.
	Economy.farm.growth_applied.connect(func(grew: int, ready: int):
		_growth_at_wake = {"grew":grew, "ready":ready})
	sleep_cycle.woke.connect(func(_snapshot):
		_restore_sleep_ui()
		_note_refresh = 0.0
		if not _first_note.showing_gift(): _first_note.reset()
		var news := "早上好"
		if _growth_at_wake.get("ready",0) > 0: news += " · 有作物成熟了"
		elif _growth_at_wake.get("grew",0) > 0: news += " · 浇过水的作物长了一天"
		hud.toast(news + " · 07:00 出货箱收货",4.0)
		if _autosave_on: save_game("",true))

## SEA-ROOM 接线：状态所有者、过场控制器、入口点、床铺睡觉、界面与存档。
func _setup_room() -> void:
	if room == null:
		return
	room_service.name = "RoomService"
	add_child(room_service)
	room.service = room_service
	room_controller.name = "RoomController"
	add_child(room_controller)
	room_controller.service = room_service
	room_controller.room = room
	room_controller.actor_controller = actor_controller
	room_controller.cam = cam
	room_controller.curtain = sleep_curtain
	room_controller.busy_query = func(): return sleep_cycle.busy or _exhausted_rest or dive.active or dive.switching
	room_controller.hud = hud
	room_controller.state = GameState
	room_controller.outdoor_nodes = _outdoor_nodes()
	# 出门后站回门口地毯边，面朝太阳房（-Z）。
	var door := _sunroom_facility("RoomDoor")
	if door == null:
		push_error("阳光房缺少 Facilities/RoomDoor")
		return
	room_controller.exit_position = door.global_position+Vector3(0,0,1.05)
	room_controller.exit_yaw = PI
	door.enter_requested.connect(func() -> void: room_controller.enter())
	# 屋里门口那颗（SEA-ROOM-R16）：和屋外「进入房间」对偶的出门热区。
	# 走的是同一条 `room_exit` 命令 —— 圆幕过场、世界显隐、存档语义都不另做一份。
	var exit_point: Node3D = room.get_node_or_null("ExitPoint")
	if exit_point != null:
		exit_point.exit_requested.connect(func() -> void: _on_click_command("room_exit"))
	room_service.changed.connect(room.apply_layout)
	room_service.changed.connect(func() -> void:
		if room.visible: room.apply_layout())
	room.get_node("Furnishings/Bed").sleep_requested.connect(_rest_for_day)
	room.set_camera(cam)
	room.sun_source = world_root.get_node_or_null("Lights/Sun") as DirectionalLight3D
	# 剖切要知道角色站在墙的哪一侧（SEA-ROOM-R17）：否则人还在门外，
	# 前墙就因为「朝向镜头」被收起，走不过去就成了空气墙。
	room.set_actor_query(func() -> Node3D: return player)
	room.set_active(false)
	room.apply_layout()


## 进屋要收起来的室外内容。
##
## 只隔离室外实物（包括海面、船迹与鸟群），保留原天空和昼夜照明。
func _outdoor_nodes() -> Array:
	var nodes: Array = []
	if world_root != null:
		var keep := ["Lights","WorldEnvironment","VegetationWind","Interior"]
		for child in world_root.get_children():
			if child.name in keep: continue
			if child is Node3D or child is CanvasLayer:
				nodes.append(child)
	for node in [boat, bird_root, dive]:
		if is_instance_valid(node): nodes.append(node)
	return nodes


func _close_owned_modals() -> void:
	if receiver.visible: receiver.close()
	if is_instance_valid(coffehouse_gameplay): coffehouse_gameplay.close_dialogue()
	if is_instance_valid(room_decoration): room_decoration.close()
	ranch.close_modal()
	if shop_panel != null: shop_panel.close()
	if npc_career_panel != null: npc_career_panel.close()
	if npc_world_presenter != null: npc_world_presenter.cancel_session()
	if workshop_host != null: workshop_host.close_now()
	if quick_tools != null: quick_tools.close(true)
	if building_controller != null and building_controller.active: building_controller.close()
	if _garden_bubble != null: _garden_bubble.dismiss()
	hud.set_external_modal(false, false)


func _prepare_sleep() -> void:
	_growth_at_wake.clear()
	actor_controller.cancel()
	_cancel_pending_pick()
	_end_fishing()
	interactor.active = false
	# 先结束逻辑会话，再隐藏 Canvas；醒来不会复活旧确认按钮。
	_close_owned_modals()
	hud.menu.close_menu()
	hud.close_card()
	for presenter in [order_panel,cam_panel,grade]:
		presenter.set_open(false)
	salvage_panel.cancel()
	# Development/full-world saves may be underwater. Finish through the dive state machine.
	if dive.active: dive.abort_to_surface()
	actor_controller.begin_sleep()
	# Keep rain/world rendering alive; hide gameplay UI until the iris is fully open.
	_sleep_ui_layers.clear()
	for layer in find_children("*","CanvasLayer",true,false):
		if layer==sleep_curtain or layer.name=="WorldWeather": continue
		_sleep_ui_layers.append({"node":layer,"visible":layer.visible})
		layer.hide()
	_sleep_calendar_visible = _calendar_label.visible
	_calendar_label.hide()
	(_sunroom_facility("RoomDoor") as Node3D).hide() if _sunroom_facility("RoomDoor") != null else null

func _restore_sleep_ui() -> void:
	for entry in _sleep_ui_layers:
		if is_instance_valid(entry.node): entry.node.visible=entry.visible
	_sleep_ui_layers.clear()
	_calendar_label.visible = _sleep_calendar_visible
	(_sunroom_facility("RoomDoor") as Node3D).show() if _sunroom_facility("RoomDoor") != null else null

var _growth_at_wake := {}
var _cottage_wake := Vector3.INF

func _wake_at_home() -> void:
	_clear_rescue()
	var bed_feet := _cottage_wake
	_cottage_wake=Vector3.INF
	# 在屋里床上睡的人，醒来还在屋里（床边站定）；在室外被到点/体力逼着睡的人，
	# 仍旧回太阳房入口。房间不是传送门 —— 睡觉地点决定醒来地点。
	if bed_feet.is_finite() and GameState.current_zone=="zone5" and not room_service.inside:
		actor_controller.restore_pose({"mode":0,"player":[bed_feet.x,bed_feet.y,bed_feet.z]})
		cam.restore_follow(player)
		markers.set_highlight("zone5")
	elif room_service.inside:
		room_controller.wake_in_room()
		markers.set_highlight("room")
	else:
		var door := _sunroom_facility("RoomDoor")
		var pos := door.global_position+Vector3(0,0,0.8)
		restore_world_state({"zone":"zone1","landing":"main","mode":0,"player":[pos.x,pos.y,pos.z],"far_sea":GameState.far_sea_unlocked})
		cam.restore_follow(player)
		cam.target = player.global_position+Vector3.UP*BodyScale.CAMERA_FOCUS
		cam.apply_pose()
		markers.set_highlight("zone1")
	daylight_rig.apply(world_clock.query().hour)
	_calendar_label.text = world_clock.query().text + " · " + weather_service.query().label
	# 体力在完全遮黑的这一段里结算：正常睡回满，被体力逼着睡则今天上限减半。
	Economy.energy.after_sleep(sleep_cycle.forced)
	# 换天即生长（SEA-FARM-R14）：作物在玩家看不见的黑幕里长一天，醒来就是新状态。
	# 以前挂在 07:00 的出货结算上，玩家 06:00 醒来看到的还是「昨天已浇、天数没动」，
	# 要多等一个游戏小时才翻页 —— 与牧场/星露谷那种「睡一觉就过一天」不符。
	# `advance_to_day` 以日历日为水位线，同一天只长一次，07:00 的结算再调是空操作。
	if Economy.farm != null: Economy.farm.advance_to_day(world_clock.day)

func _setup_fleet() -> void:
	var layer := CanvasLayer.new()
	layer.name = "VesselHold"
	layer.layer = 38
	add_child(layer)
	hold_panel.set_meta("cozy_skip", true)
	hold_panel.hide()
	layer.add_child(hold_panel)
	hold_panel.visibility_changed.connect(func():
		if is_inside_tree() and hold_panel.is_inside_tree():
			if ship_cabin.is_open(): ship_cabin.set_suspended(hold_panel.visible)
			_on_npc_modal_changed(hold_panel.visible))
	add_child(ship_cabin)
	ship_cabin.hold_requested.connect(func(): hold_panel.open_hold(Economy.ship.hold_snapshot()))
	ship_cabin.exited.connect(func():
		_boat_wait_for_neutral = _surface_movement_held()
		_on_npc_modal_changed(false))
	add_child(dredge_view)
	dredge_view.pressed.connect(_press_dredge)
	dredge_view.cancelled.connect(_finish_dredge)
	hold_panel.requested.connect(_hold_command)
	_voyage_label.name = "VoyageReadout"
	_voyage_label.set_meta("cozy_skip", true)
	_voyage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_voyage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_voyage_label.add_theme_color_override("font_outline_color",Color("102f40"))
	_voyage_label.add_theme_constant_override("outline_size",5)
	_voyage_label.add_theme_font_size_override("font_size",16)
	hud.add_child(_voyage_label)
	_voyage_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_voyage_label.offset_left = -330
	_voyage_label.offset_right = 330
	_voyage_label.offset_top = 68
	_voyage_label.hide()
	_guide.shipyard.pressed.connect(_hail_shipyard)
	boat.voyage_hint.connect(func(message: String): hud.toast(message))
	_fit.bind(boat)
	Economy.ship.berth_free = _fit.berth_free
	Economy.ship.vessel_changed.connect(_refresh_vessel)
	_refresh_vessel()

func _refresh_vessel() -> void:
	var previous: String = _vessel_spec.get("id","")
	_vessel_spec = Economy.ship.active_spec()
	if previous != "" and previous != _vessel_spec.id: _close_vessel_activity()
	boat.configure_vessel(_vessel_spec, _sea_home)
	if previous != _vessel_spec.id:
		_fit.install(_vessel_spec.id)
		_outfit.apply(boat, _vessel_spec.id)

func _tick_voyage() -> void:
	if _vessel_spec.is_empty(): return
	var aboard: bool = actor_controller.mode() in [GameState.Mode.ON_BOAT,GameState.Mode.SAILING]
	var afloat: bool = aboard and not dive.active and not room_service.inside and (_vessel_spec.capacity > 0 or boat.stormbound() or _returning)
	if _returning and not afloat: _stop_homeward()
	_voyage_label.visible = afloat and not _returning and not input_blocked() and not _fishing_engaged
	if not afloat: return
	var radius := Vector2(boat.position.x,boat.position.z).distance_to(_sea_home)
	if boat.driving() and not boat.is_still(): Economy.ship.record_passage(radius,_storm_strength)
	if not _voyage_label.visible: return
	var drive := ""
	if boat.stormbound():
		drive = "   巨沟常年风暴 · R 呼叫拖带" if weather_service.region == "offshore_e4" else "   暴风雨 · 暂停航行，等风浪平息"
	elif _vessel_spec.cruise: drive += "   R 停航" if boat.cruising else "   R 自动前进"
	if boat.is_still() and _vessel_spec.capacity > 0:
		drive += "   O 船舱"
		if _vessel_spec.id == "cargo": drive += "   U 进小屋"
		if _vessel_spec.id == "work" and not boat.stormbound():
			drive += "   本区今日已打捞" if Economy.ship.hauled(weather_service.region,world_clock.day) else "   G 打捞"
	_voyage_label.text = "%s   %d / %d 米%s" % [_vessel_spec.title,roundi(radius),_vessel_spec.range_m,drive]

func _vessel_key(code: int) -> bool:
	if _vessel_spec.is_empty() or dive.active or building_controller.active or not _surface_has_focus: return false
	if actor_controller.mode() not in [GameState.Mode.ON_BOAT,GameState.Mode.SAILING] or _fishing_engaged or _pick_phase != PICK_PHASE_IDLE: return false
	if code == KEY_M:
		if boat.stormbound():
			hud.toast("风暴太强，暂时无法自动返航。")
			return true
		if _returning:
			_finish_homeward()
		elif _home_distance()>15. and not _surface_movement_held():
			boat.stop_drive()
			_returning = true
			_best_distance = _home_distance()
			_due = ceili(_best_distance/50.)
			_stuck_seconds = 0.
			actor_controller.request_mode(GameState.Mode.SAILING)
			if Economy.energy.current<=_due: hud.toast("体力可能不够，按方向键接管，停船后可补给。")
		else:
			hud.toast("松开方向键后再返航。" if _home_distance()>15. else "已经在家园泊位附近了。")
		return true
	if _returning: _stop_homeward()
	# A non-rescue ship may already be in the permanent storm in an earlier save.
	if code == KEY_R and boat.stormbound() and weather_service.region == "offshore_e4":
		var offset := Vector2(boat.position.x,boat.position.z) - _sea_home
		for distance in [965.0,930.0,890.0]:
			var target := _sea_home + offset.normalized() * minf(distance,_vessel_spec.range_m * 0.95)
			var pose := boat.global_transform
			pose.origin = Vector3(target.x,pose.origin.y,target.y)
			if not _fit.fits(pose,_vessel_spec.id): continue
			boat.place_at(pose.origin,boat.rotation.y)
			boat.reset_physics_interpolation()
			cam.restore_follow(boat)
			hud.toast("已拖离深海巨沟。")
			return true
		hud.toast("拖带水域有障碍，请稍后再试。")
		return true
	if _vessel_spec.capacity == 0: return false
	if code == KEY_U and _vessel_spec.id != "cargo": return false
	if code == KEY_G and _vessel_spec.id != "work": return false
	if code in [KEY_O,KEY_G,KEY_U]:
		if boat.starts_sailing() or not boat.is_still() or actor_controller.mode() != GameState.Mode.ON_BOAT:
			hud.toast("等船停稳再操作。")
		elif code == KEY_U:
			ship_cabin.open_cabin(player)
			_on_npc_modal_changed(true)
		elif code == KEY_G:
			if boat.stormbound():
				hud.toast("暴风雨里放不了钩。")
				return true
			var result: Dictionary = Economy.ship.begin_dredge(weather_service.region,world_clock.day)
			if result.ok:
				_on_npc_modal_changed(true)
				_update_dredge(0.0)
			else: hud.toast(result.reason)
		else:
			hold_panel.open_hold(Economy.ship.hold_snapshot())
		return true
	if code != KEY_R or not _vessel_spec.cruise: return false
	if boat.stormbound(): return true
	if _surface_movement_held():
		hud.toast("松开方向键，再按 R 保持船头方向。")
		return true
	if boat.toggle_cruise():
		actor_controller.request_mode(GameState.Mode.SAILING)
		hud.toast("自动前进中，按方向键接手，按 R 收桨。")
	else: hud.toast("已停止自动前进。")
	return true

func _hold_command(action: String, id: String, amount: int) -> void:
	if not hold_panel.visible or not boat.is_still() or boat.starts_sailing() or actor_controller.mode() != GameState.Mode.ON_BOAT: return
	if dive.active or _title_active or sleep_cycle.busy or save_registry.is_busy() or get_tree().paused: return
	var result: Dictionary = Economy.ship.stow(action,id,amount)
	hold_panel.refresh(Economy.ship.hold_snapshot(),result.get("message",result.get("reason","")))

func _close_vessel_activity() -> void:
	if hold_panel.visible: hold_panel.hide()
	if ship_cabin.is_open(): ship_cabin.close_cabin()
	if dredge_view.visible: _finish_dredge()

func _finish_dredge() -> void:
	Economy.ship.dredge.phase = ""
	dredge_view.clear_view()
	var helm: Node = boat.model.get_node_or_null("Helm")
	if helm != null: helm.winch_depth = 0.0
	_on_npc_modal_changed(false)

func _press_dredge() -> void:
	if not dredge_view.visible: return
	if not boat.stormbound() or Economy.ship.dredge.phase == "open": Economy.ship.dredge_press()
	_update_dredge(0.0)

func _update_dredge(delta: float) -> void:
	var job = Economy.ship.dredge
	if job.phase != "open" and (boat.stormbound() or job.day != world_clock.day or job.region != weather_service.region):
		_finish_dredge()
		hud.toast("已收回吊钩，可以稍后重试。")
		return
	job.advance(delta)
	if job.phase == "":
		_finish_dredge()
		return
	var pose: Dictionary = job.snapshot()
	var helm: Node = boat.model.get_node_or_null("Helm")
	if helm != null: helm.winch_depth = pose.depth
	dredge_view.show_state(boat,pose)

var _returning := false
var _best_distance := 0.
var _stuck_seconds := 0.
var _due := 0
var _rescuer: Node3D
var _rescue_time := 0.

func _home_vector() -> Vector2:
	var l: Dictionary = Zones.landing("zone1","main")
	return Vector2(l.boatPark[0]-boat.position.x,l.boatPark[2]-boat.position.z)

func _home_distance() -> float:
	return _home_vector().length()

func _stop_homeward() -> void:
	if not _returning: return
	_returning = false
	boat.stop_drive()

func _drive_home(delta: float) -> void:
	var offset := _home_vector()
	var distance := offset.length()
	if distance < _best_distance-.1:
		_best_distance = distance
		_stuck_seconds = 0.
		var remaining := ceili(distance/50.)
		var charge := _due-remaining
		_due = remaining
		if charge>0: Economy.energy.spend_return(charge)
		if not _returning: return
	else:
		_stuck_seconds += delta
	if distance<=32. or _stuck_seconds>=9.:
		_finish_homeward()
		return
	boat.set_drive(offset.normalized())

func _finish_homeward() -> void:
	var l: Dictionary = Zones.landing("zone1","main")
	var pos := _landing_pose(l,Economy.ship.active_id)
	_stop_homeward()
	if not pos.is_finite():
		hud.toast("家园泊位被挡住了，请先手动靠岸。")
		return
	var cost := _due
	_due = 0
	Economy.energy.spend_return(cost)
	if Economy.energy.is_empty(): return
	boat.place_at(pos,l.boatYaw)
	boat.reset_physics_interpolation()
	GameState.landing_id = "main"
	GameState.enter_zone("zone1")
	actor_controller.restore_pose({"mode":GameState.Mode.ON_BOAT})
	cam.restore_follow(boat)
	cam.target = pos
	cam.apply_pose()
	markers.set_highlight("zone1")
	hud.toast("已回到阳光小屋，剩余体力 %d" % Economy.energy.current)

func _approach_rescue(delta: float) -> void:
	_rescue_time += delta
	var t := clampf(_rescue_time/2.4,0.,1.)
	var p := boat.global_position + _rescuer.basis * Vector3(6.+4.*(1.-t),0.,13.*(1.-t)*(1.-t))
	p.y = WATER_LEVEL + water_node.sample_surface(Vector2(p.x,p.z)).x
	_rescuer.global_position = p

func _clear_rescue() -> void:
	if is_instance_valid(_rescuer): _rescuer.queue_free()
	_rescuer = null
