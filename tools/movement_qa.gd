extends SceneTree

## Movement QA Engine: drives the real Player in 4 pure cardinal directions
## (FORWARD, BACKWARD, LEFT, RIGHT) for 5.0s each, logs exact velocity/camera/anim
## jitter metrics, and saves a labeled 4x3 contact sheet to screens/movement_qa_sheet.png.

const DIR_DURATION := 5.0
const DIRS := [
	["FORWARD", Vector3(0.0, 0.0, -1.0)],
	["BACKWARD", Vector3(0.0, 0.0, 1.0)],
	["LEFT", Vector3(-1.0, 0.0, 0.0)],
	["RIGHT", Vector3(1.0, 0.0, 0.0)],
]
const TILE_W := 480
const TILE_H := 270

var main_ref: Node = null
var player: Node3D = null
var warm := 0
var phase := 0
var phase_t := 0.0
var captured_in_phase := [false, false, false]
var sheet: Image = null

# Per-phase telemetry
var samples_spd: Array[float] = []
var samples_y: Array[float] = []
var samples_cam_dy: Array[float] = []
var samples_blend_d: Array[float] = []
var prev_anim_state := ""
var prev_blend := Vector2.ZERO
var prev_cam_y := 0.0
var prev_vel_dir := Vector3.ZERO
var anim_switches := 0
var dir_reversals := 0
var frame_count := 0
var total_dt := 0.0

func _init() -> void:
	var main_scene := load("res://scenes/Main.tscn") as PackedScene
	main_ref = main_scene.instantiate()
	root.add_child(main_ref)
	sheet = Image.create(TILE_W * 3, TILE_H * 4, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.06, 0.07, 0.09, 1.0))
	call_deferred("_setup")

func _setup() -> void:
	main_ref.call("start_game")
	# Keep 1 harmless hidden frozen enemy far away so MAP_CLEARED never fires!
	for i in range(main_ref.enemies.size()):
		var e: Node = main_ref.enemies[i]
		if is_instance_valid(e):
			if i == 0:
				e.set_physics_process(false)
				e.set_process(false)
				e.visible = false
				e.global_position = Vector3(0.0, 0.0, -50.0)
			else:
				e.queue_free()
	if main_ref.enemies.size() > 1:
		var kept = main_ref.enemies[0]
		main_ref.enemies.clear()
		main_ref.enemies.append(kept)
	player = main_ref.player
	if player != null:
		player.global_position = Vector3(0.0, 0.1, 18.0)
		player.velocity = Vector3.ZERO
		player.cam_yaw = 0.0
		player.cam_pitch = -0.10
		player.hp = 99999.0
		player.autopilot_enabled = true
		player._ap_move_dir = Vector3.ZERO
	_reset_phase_metrics()

func _reset_phase_metrics() -> void:
	samples_spd.clear()
	samples_y.clear()
	samples_cam_dy.clear()
	samples_blend_d.clear()
	anim_switches = 0
	dir_reversals = 0
	frame_count = 0
	total_dt = 0.0
	captured_in_phase = [false, false, false]
	if player != null:
		prev_anim_state = str(player.current_anim_state)
		prev_blend = player.current_blend_pos
		prev_cam_y = player.camera.global_position.y if player.camera != null else 0.0
		prev_vel_dir = Vector3.ZERO

