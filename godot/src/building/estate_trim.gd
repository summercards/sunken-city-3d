extends RefCounted
## The painted joinery sits under Model, so it follows the same cutaway,
## placement and disposal as its bay. Each variant is a single indexed mesh.
static var _parts: Dictionary = {}

static func dress(model: Node3D, row: Dictionary) -> void:
	if model.has_node("EstateTrim"): return
	var kind: String = row.get("kind", "")
	var section: String = row.get("estate", "")
	var upper := float(row.get("py", 0)) > 3.0
	var variant := ""
	if section == "outside" and kind in ["window_wall_5m", "wall_5m", "door_frame_5m"]:
		variant = kind + ("_upper" if upper else "_lower")
	elif section in ["gable", "chimney"] and kind == "roof_slope_5x5":
		variant = section
	elif section in ["sun_rug","tide_rug"] and kind=="platform_5x5":
		variant=section
	elif section == "terrace" and kind == "railing_5m":
		variant = section
	else:
		return
	if not _parts.has(variant):
		var builder := Joinery.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		match section:
			"outside": builder.facade(kind, upper)
			"terrace": builder.bunting()
			"sun_rug","tide_rug": builder.rug(section=="tide_rug")
			_: builder.roof(section == "chimney")
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = 0.69
		builder.set_material(paint)
		builder.index()
		_parts[variant] = builder.commit()
	var detail := MeshInstance3D.new()
	detail.name = "EstateTrim"
	detail.mesh = _parts[variant]
	model.add_child(detail)

