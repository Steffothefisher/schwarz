extends SceneTree

const OUT_DIR := "C:/Users/w3rti/.gemini/antigravity/brain/2489369a-7fa1-451b-83cf-61eb02c44bfa/mjolnir_qa"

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
	p.select_weapon("mjolnir")
	p.autopilot_enabled = false
	p.cam_yaw = 0.0
	p.cam_pitch = 0.0
	p.hp = 9999.0
	p.max_hp = 9999.0

	var p_origin := Vector3(0.0, 0.05, 12.0)
	var fwd := Vector3(0.0, 0.0, -1.0)
	var e_origin := p_origin + fwd * 8.0 # Place enemy right at the 8.0m thunder blast apex!

	p.global_position = p_origin
	p.velocity = Vector3.ZERO
	dummy.hp = 200.0
	dummy.max_hp = 200.0
	dummy.global_position = e_origin
	dummy.velocity = Vector3.ZERO
	dummy.rotation.y = PI
	dummy.fire_timer = 999.0

	var cam := Camera3D.new()
	cam.fov = 64.0
	main.add_child(cam)
	cam.global_position = p_origin + fwd * 4.0 + Vector3(4.8, 2.8, 0.0)
	cam.look_at(p_origin + fwd * 4.2 + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	cam.current = true

	var light := OmniLight3D.new()
	light.light_color = Color(0.95, 0.98, 1.0)
	light.light_energy = 7.0
	light.omni_range = 24.0
	main.add_child(light)
	light.global_position = p_origin + fwd * 4.2 + Vector3(3.2, 4.2, 0.5)

	await _wait_sim_time(0.10)
	var hm: Node3D = p.get("mjolnir_mesh") as Node3D
	await _save_shot("m_00_ready.png")

	p._handle_attack()
	var max_d := 0.0
	for i in range(1, 10):
		await _wait_sim_time(0.10)
		var d: float = hm.global_position.distance_to(p.global_position)
		max_d = maxf(max_d, d)
		var e_hp: float = dummy.hp if is_instance_valid(dummy) else 0.0
		print("  t=%.2fs | hammer_dist=%.2fm | active=%s | apex=%s | enemy_hp=%.1f" % [
			float(i) * 0.10, d, str(p.mjolnir_throw_active), str(p.mjolnir_apex_fired), e_hp
		])
		await _save_shot("m_%02d.png" % i)

	var pass_ok: bool = (max_d >= 7.5 and p.mjolnir_apex_fired and (not p.mjolnir_throw_active))
	print("MJOLNIR_RESULT max_dist=%.2fm apex_fired=%s returned=%s -> %s" % [
		max_d, str(p.mjolnir_apex_fired), str(not p.mjolnir_throw_active), "PASS" if pass_ok else "FAIL"
	])
	quit(0)
