extends Control
const P = preload("res://src/diving/ui/tide_ink.gd")
const Art = preload("res://src/diving/ui/tide_icons.gd")
const Catch = preload("res://src/diving/ui/tide_catch.gd")
const Stamina = preload("res://src/ui/stamina_bar.gd")
const INSET := Color("f1eddc")
var hud
var page := ""
var age := 0.0


func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	age += dt
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(hud): return
	if page == "sea":
		_gauge()
		_progression()
		_tips()
		if hud.loot_time > 0.0:
			var t: float = clampf(1.0 - hud.loot_time/0.84,0,1)
			var dest: Vector2 = hud.action_buttons.bag.get_rect().get_center()
			var at := Vector2(size.x/2,size.y*0.64).lerp(dest,smoothstep(0.25,1,t))
			at.y -= 94*sin(t*PI)
			var r: float = 34 * hud.icon_scale * (1.0 - smoothstep(0.78,1.08,t))
			P.bead(self,at,r,P.PAPER)
			Catch.paint(self,hud.loot_id,at,1.35*r,P.PAPER)
		if hud.material_hint:
			var text: String = hud.material_hint.trim_prefix("[G] ")
			var center := Vector2(size.x/2,size.y-145)
			var extent := P.width(text,17)*0.5+18
			P.box(self,Rect2(center-Vector2(extent,18),Vector2(2*extent,36)),P.SEA,18)
			P.words(self,center,text,17,P.IVORY,true)
		return
	if page == "veil":
		draw_rect(Rect2(Vector2.ZERO,size), Color("072d3ea3"))
		return
	P.box(self, Rect2(Vector2.ZERO,size), P.PAPER, 40, Color.TRANSPARENT, 0, 6)
	var title := "潜水电包" if page == "bag" else "歇一会儿"
	var p := Vector2(size.x * 0.5, 13)
	P.box(self, Rect2(p - Vector2(94,24),Vector2(188,48)), P.GREEN, 24)
	Art.paint(self,"bag" if page == "bag" else "mask",p-Vector2(55,0),30,P.GREEN,P.PAPER)
	P.words(self,p+Vector2(18,0),title,22,P.IVORY,true)
	if page == "bag": _bag()
	else: _pause()


func _gauge() -> void:
	var ratio: float = maxf(0.0, hud._oxygen)
	var alert := ratio <= 0.30
	var color: Color = hud.air_color(ratio) if alert else Stamina.FULL
	var fit: float = hud.icon_scale
	var p := Vector2(55, 59)
	Art.orb(self, "mask", p, fit, color)
	var track := Rect2(94, 64, Stamina.WIDTH * fit, Stamina.BAR_HEIGHT * fit)
	P.world(self, Vector2(track.position.x, 47), "氧气", 17, 0)
	P.world(self, Vector2(track.end.x, 47), "%d%%" % roundi(ratio * 100), 17, 1)
	P.box(self, track.grow(1), Stamina.TRACK, 6, Color.TRANSPARENT, 0, 2)
	if ratio > 0.0:
		track.size.x *= ratio
		P.box(self, track, color, 5)
	var text: String = hud.zone + "    " + str(roundi(hud._depth)) + " m"
	if hud._total: text += "   %d/%d" % [hud._found,hud._total]
	P.world(self, Vector2(31, 103), text, 17, 0)
	if alert:
		var s := "氧气危急" if ratio <= 0.15 else "氧气偏低"
		P.box(self,Rect2(30,124,115,32),color,16)
		P.words(self,Vector2(87,140),"!  " + s,16,P.IVORY,true)
		if P.Cozy.motion_enabled:
			var pulse := 0.5 + 0.5 * sin(age * 6)
			draw_arc(p,34*fit+3+pulse*4,0,TAU,64,Color(color,1.0-pulse),2,true)


func _progression() -> void:
	var gear: Dictionary = hud.gear
	if gear.is_empty(): return
	var seconds: int = gear.seconds_left
	var limit := "已达限深" if hud._depth >= gear.max_depth - 0.1 else "限深"
	var line := "%d 级装备   %s %d m   约 %d:%02d" % [gear.level, limit, gear.max_depth, floori(seconds/60.0), seconds%60]
	P.world(self, Vector2(31, 179 if hud._oxygen <= 0.30 else 134), line, 16, 0)
	var danger: Dictionary = hud.danger
	if str(danger.get("kind", "")).is_empty(): return
	var title := "鲨鱼" if danger.kind == "shark" else "深水梭鱼"
	var alert := true
	match danger.phase:
		"warning": title += "蓄势  %.1f 秒  ·  横游躲开" % danger.remaining
		"charge": title += "冲刺  ·  快闪开"
		"cooldown":
			if danger.remaining < 7.5: return
			alert = danger.hit
			title += "撞击  ·  氧气 −%d%%" % danger.loss if alert else "已甩开"
		_: return
	var center := Vector2(size.x * 0.5, 109)
	var w := P.width(title,18) + 46
	P.box(self,Rect2(center-Vector2(w/2,21), Vector2(w,42)), P.BLOOM if alert else P.GREEN, 21)
	P.words(self,center,title,18,P.IVORY,true)


