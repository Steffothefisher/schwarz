extends SceneTree

const FOOT_BONES := [
	"mixamorig_Hips", "mixamorig_Head", "mixamorig_Spine2",
	"mixamorig_LeftFoot", "mixamorig_RightFoot",
	"mixamorig_LeftHand", "mixamorig_RightHand",
]

func _init() -> void:
	call_deferred("_run")

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _wait_sim_time(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds:
		await physics_frame
		elapsed += 1.0 / float(Engine.physics_ticks_per_second)

func _run() -> void:
	var packed := load("res://scenes/Main.tscn") as PackedScene
	var main := packed.instantiate()
	root.add_child(main)
	await _wait_frames(10)
	if main.has_method("start_game"):
		main.start_game()
	await _wait_frames(10)

	var enemies = main.get("enemies")
	var sample_enemies: Array = []
	for i in range(mini(3, enemies.size())):
		sample_enemies.append(enemies[i])

	# Kill first 3 enemies simultaneously on flat floor (y=0)
	for e in sample_enemies:
		if is_instance_valid(e):
			e.global_position.y = 0.05
			e.fire_timer = 999.0
			e.take_damage(9999.0, false, e.global_position + Vector3(0.0, 1.2, 0.0), Vector3.FORWARD)

	var worst_y := 999.0
	var worst_info := ""
	for step in range(1, 16):
		await _wait_sim_time(0.10)
		var line := "t=%.1fs" % (float(step) * 0.10)
		for idx in range(sample_enemies.size()):
			var e = sample_enemies[idx]
			if not is_instance_valid(e):
				continue
			var min_by := 999.0
			var min_bn := "?"
			var skel: Skeleton3D = e.get("cached_skel") as Skeleton3D
			if skel != null:
				for bn in FOOT_BONES:
					var bi := skel.find_bone(bn)
					if bi >= 0:
						var py := (skel.global_transform * skel.get_bone_global_pose(bi).origin).y
						if py < min_by:
							min_by = py
							min_bn = bn
			if min_by < worst_y:
				worst_y = min_by
				worst_info = "E%d %s at t=%.1fs" % [idx, min_bn, float(step) * 0.10]
			line += " | E%d: %.3fm(%s)" % [idx, min_by, min_bn.replace("mixamorig_", "")]
		print(line)

	var pass_ok: bool = (worst_y >= -0.06)
	print("DEATH_CLIP_QA worst=%.3fm (%s) -> %s" % [worst_y, worst_info, "PASS" if pass_ok else "FAIL"])
	quit(0)
