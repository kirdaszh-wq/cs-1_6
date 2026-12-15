extends Node3D
## Probe 2: character variant mapping + top-down heightmap of the street map.

func _ready() -> void:
	await _probe_characters()
	await _probe_map_heights()
	get_tree().quit(0)


func _walk(n: Node, out: Array) -> void:
	out.append(n)
	for c in n.get_children():
		_walk(c, out)


func _probe_characters() -> void:
	var ps: PackedScene = load("res://assets/models/characters/free_scene.glb")
	var inst := ps.instantiate()
	add_child(inst)
	await get_tree().process_frame
	var all: Array = []
	_walk(inst, all)
	for node in all:
		if node is Skeleton3D:
			var sk := node as Skeleton3D
			var mn := Vector3.ONE * 1e9
			var mx := Vector3.ONE * -1e9
			for i in sk.get_bone_count():
				var p := (sk.get_bone_global_pose(i) as Transform3D).origin
				mn = mn.min(p)
				mx = mx.max(p)
			print("PROBE skeleton parent=%s path=%s bones=%d size=%s" % [
				node.get_parent().name, str(node.get_path()), sk.get_bone_count(), str(mx - mn)])
		elif node is MeshInstance3D:
			print("PROBE char mesh=%s parent=%s" % [node.name, node.get_parent().name])
	inst.queue_free()
	await get_tree().process_frame


func _probe_map_heights() -> void:
	var ps: PackedScene = load("res://assets/maps/street_scene/factory.glb")
	var map_root := Node3D.new()
	add_child(map_root)
	var inst := ps.instantiate()
	map_root.add_child(inst)
	# shift so the lowest point sits at y=0 (probe said min y = -12.69)
	inst.position.y = 0.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	# build static colliders for raycasting
	var all: Array = []
	_walk(inst, all)
	for node in all:
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var mi := node as MeshInstance3D
			var body := StaticBody3D.new()
			body.collision_layer = 1
			var cs := CollisionShape3D.new()
			var shp := mi.mesh.create_trimesh_shape()
			if OS.get_environment("BACKFACE") == "1":
				shp.backface_collision = true
			cs.shape = shp
			mi.add_child(body)
			body.add_child(cs)
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var x0 := -21.5
	var x1 := 21.5
	var z0 := 45.4
	var z1 := 92.3
	var n := 44
	var hist := {}
	print("PROBE heightmap (rows=z north->south, cols=x west->east), chars = floor(height_m):")
	for iz in n:
		var row := ""
		var z := z0 + (z1 - z0) * float(iz) / float(n - 1)
		for ix in n:
			var x := x0 + (x1 - x0) * float(ix) / float(n - 1)
			var q := PhysicsRayQueryParameters3D.create(
				Vector3(x, 20, z), Vector3(x, -5, z), 1)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				row += " "
			else:
				var h := float(hit["position"].y)
				var bucket := int(clampf(floorf(h), 0, 11))
				row += "0123456789AB"[bucket]
		print("PROBE |%s|" % row)
		if not row.strip_edges().is_empty():
			for ch in row:
				hist[ch] = int(hist.get(ch, 0)) + 1
	print("PROBE histogram: %s" % str(hist))
	for sample in [[-16.0, 53.0], [-10.0, 70.0], [0.0, 60.0], [12.0, 80.0], [-5.0, 48.0]]:
		var q2 := PhysicsRayQueryParameters3D.create(Vector3(sample[0], 20, sample[1]), Vector3(sample[0], -5, sample[1]), 1)
		var h2 := space.intersect_ray(q2)
		if h2.is_empty():
			print("PROBE sample %s -> void" % str(sample))
		else:
			print("PROBE sample %s -> y=%.2f normal=%s" % [str(sample), h2["position"].y, str(h2["normal"])])
