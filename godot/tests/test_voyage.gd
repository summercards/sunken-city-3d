extends SceneTree
const Catalog = preload("res://src/ship/vessel_catalog.gd")
var ship = preload("res://src/ship/ship_service.gd").new()
var bag = preload("res://src/inventory/inventory.gd").new(24)
var checks := 0
var failures := 0

func _init() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[voyage] FAIL ",label)

func surface_box(offset := 0.0) -> void:
	var hook = ship.dredge
	hook.advance(3.5 * (hook.target + offset))
	ship.dredge_press()
	check(hook.phase == "lift" and hook.snapshot().reward.is_empty(),"contents hidden")
	hook.advance(2.5)
	check(hook.phase == "locked" and hook.snapshot().reward.is_empty(),"await confirmation")

func run() -> void:
	ship.bind_supplies(bag,null)
	check(Catalog.SIZE.swift.x < Catalog.SIZE.skiff.x and Catalog.SHIPS.swift.speed == 2.0,"small and quick")
	check(Catalog.SIZE.storm.z > Catalog.SIZE.work.z and Catalog.SIZE.storm.z * 6.07 > 3.0 * Catalog.SIZE.storm.x * 3.14,"long rescue hull")
	check(Catalog.SIZE.cargo.z > Catalog.SIZE.storm.z and Catalog.SHIPS.cargo.speed < 1.0,"slow cargo")
	check(not ship.begin_dredge("home_seabed",1).ok,"work only")
	ship.from_dict({"ship_level":3})
	check(not ship.begin_dredge("fake",1).ok and ship.begin_dredge("home_seabed",1).ok,"region check")
	var hook = ship.dredge
	check(not ship.switch_vessel("sail").ok,"no switch mid-hoist")
	hook.advance(3.6)
	check(hook.phase == "miss","auto miss")
	hook.advance(1.1)
	check(ship.begin_dredge("home_seabed",1).ok,"retry")
	ship.dredge_press()
	hook.advance(1.1)
	check(hook.phase == "" and not ship.hauled("home_seabed",1),"early release")
	for area in ["home_seabed","offshore_n4"]:
		check(ship.begin_dredge(area,1).ok,"separate grounds")
		surface_box()
		var before: Dictionary = ship.to_dict()
		ship.from_dict(before)
		check(hook.phase == "" and ship.begin_dredge(area,1).ok,"unsold catch resets")
		surface_box()
		ship.dredge_press()
		check(hook.phase == "open" and hook.snapshot().reward.get("shell",0)==2,"bonus")
		var after: Dictionary = ship.to_dict()
		ship.dredge_press()
		check(ship.to_dict()==after and hook.phase=="open","double press")
		hook.advance(1.1)
		ship.dredge_press()
		check(hook.phase=="" and not ship.begin_dredge(area,1).ok,"same day")
		ship.from_dict(after)
		check(not ship.begin_dredge(area,1).ok and Catalog.validate(after,1)=="","save/load")
	var data: Dictionary = ship.to_dict()
	data.fleet.hauls.home_seabed = 2
	check(Catalog.validate(data,1)!="","future day")
	data.fleet.hauls = {"offshore_ne4":1}
	check(Catalog.validate(data,1)!="","invalid sector")
	data.fleet.erase("hauls")
	check(Catalog.validate(data,1)=="","old v1 fleet")
	data.fleet.hold = {"wood":24}
	ship.from_dict(data)
	check(ship.begin_dredge("offshore_n4",2).ok,"next day")
	surface_box(0.07)
	bag.set_count("vegetable",960)
	ship.dredge_press()
	check(hook.blocked and hook.phase=="locked" and not ship.hauled("offshore_n4",2),"both full")
	bag.set_count("vegetable",0)
	ship.dredge_press()
	check(hook.phase=="open" and hook.destination=="背包" and not bag.all().is_empty() and not bag.all().has("shell"),"fallback")
	print("[voyage] %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
