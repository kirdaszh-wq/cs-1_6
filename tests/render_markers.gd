extends Node

func _color(i: int) -> Color:
	var levels := [0.1, 0.37, 0.64, 0.91]
	return Color(levels[i & 3], levels[(i >> 2) & 3], levels[(i >> 4) & 3])

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.1, 0.1, 0.12)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 1.0
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(30), 0)
	add_child(sun)

	var model := HumanoidModelGlb.new(0)
	add_child(model)
	if OS.get_environment("MARK_ARMS") != "":
		var th := float(OS.get_environment("MARK_ARMS"))
		model.debug_set_arm_raise(th)
	await get_tree().create_timer(0.8).timeout

	var pts := _grid()
	var cam := Camera3D.new()
	if OS.get_environment("MARK_SIDE") != "":
		cam.position = Vector3(3.4, 1.25, -0.2)
		cam.fov = 42
		add_child(cam)
		cam.look_at(Vector3(0.25, 1.15, -0.2))
	else:
		cam.position = Vector3(2.2, 1.5, 2.6)
		cam.fov = 40
		add_child(cam)
		cam.look_at(Vector3(0.2, 1.15, -0.2))
	for i in pts.size():
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE * 0.025
		mi.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = _color(i)
		mi.material_override = mat
		mi.position = pts[i]
		add_child(mi)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OS.get_environment("SHOT_PATH"))
	print("RENDER saved")
	get_tree().quit()

func _grid() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if OS.get_environment("MARK_SIDE") != "":
		for x in [0.28, 0.4, 0.52, 0.64]:
			for y in [0.94, 1.08, 1.22, 1.36]:
				for z in [-0.62, -0.44, -0.26, -0.08]:
					out.append(Vector3(x, y, z))
	else:
		for x in [0.12, 0.22, 0.32, 0.42]:
			for y in [1.0, 1.12, 1.24, 1.36]:
				for z in [-0.5, -0.32, -0.14, 0.04]:
					out.append(Vector3(x, y, z))
	return out
