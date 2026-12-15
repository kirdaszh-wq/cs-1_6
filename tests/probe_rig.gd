extends Node

func _ready() -> void:
	var model := HumanoidModelGlb.new(0)
	model.set_process(false)
	add_child(model)
	var skel: Skeleton3D = model._skeleton
	await get_tree().process_frame
	for bone_name in ["DEF-pelvis", "DEF-spine", "DEF-Chest", "DEF-arm.R", "DEF-lowerarm.R", "DEF-hand.R"]:
		var idx: int = model._find_bone_any(bone_name)
		if idx < 0:
			print("PROBER4 ", bone_name, " MISSING"); continue
		var parent := skel.get_bone_parent(idx)
		print("PROBER4 ", bone_name, " idx=", idx, " parent=", skel.get_bone_name(parent) if parent >= 0 else "ROOT",
			" rest_pos=", skel.get_bone_rest(idx).origin.snappedf(0.01),
			" pose_pos=", skel.get_bone_pose_position(idx).snappedf(0.01))
	var arm: int = model._find_bone_any("DEF-arm.R")
	var before := skel.get_bone_pose_rotation(arm)
	var q: Quaternion = Quaternion(Vector3(1, 0, 0), 1.5) * before
	skel.set_bone_pose_rotation(arm, q)
	print("PROBER4 after set: readback=", skel.get_bone_pose_rotation(arm), " expected=", q)
	print("PROBER4 equal=", skel.get_bone_pose_rotation(arm).is_equal_approx(q))
	var hand: int = model._find_bone_any("DEF-hand.R")
	print("PROBER4 hand parent=", skel.get_bone_name(skel.get_bone_parent(hand)))
	get_tree().quit()
