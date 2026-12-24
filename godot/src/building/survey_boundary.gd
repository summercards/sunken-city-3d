extends Node3D
const Plan=preload("res://src/building/estate_plan.gd")

func box(at: Vector3, extent: Vector3, mat: Material) -> void:
	var obj:=MeshInstance3D.new()
	var shape:=BoxMesh.new()
	shape.size=extent
	obj.mesh=shape
	obj.material_override=mat
	obj.position=at
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)

func draw_site(mark: Dictionary, permanent: bool, valid: bool) -> void:
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=Color("ffc254") if permanent else (Color("45ffbb") if valid else Color("ff473b"))
	var fill:=ink.duplicate() as StandardMaterial3D
	fill.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	fill.albedo_color.a=0.34
	fill.no_depth_test=true
	fill.render_priority=20
	var timber:=StandardMaterial3D.new()
	timber.albedo_color=Color("924928")
	if not permanent:
		ink.no_depth_test=true
		ink.render_priority=21
		ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	for area: Rect2 in Plan.areas(mark):
		var mid:=area.get_center()
		var length:=area.size
		if permanent:
			var body:=StaticBody3D.new()
			body.collision_layer=8193
			body.collision_mask=0
			var block:=CollisionShape3D.new()
			var shape:=BoxShape3D.new()
			shape.size=Vector3(length.x,16,length.y)
			block.shape=shape
			body.add_child(block)
			body.position=Vector3(mid.x,7.7,mid.y)
			add_child(body)
		else:
			box(Vector3(mid.x,0.24,mid.y),Vector3(length.x,0.018,length.y),fill)
		for side in [-1,1]:
			for horizontal in [true,false]:
				var span:=length.x if horizontal else length.y
				var dir:=Vector3.RIGHT if horizontal else Vector3.BACK
				var normal:=Vector3.BACK if horizontal else Vector3.RIGHT
				var edge: Vector3=Vector3(mid.x,0,mid.y)+side*normal*((length.y if horizontal else length.x)/2.0-0.13)
				box(edge+Vector3.UP*(1.02 if permanent else 0.3),dir*(span-0.23)+normal*0.18+Vector3.UP*0.19,ink)
				if not permanent: continue
				box(edge+Vector3.UP*0.48,dir*(span-0.23)+normal*0.14+Vector3.UP*0.15,timber)
				for i in int(span/2.5):
					var pole: Vector3=edge+dir*(i*2.5-span/2+0.17)
					box(pole+Vector3.DOWN*1.07,Vector3(0.26,4.86,0.26),timber)
					box(pole+Vector3.UP*1.4,Vector3(0.3,0.16,0.3),ink)
