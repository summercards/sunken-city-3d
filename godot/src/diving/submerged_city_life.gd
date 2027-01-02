extends Node3D
## Near-shore visual life only. Routes use metres above each city's ground datum.
## No input, movement, game clock, inventory or collision ownership.

const FishPathEmitter = preload("res://src/diving/fish_path_emitter.gd")
const Species = preload("res://src/diving/fish_species.gd")
const WaterLife = preload("res://src/diving/submerged_city_waterlife.gd")
@onready var waterlife := WaterLife.new()
var _depth: float
var _elapsed := 0.0


func _ready() -> void:
	var review: Dictionary = get_parent().get_meta("review")
	_depth = float(review.depth)
	var code := str(get_parent().get("map_id")).trim_prefix("dive_offshore_")
	# Shoals cross the entry window at midwater and circle the landmarks
	# closer to the bottom. Negative Z radii reverse the current.
	_school("Sunline", "silver_fusilier", Vector3(0, _depth-7, 3), 66, 35, 12, 12)
	match code:
		"s1":
			_school("Clockfront", "amber_damselfish", Vector3(14,23,18), 27, -10, 8, 10)
			_school("LibrarySteps", "clown_reef", Vector3(-26,4.6,7.5), 13, 3.3, 7, 10)
			_school("TramStop", "sunset_butterfly", Vector3(7,13,47), 17, -6, 8, 10)
			# Open water above the broken rail, beneath the link and over the plaza.
			_school("TrainWindows", "blue_tang", Vector3(26,22,39), 15, 5, 6, 11)
			_school("LinkShade", "violet_anthias", Vector3(0,7,-14), 6, -3.1, 4, 7)
			_school("Crossing", "silver_fusilier", Vector3(-16,14,24), 17, 4, 7, 16)
		"e1":
			_school("RoadDeck", "crimson_snapper", Vector3(-1,17,24), 16, -14, 6, 8)
			_school("Underpass", "sunset_butterfly", Vector3(0,4.1,11), 2.3, 13, 8, 10)
			_school("ReefSigns", "mint_chromis", Vector3(.4,4.5,-17), 2.7, -7.5, 6, 10)
			# Keep both pulse markers clear. The wider school follows the overpass.
			_school("TunnelExit", "gold_anthias", Vector3(1,6,-32), 2.4, 6, 4, 9)
			_school("SpiralRamp", "emerald_wrasse", Vector3(35,18,-21), 10, -5, 5, 9)
			_school("HighLane", "jade_trevally", Vector3(-3,29,34), 20, 8, 7, 10)
		"n1":
			_school("Breakwater", "jade_trevally", Vector3(17,19,33), 10, -13, 5, 7)
			_school("Hull", "silver_fusilier", Vector3(30,11,1), 3.8, 18, 7, 12)
			_school("Chain", "azure_goby", Vector3(17,10,-43), 7, -3, 5, 8)
			# Small schools beside the ferry, larger fish across the open approach.
			_school("Boarding", "amber_damselfish", Vector3(17,12,6), 5, -8, 6, 13)
			_school("Freight", "blue_tang", Vector3(39,20.5,-47), 9, 6, 5, 9)
			_school("PortEntry", "crimson_snapper", Vector3(8,26,57), 14, 5, 6, 12)
		"w1":
			_school("WesternReef", "emerald_wrasse", Vector3(-3,23,-8), 19, 16, 8, 8)
			_school("Arcade", "blue_tang", Vector3(2,15,29.5), 34, -4, 6, 8)
			_school("Inscription", "ocean_angelfish", Vector3(6,8,5), 6, 4, 5, 10)
			# Two small warm schools lead through the cool sculpture garden.
			_school("WaveGarden", "gold_anthias", Vector3(-14,8.5,12), 7.6, 2.1, 6, 13)
			_school("SunGarden", "sunset_butterfly", Vector3(9,6.4,-7), 4, -4, 4, 7)
			_school("Court", "violet_anthias", Vector3(44,7,-9), 11, 6, 6, 11)
	waterlife.name = "WaterLife"
	add_child(waterlife)
	waterlife.setup(code, review, get_parent().dive_water_level(), get_parent().water_tint)
	_process(0.0)


func _school(label: String, species: String, center: Vector3, rx: float, rz: float,
		groups: int, members: int) -> void:
	# Four joined cubic arcs with a common tangent at the loop seam.
	var path := Path3D.new()
	path.name = label
	path.position = center + Vector3.DOWN*_depth
	path.curve = Curve3D.new()
	for i in 5:
		var a := (i%4)*PI*.5
		var handle := Vector3(-rx*sin(a), .35*cos(a), rz*cos(a)) * .55228475
		path.curve.add_point(Vector3(rx*cos(a), .35*sin(a), rz*sin(a)), -handle, handle)
	var emitter := FishPathEmitter.new()
	emitter.name = "School"
	emitter.species = species
	emitter.school_layout = 1
	emitter.seed_value = hash(label)
	emitter.school_size = members
	emitter.count = groups * members
	emitter.school_radius = float(Species.get_species(species).length)*4.2
	emitter.school_stretch = 1.35
	emitter.spread_width = emitter.school_radius*1.1
	emitter.spread_height = emitter.school_radius*.75
	emitter.spread_length = emitter.school_radius*emitter.school_stretch
	path.add_child(emitter)
	add_child(path)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	visible = camera != null and camera.projection == Camera3D.PROJECTION_PERSPECTIVE
	if not is_visible_in_tree():
		return
	_elapsed += delta
	waterlife.sample(to_local(camera.global_position), _elapsed)
