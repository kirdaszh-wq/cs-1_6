class_name HumanoidModelGlb
extends Node3D
## Rigged humanoid built from the imported FREEscene GLB character.
## Variant A (beanie outfit) is used by team 0, variant B (helmet outfit)
## by team 1. Locomotion, crouch, jump, land and death are animated
## procedurally by rotating DEF-* bones, so no animation clips are needed.

const CHAR_SCENE := preload("res://assets/models/characters/free_scene.glb")
const MODEL_SCALE := 0.85
const HEIGHT := 1.84

const BONE_LIST := [
	"DEF-pelvis", "DEF-spine", "DEF-Chest", "DEF-head",
	"DEF-arm.L", "DEF-arm.R", "DEF-lowerarm.L", "DEF-lowerarm.R",
	"DEF-leg.L", "DEF-leg.R", "DEF-shin-L", "DEF-shin-R",
	"DEF-foot.L", "DEF-foot.R",
]

var _skeleton: Skeleton3D
var _bone_idx := {}
var _rest_q := {}
var _rest_pos: Vector3
var _axis := {}
var _cur := {}
var _tgt := {}
var _pelvis_dy := 0.0
var _pelvis_dy_cur := 0.0

var _phase := 0.0
var _speed := 0.0
var _crouched := false
var _airborne := false
var _land_timer := 0.0
var _dead := false
var _visual: Node3D
var _aim_pitch := 0.0
var _aim_pitch_cur := 0.0
var _weapon_pivot: Node3D
var _weapon_id := ""

## Whole-arm hold angles per weapon (radians). The rig is flat (every DEF
## bone hangs off the root), so rotating the arm chain by the same angle
## swings the arm rigidly while vertex blending keeps the joints closed.
const ARM_HOLD_SWAY := 0.06
const ARM_PITCH_GAIN := 0.8

## Bone name suffixes used by imported duplicate rigs ("_2" for the
## second character in the source scene).
const BONE_SUFFIXES := ["", "_2", ".001"]


func _find_bone_any(bone_name: String) -> int:
	for suffix in BONE_SUFFIXES:
		var idx := _skeleton.find_bone(bone_name + suffix)
		if idx >= 0:
			return idx
	return -1


func _init(team_id := 0) -> void:
	_visual = Node3D.new()
	_visual.rotation.y = PI
	_visual.scale = Vector3.ONE * MODEL_SCALE
	add_child(_visual)
	var inst: Node3D = CHAR_SCENE.instantiate()
	_visual.add_child(inst)
	var variant_a: Node3D = inst.get_node_or_null("Armature")
	var variant_b: Node3D = inst.get_node_or_null("Armature_001")
	var keep: Node3D = variant_b if team_id == 1 else variant_a
	var drop: Node3D = variant_a if team_id == 1 else variant_b
	if keep == null:
		push_error("HumanoidModelGlb: character rig not found in free_scene.glb")
		return
	if drop != null:
		drop.free()
	keep.position.x = 0.0
	for child in keep.get_children():
		if child is Skeleton3D:
			_skeleton = child
			break
	if _skeleton == null:
		push_error("HumanoidModelGlb: Skeleton3D not found under character armature")
		return
	_setup_rig()
	_add_team_marker(team_id)


func _setup_rig() -> void:
	for bone_name in BONE_LIST:
		var idx := _find_bone_any(bone_name)
		if idx < 0:
			continue
		_bone_idx[bone_name] = idx
	var pelvis: int = _bone_idx.get("DEF-pelvis", -1)
	if pelvis < 0:
		return
	_rest_pos = _skeleton.get_bone_rest(pelvis).origin
	for bone_name in _bone_idx:
		var idx: int = _bone_idx[bone_name]
		_rest_q[bone_name] = _skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()
		var parent := _skeleton.get_bone_parent(idx)
		var to_skeleton := Basis.IDENTITY
		if parent >= 0:
			to_skeleton = _skeleton.get_bone_global_rest(parent).basis
		_axis[bone_name] = to_skeleton.inverse() * Vector3.RIGHT
		_cur[bone_name] = 0.0
		_tgt[bone_name] = 0.0
	_skeleton.force_update_all_bone_transforms()


