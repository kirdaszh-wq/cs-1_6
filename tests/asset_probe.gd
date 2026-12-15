extends Node
## Asset probe: prints structure of imported mods.

var _mesh_count := 0
var _face_count := 0
var _min := Vector3.ONE * 1e9
var _max := Vector3.ONE * -1e9


func _ready() -> void:
	await _probe_map()
	await _probe_weapons()
	get_tree().quit(0)


func _reset_counters() -> void:
	_mesh_count = 0
	_face_count = 0
	_min = Vector3.ONE * 1e9
	_max = Vector3.ONE * -1e9


func _walk(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		_mesh_count += 1
		var mi := n as MeshInstance3D
		var aabb := mi.global_transform * mi.get_aabb()
		_min = _min.min(aabb.position)
		_max = _max.max(aabb.position + aabb.size)
		_face_count += int(mi.mesh.get_faces().size() / 3.0)
	for c in n.get_children():
		_walk(c)


func _probe_map() -> void:
	var ps: PackedScene = load("res://assets/maps/street_scene/factory.glb")
	if ps == null:
		print("PROBE map load failed")
		return
	var inst := ps.instantiate()
	add_child(inst)
	await get_tree().physics_frame
	_reset_counters()
	_walk(inst)
	print("PROBE map meshes=%d faces=%d min=%s max=%s size=%s" % [
		_mesh_count, _face_count, _min, _max, _max - _min])
	inst.queue_free()
	await get_tree().process_frame


func _probe_weapons() -> void:
	for weapon_name in ["rifle_1", "pistol_1", "submachine_gun_1", "shotgun_1", "machine_gun_2", "knive_1"]:
		var path := "res://assets/models/weapons/%s.fbx" % weapon_name
		var ps: PackedScene = load(path)
		if ps == null:
			print("PROBE weapon %s FAILED" % weapon_name)
			continue
		var inst := ps.instantiate()
		add_child(inst)
		await get_tree().process_frame
		_reset_counters()
		_walk(inst)
		print("PROBE weapon %s meshes=%d faces=%d aabb=%s" % [weapon_name, _mesh_count, _face_count, _max - _min])
		inst.queue_free()
		await get_tree().process_frame
