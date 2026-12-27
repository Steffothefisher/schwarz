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

	var p: Node = main.player
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var ex: Array[RID] = [p.get_rid()]

	# Check exact world bounds of all StaticBody3D walls
	for spec in [
		["CENTER -> -X WALL", Vector3(0, 2, 0), Vector3(-30, 2, 0)],
		["CENTER -> +X WALL", Vector3(0, 2, 0), Vector3(30, 2, 0)],
		["CENTER -> -Z WALL", Vector3(0, 2, 0), Vector3(0, 2, -70)],
		["CENTER -> +Z WALL", Vector3(0, 2, 0), Vector3(0, 2, 70)],
		["CENTER -> FLOOR",   Vector3(0, 2, 0), Vector3(0, -5, 0)],
		["CENTER -> CEILING", Vector3(0, 2, 0), Vector3(0, 35, 0)],
		["PILLAR (-6.5,2,18)", Vector3(-2, 2, 18), Vector3(-12, 2, 18)],
		["CRYSTAL (11,2,8)",   Vector3(7, 2, 8),  Vector3(15, 2, 8)],
	]:
		var q := PhysicsRayQueryParameters3D.create(spec[1], spec[2], 1, ex)
		var r := space.intersect_ray(q)
		var c: Object = r.get("collider")
		var is_dp: bool = (c != null and c.has_method("shatter_complete"))
		print("%-20s  empty=%-5s  pos=%-24s  isDP=%s" % [spec[0], r.is_empty(), str(r.get("position", "NONE")), str(is_dp)])

	# Simulate Mjolnir flying from (0,2,18) toward -X wall THROUGH pillar (-6.5,2,18)
	var prev_p := Vector3(0.0, 2.0, 18.0)
	var throw_dir := Vector3(-1.0, 0.0, 0.0)
	var pierced_count := 0
	var stopped_at := Vector3.ZERO
	var hit_wall := false
	for frame_i in range(120):
		var next_p := prev_p + throw_dir * (26.0 * 0.0166)
		var excludes: Array = [p.get_rid()]
		for _step in range(4):
			var q := PhysicsRayQueryParameters3D.create(prev_p, next_p, 1, excludes)
			var res := space.intersect_ray(q)
			if res.is_empty():
				break
			var col: Object = res["collider"]
			if col != null and col.has_method("shatter_complete"):
				pierced_count += 1
				col.shatter_complete(res["position"], throw_dir)
				excludes.append((col as CollisionObject3D).get_rid())
				continue
			next_p = res["position"]
			stopped_at = next_p
			hit_wall = true
			break
		prev_p = next_p
		if hit_wall:
			print("MJOLNIR SIM: pierced_pillars=%d  stopped_at_frame=%d  pos=%s" % [pierced_count, frame_i, stopped_at])
			break
	if not hit_wall:
		print("MJOLNIR SIM: MISSED WALL! pierced=%d  final=%s" % [pierced_count, prev_p])

	quit(0)
