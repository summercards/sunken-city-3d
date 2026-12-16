extends Control
## Projected signals leave the sea, the air gauge and the diver unobstructed.
const P = preload("res://src/diving/ui/tide_ink.gd")
const Icons = preload("res://src/diving/ui/tide_icons.gd")
const MINT := Color("95ffe8")
const SUN := Color("ffea32")
var trip


# Use the same projected badge for drawing and hit testing. Keep the central
# splash and the faces of large animals clear, even when swimming up to them.
func badge_position(item: Node3D, pin: Vector2, meters: float) -> Vector2:
	if meters >= 12 and trip.tracking != item: return pin
	if item in trip.animals.values():
		if not item.ordinary: return _side_pin(item, pin)
		var dx := 66.0 if pin.x < size.x - 92 else -66.0
		return Vector2(pin.x + dx, maxf(24.0, pin.y - 24.0))
	return pin + (Vector2(44,-42) if meters < 3 else Vector2(0,-26))


func _side_pin(item: Node3D, pin: Vector2) -> Vector2:
	var offset := minf(item.screen_radius(trip.camera, pin) + 146.0, size.x * 0.38)
	var side := -1.0 if pin.x >= offset + 150.0 else 1.0
	return Vector2(clampf(pin.x + side * offset, 26, size.x - 26), clampf(pin.y - 26, 140, size.y - 130))


func _animal_name(item: Node3D, pin: Vector2, text: String, accent: Color) -> void:
	if item.ordinary:
		var label_at := pin - Vector2(0, 84)
		var diver: Vector2 = trip.camera.unproject_position(trip.region.dive_position())
		var gap := P.width(text, 17) * 0.5 + 74.0
		if absf(label_at.x - diver.x) < gap and absf(label_at.y - diver.y) < 100:
			label_at.x = diver.x + (gap if pin.x >= diver.x else -gap)
			var start := label_at + Vector2.DOWN * 16
			draw_line(start, pin + pin.direction_to(start) * 40, Color(P.IVORY, 0.68), 1.5, true)
		_name(label_at, text)
		return
	var side := _side_pin(item, pin)
	var dir := side.direction_to(pin)
	var reach: float = minf(item.screen_radius(trip.camera, pin) * 0.76, side.distance_to(pin))
	var end := pin - dir * reach
	var start := side + dir * 18 if item.landed else side - Vector2(0, 29)
	draw_line(start, end, Color(P.IVORY, 0.65), 1.75, true)
	draw_circle(end, 3.5, accent, true, -1, true)
	_name(side - Vector2(0, 52), text)


func _tag(center: Vector2, text: String, color: Color, px := 17) -> void:
	var width := P.width(text, px) + 32
	center.x = clampf(center.x, width/2+12, size.x-width/2-12)
	center.y = clampf(center.y, 26, size.y-34)
	P.box(self,Rect2(center - Vector2(width/2,16),Vector2(width,32)),P.SEA,16)
	P.words(self,center,text,px,color,true)


func _name(center: Vector2, copy: String) -> void:
	var span := P.width(copy,17) + 26
	center.x = clampf(center.x, span*0.5 + 10, size.x - span*0.5 - 10)
	center.y = clampf(center.y, 40,size.y - 176)
	var r := Rect2(center - Vector2(span*0.5,16),Vector2(span,32))
	P.box(self,r,P.PAPER,16)
	draw_colored_polygon(PackedVector2Array([center+Vector2(-6,15),center+Vector2(0,21),center+Vector2(6,15)]), P.PAPER)
	P.words(self,center,copy,17,P.INK,true)


