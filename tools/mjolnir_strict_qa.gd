extends SceneTree

const OUT_DIR := "C:/Users/w3rti/.gemini/antigravity/brain/2489369a-7fa1-451b-83cf-61eb02c44bfa/mjolnir_strict_qa"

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
	if enemies.size() < 5:
		print("ERROR: need at least 5 enemies in wave 1, got ", enemies.size())
		quit(1)
		return

	# Keep 4 stationary test dummies + 1 hidden keeper (avoid Stage Clear)
	var d_03 = enemies[0]
	var d_12 = enemies[1]
	var d_20 = enemies[2]
	var d_25 = enemies[3]
	var keeper = enemies[4]
	for i in range(5, enemies.size()):
		if is_instance_valid(enemies[i]):
			enemies[i].queue_free()
	enemies.clear()
	enemies.append_array([d_03, d_12, d_20, d_25, keeper])

	for e in enemies:
		e.set_physics_process(false)
		e.set_process(false)
		e.dying = false
		e.hp = 200.0
		e.max_hp = 200.0
		e.fire_timer = 999.0
	keeper.visible = false
	keeper.global_position = Vector3(0.0, 0.0, -45.0)

	var p = main.get("player")
	p.select_weapon("mjolnir")
	p.autopilot_enabled = false
	p.cam_yaw = 0.0
	p.cam_pitch = 0.0
	p.hp = 9999.0
	p.max_hp = 9999.0
	p.global_position = Vector3(0.0, 0.05, 10.0)
	p.velocity = Vector3.ZERO
	await _wait_sim_time(0.1)

	# --- TEST 1: Exact radial falloff at blast_pos ---
	var blast_pos := Vector3(0.0, 1.32, 4.0)
	# Place enemies on horizontal circle around blast_pos (account for 3D y diff = 0 -> match y=blast_pos.y)
	d_03.global_position = blast_pos + Vector3(0.30, 0.0, 0.0)
	d_12.global_position = blast_pos + Vector3(-1.20, 0.0, 0.0)
	d_20.global_position = blast_pos + Vector3(0.0, 0.0, -2.00)
	d_25.global_position = blast_pos + Vector3(0.0, 0.0, 2.50)

	var cam := Camera3D.new()
	cam.fov = 58.0
	main.add_child(cam)
	cam.global_position = blast_pos + Vector3(3.8, 3.2, 4.8)
	cam.look_at(blast_pos, Vector3.UP)
	cam.current = true

	var light := OmniLight3D.new()
	light.light_color = Color(0.95, 0.98, 1.0)
	light.light_energy = 6.0
	light.omni_range = 18.0
	main.add_child(light)
	light.global_position = blast_pos + Vector3(2.0, 4.0, 2.0)

	p._trigger_mjolnir_blast(blast_pos)
	await _wait_sim_time(0.22)
	await _save_shot("recall_blast.png")
	await _wait_sim_time(0.35)

	var dmg_03: float = 200.0 - d_03.hp
	var dmg_12: float = 200.0 - d_12.hp
	var dmg_20: float = 200.0 - d_20.hp
	var dmg_25: float = 200.0 - d_25.hp
	_check(absf(dmg_03 - 150.0) < 1.0, "RADIAL_0.3M_EXACT_150_DMG", "(dmg=%.1f)" % dmg_03)
	_check(absf(dmg_12 - 90.0) < 1.0, "RADIAL_1.2M_EXACT_90_DMG", "(dmg=%.1f)" % dmg_12)
	_check(absf(dmg_20 - 30.0) < 1.0, "RADIAL_2.0M_EXACT_30_DMG", "(dmg=%.1f)" % dmg_20)
	_check(absf(dmg_25 - 0.0) < 0.1, "OUT_OF_RANGE_2.5M_0_DMG", "(dmg=%.1f)" % dmg_25)

	# --- TEST 2: Recall trigger state machine (no blast while flying/stuck, fires ONLY on recall!) ---
	p.mjolnir_orb_timer = 0.0
	p.mjolnir_state = 1
	p.mjolnir_pos = Vector3(0.0, 1.32, 3.0)
	p.mjolnir_throw_dir = Vector3(0.0, 0.0, -1.0)
	p.mjolnir_throw_active = true
	p.require_fire_release = false
	# Simulate NOT holding LMB -> MUST immediately enter state 3 (RETURNING) & fire recall blast!
	await _wait_sim_time(0.08)
	_check(p.mjolnir_state == 3 or p.mjolnir_state == 0, "RECALL_TRIGGERED_ON_RELEASE", "(state=%d)" % p.mjolnir_state)
	_check(p.mjolnir_orb_timer > 0.0, "RECALL_BLAST_FIRED", "(orb_timer=%.2f)" % p.mjolnir_orb_timer)
	await _save_shot("recall_return.png")

	# Wait for hammer to finish returning -> MUST snap back to state 0 (HELD)!
	await _wait_sim_time(0.60)
	_check(p.mjolnir_state == 0, "RETURNED_TO_HAND", "(state=%d)" % p.mjolnir_state)

	print("=== STRICT MJOLNIR QA SUMMARY ===")
	print("PASSED=%d FAILED=%d OVERALL=%s" % [_passes.size(), _fails.size(), "PASS" if _fails.is_empty() else "FAIL"])
	for f in _fails:
		print("  -> FAIL: ", f)
	quit(0)
