extends Node
## Headless smoke test: menu, all maps (navmesh + layout) and all modes.
## Run: godot --headless --path . res://tests/smoke.tscn

func _ready() -> void:
	var only := OS.get_environment("SMOKE_MODE")
	var watch := float(OS.get_environment("SMOKE_TIME")) if OS.get_environment("SMOKE_TIME") != "" else 8.0
	if only != "":
		await _test_match_watched(only, watch)
		print("SMOKE ALL OK")
		get_tree().quit(0)
		return
	await _test_menu()
	for map_id in ["desert_town", "industrial", "old_district", "factory_street"]:
		await _test_map(map_id)
	for mode_id in ["control_point", "data_retrieval", "elimination"]:
		await _test_match(mode_id)
	print("SMOKE ALL OK")
	get_tree().quit(0)


func _test_menu() -> void:
	var menu: Control = load("res://scenes/menus/main_menu.tscn").instantiate()
	add_child(menu)
	await get_tree().create_timer(0.5).timeout
	print("SMOKE menu children=%d" % menu.get_child_count())
	menu.queue_free()
	await get_tree().process_frame


func _test_map(map_id: String) -> void:
	Game.session["map_id"] = map_id
	var scene_path := Game.map_scene_path(map_id)
	var m: MapBuilder = load(scene_path).instantiate()
	add_child(m)
	await get_tree().create_timer(0.3).timeout
	var polys := m.nav_region.navigation_mesh.get_polygon_count()
	print("SMOKE map=%s polys=%d captures=%d spawns=%d/%d data=%s" % [
		map_id, polys,
		(m.layout["capture_points"] as Array).size(),
		(m.layout["team_spawns"][0] as Array).size(),
		(m.layout["team_spawns"][1] as Array).size(),
		str(m.layout["data_spawn"])])
	m.queue_free()
	await get_tree().process_frame


func _death_list(agents: Array) -> Array:
	var out: Array = []
	for a in agents:
		out.append(a.stats["deaths"])
	return out


func _test_match(mode_id: String) -> void:
	await _test_match_watched(mode_id, 8.0)


func _test_match_watched(mode_id: String, watch: float) -> void:
	Game.session["mode_id"] = mode_id
	Game.session["bot_count"] = 4
	Game.session["duration_min"] = 1
	Game.session["practice"] = true
	var match_scene: Node = load("res://scenes/gameplay/match.tscn").instantiate()
	add_child(match_scene)
	for t in range(int(watch / 5.0)):
		await get_tree().create_timer(5.0).timeout
		var mm2 := match_scene as MatchManager
		var dump := []
		for a in mm2.agents:
			if a is BotController:
				dump.append("%s(%.1f,%.1f,%.1f|s%d)" % [a.display_name(), a.global_position.x, a.global_position.y, a.global_position.z, a.state])
		print("SMOKE t=%d %s" % [(t + 1) * 5, " ".join(dump)])
	var mm := match_scene as MatchManager
	var bots := 0
	var moving := 0
	for a in mm.agents:
		if a is BotController:
			bots += 1
			if Vector2(a.velocity.x, a.velocity.z).length() > 0.5:
				moving += 1
	print("SMOKE mode=%s t=%.0f agents=%d bots=%d moving=%d scores=%s top=%s deaths=%s" % [
		mode_id, watch, mm.agents.size(), bots, moving,
		str(mm.scores), mm.mode.top_text(),
		str(_death_list(mm.agents))])
	if mm.mode is GameModeElimination:
		print("SMOKE elimination wins=%s round=%d phase=%s" % [mm.mode.wins, mm.mode.round_num, mm.mode.phase])
	for a in mm.agents:
		if a is BotController:
			var st: int = a.state
			var tgt = a._target
			var tgt_name := "---"
			var tgt_dist := -1.0
			if tgt != null and is_instance_valid(tgt):
				tgt_name = tgt.display_name()
				tgt_dist = a.global_position.distance_to(tgt.global_position)
			print("SMOKE bot=%s state=%d pos=%v target=%s dist=%.1f" % [a.display_name(), st, a.global_position, tgt_name, tgt_dist])
	if mm.mode is GameModeDataRetrieval:
		print("SMOKE data deliveries=%s carrier=%s" % [mm.mode.deliveries, mm.mode.core.carrier != null])
	match_scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
