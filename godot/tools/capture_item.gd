extends SceneTree
## 只渲染一件 GLB 的最小预览（不启动 Main，不读存档，不写 user://）。
##   --path godot --resolution 1400x900 --script res://tools/capture_item.gd -- \
##     --scene=res://assets/models/items/fishing_rod/v001/fishing_rod.glb \
##     --name=fishing_rod --yaw=35 --pitch=-12 --dist=2.6
##
## 机位绕包围盒中心：yaw 为绕 Y 的角度（0 = 正对 -Z 方向看），pitch 为俯仰（负=俯视）。

var _args := {}


func _init() -> void:
	call_deferred("run")


func _parse() -> void:
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			continue
		var split := arg.substr(2).split("=", true, 1)
		_args[split[0]] = split[1] if split.size() > 1 else "1"


func run() -> void:
	_parse()
	var scene_path := str(_args.get("scene", ""))
	if scene_path == "":
		push_error("缺少 --scene=")
		quit(1)
		return
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("无法加载：" + scene_path)
		quit(1)
		return
	var item := packed.instantiate()
	root.add_child(item)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#dfeef2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffffff")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	root.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-12.0, -140.0, 0.0)
	fill.light_energy = 0.35
	fill.shadow_enabled = false
	root.add_child(fill)

	# 包围盒用真实世界网格算，而不是靠 glTF accessor（子节点有位移）。
	var box := AABB()
	var first := true
	for node in item.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		push_error("场景里没有 MeshInstance3D")
		quit(1)
		return
	var center := box.get_center()
	var radius := box.size.length() * 0.5
	# --center / --span 用来拍局部特写：整根竿子入画后细节太小，看不出轮座和导环。
	if _args.has("center"):
		var parts := str(_args["center"]).split(",")
		if parts.size() == 3:
			center = Vector3(float(parts[0]), float(parts[1]), float(parts[2]))
	if _args.has("span"):
		radius = float(_args["span"]) * 0.5

	var yaw := deg_to_rad(float(_args.get("yaw", "35")))
	var pitch := deg_to_rad(float(_args.get("pitch", "-12")))
	var dist := float(_args.get("dist", "0"))
	if dist <= 0.0:
		dist = radius / tan(deg_to_rad(28.0))
	var offset := Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch)) * dist
	var cam := Camera3D.new()
	cam.fov = float(_args.get("fov", "40"))
	root.add_child(cam)
	cam.global_position = center + offset
	cam.look_at(center, Vector3.UP)

	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	var name := str(_args.get("name", "item"))
	var out := str(_args.get("out", "res://outputs/%s.png" % name))
	var absolute := ProjectSettings.globalize_path(out)
	DirAccess.make_dir_recursive_absolute(absolute.get_base_dir())
	image.save_png(absolute)
	print("[item] %s %dx%d bounds=%s center=%s" % [absolute, image.get_width(),
		image.get_height(), box.size, center])
	quit(0)
