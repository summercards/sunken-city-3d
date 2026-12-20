extends SceneTree
## Real renderer + real GUI event dispatch, three viewport sizes, original meshes.
var main: Node
var checks:=0
var failures:=0
func _init() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok: failures+=1
	print("[avatar-render] ","PASS " if ok else "FAIL ",label)
func settle(frames:=8) -> void:
	for i in frames: await process_frame
func click(button: Control) -> void:
	await settle(3)
	var point:=button.get_global_transform_with_canvas()*(button.size*0.5)
	await click_at(point)
func click_at(point: Vector2) -> void:
	var motion:=InputEventMouseMotion.new(); motion.position=point; root.push_input(motion,true)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new(); event.position=point; event.button_index=MOUSE_BUTTON_LEFT; event.pressed=pressed
		root.push_input(event,true); await process_frame
	await settle(3)
func shot(id: String) -> void:
	await settle(); await RenderingServer.frame_post_draw
	var path: String="res://outputs/avatar-"+id+".png"
	check(root.get_texture().get_image().save_png(path)==OK,"capture "+id)
func wait_phase(value: String) -> void:
	var deadline:=Time.get_ticks_msec()+8000
	while main.avatar_session.phase!=value and Time.get_ticks_msec()<deadline: await process_frame
	check(main.avatar_session.phase==value,"session "+value)
## Sample the visible back between the shoulders and the hair. The glass pane
## in front of a misplaced camera used to leave a bright, flat silhouette here.
func back_contrast(image: Image, trace := false) -> float:
	# Camera3D projects into logical viewport units; the readback uses texture pixels.
	var rect := root.get_visible_rect()
	var pixels := Vector2(image.get_size()) / rect.size
	var shoulder_view: Vector2 = main.cam.unproject_position(main.player.global_position + Vector3.UP * main.room_controller.BodyScale.CAMERA_FOCUS)
	var head_view: Vector2 = main.cam.unproject_position(main.player.head_pivot.global_position)
	var focus := (shoulder_view - rect.position) * pixels
	var head := (head_view - rect.position) * pixels
	if trace:
		print("[avatar-render] window=", root.size, " viewport=", rect, " image=", image.get_size(), " shoulder=", shoulder_view, " -> ", focus, " head=", head_view, " -> ", head)
	var across := (head - focus).orthogonal() * 0.08
	var low := 1.0
	var high := 0.0
	for row in 21:
		for column in range(-2, 3):
			var at := Vector2i(focus.lerp(head, row / 20.0) + across * column)
			if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(at): return 0.0
			var light := image.get_pixelv(at).get_luminance()
			low = minf(low, light)
			high = maxf(high, light)
	return high - low

## Runner fixes 60 Hz. Keep every second frame, plus full-size inspection stills.
func save_frame(image: Image, folder: String, index: int) -> bool:
	image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	return image.save_jpg(folder+"/%04d.jpg"%index,0.96)==OK

func changed_pixels(a: Image, b: Image, area: Rect2i) -> int:
	var count := 0
	for y in range(area.position.y,area.end.y,2):
		for x in range(area.position.x,area.end.x,2):
			if absf(a.get_pixel(x,y).get_luminance()-b.get_pixel(x,y).get_luminance())>0.055: count+=1
	return count

