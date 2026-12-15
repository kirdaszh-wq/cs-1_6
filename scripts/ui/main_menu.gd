extends Control
## Main menu: animated 3D character preview, profile panel and navigation.

const ACCENT := UITheme.ACCENT

var content: Control
var _overlay: Control = null
var _preview_model: HumanoidModelGlb
var _preview_viewport: SubViewport


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_preview()
	_build_content()
	_build_hint()
	GameAudio.play_music("music_menu")
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = UITheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var tex := TextureRect.new()
	tex.texture = ProceduralTextures.albedo("metal")
	tex.stretch_mode = TextureRect.STRETCH_TILE
	tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	tex.modulate = Color(1, 1, 1, 0.05)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tex)
	var vignette := ColorRect.new()
	vignette.color = Color(0, 0, 0, 0.25)
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)


func _build_preview() -> void:
	_preview_viewport = SubViewport.new()
	_preview_viewport.size = Vector2i(640, 800)
	_preview_viewport.own_world_3d = true
	_preview_viewport.transparent_bg = true
	_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_preview_viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.62)
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	_preview_viewport.add_child(we)

	var key_light := DirectionalLight3D.new()
	key_light.rotation = Vector3(deg_to_rad(-35), deg_to_rad(30), 0)
	key_light.light_energy = 1.4
	key_light.light_color = Color(1.0, 0.9, 0.75)
	_preview_viewport.add_child(key_light)
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(deg_to_rad(-20), deg_to_rad(200), 0)
	rim.light_energy = 0.7
	rim.light_color = Color(0.4, 0.6, 1.0)
	_preview_viewport.add_child(rim)

	var floor_mesh := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.4
	disc.bottom_radius = 1.6
	disc.height = 0.12
	floor_mesh.mesh = disc
	floor_mesh.material_override = MaterialsLib.get_mat("concrete", 1.0)
	_preview_viewport.add_child(floor_mesh)

	_preview_model = HumanoidModelGlb.new(randi() % 2)
	_preview_viewport.add_child(_preview_model)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.35, 3.1)
	cam.fov = 42
	_preview_viewport.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, 0.95, 0))


func _process(delta: float) -> void:
	if _preview_model != null:
		_preview_model.rotation.y += delta * 0.5
		_preview_model.set_locomotion(0.0)


func _build_content() -> void:
	content = Control.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(content)

	# Left column: logo + navigation
	var left := VBoxContainer.new()
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 90
	left.offset_top = 90
	left.offset_bottom = -70
	left.offset_right = 480
	left.add_theme_constant_override("separation", 12)
	content.add_child(left)

	var logo := UITheme.make_label("CLASSIC STRIKE", 64, ACCENT)
	left.add_child(logo)
	var sub := UITheme.make_label("COMPETITIVE TEAM OPERATIONS", 18, UITheme.DIM)
	left.add_child(sub)
	left.add_child(UITheme.hsep(26))

	_add_menu_button(left, L10n.t("play"), func(): _open_overlay(preload("res://scripts/ui/play_menu.gd").new()))
	_add_menu_button(left, L10n.t("practice"), _on_practice)
	_add_menu_button(left, L10n.t("maps"), func(): _open_overlay(preload("res://scripts/ui/maps_menu.gd").new()))
	_add_menu_button(left, L10n.t("statistics"), func(): _open_overlay(preload("res://scripts/ui/statistics_menu.gd").new()))
	_add_menu_button(left, L10n.t("settings"), func(): _open_overlay(preload("res://scripts/ui/settings_menu.gd").new()))
	_add_menu_button(left, L10n.t("exit"), func(): get_tree().quit())

	# Right column: 3D preview + profile
	var right := VBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right.offset_left = -520
	right.offset_right = -90
	right.offset_top = 70
	right.offset_bottom = -70
	right.add_theme_constant_override("separation", 14)
	content.add_child(right)

	var preview_panel := PanelContainer.new()
	preview_panel.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.06, 0.08, 0.1, 0.5), Color(1, 1, 1, 0.05), 1, 14, 6))
	right.add_child(preview_panel)
	var preview_tex := TextureRect.new()
	preview_tex.texture = _preview_viewport.get_texture()
	preview_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview_tex.custom_minimum_size = Vector2(0, 430)
	preview_panel.add_child(preview_tex)

	var profile_panel := PanelContainer.new()
	profile_panel.add_theme_stylebox_override("panel", UITheme.panel_style())
	right.add_child(profile_panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	profile_panel.add_child(pv)
	pv.add_child(UITheme.make_label(L10n.t("profile"), 22, ACCENT))
	var s: Dictionary = Profile.stats
	var winrate := 0.0
	if int(s["matches"]) > 0:
		winrate = 100.0 * int(s["wins"]) / int(s["matches"])
	var lines := [
		"%s: %d" % [L10n.t("matches"), int(s["matches"])],
		"%s: %d   %s: %d" % [L10n.t("wins"), int(s["wins"]), L10n.t("losses"), int(s["losses"])],
		"Win rate: %.0f%%" % winrate,
		"%s: %d" % [L10n.t("personal_score"), int(s["total_points"])],
		"%s: %s" % [L10n.t("time_played"), L10n.fmt_time(int(s["time_played_sec"]))],
	]
	for line in lines:
		pv.add_child(UITheme.make_label(line, 18))

	var last_panel := PanelContainer.new()
	last_panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.PANEL_LIGHT))
	right.add_child(last_panel)
	var lv := VBoxContainer.new()
	last_panel.add_child(lv)
	lv.add_child(UITheme.make_label(L10n.t("last_result"), 20, ACCENT))
	lv.add_child(UITheme.make_label(_last_result_text(), 18, UITheme.DIM))


func _last_result_text() -> String:
	var last: Dictionary = Profile.stats.get("last_result", {})
	if last.is_empty():
		return L10n.t("no_data")
	var outcome := L10n.t("draw")
	match int(last.get("won", -1)):
		1: outcome = L10n.t("victory")
		0: outcome = L10n.t("defeat")
	return "%s • %s • %s: %d" % [outcome, str(last.get("map_id", "?")), L10n.t("personal_score"), int(last.get("score", 0))]


func _build_hint() -> void:
	var hint := UITheme.make_label("v1.0  •  Godot 4", 14, Color(1, 1, 1, 0.25))
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 16
	hint.offset_top = -34
	hint.offset_bottom = -10
	add_child(hint)


func _add_menu_button(parent: Control, text: String, action: Callable) -> void:
	var b := UITheme.make_button(text, 30)
	b.custom_minimum_size = Vector2(330, 56)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(action)
	b.pivot_offset = Vector2(0, 28)
	b.mouse_entered.connect(func():
		var t := b.create_tween()
		t.tween_property(b, "scale", Vector2(1.04, 1.04), 0.12))
	b.mouse_exited.connect(func():
		var t := b.create_tween()
		t.tween_property(b, "scale", Vector2.ONE, 0.12))
	parent.add_child(b)


func _on_practice() -> void:
	Game.start_match(
		str(Game.session["mode_id"]), str(Game.session["map_id"]),
		3, "easy", 60, str(Game.session["team_choice"]), true)


func _open_overlay(overlay: Control) -> void:
	if _overlay != null:
		return
	_overlay = overlay
	add_child(overlay)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.visible = false
	if overlay.has_signal("close_requested"):
		overlay.close_requested.connect(_close_overlay)


func _close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	content.visible = true
