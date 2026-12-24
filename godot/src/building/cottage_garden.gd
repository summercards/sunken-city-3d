extends RefCounted
## Reuse the plant workshop's weighted foliage and the world's wind clock.
const Wind = preload("res://src/plant_authoring/wind_runtime.gd")
const Camphor = preload("res://scenes/town/trees/town_tree_camphor.tscn")
const Maple = preload("res://scenes/town/trees/town_tree_maple.tscn")
const Grass = preload("res://src/ambient/vegetation/piece.gd")
const Daisy = preload("res://scenes/components/solar_cabin/daisy.tscn")

const Coral = preload("res://scenes/crops/flower_coral.tscn")
const Soil = preload("res://scenes/buildables/cultivation_bed_model.tscn")

# Sample the same World breeze as PlantWindRuntime, pivoting at the roots.
class WindowBox extends Node3D:
	var stems: Array[Node3D]=[]
	func _process(_delta: float) -> void:
		if not is_visible_in_tree(): return
		var owner_node:=get_tree().get_first_node_in_group(Wind.OWNER_GROUP)
		if owner_node==null: return
		var axis: Vector2=owner_node.direction
		var time: float=owner_node.elapsed
		var gain: float=clampf(owner_node.strength,0,2)*0.105
		var local_dir:=global_basis.inverse()*Vector3(axis.x,0,axis.y)
		for stem in stems:
			var angle:=gain*sin(time*2.15+stem.position.x*2.0+global_position.z)
			stem.rotation=Vector3(local_dir.z*angle,0,-local_dir.x*angle)

static func plant(model: Node3D) -> void:
	var trough:=Soil.instantiate() as Node3D
	trough.scale=Vector3(2.25,1,3.1)
	model.add_child(trough)
	var wind := Wind.new()
	wind.position.y=0.31
	wind.name="WindGarden"
	wind.wind_gain=1.4
	var tree: Node3D = Camphor.instantiate() if model.global_position.x<50 else Maple.instantiate()
	tree.scale=Vector3.ONE*0.77
	wind.add_child(tree)
	model.add_child(wind)
	for i in 12:
		var grass:=Grass.new()
		grass.wind_phase=float(i)/12
		grass.position=Vector3(cos(i*2.4),0,sin(i*2.4))*(0.32+i*0.08)
		grass.position.y=0.32
		model.add_child(grass)

static func flowers(model: Node3D) -> void:
	var bed:=WindowBox.new()
	bed.name="SeaFlowers"
	bed.position=Vector3(0,1.07,0.51)
	model.add_child(bed)
	for i in 7:
		var strand:=Grass.new()
		strand.wind_phase=float(i)/7
		strand.position.x=(i-3)*0.36
		strand.scale=Vector3.ONE*0.56
		bed.add_child(strand)
		var pivot:=Node3D.new()
		pivot.position=strand.position
		bed.add_child(pivot)
		bed.stems.append(pivot)
		var flower: Node3D=_bouquet() if i%2==0 else Daisy.instantiate()
		flower.scale=Vector3.ONE*(0.85 if i%2==0 else 0.66)
		flower.rotation.y=i*1.7
		pivot.add_child(flower)

# Share the mature stage as a single tuft. Construction animates a whole
# flower instead of spawning dozens of tracks for its leaves and petals.
static var _coral_mesh: ArrayMesh
static func _bouquet() -> MeshInstance3D:
	if _coral_mesh==null:
		var crop:=Coral.instantiate()
		var batches: Dictionary={}
		for part: MeshInstance3D in crop.get_node("Stage3Harvest").get_children():
			var material:=part.mesh.surface_get_material(0)
			if not batches.has(material):
				var batch:=SurfaceTool.new()
				batch.begin(Mesh.PRIMITIVE_TRIANGLES)
				batch.set_material(material)
				batches[material]=batch
			batches[material].append_from(part.mesh,0,part.transform)
		_coral_mesh=ArrayMesh.new()
		for batch in batches.values(): batch.commit(_coral_mesh)
		crop.free()
	var bouquet:=MeshInstance3D.new()
	bouquet.mesh=_coral_mesh
	return bouquet