func _add_team_marker(team_id: int) -> void:
	var chest: int = _bone_idx.get("DEF-Chest", -1)
	if chest < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = _skeleton.get_bone_name(chest)
	_skeleton.add_child(att)
	var chest_gp := _skeleton.get_bone_global_pose(chest)
	var desired := Transform3D(Basis.IDENTITY, chest_gp.origin)
	att.transform = chest_gp.affine_inverse() * desired
	for offset_z in [-0.16, 0.16]:
		var band := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.30, 0.06, 0.02)
		band.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Teams.color(team_id)
		mat.emission_enabled = true
		mat.emission = Teams.color(team_id)
		mat.emission_energy_multiplier = 1.6
		band.material_override = mat
		band.position = Vector3(0, 0.12, offset_z)
		att.add_child(band)


func _has_rig() -> bool:
	return _skeleton != null and not _bone_idx.is_empty()


# ------------------------------------------------------------------ animation

func _process(delta: float) -> void:
	if _dead or not _has_rig():
		return
	_phase += delta * (2.0 + _speed * 1.6)
	_land_timer = maxf(_land_timer - delta, 0.0)

	if _airborne:
		_pose_air()
	elif _land_timer > 0.0:
		_pose_land()
	elif _crouched:
		_pose_crouch()
	elif _speed > 4.5:
		_pose_run()
	elif _speed > 0.4:
		_pose_walk()
	else:
		_pose_idle()

	_apply_arm_hold()

	var k := 1.0 - exp(-14.0 * delta)
	_aim_pitch_cur = lerpf(_aim_pitch_cur, _aim_pitch, k)
	_pelvis_dy_cur = lerpf(_pelvis_dy_cur, _pelvis_dy, k)
	for bone_name in _cur:
		_cur[bone_name] = lerpf(_cur[bone_name], _tgt[bone_name], k)
	if _debug_arm_angle < 900.0:
		for bone_name in ["DEF-arm.R", "DEF-lowerarm.R", "DEF-hand.R", "DEF-arm.L", "DEF-lowerarm.L", "DEF-hand.L"]:
			if _cur.has(bone_name):
				_cur[bone_name] = _debug_arm_angle
	_apply_pose()
	_update_weapon_pivot(delta)


func _zero_targets() -> void:
	for bone_name in _tgt:
		_tgt[bone_name] = 0.0


## Weapon-ready arm pose. Overrides the locomotion arm swing so both hands
## always carry the gun; a light phase sway keeps it alive while moving.
func _apply_arm_hold() -> void:
	var def := {"hold": 0.95, "hold_left": 0.8}
	if _weapon_id != "":
		for w in WeaponDefs.WEAPONS:
			if w.get("id") == _weapon_id:
				def = w
				break
	var pitch := _aim_pitch_cur * ARM_PITCH_GAIN
	var sway := sin(_phase) * ARM_HOLD_SWAY * minf(_speed * 0.25, 1.0)
	var bob := absf(cos(_phase)) * 0.03 * minf(_speed * 0.3, 1.0)
	var hold: float = float(def.get("hold", 0.95)) + pitch - bob * 0.5
	var hold_left: float = float(def.get("hold_left", 0.8)) + pitch - bob * 0.5
	_set_target("DEF-arm.R", hold + sway * 0.4)
	_set_target("DEF-lowerarm.R", hold * 0.9)
	_set_target("DEF-hand.R", hold)
	_set_target("DEF-arm.L", hold_left - sway * 0.4)
	_set_target("DEF-lowerarm.L", hold_left * 1.05)
	_set_target("DEF-hand.L", hold_left)
	_set_target("DEF-spine", pitch * 0.25)
	_set_target("DEF-Chest", pitch * 0.2)


