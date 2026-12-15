extends Node3D
## Probe 4: weapon model orientation/size + exact character bone list.

func _ready() -> void:
	for wpn in ["rifle_1", "pistol_1", "submachine_gun_1", "shotgun_1", "machine_gun_2", "knive_1"]:
		var path := "res://assets/models/weapons/%s.fbx" % wpn
		if not ResourceLoader.exists(path):
			print("PROBE4 %s MISSING" % wpn)
			continue
		var ps: PackedScene = load(path)
		var inst: Node3D = ps.instantiate()
		add_child(inst)
		await get_tree().process_frame
		var aabb := AABB()
		var first := true
		var stack: Array = [inst]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is MeshInstance3D:
				var mi := n as MeshInstance3D
				var ab := mi.global_transform * mi.get_aabb()
				if first:
					aabb = ab
					first = false
				else:
					aabb = aabb.merge(ab)
			for c in n.get_children():
				stack.push_back(c)
		print("PROBE4 %s aabb pos=%s size=%s" % [wpn, aabb.position, aabb.size])
		inst.queue_free()
	var ps2: PackedScene = load("res://assets/models/characters/free_scene.glb")
	var inst2: Node3D = ps2.instantiate()
	add_child(inst2)
	await get_tree().process_frame
	var stack2: Array = [inst2]
	while not stack2.is_empty():
		var n2: Node = stack2.pop_back()
		if n2 is Skeleton3D:
			var sk := n2 as Skeleton3D
			var names := PackedStringArray()
			for i in sk.get_bone_count():
				names.append(sk.get_bone_name(i))
			print("PROBE4 skeleton parent=%s bones=%d" % [sk.get_parent().name, sk.get_bone_count()])
			if sk.get_parent().name == "Armature":
				print("PROBE4 bone names: %s" % " ".join(names))
	get_tree().quit(0)
