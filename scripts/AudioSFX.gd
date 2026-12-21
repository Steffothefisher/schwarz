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
var current_track_idx: int = 0
var music_muted: bool = true
var track_cache: Dictionary = {}

const TRACKS := [
	{"name": "Berlin Bunker", "bpm": 130.0, "root": 55.0, "style": "techno", "notes": [1.0, 1.0, 1.189, 1.0, 1.335, 1.0, 0.891, 1.0]},
	{"name": "Emerald Sub", "bpm": 122.0, "root": 43.65, "style": "deephouse", "notes": [1.0, 1.189, 1.335, 1.498, 1.0, 1.189, 1.0, 0.891]},
	{"name": "Schwarz Afterhour", "bpm": 126.0, "root": 36.71, "style": "dub", "notes": [1.0, 1.0, 1.0, 1.189, 1.0, 1.335, 1.189, 1.0]},
	{"name": "Concrete Pulse", "bpm": 134.0, "root": 41.2, "style": "techno", "notes": [1.0, 1.0, 1.059, 1.0, 1.189, 1.0, 1.059, 0.891]},
	{"name": "Velvet Lowpass", "bpm": 120.0, "root": 32.7, "style": "deephouse", "notes": [1.0, 1.189, 1.498, 1.335, 1.189, 1.0, 1.335, 1.498]},
	{"name": "Neon Corridor", "bpm": 128.0, "root": 49.0, "style": "melodic", "notes": [1.0, 1.189, 1.335, 1.498, 1.782, 1.498, 1.335, 1.189]},
	{"name": "Subway Acid", "bpm": 132.0, "root": 55.0, "style": "acid", "notes": [1.0, 1.189, 1.0, 1.498, 1.0, 1.059, 1.335, 0.891]},
	{"name": "Glass Atrium", "bpm": 124.0, "root": 61.74, "style": "dub", "notes": [1.0, 1.335, 1.189, 1.0, 1.498, 1.189, 1.0, 0.891]},
	{"name": "Lobby Riot", "bpm": 136.0, "root": 46.25, "style": "techno", "notes": [1.0, 1.0, 1.498, 1.0, 1.0, 1.189, 1.059, 1.0]},
	{"name": "Dawn Over Steel", "bpm": 123.0, "root": 36.71, "style": "deephouse", "notes": [1.0, 1.189, 1.335, 1.189, 1.498, 1.335, 1.189, 0.891]},
]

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

	# Master Hard Limiter so rapid-fire heavy_mg / stacked explosions NEVER clip or distort!
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.5
	limiter.pre_gain_db = -1.5
	AudioServer.add_bus_effect(bus_idx, limiter)

	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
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
	clips["ricochet"] = _make_metallic_ricochet()
	clips["glass_break"] = _make_synth(0.26, 2200.0, 480.0, 0.22, "noise_mix")
	clips["radio"] = _make_synth(0.09, 1320.0, 1760.0, 0.12, "square")
	clips["callout_danger"] = _make_callout_danger()
	clips["callout_flank"] = _make_synth(0.14, 1480.0, 1020.0, 0.16, "triangle")
	clips["whistle"] = _make_dog_whistle()
	clips["silenced"] = _make_silenced_shot()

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

	# Reactive 10-track Deep House & Techno deck (filtered by Master LowPass in Bullet Time!)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	music_player.volume_db = -12.5
	add_child(music_player)
	play_track(1) # Start with Emerald Sub (122 BPM Deep House)

func play_track(idx: int) -> String:
	current_track_idx = posmod(idx, TRACKS.size())
	var tinfo: Dictionary = TRACKS[current_track_idx]
	if not track_cache.has(current_track_idx):
		track_cache[current_track_idx] = _make_club_track(tinfo)
	if music_player != null:
		music_player.stream = track_cache[current_track_idx]
		if not music_muted:
			music_player.play()
	return "[%d/%d] %s (%d BPM)" % [current_track_idx + 1, TRACKS.size(), str(tinfo["name"]), int(tinfo["bpm"])]

func next_track() -> String:
	return play_track(current_track_idx + 1)

func toggle_music_mute() -> bool:
	music_muted = not music_muted
	if music_player != null:
		if music_muted:
			music_player.stop()
		else:
			music_player.play()
	return music_muted

func set_bullet_time_filter(bt_blend: float) -> void:
	# bt_blend: 0.0 = normal, 1.0 = full Schwarz Bullet Time!
	if lowpass_fx != null:
		lowpass_fx.cutoff_hz = lerpf(20000.0, 950.0, bt_blend)
	if reverb_fx != null:
		reverb_fx.wet = lerpf(0.22, 0.52, bt_blend)
	if music_player != null:
		music_player.pitch_scale = lerpf(1.0, 0.62, bt_blend)
		music_player.volume_db = lerpf(-12.5, -16.5, bt_blend)

