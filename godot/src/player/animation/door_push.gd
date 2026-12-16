extends RefCounted
## 推的是门板，不去够放大后高过头顶的把手。只采样一次性动作，不持有场景。
const ID := "door_push"
const DURATION := 1.38
const CONTACT := 0.34

func sample(actor, delta: float) -> void:
	var t := minf(1.0, float(actor.action_progress()) + delta / DURATION)
	var reach := smoothstep(0.04, CONTACT, t) * (1.0 - smoothstep(0.56, 0.97, t))
	var press := smoothstep(0.20, 0.47, t) * (1.0 - smoothstep(0.48, 0.83, t))
	actor.right_arm.rotation = Vector3(-1.17 * reach - 0.24 * press, 0,
		lerpf(float(actor._avatar_factors.arm_rest), 0.12, reach))
	actor.right_elbow.rotation.x = -0.66 * reach + 0.42 * press
	actor.left_arm.rotation.x = 0.28 * press
	actor.body_pivot.rotation.x = 0.095 * press
	actor.head_pivot.rotation.x = -0.13 * press
