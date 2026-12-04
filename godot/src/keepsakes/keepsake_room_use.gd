extends Interactable
## Optional room function for an already-placed keepsake.
## Ordinary room decorations do not get a pickup trigger once committed.
var use: Callable
var available: Callable
var function_id := ""

func can_interact() -> bool:
	return available.is_valid() and bool(available.call()) and use.is_valid()

func interact(_actor: Node3D) -> Dictionary:
	if not can_interact(): return {"blocked": "这个物品当前不可使用"}
	var result: Variant = use.call(function_id)
	return result if result is Dictionary else {"blocked": "这个物品当前没有可用功能"}
