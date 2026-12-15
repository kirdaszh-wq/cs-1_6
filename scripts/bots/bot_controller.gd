class_name BotController
extends AgentBase
## Bot with NavigationAgent3D pathing and a state machine.
## Difficulty changes decision rate, vision, aim time and spread - never
## unfair advantages like wallhacks: every target requires line of sight.

enum State { MOVE_TO_OBJECTIVE, HOLD_AREA, ENGAGE, IDLE }

const PROFILE := {
	"easy": {"decide": 1.2, "view": 20.0, "aim_time": 1.1, "spread": 0.10, "speed": 3.6},
	"normal": {"decide": 0.7, "view": 30.0, "aim_time": 0.65, "spread": 0.055, "speed": 4.4},
	"hard": {"decide": 0.4, "view": 40.0, "aim_time": 0.35, "spread": 0.03, "speed": 5.2},
}

var difficulty := "normal"
var mm: Node = null
var state: int = State.IDLE

var _nav: NavigationAgent3D
var _decide_timer := 0.0
var _target: AgentBase = null
var _aim_timer := 0.0
var _hold_pos := Vector3.ZERO
var _stuck_timer := 0.0
var _last_pos := Vector3.ZERO
var _patrol_i := 0
var _aim_pitch := 0.0

## Weapons bots may pick per difficulty: light guns for easy bots,
## full-auto rifles and machine guns for hard ones.
const WEAPON_POOL := {
	"easy": ["pistol", "shotgun", "knife"],
	"normal": ["smg", "rifle", "shotgun"],
	"hard": ["rifle", "mg", "smg"],
}


func _ready() -> void:
	super._ready()
	add_to_group("bots")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)
	model = HumanoidModelGlb.new(team_id)
	add_child(model)
	var pool: Array = WEAPON_POOL.get(difficulty, WEAPON_POOL["normal"])
	set_weapon(_weapon_index_of(str(pool[randi() % pool.size()])))
	_nav = NavigationAgent3D.new()
	_nav.radius = 0.45
	_nav.height = 1.9
	_nav.path_desired_distance = 0.6
	_nav.target_desired_distance = 0.8
	add_child(_nav)


func profile() -> Dictionary:
	return PROFILE.get(difficulty, PROFILE["normal"])


func _weapon_index_of(id: String) -> int:
	for i in WeaponDefs.count():
		if str(WeaponDefs.get_def(i).get("id")) == id:
			return i
	return 0


# ------------------------------------------------------------------- process

func _physics_process(delta: float) -> void:
	if not alive or frozen:
		if not is_on_floor():
			velocity.y -= _gravity() * delta
		velocity.x = move_toward(velocity.x, 0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 10.0 * delta)
		move_and_slide()
		return

	_decide_timer -= delta
	if _decide_timer <= 0.0:
		_decide_timer = float(profile()["decide"]) * randf_range(0.8, 1.25)
		_decide()

	if _target != null and _target.alive:
		_engage(delta)
	else:
		_target = null
		_aim_pitch = lerpf(_aim_pitch, 0.0, 6.0 * delta)
		_travel(delta)
	if model != null:
		model.set_aim_pitch(_aim_pitch)

	var hspeed := Vector2(velocity.x, velocity.z).length()
	_update_footsteps(delta, hspeed)
	if model != null:
		model.set_locomotion(hspeed)
		model.set_airborne(not is_on_floor())


func _gravity() -> float:
	return float(ProjectSettings.get_setting("physics/3d/default_gravity", 14.0))


# ------------------------------------------------------------------ decisions

func _decide() -> void:
	_scan_for_enemy()
	if _target != null:
		state = State.ENGAGE
		_aim_timer = 0.0
		return
	if mm == null or mm.mode == null:
		return
	_objective_guard()
	var objective: Dictionary = mm.mode.objective_for(self)
	var pos: Vector3 = objective.get("pos", global_position)
	var type: String = objective.get("type", "move")

	match type:
		"hold":
			state = State.HOLD_AREA
			_hold_pos = pos
			_nav.target_position = pos
		"patrol":
			state = State.MOVE_TO_OBJECTIVE
			_nav.target_position = _random_patrol()
		_:
			state = State.MOVE_TO_OBJECTIVE
			var jitter := Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2))
			_nav.target_position = pos + jitter
	if difficulty == "easy" and randf() < 0.25:
		_nav.target_position = _random_patrol()


func _objective_guard() -> void:
	if mm == null:
		return
	var layout: Dictionary = mm.map_layout()
	var points: Array = layout.get("patrol_points", [])
	if points.is_empty():
		return
	_patrol_i = randi() % points.size()


