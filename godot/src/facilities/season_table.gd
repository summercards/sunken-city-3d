extends "res://src/facilities/grove_geometry.gd"
## The roof and furniture use one vertex-colour surface. Each temporary set
## borrows the garden shader for weathered wood, paper and glowing lanterns.
const GOLD := Color("ffbe52")
const BONE := Color("ffebcb")
const RED := Color("e33328")
const FIR := Color("176557")
const WALNUT := Color("753e32")
const HONEY := Color("ba7845")
const LIGHTS := {"spring":Color("ff3924"),"summer":Color("55efff"),"autumn":Color("ff9a28"),"winter":Color("f94d39")}
const CLOTH := {"spring":Color("b92129"),"summer":Color("105d84"),"autumn":Color("b65721"),"winter":Color("12645a")}

func _panel(a: Vector3, b: Vector3, d: Vector3, tint: Color, light := 0.0) -> void:
	var k := v.size()
	var norm := (d-a).cross(b-a).normalized()
	for p: Vector3 in [a,b,b+d-a,d]:
		v.append(p)
		n.append(norm)
		c.append(tint.srgb_to_linear())
		uv.append(Vector2(0,light))
	ix.append_array([k,k+1,k+2,k,k+2,k+3])

func _board(p: Vector3, size: Vector3, tint: Color) -> void:
	var x := Vector3.RIGHT*size.x
	var y := UP*size.y
	var z := Vector3.BACK*size.z
	var a := p-size*.5
	var b := p+size*.5
	_panel(a,a+y,a+z,tint)
	_panel(a,a+z,a+x,tint)
	_panel(a,a+x,a+y,tint)
	_panel(b,b-z,b-y,tint)
	_panel(b,b-x,b-z,tint)
	_panel(b,b-y,b-x,tint)

func _strand(a: Vector3, b: Vector3, radius: float, tint: Color) -> void:
	_tube([a,b],[radius,radius],tint)

func _lamp(at: Vector3, r: float, shade: Color, jelly := false) -> void:
	_dome(at,Vector3(1,.93,1)*r,shade,0,1.28,16)
	_dome(at+UP*.87*r,Vector3(.54,.14,.54)*r,GOLD,0,.65)
	_dome(at-UP*.87*r,Vector3(.54,.14,.54)*r,GOLD,0,.65)
	if jelly:
		for i in 8:
			var foot := at+_dir(TAU*i/8)*r*.64-UP*r*.57
			var tail := foot + Vector3(.04,-r*(1.3+sin(i)*.57),.05)
			_tube([foot,foot.lerp(tail,.5)+Vector3(-.065,0,0),tail],[.015,.011,.007],shade,6)
			_dome(tail,Vector3.ONE*.025,BONE,0,1)
	else:
		for i in 8:
			var axis := _dir(TAU*i/8)
			var path: Array[Vector3] = []
			var widths: Array[float] = []
			for j in 9:
				var a := (j/8.0-.5)*2.34
				path.append(at + r*(axis*cos(a)+UP*sin(a)*.93))
				widths.append(.007)
			_tube(path,widths,Color("ff9751"),5)
		_tube([at-UP*r,at-UP*1.18*r,at-UP*1.72*r],[.019,.031,.06],RED)
		_dome(at-UP*1.15*r, Vector3.ONE*.047,GOLD,0,.5)

func _pavilion() -> void:
	for i in 14:
		_board(Vector3(0,-.095,-2.19+i*.32),Vector3(8.5,.19,.309),HONEY.lerp(WALNUT,.16*(i%3)))
	_board(Vector3(0,-.26,2.09),Vector3(8.56,.27,.17),WALNUT)
	for x in [-4.,-2.,0.,2.,4.]:
		_board(Vector3(x,-.3,-.05),Vector3(.2,.24,4.55),WALNUT)
		_strand(Vector3(x,-.32,1.79),Vector3(x,-2.27,-2.41),.137,WALNUT)
		_strand(Vector3(x,-.23,-2.14),Vector3(x,-2.36,-2.39),.132,HONEY)
	# Small brass tacks along the seaward fascia.
	for i in 25:
		var p := Vector3(-3.96+i*.33,-.25,2.19)
		_dome(p,Vector3.ONE*.037,GOLD,0,.77)

