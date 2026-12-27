extends SceneTree

const OUT_DIR := "C:/Users/w3rti/.gemini/antigravity/brain/2489369a-7fa1-451b-83cf-61eb02c44bfa/swords_qa_strict"

var _fails: Array[String] = []
var _passes: Array[String] = []

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passes.append(label)
		print("PASS | %s %s" % [label, detail])
	else:
		_fails.append(label + " " + detail)
		print("FAIL | %s %s" % [label, detail])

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

func _save_shot(filename: String) -> void:
	await _wait_frames(2)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/" + filename)

func _reset_dummy(dummy, pos: Vector3) -> void:
	dummy.dying = false
	dummy.hp = 120.0
	dummy.max_hp = 120.0
	dummy.global_position = pos
	dummy.velocity = Vector3.ZERO
	dummy.rotation.y = PI
	dummy.fire_timer = 999.0
	dummy.stun_timer = 0.0
	if "stumble_timer" in dummy:
		dummy.stumble_timer = 0.0
	if dummy.rig_root != null:
		dummy.rig_root.position = Vector3.ZERO
		dummy.rig_root.rotation = Vector3.ZERO

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var packed := load("res://scenes/Main.tscn") as PackedScene
	var main := packed.instantiate()
	root.add_child(main)
	await _wait_frames(10)
	if main.has_method("start_game"):
		main.start_game()
	await _wait_frames(10)

	var enemies = main.get("enemies")
	var dummy = enemies[0]
	var keeper = enemies[1]
	for i in range(2, enemies.size()):
		if is_instance_valid(enemies[i]):
			enemies[i].queue_free()
	enemies.clear()
	enemies.append(dummy)
	enemies.append(keeper)

	keeper.set_physics_process(false)
	keeper.set_process(false)
	keeper.visible = false
	keeper.global_position = Vector3(0.0, 0.0, -45.0)

	var p = main.get("player")
	p.debug_melee_hitbox = false # NO giant sphere hiding the hands!
	p.select_weapon("dualswords")
	p.autopilot_enabled = false
	p.cam_yaw = 0.0
	p.cam_pitch = 0.0
	p.hp = 9999.0
	p.max_hp = 9999.0

	var p_origin := Vector3(0.0, 0.05, 10.0)
	var fwd := Vector3(0.0, 0.0, -1.0)
	p.global_position = p_origin
	p.velocity = Vector3.ZERO
	await _wait_sim_time(0.15)

	var cam := Camera3D.new()
	cam.fov = 50.0
	main.add_child(cam)
	cam.current = true

	var light := OmniLight3D.new()
	light.light_color = Color(0.95, 0.98, 1.0)
	light.light_energy = 6.5
	light.omni_range = 16.0
	main.add_child(light)

	var rs: Node3D = p.get("right_sword_mesh") as Node3D
	var ls: Node3D = p.get("left_sword_mesh") as Node3D
	var rh: Node3D = p.get("right_hand_attach") as Node3D
	var lh: Node3D = p.get("left_hand_attach") as Node3D

	# --- CHECK 1: Grip gap & blade orientation at IDLE ---
	var r_gap := rs.global_position.distance_to(rh.global_position)
	var l_gap := ls.global_position.distance_to(lh.global_position)
	_check(r_gap < 0.12, "RIGHT_GRIP_GAP_IDLE", "(%.3fm)" % r_gap)
	_check(l_gap < 0.12, "LEFT_GRIP_GAP_IDLE", "(%.3fm)" % l_gap)

	var r_dot_fwd := (-rs.global_transform.basis.z).normalized().dot(fwd)
	var l_dot_fwd := (-ls.global_transform.basis.z).normalized().dot(fwd)
	var r_dot_up := rs.global_transform.basis.y.normalized().dot(fwd)
	var l_dot_up := ls.global_transform.basis.y.normalized().dot(fwd)
	print("INFO | BLADE_DIR_IDLE R(-z.fwd=%.2f, +y.fwd=%.2f) L(-z.fwd=%.2f, +y.fwd=%.2f)" % [r_dot_fwd, r_dot_up, l_dot_fwd, l_dot_up])
	_check(maxf(r_dot_fwd, r_dot_up) > 0.25, "RIGHT_BLADE_FORWARD_IDLE", "(best=%.2f)" % maxf(r_dot_fwd, r_dot_up))
	_check(maxf(l_dot_fwd, l_dot_up) > 0.25, "LEFT_BLADE_FORWARD_IDLE", "(best=%.2f)" % maxf(l_dot_fwd, l_dot_up))

	# Front & Rear close-ups (NO red sphere!)
	_reset_dummy(dummy, p_origin + fwd * 12.0) # Out of the way for clean grip shot
	light.global_position = p_origin + Vector3(1.2, 2.2, -2.0)
	cam.global_position = p_origin + Vector3(0.45, 1.35, -2.1)
	cam.look_at(p_origin + Vector3(0.0, 1.25, -0.3), Vector3.UP)
	await _save_shot("grip_front_idle.png")

	light.global_position = p_origin + Vector3(-1.2, 2.2, 2.0)
	cam.global_position = p_origin + Vector3(-0.35, 1.55, 2.0)
	cam.look_at(p_origin + Vector3(0.0, 1.25, -0.3), Vector3.UP)
	await _save_shot("grip_rear_idle.png")

	# --- CHECK 2: NEGATIVE TEST (stationary out-of-range enemy at 3.5m -> MUST deal 0 DMG!) ---
	_reset_dummy(dummy, p_origin + fwd * 3.5)
	dummy.set_physics_process(false)
	p.fire_cooldown = 0.0
	p.sword_combo_idx = 0
	p._handle_attack()
	await _wait_sim_time(0.65)
	_check(is_equal_approx(dummy.hp, 120.0), "OUT_OF_RANGE_3.5M_NO_HIT", "(hp=%.1f)" % dummy.hp)
	dummy.set_physics_process(true)

	# --- CHECK 3: WINDUP TIMING + POSITIVE TEST (in-range enemy at 1.25m) ---
	_reset_dummy(dummy, p_origin + fwd * 1.25)
	p.global_position = p_origin
	p.velocity = Vector3.ZERO
	p.fire_cooldown = 0.0
	p.melee_windup_timer = 0.0
	p.melee_active_timer = 0.0
	p.melee_hit_enemies.clear()
	p.sword_combo_idx = 0
	p._handle_attack()

	# At t = 0.10s (still windup < 0.18s): MUST NOT have dealt damage yet!
	await _wait_sim_time(0.10)
	_check(is_equal_approx(dummy.hp, 120.0), "WINDUP_NO_EARLY_DMG_0.10S", "(hp=%.1f)" % dummy.hp)

	# At t = 0.28s (active swing): capture clean top & side close-ups + check grip gap!
	await _wait_sim_time(0.18)
	var r_gap_sw := rs.global_position.distance_to(rh.global_position)
	var l_gap_sw := ls.global_position.distance_to(lh.global_position)
	_check(r_gap_sw < 0.12, "RIGHT_GRIP_GAP_SLASH", "(%.3fm)" % r_gap_sw)
	_check(l_gap_sw < 0.12, "LEFT_GRIP_GAP_SLASH", "(%.3fm)" % l_gap_sw)

	light.global_position = p_origin + Vector3(2.2, 3.0, -0.8)
	cam.global_position = p_origin + Vector3(0.0, 3.3, -0.5)
	cam.look_at(p_origin + Vector3(0.0, 1.15, -0.6), Vector3.UP)
	await _save_shot("grip_top_slash.png")

	cam.global_position = p_origin + Vector3(2.6, 1.4, -0.6)
	cam.look_at(p_origin + Vector3(0.0, 1.25, -0.6), Vector3.UP)
	await _save_shot("grip_side_slash.png")

	# Wait for swing to finish: MUST deal EXACTLY 95 DMG once (hp = 25.0)!
	await _wait_sim_time(0.45)
	_check(is_equal_approx(dummy.hp, 25.0), "IN_RANGE_1.25M_EXACT_95_DMG", "(hp=%.1f)" % dummy.hp)

	print("=== STRICT SWORDS QA SUMMARY ===")
	print("PASSED=%d FAILED=%d OVERALL=%s" % [_passes.size(), _fails.size(), "PASS" if _fails.is_empty() else "FAIL"])
	for f in _fails:
		print("  -> FAIL: ", f)
	quit(0)
