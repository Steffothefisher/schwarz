extends Node
class_name AudioSFX

## Procedural zero-asset sound synthesizer for Schwarz (Godot 4.8).
## Generates crisp AudioStreamWAV clips at startup so every action has punchy audio
## and automatically pitches down during Bullet Time!

const SAMPLE_RATE := 22050
var clips: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var next_idx: int = 0
var lowpass_fx: AudioEffectLowPassFilter = null
var reverb_fx: AudioEffectReverb = null
var music_player: AudioStreamPlayer = null

func _ready() -> void:
	# Add Schwarz Marble Hall Reverb + Bullet-Time LowPass Filter to Master bus!
	var bus_idx := AudioServer.get_bus_index("Master")
	lowpass_fx = AudioEffectLowPassFilter.new()
	lowpass_fx.cutoff_hz = 20000.0
	lowpass_fx.resonance = 0.45
	AudioServer.add_bus_effect(bus_idx, lowpass_fx)

	reverb_fx = AudioEffectReverb.new()
	reverb_fx.room_size = 0.72
	reverb_fx.damping = 0.42
	reverb_fx.wet = 0.22
	reverb_fx.dry = 0.9
	AudioServer.add_bus_effect(bus_idx, reverb_fx)

	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		players.append(p)

	clips["shoot"] = _make_synth(0.11, 520.0, 95.0, 0.25, "noise_mix")
	clips["headshot"] = _make_synth(0.18, 980.0, 1480.0, 0.26, "sine")
	clips["hit"] = _make_synth(0.08, 180.0, 65.0, 0.22, "square")
	clips["jump"] = _make_synth(0.12, 220.0, 410.0, 0.16, "sine")
	clips["double_jump"] = _make_synth(0.16, 360.0, 690.0, 0.2, "triangle")
	clips["wall_kick"] = _make_synth(0.11, 300.0, 510.0, 0.18, "square")
	clips["claw"] = _make_synth(0.16, 210.0, 60.0, 0.24, "noise_mix")
	clips["slam"] = _make_synth(0.36, 110.0, 32.0, 0.34, "noise_mix")
	clips["rocket"] = _make_synth(0.32, 160.0, 55.0, 0.28, "noise_mix")
	clips["explosion"] = _make_synth(0.55, 115.0, 28.0, 0.38, "noise_mix")
	clips["consume"] = _make_synth(0.28, 160.0, 420.0, 0.24, "sine")
	clips["reload"] = _make_synth(0.14, 340.0, 490.0, 0.16, "square")
	clips["heal"] = _make_synth(0.24, 480.0, 740.0, 0.2, "sine")
	clips["footstep"] = _make_synth(0.055, 145.0, 72.0, 0.1, "noise_mix")
	clips["ricochet"] = _make_synth(0.09, 1650.0, 720.0, 0.14, "sine")
	clips["glass_break"] = _make_synth(0.26, 2200.0, 480.0, 0.22, "noise_mix")

	# Real MIT-licensed recorded WAV weapon sounds (JohnnyRouddro/Godot_Third_Person_Shooter)
	var pf := load("res://assets/audio/Pistol_fire.wav")
	if pf != null:
		clips["shoot"] = pf
	var rf := load("res://assets/audio/Rifle_fire.wav")
	if rf != null:
		clips["rocket"] = rf
	var pr := load("res://assets/audio/Pistol_reload.wav")
	if pr != null:
		clips["reload"] = pr

	# Reactive procedural Breakbeat/Industrial loop (filtered by Master LowPass in Bullet Time!)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Master"
	music_player.stream = _make_breakbeat_loop()
	music_player.volume_db = -14.0
	add_child(music_player)
	music_player.play()

func set_bullet_time_filter(bt_blend: float) -> void:
	# bt_blend: 0.0 = normal, 1.0 = full Schwarz Bullet Time!
	if lowpass_fx != null:
		lowpass_fx.cutoff_hz = lerpf(20000.0, 950.0, bt_blend)
	if reverb_fx != null:
		reverb_fx.wet = lerpf(0.22, 0.52, bt_blend)
	if music_player != null:
		music_player.pitch_scale = lerpf(1.0, 0.62, bt_blend)
		music_player.volume_db = lerpf(-14.0, -17.5, bt_blend)

func play(clip_name: String, vol_db: float = -4.0, pitch_scale_override: float = -1.0) -> void:
	if not clips.has(clip_name) or players.is_empty():
		return
	var p: AudioStreamPlayer = players[next_idx]
	next_idx = (next_idx + 1) % players.size()
	p.stream = clips[clip_name]
	p.volume_db = vol_db
	if pitch_scale_override > 0.0:
		p.pitch_scale = pitch_scale_override
	else:
		# Subtle Schwarz pitch drop when Bullet Time slows the engine!
		p.pitch_scale = clampf(0.58 + Engine.time_scale * 0.45, 0.52, 1.08)
	p.play()

func _make_synth(dur: float, f_start: float, f_end: float, amp: float, mode: String) -> AudioStreamWAV:
	var count := maxi(1, int(dur * SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var freq := lerpf(f_start, f_end, t)
		phase += (TAU * freq) / float(SAMPLE_RATE)
		var env := (1.0 - t) * (1.0 - t)
		var s := 0.0
		match mode:
			"sine":
				s = sin(phase)
			"square":
				s = 1.0 if sin(phase) >= 0.0 else -1.0
			"triangle":
				s = asin(sin(phase)) * (2.0 / PI)
			"noise_mix":
				s = sin(phase) * 0.55 + randf_range(-1.0, 1.0) * 0.45
		var sample_i16 := int(clampf(s * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample_i16)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _make_breakbeat_loop() -> AudioStreamWAV:
	# 130 BPM 2-bar industrial breakbeat synthesized at startup (zero external assets)
	var dur := 1.846 # 4 beats @ 130 BPM
	var count := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var bass_phase := 0.0
	var kick_phase := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var beat := fmod(t * 2.1667, 4.0) # 0..4
		var step := fmod(beat, 1.0)
		var sub := fmod(beat, 0.5)
		# Kick on 0, 1.5, 2.0, 3.25
		var kick_env := 0.0
		for kb in [0.0, 1.5, 2.0, 3.25]:
			var dt_k: float = beat - float(kb)
			if dt_k >= 0.0 and dt_k < 0.22:
				kick_env = maxf(kick_env, exp(-dt_k * 20.0))
		kick_phase += (TAU * (48.0 + kick_env * 85.0)) / float(SAMPLE_RATE)
		var kick := sin(kick_phase) * kick_env * 0.55
		# Snare/hat noise on 1, 3 + offbeat hats
		var snare_env := 0.0
		if (beat >= 1.0 and beat < 1.2) or (beat >= 3.0 and beat < 3.2):
			snare_env = exp(-step * 24.0) * 0.28
		var hat_env := exp(-sub * 42.0) * 0.08
		var perc := randf_range(-1.0, 1.0) * (snare_env + hat_env)
		# Dark Schwarz industrial bassline
		var bass_freq := 55.0 if beat < 2.0 else (61.7 if beat < 3.0 else 49.0)
		bass_phase += (TAU * bass_freq) / float(SAMPLE_RATE)
		var bass := (1.0 if sin(bass_phase) > 0.0 else -1.0) * 0.14 * (0.65 + 0.35 * sin(t * 14.0))
		var s := clampf(kick + perc + bass, -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav
