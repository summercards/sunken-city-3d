extends SceneTree
const Save=preload("res://src/save/save_game.gd")
const ClosedDoor=preload("res://src/room/room_controller.gd").DoorLeaf
var main: Node
var checks:=0
var failures:=0
func _init() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok: failures+=1
	print("[onboarding] ","PASS " if ok else "FAIL ",label)
func wait_phase(value: String) -> void:
	var deadline:=Time.get_ticks_msec()+6000
	while main.avatar_session.phase!=value and Time.get_ticks_msec()<deadline: await process_frame
	check(main.avatar_session.phase==value,"reaches "+value)
func verify_departure(story) -> void:
	var front := main.room.get_node("Shell/Porch/FrontDoor") as Node3D
	var left_leaf := front.get_node("LeftSliding") as Node3D
	var right_leaf := front.get_node("RightSliding") as Node3D
	var closed := [left_leaf.position, right_leaf.position]
	var check_slide := func() -> bool: return left_leaf.position.x < closed[0].x - 0.05 and right_leaf.position.x > closed[1].x + 0.05
	var curtain = main.sleep_curtain
	var phases := []
	var watch := func(id: String):
		phases.append(id)
		if id == "closed":
			check(main.room.visible and curtain.openness==0.0, "close completely on the bedroom")
		if id == "opening":
			var forward: Vector3 = main.player.global_basis.z
			check(not main.room.visible and not main.room_service.inside and curtain.openness==0.0, "switch rooms under black")
			check(main.player.global_position.is_equal_approx(main.room_controller.exit_position), "open at the real door, not Arrival")
			check((main.cam.global_position-main.player.global_position).dot(forward)<-1.5 and -main.cam.global_basis.z.dot(forward)>0.8, "first outdoor view looks over the back toward the sea")
			var center: Vector2 = main.cam.unproject_position(main.player.global_position+Vector3.UP*main.room_controller.BodyScale.CAMERA_FOCUS)
			check(center.distance_to(curtain.iris.get_shader_parameter("focus_uv")*root.get_visible_rect().size)<1.0,"opening iris re-centers on outdoor traveler")
	curtain.phase_changed.connect(watch)
	var previous: Vector3 = main.player.global_position
	var walk := 0.0
	var peak := 0.0
	var gait := false
	var pushed := false
	var silent := true
	var states := []
	var hand_gap := INF
	var deadline := Time.get_ticks_msec()+15000
	story.advance()
	check(story.beat=="rise" and not story.shout_panel.visible, "bedside wake line has no post-jump shout")
	var indoor: Transform3D = main.cam.global_transform
	var room_default: float = float(main.room.camera_pose().distance)
	var follow_started := false
	var follow_camera := [] # camera positions sampled while the traveler walks indoors
	var follow_ok := true
	var saw_shout := false
	var shout_text := ""
	while story.beat!="behind" and Time.get_ticks_msec()<deadline:
		if not states.has(story.beat): states.append(story.beat)
		if story.beat=="walk" and story.shout_panel.visible:
			saw_shout = true
			shout_text = story.shout_panel.text()
		silent = silent and not main.hud.narrative_active() and main.save_registry.is_busy()
		if main.room.visible:
			if story.beat=="wake":
				check(indoor.is_equal_approx(main.cam.global_transform), "bedside wake keeps the gameplay room camera")
			if story.beat in ["rise","walk","door"]:
				if not follow_started:
					follow_started = true
					var gap: float = main.cam.global_position.distance_to(main.player.global_position + Vector3.UP*main.room_controller.BodyScale.CAMERA_FOCUS)
					check(main.cam.follow_enabled and main.cam.follow_subject==main.player and gap < room_default*0.72, "closer indoor camera follows from getting out of bed")
				var focus: Vector3 = main.player.global_position + Vector3.UP*main.room_controller.BodyScale.CAMERA_FOCUS
				var dist: float = main.cam.global_position.distance_to(focus)
				follow_ok = follow_ok and dist < room_default*0.8 and dist > room_default*0.2 and -main.cam.global_basis.z.dot((focus-main.cam.global_position).normalized())>0.85
			var now: Vector3 = main.player.global_position
			if states.has("walk") and story.beat in ["walk","door"]:
				follow_camera.append(main.cam.global_position)
			var step := now.distance_to(previous)
			walk += step
			peak = maxf(peak, step)
			previous = now
			if main.actor_controller.walking() and main.player.ground_contact and main.player.gait_weight>0.5: gait = true
			if story.beat=="door" and main.player.action_playback().get("id")=="door_push":
				if main.player.action_progress()>=0.45 and check_slide.call(): pushed = true
				if main.player.action_progress()<=story.Push.CONTACT:
					var hand: Vector3 = main.player.right_elbow.get_node("Hand").global_position
					hand_gap = minf(hand_gap, absf(main.room.to_local(hand).z - (ClosedDoor.FRONT_Z - 0.08)) * main.room.global_basis.get_scale().z)
		if curtain.visible:
			silent = silent and not story.skip_button.visible and curtain.caption.text.is_empty()
		await physics_frame
	curtain.phase_changed.disconnect(watch)
	print("[onboarding] departure ", states, " phases=", phases, " walk=", walk, " peak=", peak, " hand_gap=", hand_gap)
	check(follow_ok, "follow camera keeps the traveler framed from getting up to push")
	var cam_travel := 0.0
	for i in range(1, follow_camera.size()):
		cam_travel += follow_camera[i].distance_to(follow_camera[i-1])
	check(cam_travel > 1.5, "follow camera moves with the traveler through the room (" + str(cam_travel) + ")")
	check(states==["rise","walk","door","closing","opening"] and silent,"walk, push, close, open without dialogue or saving")
	check(saw_shout and shout_text=="我的猫呢？" and not story.shout_panel.visible,"cat shout appears after hopping off the bed and clears before the door")
	check(peak<0.07 and gait and walk>2.0,"physical strides from the bed with no warp")
	check(pushed and hand_gap<0.25,"hand reaches the sliding glass before both leaves slide open")
	check(phases==["closing","closed","opening","idle"] and not main.room_controller.busy,"one complete normal room iris")