func _process(delta: float) -> bool:
	if player == null:
		return false
	warm += 1
	if warm < 20:
		return false
	if phase >= DIRS.size():
		sheet.save_png("res://screens/movement_qa_sheet.png")
		print("MOVEMENT_QA_DONE sheet=res://screens/movement_qa_sheet.png")
		quit(0)
		return true

	# Use real InputEventKey presses so we test the exact player movement pipeline (no autopilot interference)!
	var info: Array = DIRS[phase]
	var label: String = info[0]
	var dir_vec: Vector3 = info[1]
	player.autopilot_enabled = false
	player.cam_yaw = 0.0
	player.cam_pitch = -0.10
	for kc in [KEY_W, KEY_S, KEY_A, KEY_D]:
		var want_down: bool = (
			(kc == KEY_W and label == "FORWARD")
			or (kc == KEY_S and label == "BACKWARD")
			or (kc == KEY_A and label == "LEFT")
			or (kc == KEY_D and label == "RIGHT")
		)
		if Input.is_key_pressed(kc) != want_down:
			var ev := InputEventKey.new()
			ev.keycode = kc
			ev.pressed = want_down
			Input.parse_input_event(ev)

	# Keep inside open lobby center aisle (pillars are at x = ±6.1 due to level_root.scale.x = 0.5)
	if absf(player.global_position.x) > 4.2:
		player.global_position.x = -signf(player.global_position.x) * 3.8
	if player.global_position.z < -22.0 or player.global_position.z > 24.0:
		player.global_position.z = 12.0 if dir_vec.z < 0.0 else -12.0

	phase_t += delta
	total_dt += delta
	frame_count += 1

	var hv := Vector2(player.velocity.x, player.velocity.z)
	var hspd := hv.length()
	samples_spd.append(hspd)
	samples_y.append(player.global_position.y)
	var cur_cam_y: float = player.camera.global_position.y if player.camera != null else 0.0
	samples_cam_dy.append(absf(cur_cam_y - prev_cam_y))
	prev_cam_y = cur_cam_y
	var cur_blend: Vector2 = player.current_blend_pos
	samples_blend_d.append(cur_blend.distance_to(prev_blend))
	prev_blend = cur_blend

	var cur_state := str(player.current_anim_state)
	if cur_state != prev_anim_state:
		anim_switches += 1
		prev_anim_state = cur_state

	var vdir := Vector3(player.velocity.x, 0.0, player.velocity.z)
	if vdir.length() > 0.5:
		vdir = vdir.normalized()
		if prev_vel_dir.length() > 0.5 and vdir.dot(prev_vel_dir) < 0.5:
			dir_reversals += 1
		prev_vel_dir = vdir

	# Capture 3 snapshots per direction (t = 1.0, 2.5, 4.0)
	var snap_times := [1.0, 2.5, 4.0]
	for si in range(3):
		if not captured_in_phase[si] and phase_t >= snap_times[si]:
			captured_in_phase[si] = true
			var vp_img := root.get_viewport().get_texture().get_image()
			if vp_img != null:
				vp_img.convert(Image.FORMAT_RGBA8)
				vp_img.resize(TILE_W, TILE_H, Image.INTERPOLATE_BILINEAR)
				sheet.blit_rect(vp_img, Rect2i(0, 0, TILE_W, TILE_H), Vector2i(si * TILE_W, phase * TILE_H))

	if phase_t >= DIR_DURATION:
		_print_phase_report(label)
		phase += 1
		phase_t = 0.0
		if player != null:
			player.global_position = Vector3(0.0, 0.1, 8.0)
			player.velocity = Vector3.ZERO
		_reset_phase_metrics()

	return false

func _print_phase_report(label: String) -> void:
	var n := maxi(1, samples_spd.size())
	var sum := 0.0
	var min_s := 9999.0
	var max_s := 0.0
	var min_y := 9999.0
	var max_y := -9999.0
	var max_cdy := 0.0
	var max_bd := 0.0
	for i in range(samples_spd.size()):
		var s := samples_spd[i]
		sum += s
		if s < min_s: min_s = s
		if s > max_s: max_s = s
		var y := samples_y[i]
		if y < min_y: min_y = y
		if y > max_y: max_y = y
		if samples_cam_dy[i] > max_cdy: max_cdy = samples_cam_dy[i]
		if samples_blend_d[i] > max_bd: max_bd = samples_blend_d[i]
	var avg := sum / float(n)
	var var_sum := 0.0
	for s in samples_spd:
		var_sum += (s - avg) * (s - avg)
	var std := sqrt(var_sum / float(n))
	var fps := float(frame_count) / maxf(total_dt, 0.001)
	print("MOV_QA %-8s | fps=%5.1f | spd avg=%.2f min=%.2f max=%.2f std=%.2f | y=[%.3f..%.3f] | max_cam_dy=%.4f | max_blend_d=%.3f | anim_sw=%d | rev=%d | state=%s" % [
		label, fps, avg, min_s, max_s, std, min_y, max_y, max_cdy, max_bd, anim_switches, dir_reversals, str(player.current_anim_state)
	])