func _tips() -> void:
	var t = hud.trip
	if is_instance_valid(t):
		var s = t.salvage
		var equipped := PackedStringArray()
		if t.region.air.regulator: equipped.append("节氧")
		if s.extended: equipped.append("扩网")
		if not equipped.is_empty():
			var summary := "  ·  ".join(equipped)
			var w := P.width(summary,15)+32
			P.box(self,Rect2(size.x-w-31,104,w,30),P.SEA,15)
			P.words(self,Vector2(size.x-31-w*0.5,118),summary,15,P.MINT,true)
		if hud._oxygen > 0.0 and hud._oxygen <= 0.30:
			var tip := "H   使用氧气瓶" if s.reserve else "C   寻找补给"
			P.box(self,Rect2(152,124,138,32),P.SEA,16)
			P.words(self,Vector2(221,140),tip,16,P.IVORY,true)
	for b in hud.action_buttons.values():
		if b.visible and b.hover and b.hint_label:
			var p: Vector2 = b.get_rect().get_center()
			var hint: String = b.hint_label
			if b.selected and b.icon_id in hud.TOOLS: hint = hint.get_slice(" · ", 0) + " · 再点收起"
			if b.keycap: hint = b.keycap + "   " + hint
			var w := P.width(hint,15)+26
			p.x = clampf(p.x,w*0.5+10,size.x-w*0.5-10)
			p.y += (100 if is_instance_valid(t) and (t.region.air.regulator or t.salvage.extended) else 62) if p.y < size.y/2 else -57
			P.box(self,Rect2(p - Vector2(w/2,15),Vector2(w,30)),P.PAPER,15)
			P.words(self,p,hint,15,P.INK,true)
			break


func _bag() -> void:
	var entries: Array = hud.entries
	P.words(self,Vector2(46,80),"这次的收获",22,P.INK,true,0)
	P.words(self,Vector2(422,80),"%d / 8 格" % entries.size(),19,P.GREEN,true,1)
	P.box(self,Rect2(455,69,242,275),INSET,29)
	var selected: int = hud._bag_selected
	if selected >= 0 and selected < entries.size():
		var row: Dictionary = entries[selected]
		Catch.paint(self,row.id,Vector2(576,161+sin(age*2)*3),94,INSET)
		var px := 22 if P.width(row.label,22) < 209 else 16
		P.words(self,Vector2(576,259),row.label,px,P.INK,true)
		P.words(self,Vector2(576,301),"共 %d 件" % row.count,18,P.GREEN,true)
	else:
		Art.paint(self,"bag",Vector2(576,167+sin(age*2)*3),94,INSET,P.GREEN)
		P.words(self,Vector2(576,268),"点一格看看" if entries else "还没有收获",20,P.INK,true)
		P.words(self,Vector2(576,306),"正常上浮后带回海面",16,P.GREEN)
	var sub := "缺氧返航会损失收获，别忘了留气。"
	if hud.confirming: sub = "将丢弃这一整格，确定吗？"
	P.words(self,Vector2(43,332),sub,17,P.INK,true,0)
	P.wave(self,Vector2(45,359),367,Color(P.GREEN, 0.32),1.5)
	var kit := "氧气瓶和强化只在本次下潜有效"
	if is_instance_valid(hud.trip):
		var s = hud.trip.salvage
		kit = "本次限定    氧气瓶 × %d" % s.reserve
		if s.extended: kit += "    扩网"
		if hud.trip.region.air.regulator: kit += "    节氧"
	P.words(self,Vector2(45,400),kit,16,P.GREEN,true,0)


func _pause() -> void:
	Art.paint(self,"shell",Vector2(53,74),42)
	P.words(self,Vector2(86,74),hud.zone + "    " + str(roundi(hud._depth)) + " 米",21,P.INK,true,0)
	P.words(self,Vector2(size.x-44,74),"氧气 %d%%" % roundi(hud._oxygen * 100),20,P.GREEN,true,1)
	P.box(self,Rect2(30,111,size.x-60,165),INSET,28)
	var lines := [["WASD","游动"],["Q / E","下潜 / 上游"],["Shift","加速"],["F","头灯"],["G","拾取"],["B","潜水电包"]]
	if is_instance_valid(hud.trip):
		lines += [["1 / 2 / 3","换工具"],["J","出手"],["X","取消"]]
	for i in lines.size():
		var p := Vector2(120+(i%3)*176,141+int(i/3)*48)
		P.box(self,Rect2(p-Vector2(76,14),Vector2(73,30)),P.IVORY,14)
		P.words(self,p-Vector2(39,0),lines[i][0],15,P.GREEN,true)
		P.words(self,p+Vector2(7,0),lines[i][1],15,P.INK,true,0)
	P.words(self,Vector2(size.x/2,307),"已暂停，氧气不会消耗",17,P.GREEN,true)