func verify_name_clusters() -> void:
	var paper := preload("res://src/onboarding/dream_paper.gd")
	# Office: still print with a tiny drift; only head, leaves, rain, lamp glow and lit windows move.
	var office_a: Vector2 = paper._layer_transform(true, 0, 0.0, true).origin
	var office_b: Vector2 = paper._layer_transform(true, 0, 6.0, true).origin
	check(office_a != office_b and absf(office_b.y - office_a.y) < 2.0, "office print drifts only a little")
	check(paper._layer_transform(false, 0, 3.0, false) == Transform2D.IDENTITY and paper._layer_transform(false, 4, 3.0, false) == Transform2D.IDENTITY, "reduced motion keeps the scene still")
	var head_a: Transform2D = paper._head_transform(0.0, true)
	var head_b: Transform2D = paper._head_transform(paper.SLEEPER_HEAD_PERIOD * 0.25, true)
	check(not head_a.is_equal_approx(head_b) and absf(head_a.get_rotation()) < 0.03, "only the sleeper's head nods slightly")
	var leaf_a: Transform2D = paper._leaf_transform(true, 0.0, true)
	var leaf_b: Transform2D = paper._leaf_transform(true, paper.LEAF_PERIOD * 0.25, true)
	check(not leaf_a.is_equal_approx(leaf_b) and absf(leaf_a.get_rotation()) < 0.06, "leaves sway gently")
	check(paper._lamp_level(0.0) != paper._lamp_level(0.7) and paper._lamp_level(0.7) > 0.3, "lamp glow flickers")
	check(paper.LIGHT_WINDOWS.size() >= 2, "two far building windows light up")
	# Farm: every layer drifts on its own staggered phase; clouds move faster; windmill keeps spinning.
	var f0_a: Transform2D = paper._layer_transform(false, 0, 0.0, true)
	var f0_b: Transform2D = paper._layer_transform(false, 3, 0.0, true)
	check(f0_a != f0_b, "farm layers drift on staggered phases")
	var forest := 0
	for lane in range(1, 6):
		if not paper._layer_transform(false, lane, 2.0, true).is_equal_approx(paper._layer_transform(false, lane, 5.0, true)): forest += 1
	check(forest == 5, "every farm layer except the fixed sky base moves")
	check(paper._layer_transform(false, 0, 2.0, true).is_equal_approx(paper._layer_transform(false, 0, 5.0, true)), "sun sky base stays fixed")
	var c_a := paper._clouds_transform(0.0, true).origin
	var c_b := paper._clouds_transform(2.0, true).origin
	check(c_a.x != c_b.x and absf(c_b.x - c_a.x) > absf(paper._layer_transform(false, 3, 2.0, true).origin.x - paper._layer_transform(false, 3, 0.0, true).origin.x), "farm clouds move faster than the layers")
	# Clouds oscillate smoothly (no wrap jump) and never include the sun/rays.
	var jump := 0.0
	var prev_x := paper._clouds_transform(0.0, true).origin.x
	for step in 600:
		var now_x := paper._clouds_transform(step * 0.05, true).origin.x
		jump = maxf(jump, absf(now_x - prev_x))
		prev_x = now_x
	check(jump < 12.0, "cloud drift has no wrap-around jump")
	var cloud_img := paper.FARM_CLOUDS.get_image()
	if cloud_img.is_compressed(): cloud_img.decompress()
	cloud_img.convert(Image.FORMAT_RGBA8)
	check(cloud_img.get_pixel(1273, 239).a < 0.05 and cloud_img.get_pixel(1400, 160).a < 0.05, "sun and rays are not part of the moving cloud layer")
	var rotor_a: Transform2D = paper._rotor_transform(0.0, true)
	var rotor_b: Transform2D = paper._rotor_transform(1.0, true)
	check(not rotor_a.is_equal_approx(rotor_b), "windmill blades keep rotating")
	var cat_a: Transform2D = paper._cat_transform(0.0, true)
	var cat_b: Transform2D = paper._cat_transform(paper.CAT_BREATH_PERIOD * 0.25, true)
	check(not cat_a.is_equal_approx(cat_b), "farm cat breathes slowly")
	check(not paper.envelope_on_stage(true, 0.0, true) and not paper.envelope_on_stage(false, 0.0, true), "envelopes start outside the frame")
	check(paper.envelope_on_stage(true, 2.4, true) and paper.envelope_on_stage(false, 2.4, true) and paper.envelope_landed(2.4, true), "envelopes slide in and rest on stage")
	check(paper.envelope_progress(0.0, false) == 1.0 and paper._envelope_transform(true, 0.0, false) == Transform2D.IDENTITY, "reduced motion shows the envelope already placed")
	for tex in [paper.OFFICE_BG, paper.OFFICE_BODY, paper.OFFICE_HEAD, paper.OFFICE_LEAF_LEFT, paper.OFFICE_LEAF_RIGHT, paper.OFFICE_ENVELOPE,
			paper.FARM_BG, paper.FARM_CLOUDS, paper.FARM_LAND, paper.FARM_WINDMILL, paper.FARM_FOREGROUND, paper.FARM_CAT, paper.FARM_ENVELOPE]:
		check(tex != null and tex.get_width() > 0, "layered dream texture loads")
	var card := preload("res://src/onboarding/dream_art.gd").new()
	card.traveler = "é海"
	card.start_page("letter")
	var previous := ""
	var intact := false
	for tick in 201:
		card.sample(tick * 0.01)
		var greeting := card.visible_line(1)
		if greeting == "亲爱的é":
			intact = previous == "亲爱的"
			break
		previous = greeting
	check(intact, "combining accent appears together with the traveler's initial")
	card.free()

