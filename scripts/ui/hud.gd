extends CanvasLayer
## In-match HUD: score/timer, health, task, capture progress, event feed,
## minimap radar, hitmarker, death overlay, scoreboard and the end screen.

var mm: MatchManager = null

var _root: Control
var _score_label: Label
var _timer_label: Label
var _top_info: Label
var _health_bar: ProgressBar
var _health_label: Label
var _team_status: Label
var _task_label: Label
var _weapon_label: Label
var _interact_label: Label
var _capture_panel: VBoxContainer
var _capture_title: Label
var _capture_bar: ProgressBar
var _feed: VBoxContainer
var _crosshair: Control
var _hitmarker: Control
var _banner: Label
var _death_overlay: Control
var _death_label: Label
var _respawn_label: Label
var _minimap: Control
var _scoreboard: Control
var _end_screen: Control
var _hud_time := 0.0
var _hit_time := 0.0
var _banner_tween: Tween


func setup(match_manager: MatchManager) -> void:
	mm = match_manager
	_build()
	_connect()


func _connect() -> void:
	mm.score_changed.connect(func(s: Dictionary): _update_scores(s))
	mm.timer_updated.connect(func(sec: int): _timer_label.text = L10n.fmt_time(sec))
	mm.event_posted.connect(_post_event)
	mm.countdown_text.connect(_show_banner)
	mm.match_ended.connect(_show_end)
	var player := mm.player_agent
	if player != null:
		player.health_changed.connect(func(hp: int): _health_bar.value = hp)
		player.hitmarker.connect(func(): _hit_time = 0.22)
		player.interact_hint_changed.connect(func(t: String): _interact_label.text = t)
		if "weapon_changed" in player:
			player.weapon_changed.connect(_on_weapon_changed)
			_weapon_label.text = "%s  |  %s" % [player.weapon.get("name", ""), player.get_fire_mode()]


# -------------------------------------------------------------------- build

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_top()
	_build_bottom()
	_build_feed()
	_build_minimap()
	_build_center()
	_build_death_overlay()
	_scoreboard = preload("res://scripts/ui/scoreboard.gd").new() as Control
	_root.add_child(_scoreboard)
	_scoreboard.call("setup", mm)
	if mm.player_agent != null:
		_health_bar.value = mm.player_agent.health
	_update_scores(mm.scores)


func _build_top() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -260
	panel.offset_right = 260
	panel.offset_top = 12
	panel.add_theme_stylebox_override("panel", UITheme.panel_style())
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(panel)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 26)
	panel.add_child(h)
	_score_label = UITheme.make_label("", 30)
	h.add_child(_score_label)
	_timer_label = UITheme.make_label("--:--", 30, UITheme.ACCENT)
	h.add_child(_timer_label)
	_top_info = UITheme.make_label("", 20, UITheme.DIM)
	_top_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(_top_info)


func _build_bottom() -> void:
	var left := PanelContainer.new()
	left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	left.offset_left = 16
	left.offset_top = -110
	left.offset_bottom = -16
	left.add_theme_stylebox_override("panel", UITheme.panel_style())
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(left)
	var lv := VBoxContainer.new()
	left.add_child(lv)
	_health_label = UITheme.make_label(L10n.t("health"), 16, UITheme.DIM)
	lv.add_child(_health_label)
	_health_bar = UITheme.make_progress(Color(0.85, 0.35, 0.3))
	_health_bar.custom_minimum_size = Vector2(260, 16)
	_health_bar.max_value = 100
	lv.add_child(_health_bar)
	_team_status = UITheme.make_label("", 16, UITheme.DIM)
	lv.add_child(_team_status)
	_weapon_label = UITheme.make_label("", 18, UITheme.ACCENT)
	lv.add_child(_weapon_label)

	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	center.anchor_left = 0.5
	center.anchor_right = 0.5
	center.offset_left = -300
	center.offset_right = 300
	center.offset_top = -120
	center.offset_bottom = -20
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	_capture_panel = VBoxContainer.new()
	center.add_child(_capture_panel)
	_capture_title = UITheme.make_label("", 18)
	_capture_panel.add_child(_capture_title)
	_capture_bar = UITheme.make_progress()
	_capture_bar.custom_minimum_size = Vector2(600, 12)
	_capture_panel.add_child(_capture_bar)
	_capture_panel.visible = false
	_task_label = UITheme.make_label("", 20, UITheme.TEXT)
	_task_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_task_label)
	_interact_label = UITheme.make_label("", 18, UITheme.ACCENT)
	_interact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_interact_label)

	if not bool(Settings.gameplay.get("show_hud", true)):
		for node in [_capture_panel, _task_label, _interact_label]:
			node.visible = false


