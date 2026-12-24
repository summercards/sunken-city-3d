extends Node3D
## The four seasonal sets share one removable platform behind the roof rail.
## Guests are noninteractive portraits in motion, never extra NPC services.
const Furniture := preload("res://src/facilities/season_menu.gd")
const Paint := preload("res://src/facilities/grove_foliage.gdshader")
const Actor := preload("res://src/npc/npc_actor.gd")
const People := preload("res://src/npc/npc_catalog.gd")
const Barista := preload("res://src/npc/coffehouse_barista.gd")
const Residents := preload("res://src/npc/npc_world_presenter.gd")
const Typeface := preload("res://src/ui/ui_font.gd")
# Coordinates are local to the single roof extension. Each guest's (x, z, yaw)
# is reset when an invitation changes season, including while restoring a save.
const SEATS := {
	"spring":[Vector3(-1.77,-1,.93),Vector3(-1.02,-1.72,.53),Vector3(0,-1.94,.08),
		Vector3(1.02,-1.72,-.53),Vector3(1.77,-1,-.93),Vector3(-2.12,-.04,1.38),
		Vector3(2.12,-.04,-1.38),Vector3(-1.94,.981,.81),Vector3(1.94,.981,-.81)],
	"summer":[Vector3(-2.79,-.81,.29),Vector3(-1.81,-.93,-.08),Vector3(-.91,-.71,-.37),
		Vector3(.03,-.92,.06),Vector3(.96,-.81,.47),Vector3(1.9,-.89,-.12),
		Vector3(2.85,-.77,-.56),Vector3(-3.636,-.23,.68),Vector3(3.686,-.23,-.73)],
	"autumn":[Vector3(-2.715,-1.411,.39),Vector3(-1.637,-1.28,-.12),Vector3(-.67,-1.18,-.63),
		Vector3(.439,-.63,.411),Vector3(1.34,-.52,.03),Vector3(2.339,-.497,-.61),
		Vector3(-3.241,-.351,.67),Vector3(-.859,.803,.62),Vector3(2.955,-.051,-.557)],
	"winter":[Vector3(-1.95,-.967,.441),Vector3(-.99,-1.259,.52),Vector3(-.117,-1.541,-.12),
		Vector3(1.047,-1.291,-.6),Vector3(1.989,-.951,-.48),Vector3(-2.696,-.482,1.16),
		Vector3(2.756,-.48,-1.16),Vector3(-2.662,.53,.871),Vector3(2.647,.543,-.86)]
}
var _setup_step := 0
var _dumpling := -1
var _lantern := -1
var _art := ShaderMaterial.new()
var _mesh := MeshInstance3D.new()
var _lights: Array[OmniLight3D] = []
var _paper: Array[Label3D] = []
var _party := Node3D.new()
var _guests: Array[Actor] = []
var _helpers: Array = []
var _speaker := ""
var _trio: Array = []
var _places: Array[int] = []
var _focus: Actor
var _shift := 0
var _until_shift := 1.6
const CENTER := {"spring":[1,2,3],"summer":[2,3,4],"autumn":[2,3,4],"winter":[1,2,3]}
const MOTIONS := ["look","listen","signal","write","fold","count","offer"]
const WORK_PLACES := {"spring":[1,3],"summer":[1,5],"autumn":[1,4],"winter":[1,3]}
var _tag := Label3D.new()
var _finery: Array[MeshInstance3D] = []
var _choice := -1
var _season := ""
var _dusk := 0.0
var _time := 0.0
var _response := -1.0

func _ready() -> void:
	# Same authored roof datum as the garden. No changes to the hand-placed root.
	transform = get_parent().get_node("Models").transform * Transform3D(Basis(Vector3.UP,PI),Vector3(-1.1,10.66,-9.02))
	_art.shader = Paint
	_mesh.material_override = _art
	_mesh.name = "Table"
	add_child(_mesh)
	_party.name = "Guests"
	add_child(_party)
	_party.hide()
	_party.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 3:
		var lamp := OmniLight3D.new()
		lamp.position = [Vector3(-2.34,1.96,1.6),Vector3(2.34,1.96,1.6),Vector3(0,2.4,.57)][i]
		lamp.omni_range = 6.4 if i==2 else 4.55
		lamp.omni_attenuation = 1.27
		lamp.shadow_enabled = i==2
		lamp.shadow_blur = 1.7
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 43.0
		lamp.distance_fade_shadow = 34.0
		lamp.distance_fade_length = 15.0
		add_child(lamp)
		_lights.append(lamp)
	for side in [-1,1]:
		var wish := Label3D.new()
		wish.text = "福"
		wish.font = Typeface.embedded()
		wish.font_size = 128
		wish.pixel_size = .00376
		wish.modulate = Color("ffda75")
		wish.outline_size = 0
		wish.position = Vector3(side*3.98,2.02,-1.434)
		add_child(wish)
		_paper.append(wish)
	_tag.font = Typeface.embedded()
	_tag.font_size = 100
	_tag.pixel_size = .00152
	_tag.outline_size = 0
	_tag.modulate = Color("ffebbd")
	add_child(_tag)
	_tag.hide()
	hide()
	set_process(false)

