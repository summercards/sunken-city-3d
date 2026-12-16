extends SceneTree
## Incremental profile compatibility, real shape changes and independent
## penetrations in mixed extremes and action poses. No production audit gates.
const Support = preload("res://tests/avatar_customization_support.gd")
const Profile = preload("res://src/avatar/avatar_profile.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const Save = preload("res://src/save/save_game.gd")
const Conform = preload("res://src/avatar/avatar_hair_conform.gd")
var checks := 0
var failures := 0
var diagnostics: Array[Dictionary] = []
var actor

func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok: failures+=1
	print("[avatar-customization] ","PASS " if ok else "FAIL ",label)

func profile_contract() -> void:
	var fresh := Profile.fresh()
	check(fresh.morphs.size()==9,"nine independently saved morph parameters")
	for id in Support.MORPHS:
		check(fresh.morphs.has(id) and fresh.morphs[id]==.5,"reference midpoint "+id)
		for invalid in [-.001,1.001,NAN,INF,"0.5",true,null]:
			var bad := fresh.duplicate(true); bad.morphs[id]=invalid
			check(Profile.validate_snapshot(bad)!="","reject malformed %s: %s"%[id,str(invalid)])
		var absent := fresh.duplicate(true); absent.morphs.erase(id)
		check((Profile.validate_snapshot(absent)!="")==(id in Profile.ORIGINAL_MORPHS),"original morph keys required; incremental morph keys have migration "+id)
	for invalid in [[],"",1,null]:
		var bad := fresh.duplicate(true); bad.morphs=invalid
		check(Profile.validate_snapshot(bad)!="","reject malformed morph container "+str(invalid))
	var old := fresh.duplicate(true); old.erase("morphs")
	for id in ["body_type","beard","beard_color","fringe","hair_accessory"]: old.appearance.erase(id)
	check(Profile.validate_snapshot(old)=="","intact original v1 profile accepted")
	var model := Profile.new(); model.from_dict(old)
	check(model.query().morphs==Catalog.morph_defaults() and model.query().appearance.body_type=="balanced","original v1 receives explicit morph and new-slot defaults")
	var draft := model.query(); draft.morphs.head_size=1.0; draft.appearance.beard="full"
	check(model.query().morphs.head_size==.5 and model.query().appearance.beard=="none","profile queries detach nested morph and appearance dictionaries")
	draft.extensions={"hair_diy":{"version":1,"knots":[.2,.7]}}; draft.design_refs={"top":"design:qa/001"}; draft.name="深海旅人"
	check(model.commit(draft).ok,"new parameters commit with design references")
	var detached := model.query(); detached.extensions.hair_diy.knots[0]=.9
	check(model.query().extensions.hair_diy.knots[0]==.2,"DIY extension deep copy survives commit")
	var decoded: Dictionary=JSON.parse_string(JSON.stringify(model.to_dict()))
	check(Profile.validate_snapshot(decoded)=="" and decoded==JSON.parse_string(JSON.stringify(model.query())),"all shape and DIY fields survive independent JSON serialization")
	for slot in ["eyes","hair_style","beard","body_type"]:
		check(Catalog.options(slot).size()>={"eyes":12,"hair_style":7,"beard":5,"body_type":4}[slot],"catalogue richness "+slot)

func width(path: String) -> float:
	return Support.bounds(Support.points(actor.get_node(path),actor)).size.x

func morphology() -> void:
	var p := Support.profile({"hair_style":"bob","hat":"none"})
	actor.apply_avatar(p)
	var narrow_face := 0.0; var wide_face := 0.0; var thin := 0.0; var heavy := 0.0
	for value in [0.0,1.0]:
		p.morphs.head_size=value; p.morphs.body_build=.5; actor.apply_avatar(p)
		var measured := Support.bounds(Support.points(actor.head_pivot.get_node("AvatarHead/Face"),actor)).size.x
		if value==0: narrow_face=measured
		else: wide_face=measured
	check(wide_face>narrow_face*1.12,"head slider changes actual face vertex width %.4f -> %.4f"%[narrow_face,wide_face])
	for value in [0.0,1.0]:
		p.morphs.head_size=.5; p.morphs.body_build=value; actor.apply_avatar(p)
		var measured := Support.bounds(Support.points(actor.body_pivot.get_node("AvatarBody/Shirt"),actor)).size.x
		if value==0: thin=measured
		else: heavy=measured
	check(heavy>thin*1.25,"build slider changes actual shirt vertex width %.4f -> %.4f"%[thin,heavy])
	var widths: Array[float] = []
	for value in [0.0,1.0]:
		p.morphs.eye_spacing=value; actor.apply_avatar(p)
		var head: Node3D=actor.head_pivot.get_node("AvatarHead")
		var centers: Array[Vector3]=[]
		for side in [-1,1]:
			var eye_points:=PackedVector3Array()
			for mesh in Support.meshes(head,"eye"):
				if mesh.get_meta("side",0)==side: eye_points.append_array(Support.points(mesh,head))
			centers.append(Support.bounds(eye_points).get_center())
		widths.append(absf(centers[1].x-centers[0].x))
	check(widths[1]>widths[0]*1.30,"eye slider moves actual eye mesh centers %.4f -> %.4f"%[widths[0],widths[1]])
	for id in ["hair_length","hair_volume","hair_sweep"]:
		var extremes: Array[PackedVector3Array]=[]
		for value in [0.0,1.0]:
			p.morphs=Catalog.morph_defaults(); p.morphs[id]=value; actor.apply_avatar(p)
			extremes.append(Support.part_points(actor,"hair",actor))
		var changed:=extremes[0].size()!=extremes[1].size()
		if not changed:
			for i in extremes[0].size():
				if extremes[0][i].distance_to(extremes[1][i])>.01: changed=true; break
		check(changed,"DIY "+id+" visibly changes actual hair vertices")
	# Each body type must produce a geometrically different silhouette.
	var fingerprints: Dictionary={}
	for option in Catalog.options("body_type"):
		p=Support.profile({"body_type":option.id}); actor.apply_avatar(p)
		var points:=Support.points(actor.body_pivot.get_node("AvatarBody/Shirt"),actor)
		fingerprints[hash(points)]=true
	check(fingerprints.size()==4,"four body styles produce four distinct actual shirt surfaces")

func blush_contract() -> void:
	for id in ["peach","freckles"]:
		actor.apply_avatar(Support.profile({"blush":id,"beard":"stubble"}))
		var patches := Support.meshes(actor,"blush")
		check(patches.size()==2,"paired conformal textured cheeks "+id)
		for patch in patches:
			var material: StandardMaterial3D=patch.material_override
			var texture: Texture2D=material.albedo_texture if material!=null else null
			check(patch.mesh is ArrayMesh and texture!=null and material.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"cheek uses actual transparent texture rather than solid blob "+id+"/"+patch.name)
			if texture==null: continue
			var image:=texture.get_image(); var low:=1.0; var high:=0.0
			for y in range(0,image.get_height(),4):
				for x in range(0,image.get_width(),4):
					var alpha:=image.get_pixel(x,y).a; low=minf(low,alpha); high=maxf(high,alpha)
			check(low<.05 and high>.2,"texture contains transparent edge and visible pigment "+id)
			var conformal:=true
			for point in Support.points(patch,actor.head_pivot.get_node("AvatarHead")):
				var scaled:=Vector3(point.x/Support.RADII.x,point.y/Support.RADII.y,point.z/Support.RADII.z)
				var gap: float=(scaled.length()-1)*.25
				conformal=conformal and gap>.0015 and gap<.006
			check(conformal,"cheek vertices remain within 1.5–6mm of face "+id)

func detector_contract() -> void:
	actor.apply_avatar(Support.profile({"body_type":"balanced"},{"body_build":1.0}))
	var solid:=Support.shirt_solid(actor.body_pivot.get_node("AvatarBody/Shirt"),actor.body_pivot)
	var center: Vector3=solid.bounds.get_center()
	check(Support.shirt_depth(center,solid)>.03,"independent actual-mesh detector recognizes solid shirt interior")
	check(Support.shirt_depth(center+Vector3(solid.bounds.size.x,0,0),solid)==0,"actual-mesh detector rejects exterior")
	var notch:=false
	for i in range(2,solid.levels.size()-2):
		var polygon: Array=solid.polygons[i]; var right:=-INF
		for p in polygon: right=maxf(right,p.x)
		if right<solid.bounds.end.x-.012:
			var point:=Vector3(right+.006,float(solid.levels[i]),0)
			if solid.bounds.has_point(point):
				check(Support.shirt_depth(point,solid)==0,"actual-mesh detector leaves concave waist gap empty")
				notch=true; break
	check(notch,"detector regression fixture contains a real waist gap inside outer bounds")

## Hair styles are imported meshes now, so the assertions describe the real
## authored asset instead of the retired procedural cap. The source FBX splits
## a few styles into a shell plus its bun/bead, so a style may be more than one
## connected body; what must hold is that every body is a clean closed-loop
## surface and that the mesh is the untouched source geometry.
func hair_topology() -> void:
	var fit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/avatar/hair/hair_fit.json"))
	for option in Catalog.options("hair_style"):
		var style: String = option.id
		for volume in [0.0,1.0]:
			actor.apply_avatar(Support.profile({"hair_style":style,"hat":"none","hair_accessory":"none"},
				{"hair_length":1.0,"hair_volume":volume}))
			var head: Node3D = actor.head_pivot.get_node("AvatarHead")
			var hair := Support.meshes(head,"hair")
			var label := "%s volume%.0f" % [style,volume]
			check(hair.size()==1 and hair[0].mesh.get_surface_count()==1,"one hair surface "+label)
			if hair.size()!=1:
				continue
			var data := Support.arrays(hair[0].mesh,0)
			var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var adjacency: Array[PackedInt32Array] = []
			adjacency.resize(points.size())
			var edges := {}
			var degenerate := 0
			for i in range(0,indices.size(),3):
				var a := indices[i]
				var b := indices[i+1]
				var c := indices[i+2]
				if (points[b]-points[a]).cross(points[c]-points[a]).length_squared()<1e-15:
					degenerate += 1
				for j in 3:
					var first := indices[i+j]
					var second := indices[i+(j+1)%3]
					adjacency[first].append(second)
					adjacency[second].append(first)
					var edge := Vector2i(mini(first,second),maxi(first,second))
					edges[edge] = int(edges.get(edge,0))+1
			# Count connected bodies; each must be reached from its own seed.
			var reached := {}
			var bodies := 0
			for start in points.size():
				if reached.has(start):
					continue
				bodies += 1
				var pending := [start]
				reached[start] = true
				while not pending.is_empty():
					var vertex: int = pending.pop_back()
					for neighbor in adjacency[vertex]:
						if not reached.has(neighbor):
							reached[neighbor] = true
							pending.append(neighbor)
			var boundary := {}
			var manifold := true
			for edge in edges:
				manifold = manifold and edges[edge]<=2
				if edges[edge]==1:
					boundary[edge.x] = int(boundary.get(edge.x,0))+1
					boundary[edge.y] = int(boundary.get(edge.y,0))+1
			# Every open edge must belong to a closed hem loop: no dangling strips.
			check(reached.size()==points.size() and degenerate==0 and manifold and not boundary.is_empty()
				and boundary.values().all(func(degree): return degree==2),
				"watertight-hem indexed hair with %d body/bodies "%bodies+label)
			check(bodies<=3,"hair style stays within the authored shell plus ties "+label+" bodies="+str(bodies))
			# Proof that the runtime mesh is the untouched source geometry: the
			# unique-position count and position sum must match the export digest.
			var unique := {}
			var sum := Vector3.ZERO
			for point in points:
				var key := Vector3(snappedf(point.x,0.0001),snappedf(point.y,0.0001),snappedf(point.z,0.0001))
				if unique.has(key):
					continue
				unique[key] = true
				sum += key
			var expected: Dictionary = fit.get(style,{}).get("source",{})
			var digest_ok := not expected.is_empty() and unique.size()==int(expected.unique_positions) \
				and absf(sum.x-float(expected.position_sum[0]))<.01 \
				and absf(sum.y-float(expected.position_sum[1]))<.01 \
				and absf(sum.z-float(expected.position_sum[2]))<.01
			check(digest_ok,"runtime hair vertices equal the exported source digest "+label)
			check(indices.size()/3<=1300,"hair triangle budget %s: %d"%[label,indices.size()/3])

## The conform displacement is what makes the imported styles hug the skull, and
## it is applied by the shader, so nothing else in this suite can see it. Check
## the solved field directly: it has to actually hug, it has to keep every vertex
## out of the skull, out of both eye bands and out of both ears, and it must not
## fold a face — a folded face renders its backside through cull_disabled, which
## is how a dark wedge ended up lying on the cheek.
func hair_conform() -> void:
	const SKULL := Vector3(0.258,0.25,0.253)
	# Ears are skin blobs in avatar_visual.gd, at these centres and radii.
	const EARS := [Vector3(0.249,-0.016,0.0),Vector3(-0.249,-0.016,0.0)]
	const EAR_HALF := Vector3(0.044,0.062,0.042)
	for option in Catalog.options("hair_style"):
		var style: String = option.id
		var source: Mesh = Conform.mesh_for(style)
		var raw: Mesh = preload("res://src/avatar/avatar_hair_models.gd").mesh_for(style)
		var label := " "+style
		check(source!=null and raw!=null,"conform mesh exists"+label)
		if source==null or raw==null: continue
		var seat: Transform3D = preload("res://src/avatar/avatar_hair_models.gd").seat_for(
			preload("res://src/avatar/avatar_hair_models.gd").fit()[style])
		var data := Support.arrays(source,0)
		var raw_data := Support.arrays(raw,0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var raw_vertices: PackedVector3Array = raw_data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		# The displacement rides in UV/UV2, so positions must be untouched.
		var identical := vertices.size()==raw_vertices.size()
		if identical:
			for i in vertices.size():
				identical = identical and vertices[i].is_equal_approx(raw_vertices[i])
		check(identical,"conform leaves the exported vertex positions alone"+label)
		check(data[Mesh.ARRAY_TEX_UV]!=null and data[Mesh.ARRAY_TEX_UV2]!=null,
			"conform carries its displacement in the spare UV channels"+label)
		var offset := Conform.deltas(style)
		var base := PackedVector3Array()
		var posed := PackedVector3Array()
		for i in vertices.size():
			base.append(seat*vertices[i])
			posed.append(seat*(vertices[i]+offset[i]))
		var inside_skull := 0
		var inside_ear := 0
		var ear_before := 0
		var inside_eye := 0
		var mean_before := 0.0
		var mean_after := 0.0
		for i in posed.size():
			var p := posed[i]
			mean_before += Vector3(base[i].x/SKULL.x,base[i].y/SKULL.y,base[i].z/SKULL.z).length()
			mean_after += Vector3(p.x/SKULL.x,p.y/SKULL.y,p.z/SKULL.z).length()
			if Vector3(p.x/SKULL.x,p.y/SKULL.y,p.z/SKULL.z).length()<0.985: inside_skull+=1
			for ear: Vector3 in EARS:
				# Hair already sits inside the ear blobs in the authored seat: that
				# is how a style covers the ear. What must not grow is the count.
				if Vector3((base[i].x-ear.x)/EAR_HALF.x,(base[i].y-ear.y)/EAR_HALF.y,(base[i].z-ear.z)/EAR_HALF.z).length()<1.0: ear_before+=1
				if Vector3((p.x-ear.x)/EAR_HALF.x,(p.y-ear.y)/EAR_HALF.y,(p.z-ear.z)/EAR_HALF.z).length()<1.0: inside_ear+=1
			# Both eye bands, as the player and the NPC probes define them.
			if p.y>-0.043 and p.y<0.060:
				if absf(p.x)<0.215 and p.z>0.18: inside_eye+=1
				var front := SKULL.z*sqrt(maxf(0.0,1.0-pow(p.x/SKULL.x,2)-pow(p.y/SKULL.y,2)))
				for spacing in [0.070,0.105]:
					for side in [-1.0,1.0]:
						if absf(p.x-side*spacing)<0.034 and p.z>=front-0.001: inside_eye+=1
		check(inside_skull==0,"conformed hair stays out of the skull"+label+" count="+str(inside_skull))
		check(inside_ear<=ear_before,"conform adds no hair inside the ear blobs"+label+" %d>%d"%[inside_ear,ear_before])
		check(inside_eye==0,"conformed hair stays out of both eye bands"+label+" count="+str(inside_eye))
		check(mean_after<mean_before,"conform actually hugs the skull"+label+" %.4f>%.4f"%[mean_after,mean_before])
		var flipped := 0
		for i in range(0,indices.size(),3):
			var a := indices[i]
			var b := indices[i+1]
			var c := indices[i+2]
			var was := (base[b]-base[a]).cross(base[c]-base[a])
			var now := (posed[b]-posed[a]).cross(posed[c]-posed[a])
			if was.length_squared()<1e-18 or now.length_squared()<1e-18: continue
			# A sliver's normal is numerically unstable; judge against its own scale.
			var longest := maxf(base[a].distance_to(base[b]),maxf(base[b].distance_to(base[c]),base[c].distance_to(base[a])))
			if was.length()/maxf(1e-12,longest*longest) < 0.02: continue
			if was.normalized().dot(now.normalized())<0.0: flipped+=1
		check(flipped==0,"conform folds no face"+label+" flipped="+str(flipped))

func hat_shell(brim: MeshInstance3D, head: Node3D, label: String) -> void:
	var points := Support.points(brim,head,true)
	var indices: PackedInt32Array = brim.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var edges := {}
	var bad := 0
	for t in range(0,indices.size(),3):
		var a := points[indices[t]]; var b := points[indices[t+1]]; var c := points[indices[t+2]]
		if (b-a).cross(c-a).length_squared()<1e-16: bad+=1
		for j in 3:
			var edge := Vector2i(indices[t+j],indices[t+(j+1)%3])
			if not edges.erase(Vector2i(edge.y,edge.x)):
				if edges.has(edge): bad+=1
				edges[edge]=true
	check(edges.is_empty() and bad==0,"closed crown, lining and rolled brim "+label)
	var skull := 0; var eyes := 0
	for v in points:
		if (v/Support.RADII).length_squared()<.97: skull+=1
		if v.z>.18 and absf(v.x)<.215 and v.y<.095: eyes+=1
	check(skull==0 and eyes==0,"hat clears skull and eyes "+label+" skull=%d eyes=%d"%[skull,eyes])
	var solid := Support.hat_solid(brim.mesh)
	var local := brim.global_transform.affine_inverse()*head.global_transform
	check(not Support.inside_mesh(local*Vector3(0,.21,0),solid) and Support.mesh_depth(local*Vector3(0,.276,0),solid)>.002,"probe distinguishes head cavity and cloth "+label)

func hat_hairstyles() -> void:
	var cuts := {"fedora":"hat_side_part", "bucket":"hat_bob", "beanie":"hat_crop"}
	var shapes := {}
	for hat in cuts:
		for option in Catalog.options("hair_style"):
			for extreme in [0.0,1.0]:
				var p := Support.profile({"hat":hat,"hair_style":option.id,
					"hair_accessory":"band" if extreme==0 else "ribbon", "fringe":"open" if extreme==0 else "straight",
					"hair_color":"black" if extreme==0 else "silver","hat_color":"navy"},
					{"hair_length":extreme,"hair_volume":extreme,"hair_sweep":extreme,"head_width":extreme,"head_size":1.0-extreme})
				var original := p.duplicate(true)
				actor.apply_avatar(p)
				var label := "%s / %s / %.0f" % [hat,option.id,extreme]
				var head: Node3D = actor.head_pivot.get_node("AvatarHead")
				var report: Dictionary = actor.avatar_geometry_report().hair
				check(p==original and report.saved_style==option.id and report.style==cuts[hat],"hat overrides display only "+label)
				var hair := Support.meshes(actor.head_pivot,"hair")
				check(hair.size()==1 and head.get_node("Hair").get_child_count()==1,"one cut, no bare accessories "+label)
				if hair.size()!=1: continue
				var scalp := hair[0]
				var vertices: PackedVector3Array = scalp.transform * scalp.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				if not shapes.has(hat): shapes[hat] = vertices
				check(vertices==shapes[hat] and vertices.size()>0,"same fitted cut regardless of bare style "+label)
				var brim: MeshInstance3D = actor.hat.get_node("Brim")
				check(scalp.material_override.albedo_color.is_equal_approx(Catalog.color(p.appearance,"hair_color").lightened(.12)) and brim.material_override.albedo_color.is_equal_approx(Catalog.color(p.appearance,"hat_color").lightened(.15 if hat=="beanie" else 0.0)),"independent tints "+label)
				var solid := Support.hat_solid(brim.mesh)
				var hair_points := Support.points(scalp,brim)
				var indices: PackedInt32Array = scalp.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
				var tucked := {}; var exposed := {}
				# SurfaceTool reindexes vertices when generating normals. Follow the
				# first and last quad of each six-quad strip, not vertex storage order.
				const STRIP := 6*6
				for i in range(0,indices.size(),STRIP):
					var root_index := indices[i]
					var tip_index := indices[i+STRIP-4]
					if Support.inside_mesh(hair_points[root_index],solid): tucked[root_index]=true
					if not Support.inside_mesh(hair_points[tip_index],solid): exposed[tip_index]=true
				check(indices.size()==96*STRIP and tucked.size()==96 and exposed.size()==96,"all roots tucked and ends exposed "+label+" roots=%d tips=%d"%[tucked.size(),exposed.size()])
				if option.id=="bob": hat_shell(brim,head,label)
				check(report.minimum_skull_q>=.97,"hat hair clears skull "+label)
				var eye_hits := 0
				for v in Support.points(scalp,head,true):
					if v.y<.060 and v.z>.18: eye_hits+=1
				check(eye_hits==0,"hat hair clears eyes "+label)
		var bare := Support.profile({"hair_style":"twin_buns","hair_accessory":"ribbon","hat":"none"},{"hair_volume":1.0,"hair_sweep":0.0})
		actor.apply_avatar(bare)
		var baseline: MeshInstance3D = actor.head_pivot.get_node("AvatarHead/Hair/Scalp")
		var original_mesh := baseline.mesh
		var seat := baseline.transform
		var worn := bare.duplicate(true); worn.appearance.hat = hat
		actor.apply_avatar(worn)
		actor.set_diving(true)
		check(not actor.hat.visible and actor.avatar_geometry_report().hair.style=="twin_buns","dive restores bare cut "+hat)
		actor.apply_avatar(worn)
		check(not actor.hat.visible and actor.head_pivot.has_node("AvatarHead/Hair/Ribbon"),"dive reapply keeps hat off "+hat)
		actor.set_diving(false)
		check(actor.hat.visible and actor.avatar_geometry_report().hair.style==cuts[hat],"surface restores matched cut "+hat)
		actor.apply_avatar(bare)
		var restored: MeshInstance3D = actor.head_pivot.get_node("AvatarHead/Hair/Scalp")
		check(restored.mesh==original_mesh and restored.transform==seat and restored.get_parent().has_node("Ribbon"),"removal restores fitted mesh and ribbon "+hat)
	check(shapes.size()==3 and shapes.bucket!=shapes.fedora and shapes.beanie!=shapes.fedora and shapes.bucket!=shapes.beanie,"three distinct hat hair shapes")

func geometry_case(id: String) -> void:
	var result := Support.geometry(actor)
	diagnostics.append({"case":id,"geometry":result})
	check(result.finite and result.meshes>10 and result.samples>1000,id+" actual visible/skinned vertices finite, positive transforms")
	for field in ["hair_skull","hair_eye","arm_head","arm_shirt","hair_shirt","beard_shirt","hair_tank"]:
		check(result[field]==0,id+" no deep "+field+" penetration count="+str(result[field]))

func persistence() -> void:
	var main=load("res://scenes/main.tscn").instantiate(); root.add_child(main); main._autosave_on=false
	var expected:=Support.profile({"body_type":"pear","hat":"fedora","hair_style":"top_braid","eyes":"sparkle","beard":"goatee","blush":"freckles","fringe":"open","hair_accessory":"ribbon"},{"body_build":.91,"head_size":.18,"eye_spacing":.87,"hair_length":.93,"hair_volume":.76,"hair_sweep":.13})
	expected.name="海风捏人"; expected.design_refs={"top":"design:qa/custom-07"}; expected.extensions={"diy":{"revision":7,"palette":["sea","sand"]}}
	check(main.avatar_profile.commit(expected).ok,"save fixture commits new rich appearance and all six morphs")
	main.player.apply_avatar(expected)
	check(main.save_game("",true).ok,"new rich avatar writes through whole-game atomic save")
	var disk:=Save.read(Save.SLOT_PATH)
	check(disk.get("ok",false) and disk.snapshot.profile==JSON.parse_string(JSON.stringify(expected)),"independent disk read preserves every morph, option and DIY field")
	if disk.get("ok",false):
		var broken: Dictionary=disk.snapshot.duplicate(true); broken.profile.morphs.body_build=1.01
		var before: Dictionary=main.save_registry.capture()
		check(not Save.restore(main,broken).ok,"malformed shape rejects whole-game restore")
		check(main.save_registry.capture()==before,"failed shape restore changes no game state")
		main.avatar_profile.from_dict(Profile.fresh())
		check(Save.restore(main,disk.snapshot).ok and main.avatar_profile.query()==disk.snapshot.profile,"whole-game restore recovers exact rich profile")
	main.queue_free(); await process_frame

func run() -> void:
	var world:=Node3D.new(); root.add_child(world)
	actor=preload("res://src/player/character.gd").new(); world.add_child(actor); actor.build(); actor.set_process(false); actor.set_physics_process(false); actor._reset_action_pose()
	if OS.get_environment("SEA_AVATAR_PROBE")=="produce":
		for dimensions in [Vector2(0,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(.5,.5)]:
			actor.apply_avatar(Support.profile({"hair_style":"side_part","beard":"full","hat":"bucket","top":"vest"},{"body_build":dimensions.x,"head_size":dimensions.y,"hair_length":1.0,"hair_volume":1.0}))
			for frame in 26:
				for crop in ["lettuce","tomato","pumpkin"]:
					Support.sample_action(actor,"harvesting",frame/25.0,crop)
					var report:=Support.produce_geometry(actor)
					if report.head>0: print("[avatar-customization-probe] body/head=",dimensions," progress=",frame/25.0," crop=",crop," ",JSON.stringify(report))
		world.queue_free(); await process_frame
		print("[avatar-customization-probe] diagnostic only; not acceptance")
		quit(0); return
	if OS.get_environment("SEA_AVATAR_PROBE")=="dense":
		for dimensions in [Vector2(0,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(.5,.5)]:
			actor.apply_avatar(Support.profile({"hair_style":"side_part","beard":"full","hat":"bucket","top":"vest"},{"body_build":dimensions.x,"head_size":dimensions.y,"head_width":1.0,"arm_girth":1.0,"leg_length":0.0,"hair_length":1.0,"hair_volume":1.0}))
			for progress in [.32,.36,.60,.64,.68]:
				Support.sample_action(actor,"harvesting",progress)
				print("[avatar-customization-probe] body/head=",dimensions," progress=",progress," ",JSON.stringify(Support.head_penetration_detail(actor)))
		world.queue_free(); await process_frame
		print("[avatar-customization-probe] diagnostic only; not acceptance")
		quit(0); return
	if OS.get_environment("SEA_AVATAR_PROBE")=="1":
		for head_size in [0.0,1.0]:
			actor.apply_avatar(Support.profile({"hair_style":"side_part","hat":"bucket","top":"vest"},{"body_build":1.0,"head_size":head_size,"head_width":1.0,"arm_girth":1.0,"leg_length":0.0}))
			Support.sample_action(actor,"harvesting",.12)
			print("[avatar-customization-probe] initial reach / head=",head_size," ",JSON.stringify(Support.penetration_detail(actor)))
		for entry in Support.cases():
			actor.apply_avatar(entry.profile); Support.sample_action(actor,"idle",0)
			var report:=Support.penetration_detail(actor)
			for id in report:
				if report[id].count>0: print("[avatar-customization-probe] ",entry.id," ",JSON.stringify(report))
		for kind in ["balanced","pear","athletic","soft"]:
			actor.apply_avatar(Support.profile({"body_type":kind},{"body_build":1.0})); Support.sample_action(actor,"idle",0)
			print("[avatar-customization-probe] idle/",kind," ",JSON.stringify(Support.penetration_detail(actor)))
		for build in [0.0,1.0]:
			actor.apply_avatar(Support.profile({"hair_style":"side_part","beard":"full","hat":"bucket","glasses":"round","top":"vest"},{"body_build":build,"head_size":1.0,"hair_length":1.0,"hair_volume":1.0,"hair_sweep":1.0}))
			Support.sample_action(actor,"harvesting",.8)
			print("[avatar-customization-probe] build=",build," ",JSON.stringify(Support.penetration_detail(actor)))
		world.queue_free(); await process_frame
		print("[avatar-customization-probe] diagnostic only; not acceptance")
		quit(0); return
	profile_contract()
	check(actor.has_method("apply_avatar"),"character exposes full-profile cosmetic adapter")
	if not actor.has_method("apply_avatar"): quit(1); return
	var original: Transform3D=actor.transform
	var skeleton: Skeleton3D=actor.limb_skinning
	var collision: CollisionShape3D=actor.get_node("BodyCollision")
	var shape: CapsuleShape3D=collision.shape
	morphology(); blush_contract(); detector_contract(); hair_topology(); hair_conform(); hat_hairstyles()
	for entry in Support.cases():
		Support.sample_action(actor,"idle",0); actor.apply_avatar(entry.profile); geometry_case(entry.id)
		check(actor.transform==original and actor.scale.is_equal_approx(Vector3.ONE) and collision.shape==shape and is_equal_approx(shape.radius,.22) and is_equal_approx(shape.height,1.3) and actor.limb_skinning==skeleton,"cosmetic matrix preserves actor, collision and rig "+entry.id)
		await process_frame
	for style in ["side_part","twin_buns","low_braid"]:
		for build in [0.0,1.0]:
			actor.apply_avatar(Support.profile({"hair_style":style,"beard":"full","hat":"bucket","glasses":"round","top":"vest"},{"body_build":build,"head_size":1.0,"head_width":1.0,"arm_girth":1.0,"leg_length":0.0,"hair_length":1.0,"hair_volume":1.0,"hair_sweep":1.0}))
			for action in ["walking","rowing","planting","watering","harvesting","swimming"]:
				for progress in [.2,.5,.8]:
					Support.sample_action(actor,action,progress); geometry_case("%s/build%.0f/%s/%.1f"%[style,build,action,progress])
					await process_frame
	# The tuck/return curve can cross the abdomen between broad action samples.
	# Densely sample actual arm skin at all four body/head extrema plus reference.
	for dimensions in [Vector2(0,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(.5,.5)]:
		actor.apply_avatar(Support.profile({"hair_style":"side_part","beard":"full","hat":"bucket","top":"vest"},{"body_build":dimensions.x,"head_size":dimensions.y,"head_width":1.0,"arm_girth":1.0,"leg_length":0.0,"hair_length":1.0,"hair_volume":1.0}))
		for frame in 26:
			var progress:=frame/25.0
			Support.sample_action(actor,"harvesting",progress)
			var result:=Support.arm_geometry(actor)
			var id:="harvest-dense/body%.1f/head%.1f/frame%02d"%[dimensions.x,dimensions.y,frame]
			diagnostics.append({"case":id,"geometry":result})
			check(result.finite and result.samples>1000,id+" actual arm skin finite")
			check(result.arm_head==0,id+" no deep arm/head penetration count="+str(result.arm_head))
			check(result.arm_shirt==0,id+" no deep arm/shirt penetration count="+str(result.arm_shirt))
			if result.arm_shirt>0: print("[avatar-customization-detail] ",id," ",JSON.stringify(Support.penetration_detail(actor)))
			if result.arm_head>0: print("[avatar-customization-detail] ",id," ",JSON.stringify(Support.head_penetration_detail(actor)))
			for crop in ["lettuce","tomato","pumpkin"]:
				Support.sample_action(actor,"harvesting",progress,crop)
				var produce:=Support.produce_geometry(actor)
				var expected_visibility: bool=produce.visible if progress<=.14 or progress>=.90 else true
				check(produce.finite and produce.visible==expected_visibility and (not produce.visible or produce.vertices>10),id+" actual "+crop+" mesh finite / visible through carrying interval")
				check(produce.head==0,id+" actual "+crop+" vertices and triangle centers clear head count="+str(produce.head))
				check(produce.hat==0,id+" actual "+crop+" vertices and triangle centers clear hat count="+str(produce.hat))
				if produce.head>0: print("[avatar-customization-detail] ",id," ",crop," ",JSON.stringify(produce))
			await process_frame
	world.queue_free(); await process_frame
	await persistence()
	var file:=FileAccess.open("res://outputs/avatar-customization-geometry.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"cases":diagnostics},"\t")); file.close()
	print("[avatar-customization] %d checks, %d failures"%[checks,failures]); quit(0 if failures==0 else 1)
