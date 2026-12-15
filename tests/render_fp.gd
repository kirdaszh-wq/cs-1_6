extends Node

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.3, 0.35, 0.4)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 1.0
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(10), 0)
	add_child(sun)
	var wid := OS.get_environment("MARK_WEAPON")
	if wid == "":
		wid = "rifle"
	var def := {}
	for w in WeaponDefs.WEAPONS:
		if w.get("id") == wid:
			def = w
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.62, 0)
	cam.fov = 78.0
	add_child(cam)
	cam.current = true
	var vm := Node3D.new()
	vm.position = def.get("vm_pos", Vector3(0.2, -0.2, -0.3))
	cam.add_child(vm)
	var gun := WeaponDefs.build_model(def)
	vm.add_child(gun)
	var scaled: Vector3 = gun.get_meta("scaled_size", Vector3(0.06, 0.1, 0.5))
	gun.position = Vector3(0, 0, float(def.get("vm_zback", 0.2)) - scaled.z * 0.5)
	gun.rotation = def.get("vm_rot", Vector3.ZERO) * PI / 180.0
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_PATH"))
	print("RENDER saved ", wid, " size=", scaled.snappedf(0.01))
	get_tree().quit()
