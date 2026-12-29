extends Node
class_name AudioSFX

## Procedural zero-asset sound synthesizer for Schwarz (Godot 4.8).
## Generates crisp AudioStreamWAV clips at startup so every action has punchy audio
## and automatically pitches down during Bullet Time!

const SAMPLE_RATE := 22050
var clips: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var next_idx: int = 0
var _last_rocket_ms: int = 0
var _last_fire_sizzle_ms: int = 0
var lowpass_fx: AudioEffectLowPassFilter = null
var reverb_fx: AudioEffectReverb = null
var music_player: AudioStreamPlayer = null
var current_track_idx: int = 0
var music_muted: bool = false
var track_cache: Dictionary = {}

const TRACKS := [
	{"name": "Munich Midnight", "file": "res://assets/audio/music/01-munich-midnight.ogg"},
	{"name": "Afterhours Drive", "file": "res://assets/audio/music/03-afterhours-drive.ogg"},
	{"name": "Concrete Mist", "file": "res://assets/audio/music/05-concrete-mist.ogg"},
	{"name": "Solar Dub", "file": "res://assets/audio/music/07-solar-dub.ogg"},
	{"name": "Static Bloom", "file": "res://assets/audio/music/10-static-bloom.ogg"},
]
const METAL_TRACKS := [
	{"name": "Iron Liturgy", "file": "res://assets/audio/music/metal/36-iron-liturgy.ogg"},
	{"name": "Forge Hammer Pulse", "file": "res://assets/audio/music/metal/37-forge-hammer-pulse.ogg"},
	{"name": "Chrome Cathedral", "file": "res://assets/audio/music/metal/38-chrome-cathedral.ogg"},
	{"name": "Neon Foundry", "file": "res://assets/audio/music/metal/39-neon-foundry.ogg"},
	{"name": "Black Anvil Bass", "file": "res://assets/audio/music/metal/40-black-anvil-bass.ogg"},
]

const VIKING_TRACKS := [
	{"name": "Frostfang Raid", "file": "res://assets/audio/music/viking/51-frostfang-raid.ogg"},
	{"name": "Valhalla Drop", "file": "res://assets/audio/music/viking/52-valhalla-drop.ogg"},
	{"name": "Longship Overdrive", "file": "res://assets/audio/music/viking/53-longship-overdrive.ogg"},
	{"name": "Runehammer Rave", "file": "res://assets/audio/music/viking/54-runehammer-rave.ogg"},
	{"name": "Thunder Oak Anthem", "file": "res://assets/audio/music/viking/55-thunder-oak-anthem.ogg"},
	{"name": "Valkyrie Foundry", "file": "res://assets/audio/music/viking/56-valkyrie-foundry.ogg"},
	{"name": "Highland Crucible", "file": "res://assets/audio/music/viking/57-highland-crucible.ogg"},
	{"name": "Wolf Siren Break", "file": "res://assets/audio/music/viking/58-wolf-siren-break.ogg"},
	{"name": "Bagpipe Armada", "file": "res://assets/audio/music/viking/59-bagpipe-armada.ogg"},
	{"name": "Forge of the Mothers", "file": "res://assets/audio/music/viking/60-forge-of-the-mothers.ogg"},
	{"name": "Thistle in the Ash", "file": "res://assets/audio/music/viking/61-thistle-in-the-ash.ogg"},
	{"name": "Throat of the Jarl", "file": "res://assets/audio/music/viking/62-throat-of-the-jarl.ogg"},
	{"name": "Pipe and Piston", "file": "res://assets/audio/music/viking/63-pipe-and-piston.ogg"},
	{"name": "Winter Siege Lament", "file": "res://assets/audio/music/viking/64-winter-siege-lament.ogg"},
	{"name": "Ragnarok Overdrive", "file": "res://assets/audio/music/viking/65-ragnarok-overdrive.ogg"},
]
var music_genre: String = "metal"

