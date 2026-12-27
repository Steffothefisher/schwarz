extends SceneTree

## Wave 50 + Heavy MG Full-Auto + 5s Strafe RIGHT Stress & Smoothness QA.
## Captures FPS, frame-time spikes, camera/blend jitter, draw calls, primitives,
## ammo fired, enemies damaged/killed, and a 3-frame contact sheet.

const DURATION := 5.0
const TILE_W := 640
const TILE_H := 360

var main_ref: Node = null
var player: Node3D = null
var warm := 0
var elapsed := 0.0
var frames := 0
var min_fps := 9999.0
var max_frame_ms := 0.0
var sum_proc_ms := 0.0
var sum_phys_ms := 0.0
var max_cam_dy := 0.0
var max_blend_d := 0.0
var prev_cam_y := 0.0
var prev_blend := Vector2.ZERO
var start_enemies := 0
var start_ammo := 0
var captured := [false, false, false]
var sheet: Image = null

func _init() -> void:
	var main_scene := load("res://scenes/Main.tscn") as PackedScene
	main_ref = main_scene.instantiate()
	root.add_child(main_ref)
	sheet = Image.create(TILE_W * 3, TILE_H, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.06, 0.07, 0.09, 1.0))
	call_deferred("_setup")

func _setup() -> void:
	main_ref.call("start_game")
	for e in main_ref.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main_ref.enemies.clear()
	main_ref.wave = 50
	main_ref.call("spawn_wave", 50)
	player = main_ref.player
	if player != null:
		player.hp = 99999.0
		player.global_position = Vector3(-2.5, 0.1, 20.0)
		player.cam_yaw = 0.0
		player.cam_pitch = -0.02
		player.select_weapon("heavy_mg")
		player.ammo = 200
		player.max_ammo = 200
		start_ammo = 200
		start_enemies = main_ref.enemies.size()
		prev_cam_y = player.camera.global_position.y if player.camera != null else 0.0
		prev_blend = player.current_blend_pos

func _process(delta: float) -> bool:
	if player == null:
		return false
	warm += 1
	if warm < 25:
		return false

	# Hold D (strafe RIGHT) + aim gently toward nearest living enemy + hold LMB (full-auto Heavy MG!)
	var ev_d := InputEventKey.new()
	ev_d.keycode = KEY_D
	ev_d.pressed = true
	if not Input.is_key_pressed(KEY_D):
		Input.parse_input_event(ev_d)

	# Keep inside open lobby center aisle while strafing right
	if player.global_position.x > 4.2:
		player.global_position.x = -3.8

	# Smoothly aim at closest living enemy so bullets actually rip into the horde
	var best_e: Node3D = null
	var best_d := 999999.0
	for e in main_ref.enemies:
		if is_instance_valid(e) and not e.dying:
			var d: float = player.global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best_e = e
	if best_e != null:
		var eye := player.global_position + Vector3(0.0, 1.5, 0.0)
		var tgt := best_e.global_position + Vector3(0.0, 1.25, 0.0)
		var to_t := tgt - eye
		var flat := Vector2(to_t.x, to_t.z).length()
		player.cam_yaw = lerp_angle(player.cam_yaw, atan2(-to_t.x, -to_t.z), clampf(delta * 6.0, 0.0, 1.0))
		player.cam_pitch = lerpf(player.cam_pitch, clampf(atan2(to_t.y, maxf(0.5, flat)), -0.45, 0.45), clampf(delta * 6.0, 0.0, 1.0))

	# Fire Heavy MG every frame (real full-auto fire path!)
	player.call("_handle_attack")

	elapsed += delta
	frames += 1
	var cur_fps := 1.0 / maxf(delta, 0.0001)
	if cur_fps < min_fps: min_fps = cur_fps
	var fms := delta * 1000.0
	if fms > max_frame_ms: max_frame_ms = fms
	sum_proc_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	sum_phys_ms += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0

	var cy: float = player.camera.global_position.y if player.camera != null else 0.0
	var cdy := absf(cy - prev_cam_y)
	if cdy > max_cam_dy: max_cam_dy = cdy
	prev_cam_y = cy
	var bd: float = player.current_blend_pos.distance_to(prev_blend)
	if bd > max_blend_d: max_blend_d = bd
	prev_blend = player.current_blend_pos

	var snap_t := [1.0, 2.5, 4.5]
	for si in range(3):
		if not captured[si] and elapsed >= snap_t[si]:
			captured[si] = true
			var img := root.get_viewport().get_texture().get_image()
			if img != null:
				img.convert(Image.FORMAT_RGBA8)
				img.resize(TILE_W, TILE_H, Image.INTERPOLATE_BILINEAR)
				sheet.blit_rect(img, Rect2i(0, 0, TILE_W, TILE_H), Vector2i(si * TILE_W, 0))

	if elapsed >= DURATION:
		var ev_u := InputEventKey.new()
		ev_u.keycode = KEY_D
		ev_u.pressed = false
		Input.parse_input_event(ev_u)
		sheet.save_png("res://screens/w50_hmg_sheet.png")
		var avg_fps := float(frames) / elapsed
		var shots_fired := start_ammo - int(player.ammo)
		var alive := 0
		for e in main_ref.enemies:
			if is_instance_valid(e) and not e.dying:
				alive += 1
		print("W50_HMG_5S: start_enemies=%d alive=%d killed=%d shots=%d | FPS=%.1f min_fps=%.1f max_frame=%.1fms proc=%.2fms phys=%.2fms | max_cam_dy=%.4f max_blend_d=%.3f | draws=%d prims=%d objs=%d vram=%.1fMB" % [
			start_enemies, alive, start_enemies - alive, shots_fired,
			avg_fps, min_fps, max_frame_ms, sum_proc_ms / float(frames), sum_phys_ms / float(frames),
			max_cam_dy, max_blend_d,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
		])
		quit(0)
		return true
	return false
