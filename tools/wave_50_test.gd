extends SceneTree

## Reusable Wave 50 Stress & Damage Test:
## Strafes RIGHT continuously for 5.0s while firing Heavy MG strictly NORTH (-Z)
## down the open Lobby center aisle. Measures clean FPS (zero screenshot stalls
## during measurement!) and exact damage/kills/DPS.

const DURATION := 5.0

var main_ref: Node = null
var player: Node3D = null
var warm := 0
var elapsed := 0.0
var frames := 0
var min_fps := 9999.0
var max_frame_ms := 0.0
var sum_proc_ms := 0.0
var sum_phys_ms := 0.0
var start_enemies := 0
var start_ammo := 0
var start_total_hp := 0.0
var enemy_refs: Array = []

func _init() -> void:
	var main_scene := load("res://scenes/Main.tscn") as PackedScene
	main_ref = main_scene.instantiate()
	root.add_child(main_ref)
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
		player.global_position = Vector3(-3.0, 0.1, 22.0)
		player.cam_yaw = 0.0   # Strictly NORTH (-Z)
		player.cam_pitch = 0.0 # Level horizon
		player.select_weapon("heavy_mg")
		player.ammo = 200
		player.max_ammo = 200
		start_ammo = 200
		enemy_refs = main_ref.enemies.duplicate()
		start_enemies = enemy_refs.size()
		start_total_hp = 0.0
		for e in enemy_refs:
			if is_instance_valid(e) and "hp" in e:
				start_total_hp += maxf(0.0, float(e.hp))

func _process(delta: float) -> bool:
	if player == null:
		return false
	warm += 1
	if warm < 30:
		return false

	# Keep player alive & facing strictly NORTH (-Z) while strafing RIGHT (D)
	player.hp = 99999.0
	player.cam_yaw = 0.0
	player.cam_pitch = 0.0
	if not Input.is_key_pressed(KEY_D):
		var ev_d := InputEventKey.new()
		ev_d.keycode = KEY_D
		ev_d.pressed = true
		Input.parse_input_event(ev_d)

	# Keep inside clear center aisle (pillars sit at x = ±6.1)
	if player.global_position.x > 3.5:
		player.global_position.x = -3.5

	# Full-auto Heavy MG fire straight NORTH
	player.call("_handle_attack")

	elapsed += delta
	frames += 1
	var cur_fps := 1.0 / maxf(delta, 0.0001)
	if cur_fps < min_fps: min_fps = cur_fps
	var fms := delta * 1000.0
	if fms > max_frame_ms: max_frame_ms = fms
	sum_proc_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	sum_phys_ms += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0

	if elapsed >= DURATION:
		var ev_u := InputEventKey.new()
		ev_u.keycode = KEY_D
		ev_u.pressed = false
		Input.parse_input_event(ev_u)

		var alive := 0
		var rem_hp := 0.0
		for e in enemy_refs:
			if is_instance_valid(e) and not e.dying:
				alive += 1
				if "hp" in e:
					rem_hp += maxf(0.0, float(e.hp))
		var killed := start_enemies - alive
		var dmg_dealt := maxf(0.0, start_total_hp - rem_hp)
		var shots := start_ammo - int(player.ammo)
		var avg_fps := float(frames) / elapsed
		var dps := dmg_dealt / elapsed

		print("WAVE_50_TEST | dir=RIGHT aim=NORTH(0,0) dur=%.2fs" % elapsed)
		print("  FPS: avg=%.1f min=%.1f max_frame=%.1fms proc=%.2fms phys=%.2fms" % [
			avg_fps, min_fps, max_frame_ms, sum_proc_ms / float(frames), sum_phys_ms / float(frames)
		])
		print("  RENDER: draws=%d prims=%d objs=%d vram=%.1fMB" % [
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
		])
		print("  COMBAT: enemies=%d->%d killed=%d | shots=%d | total_dmg=%.1f | dps=%.1f" % [
			start_enemies, alive, killed, shots, dmg_dealt, dps
		])
		quit(0)
		return true
	return false
