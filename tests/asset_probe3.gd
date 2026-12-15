extends Node3D
## Probe 3: character bone measurements for scale + rig orientation.

func _ready() -> void:
	var ps: PackedScene = load("res://assets/models/characters/free_scene.glb")
	var inst: Node3D = ps.instantiate()
	add_child(inst)
	await get_tree().process_frame
	var stack: Array = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Skeleton3D:
			var sk := n as Skeleton3D
			print("PROBE3 skeleton under %s, parent-of-skeleton: %s" % [n.name, n.get_parent().name])
			for bone_name in ["DEF-pelvis", "DEF-head", "DEF-foot.L", "DEF-foot.R", "DEF-hand.L", "DEF-hand.R", "DEF-Chest"]:
				var i := sk.find_bone(bone_name)
				if i >= 0:
					var gp: Vector3 = (sk.get_bone_global_pose(i) as Transform3D).origin
					print("PROBE3 %s -> %s" % [bone_name, gp])
			var top := -1e9
			var bot := 1e9
			for i in sk.get_bone_count():
				var p: Vector3 = (sk.get_bone_global_pose(i) as Transform3D).origin
				top = max(top, p.y)
				bot = min(bot, p.y)
			print("PROBE3 bone y range: %.3f .. %.3f (height %.3f)" % [bot, top, top - bot])
			var skp := sk.get_parent()
			print("PROBE3 skeleton transform: %s" % [(skp as Node3D).transform if skp is Node3D else Node3D.new().transform])
		for c in n.get_children():
			stack.push_back(c)
	get_tree().quit(0)