func _pumpkin(p: Vector3, size: float) -> void:
	for i in 9:
		var point := p+_dir(i*TAU/9)*size*.61
		_dome(point,Vector3(.41,.83,.41)*size,Color("ff982b") if i%2 else Color("ef7921"))
	_tube([p,p+UP*size*.87,p+Vector3(.28,1.1,0)*size],[.11*size,.13*size,.08*size],FIR)
	_leaf(p+UP*.76*size,p+Vector3(-.88,.83,.28)*size,size*.29,Color("90af3b"))

func _snowman(p: Vector3) -> void:
	var snow := Color("eff5ea")
	var head := p+UP*1.29
	_dome(p+UP*.57,Vector3(.57,.59,.57),snow,0,.05,16)
	_dome(head,Vector3.ONE*.401,snow,0,.05,16)
	# Two retired buoy eyes and a cork stopper show through the paint.
	for side in [-1,1]:
		var ear := p+Vector3(side*.54,.59,0)
		_dome(ear,Vector3(.05,.112,.097),Color("597681"))
		_dome(head+Vector3(.14*side,.056,.373),Vector3.ONE*.039,WALNUT)
		var elbow := p+Vector3(.69*side,1.03,0)
		_strand(p+UP*.57,elbow,.04,WALNUT)
		_strand(elbow,elbow+Vector3(.089*side,.22,0),.027,WALNUT)
		_strand(elbow,elbow+Vector3(.18*side,.085,0),.022,WALNUT)
	_tube([head+Vector3.BACK*.333,head+Vector3(-.081,0,.636)],[.091,.01],Color("ff862e"))
	for i in 5:
		_dome(head+Vector3((i-2)*.067,-.141+.013*pow(i-2,2),.36),Vector3.ONE*.022,WALNUT)
	for i in 3: _dome(p+Vector3(0,.44+i*.17,.57),Vector3.ONE*.044,WALNUT)
	_dome(p+UP*.944,Vector3(.484,.114,.481),RED)
	_board(p+Vector3(.24,.8,.518),Vector3(.184,.426,.054),RED)
	for i in 3: _board(p+Vector3(.24,.62+i*.129,.551),Vector3(.182,.041,.023),BONE)
	_dome(head+UP*.318,Vector3(.37,.119,.37),BONE)
	_tube([head+UP*.337,head+Vector3(.06,.58,0),head+Vector3(.334,.52,.06)],[.33,.229,.061],RED,12)
	_dome(head+Vector3(.341,.51,.053),Vector3.ONE*.114,BONE)
	_board(p+Vector3(-.05,.684,.586),Vector3(.547,.223,.034),RED)

func _star(p: Vector3, size: float) -> void:
	for i in 5:
		var d := UP.rotated(Vector3.BACK,i*TAU/5)
		var arm := Vector3.BACK.cross(d)*.36
		var idx := v.size()
		for point in [p+d*size,p+(arm-d*.102)*size,p+(-arm-d*.102)*size]:
			v.append(point)
			n.append(Vector3.BACK)
			c.append(GOLD.srgb_to_linear())
			uv.append(Vector2(0,2.4))
		ix.append_array([idx,idx+1,idx+2])

