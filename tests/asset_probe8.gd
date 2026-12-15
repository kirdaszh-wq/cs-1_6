extends Node3D
func _ready() -> void:
	var m := HumanoidModelGlb.new(1)
	add_child(m)
	await get_tree().process_frame
	var sk := _find_skeleton(m)
	print("PROBE8 rig_ok=%s bone_count=%d" % [m._has_rig(), sk.get_bone_count()])
	var names := PackedStringArray()
	for i in mini(sk.get_bone_count(), 12):
		names.append(sk.get_bone_name(i))
	print("PROBE8 first bones: %s" % " ".join(names))
	for bn in ["DEF-pelvis", "DEF-pelvis.001", "DEF-leg.L", "DEF-leg.L.001"]:
		print("PROBE8 find '%s' -> %d" % [bn, sk.find_bone(bn)])
	get_tree().quit(0)
func _find_skeleton(root: Node) -> Skeleton3D:
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Skeleton3D: return n
		for c in n.get_children(): stack.push_back(c)
	return null
