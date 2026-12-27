extends SceneTree

const OUT_DIR := "C:/Users/w3rti/.gemini/antigravity/brain/2489369a-7fa1-451b-83cf-61eb02c44bfa/melee_qa"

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
	if enemies == null or enemies.size() < 2:
		print("ERROR: need at least 2 enemies spawned")
		quit(1)
		return

	# Keep dummy (enemies[0]) live for real hit reactions & death fall, plus 1 hidden keeper so Stage Clear won't trigger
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
	p.select_weapon("melee_fists")
	p.autopilot_enabled = false
	p.cam_yaw = 0.0
	p.cam_pitch = 0.0
	p.hp = 9999.0
	p.max_hp = 9999.0

	var p_origin := Vector3(0.0, 0.05, 10.0)
	var fwd := Vector3(0.0, 0.0, -1.0)
	var e_origin := p_origin + fwd * 1.0 # 1.0m in front of player

	# Set dummy to exactly 120 HP so 42 + 42 + 65 = 149 DMG KOs it on Melee 2!
	dummy.hp = 120.0
	dummy.max_hp = 120.0
	dummy.global_position = e_origin
	dummy.velocity = Vector3.ZERO
	dummy.rotation.y = PI
	dummy.fire_timer = 999.0 # Don't shoot player during QA

	# Side camera showing both player, enemy (1.0m apart), dynamic 0.5m limb hitbox, reactions & fall
	var cam := Camera3D.new()
	cam.fov = 56.0
	main.add_child(cam)
	cam.global_position = p_origin + fwd * 0.8 + Vector3(4.8, 1.55, 0.0)
	cam.look_at(p_origin + fwd * 0.8 + Vector3(0.0, 0.95, 0.0), Vector3.UP)
	cam.current = true

	var light := OmniLight3D.new()
	light.light_color = Color(0.95, 0.98, 1.0)
	light.light_energy = 5.5
	light.omni_range = 16.0
	main.add_child(light)
	light.global_position = p_origin + fwd * 0.8 + Vector3(3.2, 3.2, 1.2)

	var labels := ["melee_0_jab", "melee_1_cross", "melee_2_kick"]
	for combo_i in range(3):
		if is_instance_valid(dummy) and not dummy.dying:
			dummy.global_position = e_origin
			dummy.velocity = Vector3.ZERO
			dummy.fire_timer = 999.0
			dummy.stun_timer = 0.0
			dummy.rotation.y = PI
		p.global_position = p_origin
		p.velocity = Vector3.ZERO
		p.gunfu_cooldown = 0.0
		p.melee_combo_idx = combo_i
		await _wait_sim_time(0.08)

		var hp_before: float = dummy.hp if is_instance_valid(dummy) else 0.0
		var dying_before: bool = dummy.dying if is_instance_valid(dummy) else true
		p._trigger_quick_melee()
		print("START %s | hp_before=%.1f dying=%s" % [labels[combo_i], hp_before, str(dying_before)])

		# 1.0s burst, 1 screenshot every 0.1s (10 shots)
		for s in range(1, 11):
			await _wait_sim_time(0.1)
			var cur_hp: float = dummy.hp if is_instance_valid(dummy) else 0.0
			var cur_dying: bool = dummy.dying if is_instance_valid(dummy) else true
			var cur_stumble: float = dummy.stumble_timer if (is_instance_valid(dummy) and "stumble_timer" in dummy) else 0.0
			print("  t=%.1fs | hp=%.1f | dying=%s | stumble=%.2f | dist=%.2fm" % [
				float(s) * 0.1, cur_hp, str(cur_dying), cur_stumble,
				p.global_position.distance_to(dummy.global_position) if is_instance_valid(dummy) else -1.0
			])
			await _save_shot("v2_m%d_%02d.png" % [combo_i, s])

	var final_dying: bool = dummy.dying if is_instance_valid(dummy) else true
	var final_hp: float = dummy.hp if is_instance_valid(dummy) else 0.0
	print("FINAL_STATE hp=%.1f dying=%s -> %s" % [final_hp, str(final_dying), "PASS" if final_dying else "FAIL"])
	quit(0)
