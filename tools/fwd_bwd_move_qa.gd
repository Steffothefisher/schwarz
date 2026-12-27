extends SceneTree

const OUT_DIR := "C:/Users/w3rti/.gemini/antigravity/brain/2489369a-7fa1-451b-83cf-61eb02c44bfa/fwd_bwd_qa"
const FOOT_BONES := [
	"mixamorig_LeftFoot", "mixamorig_RightFoot",
	"mixamorig_LeftToeBase", "mixamorig_RightToeBase",
	"mixamorig_LeftToe_End", "mixamorig_RightToe_End",
]
const HEAD_TOLERANCE := 0.08 # meters max vertical head variation for "constant"
const FOOT_CLIP_TOLERANCE := -0.02 # meters below floor = clip FAIL

var _cam: Camera3D = null
var _light: OmniLight3D = null
var _player = null
var _fwd: Vector3 = Vector3(0.0, 0.0, -1.0)
var _floor_y: float = 0.0

var _head_samples: Array[float] = []
var _foot_samples: Array[Dictionary] = []

func _init() -> void:
	call_deferred("_run")

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _update_cam_and_light() -> void:
	if _player == null or _cam == null:
		return
	var ppos: Vector3 = _player.global_position
	# Exactly 2.0m behind the player at 1.8m height looking at the player
	_cam.global_position = Vector3(ppos.x, _floor_y + 1.8, ppos.z) - _fwd * 2.0
	_cam.look_at(Vector3(ppos.x, _floor_y + 1.0, ppos.z), Vector3.UP)
	if _light != null:
		var right := _fwd.cross(Vector3.UP).normalized()
		_light.global_position = Vector3(ppos.x, _floor_y + 2.8, ppos.z) - _fwd * 2.2 + right * 1.4

