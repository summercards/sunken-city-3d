extends Node3D
## Surface walker. The site supplies local +Y (out of the surface) and +Z (initial
## heading). Only the visual moves. Catching uses the same mid-body point.
const COUNT := 15
const MIDDLE := 7
const SPACING := .058
const RADIUS := .43
const FEELERS := COUNT + 2 * (COUNT - 2)
const GOLD := "ffc253"
const CREAM := "fff3b0"
const CORAL := "ff7757"

class Batch extends SurfaceTool:
	var cursor := 0

static var _model: ArrayMesh
var _visual := Node3D.new()
var _rig := Skeleton3D.new()
var _clock := 0.0
var _travel := 0.0
var _phase := 0.0
var _spine := PackedVector3Array()


func _init() -> void:
	_visual.name = "Visual"
	add_child(_visual)
	_rig.name = "BristleRig"
	_visual.add_child(_rig)
	var skin := Skin.new()
	for bone in FEELERS + 2:
		_rig.add_bone("Ring%d" % bone)
		var origin := _rest(bone)
		_rig.set_bone_rest(bone,Transform3D(Basis.IDENTITY,origin))
		skin.add_bind(bone,Transform3D(Basis.IDENTITY,-origin))
	_rig.reset_bone_poses()
	if _model == null: _model = _build()
	var animal := MeshInstance3D.new()
	animal.name = "CoralBristleWorm"
	animal.mesh = _model
	animal.skin = skin
	animal.skeleton = NodePath("../BristleRig")
	animal.custom_aabb = AABB(Vector3(-.85,-.03,-.85),Vector3(1.7,.55,1.7))
	_visual.add_child(animal)
	_spine.resize(COUNT)


func _ready() -> void:
	var offset := float(hash(str(get_meta("material_key",name))) % 997) / 997.0
	_clock = offset * 5.6
	_phase = offset * TAU
	_process(0.0)


func pickup_position() -> Vector3:
	return _visual.to_global(Vector3.UP * .068)


# Positions follow a short winding trail rather than rotating a rigid body.
# Local y stays zero at the belly. Only the neck lifts to sample the water.
func _process(delta: float) -> void:
	_clock += delta
	var beat := fposmod(_clock,5.6)
	var pause := smoothstep(3.75,4.35,beat) * (1.0-smoothstep(5.0,5.6,beat))
	var pace := 1.0-pause
	_travel += delta * pace * (.164+.023*sin(_clock*2.9))
	var gait := _travel * 41.0 + _phase
	for i in COUNT:
		var s := _travel + (MIDDLE-i)*SPACING + .006*sin(gait-i*.67)
		var angle := s / RADIUS
		var bend := .026*sin(gait*.49-i*.48) + .013*sin(3*angle+_phase)
		_spine[i] = Vector3(cos(angle),0,sin(angle)) * (RADIUS+bend)
	_visual.position = _spine[MIDDLE]
	for i in COUNT:
		var tangent := _spine[maxi(i-1,0)] - _spine[mini(i+1,COUNT-1)]
		var frame := Basis(Vector3.UP,atan2(tangent.x,tangent.z))
		var at := _spine[i] - _visual.position
		if i < 3:
			var lift := (1.0-i*.35) * pause
			at.y += lift*.063
			frame = frame * Basis(Vector3.UP,lift*.33*sin(_clock*4.2)) * Basis(Vector3.RIGHT,-lift*.34)
		var pose := Transform3D(frame,at)
		_rig.set_bone_pose(i,pose)
		if i == 0:
			for pair in 2:
				var side := pair*2-1
				var twitch := sin(_clock*4.4+side) * (.12+.13*pause)
				var swivel := Basis(Vector3.FORWARD,.34*side+twitch) * Basis(Vector3.RIGHT,.44+.13*cos(_clock*3+side))
				_rig.set_bone_pose(FEELERS+pair,pose * Transform3D(swivel,Vector3(.049*side,.161,.035)))
		elif i < COUNT-1:
			# Paired parapodia stroke in opposite phases. The return stroke
			# lifts the toes while the other side stays planted.
			for pair in 2:
				var side := pair*2-1
				var step := gait-i*.72+PI*pair
				var reach := Vector3(_width(i)*.69*side,.016+pace*.017*maxf(0.0,cos(step)),0)
				var paddle := Basis(Vector3.UP,side*(.32-.48*pace*sin(step)))
				_rig.set_bone_pose(_foot(i,pair),pose * Transform3D(paddle,reach))


