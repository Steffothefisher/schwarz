extends SceneTree

func _init() -> void:
	var main_scn: PackedScene = load("res://scenes/Main.tscn")
	var main: Node = main_scn.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	main.switch_level("cave")
	await process_frame
	await physics_frame
	await physics_frame

	var sbs: Array = []
	_collect(main.level_root, sbs)
	var b := main.get_node_or_null("NorthEnemyBalcony_Active")
	if b != null:
		_collect(b, sbs)

	var dp_n := 0
	var solid_list: Array = []
	for sb in sbs:
		if sb.has_method("shatter_complete"):
			dp_n += 1
		else:
			var sz := Vector3.ZERO
			for c in sb.get_children():
				if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
					sz = ((c as CollisionShape3D).shape as BoxShape3D).size
			solid_list.append("pos=%s  sz=%s  parent=%s" % [sb.global_position, sz, sb.get_parent().name])

	print("CAVE TOTAL StaticBody3D: %d  (Destructible=%d, Solid=%d)" % [sbs.size(), dp_n, solid_list.size()])
	for s in solid_list:
		print("  SOLID: %s" % s)
	quit(0)

func _collect(n: Node, out: Array) -> void:
	if n == null:
		return
	if n is StaticBody3D:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)