func _fir(p: Vector3) -> void:
	_strand(p,p+UP*2.23,.14,WALNUT)
	for i in 5:
		var h := .36+i*.38
		var w := .774-i*.095
		_tube([p+UP*h,p+UP*(h+.16),p+UP*(h+.777)],[w*.67,w,.064],FIR.lightened(i*.049),12)
		for j in 12:
			var at := p+_dir(TAU*j/12)*w+UP*(h+.159)
			_dome(at,Vector3.ONE*.054,GOLD if j%2 else RED,0,1.8)
	_star(p+UP*2.716,.267)
	for i in 3:
		var box := p+Vector3(i*.38-.38,.151,.411)
		_board(box,Vector3(.35,.3,.27),RED if i%2 else FIR)
		_board(box,Vector3(.06,.307,.281),GOLD)

func _bouquet(p: Vector3, season: String) -> void:
	_tube([p,p+UP*.34,p+UP*.6,p+UP*.72],[.237,.347,.192,.243],Color("47777d"))
	for i in 8:
		var axis := _dir(i*2.4)
		var mid := p+axis*.21+UP*1.07
		var end := p+axis*(.32+i*.053)+UP*(1.46+sin(i*2.4)*.353)
		_tube([p+UP*.54,mid,end],[.037,.022,.012],WALNUT)
		for j in 4:
			var a := mid.lerp(end,.3+j*.22)
			if season=="autumn":
				_dome(a,Vector3(.034,.08,.035),GOLD)
			else:
				_flower(a,.11,Color("ffb4a2") if i%2 else BONE)
			_leaf(a,a+axis*.163+UP*.037,.056,FIR)

func _tin() -> void:
	var p := Vector3(1.25,.72,1.083)
	_tube([p,p+UP*.307,p+UP*.365],[.168,.197,.135],FIR,16)
	_dome(p+UP*.364,Vector3(.177,.043,.177),GOLD)
	_board(p+UP*.18+Vector3.BACK*.18,Vector3(.512,.203,.021),WALNUT)

func _disc(center: Vector3, radius: float, height: float, tint: Color, sides := 40) -> void:
	var foot := center-UP*height*.5
	var top := foot + UP*height
	_tube([foot,top],[radius,radius],tint,sides)

func _fish_lantern(at: Vector3, side: float) -> void:
	var orange := Color("ff671e")
	var axis := Vector3.RIGHT*side
	_dome(at,Vector3(.422,.307,.281),orange,0,.86,16)
	_dome(at-UP*.104,Vector3(.377,.21,.265),GOLD,0,.58,16)
	for i in 2:
		var fin := at+axis*.294
		var tail := fin+axis*.342+UP*(.144 if i==0 else -.144)
		_tube([fin,tail],[.086,.212],RED,10)
		_dome(tail,Vector3(.055,.21,.201),Color("ff7139"),0,1)
		var eye := at-axis*.246+Vector3(0,.062,.226 if i==0 else -.226)
		_dome(eye,Vector3.ONE*.114,BONE,0,1)
		_dome(eye-axis*.043+Vector3.BACK*.062,Vector3.ONE*.071,Color("311733"))
	_dome(at+Vector3(.024,.249,0),Vector3(.186,.125,.053),RED,0,.98)
	_dome(at+Vector3(.071,-.106,.262),Vector3(.151,.075,.038),RED,0,.81)
	for i in 3:
		_dome(at+Vector3(.02+.076*i,.073,.269-.039*i),Vector3(.021,.078,.024),BONE,0,1)

