extends SceneTree

const OUT_DIR := "C:/Users/w3rti/.gemini/antigravity/brain/2489369a-7fa1-451b-83cf-61eb02c44bfa/melee_qa_all"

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

func _reset_pair(p, dummy, p_origin: Vector3, e_origin: Vector3, w: String) -> void:
	p.select_weapon(w)
	p.global_position = p_origin
	p.velocity = Vector3.ZERO
	p.gunfu_cooldown = 0.0
	p.fire_cooldown = 0.0
	p.melee_windup_timer = 0.0
	p.melee_active_timer = 0.0
	p.shield_dash_timer = 0.0
	p.melee_hit_enemies.clear()
	p.shield_hit_enemies.clear()

	if is_instance_valid(dummy):
		dummy.dying = false
		dummy.hp = 120.0
		dummy.max_hp = 120.0
		dummy.global_position = e_origin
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
	var keeper = enemies[1]
	for i in range(2, enemies.size()):
		if is_instance_valid(enemies[i]):
			enemies[i].queue_free()
	var dummy = enemies[0]
	enemies.clear()
	enemies.append(dummy)
	enemies.append(keeper)

	keeper.set_physics_process(false)
	keeper.set_process(false)
	keeper.visible = false
	keeper.global_position = Vector3(0.0, 0.0, -45.0)

	var p = main.get("player")
	p.debug_melee_hitbox = true
	p.autopilot_enabled = false
	p.cam_yaw = 0.0
	p.cam_pitch = 0.0
	p.hp = 9999.0
	p.max_hp = 9999.0

	var p_origin := Vector3(0.0, 0.05, 10.0)
	var fwd := Vector3(0.0, 0.0, -1.0)
	var e_origin := p_origin + fwd * 1.15

	var cam := Camera3D.new()
	cam.fov = 56.0
	main.add_child(cam)
	cam.global_position = p_origin + fwd * 1.0 + Vector3(5.0, 1.55, 0.0)
	cam.look_at(p_origin + fwd * 1.0 + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	cam.current = true

	var light := OmniLight3D.new()
	light.light_color = Color(0.95, 0.98, 1.0)
	light.light_energy = 5.5
	light.omni_range = 16.0
	main.add_child(light)
	light.global_position = p_origin + fwd * 1.0 + Vector3(3.5, 3.2, 1.2)

	# 1. MARTIAL ARTS: idle (blue) -> windup (yellow) -> active (red-orange) -> post
	_reset_pair(p, dummy, p_origin, e_origin, "melee_fists")
	await _wait_sim_time(0.08)
	await _save_shot("r0_c0_ma_idle.png")
	p.melee_combo_idx = 0
	p._trigger_quick_melee()
	await _wait_sim_time(0.05)
	await _save_shot("r0_c1_ma_windup.png")
	await _wait_sim_time(0.14)
	await _save_shot("r0_c2_ma_active.png")
	await _wait_sim_time(0.28)
	await _save_shot("r0_c3_ma_post.png")
	print("MA done dummy_hp=", dummy.hp if is_instance_valid(dummy) else 0.0)

	# 2. DUAL SWORDS: windup -> active -> follow -> post
	_reset_pair(p, dummy, p_origin, e_origin, "dualswords")
	await _wait_sim_time(0.08)
	p.sword_combo_idx = 0
	p._handle_attack()
	await _wait_sim_time(0.08)
	await _save_shot("r1_c0_sw_windup.png")
	await _wait_sim_time(0.18)
	await _save_shot("r1_c1_sw_active.png")
	await _wait_sim_time(0.20)
	await _save_shot("r1_c2_sw_follow.png")
	await _wait_sim_time(0.25)
	await _save_shot("r1_c3_sw_post.png")
	print("SW done dummy_hp=", dummy.hp if is_instance_valid(dummy) else 0.0)

	# 3. RIOT SHIELD DASH: start -> impact dismember -> fly -> down
	_reset_pair(p, dummy, p_origin, e_origin, "riot_shield")
	await _wait_sim_time(0.08)
	p._handle_attack()
	await _wait_sim_time(0.06)
	await _save_shot("r2_c0_sh_start.png")
	await _wait_sim_time(0.12)
	await _save_shot("r2_c1_sh_impact.png")
	await _wait_sim_time(0.18)
	await _save_shot("r2_c2_sh_fly.png")
	await _wait_sim_time(0.28)
	await _save_shot("r2_c3_sh_post.png")
	print("SH done dummy_hp=", dummy.hp if is_instance_valid(dummy) else 0.0)

	# 4. GUN-FU KICK: windup -> active kick -> extension -> post
	_reset_pair(p, dummy, p_origin, e_origin, "silenced_pistol")
	await _wait_sim_time(0.08)
	p._trigger_gunfu()
	await _wait_sim_time(0.06)
	await _save_shot("r3_c0_gf_windup.png")
	await _wait_sim_time(0.20)
	await _save_shot("r3_c1_gf_active.png")
	await _wait_sim_time(0.18)
	await _save_shot("r3_c2_gf_ext.png")
	await _wait_sim_time(0.25)
	await _save_shot("r3_c3_gf_post.png")
	print("GF done dummy_hp=", dummy.hp if is_instance_valid(dummy) else 0.0)

	print("ALL_MELEE_QA_DONE")
	quit(0)
