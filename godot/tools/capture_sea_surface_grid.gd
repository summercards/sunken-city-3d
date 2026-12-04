extends SceneTree
## Read-only scene survey. Run via scripts/run_verification.py visual-sea-surface-grid.

const MAIN := "res://scenes/main.tscn"
const OUT := "res://outputs/sea-surface-grid"
const Coordinates = preload("res://tools/design_coordinates.gd")
const CELL := Coordinates.CELL_M
const Transfer := preload("res://src/navigation/berth_transfer.gd")
const LABELS := {
	"zone1/main": "阳光房 · 主栈桥",
	"zone1/salvage": "绞盘打捞台",
	"zone2/main": "横滨铁道 · 西站台",
	"zone5/main": "制造区 · 起始码头",
	"sea_supply/main": "海上补给站 · 礼品商亭",
	"rooftop_ranch/main": "顶层牧场",
	"neon_garden_quarter/main": "霓虹花园街区",
	"rooftop_arcade/main": "屋顶街机维修铺",
	"tunnel_floor_01/tunnel_floor_01": "隧道楼层区 01",
	"tunnel_floor_03/tunnel_floor_03": "隧道楼层区 03",
	"water_building_005/main": "小镇建筑 05",
	"floating_rest_stop": "旧海上驿站",
	"water_building_001": "普通水上建筑 001",
	"tropical_flower_house": "热带花屋",
}
const COLORS := {"open": "#82e8bb", "blocked": "#ffca80", "scenery": "#d0ddfa"}
const STATUS := {"open": "可上岸", "blocked": "泊位待修或待复核", "scenery": "无泊位"}

var _scale: float
var _start: Vector2i
var _end: Vector2i

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	printerr("[sea-surface-grid] ", message)
	quit(1)