func check_paper_motion(id: String, a: Image, b: Image) -> void:
	# Fixed 1600 × 900 capture, after the 3.8 s push-in stops. Layered paper-cut art.
	if a.get_size()!=Vector2i(1600,900) or b.get_size()!=a.get_size():
		check(false, "unexpected paper frame size: %s / %s" % [a.get_size(),b.get_size()])
		return
	var areas := {"rain":Rect2i(455,18,360,372), "sleeper head":Rect2i(620,330,260,220), "lamp glow":Rect2i(1110,150,260,220), "seal":Rect2i(1040,610,240,150), "far window lights":Rect2i(360,140,120,120)} if id=="office" else {
		"drifting clouds":Rect2i(250,15,330,120), "windmill blades":Rect2i(360,175,220,190), "cat":Rect2i(965,540,200,125), "sliding foreground":Rect2i(150,600,360,200), "farm envelope":Rect2i(430,610,430,267)}
	for label in areas:
		var count := changed_pixels(a,b,areas[label])
		check(count>30,"local motion after push-in: %s (%d samples)" % [label,count])
	if id!="office":
		# Farm page (id "letter"): sun and rays are baked into the static sky base; only clouds drift.
		check(changed_pixels(a,b,Rect2i(800,60,380,200))==0,"sun and rays stay fixed while clouds move")
	# The full composite pans slowly, so even furniture-free areas drift a little.
	var anchor := Rect2i(0,625,180,120) if id=="office" else Rect2i(150,600,360,200)
	check(changed_pixels(a,b,anchor)>0,"slow pan reaches the whole composite: "+id)

func film_paper(story) -> int:
	var folder := "res://outputs/paper"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var written := 0
	var ok := true
	var pressed: InputEventMouseButton
	var first: Image
	var compared := []
	var last := ""
	var done_at := -1.0
	var typed := false
	for frame in 1400:
		await RenderingServer.frame_post_draw
		var id: String = story.beat
		if id=="rise":
			check(last=="wake" and compared==["office","letter"] and ok and written>380,"paper to physical walk, 30 fps frames: "+str(written))
			return frame
		if id not in ["office","letter","wake"]: break
		if last!=id:
			print("[avatar-render] paper frame ",frame," ",id," start=",story.elapsed)
			last=id; done_at=-1.0; typed=false; first=null
		if frame%2==0:
			var image := root.get_texture().get_image()
			if not typed and story.elapsed>=0.38:
				typed=true
				check(not story._art.text_complete() and not story._art.visible_line(0).is_empty() and story._art.visible_line(1).is_empty() and image.save_png("res://outputs/avatar-typing-"+id+".png")==OK,"first words only: "+id)
			if id!="wake" and id not in compared and story.elapsed>=3.95 and first==null:
				first=image.duplicate() as Image
			elif first!=null and story.elapsed>=4.85:
				check_paper_motion(id,first,image)
				compared.append(id)
				first=null
			if story._art.text_complete() and done_at<0.0:
				done_at=story.elapsed
				print("[avatar-render] full text ",id," at ",done_at)
				check(typed and image.save_png("res://outputs/avatar-read-"+id+".png")==OK,"all lines: "+id)
			ok=save_frame(image,folder,written) and ok
			written+=1
		if pressed:
			pressed.pressed=false; root.push_input(pressed,true); pressed=null
		elif done_at>0.0 and story.elapsed>=done_at+1.05 and (id=="wake" or story.elapsed>=5.05):
			var at: Vector2=story._art.letter_point() if id=="office" else story.next_button.get_global_rect().get_center()
			var mouse:=InputEventMouseMotion.new(); mouse.position=at; root.push_input(mouse,true)
			pressed=InputEventMouseButton.new(); pressed.position=at; pressed.button_index=MOUSE_BUTTON_LEFT; pressed.pressed=true
			root.push_input(pressed,true)
	check(false, "did not reach the walk from the paper pages")
	return -1