static func _width(i: int) -> float:
	return .028 + .068*smoothstep(0,9,COUNT-1-i)


static func _foot(segment: int, pair: int) -> int:
	return COUNT + (segment-1)*2 + pair


static func _rest(bone: int) -> Vector3:
	if bone >= FEELERS:
		return _rest(0) + Vector3((1 if bone==FEELERS+1 else -1)*.049,.161,.035)
	if bone >= COUNT:
		var i := 1 + ((bone-COUNT) >> 1)
		return _rest(i) + Vector3(_width(i)*.69*((bone-COUNT)%2*2-1),.016,0)
	return Vector3(0,0,(MIDDLE-bone)*SPACING)


# One shared skinned surface. Pigment, foot pads, gills and eyes use vertex
# colours. Their animation updates the bones without rebuilding any geometry.
static func _build() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1
	sphere.height = 2
	sphere.radial_segments = 9
	sphere.rings = 4
	var small := sphere.get_mesh_arrays()
	sphere.radial_segments = 16
	sphere.rings = 9
	var large := sphere.get_mesh_arrays()
	var mesh := Batch.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,COUNT):
		var r := _width(i)
		var shell := Vector3(0,.76*r,0)
		# Broad coral mantle, cream saddle bands and a tapered tail.
		var pigment := "ffad57" if i%4==1 else ("f36450" if i%2==0 else CORAL)
		_part(mesh,large,i,shell,Vector3(r,.76*r,.06),pigment)
		if i%4 == 1:
			_part(mesh,large,i,shell,Vector3(r*1.02,.79*r,.024),CREAM)
		if i == COUNT-1: continue
		for pair in 2:
			var side := pair*2-1
			var bone := _foot(i,pair)
			var length := .22*r+.025
			_part(mesh,small,bone,Vector3(length*.66*side,.008,0),Vector3(length,.023,.024),GOLD)
			_part(mesh,small,bone,Vector3(length*1.53*side,0,0),Vector3(.024,.014,.013),CREAM)
			if i%4 != 1:
				_part(mesh,small,i,Vector3(.52*side,1.39,0)*r,Vector3(.16,.105,.15)*r,"fff3cd")
			if i in [4,6,8,10,12]:
				var fan := Basis(Vector3.FORWARD,side*.52) * Basis(Vector3.RIGHT,-.51)
				var gill := Vector3(.77*side,1.53,-.12)*r
				_part(mesh,small,i,gill,Vector3(.18,.55,.21)*r,"54caba",fan)
				_part(mesh,small,i,gill+fan.y*r*.41,Vector3(.16,.23,.17)*r,"bbffe0",fan)
	_part(mesh,large,0,Vector3(0,.097,.014),Vector3(.126,.097,.112),CORAL)
	_part(mesh,large,0,Vector3(0,.066,.067),Vector3(.094,.05,.064),"ffba78")
	for pair in 2:
		var side := pair*2-1
		var eye := Vector3(side*.072,.13,.094)
		_part(mesh,large,0,eye,Vector3(.027,.033,.026),"2f2542")
		_part(mesh,small,0,eye+Vector3(-.005,.014,.02),Vector3.ONE*.01,"fffdef")
		_part(mesh,small,0,Vector3(side*.091,.085,.088),Vector3(.018,.011,.01),"e44950")
		_part(mesh,small,FEELERS+pair,Vector3(0,.064,0),Vector3(.015,.078,.015),GOLD)
		_part(mesh,large,FEELERS+pair,Vector3(0,.132,0),Vector3(.027,.035,.027),CREAM)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .56
	mesh.set_material(mat)
	return mesh.commit()


static func _part(mesh: Batch, src: Array, bone: int, center: Vector3, radii: Vector3, tint: String, rot := Basis.IDENTITY) -> void:
	var color := Color(tint).srgb_to_linear()
	var offset := mesh.cursor
	var pivot := _rest(bone) + center
	mesh.set_bones(PackedInt32Array([bone,0,0,0]))
	mesh.set_weights(PackedFloat32Array([1.0,0,0,0]))
	for point: Vector3 in src[Mesh.ARRAY_VERTEX]:
		mesh.set_color(color)
		mesh.set_normal(rot * (point / radii).normalized())
		mesh.add_vertex(pivot + rot * (point * radii))
		mesh.cursor += 1
	for index in src[Mesh.ARRAY_INDEX]:
		mesh.add_index(offset+index)
