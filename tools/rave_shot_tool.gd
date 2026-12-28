extends SceneTree

## Standalone Godot 4.8 Video-Shot-Tool for Warehouse Rave.
## Run with Movie Maker Mode for frame-exact 1080p60 output:
##   Godot_v4.8-stable_win64_console.exe --path E:\spiele\BlacklightNoir \
##     --script res://tools/rave_shot_tool.gd --write-movie out.avi --fixed-fps 60 --resolution 1920x1080
##
## Environment variables (all optional):
##   SHOT_PRESET     : director_cut | hero_push | low_sweep | orbit_wide | dj_pov
##   SHOT_DURATION_S : float seconds (default: 8.0)
##   SHOT_AUDIO_JSON : optional path to beats/envelope JSON produced by render_godot_rave_shot.py
##   SHOT_FPS        : float fps hint (default: 60.0)

var _main: Node = null
var _cam: Camera3D = null
var _rave_ctrl: Node = null
var _preset: String = "director_cut"
var _duration: float = 8.0
var _fps: float = 60.0
var _elapsed: float = 0.0
var _frame_idx: int = 0
var _ready_to_roll: bool = false
var _warmup_frames: int = 12
var _bass_env: PackedFloat32Array = PackedFloat32Array()
var _snare_env: PackedFloat32Array = PackedFloat32Array()
var _env_rate: float = 60.0
var _shake_amp: float = 0.0
var _fov_punch: float = 0.0
var _base_fov: float = 68.0
var _last_cut_idx: int = -1
var _cut_times: Array[float] = [0.0, 2.0, 4.0, 6.0]

func _init() -> void:
	_preset = OS.get_environment("SHOT_PRESET")
	if _preset.is_empty():
		_preset = "director_cut"
	var dur_s := OS.get_environment("SHOT_DURATION_S")
	if not dur_s.is_empty():
		_duration = maxf(0.5, dur_s.to_float())
	var fps_s := OS.get_environment("SHOT_FPS")
	if not fps_s.is_empty():
		_fps = maxf(10.0, fps_s.to_float())
	_load_audio_envelope(OS.get_environment("SHOT_AUDIO_JSON"))
	call_deferred("_setup")

func _load_audio_envelope(json_path: String) -> void:
	if json_path.is_empty() or not FileAccess.file_exists(json_path):
		return
	var txt := FileAccess.get_file_as_string(json_path)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	if d.has("rate"):
		_env_rate = maxf(1.0, float(d["rate"]))
	if d.has("bass"):
		for v in d["bass"]:
			_bass_env.append(float(v))
	if d.has("snare"):
		for v in d["snare"]:
			_snare_env.append(float(v))
	if d.has("cut_times"):
		var ct: Array[float] = []
		for t in d["cut_times"]:
			ct.append(float(t))
		if ct.size() >= 2:
			_cut_times = ct
	print("[RaveShot] Loaded envelope: bass=%d snare=%d rate=%.1f cuts=%d" % [
		_bass_env.size(), _snare_env.size(), _env_rate, _cut_times.size()
	])

func _setup() -> void:
	_main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(_main)
	for _i in range(6):
		await process_frame

	_main.switch_level("warehouse_rave")
	if _main.hud != null:
		_main.hud.show_start(false)
		_main.hud.visible = false

	# Hide player avatar if present so shots stay pure concert visuals
	var player := _main.get_node_or_null("Player")
	if player != null and player is Node3D:
		(player as Node3D).visible = false

	for _i in range(6):
		await process_frame

	_rave_ctrl = _find_node_by_name(_main, "WarehouseRaveController")
	_cam = Camera3D.new()
	_cam.fov = _base_fov
	_cam.far = 260.0
	_main.add_child(_cam)
	_cam.current = true
	_ready_to_roll = true
	print("[RaveShot] START preset=%s duration=%.2fs fps=%.1f" % [_preset, _duration, _fps])

func _find_node_by_name(node: Node, target: String) -> Node:
	if node.name == target:
		return node
	for c in node.get_children():
		var hit := _find_node_by_name(c, target)
		if hit != null:
			return hit
	return null

func _sample_env(arr: PackedFloat32Array, t: float, fallback: float) -> float:
	if arr.is_empty():
		return fallback
	var idx := clampi(int(round(t * _env_rate)), 0, arr.size() - 1)
	return arr[idx]