func play(clip_name: String, vol_db: float = -4.0, pitch_scale_override: float = -1.0) -> void:
	if not clips.has(clip_name) or players.is_empty():
		return
	var target_stream: AudioStream = clips[clip_name]
	var eff_vol: float = vol_db
	# Prevent heavy_mg / rapid rifle overlap clipping by ducking & reusing active voices of the same clip
	if clip_name == "rocket":
		var active_same := 0
		for pl in players:
			if pl.playing and pl.stream == target_stream:
				active_same += 1
				if active_same >= 2:
					pl.stop() # Cap simultaneous rifle voices at 2 for crisp non-distorted full-auto!
		eff_vol = minf(eff_vol, -8.5)
	var p: AudioStreamPlayer = players[next_idx]
	next_idx = (next_idx + 1) % players.size()
	p.stream = target_stream
	p.volume_db = eff_vol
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

func _make_club_track(info: Dictionary) -> AudioStreamWAV:
	# 2-bar (8-beat) seamless Deep House / Techno loop with sidechained kick, offbeat hats, claps & synth stabs
	var bpm: float = info["bpm"]
	var root_f: float = info["root"]
	var style: String = info["style"]
	var notes: Array = info["notes"]
	var beats_total := 8.0
	var beat_dur := 60.0 / bpm
	var dur := beats_total * beat_dur
	var count := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)

	var kick_phase := 0.0
	var bass_phase := 0.0
	var pad1_p := 0.0
	var pad2_p := 0.0
	var pad3_p := 0.0
	var acid_p := 0.0

	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var beat := t / beat_dur
		var bpos := fmod(beat, 1.0)
		var half := fmod(beat + 0.5, 1.0)
		var bar_beat := fmod(beat, 4.0)
		var step_idx := int(floor(beat)) % notes.size()
		var nmult: float = float(notes[step_idx])

		# 1. Punchy 4-on-the-floor kick with pitch envelope
		var kick_env := exp(-bpos * (14.0 if style == "deephouse" else 17.0))
		var kfreq := 46.0 + exp(-bpos * 34.0) * (125.0 if style == "techno" else 98.0)
		kick_phase += (TAU * kfreq) / float(SAMPLE_RATE)
		var kick := sin(kick_phase) * kick_env * (0.62 if style == "techno" else 0.54)

		# 2. Sidechain ducking curve (pumps bass & chords cleanly around every kick!)
		var duck := clampf(bpos * 3.2, 0.14, 1.0)

		# 3. Crisp offbeat open hi-hat & clap on 2 and 4
		var hat_env := exp(-half * (18.0 if style == "deephouse" else 24.0))
		var hat := randf_range(-1.0, 1.0) * hat_env * (0.14 if style == "techno" else 0.1)
		var clap := 0.0
		if (bar_beat >= 1.0 and bar_beat < 1.25) or (bar_beat >= 3.0 and bar_beat < 3.25):
			clap = randf_range(-1.0, 1.0) * exp(-bpos * 22.0) * 0.2

		# 4. Warm deep sub-bassline / rolling bass
		var bfreq := root_f * nmult
		bass_phase += (TAU * bfreq) / float(SAMPLE_RATE)
		var bass := (sin(bass_phase) * 0.72 + (0.28 if sin(bass_phase * 2.0) > 0.0 else -0.28)) * 0.26 * duck

		# 5. Style-specific synth layer (Deep House minor chord stabs / Dub echo / 303 Acid / Melodic arp)
		var synth := 0.0
		if style == "deephouse" or style == "dub":
			var stab_t := fmod(beat, 2.0)
			var stab_env := exp(-stab_t * (5.5 if style == "dub" else 4.0))
			var cf := root_f * 4.0 * nmult
			pad1_p += (TAU * cf) / float(SAMPLE_RATE)
			pad2_p += (TAU * cf * 1.189) / float(SAMPLE_RATE) # minor 3rd
			pad3_p += (TAU * cf * 1.498) / float(SAMPLE_RATE) # 5th
			synth = (sin(pad1_p) + sin(pad2_p) + sin(pad3_p)) * 0.075 * stab_env * duck
		elif style == "acid":
			var s16 := fmod(beat * 4.0, 1.0)
			var aenv := exp(-s16 * 8.5)
			var af := root_f * 2.0 * nmult
			acid_p += (TAU * af) / float(SAMPLE_RATE)
			synth = clampf(sin(acid_p) * (1.8 + aenv * 2.6), -1.0, 1.0) * 0.14 * aenv * duck
		elif style == "melodic":
			var s8 := fmod(beat * 2.0, 1.0)
			var menv := exp(-s8 * 5.2)
			var mf := root_f * 4.0 * nmult
			pad1_p += (TAU * mf) / float(SAMPLE_RATE)
			pad2_p += (TAU * mf * 1.498) / float(SAMPLE_RATE)
			synth = (sin(pad1_p) * 0.7 + sin(pad2_p) * 0.3) * 0.16 * menv * duck
		else:
			# Driving dark techno rumble + rhythmic metallic stab
			var s4 := fmod(beat * 2.0, 1.0)
			var tenv := exp(-s4 * 12.0)
			pad1_p += (TAU * root_f * 3.0 * nmult) / float(SAMPLE_RATE)
			synth = sin(pad1_p) * 0.1 * tenv * duck

		var mix := clampf(kick + bass + synth + hat + clap, -1.0, 1.0)
		data.encode_s16(i * 2, int(mix * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav

func _make_silenced_shot() -> AudioStreamWAV:
	# Authentic muffled silenced pistol "pff-t!" (tight air puff + damped slide thump)
	var dur: float = 0.085
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	var lp: float = 0.0
	for i in count:
		var t: float = float(i) / float(count)
		# Sharp damped mechanical thump (420 -> 130 Hz)
		var freq: float = lerpf(420.0, 130.0, pow(t, 0.55))
		phase += (TAU * freq) / float(SAMPLE_RATE)
		var thump: float = sin(phase) * exp(-t * 28.0) * 0.42
		# Soft lowpass-filtered air puff ("pff-t")
		var raw_n: float = randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw_n, 0.34)
		var puff: float = lp * exp(-t * 19.0) * sin(clampf(t / 0.08, 0.0, 1.0) * PI * 0.5) * 0.58
		var sample: float = clampf((thump + puff) * 0.48, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
func _make_metallic_ricochet() -> AudioStreamWAV:
	# Realistic metallic steel deflect / ricochet ("tzinnnng!"): sharp transient crack + inharmonic steel ring!
	var dur: float = 0.28
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var ph1: float = 0.0
	var ph2: float = 0.0
	var ph3: float = 0.0
	var ph_mod: float = 0.0
	for i in count:
		var t: float = float(i) / float(count)
		# Fast pitch droop characteristic of spinning deflected steel
		var droop: float = lerpf(1.0, 0.56, pow(t, 0.48))
		ph_mod += (TAU * 420.0 * droop) / float(SAMPLE_RATE)
		var fm: float = sin(ph_mod) * (1.0 - t) * 180.0
		ph1 += (TAU * (2480.0 * droop + fm)) / float(SAMPLE_RATE)
		ph2 += (TAU * (3790.0 * droop)) / float(SAMPLE_RATE)
		ph3 += (TAU * (5410.0 * droop)) / float(SAMPLE_RATE)
		var ring: float = (sin(ph1) * 0.46 + sin(ph2) * 0.30 + sin(ph3) * 0.24) * exp(-t * 9.5)
		var snap: float = randf_range(-1.0, 1.0) * exp(-t * 58.0) * 0.62
		var env: float = minf(1.0, t / 0.008)
		var sample: float = clampf((ring + snap) * env * 0.36, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _make_callout_danger() -> AudioStreamWAV:
	# Urgent tactical double-chirp radio alarm when enemies spot a grenade/sticky!
	var dur: float = 0.24
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i in count:
		var t: float = float(i) / float(count)
		var burst: float = 1.0 if (t < 0.36 or (t > 0.50 and t < 0.90)) else 0.0
		var freq: float = lerpf(1680.0, 1180.0, t) if t < 0.50 else lerpf(1420.0, 860.0, (t - 0.50) * 2.0)
		phase += (TAU * freq) / float(SAMPLE_RATE)
		var env: float = burst * (1.0 - t * 0.25)
		var sample: float = clampf((sin(phase) * 0.72 + randf_range(-1.0, 1.0) * 0.14) * env * 0.20, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _make_dog_whistle() -> AudioStreamWAV:
	# Subtle, airy, non-intrusive dog whistle (soft glide + gentle breath whisper)
	var dur: float = 0.28
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i in count:
		var t: float = float(i) / float(count)
		# Gentle upward-then-downward whistle curve (1950 -> 2420 -> 2150 Hz)
		var freq: float = lerpf(1950.0, 2420.0, t / 0.45) if t < 0.45 else lerpf(2420.0, 2150.0, (t - 0.45) / 0.55)
		freq += sin(t * TAU * 7.0) * 28.0 # subtle natural lip vibrato
		phase += (TAU * freq) / float(SAMPLE_RATE)
		# Soft rounded attack & release envelope (no harsh click)
		var env: float = sin(clampf(t / 0.18, 0.0, 1.0) * PI * 0.5) * pow(1.0 - maxf(0.0, (t - 0.55) / 0.45), 1.6)
		var tone: float = sin(phase) * 0.88 + randf_range(-1.0, 1.0) * 0.12
		var sample: float = clampf(tone * env * 0.13, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
