class_name WeaponDefs
extends RefCounted
## Weapon catalogue: real Polygonal Modern Weapons FBX models with the
## shared diffuse atlas. Fire behaviour drives the elimination ("tag")
## combat: auto/semi trigger, rate of fire, effective range, spread and
## aim-down-sights zoom.

const ATLAS_TEXTURE := "res://assets/models/weapons/atlass_1_diffuse.png"

const WEAPONS: Array[Dictionary] = [
	{
		"id": "rifle", "name": "AR RIFLE",
		"model": "res://assets/models/weapons/rifle_1.fbx",
		"auto": true, "cooldown": 0.11, "range": 60.0,
		"spread": 0.020, "ads_spread": 0.006, "zoom": 1.35,
		"scale": 0.20, "move_mult": 0.95, "recoil": 1.0,
		"flip": false, "vm_pos": Vector3(0.17, -0.21, -0.30), "vm_rot": Vector3(0, -14, 0), "vm_zback": 0.32,
		"hold": 0.95, "hold_left": 0.80,
	},
	{
		"id": "smg", "name": "SMG-9",
		"model": "res://assets/models/weapons/submachine_gun_1.fbx",
		"auto": true, "cooldown": 0.075, "range": 35.0,
		"spread": 0.035, "ads_spread": 0.014, "zoom": 1.2,
		"scale": 0.22, "move_mult": 1.0, "recoil": 0.7,
		"flip": false, "vm_pos": Vector3(0.16, -0.20, -0.28), "vm_rot": Vector3(0, -12, 0), "vm_zback": 0.25,
		"hold": 0.9, "hold_left": 0.75,
	},
	{
		"id": "shotgun", "name": "PUMP SHOTGUN",
		"model": "res://assets/models/weapons/shotgun_1.fbx",
		"auto": false, "cooldown": 0.9, "range": 18.0,
		"spread": 0.085, "ads_spread": 0.05, "zoom": 1.1,
		"scale": 0.19, "move_mult": 0.9, "recoil": 2.2,
		"flip": false, "vm_pos": Vector3(0.17, -0.22, -0.30), "vm_rot": Vector3(0, -13, 0), "vm_zback": 0.30,
		"hold": 1.0, "hold_left": 0.85,
	},
	{
		"id": "pistol", "name": "9MM PISTOL",
		"model": "res://assets/models/weapons/pistol_1.fbx",
		"auto": false, "cooldown": 0.3, "range": 30.0,
		"spread": 0.03, "ads_spread": 0.012, "zoom": 1.15,
		"scale": 0.24, "move_mult": 1.05, "recoil": 0.8,
		"flip": false, "vm_pos": Vector3(0.18, -0.20, -0.30), "vm_rot": Vector3(0, -6, 0), "vm_zback": 0.10,
		"hold": 0.95, "hold_left": 0.35,
	},
	{
		"id": "mg", "name": "SUPPORT MG",
		"model": "res://assets/models/weapons/machine_gun_2.fbx",
		"auto": true, "cooldown": 0.13, "range": 70.0,
		"spread": 0.045, "ads_spread": 0.02, "zoom": 1.3,
		"scale": 0.19, "move_mult": 0.85, "recoil": 1.5,
		"flip": true, "vm_pos": Vector3(0.16, -0.22, -0.30), "vm_rot": Vector3(0, -12, 0), "vm_zback": 0.30,
		"hold": 1.0, "hold_left": 0.85,
	},
	{
		"id": "knife", "name": "COMBAT KNIFE",
		"model": "res://assets/models/weapons/knive_1.fbx",
		"auto": false, "cooldown": 0.55, "range": 2.4,
		"spread": 0.0, "ads_spread": 0.0, "zoom": 1.0,
		"scale": 0.2, "move_mult": 1.1, "recoil": 0.3,
		"flip": false, "vm_pos": Vector3(0.22, -0.18, -0.28), "vm_rot": Vector3(90, -30, 0), "vm_zback": 0.05,
		"hold": 0.9, "hold_left": 0.4,
	},
]

const GRIP_POS := Vector3(0.28, 1.12, -0.32)


static func count() -> int:
	return WEAPONS.size()


static func get_def(index: int) -> Dictionary:
	if WEAPONS.is_empty():
		return {}
	var i := wrapi(index, 0, WEAPONS.size())
	return WEAPONS[i]


static func fire_mode(def: Dictionary) -> String:
	return "AUTO" if bool(def.get("auto", false)) else "SEMI"


## Loads the weapon FBX, centres it on the grip and binds the shared
## diffuse atlas (source FBX files import without any material).
static func build_model(def: Dictionary) -> Node3D:
	var holder := Node3D.new()
	var path: String = def.get("model", "")
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("WeaponDefs: model missing " + path)
		return holder
	var scene: PackedScene = null
	if ResourceLoader.exists(path):
		scene = load(path)
	if scene != null and scene.can_instantiate():
		var model: Node3D = scene.instantiate()
		var aabb := combined_aabb(model)
		var scale_f := float(def.get("scale", 0.2))
		model.scale = Vector3.ONE * scale_f
		holder.add_child(model)
		if aabb.size.length() > 0.01:
			model.position = -aabb.get_center() * scale_f
		apply_material(model, atlas_material())
		holder.set_meta("scaled_size", aabb.size * scale_f)
	else:
		_build_fallback(holder)
		holder.set_meta("scaled_size", Vector3(0.06, 0.1, 0.55))
	if bool(def.get("flip", false)):
		holder.rotation.y = PI
	return holder


## Simple procedural gun used only when a weapon model cannot be loaded.
static func _build_fallback(holder: Node3D) -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.17, 0.19)
	dark.roughness = 0.5
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.06, 0.1, 0.55)
	body.mesh = body_mesh
	body.material_override = dark
	holder.add_child(body)
	var barrel := MeshInstance3D.new()
	var barrel_mesh := CylinderMesh.new()
	barrel_mesh.top_radius = 0.016
	barrel_mesh.bottom_radius = 0.016
	barrel_mesh.height = 0.4
	barrel.mesh = barrel_mesh
	barrel.material_override = dark
	barrel.rotation = Vector3(deg_to_rad(90), 0, 0)
	barrel.position = Vector3(0, 0.02, -0.4)
	holder.add_child(barrel)


static func atlas_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists(ATLAS_TEXTURE):
		mat.albedo_texture = load(ATLAS_TEXTURE)
	mat.roughness = 0.55
	mat.metallic = 0.15
	return mat


static func apply_material(root: Node, mat: Material) -> void:
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			(n as MeshInstance3D).material_override = mat
		for c in n.get_children():
			stack.push_back(c)


static func combined_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var ab: AABB = mi.transform * mi.get_aabb()
			if first:
				result = ab
				first = false
			else:
				result = result.merge(ab)
		for c in n.get_children():
			stack.push_back(c)
	return result