func _ready() -> void:
	# Put Schwarz Marble Hall Reverb + Bullet-Time LowPass Filter on SFX bus ONLY,
	# so background Music stays crisp, full-range & unaffected during slow-mo and headshots!
	# Clear previously added effects first so F5 / scene reloads never stack duplicate reverb!
	var master_idx := AudioServer.get_bus_index("Master")
	while AudioServer.get_bus_effect_count(master_idx) > 0:
		AudioServer.remove_bus_effect(master_idx, 0)

	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx < 0:
		sfx_idx = master_idx
	else:
		while AudioServer.get_bus_effect_count(sfx_idx) > 0:
			AudioServer.remove_bus_effect(sfx_idx, 0)

	lowpass_fx = AudioEffectLowPassFilter.new()
	lowpass_fx.cutoff_hz = 20000.0
	lowpass_fx.resonance = 0.45
	AudioServer.add_bus_effect(sfx_idx, lowpass_fx)

	reverb_fx = AudioEffectReverb.new()
	reverb_fx.room_size = 0.72
	reverb_fx.damping = 0.42
	reverb_fx.wet = 0.22
	reverb_fx.dry = 0.9
	AudioServer.add_bus_effect(sfx_idx, reverb_fx)

	# Master Hard Limiter so rapid-fire heavy_mg / stacked explosions NEVER clip or distort!
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -2.0
	limiter.pre_gain_db = -3.0
	AudioServer.add_bus_effect(master_idx, limiter)

	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players.append(p)

	clips["shoot"] = _make_synth(0.11, 520.0, 95.0, 0.25, "noise_mix")
	clips["headshot"] = _make_headshot_crunch()
	clips["hit"] = _make_enemy_hit()
	var j_w := _load_mp3_stream("res://assets/audio/jump_tactical.wav")
	clips["jump"] = j_w if j_w != null else _make_synth(0.12, 220.0, 410.0, 0.16, "sine")
	var dj_w := _load_mp3_stream("res://assets/audio/double_jump_tactical.wav")
	clips["double_jump"] = dj_w if dj_w != null else _make_synth(0.16, 360.0, 690.0, 0.2, "triangle")
	var wk_w := _load_mp3_stream("res://assets/audio/wall_kick_tactical.wav")
	clips["wall_kick"] = wk_w if wk_w != null else _make_synth(0.11, 300.0, 510.0, 0.18, "square")
	clips["claw"] = _make_synth(0.16, 210.0, 60.0, 0.24, "noise_mix")
	clips["slam"] = _make_synth(0.36, 110.0, 32.0, 0.34, "noise_mix")
	clips["rocket"] = _make_synth(0.32, 160.0, 55.0, 0.28, "noise_mix")
	var ex_w := _load_mp3_stream("res://assets/audio/explosion_cine_2.wav")
	clips["explosion"] = ex_w if ex_w != null else _make_synth(0.55, 115.0, 28.0, 0.38, "noise_mix")
	clips["consume"] = _make_synth(0.28, 160.0, 420.0, 0.24, "sine")
	clips["reload"] = _make_synth(0.14, 340.0, 490.0, 0.16, "square")
	clips["heal"] = _make_synth(0.24, 480.0, 740.0, 0.2, "sine")
	clips["footstep"] = _make_boot_footstep(false)
	clips["footstep_grass"] = _make_boot_footstep(true)
	clips["ricochet"] = _make_metallic_ricochet()
	clips["glass_break"] = _make_glass_break()
	clips["glass_step"] = _make_glass_step()
	clips["molotov_hit"] = _make_molotov_hit()
	var fd_w := _load_mp3_stream("res://assets/audio/fire_damage.wav")
	clips["fire_sizzle"] = fd_w if fd_w != null else _make_fire_sizzle()
	var fch_w := _load_mp3_stream("res://assets/audio/fire_crossbow_hit.wav")
	if fch_w != null:
		clips["fire_crossbow_hit"] = fch_w
	clips["radio"] = _make_synth(0.09, 1320.0, 1760.0, 0.12, "square")
	clips["sticky_attach"] = _make_synth(0.095, 190.0, 72.0, 0.22, "sine") # Deep muffled sticky thud!
	clips["callout_danger"] = _make_callout_danger()
	clips["callout_flank"] = _make_synth(0.14, 1480.0, 1020.0, 0.16, "triangle")
	clips["whistle"] = _make_dog_whistle()
	clips["silenced"] = _make_silenced_shot()
	clips["knife_impact"] = _make_knife_impact()
	clips["knife_hit"] = _make_knife_hit()
	clips["mjolnir_hit"] = _make_mjolnir_hit()
	clips["mjolnir_thunder"] = _make_mjolnir_thunder()
	clips["dismember"] = _make_dismember()

	# Real MIT-licensed recorded WAV weapon sounds (JohnnyRouddro/Godot_Third_Person_Shooter)
	var pf := load("res://assets/audio/Pistol_fire.wav")
	if pf != null:
		clips["shoot"] = pf
	var rf := load("res://assets/audio/Rifle_fire.wav")
	if rf != null:
		clips["rocket"] = rf
		clips["assault_rifle"] = rf # Same base sound as Heavy MG, modified below!
	var pr := load("res://assets/audio/Pistol_reload.wav")
	if pr != null:
		clips["reload"] = pr
	var sn := _load_mp3_stream("res://assets/audio/sniper_shot.mp3")
	if sn != null:
		clips["sniper"] = sn
	else:
		clips["sniper"] = clips["shoot"]
	var rfl := _load_mp3_stream("res://assets/audio/rifle_shot.mp3")
	if rfl != null:
		clips["rifle"] = rfl
	else:
		clips["rifle"] = clips["shoot"]
	var hs_w := _load_mp3_stream("res://assets/audio/headshot_normal.wav")
	if hs_w == null:
		hs_w = _load_mp3_stream("res://assets/audio/helmet_headshot.wav")
	if hs_w != null:
		clips["headshot"] = hs_w
	var shs_w := _load_mp3_stream("res://assets/audio/sniper_headshot.wav")
	if shs_w != null:
		clips["sniper_headshot"] = shs_w
	var fh_w := _load_mp3_stream("res://assets/audio/flesh_hit.wav")
	if fh_w != null:
		clips["hit"] = fh_w
	var bi_w := _load_mp3_stream("res://assets/audio/bullet_impact.mp3")
	if bi_w == null:
		bi_w = _load_mp3_stream("res://assets/audio/bullet_impact.wav")
	if bi_w != null:
		clips["bullet_impact"] = bi_w
	var ric_w := _load_mp3_stream("res://assets/audio/ricochet_synth_zip.wav")
	if ric_w != null:
		clips["ricochet"] = ric_w

	# Reactive 5-track MP3 soundtrack deck (filtered by Master LowPass in Bullet Time!)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	music_player.volume_db = -10.5
	music_player.finished.connect(func():
		if not music_muted:
			next_track()
	)
	add_child(music_player)
	play_track(0) # Start with Metal Track 1 (Iron Liturgy)!

