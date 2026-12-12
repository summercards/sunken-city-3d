extends SceneTree
## 巨藻 / 苔藓丛位**试种探针**：在正式场景里临时插入候选丛，报告每丛实际种上几株。
##
## ⚠️ 为什么不能直接写进 seaweed_layout.tscn 再验收：巨藻每株都要求头顶 34 m 净空，
## 丛位选得不好时 `placed` 会悄悄停在很低的数上（被 headroom 判据筛掉），
## 而验收探针只看「每一丛 placed > 0」—— 3 株也过。写进正式布置前必须先试种。
##
## ⚠️ **留档，不删**。试种数字（9/9 ×5 + 7/9 ×1）已写进
## `docs/development/2026-12-11_kelp_and_moss.md`，并被账本 `code_paths` 引用 ——
## 删掉文件会让 `check_feature_contracts.py` 报 `missing implementation`。
## 新增丛位写进正式布置前仍要先跑它试种。

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const Weed := preload("res://src/diving/seaweed_patch.gd")

## 巨藻候选丛位（tools/_probe_kelp_sites.gd 实测：头顶净空 60 m、四周水平 ≥ 4.5 m，
## 离最近现有海草丛 ≥ 9 m，丛与丛之间 ≥ 24 m）。
const KELP_SITES := [
	Vector3(8, -22.62, -40),
	Vector3(36, -20.21, 40),
	Vector3(-28, -22.62, 32),
	Vector3(-12, -22.62, -12),
	Vector3(-52, -21.71, 4),
	Vector3(36, -20.21, -48),
]

## 苔藓直接**叠在现有丛位上**（同一片沙斑 / 同一片屋顶 / 同一面墙）——
## 苔藓贴地、草立着，两种叠在一起才读成「礁区地表 + 草丛」，而不是各占一块。
const MOSS_SAND_SITES := [
	Vector3(-8, -22.30, -64),   # NorthPlazaMeadow
	Vector3(-40, -22.30, -72),  # NorthWestMeadow
	Vector3(20, -22.53, -12),   # BaseFootingGrove
	Vector3(56, -17.69, -84),   # NorthEastGateTuft
]
const MOSS_ROOF_SITES := [
	Vector3(4, -13.43, -16),    # RoofCentre
	Vector3(-40, -1.99, -84),   # RoofNorthWest
	Vector3(16, -2.36, 12),     # RoofSouthHigh
]
const MOSS_WALL_SITES := [
	Vector3(6, -22.62, -24),    # WallCentre
	Vector3(18, -22.61, 30),    # WallSouth
	Vector3(-48, -22.61, 48),   # WallSouthWest
]


func _init() -> void:
	call_deferred("run")


func _wait_frames(count: int) -> void:
	for i in count:
		await process_frame
	for i in 6:
		await physics_frame


func _make(parent: Node, patch_name: String, site: Vector3, config: Dictionary) -> Node3D:
	var patch: Node3D = Weed.new()
	patch.name = patch_name
	patch.position = site
	for key: String in config:
		patch.set(key, config[key])
	parent.add_child(patch)
	return patch


func _report(tag: String, patch: Node3D) -> void:
	var stats: Dictionary = patch.statistics()
	var positions: PackedVector3Array = stats["plant_positions"]
	var low := INF
	var high := -INF
	for p in positions:
		low = minf(low, p.y)
		high = maxf(high, p.y)
	print("[trial] %-22s placed=%-3d 筛掉(净空)=%-4d 筛掉(沙)=%-4d 筛掉(墙)=%-5d 株位 y %.2f~%.2f"
		% [tag, int(stats["placed"]), int(stats["rejected_no_headroom"]),
		int(stats["rejected_off_sand"]) + int(stats["rejected_buried"]),
		int(stats["rejected_wall"]), low, high])


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	await _wait_frames(8)
	var layout := scene.get_node_or_null("SeaweedLayout")
	if layout == null:
		printerr("没有 SeaweedLayout")
		quit(1)
		return

	var index := 0
	for site in KELP_SITES:
		index += 1
		_make(layout, "_TrialKelp%d" % index, site, {
			"kind": 1, "radius": 7.0, "count": 9, "seed_value": 8100 + index,
			"height_min": 20.0, "height_max": 32.0, "width_ratio": 0.26,
			"forms": PackedInt32Array([0, 1, 2]), "sand_only": false, "headroom": 34.0,
			"min_spacing": 3.2,
		})
	index = 0
	for site in MOSS_SAND_SITES:
		index += 1
		_make(layout, "_TrialMossSand%d" % index, site, {
			"kind": 2, "radius": 7.0, "count": 90, "seed_value": 8200 + index,
			"height_min": 0.5, "height_max": 1.4, "width_ratio": 1.0,
			"forms": PackedInt32Array([0, 1, 2, 3]), "sand_only": true, "sand_min_depth": 2.0,
			"min_spacing": 0.55,
		})
	index = 0
	for site in MOSS_ROOF_SITES:
		index += 1
		_make(layout, "_TrialMossRoof%d" % index, site, {
			"kind": 2, "radius": 5.0, "count": 70, "seed_value": 8300 + index,
			"height_min": 0.5, "height_max": 1.3, "width_ratio": 1.0,
			"forms": PackedInt32Array([0, 1, 2, 3]), "sand_only": false,
			"require_same_level": true, "level_tolerance": 0.6, "min_spacing": 0.55,
		})
	index = 0
	for site in MOSS_WALL_SITES:
		index += 1
		_make(layout, "_TrialMossWall%d" % index, site, {
			"kind": 2, "radius": 5.5, "count": 60, "seed_value": 8400 + index,
			"height_min": 0.5, "height_max": 1.3, "width_ratio": 1.0,
			"forms": PackedInt32Array([0, 1, 2, 3]), "sand_only": false, "wall_attach": true,
			"wall_min_height": 0.4, "wall_max_height": 9.0, "min_spacing": 0.55,
		})
	await _wait_frames(30)

	for child in layout.get_children():
		var name := String(child.name)
		if name.begins_with("_Trial"):
			_report(name, child)
	quit(0)