func _set_target(bone_name: String, angle: float) -> void:
	if _tgt.has(bone_name):
		_tgt[bone_name] = angle


func _pose_idle() -> void:
	_zero_targets()
	_pelvis_dy = sin(_phase * 0.8) * 0.012
	var sway := sin(_phase * 0.6) * 0.04
	_set_target("DEF-arm.L", -sway)
	_set_target("DEF-arm.R", sway)
	_set_target("DEF-spine", sin(_phase * 0.5) * 0.015)


func _pose_walk() -> void:
	_zero_targets()
	var swing := sin(_phase) * 0.55
	_pelvis_dy = absf(cos(_phase)) * 0.03
	_set_target("DEF-leg.L", -swing)
	_set_target("DEF-leg.R", swing)
	_set_target("DEF-shin-L", maxf(swing, 0.0) * 0.9 + 0.08)
	_set_target("DEF-shin-R", maxf(-swing, 0.0) * 0.9 + 0.08)
	_set_target("DEF-foot.L", -maxf(-swing, 0.0) * 0.5)
	_set_target("DEF-foot.R", -maxf(swing, 0.0) * 0.5)
	_set_target("DEF-arm.L", swing * 0.5)
	_set_target("DEF-arm.R", -swing * 0.5)
	_set_target("DEF-lowerarm.L", -0.35)
	_set_target("DEF-lowerarm.R", -0.35)
	_set_target("DEF-spine", 0.04)


func _pose_run() -> void:
	_zero_targets()
	var swing := sin(_phase * 1.35) * 0.85
	_pelvis_dy = absf(cos(_phase * 1.35)) * 0.05
	_set_target("DEF-leg.L", -swing)
	_set_target("DEF-leg.R", swing)
	_set_target("DEF-shin-L", maxf(swing, 0.0) * 1.25 + 0.15)
	_set_target("DEF-shin-R", maxf(-swing, 0.0) * 1.25 + 0.15)
	_set_target("DEF-foot.L", -maxf(-swing, 0.0) * 0.6)
	_set_target("DEF-foot.R", -maxf(swing, 0.0) * 0.6)
	_set_target("DEF-arm.L", swing * 0.7)
	_set_target("DEF-arm.R", -swing * 0.7)
	_set_target("DEF-lowerarm.L", -0.8)
	_set_target("DEF-lowerarm.R", -0.8)
	_set_target("DEF-spine", 0.14)
	_set_target("DEF-Chest", 0.08)


func _pose_crouch() -> void:
	_zero_targets()
	_pelvis_dy = -0.42
	_set_target("DEF-leg.L", -1.15)
	_set_target("DEF-leg.R", -1.05)
	_set_target("DEF-shin-L", 1.7)
	_set_target("DEF-shin-R", 1.6)
	_set_target("DEF-foot.L", -0.55)
	_set_target("DEF-foot.R", -0.55)
	_set_target("DEF-spine", 0.3)
	_set_target("DEF-Chest", 0.15)
	_set_target("DEF-arm.L", -0.45)
	_set_target("DEF-arm.R", -0.45)
	_set_target("DEF-lowerarm.L", -0.7)
	_set_target("DEF-lowerarm.R", -0.7)


func _pose_air() -> void:
	_zero_targets()
	_pelvis_dy = 0.0
	_set_target("DEF-leg.L", -0.6)
	_set_target("DEF-leg.R", 0.25)
	_set_target("DEF-shin-L", 0.9)
	_set_target("DEF-shin-R", 0.35)
	_set_target("DEF-arm.L", -1.1)
	_set_target("DEF-arm.R", -1.1)
	_set_target("DEF-lowerarm.L", -0.5)
	_set_target("DEF-lowerarm.R", -0.5)
	_set_target("DEF-spine", 0.06)