func _random_patrol() -> Vector3:
	if mm == null:
		return global_position
	var points: Array = mm.map_layout().get("patrol_points", [])
	if points.is_empty():
		return global_position
	_patrol_i = (_patrol_i + 1) % points.size()
	return points[_patrol_i]


func _scan_for_enemy() -> void:
	_target = null
	var best_dist := float(profile()["view"])
	var eye := _eye_pos()
	for node in get_tree().get_nodes_in_group("agents"):
		var other := node as AgentBase
		if other == null or other == self or not other.alive or other.team_id == team_id:
			continue
		var d := global_position.distance_to(other.global_position)
		if d > best_dist:
			continue
		if _has_line_of_sight(eye, other.global_position + Vector3(0, 1.2, 0)):
			best_dist = d
			_target = other


func _has_line_of_sight(from: Vector3, to: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return space.intersect_ray(query).is_empty()


func _eye_pos() -> Vector3:
	return global_position + Vector3(0, 1.55, 0)


# ------------------------------------------------------------------- actions

func _travel(delta: float) -> void:
	if state == State.HOLD_AREA:
		var to_hold := _hold_pos - global_position
		to_hold.y = 0
		if to_hold.length() > 1.2:
			_move_along_path(float(profile()["speed"]) * 0.7, delta)
		else:
			velocity.x = move_toward(velocity.x, 0, 8.0 * delta)
			velocity.z = move_toward(velocity.z, 0, 8.0 * delta)
			move_and_slide()
			return
	else:
		_move_along_path(float(profile()["speed"]), delta)
	_apply_gravity_and_slide(delta)
	_check_stuck()


func _move_along_path(speed: float, delta: float) -> void:
	if _nav.is_navigation_finished():
		if state == State.MOVE_TO_OBJECTIVE:
			_decide_timer = minf(_decide_timer, 0.2)
		velocity.x = move_toward(velocity.x, 0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 8.0 * delta)
		return
	var next := _nav.get_next_path_position()
	var dir := next - global_position
	dir.y = 0
	if dir.length() > 0.05:
		dir = dir.normalized()
		var carry_mult := 0.78 if carrying else 1.0
		velocity.x = dir.x * speed * carry_mult
		velocity.z = dir.z * speed * carry_mult
		var target_yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 6.0 * delta)
	_separate_from_allies()


func _separate_from_allies() -> void:
	for node in get_tree().get_nodes_in_group("agents"):
		var other := node as AgentBase
		if other == null or other == self or not other.alive:
			continue
		var push := global_position - other.global_position
		push.y = 0
		var d := push.length()
		if d < 1.1 and d > 0.01:
			velocity += push.normalized() * (1.1 - d) * 3.0


func _apply_gravity_and_slide(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity() * delta
	velocity.y = clampf(velocity.y, -30.0, 12.0)
	move_and_slide()


func _check_stuck() -> void:
	var moved := global_position.distance_to(_last_pos)
	_last_pos = global_position
	if moved < 0.05:
		_stuck_timer += float(profile()["decide"])
		if _stuck_timer > 1.5:
			_stuck_timer = 0.0
			state = State.MOVE_TO_OBJECTIVE
			_nav.target_position = _random_patrol()
	else:
		_stuck_timer = 0.0


func _engage(delta: float) -> void:
	var target_pos := _target.global_position + Vector3(0, 1.2, 0)
	var eye := _eye_pos()
	var dist := global_position.distance_to(_target.global_position)
	var look_dir := (target_pos - eye).normalized()
	var target_yaw := atan2(-look_dir.x, -look_dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 8.0 * delta)
	_aim_pitch = lerpf(_aim_pitch, atan2(look_dir.y, Vector2(look_dir.x, look_dir.z).length()), 8.0 * delta)

	if not _has_line_of_sight(eye, target_pos):
		_target = null
		state = State.MOVE_TO_OBJECTIVE
		_nav.target_position = target_pos
		return

	_aim_timer += delta
	if dist > 16.0:
		_move_along_path(float(profile()["speed"]), delta)
	else:
		velocity.x = move_toward(velocity.x, 0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 8.0 * delta)
	_separate_from_allies()
	_apply_gravity_and_slide(delta)

	if _aim_timer >= float(profile()["aim_time"]) and can_fire():
		var spread := float(profile()["spread"]) + float(weapon.get("spread", 0.02)) * 0.5
		var dir := (target_pos - eye).normalized()
		_update_flash(eye, dir)
		var hit := fire_tag(eye, dir, spread)
		if hit:
			_aim_timer = float(profile()["aim_time"]) * 0.5