func _process(delta: float) -> bool:
	if not _ready_to_roll or _cam == null:
		return false
	if _warmup_frames > 0:
		_warmup_frames -= 1
		return false

	_frame_idx += 1
	_elapsed = float(_frame_idx - 1) / _fps
	if _elapsed >= _duration:
		print("[RaveShot] DONE frames=%d elapsed=%.2fs" % [_frame_idx, _elapsed])
		quit(0)
		return true

	# Deterministic audio-driven bass/snare (from pre-analyzed JSON or fallback synthetic beat)
	var fallback_bass := 0.5 + 0.5 * sin(_elapsed * TAU * 2.867) # ~172 BPM DnB fallback
	var fallback_snare := 1.0 if fmod(_elapsed, 0.697) > 0.61 else 0.0
	var bass := _sample_env(_bass_env, _elapsed, fallback_bass)
	var snare := _sample_env(_snare_env, _elapsed, fallback_snare)

	if _rave_ctrl != null and is_instance_valid(_rave_ctrl):
		_rave_ctrl.set("external_bass", bass)
		_rave_ctrl.set("external_snare", snare)

	# Punch FOV & micro-shake on hard snares
	if snare > 0.58:
		_fov_punch = maxf(_fov_punch, 4.2 * snare)
		_shake_amp = maxf(_shake_amp, 0.16 * snare)
	else:
		_fov_punch = maxf(0.0, _fov_punch - delta * 24.0)
		_shake_amp = maxf(0.0, _shake_amp - delta * 1.4)

	var u := clampf(_elapsed / _duration, 0.0, 1.0)
	var pos := Vector3(0.0, 6.2, 24.0)
	var target := Vector3(0.0, 8.2, -30.0)
	var fov := _base_fov

	var active_shot := _preset
	var local_u := u
	if _preset == "director_cut":
		var cut_idx := 0
		for i in range(_cut_times.size()):
			if _elapsed >= _cut_times[i]:
				cut_idx = i
		var t0 := _cut_times[cut_idx]
		var t1 := _cut_times[cut_idx + 1] if (cut_idx + 1 < _cut_times.size()) else _duration
		local_u = clampf((_elapsed - t0) / maxf(0.01, t1 - t0), 0.0, 1.0)
		if cut_idx != _last_cut_idx:
			_last_cut_idx = cut_idx
			_fov_punch = 3.5
		match cut_idx % 4:
			0: active_shot = "hero_push"
			1: active_shot = "low_sweep"
			2: active_shot = "orbit_wide"
			3: active_shot = "dj_pov"

	match active_shot:
		"hero_push":
			pos = Vector3(sin(local_u * PI) * 2.2, lerpf(6.6, 5.2, local_u), lerpf(28.0, 10.0, local_u))
			target = Vector3(0.0, lerpf(8.2, 9.2, local_u), -30.0)
			fov = lerpf(72.0, 60.0, local_u)
		"low_sweep":
			pos = Vector3(lerpf(-17.0, 17.0, local_u), lerpf(2.8, 3.8, sin(local_u * PI)), lerpf(12.0, 6.0, sin(local_u * PI)))
			target = Vector3(0.0, 9.4, -30.0)
			fov = 74.0
		"orbit_wide":
			var ang := lerpf(-0.62, 0.62, local_u)
			var rad := 26.0
			pos = Vector3(sin(ang) * rad, 10.5 + cos(local_u * TAU) * 1.4, -10.0 + cos(ang) * rad)
			target = Vector3(0.0, 8.0, -28.0)
			fov = 70.0
		"dj_pov":
			pos = Vector3(sin(local_u * TAU) * 3.5, 4.4 + local_u * 1.2, -16.0)
			target = Vector3(0.0, 8.8, -32.0)
			fov = 78.0
		_:
			pos = Vector3(0.0, 6.2, lerpf(26.0, 14.0, local_u))
			target = Vector3(0.0, 8.2, -30.0)
			fov = 68.0

	# Deterministic micro-shake (no RNG jitter)
	var sx := sin(_elapsed * 73.0) * _shake_amp
	var sy := cos(_elapsed * 91.0) * _shake_amp * 0.7
	_cam.global_position = pos + Vector3(sx, sy, 0.0)
	_cam.look_at(target, Vector3.UP)
	_cam.fov = fov - _fov_punch
	return false