func _load_mp3_stream(res_path: String) -> AudioStream:
	if res_path.to_lower().ends_with(".wav"):
		if ResourceLoader.exists(res_path):
			var lw = load(res_path)
			if lw is AudioStreamWAV:
				(lw as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
				return lw as AudioStreamWAV
		var abs_w := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_w):
			var wf := AudioStreamWAV.load_from_file(abs_w)
			if wf != null:
				wf.loop_mode = AudioStreamWAV.LOOP_DISABLED
				return wf
		return null
	if res_path.to_lower().ends_with(".ogg"):
		if ResourceLoader.exists(res_path):
			var lo = load(res_path)
			if lo is AudioStreamOggVorbis:
				(lo as AudioStreamOggVorbis).loop = false
				return lo as AudioStreamOggVorbis
		var abs_o := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_o):
			var ogg := AudioStreamOggVorbis.load_from_file(abs_o)
			if ogg != null:
				ogg.loop = false
				return ogg
		return null
	if ResourceLoader.exists(res_path):
		var loaded = load(res_path)
		if loaded is AudioStreamMP3:
			(loaded as AudioStreamMP3).loop = false
			return loaded as AudioStreamMP3
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var mp3 := AudioStreamMP3.load_from_file(abs_path)
		if mp3 != null:
			mp3.loop = false
			return mp3
	return null

func _active_tracks() -> Array:
	if music_genre == "viking":
		return VIKING_TRACKS
	return METAL_TRACKS if music_genre == "metal" else TRACKS

func set_music_genre(genre: String) -> String:
	var gl := genre.to_lower()
	var g := "viking" if (gl == "viking" or gl == "viking_rave") else ("metal" if gl == "metal" else "techno")
	if music_genre == g:
		return ""
	music_genre = g
	return play_track(3 if music_genre == "techno" else 0)

