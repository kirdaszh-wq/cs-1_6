extends Node3D
## Probe 7: HumanoidModelGlb both teams + weapon attach.

func _ready() -> void:
	for team in [0, 1]:
		var m := HumanoidModelGlb.new(team)
		add_child(m)
		m.set_locomotion(5.0)
		m.attach_weapon("res://assets/models/weapons/rifle_1.fbx", 0.22)
		await get_tree().process_frame
		var sk := _find_skeleton(m)
		if sk == null:
			print("PROBE7 team %d NO SKELETON" % team)
			continue
		var leg := m._find_bone_any("DEF-leg.L")
		var pose := sk.get_bone_pose_rotation(leg)
		print("PROBE7 team %d skeleton=%s bones=%d legL_pose=%s weapons=%d" % [
			team, sk.get_parent().name, sk.get_bone_count(), str(pose), _count_weapons(m)])
		var head_i := m._find_bone_any("DEF-head")
		print("PROBE7 team %d head global y=%.2f foot y=%.2f" % [team,
			(sk.get_bone_global_pose(head_i) as Transform3D).origin.y,
			(sk.get_bone_global_pose(m._find_bone_any("DEF-foot.L")) as Transform3D).origin.y])
		m.play_death()
		await get_tree().create_timer(0.5).timeout
		print("PROBE7 team %d death rot=%.2f" % [team, m.rotation.x])
		m.revive()
	get_tree().quit(0)


func _find_skeleton(root: Node) -> Skeleton3D:
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Skeleton3D:
			return n
		for c in n.get_children():
			stack.push_back(c)
	return null


func _count_weapons(root: Node) -> int:
	var count := 0
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			count += 1
		for c in n.get_children():
			stack.push_back(c)
	return count
