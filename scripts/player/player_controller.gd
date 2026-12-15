class_name PlayerController
extends AgentBase
## First-person player: WASD movement, sprint, crouch, jump, smooth mouse
## look, weapon switching (1-6 / mouse wheel), auto and semi trigger,
## aim-down-sights on the right mouse button, view-model with bob, sway and
## per-weapon recoil, interactions on E.

signal health_changed(health: int)
signal hitmarker
signal interact_hint_changed(text: String)
signal weapon_changed(weapon_name: String, fire_mode: String)

const WALK_SPEED := 4.3
const RUN_SPEED := 7.2
const CROUCH_SPEED := 2.2
const ACCEL := 12.0
const AIR_ACCEL := 3.0
const JUMP_VELOCITY := 5.2
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.15
const BASE_FOV := 78.0
const VIEW_HIP := Vector3(0.26, -0.24, -0.42)
const VIEW_ADS := Vector3(0.0, -0.17, -0.3)

var camera: Camera3D
var camera_pivot: Node3D
var viewmodel: Node3D

var health := 100
var _pitch := 0.0
var _crouching := false
var _bob_time := 0.0
var _recoil := 0.0
var _shape: CollisionShape3D
var was_on_floor_last := true
var _aiming := false
var _ads_k := 0.0
var _gun_holder: Node3D
var _sway := Vector2.ZERO


func _ready() -> void:
	super._ready()
	add_to_group("players")
	agent_name = L10n.t("you")
	_build_body()
	_build_camera()
	set_weapon(weapon_index)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _build_body() -> void:
	_shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = STAND_HEIGHT
	_shape.shape = capsule
	_shape.position = Vector3(0, STAND_HEIGHT * 0.5, 0)
	add_child(_shape)
	model = HumanoidModelGlb.new(team_id)
	model.visible = false
	add_child(model)


func _build_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 1.62, 0)
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.fov = BASE_FOV
	camera.near = 0.08
	camera.far = float(Settings.video.get("draw_distance", 250.0))
	camera_pivot.add_child(camera)
	camera.current = true


func _build_viewmodel() -> void:
	viewmodel = Node3D.new()
	viewmodel.position = VIEW_HIP
	camera.add_child(viewmodel)
	if _gun_holder != null:
		_gun_holder.free()
	_gun_holder = WeaponDefs.build_model(weapon)
	viewmodel.add_child(_gun_holder)
	var scaled: Vector3 = _gun_holder.get_meta("scaled_size", Vector3(0.06, 0.1, 0.5))
	_gun_holder.position = Vector3(0, 0, float(weapon.get("vm_zback", 0.2)) - scaled.z * 0.5)
	_gun_holder.rotation = (weapon.get("vm_rot", Vector3.ZERO) as Vector3) * PI / 180.0


func get_weapon_id() -> String:
	return str(weapon.get("id", "rifle"))


func get_fire_mode() -> String:
	return WeaponDefs.fire_mode(weapon)


func cycle_weapon(dir: int) -> void:
	set_weapon(weapon_index + dir)


func set_weapon(index: int) -> void:
	super.set_weapon(index)
	if _build_viewmodel_ready():
		_build_viewmodel()
	weapon_changed.emit(str(weapon.get("name", "")), get_fire_mode())


func _build_viewmodel_ready() -> bool:
	return camera != null and is_inside_tree()


# ------------------------------------------------------------------ process

func _physics_process(delta: float) -> void:
	_tag_cd = maxf(_tag_cd - delta, 0.0)
	if not alive or frozen:
		velocity.x = move_toward(velocity.x, 0, ACCEL * delta)
		velocity.z = move_toward(velocity.z, 0, ACCEL * delta)
		if not is_on_floor():
			velocity.y -= _gravity() * delta
		move_and_slide()
		return

	_aiming = Input.is_action_pressed("aim") and not _crouching
	_update_crouch(delta)
	_update_move(delta)
	_update_auto_fire()
	_update_interact(delta)
	_update_viewmodel(delta)
	var hspeed := Vector2(velocity.x, velocity.z).length()
	_update_footsteps(delta, hspeed)


func _update_move(delta: float) -> void:
	var on_floor := is_on_floor()
	if on_floor:
		if Input.is_action_just_pressed("jump") and not _crouching:
			velocity.y = JUMP_VELOCITY
			GameAudio.play_sfx("jump")
	else:
		velocity.y -= _gravity() * delta

	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var forward := -transform.basis.z
	var right := transform.basis.x
	var wish := (right * input_vec.x + forward * (-input_vec.y))
	wish.y = 0.0
	wish = wish.normalized() if wish.length() > 0.01 else Vector3.ZERO

	var sprinting := Input.is_action_pressed("sprint") and input_vec.y < -0.1 and not _crouching and not _aiming
	var target_speed := RUN_SPEED if sprinting else (CROUCH_SPEED if _crouching else WALK_SPEED)
	target_speed *= float(weapon.get("move_mult", 1.0))
	if _aiming:
		target_speed *= 0.6
	if carrying:
		target_speed *= 0.78
	var accel := ACCEL if on_floor else AIR_ACCEL
	var target_vel := wish * target_speed
	velocity.x = move_toward(velocity.x, target_vel.x, accel * target_speed * delta * 0.6)
	velocity.z = move_toward(velocity.z, target_vel.z, accel * target_speed * delta * 0.6)

	move_and_slide()
	if is_on_floor() and not was_on_floor_last:
		GameAudio.play_sfx("land")
		if model:
			model.notify_land()
	was_on_floor_last = on_floor
	if model:
		model.set_locomotion(Vector2(velocity.x, velocity.z).length())
		model.set_crouched(_crouching)
		model.set_airborne(not is_on_floor())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and alive and not frozen:
		var motion := event as InputEventMouseMotion
		var ads_soft := 1.0 - _ads_k * 0.35
		var sens := 0.0022 * float(Settings.controls.get("mouse_sensitivity", 1.6)) * ads_soft
		rotate_y(-motion.relative.x * sens)
		var pitch_dir := 1.0 if bool(Settings.controls.get("mouse_inverted", false)) else -1.0
		_pitch = clampf(_pitch + motion.relative.y * sens * pitch_dir, deg_to_rad(-89), deg_to_rad(89))
		camera_pivot.rotation.x = _pitch
		_sway = Vector2(clampf(_sway.x - motion.relative.x * 0.00004, -0.02, 0.02),
			clampf(_sway.y - motion.relative.y * 0.00004, -0.02, 0.02))
	elif event.is_action_pressed("fire") and alive and not frozen:
		if not bool(weapon.get("auto", false)):
			_try_fire()
		elif can_fire():
			_try_fire()
	elif event.is_action_pressed("weapon_next") and alive:
		cycle_weapon(1)
	elif event.is_action_pressed("weapon_prev") and alive:
		cycle_weapon(-1)
	else:
		for slot in WeaponDefs.count():
			if event.is_action_pressed("weapon_%d" % (slot + 1)):
				set_weapon(slot)
				break