func play_track(idx: int) -> String:
	var pool: Array = _active_tracks()
	current_track_idx = posmod(idx, pool.size())
	var tinfo: Dictionary = pool[current_track_idx]
	var cache_key := "%s:%d" % [music_genre, current_track_idx]
	if not track_cache.has(cache_key):
		var mp3 := _load_mp3_stream(str(tinfo["file"]))
		if mp3 != null:
			track_cache[cache_key] = mp3
	if music_player != null and track_cache.has(cache_key):
		music_player.stream = track_cache[cache_key]
		if not music_muted:
			music_player.play()
	return "[%s %d/%d] %s" % [music_genre.to_upper(), current_track_idx + 1, pool.size(), str(tinfo["name"])]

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

var _bt_blend_cache: float = 0.0
var _map_reverb_room: float = 0.72
var _map_reverb_damp: float = 0.42
var _map_reverb_wet: float = 0.22

func set_map_reverb(lvl: String) -> void:
	# Roadmap 3.3: distinct room acoustics per map!
	match lvl:
		"cave", "cellar", "subway":
			_map_reverb_room = 0.90; _map_reverb_damp = 0.28; _map_reverb_wet = 0.34
		"warehouse", "castle", "lobby", "spiral":
			_map_reverb_room = 0.76; _map_reverb_damp = 0.38; _map_reverb_wet = 0.24
		"disco":
			_map_reverb_room = 0.62; _map_reverb_damp = 0.48; _map_reverb_wet = 0.20
		"forest", "alpine", "city", "dust2", "ai_arena":
			_map_reverb_room = 0.32; _map_reverb_damp = 0.75; _map_reverb_wet = 0.09
		"monster_test":
			_map_reverb_room = 0.48; _map_reverb_damp = 0.58; _map_reverb_wet = 0.14
		_:
			_map_reverb_room = 0.72; _map_reverb_damp = 0.42; _map_reverb_wet = 0.22
	if reverb_fx != null:
		reverb_fx.room_size = _map_reverb_room
		reverb_fx.damping = _map_reverb_damp
		reverb_fx.wet = lerpf(_map_reverb_wet, minf(0.60, _map_reverb_wet + 0.26), _bt_blend_cache)

func set_bullet_time_filter(bt_blend: float) -> void:
	# bt_blend: 0.0 = normal, 1.0 = full Schwarz Bullet Time!
	_bt_blend_cache = bt_blend
	if lowpass_fx != null:
		lowpass_fx.cutoff_hz = lerpf(20000.0, 950.0, bt_blend)
	if reverb_fx != null:
		reverb_fx.wet = lerpf(_map_reverb_wet, minf(0.60, _map_reverb_wet + 0.26), bt_blend)
	if music_player != null:
		music_player.pitch_scale = 1.0 # Keep music at normal speed even during Bullet Time!
		music_player.volume_db = -12.5

func play(clip_name: String, vol_db: float = -4.0, pitch_scale_override: float = -1.0) -> void:
	if clip_name in ["radio", "callout_flank", "callout_danger"]:
		return # Muted cheap high-pitched square/triangle synth callout beeps!
	if not clips.has(clip_name) or players.is_empty():
		return
	var target_stream: AudioStream = clips[clip_name]
	var eff_vol: float = vol_db
	if clip_name == "fire_sizzle":
		var now_f: int = Time.get_ticks_msec()
		if now_f - _last_fire_sizzle_ms < 180:
			return # Rate-limit fire sizzle so continuous burns sound crisp without clipping!
		_last_fire_sizzle_ms = now_f
		eff_vol -= 8.0
	if clip_name == "ricochet":
		eff_vol -= 18.0 # 50% quieter subtle background zip (-12 dB -> -18 dB)!
	if clip_name in ["jump", "double_jump", "wall_kick"]:
		eff_vol -= 20.0 # 10% linear volume!
	if clip_name == "sniper":
		eff_vol += 5.5 # Heavy booming sniper report!
	if clip_name == "sniper_headshot":
		eff_vol += 3.0 # Crisp punchy sniper headshot crack!
	if clip_name == "explosion":
		eff_vol -= 6.0 # 50% volume for cinematic grenade boom!
	if clip_name == "bullet_impact":
		eff_vol -= 2.0 # Balanced crisp concrete crack without overpowering gunshots!
	# Prevent heavy_mg / rapid rifle overlap clipping & hard-stop clicks during full-auto!
	if clip_name == "rocket" or clip_name == "rifle" or clip_name == "assault_rifle":
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_rocket_ms < 85:
			return # Rate-limit heavy_mg / rifle roar to ~11.7 Hz so voices never stack & distort!
		_last_rocket_ms = now_ms
		for pl in players:
			if pl.playing and pl.stream == target_stream:
				pl.stop()
		eff_vol = minf(eff_vol, -13.5 if clip_name == "assault_rifle" else -11.5) # Assault Rifle = 20% quieter (-1.94 dB) than Heavy MG!
	var p: AudioStreamPlayer = players[next_idx]
	next_idx = (next_idx + 1) % players.size()
	p.stream = target_stream
	p.volume_db = eff_vol
	if pitch_scale_override > 0.0:
		p.pitch_scale = pitch_scale_override
	elif clip_name == "sniper_headshot":
		p.pitch_scale = 1.0 # Exception: always play sniper headshot at normal speed even in Bullet Time!
	elif clip_name == "assault_rifle":
		# Slight pitch tweak (snappier +12% with subtle organic jitter) vs Heavy MG!
		p.pitch_scale = clampf(0.58 + Engine.time_scale * 0.45, 0.52, 1.08) * randf_range(1.09, 1.15)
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