func _spring_table(step: int, lantern: int) -> void:
	var origin := Vector3(0,0,.1)
	_disc(origin+UP*.063,.83,.124,WALNUT)
	_tube([origin+UP*.122,origin+UP*.4,origin+UP*.68],[.68,.38,.97],RED,16)
	_disc(origin+UP*.67,1.52,.13,WALNUT)
	_disc(origin+UP*.72,1.545,.06,CLOTH.spring)
	for i in 36:
		var axis := _dir(i*TAU/36.0)
		var top := origin+axis*1.526+UP*.67
		var tip := top-UP*(.182 if i%2==0 else .287)
		var next := origin+_dir((i+1)*TAU/36.0)*1.526+UP*.67
		_panel(top,tip,next,CLOTH.spring.lightened(.09 if i%2 else 0.))
		_strand(tip,next+tip-top,.017,GOLD)
		if i%2==0:
			_dome(top-UP*.075,Vector3.ONE*.038,GOLD,0,.51)
			_strand(tip,tip-UP*.14,.018,GOLD)
	# A painted canopy with red plum branches shading both wish papers.
	for side: float in [-1.,1.]:
		var base := Vector3(side*3.98,0,-1.66)
		_strand(base,base+UP*3.32,.134,RED)
		_disc(base+UP*.095,.21,.188,WALNUT)
		for y: float in [.27,1.34,2.65,3.08]:
			_disc(base+UP*y,.158,.061,GOLD)
		for tier in 2:
			var a := Vector3(0,3.13+tier*.163,-1.69)
			for i in 13:
				var t := (i+1)/13.
				var b := Vector3(4.38*side*t,3.13+tier*.163+.362*pow(t,6.),-1.69)
				_strand(a,b,.066 if tier==0 else .145,GOLD if tier==0 else Color("70282a"))
				a=b
		if step>1:
			var center := Vector3(3.98*side,2.02,-1.48)
			for size: float in [.493,.444]:
				_panel(center+UP*size,center+Vector3.RIGHT*size,center-Vector3.RIGHT*size,GOLD if size>.46 else RED,.55)
				center.z+=.012
			for j in 3:
				var lantern_pos := Vector3(side*(.401+j*.684),2.53+.205*(j%2),-1.66)
				_strand(lantern_pos,Vector3(lantern_pos.x,3.14,-1.69),.014,GOLD)
				_lamp(lantern_pos,.206 if j==1 else .254,RED)
			if step==3:
				_bouquet(Vector3(side*3.12,0,1.23),"spring")
		# Large lamps hang separately to keep both wishes readable.
		var hanging := Vector3(2.64*side,2.58,-1.52)
		_strand(hanging,Vector3(side*2.64,3.16,-1.67),.019,GOLD)
		if lantern==-1: _lamp(hanging,.282,RED)
		elif lantern==0: _fish_lantern(hanging,side)
		else:
			_star(hanging,.543)
			for j in 3:
				var dot := hanging+Vector3((j-1)*.23,-.422-.17*(j%2),0)
				_strand(hanging,dot,.009,GOLD)
				_dome(dot,Vector3.ONE*.046,GOLD,0,2.1)
	if step<3:
		for i in 2:
			var at := Vector3(3.23-i*.81,.462-i*.115,.49+i*.46)
			_dome(at,Vector3.ONE*(.466-.105*i),Color("eeeae2"),0,.09,16)
			_dome(at+UP*(.43-.105*i),Vector3(.096,.084,.096),Color("50768a"))
		_bouquet(Vector3(-3.17,0,.86),"spring")

