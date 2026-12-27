extends SceneTree

func _init() -> void:
	var main_scn: PackedScene = load("res://scenes/Main.tscn")
	var main: Node = main_scn.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var maps := ["lobby", "courtyard", "warehouse", "cave", "forest", "alpine", "city", "cellar", "subway", "spiral", "disco", "dust2", "ai_arena"]
	for lvl in maps:
		main.switch_level(lvl)
		await process_frame
		await physics_frame
		await physics_frame

		var sbs: Array = []
		_collect_static_bodies(main.level_root, sbs)
		var layer_counts := {}
		var no_shape := 0
		var disabled_shape := 0
		for sb in sbs:
			var l: int = sb.collision_layer
			layer_counts[l] = int(layer_counts.get(l, 0)) + 1
			var has_cs := false
			for ch in sb.get_children():
				if ch is CollisionShape3D:
					has_cs = true
					if (ch as CollisionShape3D).disabled:
						disabled_shape += 1
			if not has_cs:
				no_shape += 1

		# Check raycasts from player spawn in 6 directions (floor, ceiling, +/-X, +/-Z)
		var origin: Vector3 = main._get_player_spawn_pos(lvl) + Vector3(0.0, 1.3, 0.0)
		var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
		var hits := {}
		var dirs := {
			"DOWN": Vector3.DOWN * 50.0,
			"UP": Vector3.UP * 80.0,
			"-Z": Vector3(0, 0, -120.0),
			"+Z": Vector3(0, 0, 120.0),
			"-X": Vector3(-120.0, 0, 0),
			"+X": Vector3(120.0, 0, 0),
		}
		var ex: Array[RID] = []
		if main.player != null:
			ex.append(main.player.get_rid())
		for dk in dirs.keys():
			var q := PhysicsRayQueryParameters3D.create(origin, origin + dirs[dk], 1, ex)
			var r := space.intersect_ray(q)
			if r.is_empty():
				hits[dk] = "MISS"
			else:
				var c: Object = r["collider"]
				var tag := "DP" if (c != null and c.has_method("shatter_complete")) else ("SB" if c is StaticBody3D else str(c.get_class()))
				hits[dk] = "%s@%.1fm" % [tag, origin.distance_to(r["position"])]

		var dp_count: int = main.pillars.size() if "pillars" in main else 0
		print("MAP=%-10s  SBs=%3d  layers=%s  noShape=%d  disabled=%d  pillars=%2d  rays=%s" % [
			lvl, sbs.size(), str(layer_counts), no_shape, disabled_shape, dp_count, str(hits)
		])

	# Also test Player.gd Mjolnir raycast directly in cave with Array vs Array[RID]
	main.switch_level("cave")
	await physics_frame
	await physics_frame
	var space2: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var p_orig: Vector3 = main._get_player_spawn_pos("cave") + Vector3(0, 1.3, 0)
	var ex_untyped: Array = [main.player.get_rid()]
	var q_untyped := PhysicsRayQueryParameters3D.create(p_orig, p_orig + Vector3(0, -10, 0), 1, ex_untyped)
	var r_untyped := space2.intersect_ray(q_untyped)
	print("CAVE MJOLNIR RAYCAST TEST (untyped Array exclude): empty=%s  hit=%s" % [str(r_untyped.is_empty()), str(r_untyped.get("position", "NONE"))])

	# Check exact level_root child count and bounds for cave
	var max_y := -999.0
	var min_y := 999.0
	for sb in _collect_sb_ret(main.level_root):
		min_y = minf(min_y, sb.global_position.y)
		max_y = maxf(max_y, sb.global_position.y)
	print("CAVE SB Y-RANGE: %.2f .. %.2f" % [min_y, max_y])

	quit(0)

func _collect_static_bodies(n: Node, out: Array) -> void:
	if n == null:
		return
	if n is StaticBody3D:
		out.append(n)
	for c in n.get_children():
		_collect_static_bodies(c, out)

func _collect_sb_ret(n: Node) -> Array:
	var out: Array = []
	_collect_static_bodies(n, out)
	return out
