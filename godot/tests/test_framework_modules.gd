extends SceneTree
var checks := 0
var failures := 0
class TestState extends "res://src/core/state.gd":
	var id := ""
	var successor := ""
	func enter(_payload: Dictionary) -> void:
		context.events.append("enter:"+id)
		if successor!="": machine.change(successor)
	func exit() -> void: context.events.append("exit:"+id)
class Owner extends RefCounted:
	var events: Array = []
class StorageHost extends Node:
	var save_registry
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)
func _init() -> void: call_deferred("run")
func run() -> void:
	check(not root.has_node("Economy"),"no autoload")
	var owner := Owner.new()
	var machine = preload("res://src/core/state_machine.gd").new()
	var a := TestState.new(); a.id="a"
	var b := TestState.new(); b.id="b";b.successor="c"
	var c := TestState.new(); c.id="c"
	machine.configure(owner,{"a":a,"b":b,"c":c},{"a":["b"],"b":["c"],"c":["a"]},"a")
	check(not machine.change("c") and machine.current=="a","illegal edge rejected")
	check(machine.change("b") and machine.current=="c","entry transition is queued")
	check(owner.events==["enter:a","exit:a","enter:b","exit:b","enter:c"],"exit before enter, exactly once")
	var weak: WeakRef = weakref(owner);owner=null
	check(weak.get_ref()==null,"machine does not retain owner")
	var clock = preload("res://src/time/world_clock.gd").new()
	clock.tick(1200.0)
	check(clock.day==2 and is_equal_approx(clock.seconds,25200.0),"day rollover")
	clock.paused=true;clock.tick(1200.0)
	check(clock.day==2,"paused clock")
	clock.paused=false;clock.rest_to_morning()
	check(clock.day==3 and clock.seconds==25200.0,"rest next morning")
	clock.tick(-1);clock.tick(NAN)
	check(clock.day==3,"invalid time ignored")
	for date in [[1,1,"spring","春",1],[28,1,"spring","春",28],[29,1,"summer","夏",1],
			[56,1,"summer","夏",28],[57,1,"autumn","秋",1],[84,1,"autumn","秋",28],
			[85,1,"winter","冬",1],[112,1,"winter","冬",28],[113,2,"spring","春",1],
			[224,2,"winter","冬",28],[365,4,"summer","夏",1]]:
		clock.from_dict({"day":date[0],"seconds":33300.0,"day_length":1200.0})
		var saved_clock: Dictionary=clock.to_dict()
		var view: Dictionary=clock.query()
		check(view.year==date[1] and view.season==date[2] and view.season_name==date[3]
			and view.season_day==date[4] and view.text=="第%d年 %s%d日 09:15" % [date[1],date[3],date[4]],
			"calendar season/year boundary "+str(date[0]))
		check(not view.has("month") and not view.has("day_of_month") and saved_clock.size()==3
			and clock.to_dict()==saved_clock and view.day==date[0],"seasons derive from the saved elapsed day")
	clock.from_dict({"day":112,"seconds":86399.0,"day_length":1200.0})
	clock.tick(1200.0/86400.0)
	check(clock.day==113 and clock.query().text=="第2年 春1日 00:00","midnight rolls winter into spring")
	var new_year_save: Dictionary=clock.to_dict()
	var restored_clock=preload("res://src/time/world_clock.gd").new();restored_clock.from_dict(new_year_save)
	check(restored_clock.query()==clock.query() and restored_clock.to_dict()==new_year_save,"existing time snapshot restores year and season")
	restored_clock.wake_to_morning()
	check(restored_clock.query().text=="第2年 春1日 06:00","midnight wake stays on the same day after the new year")
	var weather = preload("res://src/weather/weather_service.gd").new()
	var other = preload("res://src/weather/weather_service.gd").new()
	weather.tick(1000.0)
	for i in 100: other.tick(10.0)
	check(weather.to_dict()==other.to_dict(),"weather independent of tick partition")
	var snap: Dictionary = weather.to_dict();other.from_dict(snap)
	weather.tick(500.0);other.tick(500.0)
	check(weather.to_dict()==other.to_dict(),"weather RNG resumes after restore")
	check(not weather.set_weather("storm") and weather.set_weather("rain"),"weather commands validate kind")
	var inv = preload("res://src/inventory/inventory.gd").new(24)
	inv.set_count("rope",5);inv.set_count("coins",100);inv.set_count("wood",20);inv.set_count("parts",20)
	var payments := {"construction_pay":inv.pay,"construction_has":inv.has_all,"construction_missing_text":func(_cost):return "missing"}
	var construction = preload("res://src/construction/construction_service.gd").new();construction.configure(payments)
	check(construction.begin_site_upgrade("home_cabin").ok,"construction without world/UI")
	var after: int = inv.count("coins")
	check(not construction.begin_site_upgrade("home_cabin").ok and inv.count("coins")==after,"duplicate start not charged")
	construction.tick_sites(18.0)
	check(construction.site_level("home_cabin")==2,"construction timer completes")
	construction.from_dict({})
	check(construction.site_level("home_cabin")==1 and construction.site_work.is_empty(),"construction full reset")
	var ship = preload("res://src/ship/ship_service.gd").new();ship.configure(payments)
	check(ship.upgrade_ship().ok and ship.ship_level==2,"ship command uses payment port")
	var facility = preload("res://src/facilities/facility_service.gd").new()
	payments.site_level=construction.site_level;facility.configure(payments)
	check(facility.build_facility("warehouse").ok,"facility command")
	facility.from_dict(facility.to_dict())
	check(facility.facility_unlocked("warehouse"),"warehouse unlock survives restore")
	var nav = preload("res://src/navigation/water_navigation.gd").new()
	nav.shape_query = func():return [{"x":0.0,"z":0.0,"hx":3.0,"hz":3.0,"round":false}]
	check(not nav.is_open_water(0,0),"solid obstacle rejected")
	check(nav.is_open_water(500,0),"open ocean remains unbounded")
	var bounded := preload("res://src/navigation/water_navigation.gd").new()
	bounded.shape_query = nav.shape_query
	bounded.allowed_area = Rect2(-50,-50,100,100)
	check(not bounded.is_open_water(500,0),"explicit scenario boundary rejected")
	check(nav.is_geometric_water(500,0),"open water has no declared occupancy")
	var registry = preload("res://src/save/snapshot_registry.gd").new()
	var applied := []
	registry.register("a",func():return {"v":1},func(d):applied.append(d),{"fields":{"v":{"type":"integer","min":0}},"required":["v"]},{"v":0})
	registry.register("b",func():return {"v":2},func(d):applied.append(d),{"fields":{"v":{"type":"integer","min":0}},"required":["v"]},{"v":0})
	check(not registry.restore({"a":{"v":4},"b":{"v":-1}}).ok and applied.is_empty(),"validate all before any apply")
	check(registry.restore(registry.capture()).ok and applied.size()==2,"registry round trip")
	var storage = preload("res://src/save/save_game.gd")
	check(not storage.decode("{}").ok,"empty JSON rejected")
	check(not storage.decode('{"version":1,"economy":{"inventory":{"capacity":-2,"counts":{}}}}').ok,"negative capacity rejected")
	check(not storage.decode('{"version":1,"economy":{"inventory":{"capacity":24,"counts":{"wood":"bad"}}}}').ok,"invalid nested count rejected")
	check(storage.decode('{"inventory":{"capacity":24,"counts":{"wood":5}}}').ok,"v0 migration")
	check(storage.decode('{"version":99}').get("future",false),"future version protected")
	var host := StorageHost.new()
	host.save_registry=preload("res://src/save/snapshot_registry.gd").new()
	var attempts: Array=[]
	host.save_registry.register("probe",func():return {},func(_data):attempts.append(storage.write("user://during_restore.json",host)),{"type":"object"},{})
	check(host.save_registry.restore({"probe":{}}).ok and not attempts[0].ok and not FileAccess.file_exists("user://during_restore.json"),"reentrant save cannot persist a partial restore")
	host.save_registry.clear()
	host.free()
	registry.clear()
	for service in [construction,facility,ship]: service.ports.clear()
	print("[framework-modules] %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