func _invite(season: String) -> void:
	if not _guests.is_empty(): return
	var rows := People.all()
	rows.insert(2,Residents.GARDENER)
	rows.insert(3,Barista.PROFILE)
	for i in mini(SEATS[season].size(),rows.size()):
		var actor := Actor.new()
		actor.name = "Guest_%d" % i
		_party.add_child(actor)
		var seat: Vector3 = SEATS[season][i]
		actor.position = Vector3(seat.x,0,seat.y)
		actor.scale = Vector3.ONE/global_basis.get_scale().y
		actor.configure(rows[i])
		for gesture in MOTIONS:
			actor.register_action("feast_"+gesture,TableGesture.new(gesture),TableGesture.LENGTH)
		actor.set_grounded_motion(false)
		actor.set_preview_yaw(seat.z)
		actor.preview_expression("happy",6.0+i)
		_guests.append(actor)
		_festival_clothes(actor,i)

func _festival_clothes(actor: Actor, style: int) -> void:
	var scarf := MeshInstance3D.new()
	scarf.mesh = Furniture.new().scarf(style)
	actor.body_pivot.get_node("AvatarBody").add_child(scarf)
	var plum := MeshInstance3D.new()
	plum.mesh = Furniture.new().plum_clip(style)
	actor.head_pivot.add_child(plum)
	for item: MeshInstance3D in [scarf,plum]:
		item.material_override = _art
		item.visible = _season=="spring"
		_finery.append(item)

func present_count() -> int:
	var count := 0
	for actor in _guests:
		if actor.is_visible_in_tree(): count += 1
	return count

func _motion(speaker: String) -> String:
	for role in _trio:
		if role[0]==speaker: return role[1]
	return "signal"

func greet(speaker: String) -> void:
	if _speaker==speaker: return
	_speaker = speaker
	for actor in _guests:
		if actor.visible and actor.display_name==speaker:
			_focus = actor
			actor.preview_expression("happy",2.2)
			actor.play_action("feast_"+_motion(speaker))
			return

func speaker_target() -> Vector3:
	if not is_instance_valid(_focus): return camera_target()
	var pos := _focus.position
	return to_global(Vector3(pos.x*.73,1.02,pos.z*.57))

func end_conversation() -> void:
	_speaker = ""
	_focus = null
	_until_shift = 1.6
	for actor in _guests: actor.cancel_action("end_feast")

# Keep the authored seats. Bring the three neighbours working together to the
# middle, swapping the occupants rather than stacking guests on the same spot.
func _assign_places() -> void:
	_places.clear()
	for i in _guests.size():
		var index := _helpers.find(_guests[i].display_name)
		if _helpers.is_empty(): _places.append(i)
		else: _places.append(WORK_PLACES[_season][index] if index>=0 else -1)
	for j in _trio.size():
		var guest := _guests.find_custom(func(actor): return actor.display_name==_trio[j][0])
		if guest<0: continue
		var seat: int = CENTER[_season][j]
		var previous := _places.find(seat)
		if previous>=0: _places[previous] = _places[guest]
		_places[guest] = seat

func _seat_guests() -> void:
	_assign_places()
	for i in _guests.size():
		var actor := _guests[i]
		var index := _places[i]
		actor.visible = index>=0
		actor.process_mode = Node.PROCESS_MODE_INHERIT if actor.visible else Node.PROCESS_MODE_DISABLED
		if not actor.visible: continue
		var seat: Vector3 = SEATS[_season][index]
		actor.position = Vector3(seat.x,0,seat.y)
		actor.set_preview_yaw(seat.z)