func _boat(side: float, step: int) -> void:
	var at := Vector3(side*1.69,0,.25)
	var blue := Color("14608c")
	var aqua := Color("39c8c7")
	_board(at+UP*.15,Vector3(1.94,.26,.68),WALNUT)
	_board(at+UP*.357,Vector3(2.36,.335,1.144),blue)
	_board(at+UP*.551,Vector3(2.31,.058,1.1),Color("5bc6dc"))
	for s: float in [-1.,1.]:
		var end := at+Vector3.RIGHT*s*1.145
		var rise := .33 if s==side else .136
		var tip := end+Vector3(s*.391,.55+rise,0)
		for f: float in [-1.,1.]:
			var rim := end+Vector3(0,.55,.569*f)
			_strand(rim,tip,.031,BONE)
			for i in 6:
				var t := i/6.
				var p := end+Vector3(.391*s*t,.55+rise*t,.569*f*(1-t))
				var a := end+Vector3(.391*s*(t+1./6),.55+rise*(t+1./6),.569*f*(1-t-1./6))
				_panel(p,a,p-UP*(1.-t)*.354,aqua if i%2==0 else blue)
		if s==side:
			_strand(tip,tip+UP*.324,.021,HONEY)
			if step>=2: _lamp(tip+UP*.32,.123,LIGHTS.summer,true)
	for h in [.217,.5]:
		_strand(at+Vector3(-1.17,h,.58),at+Vector3(1.17,h,.58),.028,BONE)
	for i in 6:
		var port := at+Vector3(i*.383-.96,.359,.578)
		_dome(port,Vector3(.112,.112,.026),HONEY)
		_dome(port+Vector3.BACK*.022,Vector3(.081,.081,.018),aqua,0,1.14)
	# Two old mainsails are stretched out behind the tables.
	var mast := Vector3(side*3.52,0,-1.731)
	_strand(mast,mast+UP*3.64,.061,HONEY)
	_strand(mast+UP*1.04,Vector3(.23*side,1.24,-1.71),.045,HONEY)
	_strand(mast+UP*3.46,Vector3(.23*side,1.24,-1.71),.015,BONE)
	_dome(mast+UP*3.61,Vector3.ONE*.094,BONE,0,1.6)
	if step<2: return
	# Hand-stitched alternating teal sail panels bowed out by the breeze.
	for i in 16:
		var u := i/16.
		var a := mast+Vector3(-side*3.1*u,1.09+.17*u,.257*sin(PI*u))
		var b := mast+Vector3(-side*3.1*(u+.0625),1.09+.17*(u+.0625),.257*sin(PI*(u+.0625)))
		var top := a+UP*(1-u)*2.31
		var upper := b+UP*(1-u-.0625)*2.31
		var shade := aqua if i%4<2 else Color("336898")
		var k := v.size()
		for point: Vector3 in [a,b,upper,top]:
			v.append(point)
			n.append(Vector3.BACK)
			c.append(shade.srgb_to_linear())
			uv.append(Vector2(.26,.22))
		ix.append_array([k,k+1,k+2,k,k+2,k+3])
		_strand(top,upper,.024,BONE)
		_dome(top,Vector3.ONE*.043,BONE,0,1.42)
	for j in 3:
		var line := mast+Vector3(.374*side,2.96-j*.613,.135)
		var bell := line+Vector3(side*(.19 if j%2 else -.19),-.37,.03)
		_strand(line,bell,.014,BONE)
		_strand(line,line-Vector3.RIGHT*.374*side,.024,HONEY)
		_lamp(bell,.209,LIGHTS.summer if j!=1 else Color("fe9dca"),true)
	var stand := Vector3(3.53*side,0,1.29)
	_strand(stand,stand+UP*1.28,.037,HONEY)
	_lamp(stand+UP*1.27,.304,LIGHTS.summer,true)

func _trestle(center: Vector3, width: float, depth: float, cloth: Color) -> void:
	for side: float in [-1.,1.]:
		for corner: float in [-1.,1.]:
			var a := center+Vector3(width*.372*side,-.08,depth*.328*corner)
			var foot := Vector3(a.x+side*.06,0.,center.z-depth*.411*corner)
			_strand(foot,a,.075,WALNUT)
	_board(center-UP*.074,Vector3(width,.099,depth),HONEY)
	_board(center-UP*.016,Vector3(width,.032,depth),cloth)
	var drop := center+Vector3(0,-.141,depth*.5)
	_board(drop,Vector3(width,.283,.023),cloth)
	for i in 2:
		_board(drop+Vector3(0,-.104+i*.044,.015),Vector3(width,.014,.008),BONE)
	var count := roundi(width/.16)
	for i in count:
		_dome(drop+Vector3((i+.5-count*.5)*width/count,-.143,.0),Vector3(.08,.06,.012),cloth)

