extends Node

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.25, 0.28, 0.33)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(30), 0)
	add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(1.6, 1.35, 1.9)
	cam.fov = 45
	add_child(cam)
	cam.look_at(Vector3(0, 1.0, 0))

	var model := HumanoidModelGlb.new(0)
	add_child(model)
	model.set_locomotion(0.0)
	if OS.get_environment("SHOT_POSE") == "aim":
		model.set_aim_pitch(0.0)
	await get_tree().create_timer(1.0).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(OS.get_environment("SHOT_PATH"))
	print("RENDER saved ", OS.get_environment("SHOT_PATH"))
	get_tree().quit()
