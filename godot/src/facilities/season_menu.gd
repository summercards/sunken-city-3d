extends "res://src/facilities/season_table.gd"
## Every point below starts on its own stall's finished tabletop. The food
## joins the same batched surface as the furniture and has no inventory state.
const JADE := Color("70d7bd")
const GLAZE := Color("fffcdf")
const SORBET := Color("ff516c")
const CRUMB := Color("de8748")
const MINT := Color("61bd58")
const COCOA := Color("552b26")

func _supper(season: String, step: int, dumpling: int) -> void:
	if step<2: return
	match season:
		"spring": _reunion(step==3,dumpling)
		"summer": _canoes(step==3)
		"autumn": _market(step==3)
		"winter": _sweets(step==3)

func _dish(p: Vector3, size: float, tint: Color) -> Vector3:
	_tube([p,p+UP*.047,p+UP*.063],[size*.7,size,size*.96],tint,16)
	_dome(p+UP*.064,Vector3(size*.89,.012,size*.89),GLAZE,0,.07,16)
	return p+UP*.074

func _fruit_pile(p: Vector3, apple: bool) -> void:
	var skin := Color("ec3545") if apple else Color("ff9324")
	_tube([p,p+UP*.114,p+UP*.14],[.21,.28,.275],CRUMB if apple else RED,14)
	_tube([p+UP*.135,p+UP*.157],[.283,.282],GOLD,14)
	for j in 7:
		var mid := p+_dir(TAU*j/6)*.164+UP*.20
		if j==6: mid=p+UP*.30
		_dome(mid,Vector3(.084,.091 if apple else .077,.084),skin.lightened(.04*(j%3)),0,.08)
		var tip := mid+UP*.075
		_leaf(tip,tip+_dir(j*2.4)*.116+UP*.055,.043,MINT,0)

func _reunion(ready: bool, dumpling: int) -> void:
	var table := Vector3(0,.75,.10)
	var steamer := table+Vector3.BACK*.28
	_fruit_pile(table+Vector3(-.985,0,.045),false)
	_fruit_pile(table+Vector3(.985,0,.045),false)
	for i in 9:
		var cup := table+_dir(i*TAU/9.0-PI*.5)*1.34
		_tube([cup,cup+UP*.16],[.083,.115],JADE,10)
		_dome(cup+UP*.159,Vector3(.118,.02,.118),GLAZE)
		if ready: _dome(cup+UP*.169,Vector3(.099,.016,.099),HONEY)
	var back := table+Vector3.FORWARD*.791
	if not ready:
		_board(steamer+UP*.022,Vector3(1.25,.045,.808),Color("ffd090"))
		for i in 4:
			var wrap := steamer+Vector3((i-1.5)*.27,.05,.15)
			_dome(wrap,Vector3(.149,.015,.146),GLAZE)
		var centre := steamer+Vector3(0,.142,-.155)
		_tube([centre-Vector3.RIGHT*.70,centre+Vector3.RIGHT*.70],[.047,.047],WALNUT)
		_tube([centre-Vector3.RIGHT*.49,centre+Vector3.RIGHT*.49],[.10,.10],HONEY,12)
		_tube([back,back+UP*.21],[.19,.304],RED,12)
		_dome(back+UP*.212,Vector3(.295,.094,.295),GLAZE)
		return
	_whole_fish(back)
	_tube([steamer,steamer+UP*.174],[.635,.65],Color("e3a052"),24)
	for y: float in [.035,.134]:
		_tube([steamer+UP*y,steamer+UP*(y+.026)],[.653,.654],Color("9d5228"),24)
	var bed := steamer+UP*.178
	_tube([bed-UP*.005,bed],[.59,.59],FIR,24)
	# Two neighbours have begun the first batch. Add the whole ring when
	# the player folds the dough. A ruffled crescent reads white against jade.
	if dumpling<0:
		for side: float in [-1.,1.]: _fold(bed+Vector3(.17*side,0,0),1)
	else:
		for i in 7:
			var a := TAU*i/7.0
			var point := bed+_dir(a)*.415
			var start := v.size()
			_fold(point,dumpling)
			for j in range(start,v.size()):
				v[j]=point+(v[j]-point).rotated(UP,-a+PI*.5)
				n[j]=n[j].rotated(UP,-a+PI*.5)
		_fold(bed,dumpling)

func _fold(p: Vector3, style: int) -> void:
	if style==0:
		_dome(p+UP*.096,Vector3(.143,.12,.11),Color("ffcd58"),0,.19,10)
		for side: float in [-1.,1.]:
			var corner := p+Vector3(.164*side,.197,0)
			_tube([p+UP*.05,p+Vector3(.116*side,.082,0),corner],[.057,.076,.012],Color("ffea89"))
	else:
		_dome(p+UP*.075,Vector3(.165,.085,.094),GLAZE,0,.115)
		for j in 7:
			var x := (j-3)*.046
			_dome(p+Vector3(x,.176-4.4*x*x,.015*(j%2)),Vector3(.033,.052,.024),Color("ffdfae"),0,.115,6)