func _draw() -> void:
	if not is_instance_valid(trip) or not trip.available(): return
	var camera: Camera3D = trip.camera
	var s = trip.salvage
	var pos: Vector3 = trip.region.dive_position()
	var center := size * 0.5
	var ui_scale := clampf(minf(size.x / 1190, size.y / 670), 0.33, 1.24)
	var bar := Vector2(center.x, size.y - (145 if trip.overlay.action_buttons.interact.visible else 65) * ui_scale)
	if trip.scan_time > 0:
		var t: float = trip.scan_time / 1.35
		draw_arc(center, (1 - t) * size.y * 0.8, 0, TAU, 100, Color(MINT, t * 0.54), 2, true)
	if trip.tracking:
		var goal = trip.tracking
		var p: Vector3 = goal.global_position
		var d := p - pos
		var relative := camera.global_basis.inverse() * (p - camera.global_position)
		var dir := Vector2(relative.x, -relative.y)
		if relative.z > 0: dir.x += signf(relative.x + 0.01) * relative.z
		var angle := dir.angle()
		var compass := Vector2(center.x,44)
		var name_text: String = "三声贝遗迹" if goal == trip.echoes else s.label(goal)
		var depth_text := "同层" if absf(d.y) < 1.0 else ("下潜" if d.y < 0 else "上游") + str(roundi(absf(d.y))) + "m"
		_tag(compass, "%s   %dm  ·  %s" % [name_text, roundi(d.length()), depth_text], MINT, 15)
		var arrow := compass - Vector2(27+P.width("%s   %dm  ·  %s" % [name_text, roundi(d.length()),depth_text],15)*0.5, 0)
		P.bead(self,arrow,17,P.GREEN)
		draw_colored_polygon(PackedVector2Array([arrow + Vector2(10,0).rotated(angle),
			arrow + Vector2(-7,7).rotated(angle), arrow + Vector2(-3,0).rotated(angle),
			arrow + Vector2(-7,-7).rotated(angle)]), P.PAPER)
		if goal != trip.focus and not camera.is_position_behind(p) and d.length() > 15:
			var marker := camera.unproject_position(p)
			draw_arc(marker, 12, 0, TAU, 36, MINT, 2, true)
			draw_circle(marker, 3, MINT)
	var hint := ""
	var nearest := 28.0
	var mark: Node3D
	for item in trip.animals.values() + s.stations.keys() + [trip.echoes]:
		if not s.available(item): continue
		var spot: Vector3 = s.point(item)
		var meters := pos.distance_to(spot)
		if meters > 27 or camera.is_position_behind(spot): continue
		var pin := camera.unproject_position(spot)
		if not get_viewport_rect().has_point(pin) or not trip._clear(camera.global_position, spot): continue
		if item in trip.animals.values() and item.reaction_progress() < 1.0:
			_splash(pin, item.reaction_progress(), ui_scale)
		if meters < 12 or trip.tracking == item:
			var icon := "hand"
			if s.stations.has(item): icon = "vent" if s.stations[item].item == "vent" else "case"
			var at := badge_position(item, pin, meters)
			var fill := P.HONEY if item == s.near else P.GREEN
			P.bead(self, at, 15, fill, P.PAPER)
			Icons.paint(self, icon, at, 19, fill, P.IVORY)
		else: P.star(self,pin,7,P.HONEY)
		if meters < nearest:
			mark = item
			nearest = meters
	if mark and not trip.focus and (nearest < 12 or mark == trip.tracking):
		var note: String = s.label(mark) + "    %.1f m" % nearest
		var pin := camera.unproject_position(s.point(mark))
		if mark in trip.animals.values():
			if mark.recover_in > 0: note += "    苏醒 %ds" % ceili(mark.recover_in)
			_animal_name(mark, pin, note, P.HONEY)
		else:
			_name(pin - Vector2(0, 84), note)
	if trip.focus:
		var obj = trip.focus
		var shell: bool = obj in trip.shells
		var label: String = trip.echoes.VOICES[trip.shells.find(obj)] if shell else obj.label
		var pixel := camera.unproject_position(obj.global_position)
		var ready_now: bool = trip.reachable(obj)
		var accent := SUN if ready_now else MINT
		var distance := pos.distance_to(obj.global_position)
		var radius := 29.0 if shell else 42.0
		var note := "%s    %.1f m" % [label, distance]
		if shell: _name(pixel - Vector2(0, radius + 34), note)
		else: _animal_name(obj, pixel, note, accent)
		if trip.gear >= 0:
			for j in 4:
				draw_arc(pixel, radius, j * PI / 2 + 0.48, j * PI / 2 + 1.1, 14, accent, 3.0, true)
		if shell: hint = trip.echoes.hint() if trip.gear == 2 else "用回声铃敲响声贝"
		elif not ready_now: hint = "再靠近一些 · %.1f 米内可捕捉" % trip.REACH[trip.effective_gear()]
		if trip.gear == 1 and ready_now and not shell and obj.ordinary:
			var targets: Array = trip.net_targets(obj)
			if targets.size() > 1: hint = "网内 %d 条" % targets.size()
			for other in targets:
				if other == obj: continue
				var pin := camera.unproject_position(other.global_position)
				draw_arc(pin, 22, 0, TAU, 48, SUN, 2, true)
				draw_dashed_line(pixel, pin, Color(SUN, 0.64), 2, 5)
				radius = maxf(radius, pin.distance_to(pixel) + 17)
		if trip.casting: _effect(pixel, radius, camera)
	if trip.hold > 0:
		hint = trip.notice
		if hint.begins_with("氧气不足") and trip.region.air.ratio() < 0.25: hint = ""
	if s.active: hint = s.prompt()
	elif s.near and trip.hold < 1.35:
		hint = s.prompt().trim_prefix("G  ")
	if hint and not get_tree().paused and not trip.overlay.material_hint:
		_tag(bar, hint, SUN if trip.hold > 0 else P.IVORY, 17)


