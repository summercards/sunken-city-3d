extends Interactable

var available: Callable
var activate: Callable
var model: Node3D

func configure(body: Node3D, use_query: Callable, command: Callable) -> void:
	model = body
	available = use_query
	activate = command
	id = "coffehouse/barista"
	label = "咖啡师"
	verb = "交谈"
	focus_anchor = "node"
	focus_offset = Vector3.UP * 0.8
	auto_radius = false
	set_meta("coffehouse_action", true)

func visual_root() -> Node3D:
	return model.body_pivot if is_instance_valid(model) else null

func can_interact() -> bool:
	return is_visible_in_tree() and bool(available.call())

func interact(_actor: Node3D) -> Dictionary:
	if can_interact(): return activate.call()
	return {"blocked": "请先坐到吧台座位上"}