func _whole_fish(p: Vector3) -> void:
	_dome(p+UP*.055,Vector3(.67,.077,.312),JADE,0,0,18)
	_dome(p+UP*.103,Vector3(.612,.042,.272),GLAZE,0,0,16)
	var fish := p+Vector3(.075,.175,0)
	for side: float in [-1.,1.]:
		var tail := fish+Vector3(-.425,.0,0)
		_leaf(tail,tail+Vector3(-.248,.076,side*.169),.088,RED,0)
		_leaf(fish,fish+Vector3(-.167,.084,side*.216),.088,RED,0)
	_dome(fish,Vector3(.464,.139,.164),Color("f98c5a"),0,.062,16)
	var eye := fish+Vector3(.321,.084,.064)
	_dome(eye,Vector3.ONE*.047,GLAZE)
	_dome(eye+UP*.027,Vector3.ONE*.026,COCOA)
	for i in 4:
		var at := fish+Vector3(-.201+i*.113,.127,0)
		_strand(at+Vector3(.059,-.037,-.117),at+Vector3(-.053,-.037,.117),.017,MINT)

func _canoes(ready: bool) -> void:
	var left := Vector3(-1.69,.58,.25)
	var right := Vector3(1.69,.58,.25)
	for side: float in [-1.,1.]:
		var tray := left if side<0 else right
		for i in 3:
			var cup := tray+Vector3((i-1)*.65,0,-.36)
			_tube([cup,cup+UP*.325],[.117,.154],Color("66dbf6"),12)
			_tube([cup+UP*.31,cup+UP*.341],[.16,.16],BONE,12)
			if not ready: continue
			_dome(cup+UP*.343,Vector3(.14,.018,.14),JADE,0,.16)
			var rim := cup+Vector3(.112,.359,.064)
			_dome(rim,Vector3(.092,.092,.024),GOLD,0,.18,12)
			_dome(rim+Vector3.BACK*.013,Vector3(.074,.074,.016),Color("fff18b"))
			_leaf(rim,rim+Vector3(.124,.121,0),.049,MINT,0)
			_strand(cup+UP*.341,cup+Vector3(-.104,.567,0),.02,SORBET)
	if not ready:
		for i in 3:
			var melon := left+Vector3((i-1)*.68,.277,.216)
			_dome(melon,Vector3(.3,.278,.285),MINT,0,0,12)
			for band in 5:
				var rim := _dir(band*TAU/5)*.285
				_tube([melon+UP*.26+rim*.34,melon+UP*.137+rim*.89,melon+rim,melon-UP*.137+rim*.89,melon-UP*.26+rim*.34],
					[.015,.028,.032,.028,.015],FIR,5)
	for i in 3:
		var pos := Vector3((i-1)*.69,0,.184)
		var bowl := right+pos
		_tube([bowl,bowl+UP*.17],[.139,.275],Color("457fc5"),12)
		_dome(bowl+UP*.17,Vector3(.278,.026,.278),GLAZE)
		if not ready: continue
		_melon_slice(_dish(left+pos,.302,FIR))
		var ice := bowl+UP*.178
		var syrup: Color=[SORBET, Color("61e7f6"), Color("ffaf34")][i]
		_dome(ice,Vector3(.24,.283,.236),GLAZE,0,.17,12)
		_dome(ice+UP*.169,Vector3(.214,.134,.213),syrup,0,.22,12)
		_dome(ice+UP*.35,Vector3.ONE*.066,RED)
		_leaf(ice+UP*.38,ice+Vector3(.149,.456,-.027),.046,MINT,0)

func _melon_slice(p: Vector3) -> void:
	# A triangular sail of red flesh. The pale and green rind faces go
	# through the fruit so the slice still reads from behind the canoe.
	var top := p+UP*.444
	var layer := p
	for tint: Color in [FIR,Color("d5ed86"),SORBET]:
		var rise := .068 if tint==FIR else (.036 if tint!=SORBET else .338)
		var width := .29*(1.-(layer.y-p.y)/.444)
		var upper := .29*(1.-(layer.y+rise-p.y)/.444)
		var lo := Vector3.RIGHT*width
		var hi := Vector3.RIGHT*upper
		var upper_p := layer+UP*rise
		for face: float in [-1.,1.]:
			var z := Vector3.BACK*.082*face
			var start := v.size()
			for point: Vector3 in [layer-lo,layer+lo,upper_p+hi,upper_p-hi]:
				v.append(point+z)
				n.append(Vector3.BACK*face)
				uv.append(Vector2(0,.16))
				c.append(tint.srgb_to_linear())
			if face<0: ix.append_array([start,start+1,start+2,start,start+2,start+3])
			else: ix.append_array([start,start+2,start+1,start,start+3,start+2])
			_panel(layer+lo*face-z,layer+lo*face+z,upper_p+hi*face-z,tint)
		layer=upper_p
	for j in 3:
		_dome(top+Vector3((j-1)*.1,-.25+(j%2)*.077,.084),Vector3(.016,.024,.007),COCOA,0,0,5)

