extends RefCounted
## 同一连续地速相位，平滑混合步行与短步轻跑；不修改玩法根位移。
func sample(a, _delta: float) -> void:
	var phase: float = a.walk_phase()
	# 地速归零时保留相位，但双脚落地。高于步频下限后逐步恢复全步幅。
	var weight: float = a.gait_weight
	var s := sin(phase) * weight
	var c := cos(phase) * weight
	var jog: float = a.run_blend() * weight
	# 轻跑：步幅随「地速倍率 ÷ 步频倍率」放大，手臂反而收窄、改用回收腿与屈肘区分。
	# 2026-11-11 地速倍率 1.12→1.456 后，若仍按 1.12 给腿摆，腿只摆 31° 而身体每步
	# 要跨 0.79 m（走路 0.62 m），看上去就是「腿没迈开、人滑出去」。因此腿摆取
	# 0.54 × 1.456 / 1.15 = 0.684 rad（39°），臂摆仍从 0.66 收到 0.55。
	var arm_swing := lerpf(0.66, 0.55, jog)
	var stride := lerpf(0.54, 0.54 * 1.456 / 1.15, jog)
	a.left_arm.rotation.x = s * arm_swing
	a.right_arm.rotation.x = -s * arm_swing
	a.left_leg.rotation.x = -s * stride
	a.right_leg.rotation.x = s * stride
	var knee_lift := lerpf(0.48, 0.86, jog)
	var knee_rest := 0.10 * jog
	a.left_knee.rotation.x = knee_rest + maxf(0.0, -s) * knee_lift + maxf(0.0, c) * 0.08
	a.right_knee.rotation.x = knee_rest + maxf(0.0, s) * knee_lift + maxf(0.0, -c) * 0.08
	var elbow_rest := lerpf(-0.075, lerpf(-0.18,-0.82,jog), weight)
	a.left_elbow.rotation.x = elbow_rest - maxf(0.0, s) * 0.12
	a.right_elbow.rotation.x = elbow_rest - maxf(0.0, -s) * 0.12
	a.body_pivot.rotation.x = lerpf(0.045, 0.12, jog) * weight + absf(c) * 0.015
	a.body_pivot.rotation.z = s * lerpf(0.032, 0.024, jog)
	a.body_pivot.position.y = absf(s) * lerpf(0.024, 0.032, jog)
	a.head_pivot.rotation.z = -s * 0.025
	a.head_pivot.rotation.x = -absf(s) * 0.02 - jog * 0.035
