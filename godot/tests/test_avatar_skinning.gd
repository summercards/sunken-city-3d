extends SceneTree
## Topology + real skin weights + bone-only deformation, then current action poses.
const Catalog=preload("res://src/avatar/avatar_catalog.gd")
var checks:=0
var failures:=0
var actor
var skeleton: Skeleton3D
var camera: Camera3D
var caption: Label

func _init() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok: failures+=1
	print("[avatar-skinning] ","PASS " if ok else "FAIL ",label)

func _edge(edges: Dictionary, a: int, b: int) -> void:
	var key: String="%d/%d" % [mini(a,b),maxi(a,b)]
	edges[key]=int(edges.get(key,0))+1

var body_report := {}
var reference_indices := PackedInt32Array()

func topology() -> void:
	var id := "whole body"
	var mesh: MeshInstance3D = skeleton.body_mesh()
	var arrays := mesh.mesh.surface_get_arrays(0)
	var data := {"vertices": arrays[Mesh.ARRAY_VERTEX], "indices": arrays[Mesh.ARRAY_INDEX],
		"normals": arrays[Mesh.ARRAY_NORMAL], "weights": arrays[Mesh.ARRAY_WEIGHTS], "bones": arrays[Mesh.ARRAY_BONES]}
	reference_indices = data.indices
	var source: Dictionary = skeleton.body_surface_data()
	check(source.vertices==data.vertices and source.indices==data.indices,"region queries address the rendered buffers")
	check(mesh.visible and skeleton.find_children("*","MeshInstance3D",true,false).size()==1,"one visible body without segment copies")
	for name in ["Shirt","Pelvis"]:
		check(actor.body_pivot.get_node("AvatarBody/"+name).mesh==null,"no hidden duplicate "+name)
	check(mesh.mesh is ArrayMesh and mesh.mesh.get_surface_count()==1 and mesh.skin!=null,"one skinned surface "+id)
	check(mesh.get_node(mesh.skeleton)==skeleton,"mesh uses actual Skeleton3D "+id)
	var edges: Dictionary={}; var adjacency: Dictionary={}
	var positions: PackedVector3Array=data.vertices
	var indices: PackedInt32Array=data.indices
	for i in range(0,indices.size(),3):
		var a: int=indices[i]; var b: int=indices[i+1]; var c: int=indices[i+2]
		_edge(edges,a,b); _edge(edges,b,c); _edge(edges,c,a)
		for pair in [[a,b],[b,c],[c,a],[b,a],[c,b],[a,c]]:
			if not adjacency.has(pair[0]): adjacency[pair[0]]=[]
			adjacency[pair[0]].append(pair[1])
	var directed := {}
	var volume := 0.0
	var degenerate := 0
	for t in range(0,indices.size(),3):
		var a := positions[indices[t]]; var b := positions[indices[t+1]]; var c := positions[indices[t+2]]
		volume += a.dot(c.cross(b))/6.0
		if (c-a).cross(b-a).length_squared() < 1e-16: degenerate += 1
		for j in 3: directed[Vector2i(indices[t+j],indices[t+(j+1)%3])] = true
	check(degenerate==0 and volume>0 and directed.size()==indices.size(),"nondegenerate outward oriented faces bad=%d volume=%.4f"%[degenerate,volume])
	check(positions.size()-edges.size()+indices.size()/3==2,"genus zero body without internal caps")
	var closed:=true
	for count in edges.values(): closed=closed and count==2
	check(closed,"closed welded surface, no open elbow/knee ring "+id)
	var visited: Dictionary={0:true}; var queue: Array=[0]
	while not queue.is_empty():
		var at: int=queue.pop_back()
		for next in adjacency[at]:
			if not visited.has(next): visited[next]=true; queue.append(next)
	check(visited.size()==positions.size(),"all vertices form one connected surface "+id)
	body_report={"vertices":positions.size(),"edges":edges.size(),"triangles":indices.size()/3,"connected":visited.size()==positions.size(),"closed":closed,"degenerate":degenerate}
	for part in skeleton.limb_ids():
		var region: Dictionary = source.regions[part]
		check(skeleton.limb_mesh(part)==mesh and region.port.size()==24,"shared skin "+part)
		var loops: Array = [region.port]
		var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		for ring in region.rings:
			if absf(uv2[region.ids[ring.start]].y)<0.00001: loops.append(region.ids.slice(ring.start,ring.start+ring.count))
		check(loops.size()==2,"wrist or ankle ring "+part)
		for loop in loops:
			var connected: bool = loop.size()==24
			for j in loop.size():
				var edge := Vector2i(loop[j],loop[(j+1)%loop.size()])
				connected = connected and directed.has(edge) and directed.has(Vector2i(edge.y,edge.x))
			check(connected,"shared ring edges on both sides "+part)
	var valid:=true; var blended:=0
	for i in positions.size():
		var total:=0.0; var influences:=0
		for j in 4:
			var weight: float=source.weights[i*4+j]; var bone: int=data.bones[i*4+j]
			valid=valid and is_finite(weight) and weight>=0 and bone>=0 and bone<skeleton.get_bone_count()
			total+=weight
			if weight>0.001: influences+=1
		valid=valid and absf(total-1.0)<0.00001 and absf(data.weights[i*4]+data.weights[i*4+1]+data.weights[i*4+2]+data.weights[i*4+3]-1.0)<4.0/65535.0
		if influences>1: blended+=1
	check(valid and blended>=4*144,"normalized multi-bone joint weights "+id+" blended="+str(blended))
	# Godot's clockwise triangle convention must agree with its own primitive.
	var primitive:=SphereMesh.new().get_mesh_arrays()
	var pv: PackedVector3Array=primitive[Mesh.ARRAY_VERTEX]; var pn: PackedVector3Array=primitive[Mesh.ARRAY_NORMAL]; var pi: PackedInt32Array=primitive[Mesh.ARRAY_INDEX]
	var expected:=0.0
	for t in range(0,pi.size(),3):
		var n: Vector3=(pv[pi[t+1]]-pv[pi[t]]).cross(pv[pi[t+2]]-pv[pi[t]])
		if n.length()>0.000001: expected=signf(n.dot(pn[pi[t]])); break
	var wrong:=0
	for t in range(0,indices.size(),3):
		var a: int=indices[t]; var b: int=indices[t+1]; var c: int=indices[t+2]
		var n: Vector3=(positions[b]-positions[a]).cross(positions[c]-positions[a])
		if n.dot(data.normals[a])*expected<-0.00000001:
			if wrong<8: print("bad normal ",a," ",b," ",c," ",positions[a])
			wrong+=1
	check(wrong==0,"outward normals and front-face winding "+id+" wrong="+str(wrong))