func _make_boot_footstep(is_grass: bool) -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.145 if not is_grass else 0.165
	var samples := int(rate * dur)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var phase := 0.0
	var lp := 0.0
	var lp_alpha := 0.18 if is_grass else 0.34
	var rng := RandomNumberGenerator.new()
	rng.seed = 4049 if is_grass else 2029
	for i in range(samples):
		var t := float(i) / float(rate)
		var u := t / dur
		# 1. Deep heel thud (boot hitting marble/concrete or earth)
		var f_thud := lerpf(108.0 if is_grass else 132.0, 44.0, pow(u, 0.55))
		phase += TAU * f_thud / float(rate)
		var thud_env := exp(-t * (26.0 if is_grass else 34.0))
		var thud := sin(phase) * thud_env * (0.48 if is_grass else 0.62)
		# 2. Filtered sole grit / grass crunch
		var wn := rng.randf_range(-1.0, 1.0)
		lp += (wn - lp) * lp_alpha
		var grit_env := sin(minf(1.0, u * 3.8) * PI * 0.5) * exp(-t * (18.0 if is_grass else 28.0))
		var grit := lp * grit_env * (0.68 if is_grass else 0.42)
		var v := clampf((thud + grit) * 0.58, -1.0, 1.0)
		var s := int(v * 32767.0)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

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



