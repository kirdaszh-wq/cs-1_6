extends Node3D
## Probe 6: scan candidate street cells for the misplaced layout points.

func _ready() -> void:
	var ps: PackedScene = load("res://scenes/maps/map_street.tscn")
	var map: Node3D = ps.instantiate()
	add_child(map)
	await get_tree().process_frame
	await get_tree().process_frame
	var space := map.get_world_3d().direct_space_state
	_scan(space, "t0-spawn3", -13.5, -9.5, 0.5, 67.0, 71.0, 0.5)
	_scan(space, "data", -7.0, 2.0, 1.0, 72.0, 78.0, 1.0)
	_scan(space, "patrol-east", 8.0, 16.0, 1.0, 63.0, 70.0, 1.0)
	_scan(space, "patrol-sw", -11.0, -3.0, 1.0, 77.0, 84.0, 1.0)
	_scan(space, "patrol-se", 6.0, 14.0, 1.0, 72.0, 79.0, 1.0)
	get_tree().quit(0)


func _scan(space: PhysicsDirectSpaceState3D, label: String, x0: float, x1: float, xs: float, z0: float, z1: float, zs: float) -> void:
	var good := PackedStringArray()
	var x := x0
	while x <= x1:
		var z := z0
		while z <= z1:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 3, z), Vector3(x, -3, z), 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty() and absf(hit["position"].y) < 0.35:
				good.append("(%.1f,%.1f)" % [x, z])
			z += zs
		x += xs
	print("PROBE6 %s street cells: %s" % [label, " ".join(good)])
