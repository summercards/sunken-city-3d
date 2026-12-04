@tool
extends "res://src/world/sea_supply_zone.gd"
## 水上建筑 005 的空间桥接：Visual/Above 下的手工泊位与行走面由场景拥有。

func _register() -> void:
	super._register()
	var above := get_node_or_null("Visual/Above")
	if above is Node3D:
		models = above

func _ensure_blockers() -> void:
	pass

func rebuild_blockers(water_y: float, height := 1.6) -> void:
	water_block_rects.clear()
	var stack: Array = [self]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node.get_script() == BlockerSet:
			var blocker := node as Node3D
			blocker.rebuild(water_y, height)
			for rect in blocker.rects_world:
				water_block_rects.append(rect)
		stack.append_array(node.get_children())
