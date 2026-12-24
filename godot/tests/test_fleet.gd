extends SceneTree

const Catalog = preload("res://src/ship/vessel_catalog.gd")
const Ship = preload("res://src/ship/ship_service.gd")
var checks := 0
var failures := 0
var ship = Ship.new()
var wallet = preload("res://src/inventory/inventory.gd").new(128)
var energy = preload("res://src/energy/energy_service.gd").new()
var reentered := false

func _init() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[fleet] FAIL ",label)

func pay(cost: Dictionary) -> bool:
	if not wallet.has_all(cost): return false
	reentered = ship.upgrade_ship().ok
	return wallet.exchange(cost,{}).ok

func run() -> void:
	ship.configure({"construction_pay":pay, "construction_has":wallet.has_all,
		"construction_missing_text":func(_cost): return "缺材料"})
	ship.bind_supplies(wallet,energy)
	check(ship.offerings().size() == 2 and not ship.upgrade_ship().ok,"only first offer, no free upgrade")
	for id in ["coins","wood","parts","rope","vegetable"]: wallet.set_count(id,450)
	check(ship.upgrade_ship().ok and not reentered and wallet.count("coins")==425,"one charge")
	check(not ship.stow("deposit","coins",1).ok,"no currency")
	check(ship.stow("deposit","vegetable",5).ok and ship.to_dict().fleet.stories.is_empty(),"five is not six")
	check(not ship.stow("eat","vegetable",1).ok,"full stamina")
	energy.spend("build")
	check(ship.stow("eat","vegetable",1).ok and energy.current==100 and ship.to_dict().fleet.hold.vegetable==4,"meal")
	check(ship.upgrade_ship().ok and wallet.count("coins")==365 and ship.offerings().size()==3,"no spoilers")
	check(not ship.build_vessel("storm").ok and not ship.upgrade_ship().ok,"no bypass")
	ship.record_passage(599.0,0.44)
	check(ship.offerings().size()==3,"below thresholds")
	ship.record_passage(600.0,0.2)
	check(ship.offerings().size()==4 and ship.build_vessel("swift").ok,"distance")
	check(not ship.build_vessel("swift").ok and wallet.count("coins")==275,"repeat protection")
	check(ship.stow("gear","motor",1).ok and ship.active_spec().speed>1.6,"motor")
	check(not ship.stow("gear","fin",1).ok,"rack full")
	ship.record_passage(450.0,0.8)
	check(ship.build_vessel("storm").ok and ship.active_spec().resistance==0.95,"storm hull")
	check(ship.stow("gear","fin",1).ok and ship.active_spec().resistance>0.95,"fin")
	check(ship.stow("deposit","wood",2).ok and ship.build_vessel("cargo").ok,"cargo story")
	check(ship.stow("gear","winch",1).ok and ship.extra_reach()==2.0,"winch")
	check(ship.stow("deposit","wood",114).ok and ship.hold_snapshot().used==120,"exact capacity")
	var before: Dictionary = ship.to_dict()
	check(not ship.switch_vessel("work").ok and not ship.stow("deposit","wood",1).ok and before==ship.to_dict(),"no loss")
	check(Catalog.validate(before)=="" and wallet.count("coins")==90,"all bills")
	ship.from_dict({"ship_level":2})
	check(ship.active_id=="sail" and ship.hold_snapshot().used==0,"legacy")
	ship.from_dict(before)
	check(ship.to_dict()==before and ship.offerings().size()==6,"restore")
	for key in ["winch","fin","motor"]: ship.stow("gear",key,1)
	check(not ship.switch_vessel("swift").ok,"cargo overflow without fittings")
	check(ship.stow("withdraw","wood",116).ok and ship.stow("withdraw","vegetable",4).ok,"unload")
	check(ship.switch_vessel("skiff").ok and ship.ship_level==3 and ship.active_spec().range_m==300.0 and wallet.count("coins")==90,"free change and preserve progression")
	before.fleet.active = "skiff"
	check(Catalog.validate(before)!="","forged hold")
	before.fleet.active = "cargo"
	before.fleet.hold = {"coins":12}
	check(Catalog.validate(before)!="","forged goods")
	ship.ports.clear()
	energy.free()
	print("[fleet] %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