func _autumn_table(step:int) -> void:
	var orange := Color("d86424")
	_trestle(Vector3(-1.65,.87,-.28),2.22,1.01,orange)
	_trestle(Vector3(1.25,.72,.60),2.44,1.05,Color("8f4722"))
	for x in [-3.24,-.22]:
		_strand(Vector3(x,0,-1.86),Vector3(x,2.87,-1.86),.062,WALNUT)
		_strand(Vector3(x,2.84,-1.86),Vector3(x,2.37,-.43),.058,HONEY)
	_strand(Vector3(-3.24,2.8,-1.86),Vector3(3.86,2.85,-1.84),.021,WALNUT)
	_strand(Vector3(3.86,0,-1.84),Vector3(3.86,3.04,-1.84),.069,WALNUT)
	if step<2:
		_pumpkin(Vector3(1.78,.966,.541),.31)
		return
	for i in 11:
		var edge := Vector3(-3.514+i*.326,2.36,-.411)
		var shade := orange if i%2==0 else BONE
		_panel(edge,edge+Vector3.RIGHT*.326,edge+Vector3(0,.552,-1.59),shade)
		_board(edge+Vector3(.163,-.06,0),Vector3(.326,.132,.022),shade)
		_dome(edge+Vector3(.163,-.123,0),Vector3(.163,.114,.025),shade)
	for i in 10:
		var edge := Vector3(.112+i*.374,2.84,-1.83)
		var shade: Color = [GOLD,RED,BONE,FIR][i%4]
		_panel(edge-UP*.43,edge-Vector3.RIGHT*.163,edge+Vector3.RIGHT*.163,shade,.41)
	_strand(Vector3(3.86,2.58,-1.84),Vector3(3.36,2.58,-1.84),.031,WALNUT)
	_lamp(Vector3(3.36,2.349,-1.84),.236,GOLD)
	for side: float in [-1.,1.]:
		var shelf := Vector3(3.65*side,0,.97)
		_bouquet(shelf,"autumn")
		_pumpkin(shelf+Vector3(-.349*side,.266,.473),.329)
		_pumpkin(shelf+Vector3(.144*side,.161,.62),.208)
		_pumpkin(shelf+Vector3(.113*side,.138,-.357),.18)
		for i in 13:
			var d := _dir(i*2.399)
			var point := shelf+d*.24+UP*.723
			var tip := shelf+d*.438+UP*(1.232+.53*sin(i*.61))
			_strand(point,tip,.015,GOLD)
			for j in 6:
				var husk := tip+UP*(j*.039)+d*(j*.026)
				_dome(husk,Vector3(.038,.076,.036),GOLD if j%2 else Color("e39432"))
	_tin()

func _winter_table(step:int) -> void:
	for s: float in [-1.,1.]:
		_trestle(Vector3(s*1.62,.65,.34),1.3,1.38,FIR)
		var post := Vector3(s*3.835,0,-1.817)
		_strand(post,post+UP*3.18,.061,HONEY)
		_dome(post+UP*3.197,Vector3.ONE*.108,GOLD,0,2.3)
	# Sand and river stones line the repurposed drum under the iron grate.
	_tube([Vector3.ZERO,UP*.151,UP*.492,UP*.573],[.607,.631,.75,.739],Color("433c45"),32)
	for h in [.154,.441,.565]:
		_disc(UP*h,.714+.097*h,.026,HONEY)
	_disc(UP*.541,.756,.088,Color("302439"))
	for i in 16:
		_dome(_dir(i*TAU/16.)*.728+UP*.581,Vector3(.15,.107,.143),Color("ad8272") if i%2 else Color("d3ae92"))
	if step==1: return
	for i in 6:
		var axis := _dir(i*TAU/6.)
		_strand(UP*.62+axis*.523,UP*.79-axis*.28,.11,WALNUT)
		if step==3:
			var ember := axis*.196+UP*.731
			_dome(ember,Vector3(.176,.133,.16),Color("fc3915"),0,.87)
			var flame := ember+UP*(.135 if i%2 else .197)
			var tip := flame+UP*(.118+.063*cos(i*2.53))-axis*.13
			var start := v.size()
			_tube([ember,flame-axis*.098,tip],[.127,.054,.011],Color("ff9d27"),8)
			for j in range(start,v.size()):
				uv[j]=Vector2(clampf(v[j].y-.799,0,.41),1.09)
	_snowman(Vector3(3.397,0,1.04))
	_fir(Vector3(-3.36,0,.663))
	# Evergreen swags replace the summer masts.
	for i in 60:
		var u := i/60.
		var p := Vector3(-3.835+u*7.67,3.164-.461*absf(sin(TAU*u)),-1.807)
		_dome(p,Vector3(.169,.157,.16),FIR if i%2 else Color("288560"))
		_dome(p+Vector3(0,.119,.033),Vector3(.161,.092,.125),BONE,0,.13)
		if i%3==0:
			var drop := p-UP*(.166 if i%2 else .285)
			_strand(p,drop,.014,GOLD)
			_dome(drop,Vector3.ONE*.062,RED if i%2 else GOLD,0,2.12)
		if i%15==0: _star(p+Vector3.BACK*.177,.223)