class Joinery extends SurfaceTool:
	const BLUE := Color("306176")
	const DARK := Color("224655")
	const SURF := Color("529399")
	const MILK := Color("ffedc9")
	const HONEY := Color("e0a053")
	const POT := Color("b94a37")
	const BRICK := Color("df7350")
	const SOIL := Color("603e34")
	const LEAF := Color("579663")
	const LIME := Color("9aba5f")
	const SUN := Color("ffbd46")
	const SKY := Color("a5d9d6")
	const BOTH := [-1.0, 1.0]

	func tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
		set_normal((b-a).cross(c-a).normalized())
		set_color(tint)
		add_vertex(a)
		add_vertex(c)
		add_vertex(b)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
		tri(a,b,c,tint)
		tri(a,c,d,tint)

	func block(at: Vector3, size: Vector3, tint: Color, axes := Basis.IDENTITY) -> void:
		var x:=axes.x*size.x*0.5
		var y:=axes.y*size.y*0.5
		var z:=axes.z*size.z*0.5
		for side: float in BOTH:
			var p:=at+z*side
			quad(p-x*side-y,p+x*side-y,p+x*side+y,p-x*side+y,tint)
			p=at+y*side
			quad(p-x-z*side,p-x+z*side,p+x+z*side,p+x-z*side,tint)
			p=at+x*side
			quad(p-y*side-z,p+y*side-z,p+y*side+z,p-y*side+z,tint)

	func beam(a: Vector3,b: Vector3,width: float,depth: float,tint: Color) -> void:
		var span:=b-a
		var u:=span.normalized()
		var v:=Vector3.BACK.cross(u).normalized()
		block((a+b)*0.5,Vector3(span.length(),width,depth),tint,Basis(u,v,Vector3.BACK))

	func disc(at: Vector3, radius: float, depth: float, tint: Color, sides:=16) -> void:
		var back:=Vector3.FORWARD*depth
		for i in sides:
			var angle:=TAU*i/sides
			var first:=at+Vector3(cos(angle),sin(angle),0)*radius
			var second:=at+Vector3(cos(angle+TAU/sides),sin(angle+TAU/sides),0)*radius
			tri(at,first,second,tint)
			quad(first,first+back,second+back,second,tint)

	func port(at: Vector3, radius: float) -> void:
		disc(at,radius,0.085,DARK,24)
		disc(at+Vector3.BACK*0.035,radius*0.93,0.04,HONEY,24)
		disc(at+Vector3.BACK*0.052,radius*0.76,0.02,BLUE,24)
		disc(at+Vector3.BACK*0.064,radius*0.67,0.016,SKY,24)
		block(at+Vector3.BACK*0.078,Vector3(1.42*radius,0.055,0.04),MILK)
		block(at+Vector3.BACK*0.081,Vector3(0.055,1.42*radius,0.04),MILK)

	## Existing wall faces finish at +0.10. Leave the door, panes, awning
	## and hanging vines clear; only cover the solid boards outside them.
	func facade(kind: String, upper: bool) -> void:
		var door:=kind=="door_frame_5m"
		var window:=kind=="window_wall_5m"
		var edge:=0.925 if door else (1.4 if window else 0.0)
		var top:=3.1 if door else 3.6
		var siding:=Color("f9dcaa") if upper else Color("9cc4bb")
		for i in 15:
			var y:=0.17+i*0.338
			var paint:=siding.lightened(0.045*(i%3))
			# Cladding and skirting stop behind the casing, never on its reveal.
			var gap:=0.0 if (window and y+0.16<1.25) or y-0.16>top or edge==0.0 else edge+0.10
			if gap==0.0:
				block(Vector3(0,y,0.102),Vector3(4.97,0.327,0.034),paint)
			else:
				for side: float in BOTH:
					block(Vector3(side*(2.49+gap)*0.5,y,0.102),Vector3(2.49-gap,0.327,0.034),paint)
		block(Vector3(0,4.88,0.14),Vector3(5,0.34,0.15),BLUE)
		block(Vector3(0,4.72,0.21),Vector3(5,0.085,0.105),MILK)
		block(Vector3(0,5.04,0.18),Vector3(5,0.08,0.16),HONEY)
		for side: float in BOTH:
			var foot:=edge+0.10 if door else 0.0
			block(Vector3(side*(2.5+foot)*0.5,0.18,0.14),Vector3(2.5-foot,0.34,0.10),BLUE)
			block(Vector3(side*(2.5+foot)*0.5,0.39,0.15),Vector3(2.5-foot,0.08,0.11),MILK)
			block(Vector3(2.37*side,2.53,0.148),Vector3(0.225,5.045,0.185),DARK)
			block(Vector3(2.37*side,2.52,0.25),Vector3(0.155,4.94,0.038),MILK)
			beam(Vector3(2.35*side,3.97,0.17),Vector3(1.65*side,4.76,0.17),0.15,0.095,BLUE)
			if door or window:
				var low:=1.20 if window else 0.012
				block(Vector3(side*(edge+0.09),(top+low)*0.5,0.157),Vector3(0.16,top-low,0.14),BLUE)
				block(Vector3(side*(edge+0.053),(top+low)*0.5,0.235),Vector3(0.065,top-low,0.05),MILK)
			else:
				beam(Vector3(side*2.34,0.54,0.16),Vector3(side*1.06,1.82,0.16),0.17,0.1,SURF)
		if door or window:
			block(Vector3(0,top+0.09,0.145),Vector3(edge*2+0.34,0.15,0.105),BLUE)
		if window:
			block(Vector3(0,2.42,0.116),Vector3(2.80,0.081,0.066),MILK)
			block(Vector3(0,2.42,0.12),Vector3(0.075,2.35,0.07),MILK)
			block(Vector3(0,1.2,0.2),Vector3(3.26,0.14,0.27),BLUE)
			flowerbox(upper)
		elif door:
			port(Vector3(0,4.23,0.20),0.34)
		else:
			port(Vector3(0,2.98,0.20),0.88)

	func flowerbox(upper: bool) -> void:
		for side: float in BOTH:
			block(Vector3(side*0.91,0.81,0.28),Vector3(0.14,0.65,0.27),BLUE)
		block(Vector3(0,0.92,0.42),Vector3(2.78,0.33,0.48),POT)
		block(Vector3(0,1.09,0.42),Vector3(2.92,0.11,0.55),BRICK)
		block(Vector3(0,1.15,0.46),Vector3(2.65,0.03,0.38),SOIL)
		for i in 7:
			var x:=(i-3)*0.376
			var stem:=Vector3(x,1.12,0.50)
			var bud:=Vector3(x+0.034*sin(i*9.0),1.34+0.10*sin(i*4.3),0.55)
			beam(stem,bud,0.045,0.05,LEAF)
			for side: float in BOTH:
				var tip:=stem+Vector3(side*0.175,0.18+0.08*side*sin(i*1.7),0.07)
				beam(stem,tip,0.12,0.10,LIME if side==1 else LEAF)
			var hue:=MILK if (i%2==0) else (SUN if upper else Color("fd7f79"))
			for j in 5:
				var angle:=j*TAU/5
				disc(bud+Vector3(cos(angle)*0.086,sin(angle)*0.086,0.07+0.002*j),0.067,0.045,hue,6)
			disc(bud+Vector3.BACK*0.101,0.058,0.05,HONEY,8)

	## High edge is local -Z. Two opposing rows meet at the ridge. Individual
	## tiles overlap their lower neighbour and throw a slim scalloped shadow.
	func roof(chimney: bool) -> void:
		var pitch:=atan(0.36)
		var tilt:=Basis(Vector3.RIGHT,pitch)
		block(Vector3(0,1.067,0.12),Vector3(4.996,0.14,5.61),DARK,tilt)
		for side: float in BOTH:
			var x:=side*2.491
			var a:=Vector3(x,0.0,-2.5)
			var b:=Vector3(x,0.0,2.5)
			var c:=Vector3(x,0.2,2.5)
			var d:=Vector3(x,2.0,-2.5)
			if side>0: quad(a,d,c,b,MILK)
			else: quad(a,b,c,d,MILK)
			block(Vector3(side*2.447,1.05,0.13),Vector3(0.10,0.24,5.62),MILK,tilt)
		block(Vector3(0,0.127,2.73),Vector3(4.999,0.235,0.135),MILK)
		block(Vector3(0,0.24,2.79),Vector3(4.999,0.086,0.085),SURF)
		for line in 10:
			var z:=-2.50+line*0.524
			var shift:=0.25 if line%2 else 0.0
			for column in range(-1,10):
				var left:=maxf(-2.493,-2.5+column*0.5+shift+0.008)
				var right:=minf(2.493,-2.5+(column+1)*0.5+shift-0.008)
				if right-left<0.1: continue
				var paint: Color=[Color("377da0"),Color("337397"),Color("438aaa"),Color("3a87a0"),Color("357a93")][posmod(column*column+line*7-column*line,5)]
				var top:=2.13-0.36*(z+2.5)
				var base:=top-0.146
				var p:=Vector3(left,top,z)
				var q:=Vector3(right,top,z)
				var r:=Vector3(right,base,z+0.535)
				var s:=Vector3(left,base,z+0.535)
				var tip:=Vector3((right+left)*0.5,base-0.029,z+0.64)
				quad(p,s,r,q,paint)
				tri(s,tip,r,paint)
				var drop:=Vector3.DOWN*0.061
				quad(s,s+drop,tip+drop,tip,BLUE)
				quad(tip,tip+drop,r+drop,r,BLUE)
				quad(p,p+drop,s+drop,s,BLUE)
				quad(r,r+drop,q+drop,q,BLUE)
		block(Vector3(0,2.13,-2.40),Vector3(5.0,0.15,0.2),DARK)
		block(Vector3(0,2.20,-2.415),Vector3(5.0,0.065,0.17),SURF)
		if chimney:
			hearth()
		else:
			dormer()

	func dormer() -> void:
		var z:=1.67
		block(Vector3(0,1.14,0.583),Vector3(1.63,1.06,2.16),MILK)
		tri(Vector3(-0.815,1.665,z),Vector3(0.815,1.665,z),Vector3(0,2.37,z),MILK)
		tri(Vector3(0.815,1.665,-0.497),Vector3(-0.815,1.665,-0.497),Vector3(0,2.37,-0.497),MILK)
		for side: float in BOTH:
			var slope:=Basis(Vector3.BACK,-side*0.687)
			block(Vector3(side*0.515,1.988,0.57),Vector3(1.34,0.131,2.56),POT,slope)
			for band in 4:
				block(Vector3(side*0.526,2.048,1.70-0.62*band),Vector3(1.326,0.052,0.065),BRICK,slope)
			block(Vector3(side*0.514,1.955,1.879),Vector3(1.35,0.12,0.103),MILK,slope)
		block(Vector3(0,2.411,0.57),Vector3(0.137,0.145,2.71),BRICK)
		block(Vector3(0,0.998,1.72),Vector3(1.88,0.13,0.219),HONEY)
		port(Vector3(0,1.535,1.71),0.458)

	func hearth() -> void:
		var x:=-0.58
		var z:=-0.4
		block(Vector3(x,1.98,z),Vector3(0.765,1.67,0.721),MILK)
		for line in 7:
			var y:=1.56+line*0.19
			for col in 2:
				var offset:=(col-0.5)*0.375
				block(Vector3(x+offset,y,z+0.36),Vector3(0.35,0.168,0.026),BRICK if (line+col)%3 else POT)
				block(Vector3(x+offset,y,z-0.36),Vector3(0.35,0.168,0.026),POT if (line+col)%3 else BRICK)
		block(Vector3(x,2.83,z),Vector3(0.98,0.145,0.947),POT)
		block(Vector3(x,2.943,z),Vector3(0.899,0.089,0.877),MILK)
		block(Vector3(x,2.99,z),Vector3(0.65,0.07,0.636),SOIL)
		for side: float in BOTH:
			block(Vector3(x+side*0.176,3.196,z),Vector3(0.255,0.415,0.425),BRICK)
			block(Vector3(x+side*0.176,3.38,z),Vector3(0.302,0.135,0.49),POT)
			block(Vector3(x+side*0.176,3.45,z),Vector3(0.195,0.02,0.317),SOIL)

	func bunting() -> void:
		block(Vector3(0,1.102,0),Vector3(4.992,0.087,0.238),BLUE)
		for side: float in BOTH:
			block(Vector3(side*2.42,1.375,0),Vector3(0.123,0.85,0.133),MILK)
			block(Vector3(side*2.42,1.797,0),Vector3(0.168,0.13,0.179),HONEY)
		for i in 9:
			var x:=-2.42+i*(4.84/9.0)
			var end:=x+4.84/9.0
			var a:=Vector3(x,1.256+0.074*x*x,0.15)
			var b:=Vector3(end,1.256+0.074*end*end,0.15)
			beam(a,b,0.029,0.043,SOIL)
			var left:=a.lerp(b,0.14)
			var right:=a.lerp(b,0.86)
			var tip:=(a+b)*0.5+Vector3(0.067,-0.422,0.097)
			var tint: Color=[POT,MILK,SUN,SURF][i%4]
			tri(left,tip,right,tint)
			tri(right,tip,left,tint)

	## A woven floor mat, inset within its own 5 m bay.
	func rug(tide: bool) -> void:
		var dye:=BLUE if tide else POT
		var light:=SURF if tide else BRICK
		block(Vector3(0,0.017,0.24),Vector3(3.84,0.026,3.45),dye)
		for side: float in BOTH:
			block(Vector3(0,0.034,0.24+1.52*side),Vector3(3.55,0.008,0.09),MILK)
			block(Vector3(1.75*side,0.034,0.24),Vector3(0.1,0.008,3.0),MILK)
			for i in 13:
				block(Vector3((i-6)*0.25,0.036,0.24+1.24*side),Vector3(0.18,0.012,0.18),HONEY if i%2 else MILK,Basis(Vector3.UP,PI/4))
			for i in 24:
				block(Vector3((i-11.5)*0.15,0.015,0.24+1.8*side),Vector3(0.08,0.02,0.16),MILK)
		for i in 9:
			block(Vector3(0,0.035,0.24+(i-4)*0.22),Vector3(3.36,0.009,0.19),light if i%2 else dye)
