extends RefCounted
## Hat and matching hair share a head-local opening. +Z is the forehead.
const SEGMENTS := 96
const SKULL := Vector3(0.258,0.25,0.253)
static var _shells := {}

static func seat(style: String, angle: float) -> float:
	# Higher at the brow, lower behind the ears. Not the bottom of the outer brim.
	match style:
		"fedora": return 0.122 + 0.022*cos(angle)
		"bucket": return 0.124 + 0.021*cos(angle)
		_: return 0.092 + 0.021*cos(angle)

static func shell(style: String) -> ArrayMesh:
	if not _shells.has(style): _shells[style] = _build(style)
	return _shells[style]

# Each row traces one meridian from the lining, around the rolled edge and
# over the crown. The inner curve follows the actual skull down to the seat.
static func _meridian(style: String, angle: float) -> Array:
	var front := cos(angle)
	var side := sin(angle)
	var y := seat(style,angle)
	var rows := []
	for t in [0.92,0.68,0.38,0.14,0.0]:
		var h := lerpf(y,SKULL.y,t)
		var r := sqrt(1.0-pow(h/SKULL.y,2))
		rows.append([SKULL.x*r+.004,SKULL.z*r+.004,h+.004,.50])
	var root := sqrt(1.0-pow(y/SKULL.y,2))
	rows.append([SKULL.x*root+.013,SKULL.z*root+.013,y,.63])
	match style:
		"fedora":
			# Dipped front, upswept sides, rolled binding, grosgrain ribbon,
			# paired front pinches and a recessed centre crease.
			var lift := .031*side*side-.013*front
			var lip := y+lift
			var pinch := exp(-pow((absf(angle)-.65)/.34,2))
			rows.append_array([
				[.269,.268,y+.22*lift-.003,.60],[.296,.304,y+.57*lift-.004,.70],
				[.316,.328,lip-.005,.74],[.322,.334,lip,.84],[.322,.334,lip+.007,.99],
				[.317,.329,lip+.012,1.0],[.309,.321,lip+.010,.92],
				[.289,.297,y+.47*lift+.011,.94],[.264,.263,y+.015,.83],
				[.258,.257,y+.021,.74],[.258,.257,y+.026,.22],
				[.254,.253,y+.064,.27],[.251,.250,y+.068,.23],
				[.249,.248,y+.071,.86],[.243-.009*pinch,.242-.010*pinch,.246+.012*front,.98],
				[.229-.023*pinch,.231-.020*pinch,.307+.012*front,1.0],
				[.213-.021*pinch,.219-.014*pinch,.337+.013*front,1.0],
				[.188-.015*pinch,.203,.349+.014*front-.019*front*front,1.0],
				[.161,.179,.350+.012*front-.026*front*front,.96],
				[.121,.157,.337+.008*front-.021*front*front,.88],
				[.078,.134,.309+.005*front,.72],[.035,.091,.301,.75]])
		"bucket":
			# The canvas flares down from the crown; raised stitching follows
			# the soft waves of the brim instead of drawing a level disk.
			var wave := .004*cos(3*angle)+.002*cos(5*angle)
			var lip := y-.040+.015*front+wave
			var seam := .003*pow(maxf(0.0,cos(6*angle+PI)),6)
			rows.append_array([
				[.272,.271,y-.005,.62],[.307,.302,lerpf(y,lip,.62)-.004,.69],
				[.332,.328,lip,.77],[.337,.333,lip+.006,.89],[.333,.329,lip+.013,1.0],
				[.326,.322,lerpf(y,lip,.86)+.013,.95],[.320,.316,lerpf(y,lip,.77)+.012,.66],[.315,.311,lerpf(y,lip,.70)+.015,.97],
				[.305,.301,lerpf(y,lip,.55)+.015,1.0],[.300,.296,lerpf(y,lip,.49)+.014,.72],
				[.295,.291,lerpf(y,lip,.43)+.016,.97],[.273,.271,y+.014,1.0],
				[.264,.263,y+.024,.86],[.262,.261,y+.032,.66],[.260,.259,y+.037,.97],
				[.250+seam,.249+seam,.238+.012*front,1.0],[.236+seam,.235+seam,.294+.006*front,.98],
				[.223,.223,.310+.006*front,.91],[.208,.209,.317+.005*front,.74],
				[.199,.200,.322+.004*front,.98],[.167,.169,.327,1.0],[.090,.092,.334,1.0]])
		"beanie":
			# Generous folded rib, gathered knit and a slight backwards slouch.
			var rib := .0028*cos(32*angle)
			var knit := .003*cos(16*angle)
			rows.append_array([
				[.272,.268,y+.001,.78],[.283+rib,.278+rib,y+.010,.95],
				[.286+rib,.281+rib,y+.025,1.0],[.281+rib,.276+rib,y+.081,1.0],
				[.277+rib,.272+rib,y+.094,.95],[.269,.264,y+.099,.85],
				[.259,.254,y+.097,.55],[.258,.253,y+.105,.74],
				[.258+knit,.254+knit,.227+.014*front,.86],
				[.239+knit,.235+knit,.267+.006*front,.90],
				[.200+knit,.198+knit,.307,.92],[.140+knit,.143+knit,.338,.94],
				[.078+knit,.083+knit,.352,.94],[.035,.037,.359,.90]])
	return rows

static func _build(style: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for j in SEGMENTS:
		var angle := TAU*j/SEGMENTS-PI
		var rows := _meridian(style,angle)
		count = rows.size()
		for i in count:
			var row: Array = rows[i]
			var tone: float = row[3]
			st.set_color(Color(tone,tone,tone))
			var shift := -.042*smoothstep(.205,.36,row[2]) if style=="beanie" and i>=5 else 0.0
			st.add_vertex(Vector3(sin(angle)*row[0],row[2],cos(angle)*row[1]+shift))
	var inside := count*SEGMENTS
	st.set_color(Color(.5,.5,.5))
	st.add_vertex(Vector3(0,.254,0))
	st.set_color(Color.WHITE)
	var top: Vector3 = {"fedora":Vector3(0,.300,0),"bucket":Vector3(0,.336,0),"beanie":Vector3(0,.36,-.042)}[style]
	st.add_vertex(top)
	for j in SEGMENTS:
		var p := j*count
		var q := ((j+1)%SEGMENTS)*count
		for index in [inside,p,q,inside+1,q+count-1,p+count-1]: st.add_index(index)
		for i in count-1:
			for index in [p+i,p+i+1,q+i,q+i,p+i+1,q+i+1]: st.add_index(index)
	st.generate_normals()
	return st.commit()
