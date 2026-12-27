extends SceneTree

const OUT_DIR := "C:/Users/w3rti/.gemini/antigravity/brain/2489369a-7fa1-451b-83cf-61eb02c44bfa/shield_boomerang_qa"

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
	p.select_weapon("riot_shield")
	p.autopilot_enabled = false
	p.cam_yaw = 0.0
	p.cam_pitch = 0.0
	p.hp = 9999.0
	p.max_hp = 9999.0

	var p_origin := Vector3(0.0, 0.05, 10.0)
	var fwd := Vector3(0.0, 0.0, -1.0)
	var e_origin := p_origin + fwd * 4.0 # EXACTLY 4.0m away!

	p.global_position = p_origin
	p.velocity = Vector3.ZERO
	dummy.hp = 120.0
	dummy.max_hp = 120.0
	dummy.global_position = e_origin
	dummy.velocity = Vector3.ZERO
	dummy.rotation.y = PI
	dummy.fire_timer = 999.0

	# Camera framing full 0m -> 4.0m -> 4.5m -> 0m boomerang arc!
	var cam := Camera3D.new()
	cam.fov = 56.0
	main.add_child(cam)
	cam.global_position = p_origin + fwd * 2.25 + Vector3(5.8, 3.0, 0.0)
	cam.look_at(p_origin + fwd * 2.25 + Vector3(0.0, 0.9, 0.0), Vector3.UP)
	cam.current = true

	var light := OmniLight3D.new()
	light.light_color = Color(0.95, 0.98, 1.0)
	light.light_energy = 6.5
	light.omni_range = 20.0
	main.add_child(light)
	light.global_position = p_origin + fwd * 3.5 + Vector3(4.0, 4.5, 1.0)

	await _wait_sim_time(0.10)
	var sh: Node3D = p.get("riot_shield_mesh") as Node3D

	print("START_BOOMERANG dist=%.2fm enemy_hp=%.1f" % [p.global_position.distance_to(dummy.global_position), dummy.hp])
	await _save_shot("b_00_ready.png")

	# Trigger RMB boomerang throw!
	p._trigger_shield_boomerang()

	var max_sh_dist := 0.0
	for i in range(1, 10):
		await _wait_sim_time(0.09)
		var sh_dist: float = sh.global_position.distance_to(p.global_position)
		max_sh_dist = maxf(max_sh_dist, sh_dist)
		var e_hp: float = dummy.hp if is_instance_valid(dummy) else 0.0
		var e_dying: bool = dummy.dying if is_instance_valid(dummy) else true
		print("  t=%.2fs | shield_dist=%.2fm | active=%s | enemy_hp=%.1f | dying=%s" % [
			float(i) * 0.09, sh_dist, str(p.shield_throw_active), e_hp, str(e_dying)
		])
		await _save_shot("b_%02d.png" % i)

	var final_hp: float = dummy.hp if is_instance_valid(dummy) else 0.0
	var returned: bool = not p.shield_throw_active
	print("RESULT max_dist=%.2fm enemy_hp=%.1f returned=%s -> %s" % [
		max_sh_dist, final_hp, str(returned), "PASS" if (final_hp < 120.0 and returned) else "FAIL"
	])
	quit(0)