func shot(id: String, text: String) -> void:
	if DisplayServer.get_name()=="headless": return
	caption.text=text
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://outputs/avatar-skin-"+id+".png")==OK,"real renderer "+id)

# Check the posed surface, not just its unscaled bind-pose profile.
func heel_clear(points: PackedVector3Array, data: Dictionary) -> bool:
	var contour := PackedVector2Array()
	for ring in data.rings:
		if ring.count == 1 or data.uv2[ring.start].y < -0.14 * actor.Dimensions.SCALE: continue
		var heel: Vector3 = points[ring.start + int(ring.count * 0.75)]
		contour.append(Vector2(heel.z, heel.y))
	for i in contour.size()-1:
		for j in range(i+2, contour.size()-1):
			if Geometry2D.segment_intersects_segment(contour[i], contour[i+1], contour[j], contour[j+1]) != null:
				return false
	return true

func fit_contract() -> void:
	var k: float = actor.Dimensions.SCALE
	var support = preload("res://tests/avatar_customization_support.gd")
	for kind in ["balanced", "pear", "athletic", "soft"]:
		for build in [0.0, 1.0]:
			var palm_widths: Array[float] = []
			for girth in [0.0, 1.0]:
				var profile: Dictionary = support.profile({"body_type":kind}, {"body_build":build, "arm_girth":girth, "leg_length":1.0-girth})
				actor.apply_avatar(profile)
				actor._reset_action_pose()
				var label := "%s build=%s girth=%s" % [kind, build, girth]
				var regions: Dictionary = skeleton.body_surface_data().regions
				check(skeleton.body_mesh().mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]==reference_indices,"stable topology "+label)
				var arm: Dictionary = skeleton.surface_data("arm.R")
				var points: PackedVector3Array = skeleton.deformed_points("arm.R")
				var widths := {}
				for ring in arm.rings:
					if ring.count == 1: continue
					var offset := roundi(arm.uv2[ring.start].y * 1000 / k)
					widths[offset] = points[ring.start].distance_to(points[ring.start + int(ring.count/2)])
				palm_widths.append(widths[0])
				check(widths[0] >= 0.94*widths[-27] and widths[13] > 0.90*widths[0], "wrist supports palm " + label)
				var leg: Dictionary = skeleton.surface_data("leg.R")
				var foot: Node3D = actor.right_knee.get_node("Foot")
				var sole := PackedVector3Array()
				for vertex in skeleton.deformed_points("leg.R", "foot"):
					if absf(vertex.y) < 0.0005: sole.append(vertex)
				var box: AABB = support.bounds(sole)
				check(sole.size() >= 20 and box.size.x > .05*k and box.size.z > .11*k, "flat sole contact patch " + label)
				for pitch in [0.75, 1.04, 1.33, 1.45]:
					foot.rotation.x = pitch
					actor.sync_visual_pose()
					var ankle := skeleton.get_bone_global_pose(skeleton.find_bone("leg.R.tip"))
					check(ankle.is_equal_approx(actor.body_pivot.global_transform.affine_inverse() * foot.global_transform), "foot equipment follows shoe " + label)
					check(heel_clear(skeleton.deformed_points("leg.R"), leg), "heel contour does not cross %.2f " % pitch + label)
				for pose in ["idle", "walking", "rowing", "harvesting", "swimming"]:
					support.sample_action(actor, pose, 0.52)
					for id in skeleton.limb_ids():
						var trunk := "Shirt" if id.begins_with("arm") else "Pelvis"
						var base: PackedVector3Array = skeleton.deformed_points(trunk)
						var branch: PackedVector3Array = skeleton.deformed_points(id)
						var shared := 0
						for index in regions[id].port:
							var at: int = regions[trunk].ids.find(index)
							if at>=0 and base[at].is_equal_approx(branch[regions[id].ids.find(index)]): shared+=1
						check(shared==24,"posed weld %s %s %s shared=%d"%[pose,id,label,shared])
				support.sample_action(actor, "idle", 0.0)
			check(palm_widths[1] > 1.2*palm_widths[0], "palm follows independent arm slider " + kind)
	actor.apply_avatar({})
	actor._reset_action_pose()

