extends SceneTree
## 天空着色器冒烟测试：编译 + 挂到场景 + 出图。失败时明确说是编译还是运行。
##   Godot --path godot --resolution 800x450 --script res://tools/probe_sky_smoke.gd

func _init() -> void:
	call_deferred("run")


func run() -> void:
	var shader := load("res://shaders/ocean_sky.gdshader") as Shader
	if shader == null:
		print("[sky-smoke] FAIL 读不到着色器")
		quit(1)
		return
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var sky := Sky.new()
	sky.sky_material = mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42, -35, 0)
	light.light_energy = 1.0
	root.add_child(light)
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.position = Vector3(0, 2, 0)
	cam.rotation_degrees = Vector3(12, 0, 0)
	root.add_child(cam)
	cam.current = true
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var out := OS.get_environment("SEA_SHOT_DIR")
	if out == "":
		out = "user://"
	img.save_png(out.path_join("sky_smoke.png"))
	print("[sky-smoke] OK ", img.get_width(), "x", img.get_height())
	quit(0)