func _market(ready: bool) -> void:
	var rear := Vector3(-1.65,.87,-.28)
	var near := Vector3(1.25,.72,.60)
	_fruit_pile(rear+Vector3(.79,0,-.029),true)
	_pumpkin(rear+Vector3(-.731,.292,-.051),.352)
	for i in 2:
		var squash := rear+Vector3(-.133+i*.404,.187,-.164+i*.36)
		_pumpkin(squash,.225)
	# The front lip of this stall belongs to the labelled seed tin.
	var pie := near+Vector3(.643,0,-.026)
	var roast := near+Vector3(-.65,0,-.06)
	if not ready:
		_pumpkin(pie+UP*.338,.41)
		_fruit_pile(roast,true)
		return
	var crust := _dish(pie,.447,Color("98502e"))
	_tube([crust,crust+UP*.159],[.33,.401],CRUMB,18)
	_dome(crust+UP*.158,Vector3(.387,.044,.387),Color("ff9922"),0,.04,16)
	for i in 18:
		var edge := crust+_dir(TAU*i/18)*.385+UP*.153
		_dome(edge,Vector3(.061,.048,.061),Color("ffbc65"),0,0,6)
	for i in 3:
		var top := crust+UP*(.196+.052*i)
		var radius := .12-i*.031
		_dome(top,Vector3(radius,.046,radius),GLAZE)
	var plate := _dish(roast,.452,FIR)
	for i in 4:
		var slice := plate+Vector3(0,.144,(i-1.5)*.182)
		for layer in 2:
			var width := .341-.016*layer
			var r := .091-.014*layer
			var p := slice+UP*(layer*.042)
			_tube([p+Vector3(-width,.114,0),p-Vector3(.185,.036,0),p-UP*.055,
				p+Vector3(.185,-.036,0),p+Vector3(width,.114,0)],
				[r*.62,r,r,r,r*.62],Color("82391f") if layer==0 else GOLD,7)
		_leaf(slice+UP*.052,slice+Vector3(.135,.141,.018),.054,FIR,0)

func _sweets(ready: bool) -> void:
	var left := Vector3(-1.62,.65,.34)
	var right := Vector3(1.62,.65,.34)
	var cake := _dish(left,.540,FIR)
	_tube([cake,cake+UP*.311],[.475,.47],COCOA,20)
	if ready:
		_tube([cake+UP*.122,cake+UP*.164],[.483,.483],GLAZE,20)
		_tube([cake+UP*.252,cake+UP*.332],[.492,.492],GLAZE,20)
		for i in 16:
			var a := TAU*i/16
			var dollop := cake+_dir(a)*.464+UP*.257
			_dome(dollop,Vector3(.084,.097 if i%2 else .064,.084),GLAZE,0,.04)
			var berry := cake+_dir(a)*.332+UP*.329
			if i%2==0:
				_tube([berry,berry+UP*.078,berry+UP*.221],[.061,.10,.016],RED,10)
				_leaf(berry+UP*.012,berry+_dir(a)*.159+UP*.066,.054,MINT,0)
			else:
				_dome(berry+UP*.042,Vector3(.088,.092,.088),GLAZE,0,.105)
		_star(cake+UP*.552,.175)
		_strand(cake+UP*.312,cake+UP*.536,.016,GOLD)
	_board(right+Vector3(0,.023,.201),Vector3(1.21,.046,.808),Color("843620"))
	for i in 3:
		var cup := right+Vector3((i-1)*.418,0,-.44)
		_tube([cup,cup+UP*.291],[.131,.152],FIR if i==1 else RED,12)
		_tube([cup+UP*.26,cup+UP*.303],[.16,.16],GLAZE,12)
		_tube([cup+Vector3(.11,.247,0),cup+Vector3(.214,.232,0),cup+Vector3(.22,.102,0),cup+Vector3(.11,.083,0)],
			[.028,.028,.028,.028],BONE)
		if ready:
			_dome(cup+UP*.302,Vector3(.143,.021,.143),COCOA,0,0,12)
			for j in 3:
				var sugar := cup+UP*.341+_dir(j*TAU/3)*.067
				_board(sugar,Vector3(.074,.07,.069),GLAZE)
	for side: float in [-1.,1.]:
		var ginger := right+Vector3(side*.294,.105,.18)
		_dome(ginger+Vector3.FORWARD*.184,Vector3(.143,.065,.143),CRUMB,0,.14,12)
		_dome(ginger+Vector3.BACK*.03,Vector3(.128,.055,.168),CRUMB,0,.14,12)
		for sign_x: float in [-1.,1.]:
			var foot := ginger+Vector3(sign_x*.151,0,.292)
			var arm := ginger+Vector3(sign_x*.239,0,-.075)
			_strand(ginger+Vector3.BACK*.084,foot,.066,CRUMB)
			_strand(ginger,arm,.062,CRUMB)
			if ready: _dome(ginger+Vector3(sign_x*.05,.065,-.202),Vector3.ONE*.02,COCOA)
		if ready:
			for j in 3:
				_dome(ginger+Vector3(0,.057,.004+j*.058),Vector3.ONE*.025,GLAZE)
			_strand(ginger+Vector3(-.102,.052,-.085),ginger+Vector3(.102,.052,-.085),.024,RED)