func run() -> void:
	var world:=Node3D.new(); root.add_child(world)
	var env:=WorldEnvironment.new(); env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR; env.environment.background_color=Color("#eee9da")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color=Color.WHITE; env.environment.ambient_light_energy=0.65; world.add_child(env)
	var sun:=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-40,-25,0); sun.light_energy=0.8; world.add_child(sun)
	actor=preload("res://src/player/character.gd").new(); world.add_child(actor); actor.build(); actor.set_process(false); actor._reset_action_pose()
	skeleton=actor.limb_skinning
	check(skeleton.get_bone_count()==21,"four hierarchical chains plus independent stretch helpers")
	for control in [actor.left_arm,actor.right_arm,actor.left_leg,actor.right_leg]:
		check(control.find_children("*","MeshInstance3D",true,false).is_empty(),"pose controls contain no old segment/joint meshes "+control.name)
	topology()
	var original_mesh: Mesh = skeleton.body_mesh().mesh
	actor.apply_avatar({"appearance":{"top":"vest"}})
	check(skeleton.body_mesh().mesh==original_mesh and actor.limb_skinning==skeleton,"outfit keeps geometry and skeleton")
	actor.apply_avatar({})
	for id in skeleton.limb_ids():
		var material: ShaderMaterial = skeleton.limb_mesh(id).material_override
		check(is_equal_approx(material.get_shader_parameter("body_scale"), actor.Dimensions.SCALE), "clothing reads UV2 in reference units " + id)
		var surface: Dictionary = skeleton.surface_data(id)
		# Use anatomical offsets in reference millimetres, not ring ordinals.
		var spans := {}
		for ring in surface.rings:
			if ring.count == 1: continue
			var box := AABB(surface.vertices[ring.start], Vector3.ZERO)
			for j in int(ring.count): box = box.expand(surface.vertices[ring.start + j])
			spans[roundi(surface.uv2[ring.start].y * 1000 / actor.Dimensions.SCALE)] = box.size
		if id.begins_with("arm"):
			check(spans[0].x < spans[0].z * 0.9 and spans[0].x < spans[-41].x * 1.3, "tapered wrist and flat palm " + id)
		else:
			check(spans[-14].z > spans[-32].z and spans[0].z < spans[-14].z * 1.45 and spans[24].z > spans[14].z, "gradual instep and supported toe " + id)
	fit_contract()
	var shape: CapsuleShape3D=actor.get_node("BodyCollision").shape
	check(is_equal_approx(shape.radius,actor.Dimensions.BODY_RADIUS) and is_equal_approx(shape.height,actor.Dimensions.BODY_HEIGHT),"gameplay capsule follows the body scale radius=%.3f height=%.3f"%[shape.radius,shape.height])
	var original: Dictionary={}
	for id in skeleton.limb_ids(): original[id]=skeleton.surface_data(id).vertices
	# Directly change a bone, without moving a control or a MeshInstance: this
	# proves that skin weights, rather than object transforms, bend the surface.
	var before: PackedVector3Array=skeleton.deformed_points("arm.L")
	var control_pose: Transform3D=actor.left_elbow.transform
	var bone: int=skeleton.find_bone("arm.L.lower")
	skeleton.set_bone_pose_rotation(bone,Quaternion(Vector3.RIGHT,-PI/2))
	var after: PackedVector3Array=skeleton.deformed_points("arm.L")
	var moved:=0
	for i in before.size():
		if before[i].distance_to(after[i])>0.01: moved+=1
	check(moved>200 and actor.left_elbow.transform==control_pose,"bone alone deforms the connected arm")
	actor.sync_visual_pose()
	for degrees in [0,30,60,90,120]:
		actor.left_elbow.rotation.x=-deg_to_rad(degrees); actor.right_elbow.rotation.x=-deg_to_rad(degrees)
		actor.left_knee.rotation.x=deg_to_rad(degrees); actor.right_knee.rotation.x=deg_to_rad(degrees)
		actor.sync_visual_pose()
		for id in skeleton.limb_ids():
			var points: PackedVector3Array=skeleton.deformed_points(id)
			var valid:=true
			for point in points: valid=valid and point.is_finite() and point.length()<3
			check(valid and skeleton.surface_data(id).vertices==original[id],"bone-deformed finite surface; rest vertices immutable %s %d" % [id,degrees])
			var data: Dictionary=skeleton.surface_data(id)
			var joint: float=actor.Dimensions.UPPER_ARM if str(id).begins_with("arm") else actor.Dimensions.THIGH
			for ring in data.rings:
				if absf(float(ring.distance)-joint)>0.000001: continue
				var center:=Vector3.ZERO
				for j in int(ring.count): center+=points[int(ring.start)+j]
				center/=float(ring.count)
				var radius:=INF
				for j in int(ring.count): radius=minf(radius,center.distance_to(points[int(ring.start)+j]))
				check(radius>0.008,"joint retains cross-section volume %s %d radius=%.4f" % [id,degrees,radius])
	actor._reset_action_pose()
	var appearance:=Catalog.defaults(); appearance.merge({"top":"vest","top_color":"plum","bottom":"trousers","bottom_color":"navy","hat":"none"},true)
	actor.apply_appearance(appearance)
	check(skeleton==actor.limb_skinning and skeleton.get_bone_count()==21,"changing outfit preserves rig and weights")
	camera=Camera3D.new(); camera.projection=Camera3D.PROJECTION_ORTHOGONAL; camera.size=1.8; camera.current=true
	world.add_child(camera); camera.position=Vector3(2.8,1.65,4.3); camera.look_at(Vector3.UP*0.7)
	var ui:=CanvasLayer.new(); root.add_child(ui); caption=Label.new(); caption.position=Vector2(36,25)
	caption.add_theme_font_override("font",preload("res://src/ui/ui_font.gd").embedded()); caption.add_theme_font_size_override("font_size",28); caption.add_theme_color_override("font_color",Color("#625744")); ui.add_child(caption)
	await shot("01-neutral","连续蒙皮网格 · 原比例站姿")
	if DisplayServer.get_name()!="headless":
		var image0:=root.get_texture().get_image()
		var region:=Rect2i(0,200,image0.get_width(),image0.get_height()-200)
		var before_pixels:=image0.get_region(region).get_data()
		var static_control: Transform3D=actor.left_elbow.transform
		skeleton.set_bone_pose_rotation(skeleton.find_bone("arm.L.lower"),Quaternion(Vector3.RIGHT,-PI/2))
		await shot("bone-only","仅旋转骨骼 · 控制节点和网格对象均不移动")
		var after_pixels:=root.get_texture().get_image().get_region(region).get_data()
		var changed:=0
		for i in range(0,before_pixels.size(),4):
			if before_pixels[i]!=after_pixels[i] or before_pixels[i+1]!=after_pixels[i+1] or before_pixels[i+2]!=after_pixels[i+2]: changed+=1
		check(changed>100 and actor.left_elbow.transform==static_control,"real GPU frame responds to bone only; changed pixels="+str(changed))
		actor.sync_visual_pose()
	for pair in [["palm", actor.right_elbow.get_node("Hand")], ["shoe", actor.right_knee.get_node("Foot")]]:
		var center: Vector3 = pair[1].global_position + Vector3.UP * 0.054
		camera.size = 0.42
		camera.position = center + Vector3(1.7,0.34,1.35); camera.look_at(center)
		await shot(pair[0], "掌根与腕口" if pair[0]=="palm" else "脚踝与鞋面")
	camera.size=1.8; camera.position=Vector3(2.8,1.65,4.3); camera.look_at(Vector3.UP*0.7)
	actor.left_elbow.rotation.x=-PI/2; actor.right_elbow.rotation.x=-PI/2; actor.left_knee.rotation.x=PI/2; actor.right_knee.rotation.x=PI/2; actor.sync_visual_pose()
	await shot("02-bend90","肘 / 膝弯曲 90° · 骨骼权重过渡")
	camera.size=0.72; camera.position=Vector3(2.2,0.64,1.5); camera.look_at(Vector3(0.08,0.64,0.02))
	await shot("03-elbow-close","手臂一体 · 肘部近景")
	camera.position=Vector3(2.5,0.24,1.4); camera.look_at(Vector3(0.04,0.24,-0.02))
	await shot("04-knee-close","腿部一体 · 膝部近景")
	camera.size=1.8; camera.position=Vector3(2.8,1.65,4.3); camera.look_at(Vector3.UP*0.7)
	for id in ["walking","rowing","planting","watering","harvesting","swimming"]:
		actor.cancel_action("test"); actor.set_walking(false); actor.set_rowing(false); actor.set_diving(false)
		if id=="walking": actor.walk_speed_ratio=1.0; actor.set_walking(true)
		elif id=="rowing": actor.set_rowing(true)
		elif id=="swimming": actor.set_diving(true)
		else: actor.play_action(id)
		actor._process(0.55 if id!="harvesting" else 1.23)
		camera.size=2.2 if id=="harvesting" else 1.8
		camera.position=Vector3(2.8,1.9 if id=="harvesting" else 1.65,4.3)
		camera.look_at(Vector3.UP*(0.9 if id=="harvesting" else 0.7))
		var points: PackedVector3Array=skeleton.deformed_points("arm.L")
		check(not points.is_empty() and skeleton.get_bone_global_pose(skeleton.find_bone("arm.L.lower")).origin.is_finite(),"current action drives bones "+id)
		if id=="harvesting":
			for part in ["arm.L","arm.R"]:
				var data: Dictionary=skeleton.surface_data(part)
				var deformed: PackedVector3Array=skeleton.deformed_points(part)
				var end: float=actor.Dimensions.UPPER_ARM+actor.Dimensions.LOWER_ARM
				for ring in data.rings:
					if absf(float(ring.distance)-end)>0.000001: continue
					var center:=Vector3.ZERO
					for j in int(ring.count): center+=deformed[int(ring.start)+j]
					center/=float(ring.count)
					var expected: Vector3=actor.body_pivot.to_local((actor.left_elbow if part=="arm.L" else actor.right_elbow).get_node("Hand").global_position)
					# Tolerance is authored at reference scale and follows the body scale.
					check(center.distance_to(expected)<0.002*actor.Dimensions.SCALE,"stretched skinned wrist reaches actual receive-item hand "+part+" gap=%.5f"%center.distance_to(expected))
		await shot("action-"+id,"当前动作骨骼适配 · "+id)
	var rig_report: Dictionary={"body":body_report,"bone_count":skeleton.get_bone_count(),"bones":[],"limbs":{},"checks":checks,"failures":failures,"renderer":DisplayServer.get_name()}
	for i in skeleton.get_bone_count():
		var rest: Transform3D=skeleton.get_bone_rest(i)
		rig_report.bones.append({"id":skeleton.get_bone_name(i),"parent":skeleton.get_bone_parent(i),"rest_origin":[rest.origin.x,rest.origin.y,rest.origin.z]})
	for id in skeleton.limb_ids():
		var data: Dictionary=skeleton.surface_data(id)
		rig_report.limbs[id]={"vertices":data.vertices.size(),"triangles":data.indices.size()/3,"surfaces":skeleton.limb_mesh(id).mesh.get_surface_count(),"weights_per_vertex":4,"shared_vertices":data.port.size()}
	var output:=FileAccess.open("res://outputs/avatar-skinning-contract.json",FileAccess.WRITE); output.store_string(JSON.stringify(rig_report,"\t")); output.close()
	actor.cancel_action("test"); world.queue_free(); ui.queue_free(); await process_frame
	print("[avatar-skinning] %d checks, %d failures" % [checks,failures]); quit(0 if failures==0 else 1)
