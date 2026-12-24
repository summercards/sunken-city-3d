@tool
extends "res://src/interaction/interactable.gd"
## Asset adapter only. Functional commands arrive through a signal to composition.
signal action_requested(action: String)
@export var content_id: String=""
var instance_id: String=""
var ghost:=false
var style_index := 0
var home_action: Callable
var curtained := false
const Furnishing = preload("res://src/building/home_furnishing.gd")
const LAMP_ENERGY := 0.46
const LAMP_RANGE := 4.4
var _rotor: Node3D
var _flag: Node3D
var _phase:=0.0
const Catalog=preload("res://src/building/building_catalog.gd")
const SUNNY_MATTE = preload("res://assets/materials/solar_cabin/sunny_matte.tres")

func _ready() -> void:
	if can_interact():
		super._ready()
	else:
		_on_ready()

func _on_ready() -> void:
	var definition: Dictionary=Catalog.RECIPES.get(content_id,{})
	label=str(definition.get("name",content_id));id=instance_id
	verb="打开仓库" if definition.get("profile")=="storage" else "补满水壶"
	focus_anchor="node";focus_offset=Vector3(0,0.5,0)
	if Furnishing.VERBS.has(content_id) and (content_id!="window_wall_5m" or curtained):
		verb = Furnishing.VERBS[content_id]
		if curtained: focus_radius=1.35;focus_offset.y=1.15
		if content_id == "stool": focus_radius = 1.05
		if content_id == "table": focus_offset.y = 0.92
	var is_lamp: bool = definition.get("profile") == "lamp"
	var flame_material: StandardMaterial3D
	for mesh: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		if content_id in ["door_frame_5m","window_wall_5m","wall_5m"] and mesh.get_parent()==get_node("Model"):
			_fit_wall_skin(mesh)
		for i in mesh.mesh.get_surface_count():
			var source: Material=mesh.mesh.surface_get_material(i)
			var role:=""
			if source!=null:
				for key in ["Matte","Metal","Gloss","Emission"]:
					if source.resource_name=="SEA_"+key: role=key
				if source.resource_name == "SEA_SunnyMatte": role = "SunnyMatte"
			if role.is_empty():
				push_error("Kit material role missing: "+content_id+"/"+str(mesh.name))
				continue
			if ghost:
				var preview:=StandardMaterial3D.new();preview.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;preview.render_priority=10
				preview.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;preview.albedo_color=Color(.52,.95,.78,.4)
				mesh.material_override=preview;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				var mat: Material = SUNNY_MATTE if role == "SunnyMatte" else load("res://assets/materials/building_kit/"+role.to_lower()+".tres")
				if curtained and role=="Gloss":
					# Only the glazed opening on a cottage window. Keep the
					# generic kit and the shutter/frame material unchanged.
					var glass:=StandardMaterial3D.new()
					glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
					glass.albedo_color=Color(0.65,0.89,0.96,0.19)
					glass.roughness=0.22
					mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mat=glass
				if is_lamp and role == "Emission":
					# Keep the shared kit material unchanged; only the lamp core needs softer emission.
					if flame_material == null:
						flame_material = mat.duplicate() as StandardMaterial3D
						flame_material.emission = Color("#ff9b50")
						flame_material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
						flame_material.emission_energy_multiplier = 0.32
					mat = flame_material
				mesh.set_surface_override_material(i,mat)
	if ghost:
		for body: CollisionObject3D in find_children("*", "CollisionObject3D", true, false):
			body.collision_layer = 0
			if body is Area3D: body.monitoring = false
		return
	if is_lamp:
		var lamp := OmniLight3D.new()
		lamp.name = "WarmLamp"
		lamp.light_color = Color("#ffb879")
		lamp.light_energy = LAMP_ENERGY
		lamp.light_specular = 0.12
		lamp.omni_range = LAMP_RANGE
		lamp.omni_attenuation = 1.3
		lamp.shadow_enabled = false
		lamp.position.y = 1.83 if content_id == "lamp_post" else (0.34 if content_id == "cottage_lantern" else 0.29)
		add_child(lamp)
	if definition.get("profile")=="windmill":
		_rotor=Node3D.new();_rotor.name="Rotor";_rotor.position=Vector3(0,1.28,-.18);add_child(_rotor)
		for mesh in find_children("rotor_*","MeshInstance3D",true,false): mesh.reparent(_rotor,true)
	if definition.get("profile") in ["chime","flag"]: _flag=get_node("Model")
func _on_tick(delta: float) -> void:
	if has_node("Construction"):
		return
	_phase+=delta
	if is_instance_valid(_rotor): _rotor.rotation.z+=delta*.85
	if is_instance_valid(_flag): _flag.rotation.z=sin(_phase*1.8)*.025
func can_interact() -> bool:
	if ghost: return false
	if Furnishing.VERBS.has(content_id) and (content_id!="window_wall_5m" or curtained): return not has_node("Construction")
	return Catalog.RECIPES.get(content_id,{}).get("profile","") in ["storage","water"]
func interact(_actor: Node3D) -> Dictionary:
	if not can_interact(): return {}
	if Furnishing.VERBS.has(content_id) and (content_id!="window_wall_5m" or curtained):
		if not home_action.is_valid(): return {}
		return home_action.call(self)
	action_requested.emit(str(Catalog.RECIPES[content_id].profile));return {"event":"used"}

## v003 exports the backing and both skins flush with the ends of the
## framing. Recess the cut ends beneath the 12/14 cm trim, including the
## underside of the lintel. Leave the jambs, pane, sockets and collision intact.
## Work in model space, never mutate the shared imported ArrayMesh.
func _fit_wall_skin(part: MeshInstance3D) -> void:
	const REBATE := 0.045
	var box := part.transform * part.get_aabb()
	var lo := box.position
	var hi := box.end
	var opening := 0.925 if content_id=="door_frame_5m" else 1.4
	var head := 3.1 if content_id=="door_frame_5m" else 3.6
	var thickness := box.size.z
	if content_id=="window_wall_5m" and absf(thickness-0.0755)<0.001 and box.size.x>2.7 and absf(hi.z-0.0905)<0.001:
		# The crossbar and upright otherwise have identical front faces.
		part.position.z += 0.006
		return
	if absf(thickness-0.10)>0.001 and absf(thickness-0.045)>0.001: return
	if absf(lo.x+2.5)<0.001 or absf(hi.x-2.5)<0.001:
		lo.x+=REBATE
		hi.x-=REBATE
	elif absf(lo.x+opening)<0.001 and absf(hi.x-opening)<0.001:
		# Extend the infill over and under the opening to meet the new seams.
		lo.x-=REBATE
		hi.x+=REBATE
		if absf(lo.y-head)<0.001: lo.y+=REBATE
		if absf(hi.y-1.25)<0.001: hi.y-=REBATE
	else:
		return
	# Hide the panel's top and bottom caps where a post crosses the end.
	if absf(hi.y-Catalog.LAYER_HEIGHT)<0.001: hi.y-=0.008
	if absf(lo.y)<0.001: lo.y+=0.003
	var ratio := (hi-lo)/box.size
	part.transform = Transform3D(Basis.from_scale(ratio),lo-box.position*ratio)*part.transform