func _pose_land() -> void:
	_zero_targets()
	_pelvis_dy = -0.3
	_set_target("DEF-leg.L", -0.85)
	_set_target("DEF-leg.R", -0.85)
	_set_target("DEF-shin-L", 1.15)
	_set_target("DEF-shin-R", 1.15)
	_set_target("DEF-foot.L", -0.3)
	_set_target("DEF-foot.R", -0.3)
	_set_target("DEF-arm.L", -0.4)
	_set_target("DEF-arm.R", -0.4)
	_set_target("DEF-spine", 0.18)


func _apply_pose() -> void:
	var pelvis: int = _bone_idx.get("DEF-pelvis", -1)
	if pelvis >= 0:
		var rest_q: Quaternion = _rest_q["DEF-pelvis"]
		_skeleton.set_bone_pose_rotation(pelvis, rest_q)
		_skeleton.set_bone_pose_position(pelvis, _rest_pos + Vector3(0, _pelvis_dy_cur, 0))
	for bone_name in _cur:
		if bone_name == "DEF-pelvis":
			continue
		var idx: int = _bone_idx[bone_name]
		var rest_q: Quaternion = _rest_q[bone_name]
		var q: Quaternion = Quaternion(_axis[bone_name], _cur[bone_name]) * rest_q
		_skeleton.set_bone_pose_rotation(idx, q)
	_skeleton.force_update_all_bone_transforms()


# --------------------------------------------------------------------- inputs

func set_locomotion(speed: float) -> void:
	_speed = maxf(speed, 0.0)


## Test hook: force a rigid arm-raise angle on both arm chains.
var _debug_arm_angle := 999.0

func debug_set_arm_raise(angle: float) -> void:
	_debug_arm_angle = angle


func set_crouched(crouched: bool) -> void:
	_crouched = crouched


func set_airborne(airborne: bool) -> void:
	if airborne and not _airborne:
		_phase = 0.0
	_airborne = airborne


func notify_land() -> void:
	_airborne = false
	_land_timer = 0.28


func play_death() -> void:
	_dead = true
	var tween := create_tween()
	tween.tween_property(self, "rotation:x", -PI * 0.5, 0.4).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(self, "position:y", 0.12, 0.4)


func revive() -> void:
	_dead = false
	rotation = Vector3.ZERO
	position.y = 0.0
	visible = true
	_pelvis_dy_cur = 0.0
	if _has_rig():
		for bone_name in _cur:
			_cur[bone_name] = 0.0
			_tgt[bone_name] = 0.0


func eye_level() -> float:
	return 1.5 if not _crouched else 1.02


## Attaches a weapon from the catalogue at the grip anchor in front of the
## chest. The pivot follows aim pitch and the crouch offset, so the gun
## stays at the hands in every state. Returns false when unavailable.
func attach_weapon_id(weapon_id: String) -> bool:
	_weapon_id = weapon_id
	if not _has_rig():
		return false
	var def := {}
	for w in WeaponDefs.WEAPONS:
		if w.get("id") == weapon_id:
			def = w
			break
	if def.is_empty():
		return false
	if _weapon_pivot != null:
		_weapon_pivot.free()
		_weapon_pivot = null
	_weapon_pivot = Node3D.new()
	add_child(_weapon_pivot)
	_weapon_pivot.position = WeaponDefs.GRIP_POS
	var model := WeaponDefs.build_model(def)
	_weapon_pivot.add_child(model)
	return true


func set_aim_pitch(pitch: float) -> void:
	_aim_pitch = clampf(pitch, deg_to_rad(-75), deg_to_rad(75))


func _update_weapon_pivot(_delta: float) -> void:
	if _weapon_pivot == null:
		return
	_weapon_pivot.rotation.x = _aim_pitch_cur
	_weapon_pivot.position = WeaponDefs.GRIP_POS \
		+ Vector3(0, minf(_pelvis_dy_cur, 0.0) * 0.9, 0)