func _make_enemy_hit() -> AudioStreamWAV:
	# Crisp tactical body/kevlar hit confirm (replaces harsh square-wave beep): tight low thump + subtle dry pop
	var dur: float = 0.085
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var ph: float = 0.0
	var lp: float = 0.0
	for i in count:
		var t: float = float(i) / float(count)
		# Tight damped chest/kevlar thump (240 -> 68 Hz)
		var freq: float = lerpf(240.0, 68.0, pow(t, 0.35))
		ph += (TAU * freq) / float(SAMPLE_RATE)
		var thump: float = sin(ph) * exp(-t * 32.0) * 0.56
		# Very brief filtered cloth/armor impact tick
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.38)
		var tick: float = lp * exp(-t * 58.0) * 0.38
		var sample: float = clampf((thump + tick) * 0.62, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav



func _make_headshot_crunch() -> AudioStreamWAV:
	# Crisp tactical FPS headshot: dry bone/helmet crack + punchy sub thump + tight steel "dink" confirm!
	var dur: float = 0.16
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var ph_sub: float = 0.0
	var ph_dink1: float = 0.0
	var ph_dink2: float = 0.0
	var prev_n: float = 0.0
	for i in count:
		var t: float = float(i) / float(count)
		# 1. Punchy low impact thump (320 -> 78 Hz in ~25ms)
		var f_sub: float = lerpf(320.0, 78.0, pow(t, 0.28))
		ph_sub += (TAU * f_sub) / float(SAMPLE_RATE)
		var thump: float = sin(ph_sub) * exp(-t * 28.0) * 0.58
		# 2. Highpass-like dry crack / crunch transient (first ~20ms)
		var raw_n: float = randf_range(-1.0, 1.0)
		var hp_n: float = raw_n - prev_n * 0.72
		prev_n = raw_n
		var crack: float = hp_n * exp(-t * 52.0) * 0.54
		# 3. Crisp short harmonic "dink" confirmation ring (1760 Hz + 2640 Hz)
		ph_dink1 += (TAU * 1760.0) / float(SAMPLE_RATE)
		ph_dink2 += (TAU * 2640.0) / float(SAMPLE_RATE)
		var dink_env: float = exp(-t * 22.0) * clampf(t / 0.012, 0.0, 1.0)
		var dink: float = (sin(ph_dink1) * 0.24 + sin(ph_dink2) * 0.14) * dink_env
		var sample: float = clampf((thump + crack + dink) * 0.72, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav



func _make_knife_impact() -> AudioStreamWAV:
	# Crisp tactical throwing-knife wall stick: tight deep "THUNK" + short damped steel blade ring + dry surface grit!
	var dur: float = 0.22
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var ph_body: float = 0.0
	var ph_ring1: float = 0.0
	var ph_ring2: float = 0.0
	var lp: float = 0.0
	for i in count:
		var t: float = float(i) / float(count)
		# Deep solid stick thud (210 -> 68 Hz)
		var f_body: float = lerpf(210.0, 68.0, pow(t, 0.35))
		ph_body += (TAU * f_body) / float(SAMPLE_RATE)
		var thud: float = sin(ph_body) * exp(-t * 24.0) * 0.56
		# Subtle damped steel blade shimmer (1180 Hz & 2460 Hz)
		ph_ring1 += (TAU * 1180.0) / float(SAMPLE_RATE)
		ph_ring2 += (TAU * 2460.0) / float(SAMPLE_RATE)
		var ring: float = (sin(ph_ring1) * 0.22 + sin(ph_ring2) * 0.11) * exp(-t * 15.0)
		# Short dry concrete/wood crack transient
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.42)
		var crack: float = lp * exp(-t * 42.0) * 0.46
		var sample: float = clampf((thud + ring + crack) * 0.68, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav



func _make_knife_hit() -> AudioStreamWAV:
	# Tight visceral blade-slice impact on enemy: punchy low thump + crisp short metallic snip
	var dur: float = 0.13
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var ph: float = 0.0
	var ph_hi: float = 0.0
	var lp: float = 0.0
	for i in count:
		var t: float = float(i) / float(count)
		var f: float = lerpf(260.0, 82.0, pow(t, 0.45))
		ph += (TAU * f) / float(SAMPLE_RATE)
		var thump: float = sin(ph) * exp(-t * 26.0) * 0.58
		ph_hi += (TAU * 1650.0) / float(SAMPLE_RATE)
		var snip: float = sin(ph_hi) * exp(-t * 36.0) * 0.18
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.55)
		var slice_n: float = lp * exp(-t * 30.0) * 0.42
		var sample: float = clampf((thump + snip + slice_n) * 0.66, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _make_metallic_ricochet() -> AudioStreamWAV:
	# Darker, realistic heavy bullet ricochet off concrete/steel: low thud transient + deep spinning steel zing!
	var dur: float = 0.24
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var ph1: float = 0.0
	var ph2: float = 0.0
	var ph3: float = 0.0
	var ph_thud: float = 0.0
	var lp: float = 0.0
	for i in count:
		var t: float = float(i) / float(count)
		# Deep pitch droop like a spinning lead slug glancing off stone/metal
		var droop: float = lerpf(1.0, 0.42, pow(t, 0.45))
		ph1 += (TAU * (980.0 * droop)) / float(SAMPLE_RATE)
		ph2 += (TAU * (1490.0 * droop)) / float(SAMPLE_RATE)
		ph3 += (TAU * (2180.0 * droop)) / float(SAMPLE_RATE)
		ph_thud += (TAU * lerpf(240.0, 75.0, pow(t, 0.35))) / float(SAMPLE_RATE)
		var ring: float = (sin(ph1) * 0.52 + sin(ph2) * 0.28 + sin(ph3) * 0.14) * exp(-t * 11.5)
		var thud: float = sin(ph_thud) * exp(-t * 26.0) * 0.45
		var raw_n: float = randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw_n, 0.28) # Lowpass-filtered gritty concrete chip noise
		var grit: float = lp * exp(-t * 42.0) * 0.48
		var env: float = minf(1.0, t / 0.006)
		var sample: float = clampf((ring + thud + grit) * env * 0.34, -1.0, 1.0)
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

func _make_glass_break() -> AudioStreamWAV:
	# Crisp realistic glass bottle shatter: sharp brittle crack + 9 cascading high-freq shard tinkles
	var dur: float = 0.52
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var hp_prev := 0.0
	var shard_freqs := [2680.0, 3490.0, 4120.0, 4870.0, 5630.0, 6280.0, 7140.0, 3910.0, 5210.0]
	var shard_starts := [0.00, 0.012, 0.025, 0.041, 0.068, 0.095, 0.135, 0.195, 0.270]
	var shard_decays := [28.0, 24.0, 32.0, 26.0, 30.0, 35.0, 38.0, 22.0, 26.0]
	var shard_amps := [0.22, 0.19, 0.17, 0.15, 0.13, 0.11, 0.09, 0.08, 0.06]
	var shard_phases := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for i in count:
		var t_sec: float = float(i) / float(SAMPLE_RATE)
		var noise := randf_range(-1.0, 1.0)
		var hp_n := noise - hp_prev
		hp_prev = noise * 0.72
		var crack := hp_n * exp(-t_sec * 52.0) * 0.62
		var burst2 := hp_n * exp(-maxf(0.0, t_sec - 0.022) * 34.0) * (0.28 if t_sec >= 0.022 else 0.0)
		var tink := 0.0
		for s in range(shard_freqs.size()):
			var st: float = t_sec - shard_starts[s]
			if st >= 0.0:
				shard_phases[s] += (TAU * shard_freqs[s]) / float(SAMPLE_RATE)
				tink += sin(shard_phases[s]) * exp(-st * shard_decays[s]) * shard_amps[s]
		var sample := clampf((crack + burst2 + tink) * 0.85, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _make_glass_step() -> AudioStreamWAV:
	# Subtle crisp crunch when stepping on broken glass shards (quiet, brittle, not repetitive)
	var dur: float = 0.14
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var hp_prev := 0.0
	var p1 := 0.0
	var p2 := 0.0
	for i in count:
		var t_sec: float = float(i) / float(SAMPLE_RATE)
		var noise := randf_range(-1.0, 1.0)
		var hp_n := noise - hp_prev
		hp_prev = noise * 0.78
		var env := exp(-t_sec * 38.0) * (0.35 + 0.65 * absf(sin(t_sec * 165.0)))
		p1 += (TAU * 4680.0) / float(SAMPLE_RATE)
		p2 += (TAU * 6150.0) / float(SAMPLE_RATE)
		var tinkle := (sin(p1) * 0.08 + sin(p2) * 0.05) * exp(-t_sec * 48.0)
		var sample := clampf((hp_n * env * 0.24 + tinkle), -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _make_molotov_hit() -> AudioStreamWAV:
	# Realistic Molotov shatter: crisp glass bottle clink/crack + fiery ignition whoosh & crackle tail
	var dur: float = 0.62
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var lp_fire := 0.0
	var hp_prev := 0.0
	var shard_phases := [0.0, 0.0, 0.0, 0.0]
	var shard_freqs := [3420.0, 4890.0, 6120.0, 2740.0]
	var shard_starts := [0.00, 0.015, 0.032, 0.055]
	for i in count:
		var t_sec: float = float(i) / float(SAMPLE_RATE)
		var t_norm: float = float(i) / float(count)
		var noise := randf_range(-1.0, 1.0)
		var crack_env := exp(-t_sec * 42.0)
		var hp_noise := noise - hp_prev
		hp_prev = noise * 0.65
		var glass := hp_noise * crack_env * 0.45
		for s in range(4):
			var st: float = t_sec - shard_starts[s]
			if st >= 0.0:
				shard_phases[s] += (TAU * shard_freqs[s]) / float(SAMPLE_RATE)
				glass += sin(shard_phases[s]) * exp(-st * 26.0) * 0.14
		var whoosh_env := clampf(t_sec / 0.065, 0.0, 1.0) * pow(maxf(0.0, 1.0 - t_norm), 1.55)
		var cutoff := lerpf(0.06, 0.20, clampf(t_sec / 0.12, 0.0, 1.0)) * lerpf(1.0, 0.45, t_norm)
		lp_fire = lerpf(lp_fire, noise, cutoff)
		var fire := lp_fire * whoosh_env * 0.92
		if t_sec > 0.08 and randf() < 0.0045:
			fire += randf_range(-0.35, 0.35) * (1.0 - t_norm)
		var sample := clampf((glass * 0.72 + fire * 0.85) * 0.78, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _make_fire_sizzle() -> AudioStreamWAV:
	# Soft, organic flame body-hit sizzle: warm filtered hiss + subtle crackling pops (no slapping bullet thud!)
	var dur: float = 0.24
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var lp := 0.0
	var hp_prev := 0.0
	for i in count:
		var t: float = float(i) / float(count)
		var noise := randf_range(-1.0, 1.0)
		# Soft rounded swell-in + smooth fade-out
		var env := sin(clampf(t / 0.18, 0.0, 1.0) * PI * 0.5) * pow(maxf(0.0, 1.0 - t), 1.35)
		# Bandpass sizzle (warm body hiss, not harsh white static)
		lp = lerpf(lp, noise, 0.26)
		var bp := lp - hp_prev
		hp_prev = lp * 0.72
		var crackle := randf_range(-0.30, 0.30) if randf() < 0.006 else 0.0
		var sample := clampf((bp * 0.95 + crackle * 0.45) * env * 0.42, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _make_mjolnir_hit() -> AudioStreamWAV:
	# Heavy metallic hammer impact: anvil steel ring + deep sub-bass punch + brief electric spark
	var dur: float = 0.34
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var ph_sub := 0.0
	for i in count:
		var t_sec: float = float(i) / float(SAMPLE_RATE)
		var t: float = float(i) / float(count)
		var sub_f := lerpf(155.0, 40.0, clampf(t * 2.4, 0.0, 1.0))
		ph_sub += TAU * sub_f / float(SAMPLE_RATE)
		var thud := sin(ph_sub) * exp(-t_sec * 16.0) * 0.72
		var clang := (
			sin(TAU * 540.0 * t_sec) * 0.38 +
			sin(TAU * 890.0 * t_sec) * 0.28 +
			sin(TAU * 1410.0 * t_sec) * 0.18
		) * exp(-t_sec * 9.5)
		var spark := randf_range(-0.32, 0.32) * exp(-t_sec * 24.0)
		var sample := clampf((thud + clang + spark) * 0.212, -1.0, 1.0) # 25% of original (-12 dB)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _make_mjolnir_thunder() -> AudioStreamWAV:
	# Deep rolling thunderclap + high-voltage electric arc crackles for Mjolnir 8m apex orb
	var dur: float = 0.65
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var ph_boom := 0.0
	var lp := 0.0
	for i in count:
		var t_sec: float = float(i) / float(SAMPLE_RATE)
		var t: float = float(i) / float(count)
		var bf := lerpf(120.0, 30.0, clampf(t * 1.8, 0.0, 1.0))
		ph_boom += TAU * bf / float(SAMPLE_RATE)
		var boom := sin(ph_boom) * exp(-t_sec * 5.2) * 0.68
		var n := randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.14)
		var rumble := lp * exp(-t_sec * 3.8) * 0.72
		var crack := (randf_range(-0.65, 0.65) if (t_sec < 0.12 or (t_sec > 0.19 and t_sec < 0.34)) and randf() < 0.04 else 0.0) * (1.0 - t * 0.6)
		var sample := clampf((boom + rumble + crack) * 0.22, -1.0, 1.0) # 25% of original (-12 dB)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _make_dismember() -> AudioStreamWAV:
	# Visceral limb-sever SFX: crisp bone snap + wet tearing rip + short low thud
	var dur: float = 0.28
	var count := int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var ph_thud := 0.0
	var lp_wet := 0.0
	for i in count:
		var t_sec: float = float(i) / float(SAMPLE_RATE)
		var t: float = float(i) / float(count)
		# 1. Dry bone snap crack (first 40ms)
		var snap := (randf_range(-1.0, 1.0) * 0.72 + sin(TAU * 420.0 * t_sec) * 0.35) * exp(-t_sec * 68.0)
		# 2. Wet meaty tear (bandpass-filtered squelch sweep)
		var n := randf_range(-1.0, 1.0)
		var cut := lerpf(0.28, 0.08, t)
		lp_wet = lerpf(lp_wet, n, cut)
		var wet := lp_wet * sin(clampf(t_sec / 0.04, 0.0, 1.0) * PI * 0.5) * exp(-t_sec * 10.5) * 1.15
		# 3. Short meaty low thud
		var tf := lerpf(135.0, 48.0, clampf(t * 2.5, 0.0, 1.0))
		ph_thud += TAU * tf / float(SAMPLE_RATE)
		var thud := sin(ph_thud) * exp(-t_sec * 20.0) * 0.55
		var sample := clampf((snap + wet + thud) * 0.85, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