# Every landed fish carries its own short pulse, including secondary net hits.
func _splash(pin: Vector2, t: float, ui_scale: float) -> void:
	var fade := 1.0 - smoothstep(0.25, 1.0, t)
	var spread := 1.0 - pow(1.0 - t, 3.0)
	var radius := lerpf(12.0, 52.0, spread) * ui_scale
	draw_arc(pin, radius, 0, TAU, 48, Color(MINT, fade * 0.9), 3.0 * fade, true)
	for i in 8:
		var dir := Vector2.from_angle(i * TAU / 8.0 + 0.21)
		var point := pin + dir * (radius + (8 + i % 3 * 6) * spread * ui_scale)
		if i % 2 == 0:
			draw_line(point, point + dir * 11 * ui_scale, Color(SUN, fade), 4 * fade, true)
		else:
			draw_arc(point - Vector2.UP * -t * 14, 4 * ui_scale, 0, TAU, 12, Color(P.IVORY, fade), 2, true)


func _effect(end: Vector2, radius: float, camera: Camera3D) -> void:
	var t: float = trip.elapsed / trip.TIMES[trip.gear]
	var origin: Vector3 = trip.visual.capture_origin()
	if camera.is_position_behind(origin): return
	var start := camera.unproject_position(origin)
	if trip.gear == 0:
		# A single glint gathers at the pearl during the lift, then crosses the gap.
		var travel := smoothstep(0.40, 1.0, t)
		var pearl := start.lerp(end, travel)
		var shine := lerpf(3.0, 10.0, smoothstep(0.0, 0.4, t))
		for i in 4:
			var offset := travel - (i + 1) * 0.085
			if offset <= 0.0: break
			draw_circle(start.lerp(end, offset), 4.5 - i, Color(MINT, 0.8 - i * 0.15), true, -1, true)
		draw_circle(pearl, shine, Color(MINT, 0.45), true, -1, true)
		draw_arc(pearl, shine, 0, TAU, 20, P.IVORY, 1.6, true)
		draw_circle(pearl + Vector2(-0.28, -0.28) * shine, shine * 0.36, P.IVORY, true, -1, true)
		return
	var p := start.lerp(end, smoothstep(0, 0.64, t))
	var r := lerpf(9, radius * 1.33, sin(PI * t))
	draw_arc(end, radius, -PI/2, -PI/2 + TAU * t, 56, SUN, 4, true)
	if trip.gear == 1:
		for i in 10:
			var v := Vector2.from_angle(i * TAU / 10) * r
			draw_line(start, p + v, Color(MINT, 0.49), 1.4, true)
			draw_line(p + v, p + v.rotated(1.88), Color(MINT, 0.5), 1.3, true)
	elif trip.gear == 2:
		for i in 3:
			draw_arc(p, r + 17 * i, 0, TAU, 60, Color(SUN, 0.85 - 0.2 * i), 2, true)
	draw_arc(p, r, 0, TAU, 60, MINT, 2, true)
