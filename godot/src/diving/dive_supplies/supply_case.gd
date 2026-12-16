extends Node3D
## 本次下潜的补给展示。奖励判定和存档归属外部控制器。

const ITEMS := {"oxygen": "Oxygen", "regulator": "Regulator", "net": "Net"}
const OPEN_ANGLE := -1.99
const STOWED := Vector3(0.0, 0.365, 0.0)
const RAISED := Vector3(0.0, 1.19, 0.095)
var _loot_id := "oxygen"
var _opening := false
var _opened := false
var _taken := false
var _wanted_open := false
var _motion: Tween
var _item: MeshInstance3D
@onready var _lid: MeshInstance3D = $Visual/Cover


func _ready() -> void:
	_select_item()
	if _wanted_open:
		open_lid()


func set_loot(id: String) -> void:
	if not ITEMS.has(id):
		push_warning("Unknown supply model: " + id)
		return
	_loot_id = id
	_taken = false
	_opened = false
	_opening = false
	_wanted_open = false
	if is_node_ready():
		if is_instance_valid(_motion):
			_motion.kill()
		_select_item()


func _select_item() -> void:
	_lid.rotation.x = 0.0
	for key: String in ITEMS:
		var mesh := $Visual.get_node(ITEMS[key]) as MeshInstance3D
		mesh.visible = key == _loot_id
		if mesh.visible:
			_item = mesh
			_item.position = STOWED
			_item.scale = Vector3.ONE * 0.354
			_item.rotation = Vector3.ZERO


func open_lid() -> void:
	if _opened or _opening:
		return
	if not is_instance_valid(_lid):
		_wanted_open = true
		return
	_opening = true
	_motion = create_tween()
	_motion.tween_property(_lid, "rotation:x", OPEN_ANGLE, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_motion.parallel().tween_property(_item, "position", RAISED, 0.66).set_delay(0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_motion.parallel().tween_property(_item, "scale", Vector3.ONE, 0.62).set_delay(0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_motion.parallel().tween_property(_item, "rotation:y", 0.27, 0.39).set_delay(0.24)
	_motion.tween_property(_item, "rotation:y", 0.0, 0.2).set_trans(Tween.TRANS_SINE)
	_motion.tween_callback(_finish_open)


func _finish_open() -> void:
	_opened = true
	_opening = false
	if _taken:
		_collect()


func take_loot() -> void:
	if _taken:
		return
	_taken = true
	if _opened:
		_collect()
	elif not _opening:
		open_lid()


func _collect() -> void:
	_motion = create_tween()
	_motion.tween_property(_item, "position:y", 1.52, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_motion.parallel().tween_property(_item, "scale", Vector3.ONE * 0.015, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_motion.tween_callback(_item.hide)
