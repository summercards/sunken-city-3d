extends SceneTree
var checks := 0
var failures := 0
var main
var iris_phases: Array[String] = []
func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func click(point: Vector2) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=point
		e.pressed=down
		root.push_input(e,true)
		await process_frame

func wait_phase(value: String) -> void:
	for i in 1200:
		if main.sleep_curtain.phase==value: return
		await process_frame
	check(false,"transition reaches "+value)

func iris_snapshot(name: String) -> Image:
	if DisplayServer.get_name()=="headless": return null
	await RenderingServer.frame_post_draw
	var image: Image=root.get_texture().get_image()
	image.save_png("res://outputs/"+name+".png")
	return image

func check_aperture(image: Image, label: String) -> void:
	if image==null: return
	var focus: Vector2=main.sleep_curtain.iris.get_shader_parameter("focus_uv")
	var centre := Vector2i((focus*Vector2(image.get_size())).clamp(Vector2.ZERO,Vector2(image.get_size()-Vector2i.ONE)))
	var corner := Vector2i(0 if focus.x>0.5 else image.get_width()-1,0 if focus.y>0.5 else image.get_height()-1)
	check(image.get_pixelv(corner).get_luminance()<0.002,label+" outer edge is black")
	check(image.get_pixelv(centre).get_luminance()>0.01,label+" centre remains visible (iris, not whole-screen fade)")

