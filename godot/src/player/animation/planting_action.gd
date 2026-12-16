extends RefCounted
## 捏一粒种子，蹲下点种，手掌向内拢土。只采样已成功的动作。
func sample(a, delta: float) -> void:
	a._farm_action_left = maxf(0.0, a._farm_action_left-delta)
	var t: float = 1.0-a._farm_action_left/1.1
	var bend := smoothstep(0.0,0.38,t) * (1.0-smoothstep(0.70,1.0,t))
	var press := sin(PI * clampf((t-0.32)/0.31,0.0,1.0))
	var pat := sin(PI * clampf((t-0.59)/0.30,0.0,1.0))
	a.body_pivot.rotation.x = bend*0.38 + press*0.06
	a.ground_farm_stance(1.60*bend + 0.12*press)
	a.head_pivot.rotation.x = 0.16*bend
	a.left_arm.rotation.x = -0.67*bend - 0.24*pat
	a.left_elbow.rotation.x = -0.48*bend
	a.right_arm.rotation.x = -1.03*bend + 0.30*press
	a.right_arm.rotation.z = float(a._avatar_factors.arm_rest) - 0.32*bend - 0.22*pat
	a.right_elbow.rotation.x = -0.41*bend + 0.37*press
