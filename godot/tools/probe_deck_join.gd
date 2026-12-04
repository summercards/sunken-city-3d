extends SceneTree
## 只读探针：量出浅水养殖台四周木板的实际接触长度与判定原因。
##
## 2026-12-05：energy 与 building-base-neighbors 都报「木板要接在同层平台边」，
## 但按 Catalog.BASE 与 TILE 手算，环上的格子与平台是整边相接的。先量真值再改断言。
## 不写存档、不改场景、不提交建造。

const Catalog = preload("res://src/building/building_catalog.gd")

func _init() -> void: call_deferred("run")

func run() -> void:
	var main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main._autosave_on = false
	main.world_clock.paused = true
	main.weather_service.paused = true
	main.title_camera.begin(main.cam)
	main.title_camera.finish(main.cam)
	main._enter_game()
	main.restore_world_state({"zone":"zone5","landing":"main","mode":0,"player":[22.0,1.48,16.0],"far_sea":false})
	for i in 6: await process_frame

	print("[probe] ORIGIN=", Catalog.ORIGIN, " BASE=", Catalog.BASE, " TILE=", Catalog.TILE,
		" JOIN_MIN=", Catalog.JOIN_MIN)
	var fixed: Array = []
	for id in main.building._fixed:
		fixed.append(main.building._fixed[id])
	print("[probe] fixed supports=", fixed.size())
	for item in fixed:
		print("[probe]   fixed id=", item.get("id",""), " kind=", item.get("kind",""),
			" rect=", Catalog.footprint_rect(item), " left=", item.get("left", 0.0))

	print("[probe] --- 重启前（含初始种植床）query=", main.building.query().size(), " ---")
	_dump(main, "before")
	var empty_layout := {"version":1, "next_id":1, "instances":[],
		"starter_planters":true, "starter_planters_packed":true}
	print("[probe] from_dict(empty)=", main.building.from_dict(empty_layout),
		" query=", main.building.query().size())
	main.building_world.sync()
	for i in 4: await process_frame
	_dump(main, "after")
	main.queue_free()
	await process_frame
	quit(0)

func _dump(main, tag: String) -> void:
	var ring := [Vector2i(0,-1), Vector2i(1,-1), Vector2i(2,-1),
		Vector2i(0,2), Vector2i(1,2), Vector2i(2,2),
		Vector2i(3,0), Vector2i(3,1), Vector2i(-1,0), Vector2i(-1,1),
		Vector2i(0,0), Vector2i(1,0), Vector2i(2,1)]
	for cell: Vector2i in ring:
		var request := {"kind":"deck","x":cell.x,"z":cell.y,"px":0.0,"pz":0.0,"turn":0,"support":""}
		var rect: Rect2 = Catalog.footprint_rect(request)
		var contact: float = Catalog.platform_contact(rect, main.building.layout(), Catalog.elevation(request))
		var reason: String = main.building.can_place(request)
		print("[probe] %s %s rect=%s contact=%.3f reason=%s"
			% [tag, str(cell), str(rect), contact, reason if reason != "" else "OK"])
