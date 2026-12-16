extends SceneTree
## Real home platform, actual input solver, actual capsule. Keep the shot independent of aim.
const DT := 1.0 / 60.0
var checks := 0
var errors := 0
var region
var controller
var visual
var camera: Camera3D
var actor: Character
var film_frame := 0

# Optional review footage: use a side view for rendering only. Restore the
# controller camera before the next input sample (W/S are camera relative).
func record_heading() -> void:
	var original := camera.global_transform
	var original_fov := camera.fov
	camera.fov = 43.0
	var pos: Vector3 = region.dive_position()
	camera.global_position = pos + Vector3(3.95, 0.46, -1.70)
	camera.look_at(pos)
	await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://outputs/heading_%04d.jpg" % film_frame
	if root.get_texture().get_image().save_jpg(path, 0.94) != OK: errors += 1
	film_frame += 1
	camera.global_transform = original
	camera.fov = original_fov

func _init() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("[diver-touch] FAIL ",label)
		errors += 1

func step(axis: Vector3) -> Dictionary:
	controller.set_motion_input(axis)
	controller.step_swim(DT)
	actor._process(DT)
	camera.global_position = region.dive_position()+Vector3(2.7,0.74,-2.39)
	visual.sample_presentation(DT)
	return visual.dive_pose_state()

func shot(title: String) -> void:
	camera.global_position = region.dive_position() + Vector3(2.7,0.74,-2.39)
	camera.look_at(region.dive_position()+Vector3.UP*0.22)
	camera.fov = 42.0
	check(actor.body_pivot.is_visible_in_tree() and camera.is_position_in_frustum(actor.body_pivot.global_position+Vector3.UP*0.7),"visible swimmer "+title)
	await process_frame
	await RenderingServer.frame_post_draw
	var status: Error = root.get_texture().get_image().save_png("res://outputs/touch_"+title+".png")
	check(status == OK,"screenshot "+title)

# Compare the visible skeleton (including the gear layer), not just the controller yaw.
func check_heading() -> void:
	var record := OS.get_environment("FULL") == "1"
	var origin := Vector3(12, 87, 14)
	region.debug_teleport(origin)
	camera.global_basis = Basis.IDENTITY
	visual.set_capture_pose(0, false)
	var paths := {"dive": Vector3(0,-1,-1), "level": Vector3.FORWARD, "right": Vector3.RIGHT,
		"turn": Vector3.LEFT, "rise": Vector3.UP, "down": Vector3.DOWN, "recover": Vector3.FORWARD}
	for label in paths:
		var worst_body := 1.0
		var worst_face := 1.0
		var jump := 0.0
		var previous := actor.body_pivot.global_basis.y.normalized()
		for i in 71:
			var before: Vector3 = region.dive_position()
			step(paths[label])
			var motion := before.direction_to(region.dive_position())
			var body := actor.body_pivot.global_basis.y.normalized()
			jump = maxf(jump, previous.angle_to(body))
			previous = body
			if record: await record_heading()
			if i < 52: continue
			worst_body = minf(worst_body, motion.dot(body))
			worst_face = minf(worst_face, motion.dot(actor.mask.global_basis.z.normalized()))
		print("[heading] ",label," body=",worst_body," mask=",worst_face," jump_deg=",rad_to_deg(jump))
		check(worst_body > 0.94 and worst_face > 0.80, label + "：持道具时躯干和面罩朝实际游向")
		check(jump < deg_to_rad(35.0), label + "：转向连续，俯冲不翻身")
		if label in ["dive","recover"]:
			await shot(label)
			camera.global_basis = Basis.IDENTITY
	for i in 58: step(Vector3.BACK)
	check(actor.swim_reverse > 0.9 and actor.global_basis.z.dot(Vector3.FORWARD) > 0.98, "S 倒蹼保留朝向")
	var destination: Vector3 = region.dive_position() + Vector3(1, 0, 7)
	check(controller.swim_to(destination), "倒游转向点击路线")
	for i in 55: step(Vector3.ZERO)
	check(actor.swim_reverse < 0.05 and actor.body_pivot.global_basis.y.normalized().dot(controller.velocity.normalized()) > 0.96,
		"点击接管倒游后头朝目标，不再倒着游")
	visual.set_capture_pose(-1, false)
	controller.cancel_navigation()
	region.debug_teleport(origin)
	camera.global_basis = Basis.IDENTITY
	for i in 62: step(Vector3.FORWARD)
	for i in 58: step(Vector3.BACK)
	check(actor.swim_reverse > 0.9 and controller.request_auto_surface(), "深水倒蹼时可交给自动上浮")
	step(Vector3.ZERO)
	check(controller.auto_surfacing() and not controller.snapshot().swim_response.reverse, "自动上浮首帧就退出倒游")
	for i in 55: step(Vector3.ZERO)
	check(actor.swim_reverse < 0.05 and controller.velocity.y > 0.0 and actor.body_pivot.global_basis.y.normalized().dot(controller.velocity.normalized()) > 0.94, "自动上浮时身体顺着实际升向")
	controller.cancel_navigation()

