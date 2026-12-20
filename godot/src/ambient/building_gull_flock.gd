extends "res://src/ambient/scene_component.gd"
## A building-local gull flock. Visual-only, daylit, and suppressed indoors.
const Bird = preload("res://scenes/decorations/animals/bird.tscn")

@export var flight_center := Vector3.ZERO
@export var radius := Vector2(6.0, 4.0)
@export var altitude := 14.5
@export var count := 4
@export var speed := 0.42
@export var phase_offset := 0.0
@export var seed_offset := 0
## 鸟群多样性：羽色轮换、体型倍率区间、轨道高度分层、可选双群反向绕飞。
@export var plumage_order: PackedStringArray = PackedStringArray(["white", "silver", "cream", "storm", "charcoal", "rose"])
@export_range(0.6, 2.0, 0.01) var size_min := 0.85
@export_range(0.6, 2.0, 0.01) var size_max := 1.18
@export var shape_order: PackedStringArray = PackedStringArray(["gull", "gull", "glider", "tern", "petrel"])
@export var altitude_spread := 1.6
## 长轴与短轴不等的椭圆轨道翻转（>0 时每只鸟轨道朝向交替），让大范围鸥群不是单一圈。
@export var orbit_flip_count := 0
## 随机种子：让同一群的相位、速度、高度、轨道半径略有差异，避免排成整齐的环。
@export var flock_seed := 0
## 单只偶尔掠过：每只鸟改为沿各自直线路径间歇飞越，其余时间隐藏。
@export var flyover := false
@export var path_start := Vector3(-80, 28, 0)
@export var path_end := Vector3(80, 32, 0)
@export_range(1.0, 60.0, 0.5) var path_seconds := 12.0
@export_range(5.0, 300.0, 1.0) var path_interval := 42.0
@export var path_delay := 0.0
@export var path_sway := 2.0
@export var path_stagger := 0.0

var _birds: Array = []
var _hour := -1.0
var _shown := -1
var suppressed := false

func _ready() -> void:
	component_kind = "decoration"
	subcategory = "animals/gull"
	if instance_id == "":
		instance_id = "surface/gull/flock/%s" % name.to_snake_case()
	set_meta("visual_only", true)
	set_meta("water_layer", "surface")
	set_meta("water_layer_role", "none")
	build()

func build() -> void:
	# 保留父建筑实际世界原点（包括牧场下沉量），飞行平面不继承倾斜或缩放。
	# altitude 是绝对世界高度（海面约 1.12 m）：牧场原点沉在水下 79 m、
	# 隧道楼层原点在水下 5.6 m，直接把 altitude 当局部偏移会把鸟群甩到海面
	# 以下或井里。radius / flight_center 用世界米制，不继承父级缩放。
	var origin_y := global_position.y
	global_basis = Basis.IDENTITY
	for child in get_children():
		child.free()
	_birds.clear()
	var data: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/baked/birds.json"))
	if data.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = flock_seed if flock_seed != 0 else (seed_offset + 1) * 7919 + count * 131
	if flyover:
		# 单只掠过按世界坐标路径布置，节点固定在世界原点，不继承父级变换。
		global_position = Vector3.ZERO
		origin_y = 0.0
	for i in count:
		var bird: Node3D = Bird.instantiate() as Node3D
		bird.baked_variant = (i + seed_offset) % data.size()
		bird.name = "Gull%02d" % i
		bird.instance_id = "surface/gull/%s/%02d" % [name.to_snake_case(), i]
		bird.plumage = plumage_order[i % plumage_order.size()] if plumage_order.size() > 0 else "white"
		bird.shape = shape_order[i % shape_order.size()] if shape_order.size() > 0 else "gull"
		bird.wing_scale = lerpf(size_min, size_max, rng.randf())
		bird.flap_speed = 6.4 + rng.randf_range(0.0, 3.2)
		if flyover:
			var t0 := float(i) / float(maxi(count, 1))
			var offset := (path_end - path_start) * (t0 - 0.5) * path_stagger
			bird.flyover = true
			bird.path_start = path_start + offset
			bird.path_end = path_end + offset
			bird.path_seconds = path_seconds
			bird.path_interval = path_interval
			bird.path_delay = path_delay + float(i) * path_interval / float(maxi(count, 1))
			bird.path_sway = path_sway
			bird.phase = rng.randf_range(-PI, PI)
			bird.position = bird.path_start
		else:
			bird.flight_center = flight_center + Vector3(rng.randf_range(-0.08, 0.08) * radius.x, 0.0, rng.randf_range(-0.08, 0.08) * radius.y)
			var lane := float(i % 3) / 2.0
			var scale_r := rng.randf_range(0.72, 1.0)
			var r := Vector2(radius.x * scale_r, radius.y * scale_r)
			if orbit_flip_count > 0 and i % 2 == 1:
				r = Vector2(r.y, r.x)
			bird.radius = r
			bird.altitude = altitude - origin_y + lane * altitude_spread + rng.randf_range(-0.25, 0.25)
			bird.speed = speed * rng.randf_range(0.82, 1.18) * (1.0 if (orbit_flip_count == 0 or i % 2 == 0) else -1.0)
			if absf(bird.speed) < 0.12:
				bird.speed = 0.12
			bird.phase = phase_offset + float(i) * 0.93 + rng.randf_range(-0.2, 0.2)
		add_child(bird)
		_birds.append(bird)
	visible = not suppressed
	_shown = -1
	if flyover and _hour < 0.0:
		# 未拿到时刻前先别让整条航线上的鸟停在起点闪一下。
		for bird in _birds:
			if is_instance_valid(bird):
				bird.sample(0.0)
				bird.visible = false
	if _hour >= 0.0:
		set_hour(_hour)

func set_hour(hour: float) -> void:
	_hour = hour
	var shown := 1 if hour >= 6.0 and hour < 18.0 else 0
	if shown == _shown:
		return
	_shown = shown
	_apply(shown == 1)

func set_interior_hidden(hidden: bool) -> void:
	if suppressed == hidden:
		return
	suppressed = hidden
	_apply(_hour >= 6.0 and _hour < 18.0)

func _apply(daytime: bool) -> void:
	var live := daytime and not suppressed
	visible = live
	for bird in _birds:
		if is_instance_valid(bird):
			bird.set_process(live)
			if bird.get("flyover") == true:
				if live:
					bird.sample(bird.elapsed)
				else:
					bird.sample(0.0)
					bird.visible = false
