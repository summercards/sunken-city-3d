extends Interactable
## Same E / click arbitration as other shore and room interactables. No inventory writes here.
var pickup: Callable
var available: Callable

func can_interact() -> bool:
	return available.is_valid() and bool(available.call())

func interact(_actor: Node3D) -> Dictionary:
	if not can_interact() or not pickup.is_valid(): return {"blocked": "请靠近这件收藏品"}
	var result: Dictionary = pickup.call()
	return {"event": "keepsake_pickup"} if result.get("ok", false) else {"blocked": str(result.get("reason", "无法拾取"))}