func _update_auto_fire() -> void:
	if not bool(weapon.get("auto", false)):
		return
	if Input.is_action_pressed("fire") and can_fire():
		_try_fire()


func _gravity() -> float:
	return float(ProjectSettings.get_setting("physics/3d/default_gravity", 14.0))


func _update_crouch(delta: float) -> void:
	var want := Input.is_action_pressed("crouch") and is_on_floor()
	if want == _crouching:
		return
	_crouching = want
	var target_h := CROUCH_HEIGHT if _crouching else STAND_HEIGHT
	var capsule := _shape.shape as CapsuleShape3D
	capsule.height = target_h
	_shape.position = Vector3(0, target_h * 0.5, 0)
	var target_cam := 1.05 if _crouching else 1.62
	var tween := create_tween()
	tween.tween_property(camera_pivot, "position:y", target_cam, 0.12)


func _current_spread() -> float:
	var base := float(weapon.get("spread", 0.02))
	var ads := float(weapon.get("ads_spread", base))
	var spread := lerpf(base, ads, _ads_k)
	var hspeed := Vector2(velocity.x, velocity.z).length()
	spread *= 1.0 + minf(hspeed * 0.06, 0.8)
	if not is_on_floor():
		spread *= 1.8
	return spread


func _try_fire() -> void:
	if not can_fire():
		return
	var from := camera.global_position
	var dir := -camera.global_transform.basis.z
	var spread := _current_spread()
	_update_flash(from + dir * 0.6, dir)
	var hit_enemy := fire_tag(from, dir, spread)
	if hit_enemy:
		hitmarker.emit()
	_recoil = clampf(_recoil + float(weapon.get("recoil", 1.0)) * 0.5, 0.0, 2.0)
	var kick := float(weapon.get("recoil", 1.0)) * 0.008
	var tween := create_tween()
	tween.tween_property(camera_pivot, "rotation:x", _pitch + kick, 0.04)
	tween.tween_property(camera_pivot, "rotation:x", _pitch, 0.12)


func _update_viewmodel(delta: float) -> void:
	_ads_k = move_toward(_ads_k, 1.0 if _aiming else 0.0, delta * 7.0)
	var target_fov := BASE_FOV / float(weapon.get("zoom", 1.2)) if _aiming else BASE_FOV
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-12.0 * delta))

	var hspeed := Vector2(velocity.x, velocity.z).length()
	_bob_time += delta * (1.0 + hspeed * 1.4)
	var bob_scale := 0.006 * minf(hspeed, 7.0) * (1.0 - _ads_k * 0.8)
	var bob := Vector3(
		sin(_bob_time * 1.7) * bob_scale,
		absf(cos(_bob_time * 1.7)) * bob_scale * 1.3 - 0.004 * (1.0 - _ads_k),
		0.0)
	_recoil = maxf(_recoil - delta * 6.0, 0.0)
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-6.0 * delta))

	var hip := VIEW_HIP
	var ads := VIEW_ADS
	if weapon.get("id") == "pistol" or weapon.get("id") == "knife":
		ads.y = -0.14
		ads.z = -0.26
	var base := hip.lerp(ads, _ads_k)
	viewmodel.position = viewmodel.position.lerp(base + bob + Vector3(0, 0, _recoil * 0.05), 1.0 - exp(-16.0 * delta))
	viewmodel.rotation.x = _recoil * 0.1 + _sway.y
	viewmodel.rotation.y = _sway.x
	viewmodel.rotation.z = _sway.x * 0.6
	if model:
		model.set_aim_pitch(_pitch)


func _update_interact(_delta: float) -> void:
	var best: Node = null
	var best_dist := 2.6
	for node in get_tree().get_nodes_in_group("interactable"):
		if node is Node3D:
			var d := global_position.distance_to((node as Node3D).global_position)
			if d < best_dist and node.has_method("can_interact") and node.call("can_interact", self):
				best_dist = d
				best = node
	if best != null:
		interact_hint_changed.emit(str(best.call("interact_hint")))
		if Input.is_action_just_pressed("interact"):
			best.call("interact", self)
	else:
		interact_hint_changed.emit("")


func take_damage(amount: int) -> void:
	health = maxi(health - amount, 0)
	health_changed.emit(health)