func run() -> void:
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on=false
	main.set_process(false)
	main.interactor.set_process(false)
	root.get_node("Economy").set_process(false)
	var clock=main.world_clock
	var sleep=main.sleep_cycle
	main.sleep_curtain.phase_changed.connect(func(value: String): iris_phases.append(value))
	# SEA-SLEEP-R06：黑幕上那两句话要停得够久（2026-11-01 反馈原来 0.3 / 0.65 秒）。
	# 只断言常量不够 —— 真正要守的是「玩家来得及读完」，所以下面还实测停留时长。
	check(main.sleep_curtain.COVER_HOLD>=2.0,"night caption hold is at least 2 s")
	check(main.sleep_curtain.MORNING_HOLD>=2.0,"morning caption hold is at least 2 s")
	check(main.sleep_curtain.COVER_FADE>=0.4 and main.sleep_curtain.MORNING_FADE>=0.4,"caption fades are gentle, not abrupt")
	var economy=root.get_node("Economy")
	var saves=preload("res://src/save/save_game.gd")
	# 2026-11-05：睡觉从「太阳房入口的月亮点」搬到房间里的床上（SEA-ROOM）。
	# 所以这里的入口流程拆成两步：门口点「进入房间」→ 屋里的床上点「睡到早上 06:00」。
	# 过场本身（圆幕、时机、黑幕文字）一个字没改，断言仍然守着同一件事。
	var doorstep=main._sunroom_facility("RoomDoor")
	var outside: Vector3=main.room_controller.exit_position
	main.restore_world_state({"zone":"zone1","landing":"main","mode":0,"player":[outside.x,outside.y,outside.z]})
	main.interactor.set_interaction_context("shore")
	main.interactor.active=true
	await physics_frame
	await process_frame
	check(main.actor_controller.mode()==0 and main.validate_world_state(main.capture_world_state()).is_empty(),"sunroom doorstep is valid walkable ground")
	main.cam.set_process(false)
	main.cam.global_position=outside+Vector3(6,9,11)
	main.cam.look_at(doorstep.focus_position())
	main.cam.fov=40
	await process_frame
	var door_point: Vector2=main.cam.unproject_position(doorstep.focus_position()+Vector3.UP*0.75)
	check(main.hover._pick(door_point).get("node")==doorstep,"doorstep world pick resolves the nearby entrance")
	main.room_controller.enter(true)
	await process_frame
	await process_frame
	check(main.room_service.inside,"room is entered before sleeping")
	var bed: Node3D=main.room.get_node("Furnishings/Bed")
	# 主循环在这个专项中停用。按正式床边落点与手动近距规则摆好角色、同步上下文。
	main.interactor.set_interaction_context("room")
	main.interactor.active=true
	var at: Vector3=main.room.wake_position()
	main.actor_controller.restore_pose({"mode":0,"player":[at.x,at.y,at.z]})
	await physics_frame
	await process_frame
	main.interactor.refresh_now()
	check(bed in main.interactor.candidates(),"valid bedside pose reaches the bed without walking through the mattress")
	main.cam.target=bed.global_position+Vector3.UP*0.35
	main.cam.distance=5.2
	main.cam.orbit_dir=Vector3(0.35,0.62,0.70).normalized()
	main.cam.refresh()
	main.cam.apply_pose()
	await process_frame
	var point: Vector2=main.cam.unproject_position(bed.focus_position()+Vector3.UP*0.75)
	var picked: Dictionary=main.hover._pick(point)
	var picked_node=picked.get("node")
	check(picked_node==bed,
		"bed world click resolves sleep (picked %s, reach %s)"
		% [str(picked_node.get_path()) if picked_node is Node else str(picked_node),
		   str(main.hover.reach_reason(bed))])
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://outputs/sleep-doorstep.png")
	economy.give({"fish":1})
	economy.daily.deposit("fish",1)
	var coins: int=economy.coins
	var day: int=clock.day
	await click(point)
	check(main.hud.world_actions.active and not sleep.busy,"bed click offers a sleep bubble before executing")
	await create_timer(0.32).timeout
	# 按钮数组为空时原来直接取 [0]，脚本崩在越界上、进程挂到超时才算失败，
	# 既看不出原因又浪费 10 分钟。这里显式判空并立即结束。
	if main.hud.world_actions.buttons.size()==0:
		check(false,"bed click produced a sleep button")
		print("[sleep-cycle] %d checks, %d failures" % [checks,failures])
		quit(1)
		return
	var sleep_button: Button=main.hud.world_actions.buttons[0]
	await click(sleep_button.get_global_transform_with_canvas()*(sleep_button.size*0.5))
	await create_timer(0.20).timeout
	for i in 600:
		main.actor_controller.tick(1.0/60.0)
		main.interactor.active=not main.actor_controller.walking()
		main.interactor.update(1.0/60.0,main.interactor.auto_hold)
		if sleep.busy: break
	check(sleep.busy,"bedside world click and confirmation begin sleep")
	if not sleep.busy:
		print("[sleep-cycle] %d checks, %d failures" % [checks,failures])
		quit(1)
		return
	check(main.input_blocked(),"sleep locks gameplay input")
	check(main.actor_controller.state_id()=="sleeping","independent sleeping state owns actor")
	check(not main.hud.visible,"gameplay HUD stays hidden throughout iris transition")
	var escape := InputEventKey.new()
	escape.keycode=KEY_ESCAPE
	escape.pressed=true
	root.push_input(escape,true)
	check(not paused and not main.hud.menu.active,"Escape cannot interrupt fade or pause wake")
	check(not saves.write("user://during-sleep.json",main).ok,"save rejected during transition")
	sleep.request()
	while main.sleep_curtain.phase=="closing" and main.sleep_curtain.openness>0.55:
		await process_frame
	check(clock.day==day,"time does not jump while iris closes")
	check(main.sleep_curtain.caption.modulate.a==0.0,"night caption waits until fully black")
	check_aperture(await iris_snapshot("sleep-iris-closing"),"closing")
	await wait_phase("closed")
	check(main.sleep_curtain.openness==0.0 and clock.day==day,"iris fully closes before advancing day")
	var closed: Image=await iris_snapshot("sleep-iris-closed")
	if closed!=null:
		check(closed.get_pixel(1,1).get_luminance()<0.002 and closed.get_pixel(closed.get_width()-2,closed.get_height()-2).get_luminance()<0.002,"full black covers opposite corners")
	# 黑幕文字必须「停得住」：全黑之后 1.6 秒还完整可见，不能一闪而过。
	await create_timer(1.6).timeout
	check(main.sleep_curtain.caption.modulate.a>=0.99 and main.sleep_curtain.phase=="closed","night caption stays fully readable 1.6 s after the screen goes black")
	check(main.sleep_curtain.caption.text!="","night caption has text to read")
	await wait_phase("morning")
	check(clock.day==day+1 and main.sleep_curtain.openness==0.0,"06:00 and home change behind closed iris")
	await create_timer(1.6).timeout
	check(main.sleep_curtain.caption.modulate.a>=0.99 and main.sleep_curtain.phase=="morning","morning caption stays fully readable 1.6 s, then the iris opens")
	await create_timer(0.25).timeout
	await iris_snapshot("sleep-iris-morning")
	await wait_phase("opening")
	while main.sleep_curtain.openness<0.45: await process_frame
	check(main.input_blocked() and clock.paused,"opening still locks input and time")
	check(main.sleep_curtain.caption.modulate.a==0.0,"morning caption clears before opening")
	check_aperture(await iris_snapshot("sleep-iris-opening"),"opening")
	await sleep.woke
	check(iris_phases.slice(0,5)==["closing","closed","morning","opening","idle"],"transition phases occur once in correct order")
	check(not main.sleep_curtain.visible and main.sleep_curtain.openness==1.0,"fully open removes curtain")
	check(main.hud.visible,"gameplay HUD restores only after iris fully opens")
	check(clock.day==day+1 and clock.query().hour==6.0,"one sleep, one next-day 06:00 wake")
	check(main._calendar_label.text.contains("06:00"),"calendar shows wake time before fade reveals scene")
	check(economy.coins==coins and economy.daily.query().items.get("fish")==1,"06:00 cargo stays queued")
	check(main.actor_controller.state_id()=="ashore_idle" and main.validate_world_state(main.capture_world_state()).is_empty(),"wake with a valid pose on walkable ground")
	check(main.room_service.inside,"sleeping on the bed wakes you still inside the room")
	var morning: String = main.hud.toast_snapshot().text
	check(morning.contains("07:00") and not morning.contains("长了一天") and not morning.contains("成熟"),"empty plots do not produce a false growth notice")
	check(saves.write("user://wake.json",main).ok,"06:00 wake save valid")
	var saved: Dictionary=saves.read("user://wake.json").snapshot
	check(saves.restore(main,saved).ok and economy.coins==coins,"wake save reload cannot settle early")
	sleep.advance(clock.day_length/24.0)
	check(clock.query().hour==7.0 and economy.coins>coins,"07:00 pickup after waking")
	var paid: int=economy.coins
	sleep.advance(0.0)
	check(economy.coins==paid,"repeated frame cannot pay twice")
	# Sailing + an open inventory must be cancelled by automatic bedtime.
	# 先离开房间：自动入睡是「在海上/甲板上到点」，不是在屋里。
	main.room_controller.exit(true)
	await process_frame
	main.restore_world_state({"zone":"zone1","landing":"main","mode":1})
	main.actor_controller.request_mode(2)
	main.boat.set_drive(Vector2.RIGHT,true)
	check(main.boat.starts_sailing() and main.actor_controller.mode()==2,"manual rowing is active before bedtime")
	main.hud.open_tab("shipping")
	check(main.hud.is_panel_open(),"shipping panel is open at bedtime")
	clock.from_dict({"day":clock.day,"seconds":22.99*3600.0,"day_length":1200.0})
	day=clock.day
	sleep.advance(10000.0)
	check(sleep.busy and clock.query().hour<=23.00001,"large delta capped at 23:00, auto sleep starts")
	check(not main.hud.is_panel_open() and not main.boat.starts_sailing(),"auto sleep closes panel and cancels sailing")
	check(main.boat.drive_dir.is_zero_approx() and main.actor_controller.state_id()=="sleeping","automatic sleep clears manual rowing input")
	await sleep.woke
	check(clock.day==day+1 and clock.query().hour==6.0,"automatic sleep wakes only once at 06:00")
	check(main.capture_world_state().zone=="zone1" and main.actor_controller.mode()==0,"automatic sleep returns home")
	clock.from_dict({"day":10,"seconds":3600.0,"day_length":1200.0})
	main._save_path="user://sleep-autosave.json"
	main._autosave_on=true
	sleep.advance(0.0)
	await sleep.woke
	check(clock.day==10 and clock.query().hour==6.0,"after-midnight old save wakes same calendar morning")
	var auto: Dictionary=saves.read("user://sleep-autosave.json")
	check(auto.get("ok",false) and auto.snapshot.time.seconds==21600.0,"wake automatically saves settled 06:00 state")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://outputs/sleep-wake.png")
	print("[sleep-cycle] %d checks, %d failures" % [checks,failures])
	main.queue_free()
	await process_frame
	quit(1 if failures else 0)
