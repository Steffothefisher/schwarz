extends Node3D
class_name WarehouseRaveController

## Self-contained real-time animator for the Warehouse Rave map:
## - Sweeping colored additive laser beams through the hall
## - Rotating & pulsing 3D holographic sculpture behind the DJ booth
## - Beat-reactive colored stage lights

var lasers: Array[Dictionary] = [] # {"pivot": Node3D, "phase": float, "spd": float, "base_x": float, "base_y": float, "amp_x": float, "amp_y": float}
var holo_root: Node3D = null
var holo_rings: Array[Node3D] = []
var holo_core: Node3D = null
var rave_lights: Array[OmniLight3D] = []
var stage_screen_mat: StandardMaterial3D = null
var stage_tex_calm: Texture2D = null
var stage_tex_spark: Texture2D = null
var _t: float = 0.0
var _last_spark: bool = false
var _spark_hold: float = 0.0

## Optional live audio reactivity (set >= 0.0 by AudioEffectSpectrumAnalyzer tools such as rave_shot_tool.gd).
## When negative, falls back to the built-in ~129 BPM pulse for normal gameplay.
var external_bass: float = -1.0
var external_snare: float = -1.0

func _process(delta: float) -> void:
	_t += delta
	var use_ext: bool = (external_bass >= 0.0)
	var beat: float = clampf(external_bass, 0.0, 1.5) if use_ext else (0.5 + 0.5 * sin(_t * TAU * 2.15))
	var snare: float = clampf(external_snare, 0.0, 1.5) if (use_ext and external_snare >= 0.0) else 0.0

	# Pulse the giant Titan LED screen behind the DJ between calm & golden-spark frames on drop beats / snares!
	if stage_screen_mat != null and stage_tex_calm != null and stage_tex_spark != null:
		var use_spark: bool = false
		if use_ext:
			if snare > 0.55:
				_spark_hold = 0.14
			else:
				_spark_hold = maxf(0.0, _spark_hold - delta)
			use_spark = (_spark_hold > 0.0) or (beat > 0.92)
		else:
			use_spark = (fmod(_t, 2.2) > 1.35)
		if use_spark != _last_spark:
			_last_spark = use_spark
			stage_screen_mat.albedo_texture = stage_tex_spark if use_spark else stage_tex_calm
			stage_screen_mat.emission_texture = stage_tex_spark if use_spark else stage_tex_calm
		stage_screen_mat.emission_energy_multiplier = 0.95 + beat * 0.75 + snare * 0.45

	# Animate sweeping multi-color laser beams
	var laser_boost: float = 1.0 + beat * 0.55 if use_ext else 1.0
	for l in lasers:
		var piv: Node3D = l["pivot"]
		if not is_instance_valid(piv):
			continue
		var ph: float = float(l["phase"])
		var sp: float = float(l["spd"])
		var rx: float = float(l["base_x"]) + sin(_t * sp * laser_boost + ph) * float(l["amp_x"])
		var ry: float = float(l["base_y"]) + cos(_t * sp * 0.73 * laser_boost + ph * 1.4) * float(l["amp_y"])
		piv.rotation_degrees = Vector3(rx, ry, 0.0)

	# Animate giant 3D hologram sculpture behind the DJ
	if holo_root != null and is_instance_valid(holo_root):
		holo_root.position.y = 7.4 + sin(_t * 1.4) * 0.55
	for i in range(holo_rings.size()):
		var ring := holo_rings[i]
		if not is_instance_valid(ring):
			continue
		var dir_s: float = 1.0 if (i % 2 == 0) else -1.0
		ring.rotation.x += delta * (0.65 + float(i) * 0.25) * dir_s
		ring.rotation.y += delta * (0.95 + float(i) * 0.18)
		ring.rotation.z += delta * 0.35 * dir_s
	if holo_core != null and is_instance_valid(holo_core):
		holo_core.rotation.y += delta * 1.6
		holo_core.rotation.x += delta * 0.85
		var cs: float = 1.0 + beat * 0.28
		holo_core.scale = Vector3.ONE * cs

	# Pulse stage OmniLights to the beat
	for i in range(rave_lights.size()):
		var ol := rave_lights[i]
		if not is_instance_valid(ol):
			continue
		if use_ext:
			ol.light_energy = 2.6 + beat * 9.5 + snare * 4.0
		else:
			var p := 0.5 + 0.5 * sin(_t * TAU * 1.075 + float(i) * 1.57)
			ol.light_energy = 3.8 + p * 6.5
