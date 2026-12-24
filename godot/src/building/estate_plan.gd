extends RefCounted
## The drawings contain only offsets from the configured workshop. Instance IDs,
## costs and actual support bindings come from the live building service.
const Catalog = preload("res://src/building/building_catalog.gd")
const STAGES := ["海上引桥与中庭","向阳田埂","背风宅地","西园 · 24 畦","东园 · 24 畦","海景客厅和厨房","左梯与二楼长廊","卧室和海景书房","茅草屋顶和观景台","家具与生活设施"]
const TRIMS := ["coast","thatch_nw","thatch_ne","thatch_sw","thatch_se","grove","house","outside","gable","chimney","terrace","tide_rug","sun_rug"]
const DECK := "platform_5x5"
const WINDOW := "window_wall_5m"
const DOOR := "door_frame_5m"
const RAIL := "railing_5m"
var origin: Vector2
var rows: Array[Dictionary] = []

const PLOTS := ["东湾","东北湾","东南湾"]
const OFFSETS := [0,-25,25]
var legacy: bool
func _init(se: Dictionary, phase: int, old_plan := false, plot := 0) -> void:
	legacy=old_plan
	origin = Vector2(se.px,se.pz) + Vector2(25,OFFSETS[plot])
	match phase:
		0:
			# Connect to the starter edge before turning toward the selected bay.
			var start_z: int=(0 if plot==2 else -5)-OFFSETS[plot]
			for z in range(start_z,-5,5 if start_z< -5 else -5):
				_add(DECK,-20,z)
			_add(DECK,-20,-5)
			_add(DECK,-15,-5)
			for x in range(-15,16,5): _add(DECK,x,0,0,0,"grove" if abs(x)==15 else "house")
		1:
			for z in [5,10]:
				for x in range(-15,16,5): _add(DECK,x,z)
		2:
			for x in range(-10,16,5): _add(DECK,x,-5)
			for x in range(-15,16,5): _add(DECK,x,-10,0,0,_rug(x,0))
		3,4:
			var side := -1 if phase == 3 else 1
			for z in [4,6,8,10]:
				for x in [3,5,7,10,12,14]: _add("planter",side*x,z)
			_add("water_barrel",side*1.5,6.7)
			_add("water_barrel",side*15.8,8)
		5:
			_rooms(0)
			for x in [-7.5,-2.5,2.5,7.5,12.5]: _add("post_5m",x,2.5)
			for x in [-12.5,12.5]: _add("post_5m",x,-7.5)
			_add("post_5m",12.5,-12.5)
		6:
			_add("stairs_5m",-10,0)
			_add(DECK,-10,-5,1)
			for z in [-5,-10]:
				for x in [-5,0,5]: _add(DECK,x,z,1,0,_rug(x,1) if z==-10 else "house")
			_add(DECK,10,-10,1)
			_add("post_5m",12.5,-7.5,1)
			_add("post_5m",12.5,-12.5,1)
			_add(RAIL,12.5,-10,1,1)
			_add(RAIL,10,-12.5,1,2)
			_add(RAIL,10,-7.66,1)
			for x in [-5,0,5,10]:
				_add(DECK,x,0,1)
				_add(RAIL,x,2.5,1,0,"terrace")
			_add(RAIL,-12.5,-5,1,3)
			_add(RAIL,-10,-7.5,1,2)
			_add(RAIL,-7.5,0,1,3)
			_add(RAIL,12.5,0,1,1)
		7: _rooms(1)
		8:
			_add("stairs_5m",10,-5,1)
			_add(DECK,10,-10,2)
			_add(DECK,5,-10,2)
			_add(DECK,5,-5,2)
			for x in [-5,0]:
				_add("roof_slope_5x5",x,-5,2,0,"gable" if legacy else ("thatch_sw" if x==-5 else "thatch_se"))
				_add("roof_slope_5x5",x,-10,2,2 if legacy else 0,("chimney" if x==-5 else "gable") if legacy else ("thatch_nw" if x==-5 else "thatch_ne"))
			for x in [5,10]: _add(RAIL,x,-12.5,2,2,"terrace")
			_add(RAIL,5,-2.5,2,0,"terrace")
			_add(RAIL,12.5,-10,2,1,"terrace")
			_add(RAIL,7.5,-5,2,1,"terrace")
		9: _furnish()

func _rug(x: int,level: int) -> String:
	if abs(x)>5 or (x==-5 and level==0): return "house"
	return "tide_rug" if (x==0)==(level==0) else "sun_rug"

func _rooms(level: int) -> void:
	if legacy:
		_old_rooms(level)
		return
	# Keep the western two bays open as one living room. Upstairs a
	# single bedroom opens onto a study and a sheltered potting room.
	for x in [-5,0,5]:
		_add(DOOR if x==0 or (x==5 and level==1) else WINDOW,x,-2.5,level,0,"coast")
		_add(WINDOW,x,-12.5,level,2,"coast")
	for z in [-5,-10]:
		if level==1: _add(DOOR if z==-5 else "wall_5m",-2.5,z,level,1)
		_add(DOOR if z==-5 else "wall_5m",2.5,z,level,1)
		_add(DOOR if z==-5 else WINDOW,-7.5,z,level,3,"coast")
		_add(DOOR if level==1 and z==-10 else WINDOW,7.5,z,level,1,"coast")

