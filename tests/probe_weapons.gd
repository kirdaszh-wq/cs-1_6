extends Node

func _ready() -> void:
	for name in ["rifle_1", "pistol_1", "shotgun_1", "submachine_gun_1", "machine_gun_2", "knive_1"]:
		var path := "res://assets/models/weapons/%s.fbx" % name
		var ps: PackedScene = load(path)
		if ps == null:
			print("PROBEW ", name, " LOAD FAIL"); continue
		var inst: Node3D = ps.instantiate()
		add_child(inst)
		var meshes := 0
		var surf := 0
		var with_tex := 0
		var mats := {}
		var stack: Array = [inst]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is MeshInstance3D:
				meshes += 1
				var mi := n as MeshInstance3D
				for i in mi.mesh.get_surface_count():
					var m := mi.mesh.surface_get_material(i)
					if m == null: continue
					surf += 1
					var std := m as StandardMaterial3D
					var key := str(m.resource_name)
					if std != null and std.albedo_texture != null:
						with_tex += 1
						key += " TEX=" + str(std.albedo_texture.resource_path)
					mats[key] = true
			for c in n.get_children(): stack.push_back(c)
		var aabb := _aabb(inst)
		print("PROBEW ", name, " meshes=", meshes, " surf=", surf, " textured=", with_tex,
			" aabb=", aabb.position.snappedf(0.01), "/", aabb.size.snappedf(0.01))
		for k in mats.keys(): print("PROBEW   mat: ", k)
		inst.queue_free()
	get_tree().quit()

func _aabb(root: Node3D) -> AABB:
	var res := AABB(); var first := true
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var ab: AABB = mi.transform * mi.get_aabb()
			if first: res = ab; first = false
			else: res = res.merge(ab)
		for c in n.get_children(): stack.push_back(c)
	return res