func film(story, offset: int) -> void:
	var folder := "res://outputs/porch"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var marks := {"rise":[0.1,0.9,1.5], "walk":[0.9,2.5,4.35], "door":[0.46,0.78,1.10], "closing":[0.51], "opening":[0.46], "behind":[0.1,2.5], "house":[1.6,3.2,5.6], "sea":[1.6], "birds":[1.6], "reaction":[0.55]}
	var seen := []
	var half := []
	var black := false
	var silent := true
	var ok := true
	var written := 0
	var contrast := 1.0
	var iris = main.sleep_curtain
	for frame in 1900:
		# film_paper returns during the first walk frame's post_draw.
		if frame>0: await RenderingServer.frame_post_draw
		var record := (offset+frame)%2==0
		var id: String = story.beat
		if id=="lines": break
		if not marks.has(id): break
		if not seen.has(id):
			seen.append(id)
			print("[avatar-render] frame ", frame, " ", id, " feet=",main.player.global_position," eye=",main.cam.global_position)
		silent = silent and not main.hud.narrative_active()
		var keyframe: bool = not marks[id].is_empty() and story.elapsed>=marks[id].front()
		var fully_covered: bool = iris.visible and iris.openness==0.0 and not black
		var sample_iris: bool = iris.visible and iris.openness>0.28 and iris.openness<0.42 and not half.has(id)
		if not (keyframe or fully_covered or sample_iris or record): continue
		var image := root.get_texture().get_image()
		if keyframe:
			var time: float = marks[id].pop_front()
			check(image.save_png("res://outputs/avatar-dream-%s-%03d.png" % [id,roundi(time*100)])==OK,"capture " + id)
		if fully_covered:
			black = true
			var reduced := image.duplicate() as Image
			reduced.resize(1,1,Image.INTERPOLATE_LANCZOS)
			check(reduced.get_pixel(0,0).v<0.005 and image.get_pixel(image.get_width()/2,image.get_height()/2).v<0.005 and image.save_png("res://outputs/avatar-dream-black.png")==OK, "full black, no overlay")
		if sample_iris:
			var uv: Vector2 = iris.iris.get_shader_parameter("focus_uv")
			var focus := Vector2i(uv*Vector2(image.get_size()))
			check(image.get_pixelv(focus).v>0.075 and image.get_pixel(0,0).v<0.005 and image.get_pixel(image.get_width()-1,image.get_height()-1).v<0.005, "visible center with black corners: "+id)
			half.append(id)
		if (id=="opening" and iris.openness>=0.28) or id=="behind":
			contrast = minf(contrast, back_contrast(image, keyframe))
		if record:
			ok = save_frame(image,folder,written) and ok
			written+=1
	check(contrast>0.10 and contrast<1.0, "visible traveler throughout the reveal, minimum contrast: " + str(contrast))
	check(black and half==["closing","opening"], "both halves and covered seam rendered")
	check(silent and seen==marks.keys() and story.beat=="lines", "silent continuous tour before dialogue")
	check(ok and written>600,"30 fps porch frames: "+str(written))

## Replay separately: no window changes or instant reveals in the movie.
func check_reading(story) -> void:
	await settle(22)
	await click_at(story._art.size*Vector2(0.78,0.33))
	check(story.beat=="office" and not story._art.text_complete(),"clicking the lamp leaves the text running")
	for panel in ["office", "letter", "wake"]:
		if story.beat!=panel:
			check(false,"expected reading page: "+panel)
			return
		check(not story._art.text_complete() and story.next_button.text.begins_with("显示全文"),"offer instant reading: "+panel)
		if panel=="office": await click_at(story._art.letter_point())
		else: await click(story.next_button)
		check(story.beat==panel and story._art.text_complete() and story.next_button.text.begins_with(story.READ_PAGES[panel]),"first click only finishes: "+panel)
		if panel=="letter": check(story._art.visible_line(1)=="亲爱的海风小满：","personal greeting on paper")
		for resolution in [Vector2i(960,540), Vector2i(1280,720), Vector2i(1600,900)]:
			root.size = resolution
			await settle()
			var extent := root.get_visible_rect()
			check(root.size == resolution and extent.encloses(story.next_button.get_global_rect()), "full paper page and button: %s %s" % [panel, root.size])
			if panel=="office":
				var point: Vector2 = story._art.letter_point()
				check(story._art.hits_letter(point) and not story.next_button.get_global_rect().has_point(point) and not story._art.hits_letter(Vector2(900, 760)) and not story._art.hits_letter(Vector2(190, 130)), "seal, not lamp: "+str(root.size))
			await shot("dream-%s-%d" % [panel,resolution.x])
		if panel=="office":
			await click_at(story._art.letter_point())
			check(story.beat=="letter","click the painted seal to open the inheritance letter")
		else: await click(story.next_button)
	check(story.beat=="rise", "second bedside click starts getting up")