func _supper(_season: String, _step: int, _dumpling: int) -> void:
	# Implemented by the table's menu so food shares this surface.
	pass

func bake_feast(season: String, step := 3, dumpling := -1, lantern := -1) -> ArrayMesh:
	rng.seed=985
	_pavilion()
	match season:
		"spring": _spring_table(step,lantern)
		"summer":
			for side in [-1.,1.]: _boat(side,step)
		"autumn": _autumn_table(step)
		"winter": _winter_table(step)
	if step>1:
		_supper(season,step,dumpling)
	else:
		# Baskets and a rolled straw mat still waiting to be unpacked.
		for i in 2:
			var basket := Vector3(-3.24+i*.59,0,1.68)
			_tube([basket,basket+UP*.351],[.213,.271],HONEY,12)
			for j in 5: _disc(basket+UP*(.039+j*.077),.233+j*.011,.031,WALNUT)
			_strand(basket+UP*.32,basket+UP*.36,.259,BONE)
		_strand(Vector3(-2.31,.133,1.74),Vector3(-1.19,.133,1.74),.132,GOLD)
	return bake()

## The party borrows one length of sailcloth and ties a different end for
## each guest. Body and head mounts follow the ordinary character rig.
func scarf(style: int) -> ArrayMesh:
	var hue: Color = [Color("ff2224"),Color("cd1123"),Color("ef482f")][style%3]
	var cowl := Vector3(0,1.157,0)
	_dome(cowl,Vector3(.317,.088,.26),hue,0,.31,12)
	var side := 1 if style%2==0 else -1
	var knot := cowl+Vector3(side*.147,-.008,.214)
	_dome(knot,Vector3(.093,.092,.068),hue,0,.27)
	_dome(knot+Vector3.BACK*.068,Vector3(.042,.042,.025),GOLD,0,.51)
	for j in 2:
		var tip := knot + Vector3(side*(.095-.135*j),-.245-.041*j,.013)
		var mid := knot.lerp(tip,.55)+Vector3.BACK*.019
		_tube([knot,mid,tip],[.071,.066,.052],hue)
		_dome(tip,Vector3(.055,.017,.057),GOLD,0,.31)
	return bake()

func plum_clip(style: int) -> ArrayMesh:
	var side := 1 if style%2==0 else -1
	var plum := Vector3(.314*side,.182,.251)
	for j in 5:
		var axis := Vector3.UP.rotated(Vector3.BACK,j*TAU/5)
		_dome(plum+axis*.066,Vector3(.058,.056,.052),RED,0,.46)
	_dome(plum+Vector3.BACK*.036,Vector3.ONE*.048,GOLD,0,.62)
	var end := plum+Vector3(.103*side,-.133,0)
	_strand(plum,end,.012,GOLD)
	_dome(end,Vector3(.031,.043,.031),RED,0,.66)
	return bake()
