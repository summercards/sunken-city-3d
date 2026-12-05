extends Interactable

var stool: Node3D
var seat_marker: Marker3D
var stand_marker: Marker3D
var available: Callable
var activate: Callable

func configure(stool_node: Node3D, use_query: Callable, command: Callable) -> void:
	stool = stool_node
	available = use_query
	activate = command
	id = "coffehouse/" + String(stool.name)
	label = "吧台座位"
	verb = "坐下"
	# 精确资格以 Stand 周围 0.65 米为准；触发器只做覆盖该范围的粗筛。
	focus_radius = 1.32
	focus_anchor = "node"
	auto_radius = false
	seat_marker = stool.get_node("Seat") as Marker3D
	stand_marker = stool.get_node("Stand") as Marker3D
	set_meta("coffehouse_action", true)

func focus_position() -> Vector3:
	return seat_marker.global_position

func visual_root() -> Node3D:
	return stool.get_node_or_null("Visual") as Node3D

func can_interact() -> bool:
	return is_visible_in_tree() and bool(available.call(self))

func interact(_actor: Node3D) -> Dictionary:
	if can_interact(): return activate.call(self)
	return {"blocked": "请走到吧凳的外侧"}