func _run() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().has("--full-world"):
		_fail("requires the real renderer and default play scope")
		return
	var main: Node = (load(MAIN) as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.set_process(false)
	main.set_physics_process(false)
	main.world_clock.paused = true
	main.weather_service.paused = true
	root.get_node("Economy").set("ticking", false)
	main.weather_service.set_weather("clear")
	var clock: Dictionary = main.world_clock.to_dict()
	clock["seconds"] = 12.0 * 3600.0
	main.world_clock.from_dict(clock)
	main.daylight_rig.apply(12.0)
	var boat: Boat = main.boat
	boat.set_process(false)
	boat.set_physics_process(false)
	var landmarks := await _survey(main, boat)
	if landmarks.is_empty() or not landmarks.any(func(row): return row.id == "zone1/main"):
		_fail("no formal home berth was loaded")
		return

	# Hide transient actors only in the capture copy. Keep the scene's real water and meshes.
	boat.hide()
	main.player.hide()
	var birds: Node3D = main.get_node_or_null("Birds")
	if birds != null:
		birds.hide()
	var extent := Rect2(Vector2.ZERO, Vector2.ZERO)
	for row in landmarks:
		extent = extent.expand(Vector2(row.x, row.z))
	extent = extent.grow(35.0)
	# Dock markers can be at the far end of long structures (e.g. rooftop ranch).
	# Fit the visible buildings as well as their markers; don't frame the surrounding seabed.
	for path in ["World/Zones", "World/SeaStructures"]:
		for child in main.get_node(path).find_children("*", "MeshInstance3D", true, false):
			var mesh_node := child as MeshInstance3D
			if mesh_node.mesh == null or not mesh_node.is_visible_in_tree():
				continue
			var box: AABB = mesh_node.global_transform * mesh_node.get_aabb()
			if box.end.y < Boat.WATER_LEVEL:
				continue
			extent = extent.merge(Rect2(box.position.x - 10, box.position.z - 10, box.size.x + 20, box.size.z + 20))
	_start = Vector2i(floor(extent.position.x / CELL), floor(extent.position.y / CELL))
	_end = Vector2i(ceil(extent.end.x / CELL), ceil(extent.end.y / CELL))
	var cells := _end - _start
	var px_per_cell := maxi(1, floori(1800.0 / maxi(cells.x, cells.y)))
	_scale = float(px_per_cell) / CELL
	var viewport := SubViewport.new()
	viewport.size = cells * px_per_cell
	viewport.world_3d = root.world_3d
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_4X
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = cells.y * CELL
	camera.far = 850.0
	viewport.add_child(camera)
	var center := Vector2(_start + _end) * CELL * 0.5
	camera.position = Vector3(center.x, 230.0, center.y)
	camera.rotation_degrees.x = -90.0  # forward = -Y; image up = -Z; right = +X
	camera.make_current()
	var nw := camera.unproject_position(Vector3(_start.x * CELL, Boat.WATER_LEVEL, _start.y * CELL))
	var se := camera.unproject_position(Vector3(_end.x * CELL, Boat.WATER_LEVEL, _end.y * CELL))
	if nw.length() > 0.1 or se.distance_to(Vector2(viewport.size)) > 0.1:
		_fail("camera-to-grid projection is not aligned: %s / %s" % [nw, se])
		return
	for frame in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != viewport.size or image.get_pixel(10, 10).a < 0.99:
		_fail("missing real viewport capture")
		return
	var png := image.save_png_to_buffer()
	var svg := FileAccess.open(OUT + ".svg", FileAccess.WRITE)
	var data := FileAccess.open(OUT + ".json", FileAccess.WRITE)
	if png.is_empty() or svg == null or data == null:
		_fail("cannot write survey artifacts")
		return
	svg.store_string(_atlas(png, viewport.size, landmarks))
	data.store_string(JSON.stringify({
		"source": MAIN, "scope": "default", "projection": "orthographic_down_negative_y",
		"water_y": Boat.WATER_LEVEL, "grid_m": CELL, "landmarks": landmarks,
		"bounds_xz_m": [_start.x * CELL, _start.y * CELL, _end.x * CELL, _end.y * CELL]
	}, "\t") + "\n")
	svg.close()
	data.close()
	print("[sea-surface-grid] %d landmarks, 0 failures" % landmarks.size())
	quit()

func _survey(main: Node, boat: Boat) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var transfer := Transfer.new()
	var zones := root.get_node("Zones")
	for path in ["World/Zones", "World/SeaStructures"]:
		for site: Node3D in main.get_node(path).get_children():
			if not site.is_visible_in_tree():
				continue
			var id := String(site.name)
			if "zone_id" in site and not str(site.zone_id).is_empty():
				id = str(site.zone_id)
			var label: String = str(site.get_meta("label", site.name))
			if "zone_label" in site and not str(site.zone_label).is_empty():
				label = str(site.zone_label)
			var berths: Array = site.landing_points() if site.has_method("landing_points") else []
			if berths.is_empty():
				rows.append(_record(id, label, site.global_position, "scenery", "无已启用的固定泊位"))
				continue
			for berth: Node3D in berths:
				var key := id + "/" + str(berth.landing_id)
				var park := berth.get_node_or_null("BoatPark") as Marker3D
				var status := "blocked"
				var reason := "区块未开放或缺少停船点"
				if park != null and zones.is_unlocked(id):
					boat.place_at(park.global_position, park.global_rotation.y)
					for frame in 4:
						await physics_frame
					var result: Dictionary = transfer.inspect(boat, main.player, berth, true, true)
					reason = str(result.get("reason", ""))
					if result.has("point"):
						var pose := boat.global_transform
						var outward := pose.origin - berth.global_position
						outward.y = 0
						var offset := outward.normalized() * 6.0
						if boat.hull_clear_at(pose) and boat.hull_clear_at(pose.translated(offset)) and not boat.test_move(pose.translated(offset), -offset):
							status = "open"
							reason = "船岸交接与 6 米直进净空通过"
						else:
							reason = "停船或 6 米直进净空未通过"
					elif not transfer.hull_at_berth(boat, berth) and park.global_position.y < Boat.WATER_LEVEL - 1.0:
						reason = "泊位低于水线，船壳未触发"
				var row := _record(key, str(berth.landing_label) if not str(berth.landing_label).is_empty() else label, berth.global_position, status, reason)
				if park != null:
					row["boat_park_xyz"] = [park.global_position.x, park.global_position.y, park.global_position.z]
				rows.append(row)
	# Keep known keys in the legend order; include newly mounted facilities without editing this tool.
	var known := LABELS.keys()
	rows.sort_custom(func(a, b):
		var ai := known.find(a.id)
		var bi := known.find(b.id)
		return a.id < b.id if ai == bi else (ai if ai >= 0 else known.size()) < (bi if bi >= 0 else known.size()))
	return rows

func _record(id: String, label: String, point: Vector3, status: String, reason: String) -> Dictionary:
	return {"id": id, "name": LABELS.get(id, label), "x": point.x, "y": point.y, "z": point.z,
		"cell": _cell(floori(point.x / CELL), floori(point.z / CELL)), "status": status, "reason": reason}

func _cell(x: int, z: int) -> String:
	return Coordinates.cell_label(Vector2i(x, z))

func _text(x: float, y: float, size: int, value: String, color: String, extra := "") -> String:
	return '<text x="%.1f" y="%.1f" font-size="%d" fill="%s" %s>%s</text>' % [x, y, size, color, extra, value.xml_escape()]

func _line(x1: float, y1: float, x2: float, y2: float, stroke: String, width: float, opacity: float) -> String:
	return '<path d="M %.2f %.2f L %.2f %.2f" fill="none" stroke="%s" stroke-width="%.1f" opacity="%.2f"/>' % [x1, y1, x2, y2, stroke, width, opacity]

func _badge(x: float, y: float, number: int, status: String, r := 16) -> String:
	var color: String = COLORS[status]
	return '<circle cx="%.2f" cy="%.2f" r="%d" fill="#122432" stroke="%s" stroke-width="2.5"/>' % [x, y, r, color] + \
		_text(x, y + 5.5, 16, "%02d" % number, color, 'font-weight="700" text-anchor="middle"')

func _atlas(png: PackedByteArray, img: Vector2i, rows: Array[Dictionary]) -> String:
	var map := Vector2(78, 142)
	var sidebar := map.x + img.x + 32
	var width := int(sidebar) + 466
	var footer := maxi(int(map.y) + img.y, 213 + rows.size() * 54)
	var height := footer + 92
	var group := PackedStringArray([
		'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" viewBox="0 0 %d %d" role="img" aria-labelledby="title desc">' % [width, height, width, height],
		'<title id="title">SEA–01 / V03 海面坐标网格现状图</title><desc id="desc">正式 Main 正交垂直俯视：50 米网格，上北下南，右东左西。</desc>',
		'<rect width="100%" height="100%" fill="#111e2b"/>',
		'<g font-family="PingFang SC,Hiragino Sans GB,Microsoft YaHei,Noto Sans CJK SC,sans-serif">',
		_text(map.x, 35, 17, "SEA–01 / V03     ·     WORLD SURVEY", "#82e8bb", 'font-weight="700" letter-spacing="2"'),
		_text(map.x, 82, 37, "海面坐标网格现状图", "#f0f6fb", 'font-weight="700"'),
		_text(sidebar + 22, 44, 18, "正交俯视  ·  每格 50 × 50 m", "#e2edf4"),
		_text(sidebar + 22, 76, 17, "世界 X 向右，世界 Z 向下", "#a8bfce"),
		'<image x="%d" y="%d" width="%d" height="%d" xlink:href="data:image/png;base64,%s"/>' % [int(map.x), int(map.y), img.x, img.y, Marshalls.raw_to_base64(png)],
		'<rect x="%d" y="%d" width="%d" height="%d" fill="none" stroke="#acc6d4"/>' % [int(map.x), int(map.y), img.x, img.y],
		'<rect x="%.0f" y="%.0f" width="424" height="%d" rx="14" fill="#1a2d3d"/>' % [sidebar, map.y, footer - int(map.y)],
		_text(sidebar + 22, 177, 22, "地标与泊位", "#f0f6fb", 'font-weight="700"'),
	])
	for x in range(_start.x, _end.x + 1):
		var px := map.x + (x - _start.x) * CELL * _scale
		group.append(_line(px, map.y, px, map.y + img.y, "#def5ff", 2.4 if x == 0 else 1.0, 0.9 if x == 0 else 0.52))
		group.append(_text(px, map.y - 13, 16, "X %d" % (x * CELL), "#bfd1de", 'text-anchor="middle"'))
		if x != _end.x:
			for z in range(_start.y, _end.y):
				var py := map.y + (z - _start.y) * CELL * _scale
				group.append(_text(px + 10, py + 22, 16, _cell(x, z), "#f3fbff", 'paint-order="stroke" stroke="#21384e" stroke-width="3"'))
	for z in range(_start.y, _end.y + 1):
		var py := map.y + (z - _start.y) * CELL * _scale
		group.append(_line(map.x, py, map.x + img.x, py, "#def5ff", 2.4 if z == 0 else 1.0, 0.9 if z == 0 else 0.52))
		group.append(_text(map.x - 10, py + 5, 16, "Z %d" % (z * CELL), "#bfd1de", 'text-anchor="end"'))
	var occupied: Array[Vector2] = []
	for i in rows.size():
		var row: Dictionary = rows[i]
		var anchor := map + (Vector2(row.x, row.z) - Vector2(_start * CELL)) * _scale
		var p := _badge_position(anchor, Rect2(map, Vector2(img)).grow(-22), occupied)
		occupied.append(p)
		group.append('<g><title>%s · %s · %s</title>' % [str(row.name).xml_escape(), row.cell, str(row.reason).xml_escape()])
		group.append(_line(anchor.x, anchor.y, p.x, p.y, "#13283b", 5, 0.9))
		group.append(_line(anchor.x, anchor.y, p.x, p.y, COLORS[row.status], 2, 0.95))
		group.append('<circle cx="%.2f" cy="%.2f" r="4" fill="%s" stroke="#13283b" stroke-width="1.5"/>' % [anchor.x, anchor.y, COLORS[row.status]])
		group.append(_badge(p.x, p.y, i + 1, row.status) + '</g>')
		var sy := 210 + i * 54
		group.append(_badge(sidebar + 38, sy + 4, i + 1, row.status, 14))
		group.append(_text(sidebar + 64, sy + 1, 20, row.name, "#eef5f8", 'font-weight="600"'))
		group.append(_text(sidebar + 64, sy + 24, 16, "%s   /   %s" % [row.cell, STATUS[row.status]], COLORS[row.status]))
	group.append(_line(map.x, footer + 30, map.x + CELL * _scale, footer + 30, "#e2edf4", 2, 1.0))
	for x in [map.x, map.x + CELL * _scale]:
		group.append(_line(x, footer + 24, x, footer + 36, "#e2edf4", 2, 1.0))
	group.append(_text(map.x + CELL * _scale * 0.5, footer + 55, 16, "50 m", "#bfd1de", 'text-anchor="middle"'))
	group.append(_text(map.x + CELL * _scale + 29, footer + 37, 17, "北 ↑ −Z    ·    东 → +X    ·    网格不是航行边界", "#bfd1de"))
	group.append(_text(sidebar + 22, footer + 37, 16, "正式主场景 · 默认开局 · 不含独立潜水图", "#bfd1de"))
	group.append('</g></svg>')
	return "\n".join(group)

func _badge_position(anchor: Vector2, bounds: Rect2, occupied: Array[Vector2]) -> Vector2:
	for radius in [25, 42, 60, 82, 104]:
		for direction in [Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(-1, 1), Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			var point: Vector2 = anchor + direction.normalized() * radius
			if bounds.has_point(point) and not occupied.any(func(other): return point.distance_to(other) < 36):
				return point
	return anchor.clamp(bounds.position, bounds.end)