func run() -> void:
	verify_name_clusters()
	main=load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	main._autosave_on=false
	main._begin_title()
	var clock: Dictionary=main.world_clock.to_dict()
	var inventory: Dictionary=root.get_node("Economy").inventory.to_dict()
	main._enter_game()
	check(main.sleep_curtain.visible and main.sleep_curtain.phase=="closing","new game enters through the shared black iris")
	var session_id: int=main.avatar_session.get_instance_id()
	main._enter_game()
	check(main.avatar_session.get_instance_id()==session_id and main.arrival_flow.phase in ["idle","arriving"],"repeat start cannot create another session")
	await wait_phase("editing")
	check(main.actor_controller.mode()==0 and main.player.get_parent()==main,"player stands on actual dock rather than boat")
	var arrival: Marker3D = main._current_landing().get_node("Arrival")
	check(main.player.global_basis.z.dot(arrival.global_basis.z.normalized())>0.95,"player follows the scene's Arrival facing")
	check(main.validate_world_state(main.capture_world_state())=="","arrival position is valid walkable ground")
	check(main.cam.global_position.z>main.player.global_position.z,"portrait camera frames solar cabin behind traveler")
	check(main.world_clock.to_dict()==clock and root.get_node("Economy").inventory.to_dict()==inventory,"arrival freezes calendar and economy")
	check(main._title_active and not main.hud.visible and not main.interactor.active,"HUD and world input stay blocked")
	var pos: Vector3=main.player.global_position
	main._on_click_command("bag"); main._on_click_command("craft")
	check(main.player.global_position==pos and not main.building_controller.active,"world commands blocked during creation")
	var editor=main.avatar_session.editor
	editor.back(); check(main.avatar_session.phase=="editing" and editor.step==0,"first creation cannot be silently cancelled")
	editor.advance(); check(editor.step==0,"Enter on untouched blank field cannot accept hidden default name")
	editor.name_input.text=""; editor.name_input.text_changed.emit("")
	check(editor.next_button.disabled,"blank name blocks progression")
	editor.name_input.text="小海"; editor.name_input.text_changed.emit("小海"); editor.advance()
	check(editor.step==1,"valid name advances to appearance")
	editor.buttons["group/hair"].pressed.emit()
	editor.buttons["hair_style/side_part"].pressed.emit()
	check(main.player.get_meta("avatar_appearance").hair_style=="side_part" and main.avatar_profile.query().appearance.hair_style=="bob","selection previews without committing")
	editor.advance(); check(editor.step==2,"appearance reaches traveler card")
	editor.back(); check(editor.step==1 and editor.draft.name=="小海","back preserves draft")
	var commit_phases: Array = []
	var watch_commit := func(value: String): commit_phases.append(value)
	main.sleep_curtain.phase_changed.connect(watch_commit)
	editor.advance(); editor.advance(); await wait_phase("idle")
	main.sleep_curtain.phase_changed.disconnect(watch_commit)
	check(commit_phases==["closing","closed","opening","idle"], "finishing creation swaps to homecoming through the shared black iris")
	var story = main.arrival_flow.story
	check(main._title_active and main.first_days.story_pending() and story.beat=="office","first commit opens the dream without starting the calendar")
	check(Save.read(Save.SLOT_PATH).snapshot.first_days.stage=="story","interrupted opening has a durable checkpoint")
	main._enter_game()
	check(main.arrival_flow.story==story,"a repeated start cannot duplicate a saved story")
	var paper = story._art
	story._process(0.42)
	check("23:59  /  又一个星期一".begins_with(paper.visible_line(0)) and not paper.visible_line(0).is_empty() and paper.visible_line(1).is_empty(), "clock types before the overtime thought")
	story._process(0.9)
	check(paper.visible_line(0)=="23:59  /  又一个星期一" and not paper.visible_line(1).is_empty() and not paper.text_complete(), "office text appears in reading order")
	var seconds: float = paper.elapsed
	var seal_at: Vector2 = paper.letter_point()
	check(paper.hits_letter(seal_at) and not paper.hits_letter(Vector2(900, 760)) and not paper.hits_letter(Vector2(190, 130)), "lifted envelope hit area follows cut paper rather than the desk")
	story.advance()
	check(story.beat=="office" and paper.text_complete() and paper.visible_line(1)=="把这张加班申请表填完，就能下班了。" and paper.elapsed==seconds, "first advance completes paper without jumping animation")
	story.advance()
	check(story.beat=="letter" and paper.traveler=="小海" and paper.visible_line(0).is_empty() and not paper.text_complete(),"personalized inheritance letter resets type")
	story._process(0.17)
	check(paper.visible_line(0)=="农" and paper.visible_line(1).is_empty(), "first character only")
	story._process(0.065)
	check(paper.visible_line(0)=="农场", "second character follows the first")
	story._process(1.1)
	check(paper.visible_line(1)=="亲爱的小海：" and paper.visible_line(2).is_empty(), "personalized greeting before the body")
	story._process(2.6)
	check(not paper.text_complete() and paper.visible_line(5).is_empty(), "no early punchline at end of push-in")
	story._process(6.0)
	check(paper.text_complete() and paper.visible_line(3).ends_with("另附睡猫一只。") and paper.visible_line(4).ends_with("挤牛奶。") and paper.visible_line(5)=="辞职！我现在就……", "entire letter finishes naturally after the camera settles")
	check(not paper.has_method("pulse_age"), "letter lines do not force extra layer pulses")
	main._process(60.0)
	check(main.world_clock.to_dict()==clock and not root.get_node("Economy").ticking,"one minute reading costs no world time")
	story.advance()
	check(story.beat=="wake" and main.room_controller.is_inside() and main.room.visible and main.bird_root.suppressed,"wake in the real bedroom without outdoor birds")
	check(main.player.global_position.is_equal_approx(main.room.wake_position()) and main.player.is_visible_in_tree(), "customized traveler at actual bedside")
	check(main.save_registry.is_busy() and not main.save_game("",true).ok and Save.read(Save.SLOT_PATH).snapshot.first_days.stage=="story", "transient indoor pose cannot replace the dock checkpoint")
	story._process(0.65)
	check(paper.visible_line(0).begins_with("昨夜") and paper.visible_line(1).is_empty(), "ticket types before the bedside line")
	story.advance()
	check(story.beat=="wake" and paper.visible_line(1)=="我有农场啦！" and story.next_button.text.begins_with("去门口看看"), "complete the bedside text before leaving")
	var pillow: Vector3 = main.room.bed.to_local(main.player.head_pivot.global_position)
	check(absf(pillow.z + 0.72)<0.12 and pillow.y>0.62 and main.player.body_pivot.global_basis.z.y>0.9, "lying face up on pillow")
	check(main.cam.orbit_only and main.cam.target.is_equal_approx(main.room.camera_pose().target), "gameplay bedroom camera")
	await verify_departure(story)
	if story.beat != "behind": quit(1); return
	for id in ["behind", "house", "sea", "birds", "reaction"]:
		var origin: Vector3 = main.cam.global_position
		story._process(1.0)
		check(story.beat==id and not main.sleep_curtain.visible and not main.hud.narrative_active(),"silent real view: " + id)
		if id=="behind":
			var drift := origin.distance_to(main.cam.global_position)
			check(drift>0.02 and drift<0.8 and main.cam.is_position_in_frustum(main.player.head_pivot.global_position), "slow move over the traveler's shoulder")
		if id=="birds": check(is_instance_valid(story._gull) and story._gull.is_visible_in_tree() and main.cam.is_position_in_frustum(story._gull.global_position),"camera finds a live flock member")
		story._process(story.LENGTH[id])
	check(main.player.global_position==pos and not main.bird_root.suppressed, "dock and live birds restored before dialogue")
	check(main.world_clock.to_dict()==clock and root.get_node("Economy").inventory.to_dict()==inventory, "not a sleep settlement")
	check(main._title_active and not main.hud.visible and main.cam.process_mode==Node.PROCESS_MODE_DISABLED,"only narrative owns the screen during the reaction")
	check(main.hud.dialogue!=null and main.hud.dialogue.panel.visible and main.hud.dialogue.speaker_label.text.contains("小海"),"initial indie monologue appears after first creation")
	var dialogue=main.hud.dialogue
	check(dialogue.line_label.text=="对哦！海水已经把世界都淹没好多年了呢！太好了！不用工作了！", "original punchline, verbatim")
	main._autosave_on=true
	check(main.hud.narrative_active() and main.input_blocked(),"arrival monologue blocks world and camera input")
	var bag:=InputEventKey.new(); bag.keycode=KEY_B; bag.physical_keycode=KEY_B; bag.pressed=true
	root.push_input(bag,true); await process_frame
	check(not main.hud.is_panel_open() and main.player.global_position==pos,"real bag key cannot interrupt arrival monologue")
	dialogue.line_label.visible_ratio=0.25
	dialogue._advance()
	check(dialogue._index==0 and dialogue.line_label.visible_ratio==1.0,"first advance reveals current line without skipping it")
	dialogue._advance()
	check(dialogue._index==1 and dialogue.panel.visible,"second initial monologue line advances")
	dialogue._advance(); dialogue._advance()
	check(dialogue._index==2 and dialogue.panel.visible,"third initial monologue line advances")
	dialogue._advance(); dialogue._advance()
	check(not dialogue.panel.visible and not main.hud.narrative_active(),"initial monologue closes cleanly and releases input")
	check(not main._title_active and main.hud.visible and main.cam.process_mode!=Node.PROCESS_MODE_DISABLED and main.first_days.active(),"restores gameplay once after the final line")
	check(Save.read(Save.SLOT_PATH).snapshot.first_days.stage=="life","completed opening is durable")
	check(not main.hud._zoom.visible,"view percentage never overlaps narrative footer")
	var world_yaw: float=main.player.rotation.y
	var restored: Transform3D = main.player.global_transform
	check(not main.actor_controller.story_step(Vector3.RIGHT, 1.95, 1.0/60.0), "story cannot drive a free traveler")
	main.actor_controller.story_face(Vector3.RIGHT)
	check(restored.is_equal_approx(main.player.global_transform) and not main.actor_controller.walking(), "story facing and gait are gated after handoff")
	main._begin_avatar_edit(); await wait_phase("editing")
	check(main.avatar_session._focus_mode=="body","repeat edit resets portrait focus")
	var from: float=main.player.body_pivot.rotation.y
	main.avatar_session._rotate_preview(from+0.6,0.3)
	# Headless frames need not have real-time cadence. Sample the actual tween
	# deterministically instead of assuming an 80ms timer ends between frames.
	main.avatar_session._yaw_tween.pause()
	main.avatar_session._yaw_tween.custom_step(0.08)
	var intermediate: float=main.player.body_pivot.rotation.y
	var angular_delta:=absf(wrapf(intermediate-from,-PI,PI))
	check(angular_delta>0.001 and angular_delta<0.59,"preview turn interpolates rather than snapping")
	main.avatar_session.cancel(); await wait_phase("idle")
	check(main.player.rotation.y==world_yaw and main.player.body_pivot.rotation.y==0.0,"cancel preserves gameplay facing and clears portrait yaw")
	var disk:=Save.read(Save.SLOT_PATH)
	check(disk.ok and disk.snapshot.profile.name=="小海" and disk.snapshot.profile.appearance.hair_style=="side_part","created name and appearance saved")
	check(disk.snapshot.game.mode==0 and disk.snapshot.game.player.size()==3,"first save includes actual dock standing pose")
	check(main.player.body_pivot.rotation.y==0.0,"preview rotation leaves no residual pose")
	main._on_click_command("reset")
	check(main.sleep_curtain.phase=="closing" and not main.avatar_profile.query().completed,"confirmed reset starts new creation through the black iris")
	await wait_phase("editing")
	var archived:=DirAccess.get_files_at("user://")
	var found:=false
	for file in archived:
		if file.begins_with("save_slot_0_pre_reset-"):
			var old:=Save.read("user://"+file)
			if old.ok and old.snapshot.profile.name=="小海": found=true
	check(found,"reset archive preserves old character together with progress")
	print("[onboarding] %d checks, %d failures" % [checks,failures]); quit(0 if failures==0 else 1)
