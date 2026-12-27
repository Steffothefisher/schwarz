extends SceneTree

const OUT_DIR := "C:/Users/w3rti/.gemini/antigravity/brain/2489369a-7fa1-451b-83cf-61eb02c44bfa/bowling_dash_qa"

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

	# Force normal 1.0x time so dash timing matches live feel
	main.base_time_scale = 1.0
	Engine.time_scale = 1.0

	var enemies: Array = main.get("enemies")
	while enemies.size() < 4:
		await _wait_frames(2)
		enemies = main.get("enemies")

	var pins: Array = [enemies[0], enemies[1], enemies[2]]
	var keeper = enemies[3]
	for i in range(4, enemies.size()):
		if is_instance_valid(enemies[i]):
			enemies[i].queue_free()
	enemies.clear()
	for pin in pins:
		enemies.append(pin)
	enemies.append(keeper)

	keeper.set_physics_process(false)
	keeper.set_process(false)
	keeper.visible = false
	keeper.global_position = Vector3(0.0, 0.0, -48.0)

	var p = main.get("player")
	p.select_weapon("riot_shield")
	p.autopilot_enabled = false
	p.cam_yaw = 0.0
	p.cam_pitch = 0.0
	p.hp = 9999.0
	p.max_hp = 9999.0

	var p_origin := Vector3(0.0, 0.05, 10.0)
	var fwd := Vector3(0.0, 0.0, -1.0)
	p.global_position = p_origin
	p.velocity = Vector3.ZERO

	var offsets: Array[Vector3] = [
		Vector3(0.00, 0.0, -1.2),
		Vector3(0.35, 0.0, -2.1),
		Vector3(-0.35, 0.0, -3.0),
	]
	var start_pos: Array[Vector3] = []
	for i in range(pins.size()):
		var pin = pins[i]
		pin.hp = 140.0
		pin.max_hp = 140.0
		pin.dying = false
		pin.global_position = p_origin + offsets[i]
		pin.velocity = Vector3.ZERO
		pin.rotation.y = PI
		pin.fire_timer = 999.0
		start_pos.append(pin.global_position)

	var cam := Camera3D.new()
	cam.fov = 56.0
	main.add_child(cam)
	cam.global_position = p_origin + fwd * 2.0 + Vector3(5.6, 3.2, 1.0)
	cam.look_at(p_origin + fwd * 2.0 + Vector3(0.0, 0.9, 0.0), Vector3.UP)
	cam.current = true

	var light := OmniLight3D.new()
	light.light_color = Color(0.95, 0.98, 1.0)
	light.light_energy = 6.5
	light.omni_range = 20.0
	main.add_child(light)
	light.global_position = p_origin + fwd * 2.5 + Vector3(4.0, 4.5, 1.0)

	await _wait_sim_time(0.08)
	await _save_shot("d_00_ready.png")

	# Trigger Shield Dash directly
	p.shield_dash_dir = fwd
	p.shield_dash_timer = 0.22
	p.shield_hit_enemies.clear()
	p.play_action_anim("shield_dash")
	main.spawn_shockwave(p_origin + fwd * 1.4, Color(0.18, 0.58, 1.0), 2.8)

	await _wait_sim_time(0.07)
	await _save_shot("d_01_hit1.png")
	await _wait_sim_time(0.07)
	await _save_shot("d_02_hit2.png")
	await _wait_sim_time(0.10)
	await _save_shot("d_03_through.png")
	await _wait_sim_time(0.28)
	await _save_shot("d_04_scatter.png")

	var player_travel: float = Vector2(p.global_position.x - p_origin.x, p.global_position.z - p_origin.z).length()
	var hit_n: int = p.shield_hit_enemies.size()
	var dmg_count := 0
	print("SHIELD_DASH_SHRAPNEL: player_travel=%.2fm  hit_enemies=%d/3" % [player_travel, hit_n])
	for i in range(pins.size()):
		var pin = pins[i]
		var disp: Vector3 = pin.global_position - start_pos[i]
		var hp_val: float = float(pin.hp) if is_instance_valid(pin) else 0.0
		var dying_val: bool = bool(pin.dying) if is_instance_valid(pin) else true
		if hp_val < 140.0 or dying_val:
			dmg_count += 1
		print("  PIN[%d]: hp=%.1f dying=%s disp=(%.2f, %.2f, %.2f) dist=%.2fm" % [
			i, hp_val, str(dying_val), disp.x, disp.y, disp.z, disp.length()
		])

	var pass_stop: bool = player_travel <= 2.5
	var pass_dmg: bool = dmg_count >= 3
	print("CHECKS: stopped_at_first<=2.5m=%s  shrapnel_damaged_all==3=%s  OVERALL=%s" % [
		"PASS" if pass_stop else "FAIL",
		"PASS" if pass_dmg else "FAIL",
		"PASS" if (pass_stop and pass_dmg) else "FAIL"
	])
	quit(0 if (pass_stop and pass_dmg) else 1)
