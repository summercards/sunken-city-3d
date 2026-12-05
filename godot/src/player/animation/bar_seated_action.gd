extends RefCounted

const Dimensions = preload("res://src/avatar/avatar_dimensions.gd")

func sample(a, _delta: float) -> void:
	# 角色根位在坐垫之上 2 厘米；骨盆按体型高度反算，双腿朝 +Z 伸出凳沿。
	const HIP_LIFT := 0.075 * Dimensions.SCALE - 0.02
	a.body_pivot.rotation = Vector3.ZERO
	a.body_pivot.position = Vector3(0.0, HIP_LIFT - float(a._avatar_factors.hip_y), 0.0)
	for pair in [[a.left_leg, a.left_knee], [a.right_leg, a.right_knee]]:
		pair[0].rotation = Vector3(-1.53, 0.0, 0.0)
		pair[1].rotation = Vector3(1.66, 0.0, 0.0)
	for pair in [[a.left_arm, a.left_elbow], [a.right_arm, a.right_elbow]]:
		pair[0].rotation.x = -0.45
		pair[1].rotation.x = -0.51
