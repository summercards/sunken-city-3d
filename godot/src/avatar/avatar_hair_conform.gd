extends RefCounted
## Conform imported hair to the skull.
##
## The imported styles were authored on a rounder head than this project's
## skull, so the fitted seat only touches at a few points and balloons
## everywhere else: measured thickness runs from q = 1.00 at the closest point
## up to 2.25 at the far side, and the open shells show their insides through
## hems that hang off the head. That is what reads as a helmet.
##
## The fix is a smooth displacement field computed here, once per style, and
## applied in the vertex shader. Nothing is baked into the source GLB: the
## runtime mesh still carries the exported vertex positions (the source digest
## keeps proving it), and the displacement rides along in two spare UV channels.
## Undoing the conform is deleting one line in the shader.
##
## Three rules keep the styles recognisable while they stop floating:
##   - only the smooth envelope moves. Each vertex keeps its offset from a
##     Laplacian-smoothed copy of the mesh, so spikes, braid segments and bun
##     shapes travel with the bulk instead of being flattened.
##   - the hem is pulled in harder than the body, which closes the open shells
##     against the head instead of leaving a visible rim.
##   - nothing below the neck line is touched. A braid that hangs past the skull
##     is not floating hair; pulling it radially would drag it into the head.
##
## Every vertex is guarded afterwards: none may end up inside the skull, none
## may be pushed into either eye band, and none may cross the face-clearance
## line the fitted seat already solved for. Where the guards cannot all be met
## at once, the vertex falls back to its fitted seat, which is known good.
const Models = preload("res://src/avatar/avatar_hair_models.gd")

const SKULL := Vector3(0.258, 0.25, 0.253)

## Laplacian passes used to separate the bulk envelope from the detail.
const SMOOTH_PASSES := 24
## Fraction of the envelope thickness that survives. Lower hugs harder.
const BULK_KEEP := 0.34
## Fraction of thickness left at the hem itself, so the shell closes on the head.
const HEM_KEEP := 0.04
## How far from the hem the stronger pull fades out, in head-space metres.
const HEM_REACH := 0.16
## The head is not only an ellipsoid: `avatar_visual.gd` places a skin blob for
## each ear at these centres and radii, in AvatarHead metres. The fitted seat put
## the hair outside the ears, so they were covered. Pulling the shell in to the
## skull then let both ears poke through it, and the visible hair edge around each
## one reads as a dark wedge stuck to the cheek. The conform therefore treats the
## ears as part of the head: hair may hug them but may not sink into them.
const EARS := [Vector3(0.249, -0.016, 0.0), Vector3(-0.249, -0.016, 0.0)]
const EAR_RADII := Vector3(0.044, 0.062, 0.042)
const EAR_CLEARANCE := 1.06

## No vertex may end up closer to the skull than this, in skull-normalised units.
##
## This matches the hull contract the fitted seat was solved against (q^2 >= 0.97,
## so q >= 0.9849), not a stricter round number. A stricter floor fights the seat
## itself: the seat already carries vertices at q = 0.985-0.999, so holding them
## there while their neighbours move is exactly the gradient that folds a face.
const Q_FLOOR := 0.9851
## Extra clearance kept around both eye bands, in head-space metres.
const EYE_MARGIN := 0.005
## Below this height the conform fades out: a braid hanging past the skull is not
## floating hair, and a radial pull there would drag it into the head.
const NECK_FADE_LO := -0.30
const NECK_FADE_HI := -0.12
## Above this radius the conform fades out, so bun tops, spike tips and the
## tufts that stick out past the crown keep their authored silhouette. The fade
## starts early on purpose: the styles carry locks that stand off the skull by
## design, and pulling those in flattens them into flat sheets that read as a
## flap torn off the head — `side_part` showed exactly that at the back of the
## crown once the fade began as late as q = 2.30.
const FAR_FADE_LO := 1.55
const FAR_FADE_HI := 2.40
## A loose component (bun, braid tail) rides on the shell it sits on: it takes
## the average displacement of the shell patch it touches and moves as a rigid
## body, so it keeps its shape and stays attached. Radius of that patch, in
## head-space metres.
const RIGID_PATCH := 0.09

