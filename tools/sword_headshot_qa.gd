extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _run_case(main: Node, p: Node, dummy: Node, label: String, p_pos: Vector3, e_pos: Vector3, e_yaw: float) -> void:
	dummy.dying = false
	dummy.hp = 240.0
	dummy.max_hp = 240.0
	dummy.global_position = e_pos
	dummy.rotation.y = e_yaw
	dummy.velocity = Vector3.ZERO
	dummy.stun_timer = 999999.0
	dummy.fire_timer = 999999.0
	if "stumble_timer" in dummy:
		dummy.stumble_timer = 0.0

	p.global_position = p_pos
	p.velocity = Vector3.ZERO
	p.fire_cooldown = 0.0
	p.melee_windup_timer = 0.0
	p.melee_active_timer = 0.0
	p.melee_active_clip = ""
	p.melee_hit_enemies.clear()
	p.blade_tips_valid = false
	main.kill_cam_timer = 0.0
	main.hit_stop_timer = 0.0
	main.bt_blend = 0.0
	main.base_time_scale = 1.0
	Engine.time_scale = 1.0

	# Face enemy cleanly & aim straight at enemy's head
	var head_pt: Vector3 = dummy.head_node.global_position if ("head_node" in dummy and dummy.head_node != null) else (e_pos + Vector3(0.0, 1.55, 0.0))
	var to_e := Vector3(head_pt.x - p_pos.x, 0.0, head_pt.z - p_pos.z)
	p.cam_yaw = atan2(-to_e.x, -to_e.z)
	p.rotation.y = p.cam_yaw
	var eye_pt := p_pos + Vector3(0.0, 1.52, 0.0)
	var flat_d := maxf(0.1, Vector2(head_pt.x - eye_pt.x, head_pt.z - eye_pt.z).length())
	p.cam_pitch = clampf(atan2(head_pt.y - eye_pt.y, flat_d), -0.75, 0.75)

	await _wait_frames(3)
	p.sword_combo_idx = 0
	p._handle_attack()

	var min_head_d := 999.0
	var closest_blade_y := 0.0
	var max_t := 0.60
	var t := 0.0
	while t < max_t:
		await physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)
		var hp_now: Vector3 = dummy.head_node.global_position if ("head_node" in dummy and dummy.head_node != null) else (e_pos + Vector3(0.0, 1.55, 0.0))
		for sm in [p.right_sword_mesh, p.left_sword_mesh]:
			if sm != null:
				var hilt: Vector3 = sm.to_global(Vector3(0.0, 0.0, -0.05))
				var tip: Vector3 = sm.to_global(Vector3(0.0, 0.0, -0.99))
				var seg := tip - hilt
				var proj := clampf((hp_now - hilt).dot(seg) / maxf(0.0001, seg.length_squared()), 0.0, 1.0)
				var near := hilt + seg * proj
				var d := near.distance_to(hp_now)
				if d < min_head_d:
					min_head_d = d
					closest_blade_y = near.y

	var dealt: float = 240.0 - float(dummy.hp)
	var head_hit: bool = min_head_d <= 0.35
	print("%-12s | hit=%-3s (dmg=%5.1f) | min_head_dist=%.3fm | blade_y=%.2fm (head_y=%.2fm) | head_hit=%s" % [
		label,
		"YES" if dealt > 0.0 else "NO",
		dealt,
		min_head_d,
		closest_blade_y,
		head_pt.y,
		"PASS" if head_hit else "MISS"
	])

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await _wait_frames(8)
	main.switch_level("melee_test")
	await _wait_frames(8)

	var p = main.player
	p.select_weapon("dualswords")
	p.autopilot_enabled = false
	p.hp = 9999.0
	p.max_hp = 9999.0
	main.base_time_scale = 1.0
	Engine.time_scale = 1.0

	var enemies: Array = main.enemies
	var base_dummy = enemies[0]
	for i in range(1, enemies.size()):
		if is_instance_valid(enemies[i]):
			enemies[i].queue_free()
	enemies.clear()

	var e_pos := Vector3(0.0, 0.05, 0.0)
	print("=== SWORD HEADSHOT QA (6 CASES, FRESH STANDING DUMMY EACH) ===")
	var cases := [
		["FRONT 1.0m", e_pos + Vector3(0.0, 0.0, 1.0)],
		["FRONT 1.5m", e_pos + Vector3(0.0, 0.0, 1.5)],
		["FRONT 2.0m", e_pos + Vector3(0.0, 0.0, 2.0)],
		["SIDE  1.0m", e_pos + Vector3(1.0, 0.0, 0.0)],
		["SIDE  1.5m", e_pos + Vector3(1.5, 0.0, 0.0)],
		["SIDE  2.0m", e_pos + Vector3(2.0, 0.0, 0.0)],
	]
	base_dummy.queue_free()
	for c in cases:
		var d_node := Enemy.new()
		main.add_child(d_node)
		d_node.setup("trooper", 1, main, p)
		main.enemies.clear()
		main.enemies.append(d_node)
		await _run_case(main, p, d_node, str(c[0]), c[1] as Vector3, e_pos, 0.0)
		if is_instance_valid(d_node):
			d_node.queue_free()
	quit(0)
