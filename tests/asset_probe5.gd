extends Node3D
## Probe 5: build the factory street map, verify layout points and navmesh.

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	var ps: PackedScene = load("res://scenes/maps/map_street.tscn")
	var map: Node3D = ps.instantiate()
	add_child(map)
	await get_tree().process_frame
	await get_tree().process_frame
	print("PROBE5 map built in %d ms, nav_ready=%s" % [Time.get_ticks_msec() - t0, map.nav_ready()])
	var layout: Dictionary = map.layout
	var space := map.get_world_3d().direct_space_state
	for team in [0, 1]:
		for sp in layout["team_spawns"][team]:
			_probe_point(space, "spawn t%d" % team, sp["pos"])
	for cp in layout["capture_points"]:
		_probe_point(space, "cp %s" % cp["label"], cp["pos"])
	_probe_point(space, "data_spawn", layout["data_spawn"])
	for p in layout["patrol_points"]:
		_probe_point(space, "patrol", p)
	print("PROBE5 map_title=%s ambient=%s bases=%s" % [layout["map_title"], layout["ambient"], str(layout["bases"])])
	get_tree().quit(0)


func _probe_point(space: PhysicsDirectSpaceState3D, label: String, pos: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 3, 0), pos + Vector3(0, -3, 0), 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		print("PROBE5 %s %s -> VOID" % [label, pos])
	else:
		print("PROBE5 %s %s -> y=%.2f" % [label, pos, hit["position"].y])