func run() -> void:
	region = preload("res://scenes/underwater/sunroom_region.tscn").instantiate()
	root.add_child(region)
	await physics_frame
	await physics_frame
	region.get_node("RegionHUD").hide()
	check(region.begin_dive(Vector3(0,101.5874,12)),"start real dive")
	await process_frame
	controller = region.dive_controller
	controller.set_process(false)
	controller.set_physics_process(false)
	visual = region.get_node("DiverVisual")
	visual.set_process(false)
	camera = controller.camera
	camera.make_current()
	actor = controller.character
	actor.set_diving(true)
	actor.show()
	actor.set_process(false)
	controller.yaw = 0.0
	region.debug_teleport(Vector3(0.0,54.5,12.0))
	actor.set_process(false)
	var states: Array[String] = []
	var max_knee := 0.0
	var state: Dictionary = {}
	var recorded_land := false
	for frame in 200:
		state = step(Vector3.DOWN if frame < 153 else Vector3.ZERO)
		if not states.has(state.phase):
			states.append(state.phase)
			print("phase ",state.phase," at ",region.dive_position()," gap ",state.clearance," impact ",state.impact_speed)
		if state.phase=="prepare" and state.phase_time > 0.14 and not states.has("pre_shot"):
			states.append("pre_shot")
			await shot("prepare")
		if state.phase=="land":
			max_knee = maxf(max_knee,state.knee_angle)
			if state.phase_time >= 0.13 and not recorded_land:
				recorded_land = true
				await shot("land")
	check(states.has("swim") and states.has("prepare") and states.has("land") and states.has("rest"),"descent and settle "+str(states))
	check(state.phase=="rest" and state.weight>0.90,"actual steady rest "+str(state))
	check(state.clearance < 0.047 and state.impact_speed > 0.12,"real contact and incoming speed")
	check(max_knee>state.knee_angle+0.35,"landing flexion exceeds rest")
	await shot("rest")
	var start: Vector3 = region.dive_position()
	visual.set_capture_pose(0,true,start+Vector3(0,0,-4))
	for i in 24: step(Vector3.ZERO)
	var anchor: Marker3D = actor.item_socket.get_node("CaptureGrip").get_child(0).get_node("HoldAnchor")
	for action in ["pickup","open","air"]:
		var point := start+Vector3(0.41,0.12,-0.78)
		var hand: Node3D = actor.left_elbow.get_node("Hand")
		var before := hand.global_position.distance_to(point)
		var reach := 0.0
		var best := before
		var marked := false
		visual.dive_interact(action,point)
		for frame in 100:
			state = step(Vector3.ZERO)
			reach = maxf(reach,state.reach)
			best = minf(best,hand.global_position.distance_to(point))
			if not marked and state.reach>0.9 and frame >= (51 if action=="air" else 23):
				marked = true
				await shot(action)
		check(reach>0.98 and state.interaction=="" and best<before-0.06,action+" extended and released "+str([reach,best,before]))
		check(absf(actor.left_arm.rotation.y)<0.002 and absf(actor.left_elbow.rotation.y)<0.002,"left hand released cleanly "+action)
		check(anchor.global_position.distance_to(actor.item_socket.global_position)<0.001,"held alignment "+action)
	check(region.dive_position().distance_to(start)<0.02,"pose never translates gameplay capsule")
	for i in 80:
		state = step(Vector3.UP)
		if state.phase == "push" and not states.has("push") and state.phase_time>0.14:
			states.append("push")
			await shot("push")
	check(states.has("push") and state.phase == "swim" and state.weight < 0.02,"push then swim")
	# Locate an open column with a visible floor well below the swim-depth limit.
	var depth_checked := false
	for x in range(-45,46,5):
		if depth_checked: break
		for z in range(-45,46,5):
			var bottom := Vector3(x,region.viewer_min_y+0.07,z)
			var ray := PhysicsRayQueryParameters3D.create(bottom+Vector3.UP,bottom+Vector3.DOWN*12.0,1)
			var hit := root.world_3d.direct_space_state.intersect_ray(ray)
			if hit.is_empty() or float(hit.position.y)>bottom.y-3.0: continue
			region.debug_teleport(bottom)
			for i in 40: state = step(Vector3.DOWN)
			if absf(region.dive_position().y-region.viewer_min_y)>0.025: continue
			check(state.phase=="swim" and not state.support.is_finite(),"depth limit without floor")
			print("free column ",region.dive_position()," bottom ",hit.position)
			depth_checked = true
			break
	check(depth_checked,"depth-limit case exercised")
	await check_heading()
	region.queue_free()
	await process_frame
	print("[diver-touch] %d checks, %d failures" % [checks,errors])
	quit(1 if errors else 0)
