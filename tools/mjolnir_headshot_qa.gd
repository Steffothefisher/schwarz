extends SceneTree

const OUT_DIR := "C:/Users/w3rti/.gemini/antigravity/brain/2489369a-7fa1-451b-83cf-61eb02c44bfa/mjolnir_hs_15m"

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
	var target = enemies[0]
	var bystander = enemies[1] if enemies.size() > 1 else null
	var keeper = enemies[2] if enemies.size() > 2 else null
	for i in range(3, enemies.size()):
		if is_instance_valid(enemies[i]):
			enemies[i].queue_free()
	enemies.clear()
	enemies.append(target)
	if bystander != null:
		enemies.append(bystander)
	if keeper != null:
		enemies.append(keeper)
		keeper.set_physics_process(false)
		keeper.set_process(false)
		keeper.visible = false
		keeper.global_position = Vector3(0.0, 0.0, -45.0)

	var p = main.get("player")
	p.select_weapon("mjolnir")
	p.autopilot_enabled = false
	p.cam_yaw = 0.0
	p.cam_pitch = 0.0
	p.hp = 9999.0
	p.max_hp = 9999.0

	var p_origin := Vector3(0.0, 0.05, 10.0)
	var fwd := Vector3(0.0, 0.0, -1.0)
	p.global_position = p_origin
	p.velocity = Vector3.ZERO

	# Primary target 5.0m ahead + bystander 4.5m off to the side (inside the 9.0m headshot blast!)
	var t_origin := p_origin + fwd * 5.0
	target.set_physics_process(false)
	target.dying = false
	target.hp = 200.0
	target.max_hp = 200.0
	target.global_position = t_origin
	target.rotation.y = PI
	target.fire_timer = 999.0

	if bystander != null:
		bystander.set_physics_process(false)
		bystander.dying = false
		bystander.hp = 200.0
		bystander.max_hp = 200.0
		bystander.global_position = t_origin + Vector3(4.5, 0.0, -1.5)
		bystander.rotation.y = PI
		bystander.fire_timer = 999.0

	# Camera EXACTLY 15.0m away from the headshot target (wide elevated view inside lobby axis)!
	var cam := Camera3D.new()
	cam.fov = 58.0
	main.add_child(cam)
	var hs_focus := t_origin + Vector3(0.0, 1.5, 0.0)
	cam.global_position = hs_focus + Vector3(0.0, 5.2, 14.07) # Exact 15.0m 3D distance!
	cam.look_at(hs_focus, Vector3.UP)
	cam.current = true
	print("CAM_DIST_TO_TARGET=%.2fm" % cam.global_position.distance_to(hs_focus))

	var light := OmniLight3D.new()
	light.light_color = Color(0.95, 0.98, 1.0)
	light.light_energy = 7.0
	light.omni_range = 28.0
	main.add_child(light)
	light.global_position = hs_focus + Vector3(2.0, 6.0, 4.0)

	await _wait_sim_time(0.08)
	await _save_shot("hs_00.png")

	# Hold LMB so Mjolnir flies straight into the target's head without recalling early!
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	Input.parse_input_event(mb)

	# Throw Mjolnir straight at the target's exact head height!
	var head_pt: Vector3 = target.head_node.global_position + Vector3(0.0, 0.08, 0.0) if (target.head_node != null) else (t_origin + Vector3(0.0, 1.58, 0.0))
	var start_p: Vector3 = p.right_hand_attach.global_position if p.right_hand_attach != null else (p_origin + Vector3(0.3, 1.35, 0.0))
	p.require_fire_release = false
	p.mjolnir_state = 1
	p.mjolnir_throw_active = true
	p.mjolnir_pos = start_p
	p.mjolnir_throw_dir = (head_pt - start_p).normalized()
	p.mjolnir_hit_out.clear()
	p.mjolnir_hit_back.clear()

	# Keep our 15m camera active so we see the FULL 0.5m -> 9.0m expanding sphere!
	for i in range(1, 10):
		await _wait_sim_time(0.10)
		cam.current = true
		var cur_r: float = lerpf(p.mjolnir_orb_start_r, p.mjolnir_orb_end_r, clampf(1.0 - p.mjolnir_orb_timer / maxf(0.1, p.mjolnir_orb_duration), 0.0, 1.0)) if p.mjolnir_orb_timer > 0.0 else 0.0
		var b_hp: float = bystander.hp if (bystander != null and is_instance_valid(bystander)) else -1.0
		print("  t=%.2fs | bcam=%s | orb_r=%.2fm | target_hp=%.1f | bystander_hp=%.1f" % [
			float(i) * 0.10, str(main.bullet_cam_active), cur_r, target.hp, b_hp
		])
		await _save_shot("hs_%02d.png" % i)

	var mb_up := InputEventMouseButton.new()
	mb_up.button_index = MOUSE_BUTTON_LEFT
	mb_up.pressed = false
	Input.parse_input_event(mb_up)

	print("MJOLNIR_HS_15M_DONE")
	quit(0)
