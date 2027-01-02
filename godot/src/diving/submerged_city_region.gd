extends "res://src/diving/offshore_region.gd"
## Production city maps retain the offshore controller and the map's own Y=0.
## Reuse the optical pipeline without loading home geometry or its gameplay.
const CITY_SHADER = preload("res://shaders/submerged_city.gdshader")
const CityGardens = preload("res://src/diving/submerged_city_gardens.gd")
@export var water_tint := Vector3.ONE
var _optics := Optics.new()
var _initial_light: Dictionary = {}
var _clock := 0.0


func _ready() -> void:
	super._ready()
	# Localize once per distinct finish, not per instance or LOD. Never write
	# time, sun or waterline into an imported mesh or a shared .tres.
	var local := {}
	var finishes: Array[ShaderMaterial] = []
	for item in find_children("*", "MeshInstance3D", true, false):
		var mi := item as MeshInstance3D
		if not mi.mesh or mi.mesh.get_surface_count() == 0:
			continue
		var mat := mi.get_active_material(0) as ShaderMaterial
		if not mat or mat.shader != CITY_SHADER:
			continue
		if not local.has(mat):
			var instance := mat.duplicate() as ShaderMaterial
			local[mat] = instance
			finishes.append(instance)
		mi.material_override = local[mat]
	var water := $Water as MeshInstance3D
	var underside := water.get_active_material(0).duplicate() as ShaderMaterial
	water.material_override = underside
	_optics.bind($Camera, $Sun, $WorldEnvironment.environment, underside,
		dive_water_level(), finishes, finishes, water_tint)
	configure_underwater_light(_initial_light)
	_fit_entry_frames()
	var gardens := CityGardens.new()
	gardens.name = "HomeReef"
	add_child(gardens)


func configure_underwater_light(profile: Dictionary) -> void:
	if not _optics.surface:
		_initial_light = profile.duplicate(true)
		return
	_optics.configure(profile)
	$Life.waterlife.set_sunlight(_optics.strength)
	_update_underwater_view()


func _viewer_depth() -> float:
	var y: float = $Camera.global_position.y if phase == "surface" else diver_pos.y
	return maxf(0.0, dive_water_level() - y)


func _update_underwater_view() -> void:
	var entry := dive_entry_progress() if phase == "enter" and entry_verified else 0.0
	_optics.update_view(_viewer_depth(), Vector3(_entry_start.x, _entry_start.z, entry),
		phase != "surface" and air.lamp)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	_update_underwater_view()
	sample_underwater_optical_time(_clock)


func sample_underwater_optical_time(seconds: float) -> void:
	_optics.sample_time(seconds)


func underwater_surface_debug_runtime() -> Dictionary:
	return {"map": map_label, "water_level": dive_water_level(),
		"view_depth": _viewer_depth(), "sun_strength": _optics.strength}


func underwater_surface_debug_materials() -> Array:
	return [_optics.surface] if _optics.surface else []


func underwater_far_fog_materials() -> Array[ShaderMaterial]:
	return [_optics.fog, _optics.sky]



# Existing v006 closed double doors. Local front planes include the export
# pivot offset. Keep the existing jambs behind the trim and the fixed collider.
const ENTRY_FRONT := {"flats":8.8875, "office":8.8875, "shop":5.825, "condo":7.8875, "block":9.8875}
const ENTRY_FRAME = preload("res://assets/models/facilities/gift_kiosk/entry_frame/entry_frame.glb")
const EntryMaterials = preload("res://src/diving/uw_materials.gd")


func _fit_entry_frames() -> void:
	var source := ENTRY_FRAME.instantiate()
	var parts := source.find_children("*", "MeshInstance3D", true, false)
	var metal := EntryMaterials.from_color(Color("789699"), {"roughness":.46})
	var sill := EntryMaterials.from_color(Color("a39883"))
	for group in [$Neighbourhood, $Skyline]:
		for building in group.get_children():
			var key: String = building.scene_file_path.get_file().get_basename()
			if not ENTRY_FRONT.has(key):
				continue
			# Clear width 3.53 m around 3.46 m of glass. Jamb feet meet
			# the slab at .50 m and the head meets the canopy at 2.90 m.
			for part: MeshInstance3D in parts:
				var trim := MeshInstance3D.new()
				var threshold := part.name.ends_with("Matte")
				trim.name = "Threshold" if threshold else "EntryFrame"
				trim.mesh = part.mesh
				trim.material_override = sill if threshold else metal
				trim.position = Vector3(0, .5, ENTRY_FRONT[key] + .028)
				trim.scale = Vector3(1.47, 2.40 / 4.90, .53)
				trim.visibility_range_end = 48.0
				trim.visibility_range_end_margin = 3.0
				trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				building.add_child(trim)
	source.free()
