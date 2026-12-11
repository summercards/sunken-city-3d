extends Interactable
## 只转发已注册的场景使用；既不拾取也不写库存。
var use: Callable
var available: Callable

func visual_root() -> Node3D:
	return get_parent().get_node_or_null("Visual") as Node3D

func can_interact() -> bool:
	return available.is_valid() and bool(available.call()) and use.is_valid()

func interact(_actor: Node3D) -> Dictionary:
	if not can_interact(): return {"blocked": "这个物品当前不可使用"}
	var result: Dictionary = use.call()
	if not result.get("ok", false): return {"blocked": str(result.get("reason", "这个物品当前不可使用"))}
	return {"event": "keepsake_use"}
