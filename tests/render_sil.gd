extends Node

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.05, 0.06)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 1.2
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-45), deg_to_rad(20), 0)
	add_child(sun)
	var cam := Camera3D.new()
	if OS.get_environment("MARK_SIDE") != "":
		cam.position = Vector3(3.6, 1.3, -0.1)
		cam.fov = 40
		add_child(cam)
		cam.look_at(Vector3(0.2, 1.1, -0.2))
	else:
		cam.position = Vector3(1.9, 1.35, 2.5)
		cam.fov = 45
		add_child(cam)
		cam.look_at(Vector3(0.1, 1.15, -0.15))
	var model := HumanoidModelGlb.new(0)
	add_child(model)
	if OS.get_environment("MARK_WEAPON") != "":
		model.attach_weapon_id(OS.get_environment("MARK_WEAPON"))
	if OS.get_environment("MARK_PITCH") != "":
		model.set_aim_pitch(deg_to_rad(float(OS.get_environment("MARK_PITCH"))))
	model.set_locomotion(float(OS.get_environment("MARK_SPEED")))
	await get_tree().create_timer(0.9).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_PATH"))
	print("RENDER saved")
	get_tree().quit()
