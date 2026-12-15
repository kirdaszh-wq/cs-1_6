extends MapBuilder
## MAP 04 - FACTORY STREET: a real 3D street environment imported from the
## community "Factory" model. The GLB supplies architecture, props and
## materials; this builder adds colliders, lighting, gameplay layout
## (spawns, capture points, data spawn, patrol net) and boundary walls.

const MAP_SCENE := preload("res://assets/maps/street_scene/factory.glb")
## Street level in the raw model sits at y = 0.82 m; shift it to y = 0.
const GROUND_OFFSET := -0.82
const BOUNDS := Rect2(Vector2(-21.4, 45.3), Vector2(42.8, 47.2))


func setup_environment() -> void:
	layout["map_title"] = "FACTORY STREET"
	layout["ambient"] = "ambient_city"
	make_sky(
		Color(0.24, 0.30, 0.42), Color(0.78, 0.62, 0.48), Color(0.30, 0.28, 0.26),
		Color(0.62, 0.58, 0.55), 0.9, Color(0.55, 0.52, 0.50), 0.004)
	make_sun(55.0, 1.1, Color(1.0, 0.88, 0.72))


func build() -> void:
	var inst: Node3D = MAP_SCENE.instantiate()
	inst.position = Vector3(0, GROUND_OFFSET, 0)
	world.add_child(inst)
	_add_colliders(inst)
	_add_bounds()
	_fill_layout()


## Trimesh colliders for every imported mesh so players, bots and rays
## interact with the real architecture. Backface collision stays on because
## a few source meshes have inverted winding. Shapes are cached per mesh
## resource so repeated props share one collision shape, and tiny props
## stop casting shadows to keep the shadow map cheap.
const SMALL_PROP_SIZE := 0.6
const SMALL_PROP_VOLUME := 0.08

func _add_colliders(root: Node) -> void:
	var shape_cache := {}
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var aabb := mi.mesh.get_aabb()
				if aabb.size.x < SMALL_PROP_SIZE and aabb.size.y < SMALL_PROP_SIZE \
						and aabb.size.z < SMALL_PROP_SIZE and aabb.get_volume() < SMALL_PROP_VOLUME:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var shape: ConcavePolygonShape3D = shape_cache.get(mi.mesh)
				if shape == null:
					shape = mi.mesh.create_trimesh_shape()
					shape.backface_collision = true
					shape_cache[mi.mesh] = shape
				var body := StaticBody3D.new()
				body.collision_layer = 1
				body.collision_mask = 0
				body.set_meta("surface", "concrete")
				var cs := CollisionShape3D.new()
				cs.shape = shape
				body.add_child(cs)
				mi.add_child(body)
		for c in n.get_children():
			stack.push_back(c)


## Invisible walls keep agents inside the playable street area.
func _add_bounds() -> void:
	var walls := [
		[Vector3(BOUNDS.position.x - 0.3, 7.0, BOUNDS.get_center().y), Vector3(0.6, 14.0, BOUNDS.size.y + 1.0)],
		[Vector3(BOUNDS.end.x + 0.3, 7.0, BOUNDS.get_center().y), Vector3(0.6, 14.0, BOUNDS.size.y + 1.0)],
		[Vector3(BOUNDS.get_center().x, 7.0, BOUNDS.position.y - 0.3), Vector3(BOUNDS.size.x + 1.0, 14.0, 0.6)],
		[Vector3(BOUNDS.get_center().x, 7.0, BOUNDS.end.y + 0.3), Vector3(BOUNDS.size.x + 1.0, 14.0, 0.6)],
	]
	for w in walls:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = w[0]
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = w[1]
		cs.shape = shape
		body.add_child(cs)
		world.add_child(body)


func _fill_layout() -> void:
	add_capture_point(Vector3(0.0, 0.1, 70.0), "CROSSROAD")
	add_capture_point(Vector3(-5.0, 0.1, 48.0), "NORTH YARD")
	add_capture_point(Vector3(2.0, 0.1, 85.0), "SOUTH LOT")
	layout["data_spawn"] = Vector3(-7.0, 0.1, 73.5)

	layout["bases"] = {0: Vector3(-17.5, 0, 71.5), 1: Vector3(7.5, 0, 56.3)}
	add_spawn(0, Vector3(-17.5, 0.1, 71.5), -PI * 0.5)
	add_spawn(0, Vector3(-14.5, 0.1, 74.0), -PI * 0.5)
	add_spawn(0, Vector3(-12.5, 0.1, 69.0), -PI * 0.5)
	add_spawn(0, Vector3(-13.5, 0.1, 76.0), -PI * 0.5)
	add_spawn(1, Vector3(7.5, 0.1, 56.3), PI * 0.5)
	add_spawn(1, Vector3(3.5, 0.1, 53.0), PI * 0.5)
	add_spawn(1, Vector3(6.5, 0.1, 57.4), PI * 0.5)
	add_spawn(1, Vector3(4.5, 0.1, 59.5), PI * 0.5)

	for pos in [
		Vector3(-14.5, 0, 60.7), Vector3(0, 0, 70.0), Vector3(-5, 0, 48.0),
		Vector3(2, 0, 85.0), Vector3(5, 0, 56.0), Vector3(10.0, 0, 66.0),
		Vector3(-3.0, 0, 82.5), Vector3(11.0, 0, 68.0),
	]:
		add_patrol(pos)