func _wait_sim_time(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds:
		_update_cam_and_light()
		await physics_frame
		elapsed += 1.0 / float(Engine.physics_ticks_per_second)

func _send_key(kc: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = pressed
	ev.echo = false
	Input.parse_input_event(ev)

func _measure(label: String, t_sec: float) -> Dictionary:
	var skel: Skeleton3D = _player.get("player_skel") as Skeleton3D
	var head_y := -999.0
	var min_foot_y := 999.0
	var min_foot_bone := "none"
	if skel != null:
		var h_idx := skel.find_bone("mixamorig_Head")
		if h_idx >= 0:
			var hp := skel.global_transform * skel.get_bone_global_pose(h_idx).origin
			head_y = hp.y - _floor_y
		for bname in FOOT_BONES:
			var bi := skel.find_bone(bname)
			if bi >= 0:
				var bp := skel.global_transform * skel.get_bone_global_pose(bi).origin
				var fy := bp.y - _floor_y
				if fy < min_foot_y:
					min_foot_y = fy
					min_foot_bone = bname

	_head_samples.append(head_y)
	var rec := {
		"label": label,
		"t": snapped(t_sec, 0.01),
		"head_y": snapped(head_y, 0.001),
		"min_foot_y": snapped(min_foot_y, 0.001),
		"bone": min_foot_bone,
		"player_y": snapped(_player.global_position.y - _floor_y, 0.001),
		"player_z": snapped(_player.global_position.z, 0.001),
	}
	_foot_samples.append(rec)
	print("SAMPLE %s t=%.2fs | z=%.2fm | head_y=%.3fm | min_foot_y=%.3fm (%s) | player_y=%.3fm | w=%s" % [
		label, t_sec, _player.global_position.z, head_y, min_foot_y, min_foot_bone, _player.global_position.y - _floor_y, str(_player.weapon)
	])
	return rec

func _save_shot(filename: String) -> void:
	_update_cam_and_light()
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

	# Keep 1 enemy hidden & frozen far away so Stage Clear never triggers!
	var enemies = main.get("enemies")
	if enemies != null:
		for i in range(enemies.size()):
			var e = enemies[i]
			if not is_instance_valid(e):
				continue
			if i == 0:
				e.set_physics_process(false)
				e.set_process(false)
				e.visible = false
				e.global_position = Vector3(0.0, 0.0, -45.0)
			else:
				e.queue_free()
		if enemies.size() > 1:
			var keeper = enemies[0]
			enemies.clear()
			enemies.append(keeper)

	_player = main.get("player")
	if _player == null:
		print("ERROR: player is null")
		quit(1)
		return

	# Place player in open center of Lobby floor away from pillars
	_player.global_position = Vector3(0.0, 0.05, 10.0)
	_player.velocity = Vector3.ZERO
	_player.cam_yaw = 0.0
	_player.cam_pitch = 0.0
	_player.autopilot_enabled = false
	_player.select_weapon("silenced_pistol")

	_fwd = Vector3(-sin(_player.cam_yaw), 0.0, -cos(_player.cam_yaw)).normalized()
	_floor_y = 0.0

	_cam = Camera3D.new()
	_cam.fov = 62.0
	main.add_child(_cam)
	_cam.current = true

	_light = OmniLight3D.new()
	_light.light_color = Color(0.95, 0.98, 1.0)
	_light.light_energy = 5.0
	_light.omni_range = 16.0
	main.add_child(_light)

	# Let player settle onto the floor cleanly
	await _wait_sim_time(0.25)
	_floor_y = _player.global_position.y

	# 1. Idle screenshot
	print("=== STEP 1: IDLE ===")
	_measure("IDLE", 0.0)
	await _save_shot("idle_00.png")

	# 2. Forward for 1.0s, screenshot every 0.1s (10 shots)
	print("=== STEP 2: FORWARD (1.0s @ 0.1s) ===")
	_send_key(KEY_W, true)
	for i in range(1, 11):
		await _wait_sim_time(0.1)
		var t_sec := float(i) * 0.1
		_measure("FWD_%02d" % i, t_sec)
		await _save_shot("fwd_%02d.png" % i)
	_send_key(KEY_W, false)

	# 3. Backward for 1.0s, screenshot every 0.1s (10 shots)
	print("=== STEP 3: BACKWARD (1.0s @ 0.1s) ===")
	_send_key(KEY_S, true)
	for i in range(1, 11):
		await _wait_sim_time(0.1)
		var t_sec := float(i) * 0.1
		_measure("BWD_%02d" % i, t_sec)
		await _save_shot("bwd_%02d.png" % i)
	_send_key(KEY_S, false)

	# 4. Evaluate PASS / FAIL
	var min_h := 999.0
	var max_h := -999.0
	for h in _head_samples:
		min_h = minf(min_h, h)
		max_h = maxf(max_h, h)
	var head_delta := max_h - min_h

	var worst_foot := 999.0
	var worst_rec: Dictionary = {}
	var below_zero_count := 0
	for rec in _foot_samples:
		var fy: float = rec["min_foot_y"]
		if fy < 0.0:
			below_zero_count += 1
		if fy < worst_foot:
			worst_foot = fy
			worst_rec = rec

	var head_pass := (head_delta <= HEAD_TOLERANCE)
	var foot_pass := (worst_foot >= FOOT_CLIP_TOLERANCE)
	var overall_pass := head_pass and foot_pass

	print("=== RESULTS ===")
	print("HEAD_HEIGHT: min=%.3fm max=%.3fm delta=%.3fm (limit=%.3fm) -> %s" % [
		min_h, max_h, head_delta, HEAD_TOLERANCE, "PASS" if head_pass else "FAIL"
	])
	print("FOOT_CLIP: worst=%.3fm at %s (%s), below_0.0m=%d/%d (limit=%.3fm) -> %s" % [
		worst_foot, worst_rec.get("label", "?"), worst_rec.get("bone", "?"),
		below_zero_count, _foot_samples.size(), FOOT_CLIP_TOLERANCE,
		"PASS" if foot_pass else "FAIL"
	])
	print("OVERALL=%s" % ("PASS" if overall_pass else "FAIL"))
	print("SHOTS_DIR=%s" % OUT_DIR)

	quit(0 if overall_pass else 0) # Always exit 0 so we read full report cleanly