func _build_feed() -> void:
	_feed = VBoxContainer.new()
	_feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_feed.anchor_left = 1.0
	_feed.anchor_right = 1.0
	_feed.offset_left = -360
	_feed.offset_right = -16
	_feed.offset_top = 70
	_feed.offset_bottom = 320
	_feed.alignment = BoxContainer.ALIGNMENT_END
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_feed)


func _build_minimap() -> void:
	_minimap = Minimap.new(self)
	_minimap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_minimap.offset_left = 16
	_minimap.offset_top = 16
	_minimap.custom_minimum_size = Vector2(190, 190)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_minimap)


func _build_center() -> void:
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	_root.add_child(_crosshair)

	_hitmarker = Control.new()
	_hitmarker.set_anchors_preset(Control.PRESET_CENTER)
	_hitmarker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hitmarker.visible = false
	_hitmarker.draw.connect(_draw_hitmarker)
	_root.add_child(_hitmarker)

	_banner = UITheme.make_label("", 54, UITheme.ACCENT)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.offset_left = -400
	_banner.offset_right = 400
	_banner.offset_top = 160
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_banner)


func _build_death_overlay() -> void:
	_death_overlay = Control.new()
	_death_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_overlay.visible = false
	_root.add_child(_death_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.3, 0.05, 0.05, 0.25)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_overlay.add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -300
	box.offset_right = 300
	box.offset_top = -60
	box.offset_bottom = 60
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_overlay.add_child(box)
	_death_label = UITheme.make_label("", 34, Color(0.95, 0.5, 0.4))
	_death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_death_label)
	_respawn_label = UITheme.make_label("", 24, UITheme.TEXT)
	_respawn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_respawn_label)


# ------------------------------------------------------------------ drawing

func _draw_crosshair() -> void:
	var c := _crosshair
	var col := Color(0.9, 0.9, 0.9, 0.85)
	var gap := 6.0
	var len_ := 10.0
	var th := 2.0
	for dir: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var start := dir * gap
		var end := dir * (gap + len_)
		var perp := Vector2(-dir.y, dir.x) * th * 0.5
		c.draw_line(start, end, col, th)
		c.draw_line(start - perp, start + perp, col, th)


func _draw_hitmarker() -> void:
	var c := _hitmarker
	var col := Color(1.0, 0.55, 0.3, 0.95)
	for dir: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		c.draw_line(dir * 6.0, dir * 14.0, col, 2.5)


# -------------------------------------------------------------------- events

func _on_weapon_changed(weapon_name: String, fire_mode: String) -> void:
	if _weapon_label == null:
		return
	_weapon_label.text = "%s  |  %s" % [weapon_name, fire_mode]


func _post_event(text: String) -> void:
	if text == "":
		return
	var row := UITheme.make_label(text, 17, UITheme.TEXT)
	row.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_feed.add_child(row)
	if _feed.get_child_count() > 7:
		_feed.get_child(0).queue_free()
	var tween := row.create_tween()
	tween.tween_interval(4.0)
	tween.tween_property(row, "modulate:a", 0.0, 1.0)
	tween.tween_callback(row.queue_free)


func _show_banner(text: String) -> void:
	_banner.text = text
	_banner.modulate.a = 1.0
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = _banner.create_tween()
	_banner_tween.tween_interval(1.4)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.8)


func _update_scores(s: Dictionary) -> void:
	_score_label.text = "%s %d : %d %s" % [
		Teams.name(0), int(s.get(0, 0)), int(s.get(1, 0)), Teams.name(1)]


# ------------------------------------------------------------------- process

