extends "res://tests/test_keyboard_building.gd"
## Main with an isolated layout and real keyboard events, using the existing
## keyboard test's input helpers. No simulated refund or energy budget.
const Garden=preload("res://tests/home_roof_fixture.gd")

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name","")).begins_with("sea-verification/"):
		quit(2)
		return
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on=false
	main.set_process(false)
	main.set_physics_process(false)
	main.cam.set_process(false)
	main.boat.set_process(false)
	economy=root.get_node("Economy")
	economy.set_process(false)
	await process_frame
	main._title_active=false
	main.journey.begin_new_journey()
	main.journey.unlock_for_npc("npc_nan_zhi")
	var bag=economy.inventory
	var bed=Garden.garden(main,bag)
	var center:=Catalog.ORIGIN+Vector3(bed.px,0,bed.pz)
	main.cam.follow_enabled=false
	main.cam.global_position=center+Vector3(-5,7,8)
	main.cam.look_at(center+Vector3(1,0,-1))
	editor=main.building_controller
	await physics_frame
	await key(KEY_K)
	check(editor.book.visible and editor.view.buttons.undo.disabled,"no undo for starter beds")
	await seek("planter")
	await key(KEY_ENTER)
	var initial: Vector3=editor.keyboard_cursor
	send(KEY_RIGHT,true)
	for i in 4: send(KEY_RIGHT,true,true)
	send(KEY_RIGHT,false)
	check(is_equal_approx(editor.keyboard_cursor.distance_to(initial),0.5),"held arrow traverses five steps")
	var stock: int=bag.count("wood")
	editor.keyboard_cursor=center
	editor.manual_level=true
	editor.update_preview(Vector2.ZERO)
	await key(KEY_ENTER)
	var first: String=editor._last_built_id
	check(first!="" and bag.count("wood")==stock-3,"player build tracked after payment")
	if first=="":
		await _finish()
		return
	await key(KEY_Z)
	check(not editor.demolition.confirmation_open(),"unfinished work cannot be undone")
	await settle()
	var original: Dictionary=main.building.row(first)
	var energy: float=economy.energy.current
	await key(KEY_M)
	await select_target(first)
	await key(KEY_E)
	await key(KEY_E)
	check(editor.moving_id=="" and main.building.row(first)==original and energy==economy.energy.current,"unchanged pose costs nothing")
	var distant: Dictionary=main.building.row("built_1")
	check(not main._construction_in_reach(distant),"far end lies beyond pickup distance")
	await select_target(distant.id)
	await key(KEY_E)
	check(editor.moving_id=="" and editor._hint_text.contains("靠近"),"remote pickup denied")
	check(main.building.row(distant.id)==distant and energy==economy.energy.current,"remote pickup leaves state untouched")
	editor.close()
	await key(KEY_K)
	await key(KEY_C)
	check(editor.recipe=="planter" and not editor._extension.is_empty() and editor.view.buttons.place.visible,"resume along adjacent clear edge")
	check(editor._hint_text=="" and bag.count("wood")==stock-3,"adjacent preview free and reachable "+editor._hint_text)
	if editor._extension.is_empty():
		await _finish()
		return
	var rect:=Catalog.footprint_rect(original)
	check(not rect.intersects(Catalog.footprint_rect(editor.preview)),"adjacent preview does not overlap source")
	await key(KEY_ENTER)
	await settle()
	var second: String=editor._last_built_id
	check(first!=second and bag.count("wood")==stock-6,"extension charges once")
	await key(KEY_Z)
	check(editor.demolition.confirmation_open() and editor.demolition.no_button.has_focus(),"undo needs confirmation default keep")
	await key(KEY_ENTER)
	check(not main.building.row(second).is_empty() and bag.count("wood")==stock-6,"default keep does not refund")
	await key(KEY_Z)
	await key(KEY_RIGHT)
	await key(KEY_ENTER)
	check(main.building.row(second).is_empty() and not main.building.row(first).is_empty(),"undo targets only latest item")
	check(bag.count("wood")==stock-3 and editor._last_built_id=="","single refund clears undo")
	await key(KEY_Z)
	check(not editor.demolition.confirmation_open() and bag.count("wood")==stock-3,"no repeated refund")
	editor.close()
	await _oceanside()
	await _finish()

func _oceanside() -> void:
	var board:={"kind":"platform_5x5","px":180.0,"pz":140.0,"turn":0,"py":0.0,"origin":"boat"}
	var center: Vector3=main.building_world.position_for(board)
	main.boat.place_at(center+Vector3(-4.9,-0.36,0),0)
	main.actor_controller.restore_pose({"mode":1})
	editor.open_keyboard()
	editor.select_recipe("platform_5x5")
	editor._request_build(board)
	await settle()
	check(editor._last_built_id!="","offshore platform ready")
	await key(KEY_C)
	check(not editor._extension.is_empty() and editor._hint_text!="","out of range extension is only a preview")
	var stock: int=economy.inventory.count("wood")
	await key(KEY_ENTER)
	check(economy.inventory.count("wood")==stock,"cannot auto-build afar")
	main.boat.place_at(center+Vector3(-4.9,-0.36,5),0)
	await key(KEY_C)
	check(editor._hint_text=="" and Catalog.contact_length(Catalog.footprint_rect(board), Catalog.footprint_rect(editor.preview))>4.99,"after positioning the boat the next board shares its whole edge")
	await key(KEY_ENTER)
	await settle()
	check(economy.inventory.count("wood")==stock-20,"nearby edge accepted")
	await key(KEY_Z)
	check(editor.demolition.confirmation_open(),"offshore undo available")
	var snapshot: Dictionary=main.building.to_dict()
	check(main.building.from_dict(snapshot),"restored layout")
	check(editor._last_built_id=="" and not editor.demolition.confirmation_open(),"load invalidates held confirmation and last ID")

func _finish() -> void:
	main.queue_free()
	await process_frame
	print("[building-comfort] %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