## Smoothing applied to the displacement field before it is used.
##
## A raw per-vertex field has a steep gradient wherever the hem pull meets the
## bulk pull, and a steep gradient folds faces: one corner moves and its
## neighbours do not, the face flips, and with cull_disabled the backside renders
## as a dark wedge lying on the skin. Smoothing the offsets — not the mesh —
## keeps neighbours travelling together, which cannot fold a face.
const OFFSET_SMOOTH_PASSES := 6
const OFFSET_SMOOTH_RATE := 0.55

## The guards and the fold repair alternate until neither disturbs the other.
## Each round constrains, then damps whatever is still folded; damping only ever
## shrinks the move, so the two converge instead of chasing each other.
const CONSTRAINT_ROUNDS := 200
const FOLD_DAMP := 0.5
## Rounds of the final settle, where a corner that still folds gives its whole
## displacement back. The base mesh has no folds, so this always terminates.
const SETTLE_ROUNDS := 12
## Below this area/(longest edge)^2 a triangle is a sliver: its normal is
## numerically unstable and its sign says nothing about folding.
const SLIVER_THINNESS := 0.02

static var _deltas: Dictionary = {}
static var _meshes: Dictionary = {}

## Per-vertex displacement in model space, aligned with the source mesh.
static func deltas(style: String) -> PackedVector3Array:
	if _deltas.has(style):
		return _deltas[style]
	var result := _solve(style)
	_deltas[style] = result
	return result

