extends Node3D
## 由游泳状态推进，预警起点、冲刺终点和冷却都属于这一潜。没有独立计时器或扣氧入口。
const Visual = preload("res://src/diving/fauna/danger_fish.gd")
const DEEP := 100.0
const WARNING := 2.4
const COOLDOWN := 10.0
const CONTACT := 1.15
const SPEED := 8.0
const LOSS := {"shark": 12.0, "hunter": 16.0}
var _map: Node3D
var _camera: Camera3D
var _water: float
var _kind := ""
var _phase := "idle"
var _remaining := 0.0
var _target := Vector3.ZERO
var _direction := Vector3.ZERO
var _fish: Node3D
var _hit := false
var _probe := PhysicsShapeQueryParameters3D.new()


static func species(map_id: String, depth: float) -> String:
	if depth >= DEEP: return "hunter"
	if map_id in ["dive_zone4", "dive_zone5"]: return "shark"
	return ""


func setup(region: Node3D, camera: Camera3D) -> void:
	_map = region
	_camera = camera
	_water = region.dive_water_level()
	_probe.shape = SphereShape3D.new()
	_probe.shape.radius = 0.8
	_probe.collision_mask = 1


func status() -> Dictionary:
	return {"kind": _kind, "phase": _phase, "remaining": _remaining,
		"position": global_position, "target": _target, "hit": _hit, "loss": LOSS.get(_kind, 0.0)}


## 旧图用游泳本身的盆地、沟底和建筑代理；家园用实体扫掠。两图均复核物理墙。
func _clear(a: Vector3, b: Vector3, radius := 0.8) -> bool:
	if _map.has_method("blocked"):
		var steps := maxi(1, ceili(a.distance_to(b) / 0.18))
		for i in steps + 1:
			if _map.blocked(a.lerp(b, float(i) / steps), radius): return false
	else:
		var bounds: Rect2 = _map.terrain_bounds.grow(-radius)
		if not bounds.has_point(Vector2(a.x,a.z)) or not bounds.has_point(Vector2(b.x,b.z)): return false
	var space := get_world_3d().direct_space_state
	_probe.shape.radius = radius
	_probe.transform = Transform3D(Basis.IDENTITY, a)
	_probe.motion = Vector3.ZERO
	if not space.intersect_shape(_probe, 1).is_empty(): return false
	_probe.motion = b - a
	if _probe.motion.is_zero_approx(): return true
	var cast := space.cast_motion(_probe)
	return cast.size() == 2 and cast[0] >= 1.0


func _warn(kind: String, diver: Vector3) -> void:
	# 优先从视野侧前方出现；整条鱼和冲刺走廊都必须容得下，狭小室内不生成。
	var forward := -_camera.global_basis.z
	forward.y = 0
	forward = forward.normalized()
	for angle in [0.76, -0.76, 0.0, 1.57, -1.57, 2.35, -2.35, PI]:
		var offset := forward.rotated(Vector3.UP, angle)
		var start := diver + offset * 9.0
		if not _clear(start + offset * 1.8, diver): continue
		_kind = kind
		_target = diver
		_direction = -offset
		global_position = start
		look_at(_target)
		if not is_instance_valid(_fish) or _fish.name != kind:
			if is_instance_valid(_fish): _fish.queue_free()
			_fish = Visual.new()
			_fish.name = kind
			add_child(_fish)
			_fish.build(kind == "shark")
		_phase = "warning"
		_remaining = WARNING
		_hit = false
		show()
		return
	_remaining = 0.7


func _break_off(hit: bool) -> void:
	_phase = "cooldown"
	_remaining = COOLDOWN
	_hit = hit


func advance(dt: float, diver: Vector3) -> float:
	var zone := species(_map.map_id, _water - diver.y)
	_remaining = maxf(0.0, _remaining - dt)
	if _phase == "idle":
		if zone != "" and _remaining <= 0.0: _warn(zone, diver)
		return 0.0
	if _kind != zone:
		hide()
		_kind = ""
		if _phase != "cooldown": _break_off(false)
	if _phase == "cooldown":
		# 冲过原目标后游离；碰到障碍就离场，不在玩家身边连续触发。
		if visible:
			var next := global_position + _direction * dt * 4.5
			if _remaining < COOLDOWN - 2.8 or not _clear(global_position, next + _direction * 1.3):
				hide()
			else:
				global_position = next
				_fish.swim(dt, false)
		if _remaining <= 0.0:
			_phase = "idle"
			_kind = ""
			_hit = false
		return 0.0
	_fish.swim(dt, _phase == "charge")
	if _phase == "warning":
		if diver.distance_to(_target) > 5.0:
			_break_off(false)
		elif _remaining <= 0.0:
			_phase = "charge"
			_remaining = global_position.distance_to(_target) / SPEED
		return 0.0
	var before := global_position
	var after := before.move_toward(_target, SPEED * dt)
	if not _clear(before, after + _direction * 1.3):
		_break_off(false)
		return 0.0
	global_position = after
	var closest := Geometry3D.get_closest_point_to_segment(diver, before, after)
	if closest.distance_to(diver) <= CONTACT and _clear(closest, diver, 0.08):
		_break_off(true)
		return LOSS[_kind]
	if after.is_equal_approx(_target): _break_off(false)
	return 0.0
