extends Interactable

var available: Callable
var activate: Callable
var model: Node3D

func configure(body: Node3D, actor_id: String, actor_label: String, use_query: Callable, command: Callable) -> void:
	model = body
	available = use_query
	activate = command
	id = actor_id
	label = actor_label
	verb = "交谈"
	focus_anchor = "node"
	focus_offset = Vector3.UP * 0.8
	auto_radius = false
	set_meta("coffehouse_action", true)

func visual_root() -> Node3D:
	return model.body_pivot if is_instance_valid(model) else null

func focus_position() -> Vector3:
	return (model.global_position if is_instance_valid(model) else global_position) + focus_offset

func can_interact() -> bool:
	return is_instance_valid(model) and model.is_visible_in_tree() and is_visible_in_tree() and bool(available.call())

func interact(_actor: Node3D) -> Dictionary:
	if can_interact(): return activate.call()
	return {"blocked": "请先坐到吧台座位上"}