## The source mesh with the displacement carried in UV / UV2. Positions,
## normals and indices are copied verbatim, so every topology and digest
## assertion still describes the imported geometry.
static func mesh_for(style: String) -> Mesh:
	if _meshes.has(style):
		return _meshes[style]
	var source: Mesh = Models.mesh_for(style)
	if source == null:
		return null
	var data: Array = source.surface_get_arrays(0)
	var offset := deltas(style)
	var count: int = (data[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	uv.resize(count)
	uv2.resize(count)
	for i in count:
		uv[i] = Vector2(offset[i].x, offset[i].y)
		uv2[i] = Vector2(offset[i].z, 0.0)
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TEX_UV2] = uv2
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	_meshes[style] = result
	return result

## Head-space positions after the conform, for probes and tests.
static func conformed(style: String) -> PackedVector3Array:
	var entry: Dictionary = Models.fit()[style]
	var source: Mesh = Models.mesh_for(style)
	var seat: Transform3D = Models.seat_for(entry)
	var vertices: PackedVector3Array = source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var offset := deltas(style)
	var result := PackedVector3Array()
	for i in vertices.size():
		result.append(seat * (vertices[i] + offset[i]))
	return result

## Head-space triangle centroids after the conform. A triangle whose three
## corners clear the skull can still dip inside it, so the guards are checked
## on centroids too.
static func conformed_centroids(style: String) -> PackedVector3Array:
	var entry: Dictionary = Models.fit()[style]
	var source: Mesh = Models.mesh_for(style)
	var seat: Transform3D = Models.seat_for(entry)
	var data: Array = source.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var offset := deltas(style)
	var result := PackedVector3Array()
	for i in range(0, indices.size(), 3):
		var a := seat * (vertices[indices[i]] + offset[indices[i]])
		var b := seat * (vertices[indices[i + 1]] + offset[indices[i + 1]])
		var c := seat * (vertices[indices[i + 2]] + offset[indices[i + 2]])
		result.append((a + b + c) / 3.0)
	return result

static func _solve(style: String) -> PackedVector3Array:
	var entry: Dictionary = Models.fit()[style]
	var source: Mesh = Models.mesh_for(style)
	var result := PackedVector3Array()
	if source == null:
		return result
	var seat: Transform3D = Models.seat_for(entry)
	var to_model: Basis = seat.basis.inverse()
	var data: Array = source.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var count := vertices.size()
	var head := PackedVector3Array()
	head.resize(count)
	for i in count:
		head[i] = seat * vertices[i]
	# The fitted seat is the reference both for the fold test and for the guards:
	# every legal fallback is a point on the segment from here to the target.
	var base := head.duplicate()

	# Adjacency plus the hem, found from edges used by exactly one triangle.
	var adjacency: Array = []
	adjacency.resize(count)
	for i in count:
		adjacency[i] = PackedInt32Array()
	var edges := {}
	for i in range(0, indices.size(), 3):
		for j in 3:
			var a := indices[i + j]
			var b := indices[i + (j + 1) % 3]
			adjacency[a].append(b)
			adjacency[b].append(a)
			var key := Vector2i(mini(a, b), maxi(a, b))
			edges[key] = int(edges.get(key, 0)) + 1
	# Distance from the hem along the surface, so the stronger pull follows the
	# rim rather than cutting straight through the shell.
	var distance := PackedFloat32Array()
	distance.resize(count)
	distance.fill(INF)
	for key in edges:
		if int(edges[key]) == 1:
			distance[key.x] = 0.0
			distance[key.y] = 0.0
	var changed := true
	while changed:
		changed = false
		for key: Vector2i in edges:
			var a: int = key.x
			var b: int = key.y
			var length: float = head[a].distance_to(head[b])
			if distance[b] + length < distance[a] - 1e-7:
				distance[a] = distance[b] + length
				changed = true
			if distance[a] + length < distance[b] - 1e-7:
				distance[b] = distance[a] + length
				changed = true

	# Connected components. The largest is the scalp shell; the rest are buns
	# and braid tails, which are authored features and must keep their shape.
	var label := PackedInt32Array()
	label.resize(count)
	label.fill(-1)
	var sizes: Array[int] = []
	for start in count:
		if label[start] != -1:
			continue
		var component := sizes.size()
		sizes.append(0)
		var pending := [start]
		label[start] = component
		while not pending.is_empty():
			var vertex: int = pending.pop_back()
			sizes[component] += 1
			for neighbour: int in adjacency[vertex]:
				if label[neighbour] == -1:
					label[neighbour] = component
					pending.append(neighbour)
	var shell := 0
	for c in sizes.size():
		if sizes[c] > sizes[shell]:
			shell = c

	# Smoothed envelope: the bulk, without the locks. Only the shell is
	# smoothed: an isolated bun smooths to itself, so shrinking its envelope
	# would shrink the bun and squash the very feature that makes the style.
	var envelope := head.duplicate()
	for _pass in SMOOTH_PASSES:
		var next := PackedVector3Array()
		next.resize(count)
		for i in count:
			var neighbours: PackedInt32Array = adjacency[i]
			if neighbours.is_empty() or label[i] != shell:
				next[i] = envelope[i]
				continue
			var total := Vector3.ZERO
			for j in neighbours:
				total += envelope[j]
			next[i] = envelope[i].lerp(total / neighbours.size(), 0.5)
		envelope = next

	# Shell vertices first: the bulk hugs the skull, the hem closes.
	var moved_all := PackedVector3Array()
	moved_all.resize(count)
	for i in count:
		var p := head[i]
		var moved := p
		if label[i] == shell:
			var bulk := envelope[i]
			var bulk_q := _q(bulk)
			if bulk_q > 1e-6:
				var target_q := 1.0 + (bulk_q - 1.0) * BULK_KEEP
				# The envelope moves radially; the vertex keeps its offset from it.
				moved = bulk * (target_q / bulk_q) + (p - bulk)
			# The hem is pulled in harder, which closes the open shells.
			var hem := 1.0 - smoothstep(0.0, HEM_REACH, distance[i])
			if hem > 0.0:
				var q := _q(moved)
				if q > 1e-6:
					var keep := lerpf(1.0, HEM_KEEP, hem)
					moved = moved * ((1.0 + (q - 1.0) * keep) / q)
		moved_all[i] = moved

	# A loose component (bun, braid tail) rides on the shell it sits on: it
	# takes the average displacement of the shell vertices nearest to it and
	# moves as a rigid body, so it keeps its shape and stays attached. Pulling
	# it to the skull instead would sink it inside the shell that surrounds it.
	for c in sizes.size():
		if c == shell:
			continue
		var nearest_shell := -1
		var nearest_gap := INF
		for i in count:
			if label[i] != c:
				continue
			for j in count:
				if label[j] != shell:
					continue
				var gap := head[i].distance_squared_to(head[j])
				if gap < nearest_gap:
					nearest_gap = gap
					nearest_shell = j
		if nearest_shell < 0:
			continue
		# Average the displacement of the shell patch around that contact point.
		var contact := head[nearest_shell]
		var total := Vector3.ZERO
		var members := 0
		for j in count:
			if label[j] != shell:
				continue
			if head[j].distance_squared_to(contact) < RIGID_PATCH * RIGID_PATCH:
				total += moved_all[j] - head[j]
				members += 1
		if members == 0:
			total = moved_all[nearest_shell] - head[nearest_shell]
			members = 1
		var slide := total / members
		for i in count:
			if label[i] == c:
				moved_all[i] = head[i] + slide

	result.resize(count)
	# Displacement in head space, per vertex, so the whole tail can be checked
	# and repaired before it is converted back to model space.
	var shift := PackedVector3Array()
	shift.resize(count)
	# Per-vertex weight of the move, so the fades and the guards stay traceable.
	var weight := PackedFloat32Array()
	weight.resize(count)
	for i in count:
		var p := head[i]
		var moved := moved_all[i]
		# Fade the whole move out where it would destroy the style: below the
		# neck line, and out at the spike tips.
		var zone := smoothstep(NECK_FADE_LO, NECK_FADE_HI, p.y) \
			* (1.0 - smoothstep(FAR_FADE_LO, FAR_FADE_HI, _q(p)))
		weight[i] = zone
		shift[i] = (moved - p) * zone

	# Smooth the displacement field itself, not the mesh.
	#
	# A per-vertex field with a steep gradient folds faces: one corner moves
	# several millimetres and its neighbours move nothing, so the face flips and
	# — with cull_disabled — its backside renders as a dark wedge lying on the
	# skin. That is the artefact this pass exists to prevent. Smoothing the
	# offsets keeps neighbouring vertices travelling together, which cannot fold
	# a face however strong the pull is. Components are smoothed separately so a
	# bun never bleeds its rigid slide into the shell it sits on.
	for _pass in OFFSET_SMOOTH_PASSES:
		var next := shift.duplicate()
		for i in count:
			var neighbours: PackedInt32Array = adjacency[i]
			if neighbours.is_empty():
				continue
			var total := Vector3.ZERO
			var counted := 0
			for j in neighbours:
				if label[j] != label[i]:
					continue
				total += shift[j]
				counted += 1
			if counted == 0:
				continue
			next[i] = shift[i].lerp(total / counted, OFFSET_SMOOTH_RATE)
		shift = next

	# The guards and the fold repair fight each other if run once each: a guard
	# slides a vertex back towards the fitted seat while its neighbour keeps the
	# move, and that difference is exactly what folds a face. So the two
	# alternate, and a folded corner is repaired by matching its neighbours
	# rather than by losing its displacement — damping towards zero would fold
	# nothing but would also give back most of the hug.
	for _round in CONSTRAINT_ROUNDS:
		for i in count:
			var guarded := _guard(base[i], base[i] + shift[i])
			shift[i] = guarded - base[i]
		for i in count:
			head[i] = base[i] + shift[i]
		var folded := _folded_corners(head, base, indices)
		if folded.is_empty():
			break
		var repaired := shift.duplicate()
		for i in folded:
			var neighbours: PackedInt32Array = adjacency[i]
			var total := Vector3.ZERO
			var counted := 0
			for j in neighbours:
				if label[j] != label[i] or folded.has(j):
					continue
				total += shift[j]
				counted += 1
			if counted == 0:
				repaired[i] = shift[i] * (1.0 - FOLD_DAMP)
				continue
			repaired[i] = shift[i].lerp(total / counted, FOLD_DAMP)
		shift = repaired

	# Settle on a fold-free result. The loop above can reach a fixed point where
	# a fold survives because the guard keeps recreating it, so this finishes the
	# job: a corner that still folds gives its displacement back entirely, which
	# restores the untouched base triangle — and the base mesh has no folds. That
	# costs the hug at a handful of vertices and nothing else.
	var stubborn := {}
	for _round in SETTLE_ROUNDS:
		for i in count:
			shift[i] = _guard(base[i], base[i] + shift[i]) - base[i]
			head[i] = base[i] + shift[i]
		var folded := _folded_corners(head, base, indices)
		if folded.is_empty():
			break
		var cleared := 0
		for i in folded:
			if stubborn.has(i):
				continue
			stubborn[i] = true
			cleared += 1
		for i in folded:
			shift[i] = Vector3.ZERO
		if cleared == 0:
			break

	for i in count:
		result[i] = to_model * shift[i]
	return result

## Indices of the corners that flip a face, judged against the base geometry.
static func _folded_corners(head: PackedVector3Array, base: PackedVector3Array,
		indices: PackedInt32Array) -> Dictionary:
	var damped := {}
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var now := (head[b] - head[a]).cross(head[c] - head[a])
		if now.length_squared() < 1e-18:
			continue
		var was := (base[b] - base[a]).cross(base[c] - base[a])
		if was.length_squared() < 1e-18:
			continue
		# A sliver's normal is numerically unstable, so its sign says nothing
		# about whether the face actually folded. Judge against the triangle's
		# own scale: area / (longest edge)^2.
		var longest := maxf(base[a].distance_to(base[b]),
			maxf(base[b].distance_to(base[c]), base[c].distance_to(base[a])))
		if was.length() / maxf(1e-12, longest * longest) < SLIVER_THINNESS:
			continue
		if was.normalized().dot(now.normalized()) >= 0.0:
			continue
		# Damp the corner that moved furthest, which is what flipped the face.
		var corner := a
		var longest_shift := (head[a] - base[a]).length_squared()
		if (head[b] - base[b]).length_squared() > longest_shift:
			corner = b
			longest_shift = (head[b] - base[b]).length_squared()
		if (head[c] - base[c]).length_squared() > longest_shift:
			corner = c
		damped[corner] = true
	return damped

## Project a candidate onto the first legal position between the fitted seat
## and the conformed point. Both guards have to hold at the same time, so this
## searches the segment rather than applying them in sequence.
static func _guard(from: Vector3, to: Vector3) -> Vector3:
	if _legal(to):
		return to
	var low := 0.0
	var high := 1.0
	for _step in 14:
		var middle := (low + high) * 0.5
		if _legal(from.lerp(to, middle)):
			low = middle
		else:
			high = middle
	return from.lerp(to, low)

static func _legal(p: Vector3) -> bool:
	return _q(p) >= Q_FLOOR and not _in_eye_band(p) and _clear_of_ears(p)

## Distance to each ear blob, in units of its own radii. Below 1 the vertex is
## inside the ear; the margin keeps the hair just off its surface.
static func _clear_of_ears(p: Vector3) -> bool:
	for ear: Vector3 in EARS:
		var local := Vector3((p.x - ear.x) / EAR_RADII.x, (p.y - ear.y) / EAR_RADII.y,
			(p.z - ear.z) / EAR_RADII.z)
		if local.length() < EAR_CLEARANCE:
			return false
	return true

static func _q(p: Vector3) -> float:
	return Vector3(p.x / SKULL.x, p.y / SKULL.y, p.z / SKULL.z).length()

## Both eye bands, as the player and NPC probes define them, with a margin.
## The narrow band is anchored on the eye centres, which move with eye_spacing,
## so the whole slider range is covered rather than the default only.
static func _in_eye_band(p: Vector3) -> bool:
	if p.y <= -0.043 - EYE_MARGIN or p.y >= 0.060 + EYE_MARGIN:
		return false
	if absf(p.x) < 0.215 + EYE_MARGIN and p.z > 0.18 - EYE_MARGIN:
		return true
	var front := SKULL.z * sqrt(maxf(0.0, 1.0 - pow(p.x / SKULL.x, 2.0) - pow(p.y / SKULL.y, 2.0)))
	for step in 8:
		var spacing := lerpf(0.070, 0.105, step / 7.0)
		for side in [-1.0, 1.0]:
			if absf(p.x - side * spacing) < 0.034 + EYE_MARGIN and p.z >= front - 0.001 - EYE_MARGIN:
				return true
	return false