func sync(snapshot: Dictionary) -> void:
	var feast := bool(snapshot.festival_active)
	var set_table := feast or bool(snapshot.decorated)
	visible = set_table
	set_process(set_table)
	var helpers: Array = snapshot.get("helpers",[])
	var occupied := feast or not helpers.is_empty()
	var trio: Array = snapshot.get("trio",[])
	var reseat := _party.visible!=occupied or helpers!=_helpers or trio!=_trio
	if reseat:
		_helpers = helpers
		end_conversation()
		_trio = trio
		_shift = 0
		_party.visible = occupied
		_party.process_mode = Node.PROCESS_MODE_INHERIT if occupied else Node.PROCESS_MODE_DISABLED
		if occupied: _invite(snapshot.season)
		_response = -1.0
	if not set_table: return
	var season := str(snapshot.season)
	var step := int(snapshot.get("setup_step",3))
	var dumpling := int(snapshot.get("dumpling",-1)) if season=="spring" else -1
	var lantern := int(snapshot.get("lantern",-1)) if season=="spring" else -1
	if _season!=season or _setup_step!=step or _dumpling!=dumpling or _lantern!=lantern:
		_season = season
		_setup_step = step
		_dumpling = dumpling
		_lantern = lantern
		_choice = -2
		_refresh_scene()
	elif reseat: _seat_guests()
	_mark(int(snapshot.get("feast_choice",-1)))
	_dusk = maxf(smoothstep(16.9,19.3,float(snapshot.hour)),1.-smoothstep(5.25,7.1,float(snapshot.hour)))

func _refresh_scene() -> void:
	_mesh.mesh = Furniture.new().bake_feast(_season,_setup_step,_dumpling,_lantern)
	_seat_guests()
	for accessory in _finery: accessory.visible = _season=="spring"
	for wish in _paper: wish.visible = _season=="spring" and _setup_step>1
	var light_hues := {"spring":"ffd09e","summer":"c4edff","autumn":"ffdb98","winter":"ffcd91"}
	for i in _lights.size():
		var light := _lights[i]
		light.light_color = Color(light_hues[_season])
		if i<2:
			light.position = Vector3(-2.247 if i==0 else 2.247,2.043,.62 if _season=="summer" else 1.6)
			light.omni_range = 5.38 if _season=="summer" else 4.55
		if i==2:
			light.position = Vector3(0,1.983,.13) if _season=="winter" and _setup_step==3 else Vector3(0,2.52,.69)
			if _season=="winter": light.light_color = Color("ffad51")

func spring_activity(id: String, choice: int) -> void:
	if _season!="spring" or choice not in [0,1]: return
	match id:
		"dumpling": _dumpling = choice
		"lantern": _lantern = choice
		_: return
	_refresh_scene()
	_response = 0

func _process(delta: float) -> void:
	_time += delta
	var pulse := 0.0
	if _response >= 0:
		_response += delta
		pulse = sin(minf(_response/1.82,1.)*PI)
		if _response>1.82: _response = -1
	if _season=="summer" and _choice==1: pulse = -pulse
	_art.set_shader_parameter("seconds",_time)
	_art.set_shader_parameter("dusk",.11+_dusk+.53*pulse)
	for i in _lights.size():
		var light := _lights[i]
		var energy := ((.47 if _season=="autumn" else .22)+_dusk+pulse*.38)*(1.71 if i==2 else .98)
		if _season=="winter" and i==2 and _setup_step==3:
			energy *= .706+.047*sin(_time*9.76)+.037*sin(_time*18.4)
		if _season=="summer" and i!=2: energy *= 1.39
		light.light_energy = energy
	if not _party.visible: return
	if _speaker=="" and not _trio.is_empty():
		_until_shift -= delta
		if _until_shift<=0.0:
			var role: Array = _trio[_shift]
			for actor in _guests:
				if actor.display_name==role[0]: actor.play_action("feast_"+role[1])
			_shift = (_shift+1)%_trio.size()
			_until_shift = 2.8
	for i in _guests.size():
		if not _guests[i].visible: continue
		var gaze := .17*sin(i*3.1+_time*1.52) + .13*cos(_time*.82+i*3.07)
		var facing: float = SEATS[_season][_places[i]].z+gaze
		if _focus!=null:
			var dx := _focus.position.x-_guests[i].position.x
			facing = lerpf(facing,clampf(dx*.5,-1.1,1.1),.7)
		_guests[i].set_preview_yaw(facing)