func _old_rooms(level: int) -> void:
	for x in [-5,0,5]:
		_add(DOOR if x == 0 or level == 1 else WINDOW,x,-2.5,level,0,"outside")
		_add(WINDOW,x,-12.5,level,2,"outside")
	for z in [-5,-10]:
		for x in [-2.5,2.5]: _add(DOOR if z == -5 else "wall_5m",x,z,level,1)
		_add(DOOR if z == -5 else WINDOW,-7.5,z,level,3,"outside")
		_add(DOOR if level==1 and z==-10 else WINDOW,7.5,z,level,1,"outside")

func _furnish() -> void:
	if legacy:
		_old_furnish()
		return
	_add("cottage_sofa",-3.9,-10.3)
	_add("table",-3.9,-8.3,0,0,"house",1)
	_add("cottage_lantern",-5.65,-10.25)
	_add("storage_crate",-6.65,-7.55,0,1)
	_add("flower_pot",1.65,-11.5,0,0,"house",1)
	_add("cottage_kitchen",5,-11.55)
	_add("storage_crate",6.7,-9.8,0,1)
	_add("table",5,-8.1)
	_add("stool",5,-7)
	_add("cottage_lantern",3.2,-10.7)
	_add("cottage_paint",1.55,-1.7)
	_add("cottage_purifier",6.15,-1.45)
	_add("cottage_bed",-5,-10.35,1)
	_add("cottage_lantern",-6.35,-10.55,1)
	_add("storage_crate",-3.5,-8.65,1,3)
	_add("table",0,-10.65,1,0,"house",2)
	_add("stool",0,-9.55,1)
	_add("cottage_lantern",1.6,-10.7,1)
	_add("cottage_sofa",-4.9,-0.95,1)
	for i in 4: _add("flower_pot",6.6,-8.4+i*1.35,1,0,"house",1+i%2)
	_add("water_barrel",4,-10,1)
	_add("cottage_solar",5,-11.35,2)
	_add("flag",11.55,-11.5,2)
	_add("cottage_lantern",6.8,-3.5,2)
	_tea(5,-6,2,1)
	for side in [-1,1]:
		for x in [1.6,6.6]: _add("flower_pot",side*x,1.68,1,0,"house",1 if x<2 else 2)
		_add("cottage_lantern",side*1.5,3.35)
		_add("cottage_lantern",side*1.5,11.45)
		_add("windmill",side*16,3.5)
		_add("flag",side*16,11.5)
		for x in [5,10,15]: _add(RAIL,side*x,12.5,0)
		for z in [5,10]: _add(RAIL,side*17.5,z,0,1)

func _old_furnish() -> void:
	for level in [0,1]:
		for x in [-5,0,5]:
			_add("lamp_post",x-1.8,-11.8,level)
			if level == 0 and x == -5:
				for z in [-11.5,-9.5]:
					_add("storage_crate",-5.8,z)
					_add("water_barrel",-4.1,z)
			elif level == 1 and x == 5:
				for i in 4: _add("flower_pot",6.6,-8.4+i*1.35,1,0,"house",1+i%2)
				for i in 3: _add("flower_pot",11.7,-11.4+i*1.4,1,0,"house",1+i%2)
				_add("water_barrel",4,-10,1)
			else:
				_tea(x,-9.5,level,1 if x == 0 else 2)
				_add("flower_pot",x+1.75,-11.7,level,0,"house",level+1)
	_tea(5,-6,2,1)
	_add("windmill",4,-11.4,2)
	_add("flag",11.5,-11.5,2)
	_add("lamp_post",6.7,-3.3,2)
	for x in [-6.7,6.7]: _add("flower_pot",x,1.7,1,0,"house",1)
	for side in [-1,1]:
		_add("lamp_post",side*1.4,3.4)
		_add("lamp_post",side*1.4,11.4)
		_add("windmill",side*16,3.5)
		_add("flag",side*16,11.5)
		for x in [5,10,15]: _add(RAIL,side*x,12.5,0)
		for z in [5,10]: _add(RAIL,side*17.5,z,0,1)

func _tea(x: float,z: float,level: int,style: int) -> void:
	_add("table",x,z,level,0,"house",style)
	for side in [-1,1]: _add("stool",x+side*1.1,z,level)

func _add(kind: String,x: float,z: float,level := 0,turn := 0,trim := "house",ambience := 0) -> void:
	var row := {"kind":kind,"px":origin.x+x,"pz":origin.y+z,"py":level*Catalog.LAYER_HEIGHT,"turn":turn,"support":"","estate":trim}
	if ambience: row.ambience = ambience
	rows.append(row)

func cost() -> Dictionary:
	var result := {}
	for part in rows:
		var price: Dictionary = Catalog.RECIPES[part.kind].cost
		for key in price: result[key] = int(result.get(key,0)) + int(price[key])
	return result

# The first plank sits immediately beyond the measured edge. Rotate the
# whole plan, including stairs and trim, around that plank.
static func heading(v: Vector2, turn: int) -> Vector2:
	for i in turn: v=Vector2(v.y,-v.x)
	return v

func align(site: Dictionary) -> void:
	var turn:=int(site.turn)
	var center:=Vector2(site.x,site.z)+heading(Vector2(25,5),turn)
	for part in rows:
		var at:=center+heading(Vector2(part.px,part.pz)-origin,turn)
		part.px=at.x
		part.pz=at.y
		part.turn=(int(part.turn)+turn)%4
	origin=center

static func areas(site: Dictionary) -> Array:
	if site.is_empty(): return []
	var turn:=int(site.turn)
	var anchor:=Vector2(site.x,site.z)
	var half:=heading(Vector2(17.5,12.5),turn).abs()
	return [Rect2(anchor+heading(Vector2(25,5),turn)-half,half*2),Rect2(anchor+heading(Vector2(5,0),turn)-Vector2.ONE*2.5,Vector2.ONE*5)]