func _process(delta: float) -> void:
	if mm == null or mm.match_over:
		return
	_hud_time += delta
	_hit_time -= delta
	_hitmarker.visible = _hit_time > 0.0
	_hitmarker.queue_redraw()
	_top_info.text = mm.mode.top_text() if mm.mode != null else ""
	_team_status.text = "%s: %d  %s: %d" % [
		Teams.name(0), _alive(0), Teams.name(1), _alive(1)]
	if _hud_time > 0.4:
		_hud_time = 0.0
		_task_label.text = mm.mode.task_text() if mm.mode != null else ""
		_update_capture_panel()
	_update_death_overlay()
	if _minimap != null:
		_minimap.queue_redraw()


func _alive(team: int) -> int:
	var n := 0
	for agent in mm.agents:
		if agent.team_id == team and agent.alive:
			n += 1
	return n


func _player_point() -> CapturePoint:
	var player := mm.player_agent
	if player == null:
		return null
	for point in mm.capture_points:
		if player.global_position.distance_to(point.global_position) <= CapturePoint.RADIUS + 0.5:
			return point
	return null


func _update_capture_panel() -> void:
	var point := _player_point()
	if point == null:
		_capture_panel.visible = false
		return
	_capture_panel.visible = true
	var owner_text := Teams.name(point.owner_team) if point.owner_team >= 0 else L10n.t("neutral")
	var status := L10n.t("contested") if point.contested else owner_text
	_capture_title.text = "%s  •  %s" % [point.label, status]
	_capture_title.add_theme_color_override("font_color", point.status_color())
	_capture_bar.value = point.progress


func _update_death_overlay() -> void:
	var player := mm.player_agent
	if player == null:
		return
	_death_overlay.visible = not player.alive
	if player.alive:
		return
	_death_label.text = L10n.t("eliminated_by")
	if mm.mode != null and not mm.mode.wants_respawn():
		_respawn_label.text = "..."
	else:
		_respawn_label.text = "%s %d" % [L10n.t("respawn_in"), int(ceil(mm.respawn_left(player)))]


# ----------------------------------------------------------------- end screen

func _show_end(result: Dictionary) -> void:
	if _end_screen != null:
		return
	_end_screen = preload("res://scripts/ui/match_end_screen.gd").new() as Control
	_root.add_child(_end_screen)
	_end_screen.call("setup", result)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


# -------------------------------------------------------------------- minimap

class Minimap extends Control:
	var hud: CanvasLayer
	const RANGE := 42.0

	func _init(parent: CanvasLayer) -> void:
		hud = parent

	func _draw() -> void:
		var mm: MatchManager = hud.mm
		if mm == null or mm.player_agent == null:
			return
		var player := mm.player_agent
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.5
		draw_circle(center, radius, Color(0.05, 0.07, 0.09, 0.75))
		draw_arc(center, radius, 0, TAU, 48, Color(1, 1, 1, 0.18), 1.5)
		var scale_px := radius / RANGE

		for point in mm.capture_points:
			var pos := _to_map(point.global_position, player.global_position, center, scale_px)
			var col: Color = point.status_color()
			draw_circle(pos, 6.0, Color(col, 0.85))
			draw_arc(pos, 6.0, 0, TAU, 16, Color(0, 0, 0, 0.6), 1.0)

		if mm.mode != null and mm.mode.mode_id() == "data_retrieval":
			var core: DataObject = mm.mode.core
			if core != null and is_instance_valid(core):
				var pos := _to_map(core.global_position, player.global_position, center, scale_px)
				draw_circle(pos, 5.0, Color(0.4, 0.85, 1.0))

		for agent in mm.agents:
			if agent == player or not agent.alive:
				continue
			var dist := player.global_position.distance_to(agent.global_position)
			var friendly: bool = agent.team_id == player.team_id
			if not friendly and dist > 28.0:
				continue
			var pos := _to_map(agent.global_position, player.global_position, center, scale_px)
			var col := Teams.color(agent.team_id) if friendly else Color(0.9, 0.25, 0.2)
			draw_circle(pos, 3.5, col)

		draw_circle(center, 4.0, Color(1, 1, 1, 0.95))
		var dir := -player.transform.basis.z
		draw_line(center, center + Vector2(dir.x, dir.z).normalized() * 12.0, Color(1, 1, 1, 0.8), 2.0)

	func _to_map(world_pos: Vector3, player_pos: Vector3, center: Vector2, scale_px: float) -> Vector2:
		var rel := Vector2(world_pos.x - player_pos.x, world_pos.z - player_pos.z)
		rel = rel.limit_length(RANGE)
		return center + rel * scale_px