func run() -> void:
	main=load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	main._autosave_on=false
	main._begin_title()
	await settle(100)
	await shot("01-title")
	await click(main.start_screen.start_button)
	await wait_phase("editing")
	var editor=main.avatar_session.editor
	if editor==null: quit(1); return
	# Real key events must reach the text field after the title's input handoff.
	await click(editor.name_input)
	var enter:=InputEventKey.new(); enter.keycode=KEY_ENTER; enter.pressed=true
	root.push_input(enter,true); await process_frame
	enter.pressed=false; root.push_input(enter,true); await process_frame
	check(editor.step==0,"real Enter cannot bypass blank name")
	for letter in "Sea":
		var key:=InputEventKey.new(); key.unicode=letter.unicode_at(0); key.pressed=true
		root.push_input(key,true); await process_frame
		key.pressed=false; root.push_input(key,true); await process_frame
	check(editor.name_input.text=="Sea","real keyboard reaches name input after title: "+editor.name_input.text)
	editor.name_input.text="海风小满"; editor.name_input.text_changed.emit("海风小满")
	await shot("02-name")
	await click(editor.next_button)
	check(editor.step==1,"actual mouse advances name to appearance")
	for resolution in [Vector2i(1280,800),Vector2i(1600,1000),Vector2i(1920,1080)]:
		root.size=resolution; await settle()
		var extent:=root.get_visible_rect()
		check(extent.encloses(editor.paper.get_global_rect()),"paper fits "+str(resolution))
		check(extent.encloses(editor.next_button.get_global_rect()) and extent.encloses(editor.back_button.get_global_rect()),"footer fits "+str(resolution))
		await click(editor.buttons["group/hair"])
		check(editor.group_id=="hair","actual mouse opens hair tab "+str(resolution))
		await click(editor.buttons["hair_style/twin_buns"])
		check(main.player.get_meta("avatar_appearance").hair_style=="twin_buns","actual hair choice updates actor "+str(resolution))
		await shot("03-hair-"+str(resolution.x))
	root.size=Vector2i(1600,1000); await settle()
	await click(editor.buttons["group/eyes"])
	await click(editor.buttons["eyes/smile"]); await shot("04-eyes")
	await click(editor.buttons["group/extras"])
	await click(editor.buttons["hat/bucket"]); await shot("05-hat")
	var scroll: ScrollContainer=editor.options_scroll
	var scroll_point:=scroll.get_global_transform_with_canvas()*(scroll.size*0.5)
	for i in 12:
		var wheel:=InputEventMouseButton.new(); wheel.position=scroll_point; wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN; wheel.pressed=true
		root.push_input(wheel,true); await process_frame
		wheel.pressed=false; root.push_input(wheel,true); await process_frame
	await click(editor.buttons["glasses/round"])
	check(editor.draft.appearance.glasses=="round","real wheel scroll reaches lower accessory options")
	await shot("05-glasses")
	await click(editor.buttons.rotate_right)
	check(absf(main.player.body_pivot.rotation.y)>0.1,"actual rotate control turns visual root")
	await shot("06-turn")
	await click(editor.buttons.front)
	await click(editor.next_button)
	check(editor.step==2,"actual mouse opens confirmation")
	await shot("07-card")
	root.size=Vector2i(1600,900); await settle()
	await click(editor.next_button); await wait_phase("idle")
	check(main._title_active and main.avatar_profile.query().completed,"actual save opens the story")
	var story = main.arrival_flow.story
	if story==null: quit(1); return
	var offset := await film_paper(story)
	if offset<0: quit(1); return
	await film(story,offset)
	if story.beat!="lines": quit(1); return
	await settle(23); await shot("dream-cheer")
	var dialogue=main.hud.dialogue
	check(dialogue!=null and main.hud.narrative_active(),"arrival narrative owns input")
	await settle(48)
	await shot("08-gameplay")
	var pos: Vector3=main.player.global_position
	var point:=Vector2(120,160)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new(); event.position=point; event.button_index=MOUSE_BUTTON_LEFT; event.pressed=pressed
		root.push_input(event,true); await process_frame
	check(main.player.global_position==pos and not main._walking,"narrative backdrop absorbs world clicks")
	for resolution in [Vector2i(1280,800),Vector2i(1600,1000),Vector2i(1920,1080)]:
		root.size=resolution; await settle(6)
		check(root.get_visible_rect().encloses(dialogue.panel.get_global_rect()),"narrative card fits "+str(resolution))
		check(not main.hud._zoom.visible,"no view percentage overlaps narrative "+str(resolution))
		await shot("09-dialogue-"+str(resolution.x))
	while dialogue.panel.visible:
		dialogue._advance()
	check(not main.input_blocked() and main.hud.visible and main.first_days.active(),"finishing narrative releases gameplay input")
	await settle(32); await shot("10-first-morning")
	main.hud.menu.show_menu("pause")
	await shot("11-pause")
	check(main.hud.menu.buttons.has("appearance"),"pause menu has maintainable appearance entry")
	var appearance: Button = main.hud.menu.buttons.appearance
	await click(appearance)
	check(not main.hud.menu.active and main.avatar_session.active(), "real menu click enters appearance")
	await wait_phase("editing")
	editor=main.avatar_session.editor
	if editor == null:
		print("[avatar-render] menu=",main.hud.menu.active," phase=",main.avatar_session.phase," button=",appearance.get_global_rect()," hovered=",root.gui_get_hovered_control())
		quit(1); return
	check(not editor.first_creation,"pause menu reopens editable profile")
	await click(editor.back_button); await wait_phase("idle")
	check(not main._title_active,"actual cancel releases game input")
	# Autosave is off in this isolated test, so the original story checkpoint remains.
	root.size = Vector2i(1600,900)
	await settle()
	check(main.load_game().ok and main.arrival_flow.phase=="story", "replay for mouse and size tests")
	story = main.arrival_flow.story
	if story == null: quit(1); return
	await check_reading(story)
	story.skip()
	await settle()
	var cozy = preload("res://src/ui/cozy_ui.gd")
	cozy.motion_enabled = false
	root.size = Vector2i(1280,720)
	await settle()
	check(main.load_game().ok and main.arrival_flow.phase=="story", "replay checkpoint without camera motion")
	story = main.arrival_flow.story
	if story == null: quit(1); return
	for panel in ["office", "letter", "wake"]:
		check(story.beat==panel and story._art.text_complete() and not story._art.visible_line(1).is_empty(), "immediate full text: "+panel)
		if panel!="wake":
			await shot("still-"+panel)
			var before := root.get_texture().get_image()
			await settle(30); await RenderingServer.frame_post_draw
			var after := root.get_texture().get_image()
			check(story._art.elapsed==0.0 and before.get_size()==after.get_size() and changed_pixels(before,after,Rect2i(0,0,800,560))==0, "static original paper: "+panel)
		story.advance()
	var stills := []
	for frame in 960:
		await RenderingServer.frame_post_draw
		if story.beat=="lines": break
		if story.beat not in ["walk","door","opening","behind","house"] or story.beat in stills: continue
		if story.elapsed < (0.48 if story.beat=="opening" else 0.30): continue
		var image := root.get_texture().get_image()
		if story.beat in ["opening","behind"]:
			var contrast := back_contrast(image, true)
			check(contrast>0.10, "still back clear: %s (contrast %.4f)" % [story.beat, contrast])
		check(image.save_png("res://outputs/avatar-still-"+story.beat+".png")==OK,"fixed camera: "+story.beat)
		stills.append(story.beat)
	check(stills==["walk","door","opening","behind","house"] and story.beat=="lines", "reduced motion reaches the same dialogue")
	story.skip()
	cozy.motion_enabled = true
	main.queue_free(); await process_frame
	print("[avatar-render] %d checks, %d failures" % [checks,failures]); quit(0 if failures==0 else 1)