func _mark(choice: int) -> void:
	if _choice==choice: return
	_choice = choice
	_tag.hide()
	var chosen := choice in [0,1]
	if _season=="spring":
		_paper[1].text = ["归","满"][choice] if chosen else ""
	elif _season=="autumn" and _setup_step>1:
		_tag.position = Vector3(1.25,.90,1.281)
		_tag.text = ["南瓜籽","蓝星花"][choice] if chosen else "留种"
		_tag.show()
	elif _season=="winter" and chosen:
		_tag.position = Vector3(3.347,.684,1.661)
		_tag.text = ["不化","小白船"][choice]
		_tag.show()

func respond(choice := -1) -> void:
	if not _party.visible: return
	if choice in [0,1]: _mark(choice)
	_response = 0

func camera_eye() -> Vector3:
	match _season:
		"spring": return to_global(Vector3(.13,4.81,7.79))
		"summer": return to_global(Vector3(-.76,4.23,7.91))
		"autumn": return to_global(Vector3(.889,4.449,7.673))
	return to_global(Vector3(-.79,4.699,7.87))

func camera_target() -> Vector3:
	return to_global(Vector3(0,1.12,-.11))

func dish_eye() -> Vector3:
	match _season:
		"spring": return to_global(Vector3(.39,3.15,2.69))
		"summer": return to_global(Vector3(-.85,3.,3.03))
		"autumn": return to_global(Vector3(1.94,3.4,3.23))
	return to_global(Vector3(-.02,3.92,2.76))

func dish_target() -> Vector3:
	match _season:
		"spring": return to_global(Vector3(0,.806,.19))
		"summer": return to_global(Vector3(-1.69,.63,.25))
		"autumn": return to_global(Vector3(1.25,.81,.6))
	return to_global(Vector3(1.14,.84,.12))

# Pose on the existing Character joints. Each motion returns to rest before
# playback hands control back to idle. No extra animated rig or guest service.
class TableGesture extends RefCounted:
	const LENGTH := 1.85
	var task: String

	func _init(id: String) -> void:
		task = id

	func sample(actor, delta: float) -> void:
		var t := clampf(actor.action_progress()+delta/LENGTH,0.,1.)
		var lift := sin(PI*t)
		var beat := sin(2.*TAU*t)*lift
		actor.body_pivot.rotation.x = .056*lift
		actor.head_pivot.rotation.x = .18*lift
		match task:
			"look":
				actor.head_pivot.rotation.y = .36*sin(TAU*t)*lift
				actor.right_arm.rotation.x = -.63*lift
				actor.right_elbow.rotation.x = -.52*lift
			"listen":
				actor.head_pivot.rotation.z = -.29*lift
				actor.right_arm.rotation.z = .45*lift
				actor.right_arm.rotation.x = -.65*lift
				actor.right_elbow.rotation.x = -1.45*lift
			"signal":
				actor.head_pivot.rotation.x = -.14*lift
				actor.right_arm.rotation.x = -1.56*lift
				actor.right_arm.rotation.z = (.53+.15*sin(TAU*t))*lift
				actor.right_elbow.rotation.x = -.78*lift
			"write":
				actor.right_arm.rotation.x = -.62*lift
				actor.right_arm.rotation.y = .24*beat
				actor.right_elbow.rotation.x = -.48*lift
				actor.left_arm.rotation.x = -.74*lift
			"fold":
				actor.left_arm.rotation.x = -.52*lift
				actor.right_arm.rotation.x = -.52*lift
				actor.left_elbow.rotation.x = -.67*lift+.22*beat
				actor.right_elbow.rotation.x = -.67*lift-.22*beat
			"count":
				actor.head_pivot.rotation.x += .09*beat
				actor.right_arm.rotation.x = -.71*lift-.13*beat
				actor.right_elbow.rotation.x = -.38*lift
				actor.right_arm.rotation.y = .48*lift*sin(TAU*t)
			"offer":
				actor.body_pivot.rotation.x = .13*lift
				actor.left_arm.rotation.x = -.97*lift
				actor.right_arm.rotation.x = -.97*lift
				actor.left_elbow.rotation.x = -.39*lift
				actor.right_elbow.rotation.x = -.39*lift
