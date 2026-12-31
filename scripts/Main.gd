extends Node3D

## Schwarz — Godot 4.8 Vulkan Forward+ Main Controller
## Builds the Schwarz Lobby (SSR, SDFGI, Glow, Volumetric Fog, PBR Marble Textures),
## manages waves, explosions, marble wall debris, bullet holes, ripples, orbs & pause menu.

const HALL_W := 78.0
const HALL_L := 135.0
const HALL_H := 26.0

var is_running: bool = false
var is_paused: bool = false
var is_game_over: bool = false
const ALL_LEVELS := ["lobby", "warehouse", "castle", "cave", "forest", "alpine", "city", "cellar", "subway", "disco", "dust2", "spiral", "ai_arena"]
const ALL_GUNS_LEVELS := ["lobby", "warehouse", "castle", "cave", "forest", "alpine", "city", "cellar", "subway", "disco", "dust2"]
var arena_blue: Array = []
var arena_red: Array = []
var arena_blue_alive: int = 0
var arena_red_alive: int = 0
var arena_match_over: bool = false
var arena_waiting_start: bool = false
var arena_blue_profile: Resource = null
var arena_red_profile: Resource = null
var arena_blue_config: Resource = null
var arena_red_config: Resource = null
var arena_ui: CanvasLayer = null
const OPEN_MAPS := ["castle", "forest", "alpine", "city", "dust2", "spiral"]
const WEATHER_MODES := ["sun", "rain", "fog", "night", "sunrise"]
var current_level: String = "lobby" # "lobby", "warehouse", "castle", "cave", "forest", "city", "cellar", "subway", "spiral"
var game_mode: String = "schwarz_experience" # "schwarz_experience" (default), "schwarz_progress", "all_guns", or "spiral_levels"
const SCHWARZ_PROGRESS_SAVE := "user://schwarz_progress.cfg"

func _load_schwarz_progress() -> Array[String]:
	var default_u: Array[String] = ["melee_fists", "dualswords", "riot_shield", "knife", "silenced_pistol"]
	var cfg := ConfigFile.new()
	if cfg.load(SCHWARZ_PROGRESS_SAVE) != OK:
		return default_u
	var saved = cfg.get_value("progress", "unlocked", default_u)
	var out: Array[String] = []
	if saved is Array:
		for item in saved:
			var s := str(item).strip_edges()
			if s != "" and not (s in out):
				out.append(s)
	for base_w in default_u:
		if not (base_w in out):
			out.append(base_w)
	return out

func _save_schwarz_progress(unlocked: Array[String]) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.save(SCHWARZ_PROGRESS_SAVE)

## Ordered strength ladder for Schwarz Experience (emp, landsharks, dog, balloon_crossbow removed!)
const SCHWARZ_EXPERIENCE_LADDER := [
	"silenced_pistol",  # 1
	"boomerang",        # 2
	"pistols",          # 3 (dual pistols)
	"shuriken",         # 4
	"uzi",              # 5
	"shotgun",          # 6
	"saw",              # 7
	"mg",               # 8
	"molotov",          # 9
	"bow",              # 10 (endless)
	"revolver",         # 11
	"sniper",           # 12
	"flamethrower",     # 13
	"firecrossbow",     # 14 (flame crossbow)
	"rocket",           # 15
	"railgun",          # 16
	"heavy_mg",         # 17
]

## Clean ammo tier drop grid derived directly from the ladder (used for elite drops)
const ENEMY_AMMO_TIERS := {
	1: ["silenced_pistol", "boomerang", "pistols"],
	2: ["shuriken", "uzi", "shotgun"],
	3: ["saw", "mg", "molotov"],
	4: ["revolver", "sniper", "flamethrower", "firecrossbow"],
	5: ["rocket", "railgun", "heavy_mg"],
}

## Real body-shot damage per shot for HP-driven Wave Ammo Budget in Schwarz Experience
const EXP_WEAPON_BODY_DMG := {
	"uzi": 14.0,
	"mg": 20.0,
	"pistols": 22.0,
	"silenced_pistol": 34.0,
	"heavy_mg": 38.0,
	"revolver": 72.0,
	"shotgun": 72.0,
	"sniper": 79.0,
}
var unlimited_bt_mode: bool = true
var spiral_phase: int = 0 # 0 = Hochhaus-Dach Intro (40 Level-1 Gegner), 1 = Spirale Level 1-10
var selected_weather: String = "auto" # "auto", "sun", "rain", "fog", "night", "sunrise"
var active_weather: String = "sun"
var weather_rain_particles: GPUParticles3D = null
var hook_anchors: Array[Vector3] = []
var disco_tiles: Array = []
var disco_lights: Array[OmniLight3D] = []
var disco_ball: Node3D = null
var disco_beat_t: float = 0.0
const DISCO_PALETTE := [
	Color(1.0, 0.12, 0.62),
	Color(0.10, 0.88, 1.0),
	Color(1.0, 0.80, 0.10),
	Color(0.62, 0.16, 1.0),
	Color(0.18, 1.0, 0.42),
	Color(1.0, 0.34, 0.12),
]
const MAP_SCALE_X: float = 0.5 # Compact width (50%)
const MAP_SCALE_Z: float = 1.0 # Restored crisp corridor length (50% shorter than 2.0)
var level_root: Node3D = null
var sun_light: DirectionalLight3D = null
var wave: int = 1
var start_wave: int = 1
var score: int = 0
var best_score: int = 0
var headshots: int = 0
var total_kills: int = 0
var wave_kills: int = 0
var wave_headshots: int = 0
var wave_best_combo: int = 0
var wave_start_ms: int = 0
var combo: int = 0
var combo_timer: float = 0.0
var wave_cooldown: float = 0.0
var bt_blend: float = 0.0 # Smooth 0.0..1.0 Bullet Time transition
var kill_cam_timer: float = 0.0
var final_kill_cam: Camera3D = null
var final_kill_target: Node3D = null
var final_kill_pos: Vector3 = Vector3.ZERO
var final_kill_elapsed: float = 0.0
var _replay_buf: Array[Dictionary] = [] # Lightweight 20Hz ring buffer (last 5.0s = 100 samples)
var _replay_sample_t: float = 0.0
var _final_replay_frames: Array[Dictionary] = [] # [{"ep": Vector3, "pp": Vector3}, ...]
var _final_kill_enemy_id: int = 0
var random_map_mode: bool = false
var flow_phase: int = 0 # 0=combat, 1=FINAL KILL Cam, 2=fade-out, 3=black load, 4=fade-in -> Choose Weapon
var choose_weapon_active: bool = false
var flow_timer: float = 0.0
var hit_stop_timer: float = 0.0
var bullet_cam_active: bool = false
var bullet_cam_phase: int = 0 # 0 = flying to head, 1 = impact hold
var bullet_cam_t: float = 0.0
var bullet_cam_hold: float = 0.0
var bullet_cam_start: Vector3 = Vector3.ZERO
var bullet_cam_target: Vector3 = Vector3.ZERO
var bullet_cam_dir: Vector3 = Vector3.ZERO
var bullet_cam_enemy: Enemy = null
var bullet_cam_node: Camera3D = null
var bullet_cam_slug: Node3D = null
var bullet_cam_is_arrow: bool = false
var bullet_cam_is_knife: bool = false
var gravity_scale: float = 1.0
var base_time_scale: float = 0.6
var reload_speed_mult: float = 2.0
var destruction_mult: float = 1.0
var mouse_sensitivity: float = 0.5
var world_env: Environment = null
var destruction_points: float = 0.0
var lights_broken: int = 0
var emergency_mode: bool = false
var lobby_lights: Array[OmniLight3D] = []
var pillars: Array[DestructiblePillar] = []
var destructible_lights: Array[DestructibleLight] = []
var rigid_debris: Array[RigidBody3D] = []
var ragdolls: Array[Node3D] = []
var fire_pools: Array[Dictionary] = []
var crater_tex: ImageTexture = null
var marble_floor_phys: PhysicsMaterial = null
var debris_phys: PhysicsMaterial = null
var shell_casings: Array[RigidBody3D] = []
var bowling_hits: Dictionary = {}
var land_sharks: Array[Dictionary] = []
var attack_dogs: Array[Dictionary] = []
var dog_scene: PackedScene = null
var blahaj_mesh: Mesh = null
var blahaj_tex: Texture2D = null

var player: Player = null
var hud: HUD = null
var sfx: AudioSFX = null
var squad: Node = null
var enemies: Array[Enemy] = []
var biomass_orbs: Array[Node3D] = []
var medkits: Array[Node3D] = []
var bullet_decals: Array[Node3D] = []
var weapon_drops: Array[Node3D] = []
var active_fx: Array[Dictionary] = []
var _vefects_blood_once_scn: PackedScene = null
var _vefects_fire_scn: PackedScene = null
var _decal_paint_tex: Texture2D = null
var _vefects_splat_radial_tex: Texture2D = null
var _last_vefects_blood_ms: int = 0
var flicker_light: OmniLight3D = null
var flicker_time: float = 0.0

var marble_floor_tex: Texture2D = null
var marble_col_tex: Texture2D = null
var floor_mat_pbr: StandardMaterial3D = null
var wall_mat_pbr: StandardMaterial3D = null
var col_mat_pbr: StandardMaterial3D = null
var plinth_mat_pbr: StandardMaterial3D = null
var concrete_mat_pbr: StandardMaterial3D = null
var soft_puff_tex: Texture2D = null
var blob_shadow_tex: Texture2D = null
var blood_drop_tex: Texture2D = null
var blood_splat_variants: Array[Texture2D] = []
var flame_noise_tex: NoiseTexture2D = null
var flame_shader_mat: ShaderMaterial = null
var bullet_impact_scene: PackedScene = null
var rubble_phys_shared: PhysicsMaterial = null
var dust_quad_shared: QuadMesh = null
var dust_grad_shared: GradientTexture1D = null

func _ready() -> void:
	_build_textures()
	_setup_environment()
	_load_settings()
	level_root = Node3D.new()
	level_root.scale = Vector3(MAP_SCALE_X, 1.0, MAP_SCALE_Z)
	add_child(level_root)
	_build_schwarz_lobby()
	var lb_init: GDScript = load("res://scripts/LevelBuilder.gd")
	lb_init.call("add_map_details", self, current_level)
	_scale_hook_anchors()
	_load_highscore()

	sfx = AudioSFX.new()
	add_child(sfx)

	var sq_script: GDScript = load("res://scripts/SquadCoordinator.gd")
	squad = sq_script.new()
	add_child(squad)

	player = Player.new()
	add_child(player)
	player.global_position = _get_player_spawn_pos(current_level)
	player.setup(self)
	player.load_joy_bindings()

	hud = HUD.new()
	add_child(hud)
	hud.setup(self)
	hud.show_start(true)
	_build_background_cache()
	Engine.time_scale = 0.8

func _build_background_cache() -> void:
	# Prewarm key PBR & particle shaders inside a hidden node during the start menu to prevent first-shot stuttering
	var cache := Node3D.new()
	cache.name = "BackgroundCache"
	cache.position = Vector3(0, -18.0, 0)
	add_child(cache)
	# Preload & warm up Attack Dog model (labrador-retriever.glb) to eliminate first-shot stutter!
	if dog_scene == null:
		dog_scene = load("res://assets/models/labrador-retriever.glb") as PackedScene
	if dog_scene != null:
		var dog_warm: Node3D = dog_scene.instantiate() as Node3D
		if dog_warm != null:
			dog_warm.scale = Vector3.ONE * 0.01
			cache.add_child(dog_warm)
	# Preload & warm up BinbunVFX_Vol2 explosion shaders so the first rocket/grenade has ZERO lag!
	if _binbun_ground_fx == null and ResourceLoader.exists("res://assets/BinbunVFX_Vol2/ExplosionFX/effects/ground/vfx_ground_explosion_01.tscn"):
		_binbun_ground_fx = load("res://assets/BinbunVFX_Vol2/ExplosionFX/effects/ground/vfx_ground_explosion_01.tscn")
	if _binbun_air_fx == null and ResourceLoader.exists("res://assets/BinbunVFX_Vol2/ExplosionFX/effects/air/vfx_air_explosion_01.tscn"):
		_binbun_air_fx = load("res://assets/BinbunVFX_Vol2/ExplosionFX/effects/air/vfx_air_explosion_01.tscn")
	for warm_scn in [_binbun_ground_fx, _binbun_air_fx]:
		if warm_scn != null:
			var wf := (warm_scn as PackedScene).instantiate() as Node3D
			if wf != null:
				wf.scale = Vector3.ONE * 0.001
				cache.add_child(wf)
				if wf.has_method("play"):
					wf.call("play")
				get_tree().create_timer(0.8).timeout.connect(func() -> void:
					if is_instance_valid(wf):
						wf.queue_free()
				)
	# Preload & warm up Blahaj shark mesh & texture!
	if blahaj_mesh == null:
		blahaj_mesh = load("res://assets/models/blahaj/blahaj.res") as Mesh
	if blahaj_tex == null:
		blahaj_tex = load("res://assets/models/blahaj/Blahaj_Texture.png") as Texture2D
		if blahaj_tex == null:
			var bimg := Image.load_from_file(ProjectSettings.globalize_path("res://assets/models/blahaj/Blahaj_Texture.png"))
			if bimg != null and not bimg.is_empty():
				blahaj_tex = ImageTexture.create_from_image(bimg)
	if blahaj_mesh != null:
		var sh_warm := MeshInstance3D.new()
		sh_warm.mesh = blahaj_mesh
		sh_warm.scale = Vector3.ONE * 0.01
		cache.add_child(sh_warm)
	var mats: Array[Material] = [floor_mat_pbr, col_mat_pbr, wall_mat_pbr, plinth_mat_pbr, concrete_mat_pbr]
	for i in range(mats.size()):
		if mats[i] == null:
			continue
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.05, 0.05)
		mi.mesh = bm
		mi.position = Vector3(float(i) * 0.1, 0.0, 0.0)
		mi.material_override = mats[i]
		cache.add_child(mi)
	if soft_puff_tex != null:
		var pmi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.05, 0.05)
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pm.albedo_texture = soft_puff_tex
		qm.material = pm
		pmi.mesh = qm
		cache.add_child(pmi)

func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.02, 0.015)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.18, 0.25, 0.21)
	env.ambient_light_energy = 0.32

	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_intensity = 0.52
	env.glow_bloom = 0.10
	env.glow_hdr_threshold = 1.05
	env.ssr_enabled = true
	env.ssr_max_steps = 16
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 1.6
	env.ssr_depth_tolerance = 0.35
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.15
	env.ssao_power = 1.2
	env.ssao_detail = 0.25
	env.ssao_horizon = 0.08
	env.ssil_enabled = false # Disable noisy SSIL grain on floors & walls
	env.sdfgi_enabled = false # Avoid speckled SDFGI noise; rely on crisp SpotLights + SSR
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	env.volumetric_fog_density = 0.0 # Subtle crisp noir haze (no milky washout!)
	env.volumetric_fog_albedo = Color(0.72, 0.86, 0.94)
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.08
	env.adjustment_brightness = 1.03
	we.environment = env
	world_env = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.88, 1.0, 0.94)
	sun.light_energy = 0.0 # Closed Matrix lobby has no flat sunlight fill
	sun.shadow_enabled = false
	sun.visible = false
	sun.shadow_blur = 1.6
	sun.directional_shadow_blend_splits = true
	sun.rotation_degrees = Vector3(-55, 25, 0)
	sun_light = sun
	add_child(sun)

	# Ambient drifting lobby dust motes (GPUParticles3D)
	var dust := GPUParticles3D.new()
	dust.position = Vector3(0, 9.0, 0)
	dust.amount = 180
	dust.lifetime = 8.0
	dust.preprocess = 4.0
	var dproc := ParticleProcessMaterial.new()
	dproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dproc.emission_box_extents = Vector3(36.0, 11.5, 63.0)
	dproc.gravity = Vector3(0, -0.15, 0)
	dproc.initial_velocity_min = 0.1
	dproc.initial_velocity_max = 0.35
	dproc.scale_min = 0.06
	dproc.scale_max = 0.14
	dust.process_material = dproc
	var dq := QuadMesh.new()
	dq.size = Vector2(0.45, 0.45)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dmat.albedo_texture = soft_puff_tex
	dmat.albedo_color = Color(0.75, 0.92, 0.84, 0.24)
	dq.material = dmat
	dust.draw_pass_1 = dq
	add_child(dust)

func _build_textures() -> void:
	# Shared Jolt PhysicsMaterial presets (smooth marble floor vs heavy rubble bounce!)
	marble_floor_phys = PhysicsMaterial.new()
	marble_floor_phys.friction = 0.28
	marble_floor_phys.bounce = 0.14
	debris_phys = PhysicsMaterial.new()
	debris_phys.friction = 0.52
	debris_phys.bounce = 0.28

	# Shared heavy rubble physics (low bounce=0.20, high friction=0.75) & dust gradient (cached once!)
	rubble_phys_shared = PhysicsMaterial.new()
	rubble_phys_shared.bounce = 0.20
	rubble_phys_shared.friction = 0.75
	var dgrad := Gradient.new()
	dgrad.colors = PackedColorArray([Color(0.56, 0.58, 0.56, 0.44), Color(0.38, 0.40, 0.38, 0.0)])
	dust_grad_shared = GradientTexture1D.new()
	dust_grad_shared.gradient = dgrad

	# Real 2K CC0 PBR Marble & Tile Textures (world-space triplanar + real roughness map!)
	floor_mat_pbr = StandardMaterial3D.new()
	floor_mat_pbr.albedo_texture = load("res://assets/textures/Tiles074/Tiles074_2K-JPG_Color.jpg")
	floor_mat_pbr.albedo_color = Color(0.32, 0.40, 0.37)
	floor_mat_pbr.normal_enabled = true
	floor_mat_pbr.normal_texture = load("res://assets/textures/Tiles074/Tiles074_2K-JPG_NormalGL.jpg")
	floor_mat_pbr.normal_scale = 0.45
	floor_mat_pbr.roughness_texture = load("res://assets/textures/Tiles074/Tiles074_2K-JPG_Roughness.jpg")
	floor_mat_pbr.roughness = 0.58 # Scale 2K roughness map so marble tiles reflect lights & columns
	floor_mat_pbr.metallic = 0.0 # Marble/tile is dielectric, never metal!
	floor_mat_pbr.clearcoat_enabled = true
	floor_mat_pbr.clearcoat = 0.58
	floor_mat_pbr.clearcoat_roughness = 0.08
	floor_mat_pbr.uv1_triplanar = true
	floor_mat_pbr.uv1_world_triplanar = true
	floor_mat_pbr.uv1_scale = Vector3(0.22, 0.22, 0.22)

	col_mat_pbr = StandardMaterial3D.new()
	col_mat_pbr.albedo_texture = load("res://assets/textures/Marble006/Marble006_2K-JPG_Color.jpg")
	col_mat_pbr.albedo_color = Color(0.32, 0.42, 0.39) # Deep veined emerald-charcoal marble
	col_mat_pbr.normal_enabled = true
	col_mat_pbr.normal_texture = load("res://assets/textures/Marble006/Marble006_2K-JPG_NormalGL.jpg")
	col_mat_pbr.normal_scale = 1.0
	col_mat_pbr.roughness_texture = load("res://assets/textures/Marble006/Marble006_2K-JPG_Roughness.jpg")
	col_mat_pbr.roughness = 1.0 # Driven by real 2K Roughness map
	col_mat_pbr.metallic = 0.0
	col_mat_pbr.clearcoat_enabled = true
	col_mat_pbr.clearcoat = 0.32
	col_mat_pbr.clearcoat_roughness = 0.18
	col_mat_pbr.uv1_triplanar = true
	col_mat_pbr.uv1_world_triplanar = true
	col_mat_pbr.uv1_scale = Vector3(0.38, 0.38, 0.38)

	wall_mat_pbr = StandardMaterial3D.new()
	wall_mat_pbr.albedo_texture = load("res://assets/textures/Marble012/Marble012_2K-JPG_Color.jpg")
	wall_mat_pbr.albedo_color = Color(0.34, 0.42, 0.39)
	wall_mat_pbr.normal_enabled = true
	wall_mat_pbr.normal_texture = load("res://assets/textures/Marble012/Marble012_2K-JPG_NormalGL.jpg")
	wall_mat_pbr.normal_scale = 0.85
	wall_mat_pbr.roughness_texture = load("res://assets/textures/Marble012/Marble012_2K-JPG_Roughness.jpg")
	wall_mat_pbr.roughness = 1.0
	wall_mat_pbr.metallic = 0.0
	wall_mat_pbr.uv1_triplanar = true
	wall_mat_pbr.uv1_world_triplanar = true
	wall_mat_pbr.uv1_scale = Vector3(0.24, 0.24, 0.24)

	plinth_mat_pbr = StandardMaterial3D.new()
	plinth_mat_pbr.albedo_texture = load("res://assets/textures/Marble012/Marble012_2K-JPG_Color.jpg")
	plinth_mat_pbr.albedo_color = Color(0.2, 0.24, 0.22)
	plinth_mat_pbr.normal_enabled = true
	plinth_mat_pbr.normal_texture = load("res://assets/textures/Marble012/Marble012_2K-JPG_NormalGL.jpg")
	plinth_mat_pbr.roughness = 0.85
	plinth_mat_pbr.metallic = 0.08
	plinth_mat_pbr.uv1_triplanar = true
	plinth_mat_pbr.uv1_world_triplanar = true
	plinth_mat_pbr.uv1_scale = Vector3(0.35, 0.35, 0.35)

	concrete_mat_pbr = StandardMaterial3D.new()
	concrete_mat_pbr.albedo_texture = load("res://assets/textures/Concrete034/Concrete034_2K-JPG_Color.jpg")
	concrete_mat_pbr.albedo_color = Color(0.86, 0.88, 0.87)
	concrete_mat_pbr.normal_enabled = true
	concrete_mat_pbr.normal_texture = load("res://assets/textures/Concrete034/Concrete034_2K-JPG_NormalGL.jpg")
	concrete_mat_pbr.normal_scale = 0.95
	concrete_mat_pbr.roughness_texture = load("res://assets/textures/Concrete034/Concrete034_2K-JPG_Roughness.jpg")
	concrete_mat_pbr.roughness = 1.0
	concrete_mat_pbr.metallic = 0.0
	concrete_mat_pbr.uv1_triplanar = true
	concrete_mat_pbr.uv1_world_triplanar = true
	concrete_mat_pbr.uv1_scale = Vector3(0.26, 0.26, 0.26)

	# Soft radial alpha gradient texture (GradientTexture2D FILL_RADIAL) for dust, smoke & fireballs
	var pgrad := Gradient.new()
	pgrad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	pgrad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.58),
		Color(1.0, 1.0, 1.0, 0.15),
		Color(1.0, 1.0, 1.0, 0.0)
	])
	var ptex := GradientTexture2D.new()
	ptex.gradient = pgrad
	ptex.fill = GradientTexture2D.FILL_RADIAL
	ptex.fill_from = Vector2(0.5, 0.5)
	ptex.fill_to = Vector2(0.5, 0.0)
	ptex.width = 64
	ptex.height = 64
	soft_puff_tex = ptex

	# Procedural elongated blood teardrop texture (sharp tail, heavy liquid tip)
	var dimg := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	for py in range(64):
		var v: float = float(py) / 63.0 # 0 = tail (top), 1 = heavy head (bottom)
		var half_w: float = pow(v, 0.65) * 0.44 if v < 0.78 else sqrt(maxf(0.0, 1.0 - pow((v - 0.78) / 0.22, 2.0))) * 0.40
		for px in range(32):
			var u: float = absf((float(px) / 31.0) - 0.5)
			if half_w > 0.001 and u < half_w:
				var edge: float = 1.0 - smoothstep(half_w * 0.55, half_w, u)
				var alpha: float = clampf(edge * smoothstep(0.0, 0.22, v), 0.0, 1.0)
				# Deep crimson core so droplets can never render white under flashlight!
				var core: float = 0.72 + 0.28 * (1.0 - u / half_w)
				dimg.set_pixel(px, py, Color(core * 0.68, core * 0.03, core * 0.04, alpha))
			else:
				dimg.set_pixel(px, py, Color(1.0, 1.0, 1.0, 0.0))
	blood_drop_tex = ImageTexture.create_from_image(dimg)

	# 3 organic asymmetric blood splatter decal textures (pool + radial streaks + satellite drops)
	blood_splat_variants.clear()
	var srng := RandomNumberGenerator.new()
	for vi in range(3):
		srng.seed = 4100 + vi * 733
		var simg := Image.create(96, 96, false, Image.FORMAT_RGBA8)
		var blobs: Array[Vector3] = [] # x, y, radius in UV space
		# Central irregular pool
		blobs.append(Vector3(0.5, 0.5, srng.randf_range(0.16, 0.22)))
		for bi in range(6):
			var ang: float = srng.randf_range(0.0, TAU)
			var dist: float = srng.randf_range(0.08, 0.19)
			blobs.append(Vector3(0.5 + cos(ang) * dist, 0.5 + sin(ang) * dist, srng.randf_range(0.06, 0.13)))
		# Radial splatter streaks
		for si in range(7):
			var sang: float = srng.randf_range(0.0, TAU)
			var sdist_end: float = srng.randf_range(0.26, 0.41)
			for step_i in range(4):
				var t: float = float(step_i + 1) / 4.0
				var sd: float = lerpf(0.16, sdist_end, t)
				blobs.append(Vector3(0.5 + cos(sang) * sd, 0.5 + sin(sang) * sd, lerpf(0.036, 0.014, t)))
		# Tiny outer satellite droplets
		for di in range(12):
			var dang: float = srng.randf_range(0.0, TAU)
			var ddist: float = srng.randf_range(0.24, 0.46)
			blobs.append(Vector3(0.5 + cos(dang) * ddist, 0.5 + sin(dang) * ddist, srng.randf_range(0.012, 0.028)))
		for py in range(96):
			var uy: float = float(py) / 95.0
			for px in range(96):
				var ux: float = float(px) / 95.0
				var field: float = 0.0
				for b in blobs:
					var dx: float = ux - b.x
					var dy: float = uy - b.y
					var r2: float = b.z * b.z
					var d2: float = dx * dx + dy * dy
					if d2 < r2 * 2.4:
						field += r2 / maxf(d2, 0.00015)
				if field > 1.0:
					var a: float = clampf((field - 1.0) * 2.2, 0.0, 1.0)
					# Coagulated dark rim, slightly richer crimson inner pool
					var shade: float = clampf(0.52 + minf(field - 1.0, 2.2) * 0.22, 0.52, 1.0)
					simg.set_pixel(px, py, Color(shade, shade * 0.65, shade * 0.65, a))
				else:
					simg.set_pixel(px, py, Color(1.0, 1.0, 1.0, 0.0))
		blood_splat_variants.append(ImageTexture.create_from_image(simg))

	# Procedural seamless Simplex noise + Spatial Fire Shader (HDR Bloom, upright billboard tongues)
	var fnl := FastNoiseLite.new()
	fnl.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fnl.frequency = 0.045
	fnl.fractal_octaves = 3
	flame_noise_tex = NoiseTexture2D.new()
	flame_noise_tex.width = 128
	flame_noise_tex.height = 128
	flame_noise_tex.seamless = true
	flame_noise_tex.noise = fnl

	var fshader := Shader.new()
	fshader.code = """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform sampler2D noise_tex : repeat_enable;
uniform float speed = 1.65;
uniform float intensity = 1.05;
uniform float alpha_mult = 1.0;

varying float v_seed;

void vertex() {
	v_seed = fract(sin(dot(MODEL_MATRIX[3].xyz, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	// Y-upright billboard so the bonfire always faces the camera and stands straight on the floor
	vec3 cam_right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 cam_fwd = normalize(cross(cam_right, vec3(0.0, 1.0, 0.0)));
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(cam_right * sx, 0.0),
		vec4(0.0, sy, 0.0, 0.0),
		vec4(cam_fwd * sz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	// h = 0.0 at floor base (UV.y=1), h = 1.0 at top tips (UV.y=0)
	float h = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;

	// Soft vignette mask on all 4 edges -> ZERO quad border artifacts ever
	float base_fade = smoothstep(0.0, 0.14, h);
	float top_fade = smoothstep(1.0, 0.80, h);
	float side_fade = smoothstep(1.0, 0.58, abs(x));
	float mask = base_fade * top_fade * side_fade;

	// Domain-warped scrolling noise for organic curling flame tongues
	float t = TIME * speed + v_seed * 5.0;
	vec2 warp_uv = vec2(UV.x * 1.4 + v_seed, UV.y * 1.1 + t * 0.72);
	float warp = texture(noise_tex, warp_uv).r - 0.5;

	vec2 uv_a = vec2(UV.x * 1.85 + warp * 0.24, UV.y * 1.25 + t);
	vec2 uv_b = vec2(UV.x * 3.1 - warp * 0.18 + 0.4, UV.y * 1.95 + t * 1.42);
	float n = texture(noise_tex, uv_a).r * 0.62 + texture(noise_tex, uv_b).r * 0.38;

	// Wide rounded organic bonfire envelope with connected undulating tongues (not rigid triangles!)
	float dome = sqrt(max(0.0, 1.0 - x * x * 1.05));
	float tongues = 0.72 + 0.28 * sin(x * 5.2 + t * 2.3 + warp * 3.5);
	float height_env = dome * tongues;

	float density = (height_env - h * 1.08) + (n - 0.42) * 0.68;
	float flame = smoothstep(0.04, 0.58, density) * mask;

	// Saturated rich fire palette (crimson -> deep orange -> warm amber core, no pale whiteout)
	vec3 col_edge = vec3(0.82, 0.07, 0.0);
	vec3 col_mid = vec3(1.0, 0.34, 0.02);
	vec3 col_core = vec3(1.0, 0.72, 0.12);
	vec3 col = mix(col_edge, col_mid, smoothstep(0.12, 0.48, flame));
	col = mix(col, col_core, smoothstep(0.60, 0.96, flame) * (1.0 - h * 0.72));

	ALBEDO = col * flame * intensity;
	ALPHA = clamp(flame * alpha_mult * 0.92, 0.0, 1.0);
}
"""
	flame_shader_mat = ShaderMaterial.new()
	flame_shader_mat.shader = fshader
	flame_shader_mat.set_shader_parameter("noise_tex", flame_noise_tex)
	flame_shader_mat.set_shader_parameter("speed", 1.65)
	flame_shader_mat.set_shader_parameter("intensity", 1.05)
	flame_shader_mat.set_shader_parameter("alpha_mult", 1.0)

	# Soft radial contact blob shadow texture (inspired by godotengine/tps-demo effects_shared/blob_shadow.tres)
	var bgrad := Gradient.new()
	bgrad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	bgrad.colors = PackedColorArray([
		Color(0.0, 0.0, 0.0, 0.62),
		Color(0.0, 0.0, 0.0, 0.28),
		Color(0.0, 0.0, 0.0, 0.0)
	])
	var btex := GradientTexture2D.new()
	btex.gradient = bgrad
	btex.fill = GradientTexture2D.FILL_RADIAL
	btex.fill_from = Vector2(0.5, 0.5)
	btex.fill_to = Vector2(0.5, 0.0)
	btex.width = 64
	btex.height = 64
	blob_shadow_tex = btex

	# Projected 3D bullet crater texture for Decal nodes
	var cimg := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for cy in 64:
		for cx in 64:
			var dx := (float(cx) - 31.5) / 31.5
			var dy := (float(cy) - 31.5) / 31.5
			var d := sqrt(dx * dx + dy * dy)
			var chip := clampf(1.0 - d * 1.15, 0.0, 1.0)
			var hole := 1.0 if d < 0.28 else 0.0
			var col_v := 0.06 if hole > 0.5 else 0.34
			cimg.set_pixel(cx, cy, Color(col_v, col_v, col_v, chip * 0.92))
	crater_tex = ImageTexture.create_from_image(cimg)

func _add_destructible_box(pos: Vector3, sz: Vector3, mat: Material, prop_hp: float = 95.0) -> void:
	var dp := DestructiblePillar.new()
	level_root.add_child(dp)
	dp.setup_prop(pos, sz, mat, self, prop_hp)
	pillars.append(dp)

func _add_static_box(pos: Vector3, sz: Vector3, mat: Material, collide: bool = true) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	level_root.add_child(mi)

	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1 # World
		sb.collision_mask = 0
		sb.position = pos
		if marble_floor_phys != null and sz.y <= 2.1 and pos.y <= 0.0:
			sb.physics_material_override = marble_floor_phys
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		sb.add_child(cs)
		level_root.add_child(sb)

func _get_player_spawn_pos(lvl: String) -> Vector3:
	if lvl == "monster_test":
		return Vector3(0.0, 0.2, 16.0)
	if lvl == "melee_test":
		return Vector3(0.0, 0.2, 5.5)
	if lvl == "alpine":
		var av := level_root.get_node_or_null("AlpineValleyMap") if level_root != null else null
		var ay := float(av.call("_height_at", -2.0, 22.0)) + 0.18 if (av != null and av.has_method("_height_at")) else 1.5
		return Vector3(-2.0, ay, 22.0)
	if lvl == "spiral":
		return Vector3(15.5, 0.9, -2.2)
	if lvl == "disco":
		return Vector3(-10.5, 0.2, 21.0)
	if lvl == "warehouse_rave":
		return Vector3(0.0, 0.2, 24.0)
	if lvl == "dust2":
		return Vector3(-18.0, 0.2, 34.0)
	if lvl == "ai_arena":
		return Vector3(0.0, 9.2, 27.5) # Spectator balcony overlooking the 20v20 battlefield!
	if lvl == "city":
		# Right by the left balcony stairs (z=64->50) and the first left pillar (x=-13.5, z=36)
		return Vector3(-18.5, 0.2, 58.0)
	if lvl == "warehouse":
		return Vector3(-18.0 * MAP_SCALE_X, 0.2, 36.5 * MAP_SCALE_Z)
	if lvl == "castle":
		return Vector3(0.0, 0.2, 32.0) # Clear open courtyard center facing fountain & palace!
	# Default (lobby & themed 3-floor maps): tucked directly behind the last left pillar!
	return Vector3(-14.2 * MAP_SCALE_X, 0.2, 54.0 * MAP_SCALE_Z)

func _load_level_geometry(lvl: String) -> void:
	current_level = lvl
	if level_root != null:
		for c in level_root.get_children():
			c.queue_free()
	lobby_lights.clear()
	pillars.clear()
	destructible_lights.clear()
	hook_anchors.clear()
	disco_tiles.clear()
	disco_lights.clear()
	disco_ball = null
	flicker_light = null
	if level_root != null:
		level_root.scale = Vector3.ONE if lvl in ["spiral", "disco", "warehouse_rave", "dust2", "ai_arena", "monster_test", "melee_test", "alpine"] else Vector3(MAP_SCALE_X, 1.0, MAP_SCALE_Z)
	if sfx != null and sfx.has_method("set_map_reverb"):
		sfx.set_map_reverb(lvl)
	if lvl == "warehouse":
		_build_warehouse_level()
	elif lvl == "monster_test":
		_build_monster_test_level()
	elif lvl == "melee_test":
		_build_melee_test_level()
	elif lvl == "castle":
		_build_castle_level()
	elif lvl in ["cave", "forest", "alpine", "city", "cellar", "subway", "spiral", "disco", "warehouse_rave", "dust2", "ai_arena"]:
		var lb_script: GDScript = load("res://scripts/LevelBuilder.gd")
		lb_script.call("build_map", self, lvl)
	else:
		_build_schwarz_lobby()
	var lb_det: GDScript = load("res://scripts/LevelBuilder.gd")
	lb_det.call("add_map_details", self, lvl)
	if not (lvl in ["spiral", "disco", "warehouse_rave", "dust2", "ai_arena", "monster_test", "melee_test", "alpine"]):
		_scale_hook_anchors()
	if lvl != "spiral" and lvl != "ai_arena" and lvl != "monster_test" and lvl != "melee_test" and lvl != "alpine" and lvl != "warehouse_rave":
		_add_north_enemy_balcony(lvl)
	if lvl != "ai_arena" and lvl != "alpine" and lvl != "melee_test":
		_add_corner_spiral_ramps(lvl)
		_spawn_physics_props(lvl)
		for b in arena_blue:
			if is_instance_valid(b):
				b.queue_free()
		for r in arena_red:
			if is_instance_valid(r):
				r.queue_free()
		arena_blue.clear()
		arena_red.clear()
		if arena_ui != null:
			arena_ui.visible = false
	apply_weather(selected_weather)

func _get_north_balcony_info(lvl: String) -> Dictionary:
	# Exact world-space dimensions for the enemy-end balcony (5m high, 4m deep)
	if lvl == "disco":
		return {"w": 38.0, "z": -55.0, "y": 5.0, "d": 4.0}
	if lvl == "dust2":
		return {"w": 72.0, "z": -40.5, "y": 5.0, "d": 4.0}
	if lvl == "warehouse":
		return {"w": 24.0, "z": -46.0, "y": 5.0, "d": 4.0}
	if lvl == "castle":
		return {"w": 28.0, "z": -38.5, "y": 5.0, "d": 4.0} # Completely clear in front of Palas facade (z=-43.85)!
	return {"w": 34.0, "z": -60.0, "y": 5.0, "d": 4.0}

func _build_spiral_ramp_arc(holder: Node3D, center: Vector3, radius: float, width: float, start_deg: float, end_deg: float, top_y: float, mat: Material, steps: int = 16) -> void:
	# Seamless curved/spiral ramp built from overlapping sloped slabs (zero steps!)
	var total_rad: float = deg_to_rad(end_deg - start_deg)
	var step_rad: float = total_rad / float(steps)
	var arc_step: float = absf(step_rad) * radius
	var rise_step: float = top_y / float(steps)
	var seg_len: float = sqrt(arc_step * arc_step + rise_step * rise_step) * 1.18
	var slab_thick: float = 0.36
	for i in range(steps):
		var t0: float = float(i) / float(steps)
		var t1: float = float(i + 1) / float(steps)
		var a0: float = deg_to_rad(start_deg) + total_rad * t0
		var a1: float = deg_to_rad(start_deg) + total_rad * t1
		var p0 := Vector3(center.x + cos(a0) * radius, top_y * t0, center.z + sin(a0) * radius)
		var p1 := Vector3(center.x + cos(a1) * radius, top_y * t1, center.z + sin(a1) * radius)
		var mid := (p0 + p1) * 0.5
		var fwd := (p1 - p0).normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		if right.length_squared() < 0.001:
			right = Vector3.RIGHT
		var up := right.cross(fwd).normalized()
		var seg_basis := Basis(right, up, -fwd).orthonormalized()
		var seg_xform := Transform3D(seg_basis, mid - up * (slab_thick * 0.5))

		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width, slab_thick, seg_len)
		mi.mesh = bm
		mi.material_override = mat
		mi.transform = seg_xform
		holder.add_child(mi)

		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.transform = seg_xform
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(width, slab_thick, seg_len)
		cs.shape = bs
		sb.add_child(cs)
		holder.add_child(sb)

func _get_side_balcony_specs(lvl: String) -> Dictionary:
	# REAL world-space coordinates (accounts for level_root.scale.x = MAP_SCALE_X = 0.5 on non-disco maps!)
	var specs := {
		"warehouse": {"bx": 15.75, "y": 6.0,  "zs": 42.0, "zn": -42.0, "r": 4.2, "w": 2.8},
		"lobby":     {"bx": 17.9,  "y": 6.65, "zs": 44.0, "zn": -44.0, "r": 4.2, "w": 2.2},
		"cave":      {"bx": 14.0,  "y": 7.5,  "zs": 42.0, "zn": -42.0, "r": 4.8, "w": 3.0},
		"forest":    {"bx": 12.0,  "y": 7.15, "zs": 22.0, "zn": -34.0, "r": 4.4, "w": 2.8},
		"cellar":    {"bx": 14.0,  "y": 6.75, "zs": 44.0, "zn": -44.0, "r": 4.8, "w": 3.0},
		"subway":    {"bx": 14.0,  "y": 6.5,  "zs": 48.0, "zn": -48.0, "r": 4.8, "w": 3.0},
		"city":      {"bx": 11.0,  "y": 8.0,  "zs": 44.0, "zn": -44.0, "r": 4.6, "w": 2.8},
		"disco":     {"bx": 16.5,  "y": 5.6,  "zs": 30.0, "zn": -38.0, "r": 4.4, "w": 3.0},
	}
	return specs[lvl] if specs.has(lvl) else {}

func _add_corner_spiral_ramps(lvl: String) -> void:
	# 4 smooth curved spiral ramps (SW, SO, NW, NO) connecting floor (y=0) to side balconies!
	var old_r := get_node_or_null("CornerSpiralRamps_Active")
	if old_r != null:
		old_r.queue_free()
	var sp: Dictionary = _get_side_balcony_specs(lvl)
	if sp.is_empty():
		return
	var bx: float = float(sp["bx"])
	var top_y: float = float(sp["y"])
	var zs: float = float(sp["zs"])
	var zn: float = float(sp["zn"])
	var r: float = float(sp["r"])
	var w: float = float(sp["w"])

	var holder := Node3D.new()
	holder.name = "CornerSpiralRamps_Active"
	add_child(holder)

	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.24, 0.27, 0.32) if lvl != "disco" else Color(0.18, 0.20, 0.28)
	rmat.roughness = 0.65
	rmat.metallic = 0.28
	if lvl == "disco":
		rmat.emission_enabled = true
		rmat.emission = Color(0.14, 0.72, 1.0)
		rmat.emission_energy_multiplier = 0.28

	# SW (south-west): ground toward center, curves smoothly outward to left balcony (-bx, zs)
	_build_spiral_ramp_arc(holder, Vector3(-bx + r, 0.0, zs), r, w, 0.0, 180.0, top_y, rmat, 28)
	# SO (south-east): ground toward center, curves smoothly outward to right balcony (+bx, zs)
	_build_spiral_ramp_arc(holder, Vector3(bx - r, 0.0, zs), r, w, 180.0, 0.0, top_y, rmat, 28)
	# NW (north-west): ground toward center, curves smoothly outward to left balcony (-bx, zn)
	_build_spiral_ramp_arc(holder, Vector3(-bx + r, 0.0, zn), r, w, 0.0, -180.0, top_y, rmat, 28)
	# NO (north-east): ground toward center, curves smoothly outward to right balcony (+bx, zn)
	_build_spiral_ramp_arc(holder, Vector3(bx - r, 0.0, zn), r, w, -180.0, 0.0, top_y, rmat, 28)

func _spawn_physics_props(lvl: String) -> void:
	# HL2-style grab-able RigidBody3D crates (mass=3.5) & heavy barrels (mass=15.0) with body_entered damage!
	var old_p := get_node_or_null("PhysicsProps_Active")
	if old_p != null:
		old_p.queue_free()
	if lvl == "monster_test":
		return
	if lvl == "alpine":
		return
	if lvl == "spiral":
		return
	var holder := Node3D.new()
	holder.name = "PhysicsProps_Active"
	add_child(holder)

	var crate_mat := StandardMaterial3D.new()
	crate_mat.albedo_color = Color(0.58, 0.42, 0.24)
	crate_mat.roughness = 0.82
	var barrel_mat := StandardMaterial3D.new()
	barrel_mat.albedo_color = Color(0.76, 0.16, 0.14)
	barrel_mat.roughness = 0.45
	barrel_mat.metallic = 0.35

	var prop_script := GDScript.new()
	prop_script.source_code = """
extends RigidBody3D
var main_ref: Node = null
var _last_hit_ms: int = 0
func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
func _on_body_entered(body: Node) -> void:
	var spd := linear_velocity.length()
	if spd > 12.0 and body != null and body.has_method("take_damage"):
		var now_ms := Time.get_ticks_msec()
		if now_ms - _last_hit_ms < 120:
			return
		_last_hit_ms = now_ms
		body.take_damage(int(spd * 2.5), false, global_position, linear_velocity.normalized())
		if main_ref != null:
			main_ref.play_sfx_at("slam", global_position)
"""
	prop_script.reload()

	var spots := [
		[-12.0, 26.0, false], [12.0, 26.0, false],
		[-6.0, 10.0, true],   [6.0, 10.0, true],
		[-14.0, -4.0, false], [14.0, -4.0, false],
		[-8.0, -18.0, true],  [8.0, -18.0, true],
		[-16.0, 16.0, false], [16.0, 16.0, false],
	]
	for sp in spots:
		var is_barrel: bool = bool(sp[2])
		var rb := RigidBody3D.new()
		rb.set_script(prop_script)
		rb.set("main_ref", self)
		rb.collision_layer = 1 | 8 # World (blocks enemy/player bullets & movement) | Props (HL2 grabbable)
		rb.set_meta("is_prop", true)
		rb.collision_mask = 1 | 2 | 4 | 8 # Solidly collides with World (1), Player (2), Enemies (4), Props (8)!
		rb.mass = 30.0 if is_barrel else 16.0
		rb.position = _ensure_safe_spawn(Vector3(float(sp[0]), 0.9, float(sp[1])))

		var mi := MeshInstance3D.new()
		var cs := CollisionShape3D.new()
		if is_barrel:
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.42
			cyl.bottom_radius = 0.42
			cyl.height = 1.25
			mi.mesh = cyl
			mi.material_override = barrel_mat
			var csh := CylinderShape3D.new()
			csh.radius = 0.42
			csh.height = 1.25
			cs.shape = csh
		else:
			var box := BoxMesh.new()
			box.size = Vector3(1.0, 1.0, 1.0)
			mi.mesh = box
			mi.material_override = crate_mat
			var bsh := BoxShape3D.new()
			bsh.size = Vector3(1.0, 1.0, 1.0)
			cs.shape = bsh
		rb.add_child(mi)
		rb.add_child(cs)
		holder.add_child(rb)
		rigid_debris.append(rb)

func _add_north_enemy_balcony(lvl: String) -> void:
	# Build a 5m high, 4m deep tactical balcony in world space at the enemy (-Z) end of the map!
	var info := _get_north_balcony_info(lvl)
	var bw: float = float(info["w"])
	var bz: float = float(info["z"])
	var by: float = float(info["y"])
	var bd: float = float(info["d"])
	var holder := Node3D.new()
	holder.name = "NorthEnemyBalcony"
	add_child(holder)
	# Replace previous balcony if switching maps
	var old_b := get_node_or_null("NorthEnemyBalcony_Active")
	if old_b != null:
		old_b.queue_free()
	holder.name = "NorthEnemyBalcony_Active"

	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_color = Color(0.18, 0.20, 0.24) if lvl != "dust2" else Color(0.64, 0.52, 0.36)
	deck_mat.roughness = 0.72
	deck_mat.metallic = 0.25
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.14, 0.16, 0.20)
	rail_mat.roughness = 0.38
	rail_mat.metallic = 0.75

	# Destructible deck slab (top surface sits at y = 5.0m, 4.0m deep)
	var deck_sz := Vector3(bw, 0.45, bd)
	var deck_pos := Vector3(0.0, by - 0.225, bz)
	var deck_dp := DestructiblePillar.new()
	holder.add_child(deck_dp)
	deck_dp.setup_prop(deck_pos, deck_sz, deck_mat, self, 180.0)
	pillars.append(deck_dp)

	# Destructible low front chest-high rail (with side openings left & right for the ramps!)
	var rail_w: float = maxf(4.0, bw - 7.6)
	var rail_sz := Vector3(rail_w, 0.95, 0.22)
	var rail_pos := Vector3(0.0, by + 0.475, bz + bd * 0.5 - 0.11)
	var rail_dp := DestructiblePillar.new()
	holder.add_child(rail_dp)
	rail_dp.setup_prop(rail_pos, rail_sz, rail_mat, self, 95.0)
	pillars.append(rail_dp)

	# Smooth walkable ramps on BOTH left & right sides climbing from floor (y=0) up to balcony (y=5m)!
	var ramp_run: float = 12.0
	var ramp_len: float = sqrt(ramp_run * ramp_run + by * by)
	var ramp_angle: float = atan2(by, ramp_run) # ~22.6° smooth run-up slope
	var ramp_w: float = 3.2
	var ramp_z_mid: float = bz + bd * 0.5 + ramp_run * 0.5
	for sgn in [-1.0, 1.0]:
		var rx: float = sgn * (bw * 0.5 - ramp_w * 0.5)
		var r_sz := Vector3(ramp_w, 0.35, ramp_len)
		var r_pos := Vector3(rx, by * 0.5 - 0.14, ramp_z_mid)
		var rpm := MeshInstance3D.new()
		var rpbm := BoxMesh.new(); rpbm.size = r_sz
		rpm.mesh = rpbm
		rpm.position = r_pos
		rpm.rotation = Vector3(-ramp_angle, 0.0, 0.0) # Slopes UP toward -Z (balcony)!
		rpm.material_override = deck_mat
		holder.add_child(rpm)
		var rpsb := StaticBody3D.new()
		rpsb.collision_layer = 1; rpsb.collision_mask = 0
		rpsb.position = r_pos
		rpsb.rotation = Vector3(-ramp_angle, 0.0, 0.0)
		var rpcs := CollisionShape3D.new(); var rpbs := BoxShape3D.new(); rpbs.size = r_sz; rpcs.shape = rpbs
		rpsb.add_child(rpcs); holder.add_child(rpsb)

	# Steel support pillars under balcony
	for px in [-bw * 0.42, -bw * 0.14, bw * 0.14, bw * 0.42]:
		var pm := MeshInstance3D.new()
		var pbm := BoxMesh.new(); pbm.size = Vector3(0.55, by, 0.55)
		pm.mesh = pbm; pm.position = Vector3(px, by * 0.5, bz + bd * 0.35); pm.material_override = rail_mat
		holder.add_child(pm)

	# Hook/Zipline anchor centered on the balcony so the player can zip up there!
	hook_anchors.append(Vector3(0.0, by + 1.6, bz + bd * 0.5 - 0.5))

func _ensure_rain_particles() -> GPUParticles3D:
	if weather_rain_particles != null and is_instance_valid(weather_rain_particles):
		return weather_rain_particles
	var rain := GPUParticles3D.new()
	rain.amount = 650
	rain.lifetime = 0.85
	rain.visibility_aabb = AABB(Vector3(-30, -28, -30), Vector3(60, 40, 60))
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(26.0, 1.5, 26.0)
	pmat.direction = Vector3(0.08, -1.0, 0.04)
	pmat.spread = 3.5
	pmat.initial_velocity_min = 24.0
	pmat.initial_velocity_max = 32.0
	pmat.gravity = Vector3(0.0, -22.0, 0.0)
	rain.process_material = pmat
	var streak := BoxMesh.new()
	streak.size = Vector3(0.025, 0.85, 0.025)
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.76, 0.86, 0.96, 0.42)
	streak.material = smat
	rain.draw_pass_1 = streak
	rain.emitting = false
	rain.visible = false
	add_child(rain)
	weather_rain_particles = rain
	return rain

func set_weather_preference(mode: String) -> void:
	selected_weather = mode
	apply_weather(mode)

func apply_weather(mode: String = "") -> void:
	if mode != "":
		selected_weather = mode
	# Keep bright daytime alpine sky untouched by night weather presets
	if current_level == "alpine":
		if weather_rain_particles != null and is_instance_valid(weather_rain_particles):
			weather_rain_particles.emitting = false
			weather_rain_particles.visible = false
		return
	# Always disable rain on closed indoor maps (lobby, warehouse, cave, cellar, subway)
	if not (current_level in OPEN_MAPS):
		if weather_rain_particles != null and is_instance_valid(weather_rain_particles):
			weather_rain_particles.emitting = false
			weather_rain_particles.visible = false
		return

	var chosen: String = selected_weather
	if chosen == "auto" or not (chosen in WEATHER_MODES):
		chosen = WEATHER_MODES[randi() % WEATHER_MODES.size()]
	active_weather = chosen

	var rain := _ensure_rain_particles()
	rain.emitting = (chosen == "rain")
	rain.visible = (chosen == "rain")
	if player != null and is_instance_valid(player):
		rain.global_position = player.global_position + Vector3(0.0, 14.0, 0.0)

	if world_env == null:
		return
	world_env.background_mode = Environment.BG_COLOR
	world_env.volumetric_fog_enabled = false
	world_env.volumetric_fog_density = 0.0

	match chosen:
		"sun":
			world_env.background_color = Color(0.50, 0.70, 0.92)
			world_env.ambient_light_color = Color(0.86, 0.92, 1.0)
			world_env.ambient_light_energy = 0.58
			world_env.fog_enabled = false
			if sun_light != null:
				sun_light.light_color = Color(1.0, 0.96, 0.86)
				sun_light.light_energy = 1.65
				sun_light.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
		"rain":
			world_env.background_color = Color(0.22, 0.28, 0.34)
			world_env.ambient_light_color = Color(0.56, 0.66, 0.76)
			world_env.ambient_light_energy = 0.38
			world_env.fog_enabled = true
			world_env.fog_light_color = Color(0.30, 0.36, 0.42)
			world_env.fog_density = 0.006
			world_env.fog_aerial_perspective = 0.35
			if sun_light != null:
				sun_light.light_color = Color(0.72, 0.82, 0.96)
				sun_light.light_energy = 0.58
				sun_light.rotation_degrees = Vector3(-55.0, 18.0, 0.0)
		"fog":
			world_env.background_color = Color(0.62, 0.68, 0.72)
			world_env.ambient_light_color = Color(0.78, 0.83, 0.86)
			world_env.ambient_light_energy = 0.50
			world_env.fog_enabled = true
			world_env.fog_light_color = Color(0.68, 0.74, 0.78)
			world_env.fog_density = 0.012
			world_env.fog_aerial_perspective = 0.45
			if sun_light != null:
				sun_light.light_color = Color(0.94, 0.96, 0.98)
				sun_light.light_energy = 0.85
				sun_light.rotation_degrees = Vector3(-36.0, 40.0, 0.0)
		"night":
			world_env.background_color = Color(0.03, 0.05, 0.11)
			world_env.ambient_light_color = Color(0.22, 0.30, 0.48)
			world_env.ambient_light_energy = 0.22
			world_env.fog_enabled = false
			world_env.fog_light_color = Color(0.05, 0.08, 0.16)
			world_env.fog_density = 0.008
			world_env.fog_aerial_perspective = 0.25
			if sun_light != null:
				sun_light.light_color = Color(0.62, 0.74, 1.0)
				sun_light.light_energy = 0.42
				sun_light.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
		"sunrise":
			world_env.background_color = Color(0.84, 0.48, 0.32)
			world_env.ambient_light_color = Color(0.98, 0.68, 0.48)
			world_env.ambient_light_energy = 0.48
			world_env.fog_enabled = false
			world_env.fog_light_color = Color(0.94, 0.60, 0.38)
			world_env.fog_density = 0.009
			world_env.fog_aerial_perspective = 0.40
			if sun_light != null:
				sun_light.light_color = Color(1.0, 0.68, 0.38)
				sun_light.light_energy = 1.55
				sun_light.rotation_degrees = Vector3(-14.0, 52.0, 0.0)
	if current_level == "castle" and world_env != null:
		world_env.fog_density *= 0.20
		world_env.volumetric_fog_density *= 0.20

func switch_level(lvl: String) -> void:
	if lvl == "random":
		random_map_mode = true
		var pool: Array = ALL_GUNS_LEVELS if game_mode == "all_guns" else ALL_LEVELS
		var candidates: Array = []
		for m in pool:
			if str(m) != current_level:
				candidates.append(str(m))
		var pick: String = str(candidates[randi() % candidates.size()]) if not candidates.is_empty() else str(pool[0])
		_load_level_geometry(pick)
	else:
		random_map_mode = false
		_load_level_geometry(lvl)
	start_game()

func _scale_hook_anchors() -> void:
	for i in hook_anchors.size():
		hook_anchors[i] = Vector3(hook_anchors[i].x * MAP_SCALE_X, hook_anchors[i].y, hook_anchors[i].z * MAP_SCALE_Z)

func _add_castle_mesh(mesh: Mesh, pos: Vector3, rot_deg: Vector3, mat: Material, with_col: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	level_root.add_child(mi)
	if with_col and mesh != null:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.position = pos
		sb.rotation_degrees = rot_deg
		var cs := CollisionShape3D.new()
		if mesh is CylinderMesh:
			# Use BoxShape3D (not CylinderShape3D) so Jolt Physics supports non-uniform level_root.scale cleanly!
			var cm := mesh as CylinderMesh
			var rad := maxf(cm.top_radius, cm.bottom_radius)
			var cbs := BoxShape3D.new()
			cbs.size = Vector3(rad * 1.82, cm.height, rad * 1.82)
			cs.shape = cbs
		else:
			var bs := BoxShape3D.new()
			bs.size = mesh.get_aabb().size
			cs.shape = bs
		sb.add_child(cs)
		level_root.add_child(sb)
	return mi

func _build_castle_turret(x: float, z: float, base_y: float, tower_h: float, radius: float, spire_h: float, wall_mat: Material, roof_mat: Material, gold_mat: Material, win_mat: Material) -> void:
	# Slender cylindrical limestone tower shaft
	var shaft := CylinderMesh.new()
	shaft.top_radius = radius
	shaft.bottom_radius = radius * 1.06
	shaft.height = tower_h
	shaft.radial_segments = 16
	_add_castle_mesh(shaft, Vector3(x, base_y + tower_h * 0.5, z), Vector3.ZERO, wall_mat, true)

	# Flared stone watch-gallery corbel ring near top
	var corbel := CylinderMesh.new()
	corbel.top_radius = radius * 1.24
	corbel.bottom_radius = radius * 1.02
	corbel.height = 1.6
	corbel.radial_segments = 16
	_add_castle_mesh(corbel, Vector3(x, base_y + tower_h - 0.2, z), Vector3.ZERO, wall_mat)

	# Gallery dark window band
	var band := CylinderMesh.new()
	band.top_radius = radius * 1.18
	band.bottom_radius = radius * 1.18
	band.height = 1.2
	band.radial_segments = 16
	_add_castle_mesh(band, Vector3(x, base_y + tower_h + 1.0, z), Vector3.ZERO, win_mat)

	# Tall iconic conical royal slate-blue Neuschwanstein spire
	var spire := CylinderMesh.new()
	spire.top_radius = 0.08
	spire.bottom_radius = radius * 1.38
	spire.height = spire_h
	spire.radial_segments = 16
	_add_castle_mesh(spire, Vector3(x, base_y + tower_h + 1.5 + spire_h * 0.5, z), Vector3.ZERO, roof_mat)

	# Golden finial orb & needle
	var finial := SphereMesh.new()
	finial.radius = maxf(0.35, radius * 0.14)
	_add_castle_mesh(finial, Vector3(x, base_y + tower_h + 1.5 + spire_h + 0.3, z), Vector3.ZERO, gold_mat)

func _build_castle_level() -> void:
	# Grand Alpine Fairytale Castle inspired by Schloss Neuschwanstein (110 x 136 courtyard)
	if world_env != null:
		world_env.background_color = Color(0.50, 0.70, 0.92)
		world_env.ambient_light_color = Color(0.84, 0.92, 1.0)
		world_env.ambient_light_energy = 0.62
		world_env.fog_enabled = false
		world_env.volumetric_fog_enabled = false
		world_env.volumetric_fog_density = 0.0 # -80% fog for crisp Alpine Castle visibility!
		world_env.tonemap_mode = Environment.TONE_MAPPER_ACES
		world_env.tonemap_exposure = 1.02
	if sun_light != null:
		sun_light.light_color = Color(1.0, 0.97, 0.90)
		sun_light.light_energy = 1.45
		sun_light.rotation_degrees = Vector3(-42, 32, 0)

	var c_w := 110.0
	var c_l := 136.0
	var wall_h := 14.0

	var limestone_mat: StandardMaterial3D = concrete_mat_pbr.duplicate()
	limestone_mat.albedo_color = Color(0.94, 0.92, 0.86)
	limestone_mat.roughness = 0.76
	limestone_mat.uv1_scale = Vector3(0.28, 0.28, 0.28)

	var courtyard_mat: StandardMaterial3D = floor_mat_pbr.duplicate()
	courtyard_mat.albedo_color = Color(0.62, 0.64, 0.66)
	courtyard_mat.roughness = 0.72
	courtyard_mat.clearcoat_enabled = false
	courtyard_mat.uv1_scale = Vector3(0.24, 0.24, 0.24)

	var slate_roof_mat: StandardMaterial3D = wall_mat_pbr.duplicate()
	slate_roof_mat.albedo_color = Color(0.18, 0.29, 0.44)
	slate_roof_mat.roughness = 0.48
	slate_roof_mat.metallic = 0.14
	slate_roof_mat.uv1_scale = Vector3(0.32, 0.32, 0.32)

	var brick_gate_mat: StandardMaterial3D = concrete_mat_pbr.duplicate()
	brick_gate_mat.albedo_color = Color(0.68, 0.28, 0.22)
	brick_gate_mat.roughness = 0.82
	brick_gate_mat.uv1_scale = Vector3(0.35, 0.35, 0.35)

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.88, 0.72, 0.28)
	gold_mat.metallic = 0.78
	gold_mat.roughness = 0.28

	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(0.14, 0.26, 0.38)
	win_mat.metallic = 0.62
	win_mat.roughness = 0.14

	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.20, 0.62, 0.78, 0.88)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.08
	water_mat.metallic = 0.25

	# Courtyard Cobblestone Ground
	_add_static_box(Vector3(0, -1.0, 0), Vector3(c_w, 2.0, c_l), courtyard_mat)

	# Outer Curtain Walls + Battlements (Zinnen)
	_add_static_box(Vector3(-c_w * 0.5, wall_h * 0.5, 0), Vector3(2.8, wall_h, c_l), limestone_mat)
	_add_static_box(Vector3(c_w * 0.5, wall_h * 0.5, 0), Vector3(2.8, wall_h, c_l), limestone_mat)
	_add_static_box(Vector3(0, wall_h * 0.5, -c_l * 0.5), Vector3(c_w, wall_h, 2.8), limestone_mat)
	_add_static_box(Vector3(0, wall_h * 0.5, c_l * 0.5), Vector3(c_w, wall_h, 2.8), limestone_mat)

	# Elevated Battlement Walkways (Wehrgang) for Zipline & Sniper
	_add_static_box(Vector3(-c_w * 0.5 + 3.6, 10.5, 0), Vector3(4.4, 0.9, c_l - 8.0), limestone_mat)
	_add_static_box(Vector3(c_w * 0.5 - 3.6, 10.5, 0), Vector3(4.4, 0.9, c_l - 8.0), limestone_mat)
	for bz in range(-58, 59, 6):
		_add_static_box(Vector3(-c_w * 0.5 + 0.6, wall_h + 1.1, float(bz)), Vector3(1.6, 2.2, 2.8), limestone_mat, true)
		_add_static_box(Vector3(c_w * 0.5 - 0.6, wall_h + 1.1, float(bz)), Vector3(1.6, 2.2, 2.8), limestone_mat, true)

	# NORTH GRAND PALAS (Iconic Schloss Neuschwanstein Main Keep!)
	_add_static_box(Vector3(0, 14.0, -52.0), Vector3(54.0, 28.0, 16.0), limestone_mat)
	# Steep royal slate-blue pitched roof ridge
	var roof_prism := PrismMesh.new()
	roof_prism.size = Vector3(56.0, 11.5, 18.0)
	_add_castle_mesh(roof_prism, Vector3(0, 33.75, -52.0), Vector3.ZERO, slate_roof_mat)
	# Golden roof ridge trim & central Dachreiter spire
	_add_static_box(Vector3(0, 39.6, -52.0), Vector3(54.0, 0.45, 0.45), gold_mat, false)
	_build_castle_turret(0.0, -52.0, 28.0, 12.0, 2.0, 16.0, limestone_mat, slate_roof_mat, gold_mat, win_mat)

	# Rhythmic Arched Tall Palace Windows across the Palas facade
	for wy in [9.5, 16.5, 22.8]:
		for wx in [-20, -14, -8, 0, 8, 14, 20]:
			_add_static_box(Vector3(float(wx), wy, -43.85), Vector3(2.4, 4.4, 0.4), win_mat, false)
			_add_static_box(Vector3(float(wx), wy + 2.4, -43.75), Vector3(2.9, 0.38, 0.6), gold_mat, false)

	# Royal Raised Terrace & Grand Double Entrance Stairs
	_add_static_box(Vector3(0, 1.4, -39.0), Vector3(30.0, 2.8, 10.0), limestone_mat)
	for step_i in range(6):
		var sy := 0.25 + float(step_i) * 0.45
		var sz := -30.0 - float(step_i) * 0.85
		_add_static_box(Vector3(0, sy * 0.5, sz), Vector3(12.0, sy, 1.0), limestone_mat)

	# 4 Iconic Corner Turrets + 2 Soaring Rear Skyline Towers!
	_build_castle_turret(-27.0, -44.0, 0.0, 31.0, 3.6, 17.0, limestone_mat, slate_roof_mat, gold_mat, win_mat)
	_build_castle_turret(27.0, -44.0, 0.0, 31.0, 3.6, 17.0, limestone_mat, slate_roof_mat, gold_mat, win_mat)
	_build_castle_turret(-28.0, -59.0, 0.0, 38.0, 4.2, 20.0, limestone_mat, slate_roof_mat, gold_mat, win_mat)
	_build_castle_turret(28.0, -59.0, 0.0, 42.0, 4.5, 22.0, limestone_mat, slate_roof_mat, gold_mat, win_mat)
	# Courtyard wall corner towers
	_build_castle_turret(-c_w * 0.5 + 1.0, c_l * 0.5 - 1.0, 0.0, 20.0, 4.0, 12.0, limestone_mat, slate_roof_mat, gold_mat, win_mat)
	_build_castle_turret(c_w * 0.5 - 1.0, c_l * 0.5 - 1.0, 0.0, 20.0, 4.0, 12.0, limestone_mat, slate_roof_mat, gold_mat, win_mat)

	# SOUTH RED-BRICK GATEHOUSE (Authentic Neuschwanstein Torbau!)
	_add_static_box(Vector3(-14.0, 7.5, 58.0), Vector3(18.0, 15.0, 10.0), brick_gate_mat)
	_add_static_box(Vector3(14.0, 7.5, 58.0), Vector3(18.0, 15.0, 10.0), brick_gate_mat)
	_add_static_box(Vector3(0.0, 12.5, 58.0), Vector3(12.0, 5.0, 10.0), brick_gate_mat)
	var gate_roof := PrismMesh.new()
	gate_roof.size = Vector3(48.0, 6.5, 11.5)
	_add_castle_mesh(gate_roof, Vector3(0, 18.2, 58.0), Vector3.ZERO, slate_roof_mat, true)

	# Interactive South Gatehouse Portcullis (raises smoothly on approach)
	var gate_door := InteractiveDoor.new()
	level_root.add_child(gate_door)
	gate_door.setup(Vector3(0.0, 0.0, 58.0), Vector3(9.8, 9.6, 0.65), "slide_up", slate_roof_mat, 10.5, Color(0.88, 0.72, 0.28))

	# 12 Destructible Limestone Courtyard Colonnade Pillars (20 chunks each!)
	for cz in [-26.0, -14.0, -2.0, 10.0, 22.0, 34.0]:
		for cx in [-18.0, 18.0]:
			var dp := DestructiblePillar.new()
			level_root.add_child(dp)
			dp.setup(Vector3(cx, 6.0, cz), Vector3(2.8, 12.0, 2.8), limestone_mat, self)
			pillars.append(dp)
			_add_static_box(Vector3(cx, 12.4, cz), Vector3(3.4, 0.8, 3.4), slate_roof_mat, false)

	# Royal Stone Courtyard Fountain centerpiece
	var basin_outer := CylinderMesh.new()
	basin_outer.top_radius = 6.2
	basin_outer.bottom_radius = 6.5
	basin_outer.height = 1.2
	basin_outer.radial_segments = 24
	_add_castle_mesh(basin_outer, Vector3(0, 0.6, 2.0), Vector3.ZERO, limestone_mat, true)
	var basin_water := CylinderMesh.new()
	basin_water.top_radius = 5.4
	basin_water.bottom_radius = 5.4
	basin_water.height = 0.25
	basin_water.radial_segments = 24
	_add_castle_mesh(basin_water, Vector3(0, 1.15, 2.0), Vector3.ZERO, water_mat)
	var f_spire := CylinderMesh.new()
	f_spire.top_radius = 0.35
	f_spire.bottom_radius = 1.1
	f_spire.height = 4.2
	_add_castle_mesh(f_spire, Vector3(0, 2.1, 2.0), Vector3.ZERO, limestone_mat, true)
	var f_orb := SphereMesh.new()
	f_orb.radius = 0.55
	_add_castle_mesh(f_orb, Vector3(0, 4.4, 2.0), Vector3.ZERO, gold_mat)

	# Carved Courtyard Cover Parapets with royal slate cap trim
	for cp in [
		[Vector3(-9.5, 1.1, 16.0), Vector3(5.2, 2.2, 1.8)],
		[Vector3(9.5, 1.1, 16.0), Vector3(5.2, 2.2, 1.8)],
		[Vector3(-11.0, 1.1, -14.0), Vector3(5.6, 2.2, 1.8)],
		[Vector3(11.0, 1.1, -14.0), Vector3(5.6, 2.2, 1.8)],
		[Vector3(-34.0, 1.4, -2.0), Vector3(3.2, 2.8, 12.0)],
		[Vector3(34.0, 1.4, -2.0), Vector3(3.2, 2.8, 12.0)],
	]:
		var cpos: Vector3 = cp[0]
		var csize: Vector3 = cp[1]
		_add_static_box(cpos, csize, limestone_mat)
		_add_static_box(cpos + Vector3(0, csize.y * 0.5 + 0.1, 0), Vector3(csize.x + 0.2, 0.2, csize.z + 0.2), slate_roof_mat, false)

func _build_warehouse_level() -> void:
	# Balanced industrial test warehouse (84 x 110 x 20 — 50% darker so walls read clearly)
	if world_env != null:
		world_env.background_color = Color(0.42, 0.44, 0.45)
		world_env.ambient_light_color = Color(0.92, 0.94, 0.93)
		world_env.ambient_light_energy = 0.74
	if sun_light != null:
		sun_light.light_color = Color(1.0, 0.98, 0.94)
		sun_light.light_energy = 1.08

	var w_w := 84.0
	var w_l := 110.0
	var w_h := 20.0

	var floor_mat: StandardMaterial3D = concrete_mat_pbr.duplicate()
	floor_mat.albedo_color = Color(0.42, 0.44, 0.45)
	floor_mat.roughness = 0.42

	var wall_mat: StandardMaterial3D = concrete_mat_pbr.duplicate()
	wall_mat.albedo_color = Color(0.56, 0.59, 0.58)
	wall_mat.roughness = 0.78

	var crate_mat: StandardMaterial3D = concrete_mat_pbr.duplicate()
	crate_mat.albedo_color = Color(0.40, 0.42, 0.41)
	crate_mat.roughness = 0.72
	crate_mat.metallic = 0.0
	crate_mat.normal_scale = 0.6
	crate_mat.uv1_triplanar = true
	crate_mat.uv1_world_triplanar = true
	crate_mat.uv1_scale = Vector3(0.45, 0.45, 0.45)

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.32, 0.38, 0.42)
	steel_mat.metallic = 0.65
	steel_mat.roughness = 0.36

	var sky_mat := StandardMaterial3D.new()
	sky_mat.albedo_color = Color(1.0, 1.0, 1.0)
	sky_mat.emission_enabled = true
	sky_mat.emission = Color(0.96, 0.98, 1.0)
	sky_mat.emission_energy_multiplier = 1.6

	# Bright concrete floor, walls & ceiling
	_add_static_box(Vector3(0, -1, 0), Vector3(w_w, 2, w_l), floor_mat)
	_add_static_box(Vector3(0, w_h + 0.5, 0), Vector3(w_w, 1, w_l), wall_mat)
	_add_static_box(Vector3(-w_w * 0.5, w_h * 0.5, 0), Vector3(1.8, w_h, w_l), wall_mat)
	_add_static_box(Vector3(w_w * 0.5, w_h * 0.5, 0), Vector3(1.8, w_h, w_l), wall_mat)
	_add_static_box(Vector3(0, w_h * 0.5, -w_l * 0.5), Vector3(w_w, w_h, 1.8), wall_mat)
	_add_static_box(Vector3(0, w_h * 0.5, w_l * 0.5), Vector3(w_w, w_h, 1.8), wall_mat)

	# Overhead daylight skylight strips
	for z in [-36.0, -12.0, 12.0, 36.0]:
		var l := OmniLight3D.new()
		l.position = Vector3(0, w_h - 2.0, z)
		l.light_color = Color(0.98, 0.99, 1.0)
		l.light_energy = 2.6
		l.omni_range = 52.0
		level_root.add_child(l)
		lobby_lights.append(l)
		_add_static_box(Vector3(0, w_h - 0.15, z), Vector3(36.0, 0.2, 2.2), sky_mat, false)

	# 10 destructible concrete warehouse columns (20 x 5% chunks each!)
	for cz in [-32.0, -16.0, 0.0, 16.0, 32.0]:
		for cx in [-18.0, 18.0]:
			var dp := DestructiblePillar.new()
			level_root.add_child(dp)
			dp.setup(Vector3(cx, w_h * 0.5, cz), Vector3(2.6, w_h, 2.6), wall_mat, self)
			pillars.append(dp)

	# Textured concrete/marble cover blocks with dark steel top trim cap
	for cp in [
		[Vector3(-8, 1.4, 12), Vector3(3.6, 2.8, 3.6)],
		[Vector3(8, 1.4, 4), Vector3(3.6, 2.8, 3.6)],
		[Vector3(-12, 2.2, -12), Vector3(4.5, 4.4, 4.0)],
		[Vector3(10, 1.6, -20), Vector3(5.2, 3.2, 3.4)],
		[Vector3(0, 1.4, -2), Vector3(4.2, 2.8, 2.8)],
		[Vector3(-28, 2.6, -6), Vector3(5.0, 5.2, 14.0)],
		[Vector3(28, 2.6, 6), Vector3(5.0, 5.2, 14.0)],
	]:
		var cpos: Vector3 = cp[0]
		var csize: Vector3 = cp[1]
		_add_static_box(cpos, csize, crate_mat)
		_add_static_box(cpos + Vector3(0, csize.y * 0.5 + 0.07, 0), Vector3(csize.x + 0.16, 0.14, csize.z + 0.16), steel_mat, false)

	# Interactive North Loading Bay Roll-Up Door
	var bay_door := InteractiveDoor.new()
	level_root.add_child(bay_door)
	bay_door.setup(Vector3(0.0, 0.0, -53.8), Vector3(10.0, 6.2, 0.45), "slide_up", steel_mat, 10.0, Color(0.95, 0.68, 0.18))

	# Destructible elevated catwalk shelf at far north wall for sniper/zipline testing
	_add_destructible_box(Vector3(0, 6.0, -48.0), Vector3(68.0, 0.8, 5.5), steel_mat, 180.0)
	_add_destructible_box(Vector3(0, 6.95, -45.4), Vector3(48.0, 1.1, 0.28), steel_mat, 95.0)

	# Destructible Left & Right Warehouse Side Balconies (y = 6.0m top surface = 6.4m deck center at 6.0)
	for sgn in [-1.0, 1.0]:
		var wx: float = sgn * 31.5
		_add_destructible_box(Vector3(wx, 5.6, -2.0), Vector3(5.5, 0.8, 92.0), steel_mat, 180.0)
		_add_destructible_box(Vector3(sgn * 28.9, 6.55, -2.0), Vector3(0.26, 1.1, 76.0), steel_mat, 95.0)

func _build_schwarz_lobby() -> void:
	if world_env != null:
		world_env.background_color = Color(0.01, 0.02, 0.015)
		world_env.ambient_light_color = Color(0.18, 0.25, 0.21)
		world_env.ambient_light_energy = 0.32
		world_env.fog_enabled = false
		world_env.volumetric_fog_enabled = false
		world_env.volumetric_fog_density = 0.0
		world_env.tonemap_mode = Environment.TONE_MAPPER_ACES
		world_env.tonemap_exposure = 1.15
	if sun_light != null:
		sun_light.light_color = Color(0.84, 1.0, 0.92)
		sun_light.light_energy = 0.0 # Closed Matrix lobby: no DirectionalLight3D fill
		sun_light.shadow_bias = 0.04
	var floor_mat: StandardMaterial3D = floor_mat_pbr
	var wall_mat: StandardMaterial3D = wall_mat_pbr
	var col_mat: StandardMaterial3D = col_mat_pbr
	var plinth_mat: StandardMaterial3D = plinth_mat_pbr

	var neon_mat := StandardMaterial3D.new()
	neon_mat.albedo_color = Color(0.88, 1.0, 0.94)
	neon_mat.emission_enabled = true
	neon_mat.emission = Color(0.62, 0.98, 0.8)
	neon_mat.emission_energy_multiplier = 0.95 # Balanced glow without blinding bloom (was 2.2)

	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.2, 0.82, 0.6)
	rail_mat.emission_enabled = true
	rail_mat.emission = Color(0.12, 0.72, 0.48)
	rail_mat.emission_energy_multiplier = 0.45 # Softer rail glow (was 0.8)

	# Floor & Ceiling
	_add_static_box(Vector3(0, -1, 0), Vector3(HALL_W, 2, HALL_L), floor_mat)
	_add_static_box(Vector3(0, HALL_H + 0.5, 0), Vector3(HALL_W, 1, HALL_L), wall_mat)

	# Outer Lobby Walls (wallrunnable!)
	_add_static_box(Vector3(-HALL_W * 0.5, HALL_H * 0.5, 0), Vector3(1.8, HALL_H, HALL_L), wall_mat)
	_add_static_box(Vector3(HALL_W * 0.5, HALL_H * 0.5, 0), Vector3(1.8, HALL_H, HALL_L), wall_mat)
	_add_static_box(Vector3(0, HALL_H * 0.5, -HALL_L * 0.5), Vector3(HALL_W, HALL_H, 1.8), wall_mat)
	_add_static_box(Vector3(0, HALL_H * 0.5, HALL_L * 0.5), Vector3(HALL_W, HALL_H, 1.8), wall_mat)

	# Shootable Overhead Fluorescent Light Strips + Real OmniLights + Pools of Spotlight (scaled 1.5x)
	for z in [-51.0, -34.0, -17.0, 0.0, 17.0, 34.0, 51.0]:
		var l := OmniLight3D.new()
		l.position = Vector3(0, HALL_H - 2.4, z)
		l.light_color = Color(0.75, 0.95, 0.80)
		l.light_energy = 0.0 # Disabled so only crisp shadowed SpotLight3Ds illuminate the lobby
		l.omni_range = 38.0
		l.visible = false
		level_root.add_child(l)
		lobby_lights.append(l)

		# High-contrast overhead shadowed Spotlight casting crisp pools on dark mirror marble!
		var sp_l := SpotLight3D.new()
		sp_l.position = Vector3(0, HALL_H - 0.8, z)
		sp_l.rotation_degrees = Vector3(-90, 0, 0)
		sp_l.light_color = Color(0.75, 0.95, 0.80)
		sp_l.light_energy = 19.0
		sp_l.spot_range = 36.0
		sp_l.spot_angle = 55.0
		sp_l.spot_attenuation = 0.9
		sp_l.shadow_enabled = (absf(z) < 1.0 or absf(absf(z) - 34.0) < 1.0) # 3 key shadowed pools instead of 7!
		sp_l.shadow_bias = 0.04
		level_root.add_child(sp_l)

		for lx in [-14.0, 14.0]:
			var dl := DestructibleLight.new()
			level_root.add_child(dl)
			dl.setup(Vector3(lx, HALL_H - 0.15, z), Vector3(0.9, 0.2, 11.0), neon_mat, l, self)
			destructible_lights.append(dl)

		var mid_dl := DestructibleLight.new()
		level_root.add_child(mid_dl)
		mid_dl.setup(Vector3(0, HALL_H - 0.15, z), Vector3(14, 0.2, 0.9), neon_mat, l, self)
		destructible_lights.append(mid_dl)

	# 16 Towering Destructible Veined Marble Columns (20 x 5% chunks each!)
	for cz in [-45.0, -31.5, -18.0, -4.5, 9.0, 22.5, 36.0, 49.5]:
		for cx in [-14.2, 14.2]:
			var dp := DestructiblePillar.new()
			level_root.add_child(dp)
			dp.setup(Vector3(cx, HALL_H * 0.5, cz), Vector3(3.2, HALL_H, 3.2), col_mat, self)
			pillars.append(dp)
			# Architectural tiered plinth base, emerald trim band & wide capital!
			_add_destructible_box(Vector3(cx, 0.9, cz), Vector3(4.1, 1.8, 4.1), plinth_mat, 120.0)
			_add_static_box(Vector3(cx, 1.85, cz), Vector3(4.25, 0.14, 4.25), rail_mat, false)
			_add_static_box(Vector3(cx, HALL_H - 1.0, cz), Vector3(4.4, 1.6, 4.4), plinth_mat, false)
			_add_static_box(Vector3(cx, HALL_H - 1.85, cz), Vector3(4.5, 0.14, 4.5), rail_mat, false)

	# Destructible Left & Right Mezzanine Balconies (75% narrower: 13.5m -> 3.4m sleek catwalks!)
	_add_destructible_box(Vector3(-36.4, 6.2, -6), Vector3(3.4, 0.9, 102), plinth_mat, 180.0)
	_add_destructible_box(Vector3(36.4, 6.2, -6), Vector3(3.4, 0.9, 102), plinth_mat, 180.0)
	_add_destructible_box(Vector3(-34.75, 7.2, -6), Vector3(0.3, 1.1, 102), rail_mat, 95.0)
	_add_destructible_box(Vector3(34.75, 7.2, -6), Vector3(0.3, 1.1, 102), rail_mat, 95.0)

	# Upper-floor mezzanine lights (+50% more lobby lights illuminating both balconies cleanly!)
	for bz in [-38.0, -14.0, 10.0, 34.0]:
		for bx in [-36.4, 36.4]:
			var b_sp := SpotLight3D.new()
			b_sp.position = Vector3(bx, 14.2, bz)
			b_sp.rotation_degrees = Vector3(-90, 0, 0)
			b_sp.light_color = Color(0.75, 0.95, 0.80)
			b_sp.light_energy = 10.5
			b_sp.spot_range = 18.0
			b_sp.spot_angle = 52.0
			b_sp.shadow_enabled = false
			level_root.add_child(b_sp)
			_add_static_box(Vector3(bx, 14.5, bz), Vector3(0.45, 0.16, 4.2), neon_mat, false)

	# Interactive Grand Center Elevator Doors (split horizontally on approach!)
	var elev_door := InteractiveDoor.new()
	level_root.add_child(elev_door)
	elev_door.setup(Vector3(0.0, 0.0, -HALL_L * 0.5 + 1.5), Vector3(6.8, 8.8, 0.45), "split_x", rail_mat, 9.5, Color(0.22, 0.92, 0.65))

	# Grand Elevator Bank at North End
	for ex in [-15.0, -6.0, 6.0, 15.0]:
		_add_static_box(Vector3(ex, 4.8, -HALL_L * 0.5 + 1.1), Vector3(5.6, 9.6, 0.55), plinth_mat, false)
		_add_static_box(Vector3(ex, 9.9, -HALL_L * 0.5 + 1.2), Vector3(6.2, 0.55, 0.7), rail_mat, false)

	# Security Reception Desk with crisp bright edge trim
	_add_destructible_box(Vector3(0, 1.1, -36), Vector3(14.5, 2.2, 2.6), plinth_mat, 180.0)
	_add_static_box(Vector3(0, 2.26, -36), Vector3(15.0, 0.16, 2.9), rail_mat, false)
	_add_static_box(Vector3(0, 0.12, -34.65), Vector3(14.8, 0.14, 0.18), rail_mat, false)

	# Security Metal Detector Arches near Spawn
	for sx in [-6.0, 6.0]:
		_add_static_box(Vector3(sx - 1.2, 2.4, 36), Vector3(0.38, 4.8, 1.3), plinth_mat)
		_add_static_box(Vector3(sx + 1.2, 2.4, 36), Vector3(0.38, 4.8, 1.3), plinth_mat)
		_add_static_box(Vector3(sx, 4.8, 36), Vector3(2.8, 0.4, 1.35), rail_mat)

	# Coffered Ceiling Beams framing the grand hall (architectural depth!)
	for cz in [-45.0, -31.5, -18.0, -4.5, 9.0, 22.5, 36.0, 49.5]:
		_add_static_box(Vector3(0, HALL_H - 1.1, cz), Vector3(HALL_W - 2.0, 1.6, 1.8), plinth_mat, false)

	# Upper Left Clerestory Daylight Windows + Diagonal God-Ray Light Shafts!
	var win_mat := StandardMaterial3D.new()
	win_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	win_mat.albedo_color = Color(0.88, 0.96, 0.94)
	win_mat.emission_enabled = true
	win_mat.emission = Color(0.85, 0.95, 0.92)
	win_mat.emission_energy_multiplier = 1.5

	var ray_mat := StandardMaterial3D.new()
	ray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ray_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ray_mat.albedo_color = Color(0.76, 0.9, 0.88, 0.055)
	ray_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for wz in [-36.0, -18.0, 0.0, 18.0, 36.0]:
		# Glowing high window pane on left wall
		_add_static_box(Vector3(-HALL_W * 0.5 + 1.0, 15.5, wz), Vector3(0.25, 7.5, 5.2), win_mat, false)
		# Diagonal additive god-ray light shaft streaming across the marble columns!
		var shaft := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(26.0, 7.2, 4.6)
		shaft.mesh = sbox
		shaft.position = Vector3(-24.0, 10.5, wz)
		shaft.rotation_degrees = Vector3(0, 0, -28)
		shaft.material_override = ray_mat
		shaft.visible = false # Disabled additive god-ray boxes to remove white veil
		level_root.add_child(shaft)

func return_to_start_menu() -> void:
	is_running = false
	is_paused = true # Freeze enemies, projectiles & timers while on the Start Menu!
	is_game_over = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if hud != null:
		hud.show_pause(false)
		hud.hide_gameover()
		hud.set_fade(0.0)
		hud.show_start(true)

func start_game() -> void:
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	for b in arena_blue:
		if is_instance_valid(b):
			b.queue_free()
	for r in arena_red:
		if is_instance_valid(r):
			r.queue_free()
	arena_blue.clear()
	arena_red.clear()
	for o in biomass_orbs:
		if is_instance_valid(o):
			o.queue_free()
	biomass_orbs.clear()
	for m in medkits:
		if is_instance_valid(m):
			m.queue_free()
	medkits.clear()
	for d in bullet_decals:
		if is_instance_valid(d):
			d.queue_free()
	bullet_decals.clear()
	for rb in rigid_debris:
		if is_instance_valid(rb):
			rb.queue_free()
	rigid_debris.clear()
	for rg in ragdolls:
		if is_instance_valid(rg):
			rg.queue_free()
	ragdolls.clear()
	for sc in shell_casings:
		if is_instance_valid(sc):
			sc.queue_free()
	shell_casings.clear()
	bowling_hits.clear()
	for ls in land_sharks:
		var lnode: Node = ls.get("node", null)
		if is_instance_valid(lnode):
			lnode.queue_free()
	land_sharks.clear()
	for dg in attack_dogs:
		var dnode: Node = dg.get("node", null)
		if is_instance_valid(dnode):
			dnode.queue_free()
	attack_dogs.clear()
	for fp in fire_pools:
		var fn: Node = fp.get("node", null)
		if is_instance_valid(fn):
			fn.queue_free()
	fire_pools.clear()
	# Clean reload: remove ALL in-flight projectiles (grenades, stickies, molotovs, rockets, bullets, knives, etc.)!
	for ch in get_children():
		if ch is Projectile:
			ch.queue_free()
	# Also reset any active bullet-cam or hitstop cleanly
	Engine.time_scale = 1.0
	hit_stop_timer = 0.0
	bullet_cam_active = false
	if is_instance_valid(bullet_cam_node):
		bullet_cam_node.queue_free()
	bullet_cam_node = null
	if player != null and player.camera != null:
		player.camera.current = true
	if squad != null:
		squad.reset()

	wave = clampi(start_wave, 1, 50)
	score = 0
	headshots = 0
	combo = 0
	combo_timer = 0.0
	wave_cooldown = 0.0
	bt_blend = 0.0
	kill_cam_timer = 0.0
	choose_weapon_active = false
	if is_instance_valid(final_kill_cam):
		final_kill_cam.queue_free()
	final_kill_cam = null
	final_kill_target = null
	_replay_buf.clear()
	_final_replay_frames.clear()
	flow_phase = 0
	flow_timer = 0.0
	if hud != null:
		hud.set_fade(0.0)
	total_kills = 0
	wave_kills = 0
	wave_headshots = 0
	wave_best_combo = 0
	wave_start_ms = Time.get_ticks_msec()
	destruction_points = 0.0
	lights_broken = 0
	emergency_mode = false
	for l in lobby_lights:
		if is_instance_valid(l):
			l.light_color = Color(0.88, 1.0, 0.94)
			l.light_energy = 4.2
	for p in pillars:
		if is_instance_valid(p):
			p.reset()
	for dl in destructible_lights:
		if is_instance_valid(dl):
			dl.reset()
	is_game_over = false
	is_paused = false
	is_running = true

	if current_level == "spiral":
		spiral_phase = 1
		player.global_position = Vector3(15.5, 0.9, -2.2)
		player.cam_yaw = 0.0
		player.rotation.y = 0.0
		player.cam_pitch = -0.05
		player.spiral_unlocked_floor = 1
		if game_mode == "all_guns":
			player.spiral_unlocked_count = player.SPIRAL_UNLOCK_QUEUE.size()
			player.select_weapon("pistols")
			show_banner("ALL GUNS — SPIRAL TOWER (ALL 33 WEAPONS UNLOCKED!)", Color(0.28, 1.0, 0.72))
		else:
			player.spiral_unlocked_count = 4
			player.select_weapon("dualswords")
			show_banner("LEVEL SPIRAL — PHASE 1 / 30 (50 ENEMIES, 5 PER FLOOR)!", Color(0.28, 1.0, 0.72))
	else:
		player.global_position = _get_player_spawn_pos(current_level)
		player.cam_yaw = 0.0
		player.rotation.y = 0.0
		player.cam_pitch = -0.1
		if game_mode == "all_guns":
			player.spiral_unlocked_count = player.SPIRAL_UNLOCK_QUEUE.size()
	player.velocity = Vector3.ZERO
	player.cam_roll = 0.0
	player.shootdodge_timer = 0.0
	player.slide_timer = 0.0
	player.roll_timer = 0.0
	player.shield_dash_timer = 0.0
	player.fire_cooldown = 0.0
	player.gunfu_cooldown = 0.0
	player.throw_cooldown = 0.0
	player.pending_throw_timer = 0.0
	player.pending_throw_cb = Callable()
	player.shuriken_burst_left = 0
	player.bow_drawing = false
	player.bow_draw_time = 0.0
	player.weapon_ammo_cache.clear()
	player.wall_running = false
	player.wall_kick_lock = 0.0
	player.jumps_left = 2
	player.zip_active = false
	player.zip_phase = 0
	if player.zip_cable_mesh != null:
		player.zip_cable_mesh.visible = false
	# Clean up death ragdoll & stop death OneShot animation so fast restart NEVER spawns lying on the floor!
	if is_instance_valid(player.player_ragdoll):
		player.player_ragdoll.queue_free()
	player.player_ragdoll = null
	player.cancel_action_anim()
	if player.rig_root != null:
		player.rig_root.visible = true
		player.rig_root.position = Vector3.ZERO
		player.rig_root.rotation = Vector3.ZERO
		player.rig_root.scale = Vector3.ONE
	player.current_anim_state = "walk"
	player.current_blend_pos = Vector2.ZERO
	if player.anim_tree != null and player.anim_tree.active:
		player.anim_tree.set("parameters/state/transition_request", "walk")
		player.anim_tree.set("parameters/movement_blend/blend_position", Vector2.ZERO)
		player.anim_tree.set("parameters/strafe_blend/blend_position", Vector2.ZERO)
	player.hp = player.max_hp
	if game_mode != "thor_experience":
		Player.pending_player_model_path = ""
		if player.has_method("apply_mode_model"):
			player.apply_mode_model("")
	if game_mode == "schwarz_experience" or game_mode == "schwarz_progress":
		var is_prog := (game_mode == "schwarz_progress")
		reload_speed_mult = 1.0
		set_gravity_scale(1.0)
		base_time_scale = 0.8
		destruction_mult = 1.0
		player.infinite_bt = false
		player.max_bullet_time = 10.0
		player.bullet_time = 10.0
		player.grenades = 1
		player.rockets = 0
		player.zip_charges_left = 5
		player.exp_pistol_reserve_mags = 0
		player.weapon_ammo_cache.clear()
		player.weapon_reserve_cache.clear()
		player.reload_timer = 0.0
		player.biomass = 0.0
		player.painkillers = 2
		if is_prog:
			var saved_u := _load_schwarz_progress()
			player.exp_unlocked_weapons = saved_u
			# Pick the highest / last-unlocked weapon from SCHWARZ_EXPERIENCE_LADDER
			var start_w := "silenced_pistol"
			var start_idx := 0
			for li in range(SCHWARZ_EXPERIENCE_LADDER.size()):
				var lw: String = str(SCHWARZ_EXPERIENCE_LADDER[li])
				if lw in saved_u:
					start_w = lw
					start_idx = li
			# Give 1 loaded mag + 2 reserve mags for all unlocked firearms below (and 1 mag loaded for start_w)
			for li in range(start_idx + 1):
				var lw: String = str(SCHWARZ_EXPERIENCE_LADDER[li])
				if not (lw in saved_u) or lw in ["knife", "bow"]:
					continue
				var lmag: int = int(player.call("get_mag_size", lw))
				if lmag > 0:
					player.weapon_ammo_cache[lw] = lmag
					player.weapon_reserve_cache[lw] = lmag * 2 if li < start_idx else lmag
			player.select_weapon(start_w)
			var smag: int = int(player.call("get_mag_size", start_w))
			if smag > 0:
				player.max_ammo = smag
				player.ammo = smag
			show_banner("SCHWARZ PROGRESS — START: %s · +2 MAGS BELOW" % start_w.to_upper(), Color(0.28, 1.0, 0.72))
		else:
			player.exp_unlocked_weapons = ["melee_fists", "dualswords", "riot_shield", "knife", "silenced_pistol"]
			player.max_ammo = 12
			player.ammo = 12
			player.select_weapon("silenced_pistol")
			player.ammo = 12
			player.weapon_ammo_cache["silenced_pistol"] = 12
			show_banner("SCHWARZ EXPERIENCE — SILENCED (12) · KNIFE ∞ · 10s BT · 1 GRN · 5 ZIP/W", Color(0.28, 1.0, 0.72))
	elif game_mode == "thor_experience":
		# Isolated Thor player model (uses thor_player.glb live; all other modes stay untouched!)
		var desired_thor_model: String = Player.get_model_path_for_mode("thor_experience")
		Player.pending_player_model_path = desired_thor_model
		if player.has_method("apply_mode_model"):
			player.apply_mode_model(desired_thor_model)
		reload_speed_mult = 1.0
		set_gravity_scale(1.0)
		base_time_scale = 0.8
		destruction_mult = 1.0
		player.infinite_bt = unlimited_bt_mode
		player.max_bullet_time = 10.0
		player.bullet_time = 10.0
		player.grenades = 0
		player.rockets = 0
		player.zip_charges_left = 999999 # Infinite zipline!
		player.exp_unlocked_weapons = ["mjolnir"]
		player.weapon_ammo_cache.clear()
		player.weapon_reserve_cache.clear()
		player.reload_timer = 0.0
		player.biomass = 0.0
		player.painkillers = 2
		player.select_weapon("mjolnir")
		if sfx != null:
			sfx.set_music_genre("viking")
		show_banner("THOR EXPERIENCE — ONLY MJÖLNIR · ∞ ZIPLINE" + (" · ∞ BT" if unlimited_bt_mode else ""), Color(0.32, 0.90, 1.0))
	else:
		player.max_bullet_time = 8.0
		player.infinite_bt = unlimited_bt_mode
		if unlimited_bt_mode:
			player.bullet_time = player.max_bullet_time
		player.ammo = player.max_ammo
		player.reload_timer = 0.0
		player.bullet_time = player.max_bullet_time
		player.biomass = 0.0
		player.grenades = 5
		player.rockets = 5
		player.zip_charges_left = 999
		player.painkillers = 2
		player.select_weapon("pistols")

	hud.show_start(false)
	hud.show_pause(false)
	hud.hide_gameover()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	spawn_wave(wave)

func set_paused(p: bool) -> void:
	if not is_running or is_game_over:
		return
	is_paused = p
	hud.show_pause(p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if p else Input.MOUSE_MODE_CAPTURED

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") != OK:
		return
	mouse_sensitivity = float(cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity))
	if game_mode == "schwarz_experience":
		# Preserve Schwarz Experience locked gameplay settings even on F5 reload!
		gravity_scale = 1.0
		base_time_scale = 0.8
		reload_speed_mult = 1.0
		destruction_mult = 1.0
	else:
		gravity_scale = float(cfg.get_value("gameplay", "gravity_scale", gravity_scale))
		base_time_scale = float(cfg.get_value("gameplay", "base_time_scale", base_time_scale))
		reload_speed_mult = clampf(float(cfg.get_value("gameplay", "reload_speed_mult", reload_speed_mult)), 0.5, 2.0)
		if base_time_scale <= 0.0:
			base_time_scale = 0.6 # Always start unfrozen; 0.0 is allowed live for screenshots!
		destruction_mult = float(cfg.get_value("gameplay", "destruction_mult", destruction_mult))
	var want_fs := bool(cfg.get_value("display", "fullscreen", false))
	if want_fs:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("gameplay", "gravity_scale", gravity_scale)
	cfg.set_value("gameplay", "base_time_scale", base_time_scale)
	cfg.set_value("gameplay", "reload_speed_mult", reload_speed_mult)
	cfg.set_value("gameplay", "destruction_mult", destruction_mult)
	cfg.set_value("display", "fullscreen", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
	cfg.save("user://settings.cfg")

func _load_highscore() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://highscore.cfg") == OK:
		best_score = int(cfg.get_value("stats", "best_score", 0))

func _save_highscore() -> void:
	if score > best_score:
		best_score = score
		var cfg := ConfigFile.new()
		cfg.set_value("stats", "best_score", best_score)
		cfg.save("user://highscore.cfg")

func play_sfx(clip_name: String, vol_db: float = -4.0) -> void:
	if sfx != null:
		sfx.play(clip_name, vol_db)

func play_sfx_at(clip_name: String, world_pos: Vector3, base_vol_db: float = -4.0, max_dist: float = 48.0) -> void:
	if sfx == null:
		return
	var ref_pos: Vector3 = player.global_position if player != null else world_pos
	var d: float = ref_pos.distance_to(world_pos)
	if d >= max_dist:
		return
	var t: float = clampf(1.0 - (d / max_dist), 0.0, 1.0)
	var atten_db: float = linear_to_db(maxf(0.06, t * t)) # Near = 0 dB, mid = -12 dB, far = -24 dB
	sfx.play(clip_name, base_vol_db + atten_db)

func trigger_game_over() -> void:
	is_game_over = true
	is_running = false
	_save_highscore()
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_gameover(wave, score, headshots, best_score)

func _load_brain_from_disk(res_path: String) -> RefCounted:
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var src := FileAccess.get_file_as_string(abs_p)
		if src.length() > 10:
			var sc := GDScript.new()
			sc.source_code = src
			if sc.reload() == OK:
				return sc.new()
	var fallback = load(res_path)
	return fallback.new() if fallback != null else null

func reload_ai_arena_brains(open_menu_first: bool = false) -> void:
	for b in arena_blue:
		if is_instance_valid(b):
			b.queue_free()
	for r in arena_red:
		if is_instance_valid(r):
			r.queue_free()
	arena_blue.clear()
	arena_red.clear()
	arena_blue_alive = 20
	arena_red_alive = 20
	arena_match_over = false
	arena_waiting_start = open_menu_first

	var blue_brain := _load_brain_from_disk("res://ai_brains/team_blue.gd")
	var red_brain := _load_brain_from_disk("res://ai_brains/team_red.gd")
	var bot_script: GDScript = load("res://scripts/ArenaBot.gd")
	var bp_script: GDScript = load("res://scripts/BotProfile.gd")
	if arena_blue_profile == null:
		arena_blue_profile = bp_script.call("make_preset", "tactical")
	if arena_red_profile == null:
		arena_red_profile = bp_script.call("make_preset", "rush")
	var tc_script: GDScript = load("res://scripts/TeamConfig.gd")
	if arena_blue_config == null:
		arena_blue_config = tc_script.new()
		arena_blue_config.set("team_name", "BLUE")
		arena_blue_config.set("profile", arena_blue_profile)
		arena_blue_config.set("pick_target_name", "lowest_hp")
		arena_blue_config.set("movement_name", "flank_wide")
		arena_blue_config.set("special_name", "burst_focus")
		arena_blue_config.call("bind_callables")
	if arena_red_config == null:
		arena_red_config = tc_script.new()
		arena_red_config.set("team_name", "RED")
		arena_red_config.set("profile", arena_red_profile)
		arena_red_config.set("pick_target_name", "nearest")
		arena_red_config.set("movement_name", "utility")
		arena_red_config.set("special_name", "heal_pulse")
		arena_red_config.call("bind_callables")
	if arena_ui == null:
		var ui_script: GDScript = load("res://scripts/ArenaControlUI.gd")
		arena_ui = ui_script.new()
		add_child(arena_ui)
		arena_ui.call("setup", self)

	for i in range(20):
		var row := int(i / 5)
		var col := i % 5
		var bz := -18.0 + float(col) * 9.0
		var bx := -34.0 + float(row) * 3.8
		var bb := CharacterBody3D.new()
		bb.set_script(bot_script)
		add_child(bb)
		bb.call("setup", 0, i, self, blue_brain, arena_blue_profile, arena_blue_config)
		bb.position = Vector3(bx, 0.15, bz)
		arena_blue.append(bb)

		var rx := 34.0 - float(row) * 3.8
		var rb := CharacterBody3D.new()
		rb.set_script(bot_script)
		add_child(rb)
		rb.call("setup", 1, i, self, red_brain, arena_red_profile, arena_red_config)
		rb.position = Vector3(rx, 0.15, bz)
		arena_red.append(rb)
	if arena_ui != null:
		arena_ui.visible = true
		arena_ui.call("set_panel_visible", open_menu_first)
	if open_menu_first:
		show_banner("AI ARENA 20v20 — CONFIGURE TEAMS & PRESS START", Color(0.32, 0.92, 1.0))
	else:
		show_banner("AI ARENA: BLUE 20 vs 20 RED — FIGHT!", Color(0.32, 0.92, 1.0))

func start_ai_arena_battle() -> void:
	reload_ai_arena_brains(false)

func on_arena_bot_killed(_team: int) -> void:
	var b_left := 0
	for b in arena_blue:
		if is_instance_valid(b) and not b.get("dead"):
			b_left += 1
	var r_left := 0
	for r in arena_red:
		if is_instance_valid(r) and not r.get("dead"):
			r_left += 1
	arena_blue_alive = b_left
	arena_red_alive = r_left
	if not arena_match_over and (b_left == 0 or r_left == 0):
		arena_match_over = true
		var winner := "BLUE" if r_left == 0 else "RED"
		var col := Color(0.24, 0.72, 1.0) if winner == "BLUE" else Color(1.0, 0.28, 0.24)
		show_banner("%s WINS! (%d vs %d) — PRESS [K] TO REMATCH" % [winner, b_left, r_left], col)
	else:
		show_banner("BLUE %d  vs  %d RED  ([B] Settings)" % [b_left, r_left], Color(0.86, 0.92, 1.0))

func spawn_arena_tracer(from_pos: Vector3, to_pos: Vector3, team: int) -> void:
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.28, 0.78, 1.0, 0.85) if team == 0 else Color(1.0, 0.34, 0.28, 0.85)
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	im.surface_add_vertex(from_pos)
	im.surface_add_vertex(to_pos)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.material_override = mat
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.14)
	tw.tween_callback(mi.queue_free)

func _unhandled_input(event: InputEvent) -> void:
	# Choose Your Weapon overlay after wave transition: Scroll/Arrows cycle, any other key/click starts!
	if choose_weapon_active:
		if event is InputEventMouseButton and event.pressed:
			get_viewport().set_input_as_handled()
			if event.button_index == MOUSE_BUTTON_WHEEL_UP and player != null:
				player._cycle_weapon(-1)
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and player != null:
				player._cycle_weapon(1)
				return
			choose_weapon_active = false
			Engine.time_scale = base_time_scale
			show_banner("WAVE %d — GO!" % wave, Color(0.28, 1.0, 0.72))
			return
		if event is InputEventKey and event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			if event.keycode in [KEY_LEFT, KEY_A] and player != null:
				player._cycle_weapon(-1)
				return
			if event.keycode in [KEY_RIGHT, KEY_D] and player != null:
				player._cycle_weapon(1)
				return
			choose_weapon_active = false
			Engine.time_scale = base_time_scale
			show_banner("WAVE %d — GO!" % wave, Color(0.28, 1.0, 0.72))
			return
		if event is InputEventJoypadButton and event.pressed:
			choose_weapon_active = false
			Engine.time_scale = base_time_scale
			show_banner("WAVE %d — GO!" % wave, Color(0.28, 1.0, 0.72))
			return
		return
	# Allow skipping the 5.0s Final-Kill Replay Cam with any key, mouse click, or button!
	if kill_cam_timer > 0.0 and is_instance_valid(final_kill_cam) and event.is_pressed() and ((event is InputEventKey and not event.echo) or event is InputEventMouseButton or event is InputEventJoypadButton):
		kill_cam_timer = 0.0
		choose_weapon_active = false
		final_kill_cam.queue_free()
		final_kill_cam = null
		final_kill_target = null
		if player != null and player.camera != null and not bullet_cam_active:
			player.camera.current = true
		if flow_phase == 1:
			flow_timer = minf(flow_timer, 0.1)
		return
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_START:
			if hud != null and hud.weapon_wheel != null and hud.weapon_wheel.is_open:
				hud.weapon_wheel.close_wheel(false)
				return
			if is_running and not is_game_over:
				set_paused(not is_paused)
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F5:
			Engine.time_scale = 1.0
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_tree().reload_current_scene()
			return
		if event.keycode == KEY_F9:
			var lines: Array[String] = []
			lines.append("DUMP map=%s wave=%d player=%s" % [current_level, wave, str(player.global_position if player != null else Vector3.ZERO)])
			for i in range(enemies.size()):
				var en = enemies[i]
				if is_instance_valid(en):
					var rv: bool = en.rig_root.visible if ("rig_root" in en and en.rig_root != null) else false
					var ln := "E#%02d type=%s pos=%s hp=%.1f dying=%s vis=%s rig_vis=%s" % [i, str(en.enemy_type), str(en.global_position), float(en.hp), str(en.dying), str(en.visible), str(rv)]
					lines.append(ln)
					print(ln)
			var f := FileAccess.open("res://enemy_dump.txt", FileAccess.WRITE)
			if f != null:
				f.store_string("\n".join(lines) + "\n")
				f.close()
			show_banner("ENEMY DUMP SAVED [F9] -> enemy_dump.txt", Color(0.28, 1.0, 0.72))
			return
		if event.keycode == KEY_K and current_level == "ai_arena":
			reload_ai_arena_brains()
			return
		if event.keycode == KEY_B and current_level == "ai_arena" and arena_ui != null:
			arena_ui.call("toggle_open")
			return
		if event.keycode == KEY_ESCAPE:
			if hud != null and hud.weapon_wheel != null and hud.weapon_wheel.is_open:
				hud.weapon_wheel.close_wheel(false)
				return
			if is_running and not is_game_over and flow_phase == 0:
				set_paused(not is_paused)
		elif event.keycode == KEY_F3:
			if hud != null:
				hud.toggle_debug()
		elif event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed):
			var cur_mode := DisplayServer.window_get_mode()
			if cur_mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			save_settings()

const MAX_ENEMIES: int = 40 # Sweet-spot cap (overflow auto-upgrades enemies to LVL 2!)

func is_high_enemy_load() -> bool:
	var alive := 0
	for en in enemies:
		if is_instance_valid(en) and not en.dying:
			alive += 1
			if alive >= 20:
				return true
	return false

const MONSTER_TEST_MODELS := [
	"res://assets/models/killers/Character_Killer.fbx",
	"res://assets/models/killers/Character_Killer_01.fbx",
	"res://assets/models/killers/Character_Killer_02.fbx",
	"res://assets/models/killers/Character_Killer_03.fbx",
	"res://assets/models/killers/Character_Killer_04.fbx",
	"res://assets/models/killers/Character_Killer_05.fbx",
	"res://assets/models/killers/Character_Killer_06.fbx",
	"res://assets/models/killers/Character_Killer_07.fbx",
	"res://assets/models/killers/Character_Monster.fbx",
	"res://assets/models/killers/Character_Monster_01.fbx",
	"res://assets/models/killers/Character_Monster_02.fbx",
	"res://assets/models/killers/Character_Monster_03.fbx",
	"res://assets/models/killers/Character_Monster_04.fbx",
	"res://assets/models/killers/Character_Monster_05.fbx",
]

func _build_monster_test_level() -> void:
	# Roadmap 1.6: Polished Monster-Test showcase arena (darker floor contrast, cover blocks, ceiling + radar label)
	var floor_m := StandardMaterial3D.new()
	floor_m.albedo_color = Color(0.11, 0.12, 0.14)
	floor_m.roughness = 0.72
	var wall_m := StandardMaterial3D.new()
	wall_m.albedo_color = Color(0.18, 0.20, 0.24)
	wall_m.roughness = 0.78
	var cover_m := StandardMaterial3D.new()
	cover_m.albedo_color = Color(0.24, 0.27, 0.31)
	cover_m.roughness = 0.65
	var strip_m := StandardMaterial3D.new()
	strip_m.albedo_color = Color(0.16, 0.78, 0.62)
	strip_m.emission_enabled = true
	strip_m.emission = Color(0.16, 0.78, 0.62)
	strip_m.emission_energy_multiplier = 0.85

	_add_static_box(Vector3(0.0, -1.0, 0.0), Vector3(52.0, 2.0, 52.0), floor_m)
	_add_static_box(Vector3(0.0, 10.5, 0.0), Vector3(52.0, 1.0, 52.0), wall_m) # Ceiling
	_add_static_box(Vector3(-26.0, 5.0, 0.0), Vector3(1.5, 10.0, 52.0), wall_m)
	_add_static_box(Vector3(26.0, 5.0, 0.0), Vector3(1.5, 10.0, 52.0), wall_m)
	_add_static_box(Vector3(0.0, 5.0, -26.0), Vector3(52.0, 10.0, 1.5), wall_m)
	_add_static_box(Vector3(0.0, 5.0, 26.0), Vector3(52.0, 10.0, 1.5), wall_m)
	# Subtle lane strip markers & 3 tactical cover blocks for testing shooting/melee
	for lx in [-10.0, 0.0, 10.0]:
		_add_static_box(Vector3(lx, 0.01, -4.0), Vector3(0.18, 0.02, 24.0), strip_m)
	for cpos in [Vector3(-9.5, 0.75, 5.5), Vector3(0.0, 0.75, 4.0), Vector3(9.5, 0.75, 5.5)]:
		_add_static_box(cpos, Vector3(3.2, 1.5, 1.4), cover_m)

	# Balanced studio lights so every skin texture & silhouette reads clearly against dark floor
	for lx in [-12.0, 0.0, 12.0]:
		for lz in [-10.0, 8.0]:
			var ol := OmniLight3D.new()
			ol.position = Vector3(lx, 8.8, lz)
			ol.light_color = Color(0.95, 0.97, 1.0)
			ol.light_energy = 7.5
			ol.omni_range = 34.0
			level_root.add_child(ol)
	if world_env != null:
		world_env.ambient_light_color = Color(0.68, 0.72, 0.78)
		world_env.ambient_light_energy = 0.78
		world_env.fog_enabled = false
		world_env.volumetric_fog_enabled = false

func _build_melee_test_level() -> void:
	# Compact bright 24x24x8m Melee Test room with 10 stationary enemies!
	var floor_m := StandardMaterial3D.new()
	floor_m.albedo_color = Color(0.16, 0.17, 0.20)
	floor_m.roughness = 0.68
	var wall_m := StandardMaterial3D.new()
	wall_m.albedo_color = Color(0.24, 0.26, 0.30)
	wall_m.roughness = 0.76
	var line_m := StandardMaterial3D.new()
	line_m.albedo_color = Color(0.24, 0.88, 0.96)
	line_m.emission_enabled = true
	line_m.emission = Color(0.24, 0.88, 0.96)
	line_m.emission_energy_multiplier = 0.9

	_add_static_box(Vector3(0.0, -1.0, 0.0), Vector3(24.0, 2.0, 24.0), floor_m)
	_add_static_box(Vector3(0.0, 8.5, 0.0), Vector3(24.0, 1.0, 24.0), wall_m)
	_add_static_box(Vector3(-12.0, 4.0, 0.0), Vector3(1.0, 8.0, 24.0), wall_m)
	_add_static_box(Vector3(12.0, 4.0, 0.0), Vector3(1.0, 8.0, 24.0), wall_m)
	_add_static_box(Vector3(0.0, 4.0, -12.0), Vector3(24.0, 8.0, 1.0), wall_m)
	_add_static_box(Vector3(0.0, 4.0, 12.0), Vector3(24.0, 8.0, 1.0), wall_m)
	# Distance grid markers at 2m, 4m, 7m, 10m in front of player spawn (z=5.5)
	for gz in [3.5, 1.5, -1.5, -4.5]:
		_add_static_box(Vector3(0.0, 0.01, gz), Vector3(14.0, 0.02, 0.08), line_m, false)
	for lx in [-6.0, 0.0, 6.0]:
		var ol := OmniLight3D.new()
		ol.position = Vector3(lx, 6.8, 0.0)
		ol.light_color = Color(0.96, 0.98, 1.0)
		ol.light_energy = 8.5
		ol.omni_range = 28.0
		level_root.add_child(ol)
	if world_env != null:
		world_env.ambient_light_color = Color(0.76, 0.80, 0.86)
		world_env.ambient_light_energy = 0.90
		world_env.fog_enabled = false
		world_env.volumetric_fog_enabled = false

func spawn_wave(w: int) -> void:
	if current_level == "melee_test":
		# 10 stationary target dummies in 2 crisp rows of 5 (do not move or shoot!)
		for i in range(10):
			var col := i % 5
			var row := int(i / 5)
			var gx := (float(col) - 2.0) * 2.2
			var gz := -0.5 - float(row) * 3.0
			var e := Enemy.new()
			add_child(e)
			e.setup("trooper", 1, self, player)
			e.max_hp = 240.0
			e.hp = 240.0
			e.global_position = Vector3(gx, 0.05, gz)
			e.rotation.y = PI
			e.fire_timer = 999999.0
			e.stun_timer = 999999.0
			enemies.append(e)
		show_banner("MELEE TEST — 10 STATIONARY DUMMIES (240 HP)", Color(0.28, 0.92, 1.0))
		return
	if current_level == "monster_test":
		# Showcase: spawn 1 of each of the 14 Killer & Monster skins!
		# Killers = armed shooters; Monsters = melee rushers (Roadmap 1.3)
		for i in range(MONSTER_TEST_MODELS.size()):
			var col := i % 7
			var row := int(i / 7)
			var gx := (float(col) - 3.0) * 4.2
			var gz := -6.0 - float(row) * 5.2
			var e := Enemy.new()
			var mpath: String = MONSTER_TEST_MODELS[i]
			e.custom_model_path = mpath
			add_child(e)
			var etype := "monster_rusher" if mpath.contains("Monster") else "trooper"
			e.setup(etype, w, self, player)
			e.global_position = Vector3(gx, 0.1, gz)
			enemies.append(e)
		show_banner("MONSTER-TEST: ALL 14 NEW SKINS", Color(0.28, 1.0, 0.72))
		return
	if current_level == "ai_arena":
		reload_ai_arena_brains(true) # Open Bot Settings menu first; battle begins on START!
		return
	wave_kills = 0
	wave_headshots = 0
	wave_best_combo = 0
	wave_start_ms = Time.get_ticks_msec()
	# Schwarz Experience per-wave rules: full HP restore, 10s BT refill per wave, reset 5 zipline charges, remove Dual Swords from Wave 2+!
	if (game_mode == "schwarz_experience" or game_mode == "schwarz_progress") and player != null and w >= 2:
		player.hp = player.max_hp
		player.max_bullet_time = 10.0
		player.bullet_time = 10.0
		player.zip_charges_left = 5
		player.exp_unlocked_weapons.erase("dualswords")
		if player.weapon == "dualswords":
			var fallback_w: String = "melee_fists"
			for cand in player.exp_unlocked_weapons:
				if cand != "dualswords":
					fallback_w = cand
					break
			player.select_weapon(fallback_w)
		show_banner("WAVE %d — FULL HP · ZIP 5/5 · DUAL SWORDS REMOVED" % w, Color(0.98, 0.84, 0.25))
	# SPIRAL INTRO PHASE: 40 Level-1 enemies waiting on top of the skyscraper roof!
	if current_level == "spiral" and spiral_phase == 0:
		for i in range(40):
			var e := Enemy.new()
			add_child(e)
			e.setup("trooper", 1, self, player)
			e.apply_floor_tier(1)
			e.max_hp = 45.0 # Fast, punchy rooftop intro combat!
			e.hp = 45.0
			var gx: float = -14.0 + float(i % 8) * 4.0
			var gz: float = 53.0 + float(int(i / 8)) * 4.8
			e.global_position = Vector3(gx, 32.5, gz)
			enemies.append(e)
		return

	# SPIRAL PHASE 1..30: 10 floors x 5 enemies per floor = 50 enemies (+10% HP scaling per phase!)
	if current_level == "spiral" and spiral_phase >= 1:
		var phase_hp_mult: float = 1.0 + float(spiral_phase - 1) * 0.10
		var phase_cd_mult: float = maxf(0.55, 1.0 - float(spiral_phase - 1) * 0.015)
		for fl in range(10):
			var tier: int = fl + 1
			for j in range(5):
				# Keep Etage 1 enemies strictly AHEAD of the player start lip (never behind/below!)
				var su: float = clampf((0.55 + float(j) * 0.11) / 10.0, 0.055, 0.105) if fl == 0 else clampf((float(fl) + 0.22 + float(j) * 0.15) / 10.0, 0.055, 0.985)
				var sang: float = -su * 5.0 * TAU # Reversed spiral direction (right-shoulder peek!)
				var sr: float = 15.5 # Spawn ONLY on the spiral ramp deck, never on exterior balconies!
				var e := Enemy.new()
				add_child(e)
				var etype: String = "super_heavy" if (fl == 9 and j == 4) else (
					"shield_breacher" if (tier >= 3 and j == 2) else (
					"katana_ninja" if (tier >= 2 and j == 1) else (
					"shotgun_flanker" if (tier >= 3 and j == 0) else (
					"heavy" if (tier >= 7 and j == 3) else "trooper"))))
				e.setup(etype, w, self, player)
				e.apply_floor_tier(tier)
				e.max_hp *= phase_hp_mult
				e.hp = e.max_hp
				e.fire_timer *= phase_cd_mult
				if fl == 9 and j == 4:
					e.global_position = Vector3(0.0, 50.6, 0.0) # Helipad Boss
				else:
					e.global_position = Vector3(cos(sang) * sr, su * 50.0 + 0.65, sin(sang) * sr)
				enemies.append(e)
		# Add 2 Assault Giants (1.5x scale, 3-round AR burst) mid-tower!
		for sdi in range(2):
			var sd := Enemy.new()
			add_child(sd)
			sd.setup("assault_giant", w, self, player)
			var sdu := 0.35 + float(sdi) * 0.40
			var sdang := -sdu * 5.0 * TAU
			sd.global_position = Vector3(cos(sdang) * 15.5, sdu * 50.0 + 0.5, sin(sdang) * 15.5)
			enemies.append(sd)
		show_banner("SPIRAL PHASE %d / 30 — 50 ENEMIES (5 PER FLOOR)!" % spiral_phase, Color(0.98, 0.78, 0.22))
		return

	var cap_max: int = MAX_ENEMIES
	# Smooth 1-30 difficulty ramp (old brutal Wave 5 intensity now lands around Wave 30!)
	var raw_count := int(round(6.0 + float(w) * 1.45)) # W1=7, W5=13, W10=21, W20=35, W30=50, W38+=60 cap
	var raw_super_heavy: int = int((w - 10) / 5) if w >= 15 else 0 # First Super Heavy at W15
	var raw_drones: int = int((w - 15) / 5) if w >= 20 else 0 # First Drones at W20
	var drone_count: int = mini(raw_drones, cap_max)
	var super_heavy_count: int = mini(raw_super_heavy, maxi(0, cap_max - drone_count))
	var count: int = mini(raw_count, maxi(0, cap_max - super_heavy_count - drone_count))
	var overflow: int = maxi(0, (raw_count + raw_super_heavy + raw_drones) - cap_max)
	var lvl2_count: int = mini(overflow, count)
	if drone_count > 0:
		show_banner("WAVE %d — %d× ASSAULT GIANT, %d× SUPER HEAVY!" % [w, drone_count, super_heavy_count], Color(0.85, 0.28, 1.0))
	elif lvl2_count > 0:
		show_banner("WAVE %d — %d ENEMIES (%d× LVL 2, %d× SUPER HEAVY)!" % [w, count + super_heavy_count, lvl2_count, super_heavy_count], Color(1.0, 0.72, 0.16))
	elif super_heavy_count > 0:
		show_banner("WAVE %d — +%d SUPER HEAVY!" % [w, super_heavy_count], Color(1.0, 0.28, 0.22))
	else:
		show_banner("WAVE %d — HOSTILES DETECTED" % w, Color(0.22, 0.74, 0.97))
	for i in count:
		var slot: int = i % 5
		var etype := "super_heavy" if (w >= 25 and i == count - 1) else (
			"shield_breacher" if (w >= 12 and slot == 2) else (
			"katana_ninja" if (w >= 4 and slot == 1) else (
			"shotgun_flanker" if (w >= 8 and slot == 0) else (
			"heavy" if (w >= 16 and slot == 3) else "trooper"))))
		var monster_chance: float = 0.45 if current_level in ["cave", "cellar", "subway", "disco"] else 0.22
		if etype == "trooper" and randf() < monster_chance:
			etype = "monster_rusher"
		var e := Enemy.new()
		add_child(e)
		e.setup(etype, w, self, player)
		var base_lvl_bonus: int = overflow / maxi(1, count)
		var rem_lvl_bonus: int = overflow % maxi(1, count)
		var bonus_lvls: int = base_lvl_bonus + (1 if i < rem_lvl_bonus else 0)
		for _lv in range(bonus_lvls):
			e.promote_to_level2() # Every overflow enemy beyond MAX_ENEMIES (40) adds +1 level!
		var sb_spec: Dictionary = _get_side_balcony_specs(current_level)
		var on_balcony := (not sb_spec.is_empty() and w >= 2 and i % 4 == 2)
		var lane_x := (-10.0 if i % 2 == 0 else 10.0)
		var sz := -30.0 + float(i % 6) * 10.5
		var sy := 0.1
		if on_balcony:
			# Dynamic side-balcony spawn (single source of truth, safe north/mid half to prevent spawn traps!)
			var sb_bx: float = float(sb_spec["bx"])
			var sb_zn: float = float(sb_spec["zn"])
			var sb_max_z: float = -6.0 if current_level == "disco" else 4.0
			lane_x = -sb_bx if (i % 8 == 2) else sb_bx
			sz = lerpf(sb_zn + 4.0, sb_max_z, float((i / 4) % 5) / 4.0)
			sy = float(sb_spec["y"]) + 0.15
		if current_level == "spiral":
			var su: float = clampf((float(i) + 1.0) / float(maxi(1, count + 2)), 0.06, 0.96)
			var sang: float = su * 5.0 * TAU
			var tier: int = clampi(int(su * 10.0) + 1, 1, 10)
			e.apply_floor_tier(tier)
			# Every 4th enemy on floors 4+ acts as an exterior balcony outpost guarding the facade/ziplines!
			var is_outpost: bool = (tier >= 4 and i % 4 == 0)
			var sr: float = 23.2 if is_outpost else 15.5
			e.global_position = Vector3(cos(sang) * sr, su * 50.0 + 0.45, sin(sang) * sr)
		elif current_level == "dust2":
			# Spread 2x enemies across all 3 Dust 2 lanes + north balcony row!
			if i % 6 == 5:
				var bi_d := _get_north_balcony_info("dust2")
				var bx_d: float = clampf(-28.0 + float((i / 6) % 10) * 6.2, -31.0, 31.0)
				e.global_position = _ensure_safe_spawn(Vector3(bx_d, float(bi_d["y"]) + 0.15, float(bi_d["z"])))
			else:
				var d_lane: int = i % 3
				var dx_d: float = -26.0 + float((i % 6) - 2) * 2.4 if d_lane == 0 else (0.0 + float((i % 5) - 2) * 2.2 if d_lane == 1 else 25.0 + float((i % 6) - 2) * 2.4)
				var dz_d: float = -26.0 + float((i / 3) % 5) * 4.2 if d_lane != 1 else -18.0 + float((i / 3) % 5) * 5.0
				e.global_position = Vector3(dx_d, 2.0 if d_lane != 1 else 0.3, dz_d)
		elif i % 6 == 5:
			# Spawn a dedicated firing line along the 5m-high, 4m-deep north enemy balcony!
			var bi := _get_north_balcony_info(current_level)
			var bw_span: float = float(bi["w"]) * 0.82
			var b_slot: int = (i / 6) % 8
			var bx: float = -bw_span * 0.5 + (float(b_slot) / 7.0) * bw_span
			e.global_position = _ensure_safe_spawn(Vector3(bx, float(bi["y"]) + 0.15, float(bi["z"])))
		else:
			if on_balcony:
				e.global_position = _ensure_safe_spawn(Vector3(lane_x, sy, sz))
			else:
				e.global_position = _ensure_safe_spawn(Vector3(lane_x * MAP_SCALE_X, 0.1, sz * MAP_SCALE_Z))
		enemies.append(e)

	# Spawn Super Heavy (220 HP) reinforcements (1 at wave 5, 2 at wave 10, 3 at wave 15, ...)
	for ri in super_heavy_count:
		var sh := Enemy.new()
		add_child(sh)
		sh.setup("super_heavy", w, self, player)
		if overflow > count + ri:
			sh.promote_to_level2()
		var rx := -12.0 + float(ri % 5) * 6.0
		var rz := -26.0 - float(int(ri / 5)) * 7.0
		if current_level == "spiral":
			var rsu: float = clampf(0.35 + float(ri) * 0.15, 0.25, 0.96)
			var rsang: float = rsu * 5.0 * TAU
			sh.apply_floor_tier(clampi(int(rsu * 10.0) + 1, 1, 10))
			sh.global_position = Vector3(cos(rsang) * 15.5, rsu * 50.0 + 0.45, sin(rsang) * 15.5)
		else:
			sh.global_position = _ensure_safe_spawn(Vector3(rx * MAP_SCALE_X, 0.1, rz * MAP_SCALE_Z))
		enemies.append(sh)

	# Spawn 1.5x Assault Giants (3-round burst AR, replaces Support Drones!)
	var sd_count: int = 2 if w >= 6 else (1 if w >= 3 else 0)
	for sdi in range(sd_count):
		var sd := Enemy.new()
		add_child(sd)
		sd.setup("assault_giant", w, self, player)
		var sdx := (-10.0 if sdi == 0 else 10.0) * MAP_SCALE_X
		var sdz := (-18.0 - float(sdi) * 10.0) * MAP_SCALE_Z
		sd.global_position = _ensure_safe_spawn(Vector3(sdx, 0.2, sdz))
		enemies.append(sd)

	# Spawn Elite 1.5x Assault Giants from Wave 20+ (replaces Level-3 Drones!)
	for di in drone_count:
		var dr := Enemy.new()
		add_child(dr)
		dr.setup("assault_giant", w, self, player)
		dr.promote_to_level3()
		var dx := -16.0 + float(di % 5) * 8.0
		var dz := -22.0 - float(int(di / 5)) * 8.0
		if current_level == "spiral":
			var dsu: float = clampf(0.4 + float(di) * 0.18, 0.25, 0.96)
			var dsang: float = dsu * 5.0 * TAU
			dr.apply_floor_tier(clampi(int(dsu * 10.0) + 1, 1, 10))
			dr.global_position = Vector3(cos(dsang) * 15.5, dsu * 50.0 + 0.5, sin(dsang) * 15.5)
		else:
			dr.global_position = _ensure_safe_spawn(Vector3(dx * MAP_SCALE_X, 0.2, dz * MAP_SCALE_Z))
		enemies.append(dr)

	# Roof Helipad Mini-Boss / Boss (Floor 10) on Spiral Tower!
	if current_level == "spiral":
		var boss := Enemy.new()
		add_child(boss)
		boss.setup("super_heavy", w, self, player)
		boss.apply_floor_tier(10)
		boss.global_position = Vector3(0.0, 50.6, 0.0)
		enemies.append(boss)

	# Schwarz Experience wave X rule (starts cleanly at Wave 2+ so Wave 1 ALWAYS spawns with exact 24 pistols!):
	# Example: Wave 11 -> +2 magazines for #12 (sniper) down to #1 (silenced_pistol).
	if (game_mode == "schwarz_experience" or game_mode == "schwarz_progress") and player != null and w >= 2:
		var max_idx: int = mini(w + 1, SCHWARZ_EXPERIENCE_LADDER.size()) # 1-indexed count -> 0..max_idx-1
		for li in range(max_idx):
			var lw: String = str(SCHWARZ_EXPERIENCE_LADDER[li])
			if not (lw in player.exp_unlocked_weapons):
				player.exp_unlocked_weapons.append(lw)
			if lw in ["knife", "bow"]:
				continue # Endless!
			var lmag: int = int(player.call("get_mag_size", lw))
			var add_ammo: int = lmag * 2
			if not player.weapon_ammo_cache.has(lw):
				# Newly unlocked weapon: 1 mag loaded + 1 mag in reserve (2x mag total, ammo <= max_ammo!)
				player.weapon_ammo_cache[lw] = lmag
				player.weapon_reserve_cache[lw] = lmag
				if player.weapon == lw:
					player.ammo = lmag
			else:
				# Existing weapon: keep loaded mag clean (<= max_ammo) and add +2 full mags to RESERVE!
				player.weapon_reserve_cache[lw] = int(player.weapon_reserve_cache.get(lw, 0)) + add_ammo
		var unlocked_name: String = str(SCHWARZ_EXPERIENCE_LADDER[max_idx - 1]).to_upper()
		if game_mode == "schwarz_progress":
			_save_schwarz_progress(player.exp_unlocked_weapons)
		show_banner("WAVE %d — FULL HP · ZIP 5/5 · +2 MAGS UP TO %s" % [w, unlocked_name], Color(0.98, 0.84, 0.25))

	# Snap all Alpine Valley wave enemies onto solid dry terrain across the full valley (no boulder/river/overlap stacking!)
	if current_level == "alpine":
		var av := level_root.get_node_or_null("AlpineValleyMap") if level_root != null else null
		if av != null and av.has_method("find_safe_spawn"):
			var used_spawns: Array = []
			var cols := 10
			var total_e := maxi(1, enemies.size())
			var rows := maxi(1, int(ceil(float(total_e) / float(cols))))
			for ei in range(enemies.size()):
				var en := enemies[ei] as Node3D
				if en == null or not is_instance_valid(en):
					continue
				if "dying" in en and bool(en.dying):
					continue
				var c := ei % cols
				var r := int(ei / cols)
				var u_x := (float(c) + 0.5) / float(cols)
				var u_z := (float(r) + 0.5) / float(rows)
				var ex := lerpf(-16.5, 16.5, u_x) + randf_range(-0.9, 0.9)
				var ez := lerpf(-24.0, 10.0, u_z) + randf_range(-0.9, 0.9)
				var sp: Vector3 = av.call("find_safe_spawn", ex, ez, used_spawns)
				used_spawns.append(sp)
				en.global_position = sp
				if "velocity" in en:
					en.velocity = Vector3.ZERO

func set_gravity_scale(v: float) -> void:
	gravity_scale = v
	# Sync Jolt Physics world gravity so ragdolls, marble debris & projectiles match the slider!
	var space_rid := get_world_3d().space
	PhysicsServer3D.area_set_param(space_rid, PhysicsServer3D.AREA_PARAM_GRAVITY, 9.8 * v)

const MAX_ACTIVE_NAILS := 80
const MAX_ACTIVE_BULLETS := 160
const MAX_SIMULTANEOUS_SHOOTERS := 4
const TRACER_POOL_SIZE := 32
var _active_nails: Array[Node] = []
var _active_bullets: Array[Node] = []
var _fire_tokens: Dictionary = {} # enemy_instance_id -> expire_time_sec
var _tracer_pool: Array[MeshInstance3D] = []
var _tracer_cursor: int = 0

func request_fire_token(shooter: Node) -> bool:
	if shooter == null or not is_instance_valid(shooter):
		return false
	var now: float = Time.get_ticks_msec() * 0.001
	var sid: int = shooter.get_instance_id()
	# Clean expired tokens
	var expired: Array[int] = []
	for k in _fire_tokens.keys():
		if float(_fire_tokens[k]) <= now:
			expired.append(int(k))
	for k in expired:
		_fire_tokens.erase(k)
	# Shooter already holds a token -> refresh
	if _fire_tokens.has(sid):
		_fire_tokens[sid] = now + 0.95
		return true
	if _fire_tokens.size() >= MAX_SIMULTANEOUS_SHOOTERS:
		return false
	_fire_tokens[sid] = now + 0.95
	return true

func _ensure_tracer_pool() -> void:
	if not _tracer_pool.is_empty():
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.72, 0.25, 0.92)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.65, 0.18)
	mat.emission_energy_multiplier = 2.4
	for i in range(TRACER_POOL_SIZE):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.032, 0.032, 1.0)
		mi.mesh = bm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_tracer_pool.append(mi)

func _spawn_pooled_tracer(from_p: Vector3, to_p: Vector3) -> void:
	_ensure_tracer_pool()
	var d := to_p - from_p
	var length := d.length()
	if length < 0.08:
		return
	var mi: MeshInstance3D = _tracer_pool[_tracer_cursor]
	_tracer_cursor = (_tracer_cursor + 1) % _tracer_pool.size()
	mi.global_position = from_p + d * 0.5
	mi.look_at(to_p, Vector3.UP if absf(d.normalized().dot(Vector3.UP)) < 0.95 else Vector3.RIGHT)
	mi.scale = Vector3(1.0, 1.0, length)
	mi.visible = true
	get_tree().create_timer(0.075).timeout.connect(func():
		if is_instance_valid(mi):
			mi.visible = false
	)

func _enemy_hitscan_shot(origin: Vector3, dir: Vector3, dmg: float) -> void:
	var n_dir := dir.normalized()
	var end_p := origin + n_dir * 72.0
	var sp := get_world_3d().direct_space_state
	if sp != null:
		# Hits world/dominoes (1|8) and player (2) — enemy bullets NEVER pierce dominoes!
		var q := PhysicsRayQueryParameters3D.create(origin, end_p)
		q.collision_mask = 1 | 2 | 8
		var hit := sp.intersect_ray(q)
		if not hit.is_empty():
			end_p = hit["position"] as Vector3
			var col = hit["collider"]
			if col != null and col.has_method("take_damage"):
				col.take_damage(dmg, false, end_p, n_dir)
			elif col != null and col.has_method("apply_damage"):
				col.apply_damage(dmg)
			else:
				spawn_wall_impact(end_p, hit["normal"] as Vector3)
	_spawn_pooled_tracer(origin, end_p)

func spawn_bullet(origin: Vector3, dir: Vector3, from_player: bool, dmg: float, speed: float, drop: float = 9.8, pierce_walls: bool = false) -> void:
	# Normal enemy shots use zero-alloc pooled hitscan tracers; player/headshot projectiles stay 100% real!
	if not from_player and not pierce_walls:
		_enemy_hitscan_shot(origin, dir, dmg)
		return
	while _active_bullets.size() >= MAX_ACTIVE_BULLETS:
		var old_b = _active_bullets.pop_front()
		if is_instance_valid(old_b):
			old_b.queue_free()
	var p := Projectile.new()
	add_child(p)
	p.gravity_drop = drop
	p.pierce_walls = pierce_walls
	p.setup("bullet", origin, dir * speed, from_player, dmg, self)
	_active_bullets.append(p)

func spawn_rocket(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("rocket", origin, vel, true, 220.0, self)

func spawn_grenade(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("grenade", origin, vel, true, 195.0, self)

func spawn_knife(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("knife", origin, vel, true, 76.0, self) # Balanced: no body 1-hit kill (headshot = instant kill!)

func spawn_boomerang(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("boomerang", origin, vel, true, 78.0, self) # Balanced: no body 1-hit kill (headshot = instant kill!)

func spawn_molotov(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("molotov", origin, vel, true, 0.0, self)

func spawn_nail(origin: Vector3, vel: Vector3, pierce_walls: bool = true) -> void:
	while _active_nails.size() >= MAX_ACTIVE_NAILS:
		var old_n = _active_nails.pop_front()
		if is_instance_valid(old_n):
			old_n.queue_free()
	var p := Projectile.new()
	p.pierce_walls = pierce_walls
	add_child(p)
	p.setup("nail", origin, vel, true, 68.0, self)
	_active_nails.append(p)

func spawn_saw(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("saw", origin, vel, true, 76.0, self)

var active_turrets: Array[Node3D] = []
var active_dominoes: Array[RigidBody3D] = []
var active_cat: Node3D = null
var cat_pointer_on: bool = false
var cat_pointer_dot: MeshInstance3D = null
var cat_pointer_beam: Node3D = null
var paint_splats: Array[Node3D] = []
var paint_stuck_blobs: Array[Dictionary] = []
var _paint_palette := [
	Color(1.0, 0.12, 0.62),  # Neon Magenta
	Color(0.05, 0.88, 1.0),  # Electric Cyan
	Color(0.32, 1.0, 0.18),  # Acid Lime
	Color(1.0, 0.90, 0.08),  # Bright Yellow
	Color(1.0, 0.42, 0.06),  # Vivid Orange
	Color(0.68, 0.22, 1.0),  # Electric Violet
]

func _tint_node_meshes(node: Node, col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.28
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 0.35
		mi.material_override = mat
	for ch in node.get_children():
		_tint_node_meshes(ch, col)

var _paint_splat_tex: ImageTexture = null

func _get_paint_splat_tex() -> ImageTexture:
	if _paint_splat_tex != null:
		return _paint_splat_tex
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var center := Vector2(sz * 0.5, sz * 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# Organic central blob + 10 radial splatter droplets
	var blobs: Array = [[center, 28.0]]
	for _i in range(10):
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(22.0, 46.0)
		var r := rng.randf_range(4.5, 13.5)
		blobs.append([center + Vector2(cos(ang), sin(ang)) * dist, r])
	for y in range(sz):
		for x in range(sz):
			var p := Vector2(x, y)
			var max_a := 0.0
			for b in blobs:
				var d := p.distance_to(b[0])
				var r: float = b[1]
				if d < r:
					var a := clampf((r - d) / 2.2, 0.0, 1.0)
					if a > max_a:
						max_a = a
			if max_a > 0.0:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, max_a))
	_paint_splat_tex = ImageTexture.create_from_image(img)
	return _paint_splat_tex

func _spawn_paint_splat(pos: Vector3, normal: Vector3, col: Color) -> void:
	# Native Godot Decal wraps cleanly onto real 3D geometry (walls, floors, pillars, corners) — NEVER clips or floats!
	var n := normal.normalized()
	var up_b := n
	var ref := Vector3.UP if absf(up_b.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	var right_b := ref.cross(up_b).normalized()
	var fwd_b := up_b.cross(right_b).normalized()

	var tex := _get_paint_splat_tex()
	var decal := Decal.new()
	decal.texture_albedo = tex
	decal.texture_emission = tex
	decal.emission_energy = 0.85
	decal.modulate = Color(col.r, col.g, col.b, 0.96)
	var diam := randf_range(0.75, 1.25)
	decal.size = Vector3(diam, 0.42, diam)
	decal.normal_fade = 0.35
	decal.upper_fade = 0.20
	decal.lower_fade = 0.20

	# Add to scene tree FIRST so global_transform sticks, then spin randomly around surface normal!
	add_child(decal)
	var basis := Basis(right_b, up_b, fwd_b).orthonormalized()
	basis = basis.rotated(up_b, randf() * TAU)
	decal.global_transform = Transform3D(basis, pos)

	paint_splats.append(decal)
	while paint_splats.size() > 220:
		var old_s: Node3D = paint_splats.pop_front()
		if is_instance_valid(old_s):
			old_s.queue_free()

func ensure_cat_for_weapon(active: bool) -> void:
	if not active:
		cat_pointer_on = false
		if cat_pointer_dot != null and is_instance_valid(cat_pointer_dot):
			cat_pointer_dot.visible = false
		if cat_pointer_beam != null and is_instance_valid(cat_pointer_beam):
			cat_pointer_beam.visible = false
		if active_cat != null and is_instance_valid(active_cat):
			active_cat.queue_free()
		active_cat = null
		return
	if active_cat == null or not is_instance_valid(active_cat):
		var cat := Node3D.new()
		cat.name = "LaserCat"
		cat.set_script(load("res://scripts/LaserCat.gd"))
		cat.set("main_ref", self)
		cat.set("player_ref", player)
		var spawn_p := (player.global_position + player.global_transform.basis.x * 1.2) if is_instance_valid(player) else Vector3.ZERO
		cat.position = spawn_p
		add_child(cat)
		active_cat = cat
	if cat_pointer_dot == null or not is_instance_valid(cat_pointer_dot):
		cat_pointer_dot = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.09
		sm.height = 0.18
		cat_pointer_dot.mesh = sm
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = Color(1.0, 0.08, 0.12)
		lm.emission_enabled = true
		lm.emission = Color(1.0, 0.08, 0.12)
		lm.emission_energy_multiplier = 4.0
		cat_pointer_dot.material_override = lm
		cat_pointer_dot.visible = false
		add_child(cat_pointer_dot)
	if cat_pointer_beam == null or not is_instance_valid(cat_pointer_beam):
		# Wrap CylinderMesh rotated 90° around X so local -Z points along the laser beam!
		var beam_root := Node3D.new()
		beam_root.name = "CatPointerBeam"
		var beam_mesh := MeshInstance3D.new()
		beam_mesh.name = "Cyl"
		var bm := CylinderMesh.new()
		bm.top_radius = 0.012
		bm.bottom_radius = 0.012
		bm.height = 1.0
		beam_mesh.mesh = bm
		beam_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bmat.albedo_color = Color(1.0, 0.08, 0.12, 0.78)
		beam_mesh.material_override = bmat
		beam_root.add_child(beam_mesh)
		beam_root.visible = false
		add_child(beam_root)
		cat_pointer_beam = beam_root

func toggle_cat_pointer() -> void:
	ensure_cat_for_weapon(true)
	cat_pointer_on = not cat_pointer_on
	if active_cat != null and is_instance_valid(active_cat):
		active_cat.set("pointer_active", cat_pointer_on)
	if not cat_pointer_on:
		if cat_pointer_dot != null:
			cat_pointer_dot.visible = false
		if cat_pointer_beam != null:
			cat_pointer_beam.visible = false

func update_cat_pointer(from_p: Vector3, aim_p: Vector3) -> void:
	if not cat_pointer_on or active_cat == null or not is_instance_valid(active_cat):
		return
	active_cat.set("pointer_active", true)
	active_cat.set("pointer_target", aim_p)
	if cat_pointer_dot != null and is_instance_valid(cat_pointer_dot):
		cat_pointer_dot.visible = false
	if cat_pointer_beam != null and is_instance_valid(cat_pointer_beam):
		var d := maxf(0.1, from_p.distance_to(aim_p))
		var cyl_n := cat_pointer_beam.get_node_or_null("Cyl") as MeshInstance3D
		if cyl_n != null and cyl_n.mesh is CylinderMesh:
			(cyl_n.mesh as CylinderMesh).height = d
		cat_pointer_beam.visible = true
		cat_pointer_beam.global_position = from_p.lerp(aim_p, 0.5)
		_safe_look_at(cat_pointer_beam, aim_p)

func _find_skeleton_any(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch in node.get_children():
		var found := _find_skeleton_any(ch)
		if found != null:
			return found
	return null

func _splat_enemy_limb(e: Enemy, hit_pos: Vector3, normal: Vector3, col: Color) -> void:
	# Attach a glossy paint splat ONLY to the hit limb/bone (never recolors the whole enemy!)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = col
	pmat.roughness = 0.16
	pmat.emission_enabled = true
	pmat.emission = col
	pmat.emission_energy_multiplier = 0.55

	var blob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	var rad := randf_range(0.11, 0.17)
	sm.radius = rad
	sm.height = rad * 1.15
	sm.radial_segments = 10
	sm.rings = 6
	blob.mesh = sm
	blob.material_override = pmat
	blob.scale = Vector3(1.15, 0.55, 1.15)

	var skel := _find_skeleton_any(e)
	if skel != null and skel.get_bone_count() > 0:
		var best_bone := -1
		var best_d := 999.0
		for bi in range(skel.get_bone_count()):
			var bpos: Vector3 = skel.global_transform * skel.get_bone_global_pose(bi).origin
			var d := bpos.distance_to(hit_pos)
			if d < best_d:
				best_d = d
				best_bone = bi
		if best_bone >= 0:
			var ba := BoneAttachment3D.new()
			ba.bone_name = skel.get_bone_name(best_bone)
			skel.add_child(ba)
			ba.add_child(blob)
			blob.global_position = hit_pos
			paint_stuck_blobs.append({"enemy": e, "node": blob, "ba": ba, "col": col})
			return
	# Fallback if no skeleton found: attach directly to enemy at exact hit offset
	e.add_child(blob)
	blob.global_position = hit_pos + normal * 0.02
	paint_stuck_blobs.append({"enemy": e, "node": blob, "ba": null, "col": col})

func _spawn_paint_explosion_fx(pos: Vector3, col: Color) -> void:
	var fl := OmniLight3D.new()
	fl.light_color = col
	fl.light_energy = 4.2
	fl.omni_range = 6.5
	fl.global_position = pos
	add_child(fl)
	var tw := create_tween()
	tw.tween_property(fl, "light_energy", 0.0, 0.22)
	tw.tween_callback(fl.queue_free)

	# Blood-style environmental PAINT SPLATTER across nearby floor, walls & pillars!
	var sp := get_world_3d().direct_space_state
	if sp != null:
		for _i in range(10):
			var rdir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.9, 0.35), randf_range(-1.0, 1.0)).normalized()
			var q := PhysicsRayQueryParameters3D.create(pos, pos + rdir * 5.8)
			q.collision_mask = 1
			var hit := sp.intersect_ray(q)
			if not hit.is_empty():
				_spawn_paint_splat(hit["position"] as Vector3, hit["normal"] as Vector3, col)

func detonate_paint_blobs() -> void:
	if paint_stuck_blobs.is_empty():
		return
	var popped := 0
	var remaining: Array[Dictionary] = []
	for entry in paint_stuck_blobs:
		var e = entry.get("enemy")
		var blob: Node3D = entry.get("node")
		var ba: Node = entry.get("ba")
		var col: Color = entry.get("col", Color(1.0, 0.12, 0.62))
		var pos: Vector3 = blob.global_position if is_instance_valid(blob) else (e.global_position + Vector3(0, 1.2, 0) if is_instance_valid(e) else Vector3.ZERO)
		if is_instance_valid(blob):
			blob.queue_free()
		if is_instance_valid(ba):
			ba.queue_free()
		if is_instance_valid(e) and not e.dying:
			spawn_shockwave(pos, col, 1.8)
			_spawn_paint_explosion_fx(pos, col)
			e.take_damage(30.0, false, pos, Vector3.UP)
			popped += 1
	paint_stuck_blobs = remaining
	if popped > 0:
		play_sfx("explosion")
		if is_instance_valid(player):
			player.shake = maxf(player.shake, 0.22)

func fire_paintball(origin: Vector3, dir: Vector3) -> void:
	var n_dir := dir.normalized()
	var col: Color = _paint_palette[randi() % _paint_palette.size()]
	play_sfx("claw")

	var ball := Node3D.new()
	ball.name = "Paintball"
	var bmi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.075
	sm.height = 0.15
	sm.radial_segments = 10
	sm.rings = 6
	bmi.mesh = sm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = col
	bmat.roughness = 0.12
	bmat.emission_enabled = true
	bmat.emission = col
	bmat.emission_energy_multiplier = 0.9
	bmi.material_override = bmat
	ball.add_child(bmi)

	ball.set_script(load("res://scripts/Paintball.gd"))
	ball.set("main_ref", self)
	ball.set("vel", n_dir * 80.0)
	ball.set("paint_color", col)
	ball.position = origin + n_dir * 0.12
	add_child(ball)
	ball.set_physics_process(true)

func spawn_domino(cam_pos: Vector3, cam_fwd: Vector3, player_pos: Vector3, player_fwd: Vector3) -> void:
	var f := Vector3(player_fwd.x, 0.0, player_fwd.z).normalized()
	if f.length_squared() < 0.01:
		f = Vector3.FORWARD
	var target_p := player_pos + f * 4.4
	var sp := get_world_3d().direct_space_state
	if sp != null:
		var rq := PhysicsRayQueryParameters3D.create(cam_pos, cam_pos + cam_fwd * 18.0)
		rq.collision_mask = 1
		var rhit := sp.intersect_ray(rq)
		if not rhit.is_empty():
			target_p = rhit["position"] as Vector3
		# Snap cleanly down to floor
		var fq := PhysicsRayQueryParameters3D.create(target_p + Vector3(0.0, 4.0, 0.0), target_p - Vector3(0.0, 8.0, 0.0))
		fq.collision_mask = 1
		var fhit := sp.intersect_ray(fq)
		if not fhit.is_empty():
			target_p = fhit["position"] as Vector3
	var dom := RigidBody3D.new()
	dom.name = "DominoBlock"
	dom.set_script(load("res://scripts/DominoBlock.gd"))
	dom.set("main_ref", self)
	dom.position = target_p + Vector3(0.0, 2.52, 0.0)
	dom.rotation.y = atan2(-f.x, -f.z)
	add_child(dom)
	dom.set_physics_process(true)
	play_sfx("wall_kick")
	active_dominoes.append(dom)
	while active_dominoes.size() > 28:
		var old_d: RigidBody3D = active_dominoes.pop_front()
		if is_instance_valid(old_d):
			old_d.queue_free()

func domino_dash_hit(origin: Vector3, forward: Vector3) -> void:
	var f := Vector3(forward.x, 0.0, forward.z).normalized()
	if f.length_squared() < 0.01:
		f = Vector3.FORWARD
	# Topple any domino right in front of the player's dash!
	for d in active_dominoes:
		if not is_instance_valid(d):
			continue
		var diff := d.global_position - origin
		var dist := Vector2(diff.x, diff.z).length()
		if dist < 5.6 and Vector2(diff.x, diff.z).normalized().dot(Vector2(f.x, f.z)) > 0.15:
			d.sleeping = false
			d.apply_impulse(f * 1350.0, Vector3(0.0, 1.9, 0.0))
			play_sfx("explosion")
	# Also knock enemies in the dash path
	for e in enemies:
		if not is_instance_valid(e) or e.dying:
			continue
		var diff := e.global_position - origin
		var dist := Vector2(diff.x, diff.z).length()
		if dist < 4.5 and Vector2(diff.x, diff.z).normalized().dot(Vector2(f.x, f.z)) > 0.25:
			if e.has_method("take_damage"):
				e.take_damage(160.0, false, e.global_position, f)

func spawn_golden_turret(origin: Vector3, forward: Vector3) -> void:
	var f := Vector3(forward.x, 0.0, forward.z).normalized()
	if f.length_squared() < 0.01:
		f = Vector3.FORWARD
	var drop_p := origin + f * 2.2
	var sp := get_world_3d().direct_space_state
	if sp != null:
		var q := PhysicsRayQueryParameters3D.create(drop_p + Vector3(0.0, 2.0, 0.0), drop_p - Vector3(0.0, 6.0, 0.0))
		q.collision_mask = 1
		var hit := sp.intersect_ray(q)
		if not hit.is_empty():
			drop_p = hit["position"] as Vector3
	var turret := Node3D.new()
	turret.name = "GoldenTurret"
	turret.set_script(load("res://scripts/GoldenTurret.gd"))
	turret.set("main_ref", self)
	turret.position = drop_p
	turret.rotation.y = atan2(-f.x, -f.z)
	add_child(turret)
	turret.set_physics_process(true)
	play_sfx("wall_kick")
	active_turrets.append(turret)
	while active_turrets.size() > 3:
		var old_t: Node3D = active_turrets.pop_front()
		if is_instance_valid(old_t):
			old_t.queue_free()
	# Open WeaponWheel automatically so player picks which weapon to mount onto the Golden Turret!
	if hud != null and "weapon_wheel" in hud and hud.weapon_wheel != null:
		hud.weapon_wheel.pending_turret = turret
		hud.weapon_wheel.open_wheel()

func spawn_sentry_turret(origin: Vector3, forward: Vector3) -> void:
	var f := Vector3(forward.x, 0.0, forward.z).normalized()
	if f.length_squared() < 0.01:
		f = Vector3.FORWARD
	var drop_p := origin + f * 2.2
	var sp := get_world_3d().direct_space_state
	if sp != null:
		var q := PhysicsRayQueryParameters3D.create(drop_p + Vector3(0.0, 2.0, 0.0), drop_p - Vector3(0.0, 6.0, 0.0))
		q.collision_mask = 1
		var hit := sp.intersect_ray(q)
		if not hit.is_empty():
			drop_p = hit["position"] as Vector3
	var turret := Node3D.new()
	turret.name = "SentryTurret"
	turret.set_script(load("res://scripts/SentryTurret.gd"))
	turret.set("main_ref", self)
	turret.position = drop_p
	turret.rotation.y = atan2(-f.x, -f.z)
	add_child(turret)
	turret.set_physics_process(true)
	play_sfx("wall_kick")
	active_turrets.append(turret)
	while active_turrets.size() > 3:
		var old_t: Node3D = active_turrets.pop_front()
		if is_instance_valid(old_t):
			old_t.queue_free()

func spawn_glass_shatter(pos: Vector3, normal: Vector3) -> void:
	var n := normal.normalized()
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.55, 0.92, 0.62, 0.78)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.roughness = 0.05
	smat.metallic = 0.35
	smat.emission_enabled = true
	smat.emission = Color(0.35, 0.85, 0.45)
	smat.emission_energy_multiplier = 0.35
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for _i in range(14):
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.mass = 0.08
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(0.03, 0.11), randf_range(0.008, 0.02), randf_range(0.04, 0.13))
		mi.mesh = bm
		mi.material_override = smat
		rb.add_child(mi)
		var cs := CollisionShape3D.new()
		var shp := BoxShape3D.new()
		shp.size = bm.size
		cs.shape = shp
		rb.add_child(cs)
		rb.position = pos + n * 0.06
		add_child(rb)
		var spread := (n + Vector3(randf_range(-0.85, 0.85), randf_range(0.15, 0.95), randf_range(-0.85, 0.85))).normalized()
		rb.linear_velocity = spread * randf_range(3.5, 9.5)
		rb.angular_velocity = Vector3(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
		get_tree().create_timer(6.5).timeout.connect(func() -> void:
			if is_instance_valid(rb):
				rb.queue_free()
		)

	# Glass shard floor hazard: hurts enemies stepping over the broken glass!
	var hz := Node3D.new()
	hz.name = "GlassHazard"
	hz.set_script(load("res://scripts/GlassHazard.gd"))
	hz.set("main_ref", self)
	hz.position = pos
	add_child(hz)
	hz.set_physics_process(true)

func spawn_glass_bottle(origin: Vector3, vel: Vector3) -> void:
	var b := Node3D.new()
	b.name = "GlassBottle"
	b.set_script(load("res://scripts/GlassBottle.gd"))
	b.set("main_ref", self)
	b.set("vel", vel)
	b.position = origin
	add_child(b)
	b.set_physics_process(true)

func spawn_sticky(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("sticky", origin, vel, true, 210.0, self)

func spawn_proximity_mine(origin: Vector3, vel: Vector3) -> void:
	var mine := Node3D.new()
	mine.name = "ProximityMine"
	mine.global_position = origin

	# Dark flat tactical disc body
	var body_mi := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.24
	disc.bottom_radius = 0.28
	disc.height = 0.08
	disc.radial_segments = 16
	body_mi.mesh = disc
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.14, 0.16, 0.19)
	bmat.metallic = 0.72
	bmat.roughness = 0.34
	body_mi.material_override = bmat
	mine.add_child(body_mi)

	# Blinking red sensor LED on top
	var led_mi := MeshInstance3D.new()
	var led_s := SphereMesh.new()
	led_s.radius = 0.055
	led_s.height = 0.11
	led_mi.mesh = led_s
	led_mi.position = Vector3(0.0, 0.055, 0.0)
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = Color(1.0, 0.12, 0.16)
	lmat.emission_enabled = true
	lmat.emission = Color(1.0, 0.12, 0.16)
	lmat.emission_energy_multiplier = 2.4
	led_mi.material_override = lmat
	mine.add_child(led_mi)

	# Subtle trigger ring shown once armed
	var ring_mi := MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = 3.2
	ring.bottom_radius = 3.2
	ring.height = 0.02
	ring.radial_segments = 28
	ring_mi.mesh = ring
	ring_mi.position = Vector3(0.0, 0.02, 0.0)
	ring_mi.visible = false
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(1.0, 0.15, 0.18, 0.10)
	ring_mi.material_override = rmat
	mine.add_child(ring_mi)

	mine.set_script(load("res://scripts/ProximityMine.gd"))
	mine.set("main_ref", self)
	mine.set("vel", vel)
	mine.set("led_mi", led_mi)
	mine.set("ring_mi", ring_mi)
	mine.position = origin
	add_child(mine)
	mine.set_physics_process(true)

func spawn_shuriken(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("shuriken", origin, vel, true, 48.0, self)

func spawn_flame(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("flame", origin, vel, true, 16.0, self)

func spawn_arrow(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("arrow", origin, vel, true, 74.0, self)

func spawn_attack_dog(origin: Vector3, dir: Vector3, aim_pos: Vector3) -> void:
	if dog_scene == null:
		dog_scene = load("res://assets/models/labrador-retriever.glb") as PackedScene
	var dog := Node3D.new()
	var fdir := Vector3(dir.x, 0.0, dir.z).normalized()
	if fdir.length_squared() < 0.01:
		fdir = Vector3(0, 0, -1)
	dog.position = Vector3(origin.x, 0.0, origin.z) + fdir * 1.6
	add_child(dog)

	if dog_scene != null:
		var model: Node3D = dog_scene.instantiate() as Node3D
		model.scale = Vector3.ONE * 1.35 # Clear, heroic Labrador size!
		model.rotation_degrees.y = 180.0 # Face forward snout-first when running!
		dog.add_child(model)

	# Pick the enemy closest to the player's crosshair aim point, remembering the exact bite height!
	var tgt: Enemy = null
	var best_score := 1e9
	for e in enemies:
		if is_instance_valid(e) and not e.dying:
			var d_aim: float = e.global_position.distance_to(aim_pos)
			if d_aim < best_score:
				best_score = d_aim
				tgt = e
	var bite_h: float = clampf(aim_pos.y - (tgt.global_position.y if tgt != null else 0.0), 0.15, 2.0)

	play_sfx("whistle")
	show_banner("WOOF! ATTACK!", Color(0.95, 0.72, 0.34))
	attack_dogs.append({
		"node": dog,
		"dir": fdir,
		"target": tgt,
		"bite_pos_override": aim_pos,
		"bite_h": bite_h,
		"phase": 0, # 0 = sprinting to enemy, 1 = lunge & bite off struck limb, 2 = run-off
		"phase_t": 0.0,
		"life": 5.5,
		"gallop_t": randf() * TAU
	})

func spawn_land_shark(origin: Vector3, dir: Vector3, sticky_mode: bool = false) -> void:
	# Land Shark Gun: real 10% scale Blahaj model! Red shimmer = biter, green shimmer = sticky!
	var shark := Node3D.new()
	var fdir := Vector3(dir.x, 0.0, dir.z).normalized()
	if fdir.length_squared() < 0.01:
		fdir = Vector3(0, 0, -1)
	shark.position = Vector3(origin.x, 0.0, origin.z) + fdir * 2.2
	add_child(shark)

	if blahaj_mesh == null:
		blahaj_mesh = load("res://assets/models/blahaj/blahaj.res") as Mesh
	if blahaj_tex == null:
		blahaj_tex = load("res://assets/models/blahaj/Blahaj_Texture.png") as Texture2D
		if blahaj_tex == null:
			var bimg := Image.load_from_file(ProjectSettings.globalize_path("res://assets/models/blahaj/Blahaj_Texture.png"))
			if bimg != null and not bimg.is_empty():
				blahaj_tex = ImageTexture.create_from_image(bimg)

	var glow_col := Color(0.18, 1.0, 0.42) if sticky_mode else Color(1.0, 0.14, 0.14)
	var shark_mat := StandardMaterial3D.new()
	if blahaj_tex != null:
		shark_mat.albedo_texture = blahaj_tex
		shark_mat.albedo_color = Color(0.82, 1.0, 0.86) if sticky_mode else Color(1.0, 0.82, 0.82)
	else:
		shark_mat.albedo_color = Color(0.16, 0.52, 0.28) if sticky_mode else Color(0.55, 0.18, 0.18)
	shark_mat.roughness = 0.34
	shark_mat.metallic = 0.18
	shark_mat.rim_enabled = true
	shark_mat.rim = 0.92
	shark_mat.rim_tint = 0.85
	shark_mat.emission_enabled = true
	shark_mat.emission = glow_col
	shark_mat.emission_energy_multiplier = 0.95 if sticky_mode else 0.85

	if blahaj_mesh != null:
		var bmi := MeshInstance3D.new()
		bmi.mesh = blahaj_mesh
		bmi.scale = Vector3.ONE * 0.10 # 10% scale Blahaj!
		bmi.rotation_degrees.y = 180.0 # Face forward away from player toward target!
		bmi.position = Vector3(0.0, 0.0, 0.0) # Belly submerged in floor, dorsal fin slicing above!
		bmi.material_override = shark_mat
		shark.add_child(bmi)
	else:
		var fin := MeshInstance3D.new()
		var fm := PrismMesh.new()
		fm.size = Vector3(0.22, 1.05, 0.85)
		fin.mesh = fm
		fin.position = Vector3(0, 0.45, 0)
		fin.material_override = shark_mat
		shark.add_child(fin)

	# Subtle colored ground shimmer light matching biter (red) / sticky (green)
	var s_light := OmniLight3D.new()
	s_light.light_color = glow_col
	s_light.light_energy = 2.0
	s_light.omni_range = 4.5
	s_light.position = Vector3(0.0, 0.55, 0.0)
	shark.add_child(s_light)

	play_sfx("wall_kick")
	show_banner("LANDSHARK STICKY INCOMING!" if sticky_mode else "LANDSHARK INCOMING!", glow_col)
	land_sharks.append({
		"node": shark,
		"dir": fdir,
		"phase": 0, # 0 = swimming under floor, 1 = breaching up!
		"life": 5.0,
		"dust_timer": 0.0,
		"breach_t": 0.0,
		"target": null,
		"sticky_mode": sticky_mode
	})

func spawn_explosive_bolt(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("explosive_bolt", origin, vel, true, 230.0, self)

func spawn_fire_bolt(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("fire_bolt", origin, vel, true, 95.0, self)

func spawn_balloon_bolt(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("balloon_bolt", origin, vel, true, 12.0, self)

func _spawn_beam(from_p: Vector3, to_p: Vector3, col: Color, radius: float = 0.08, life: float = 0.18) -> void:
	var d := from_p.distance_to(to_p)
	if d < 0.05:
		return
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = d
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = col
	mi.material_override = mat
	mi.position = from_p.lerp(to_p, 0.5)
	add_child(mi)
	_safe_look_at(mi, to_p)
	mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	active_fx.append({"node": mi, "mat": mat, "life": life, "max_life": life, "max_scale": 1.0, "type": "ripple"})

func fire_railgun_beam(origin: Vector3, dir: Vector3) -> void:
	var end_p := origin + dir * 150.0
	_spawn_beam(origin, end_p, Color(0.28, 1.0, 0.72, 0.95), 0.14, 0.32)
	spawn_shockwave(origin + dir * 1.5, Color(0.28, 1.0, 0.72), 3.0)
	play_sfx("rifle") # Crisp rail crack instead of explosion SFX
	# Pierce EVERY enemy along the line!
	for e in enemies:
		if is_instance_valid(e) and not e.dying:
			var ep := e.global_position + Vector3(0, 1.15, 0)
			var t := clampf((ep - origin).dot(dir), 0.0, 150.0)
			var closest := origin + dir * t
			if ep.distance_to(closest) < 1.15:
				e.take_damage(260.0, true, ep, dir)
	show_banner("RAILGUN!", Color(0.28, 1.0, 0.72))

func fire_emp_arc(origin: Vector3, dir: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 48.0)
	q.collision_mask = 4
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var first_e: Enemy = null
	var hit_p := origin + dir * 32.0
	if not hit.is_empty() and hit["collider"] is Enemy:
		first_e = hit["collider"] as Enemy
		hit_p = first_e.global_position + Vector3(0, 1.2, 0)
	_spawn_beam(origin, hit_p, Color(0.32, 0.85, 1.0, 0.95), 0.06, 0.24)
	play_sfx("ricochet")
	if first_e != null:
		var chain := [first_e]
		var prev_p := hit_p
		first_e.stun_timer = 1.8
		first_e.telegraph_timer = 0.0
		first_e.take_damage(42.0, false, prev_p, dir)
		# Jump chain lightning to up to 3 nearby enemies!
		for e in enemies:
			if chain.size() >= 4:
				break
			if is_instance_valid(e) and not e.dying and not chain.has(e):
				if e.global_position.distance_to(prev_p) < 14.0:
					var np := e.global_position + Vector3(0, 1.2, 0)
					_spawn_beam(prev_p, np, Color(0.45, 0.9, 1.0, 0.95), 0.05, 0.26)
					e.stun_timer = 1.6
					e.telegraph_timer = 0.0
					e.take_damage(34.0, false, np, (np - prev_p).normalized())
					chain.append(e)
					prev_p = np
		show_banner("EMP CHAIN ×%d!" % chain.size(), Color(0.32, 0.85, 1.0))

func fire_telekinesis(origin: Vector3, dir: Vector3) -> void:
	# Telekinesis Gun: exact camera-dot headshot detonation.
	# If you miss OR hit the body -> NOTHING happens at all (no beam, no sparks, no sound).
	var n_dir := dir.normalized()
	var best_e: Enemy = null
	var best_pos := Vector3.ZERO
	var best_dist := 120.0

	# 1. Check direct ray hit against enemy layer first (respects wall occlusion below)
	var wall_dist := 120.0
	var qw := PhysicsRayQueryParameters3D.create(origin, origin + n_dir * 120.0)
	qw.collision_mask = 1
	var wh := get_world_3d().direct_space_state.intersect_ray(qw)
	if not wh.is_empty():
		wall_dist = origin.distance_to(wh["position"] as Vector3)

	var q := PhysicsRayQueryParameters3D.create(origin, origin + n_dir * wall_dist)
	q.collision_mask = 4
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit["collider"] is Enemy:
		var ec: Enemy = hit["collider"] as Enemy
		var hp: Vector3 = hit["position"]
		if is_instance_valid(ec) and not ec.dying:
			var h_c := ec.global_position + Vector3(0.0, 1.52, 0.0)
			if ec.is_headshot_pos(hp) or hp.distance_to(h_c) <= 0.22:
				best_e = ec
				best_pos = hp
				best_dist = origin.distance_to(hp)

	# 2. Tight head-sphere fallback (catches visual head mesh even when capsule is slightly offset!)
	if best_e == null:
		for cand in enemies:
			if not is_instance_valid(cand) or cand.dying:
				continue
			var h_pt: Vector3 = cand.global_position + Vector3(0.0, 1.55, 0.0)
			var to_h := h_pt - origin
			var along := to_h.dot(n_dir)
			if along < 0.8 or along > wall_dist or along >= best_dist:
				continue
			var perp_d := (h_pt - (origin + n_dir * along)).length()
			if perp_d <= 0.18:
				best_e = cand
				best_pos = h_pt
				best_dist = along

	if best_e == null or not is_instance_valid(best_e):
		return

	# Instant head detonation!
	best_e.take_damage(999.0, true, best_pos, n_dir)
	if is_instance_valid(player):
		player.shake = maxf(player.shake, 0.24)
	play_sfx("explosion")

func fire_harpoon(origin: Vector3, dir: Vector3) -> void:
	var n_dir := dir.normalized()
	var q := PhysicsRayQueryParameters3D.create(origin, origin + n_dir * 55.0)
	q.collision_mask = 4
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var e: Enemy = null
	if not hit.is_empty() and hit["collider"] is Enemy:
		e = hit["collider"] as Enemy
	else:
		# Generous close-cone aim assist so near-misses still hook reliably
		var best_dot := 0.992
		var best_dist := 55.0
		for cand in enemies:
			if not is_instance_valid(cand) or cand.dying:
				continue
			var cp: Vector3 = cand.global_position + Vector3(0, 1.15, 0)
			var to_c: Vector3 = cp - origin
			var dist := to_c.length()
			if dist < 1.8 or dist > best_dist:
				continue
			var d := n_dir.dot(to_c / dist)
			if d > best_dot:
				best_dot = d
				e = cand
				best_dist = dist
	if e == null or not is_instance_valid(e):
		_spawn_beam(origin, origin + n_dir * 28.0, Color(0.95, 0.85, 0.35, 0.7), 0.03, 0.16)
		return

	var start_pos := e.global_position
	var pull_dir := (origin - (start_pos + Vector3(0, 1.15, 0))).normalized()
	# Light hook damage so the enemy arrives alive for kick/finisher/shotgun!
	e.stun_timer = 1.4
	e.velocity = Vector3.ZERO
	e.take_damage(12.0, false, start_pos + Vector3(0, 1.15, 0), pull_dir)
	play_sfx("wall_kick")

	# Live taut harpoon rope mesh updated throughout the reel-in
	var rope := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.025
	cyl.height = 1.0
	rope.mesh = cyl
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(0.98, 0.82, 0.22, 1.0)
	rope.material_override = rmat
	add_child(rope)

	var dist_total := start_pos.distance_to(player.global_position if is_instance_valid(player) else origin)
	var dur := clampf(dist_total / 48.0, 0.18, 0.42)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(rope):
			return
		var p_origin := (player.global_position + Vector3(0, 1.35, 0)) if is_instance_valid(player) else origin
		var fwd := -player.global_transform.basis.z if is_instance_valid(player) else n_dir
		fwd.y = 0.0
		if fwd.length() > 0.01:
			fwd = fwd.normalized()
		var target_pos := (player.global_position + fwd * 2.2) if is_instance_valid(player) else (origin + n_dir * 2.2)
		if is_instance_valid(e) and not e.dying:
			var eased := 1.0 - pow(1.0 - t, 2.0)
			var next_pos := start_pos.lerp(target_pos, eased)
			next_pos.y = lerpf(start_pos.y, target_pos.y, eased) + sin(t * PI) * 0.65
			e.global_position = next_pos
			e.velocity = Vector3.ZERO
			e.stun_timer = maxf(e.stun_timer, 0.8)
			var ep := e.global_position + Vector3(0, 1.15, 0)
			var rlen := maxf(0.1, p_origin.distance_to(ep))
			cyl.height = rlen
			rope.global_position = p_origin.lerp(ep, 0.5)
			_safe_look_at(rope, ep)
		else:
			rope.visible = false
	, 0.0, 1.0, dur)
	tw.tween_callback(func() -> void:
		if is_instance_valid(rope):
			rope.queue_free()
	)

func fire_gravity_gun(origin: Vector3, dir: Vector3) -> void:
	var launched := 0
	for arr in [rigid_debris, ragdolls]:
		for rb in arr:
			if is_instance_valid(rb):
				if rb is RigidBody3D and rb.global_position.distance_to(origin) < 16.0:
					rb.freeze = false
					rb.apply_central_impulse((dir + Vector3(0, 0.16, 0)).normalized() * 32.0)
					launched += 1
				elif rb.has_method("apply_bone_impulse") and "bodies" in rb and rb.bodies.has("mixamorig_Hips"):
					var hb: RigidBody3D = rb.bodies["mixamorig_Hips"]
					if is_instance_valid(hb) and hb.global_position.distance_to(origin) < 16.0:
						rb.apply_bone_impulse("mixamorig_Hips", (dir + Vector3(0, 0.22, 0)).normalized() * 38.0)
						launched += 1
	for e in enemies:
		if is_instance_valid(e) and not e.dying and e.global_position.distance_to(origin) < 14.0:
			var to_e := (e.global_position - origin).normalized()
			if to_e.dot(dir) > 0.45:
				e.velocity += (dir + Vector3(0, 0.32, 0)).normalized() * 28.0
				e.stun_timer = 1.0
				e.take_damage(36.0, false, e.global_position + Vector3(0, 1.2, 0), dir)
				launched += 1
	spawn_shockwave(origin + dir * 2.2, Color(0.98, 0.65, 0.18), 4.2)
	play_sfx("wall_kick") # Kinetic thump instead of explosion SFX
	show_banner("GRAVITY BLAST ×%d!" % maxi(1, launched), Color(0.98, 0.65, 0.18))

func start_sniper_bullet_cam(start_pos: Vector3, head_pos: Vector3, dir: Vector3, enemy: Enemy, is_knife: bool = false, is_arrow: bool = false, is_mjolnir: bool = false) -> void:
	if bullet_cam_active:
		return
	bullet_cam_active = true
	bullet_cam_phase = 0
	bullet_cam_t = 0.0
	bullet_cam_hold = 0.0
	bullet_cam_start = start_pos
	bullet_cam_target = head_pos
	bullet_cam_dir = dir.normalized()
	bullet_cam_enemy = enemy
	bullet_cam_is_arrow = is_arrow
	bullet_cam_is_knife = is_knife

	# Create bullet-POV camera + brass slug / 3D throwing knife / 3D arrow
	bullet_cam_node = Camera3D.new()
	bullet_cam_node.fov = 58.0
	add_child(bullet_cam_node)
	bullet_cam_node.current = true

	if is_mjolnir:
		# No fake bullet mesh & no gunshot sound — just clean cinematic cam tracking the hammer strike!
		bullet_cam_slug = Node3D.new()
		bullet_cam_slug.position = start_pos
		add_child(bullet_cam_slug)
		show_banner("MJÖLNIR HEADSHOT!", Color(0.32, 0.92, 1.0))
	elif is_arrow:
		bullet_cam_slug = Projectile.build_tactical_arrow()
		bullet_cam_slug.scale = Vector3.ONE * 1.25
		bullet_cam_slug.position = start_pos
		add_child(bullet_cam_slug)
		_safe_look_at(bullet_cam_slug, start_pos + bullet_cam_dir)
		play_sfx("claw")
		var dist_a := start_pos.distance_to(head_pos)
		if dist_a > 5.0:
			show_banner("ARROW HEADSHOT DISTANCE %.1f m" % dist_a, Color(0.98, 0.72, 0.22))
		else:
			show_banner("ARROW HEADSHOT CAM!", Color(0.98, 0.72, 0.22))
	elif is_knife:
		bullet_cam_slug = Projectile.build_tactical_knife()
		bullet_cam_slug.scale = Vector3.ONE * 1.35
		bullet_cam_slug.position = start_pos
		add_child(bullet_cam_slug)
		_safe_look_at(bullet_cam_slug, start_pos + bullet_cam_dir)
		play_sfx("claw")
		var dist_m := start_pos.distance_to(head_pos)
		if dist_m > 5.0:
			show_banner("KNIFE HEADSHOT DISTANCE %.1f m" % dist_m, Color(0.32, 0.96, 1.0))
		else:
			show_banner("KNIFE HEADSHOT CAM!", Color(0.32, 0.96, 1.0))
	else:
		bullet_cam_slug = MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.012
		cyl.bottom_radius = 0.022
		cyl.height = 0.22
		bullet_cam_slug.mesh = cyl
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.98, 0.82, 0.28)
		smat.metallic = 0.95
		smat.roughness = 0.14
		smat.emission_enabled = true
		smat.emission = Color(1.0, 0.85, 0.35)
		smat.emission_energy_multiplier = 2.6
		bullet_cam_slug.material_override = smat
		bullet_cam_slug.position = start_pos
		add_child(bullet_cam_slug)
		_safe_look_at(bullet_cam_slug, start_pos + bullet_cam_dir)
		bullet_cam_slug.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		play_sfx("shoot")
		show_banner("HEADSHOT BULLET-CAM!", Color(0.98, 0.84, 0.16))

func _end_sniper_bullet_cam() -> void:
	bullet_cam_active = false
	if is_instance_valid(bullet_cam_slug):
		bullet_cam_slug.queue_free()
	bullet_cam_slug = null
	if is_instance_valid(bullet_cam_node):
		bullet_cam_node.queue_free()
	bullet_cam_node = null
	if player != null and player.camera != null:
		player.camera.current = true
	Engine.time_scale = base_time_scale

func create_flame(pos: Vector3, scale_mult: float = 1.0, ring_radius: float = 0.0, with_smoke: bool = true) -> Node3D:
	var root := Node3D.new()
	root.position = pos

	# 1. SINGLE cohesive wide organic flame sprite (Y-upright billboard shader, zero scattered triangles!)
	var flame_mi := MeshInstance3D.new()
	flame_mi.name = "FlameMesh"
	var quad := QuadMesh.new()
	var w: float = (maxf(ring_radius * 1.45, 2.8) if ring_radius > 0.5 else 1.6) * scale_mult
	var h: float = (2.35 if ring_radius > 0.5 else 1.85) * scale_mult
	quad.size = Vector2(w, h)
	flame_mi.mesh = quad
	flame_mi.position = Vector3(0.0, h * 0.44, 0.0)
	if flame_shader_mat != null:
		flame_mi.material_override = flame_shader_mat
	root.add_child(flame_mi)

	# 2. Warm dynamic flickering OmniLight3D reflecting off the marble floor
	var light := OmniLight3D.new()
	light.name = "FlameLight"
	light.position = Vector3(0, 1.15 * scale_mult, 0)
	light.light_color = Color(1.0, 0.42, 0.08)
	light.light_energy = 5.5 * scale_mult
	light.omni_range = 9.5 * scale_mult
	root.add_child(light)

	return root

func _safe_look_at(node: Node3D, target: Vector3) -> void:
	var dir: Vector3 = target - node.global_position if node.is_inside_tree() else target - node.position
	if dir.length_squared() < 0.0001:
		return
	var up_vec: Vector3 = Vector3.FORWARD if absf(dir.normalized().dot(Vector3.UP)) > 0.99 else Vector3.UP
	node.look_at(target, up_vec)

func _register_fx(entry: Dictionary) -> void:
	# Hard cap active_fx at 64 so rapid-fire/explosions never spike GPU/RAM!
	while active_fx.size() >= 64:
		var old: Dictionary = active_fx.pop_front()
		var onode: Node = old.get("node", null)
		if is_instance_valid(onode):
			onode.queue_free()
	active_fx.append(entry)

func _ensure_safe_spawn(pos: Vector3) -> Vector3:
	var out := pos
	if player != null:
		var flat_d := Vector2(out.x - player.global_position.x, out.z - player.global_position.z)
		if flat_d.length() < 10.0:
			var push_dir := flat_d.normalized() if flat_d.length() > 0.01 else Vector2(0.0, -1.0)
			out = Vector3(player.global_position.x + push_dir.x * 11.0, out.y, player.global_position.z + push_dir.y * 11.0)
	# Keep EVERY spawn at least 0.5m clear of all walls/pillars (Layer 1)!
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		var chest := Vector3(out.x, out.y + 1.0, out.z)
		var dirs := [
			Vector3(1, 0, 0), Vector3(-1, 0, 0),
			Vector3(0, 0, 1), Vector3(0, 0, -1),
			Vector3(0.707, 0, 0.707), Vector3(-0.707, 0, 0.707),
			Vector3(0.707, 0, -0.707), Vector3(-0.707, 0, -0.707),
		]
		var min_clear: float = 0.55
		for _iter in range(2):
			var push := Vector3.ZERO
			for d in dirs:
				var q := PhysicsRayQueryParameters3D.create(chest, chest + d * min_clear)
				q.collision_mask = 1
				var hit := space.intersect_ray(q)
				if not hit.is_empty():
					var dist: float = chest.distance_to(hit["position"])
					if dist < min_clear:
						var n: Vector3 = hit["normal"]
						push += Vector3(n.x, 0.0, n.z) * (min_clear - dist + 0.05)
			if push.length_squared() < 0.0001:
				break
			out += push
			chest = Vector3(out.x, out.y + 1.0, out.z)
	return out

func spawn_fire_pool(pos: Vector3) -> void:
	# Cap live fire pools at 12 so flamethrower never floods lights/shaders
	while fire_pools.size() >= 12:
		var old_fp: Dictionary = fire_pools.pop_front()
		var old_n: Node = old_fp.get("node", null)
		if is_instance_valid(old_n):
			old_n.queue_free()
	# Always raycast down onto the real floor/platform so fire pools NEVER float in mid-air on wall/high hits!
	var ground_pos := Vector3(pos.x, 0.05, pos.z)
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space != null:
			var rq := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 0.45, 0.0), pos + Vector3(0.0, -24.0, 0.0))
			rq.collision_mask = 1
			var hit := space.intersect_ray(rq)
			if not hit.is_empty():
				ground_pos = hit["position"] + Vector3(0.0, 0.05, 0.0)
	var root_n := create_flame(ground_pos, 1.0, 2.8, true)
	# Upgrade visual with Vefects Stylized Fire Infinite (hard-capped at 12 pools, auto-cleaned on restart!)
	if _vefects_fire_scn == null and ResourceLoader.exists("res://Vefects/Stylized Fire/VFX/Flames/Particles/VFX_Stylized_Fire_01_Infinite.tscn"):
		_vefects_fire_scn = load("res://Vefects/Stylized Fire/VFX/Flames/Particles/VFX_Stylized_Fire_01_Infinite.tscn") as PackedScene
	if _vefects_fire_scn != null:
		for ch_f in root_n.get_children():
			if ch_f is MeshInstance3D or ch_f is GPUParticles3D:
				ch_f.visible = false
		var vf := _vefects_fire_scn.instantiate() as Node3D
		if vf != null:
			vf.scale = Vector3.ONE * 1.15
			root_n.add_child(vf)
	add_child(root_n)
	var fl: OmniLight3D = root_n.get_node_or_null("FlameLight") as OmniLight3D
	fire_pools.append({"node": root_n, "light": fl, "pos": root_n.position, "life": 5.5, "tick": 0.0, "radius": 3.8, "phase": randf() * TAU})

func melee_damage(pos: Vector3, radius: float, dmg: float) -> void:
	for e in enemies:
		if is_instance_valid(e) and not e.dying:
			var e_pos := e.global_position
			var e_chest := e_pos + Vector3(0.0, 1.3, 0.0)
			if e_pos.distance_to(pos) < radius or e_chest.distance_to(pos) < radius:
				e.stun_timer = 1.2
				e.take_damage(dmg, false, e.global_position + Vector3(0, 1.2, 0))

func melee_blade_sweep(hilt_pos: Vector3, tip_pos: Vector3, prev_tip_pos: Vector3, dmg: float, fwd: Vector3, already_hit: Array) -> int:
	## Exact 3D katana blade segment collision against enemy torso capsules (feet..head).
	var hits := 0
	var seg_blade := tip_pos - hilt_pos
	var len_b_sq := maxf(0.0001, seg_blade.length_squared())
	var seg_sweep := tip_pos - prev_tip_pos
	var len_s_sq := maxf(0.0001, seg_sweep.length_squared())
	for e in enemies:
		if is_instance_valid(e) and not e.dying:
			var e_pos := e.global_position
			var mid_blade := hilt_pos.lerp(tip_pos, 0.5)
			# Sword hitbox strictly targets upper torso, neck & head (no more leg/shin swings!)
			var sample_y := clampf(mid_blade.y, e_pos.y + 1.00, e_pos.y + 1.82)
			var capsule_pt := Vector3(e_pos.x, sample_y, e_pos.z)
			var tb := clampf((capsule_pt - hilt_pos).dot(seg_blade) / len_b_sq, 0.0, 1.0)
			var closest_b := hilt_pos + seg_blade * tb
			var ts := clampf((capsule_pt - prev_tip_pos).dot(seg_sweep) / len_s_sq, 0.0, 1.0)
			var closest_s := prev_tip_pos + seg_sweep * ts
			var best_pt := closest_b if closest_b.distance_squared_to(capsule_pt) <= closest_s.distance_squared_to(capsule_pt) else closest_s
			var horiz_d := Vector2(best_pt.x - e_pos.x, best_pt.z - e_pos.z).length()
			var dy_ok := (best_pt.y >= e_pos.y + 0.85 and best_pt.y <= e_pos.y + 2.00)
			if dy_ok and horiz_d <= 0.42:
				var head_pt: Vector3 = e.head_node.global_position if ("head_node" in e and e.head_node != null) else (e_pos + Vector3(0.0, 1.60, 0.0))
				var thb := clampf((head_pt - hilt_pos).dot(seg_blade) / len_b_sq, 0.0, 1.0)
				var ths := clampf((head_pt - prev_tip_pos).dot(seg_sweep) / len_s_sq, 0.0, 1.0)
				var hd_b := (hilt_pos + seg_blade * thb).distance_to(head_pt)
				var hd_s := (prev_tip_pos + seg_sweep * ths).distance_to(head_pt)
				var is_hs: bool = minf(hd_b, hd_s) <= 0.35
				var already_body: bool = (e in already_hit)
				if already_body:
					# Upgrade earlier torso graze from this same swing to a full Headshot when blade cuts through head!
					if not is_hs or e.last_hit_kind == "sword_hs":
						continue
					e.last_hit_kind = "sword_hs"
					spawn_shockwave(head_pt, Color(1.0, 0.36, 0.28), 1.45)
					spawn_blood_spray(head_pt, true, fwd)
					if e.enemy_type != "drone" and e.has_method("_sever_limb"):
						e._sever_limb("head", "mixamorig_Head", head_pt, fwd, Vector3(0.28, 0.28, 0.28), "SWORD DECAP!")
					show_banner("SWORD HEADSHOT!", Color(1.0, 0.38, 0.28))
					if player != null:
						player.shake = maxf(player.shake, 0.22)
					e.take_damage(dmg, true, head_pt, fwd)
					continue
				already_hit.append(e)
				hits += 1
				e.stun_timer = maxf(e.stun_timer, 0.70)
				e.velocity += fwd * 8.5 + Vector3(0.0, 1.2, 0.0)
				if "stumble_timer" in e:
					e.stumble_timer = maxf(e.stumble_timer, 0.48)
				if "stumble_side" in e:
					e.stumble_side = -1.0 if randf() < 0.5 else 1.0
				var hit_y := head_pt.y if is_hs else clampf(best_pt.y, e_pos.y + 0.90, e_pos.y + 1.65)
				var dmg_pos := head_pt if is_hs else Vector3(best_pt.x, hit_y, best_pt.z)
				var final_dmg := (dmg * 2.0) if is_hs else dmg
				spawn_shockwave(dmg_pos, Color(1.0, 0.36, 0.28) if is_hs else Color(0.28, 0.92, 1.0), 1.45 if is_hs else 1.15)
				if is_hs:
					e.last_hit_kind = "sword_hs"
					spawn_blood_spray(head_pt, true, fwd)
					if e.enemy_type != "drone" and e.has_method("_sever_limb"):
						e._sever_limb("head", "mixamorig_Head", head_pt, fwd, Vector3(0.28, 0.28, 0.28), "SWORD DECAP!")
					show_banner("SWORD HEADSHOT!", Color(1.0, 0.38, 0.28))
				if player != null:
					player.shake = maxf(player.shake, 0.22 if is_hs else 0.14)
				e.take_damage(final_dmg, is_hs, dmg_pos, fwd)
	return hits

func melee_damage_dynamic(limb_pos: Vector3, radius: float, dmg: float, fwd: Vector3, already_hit: Array) -> void:
	for e in enemies:
		if not is_instance_valid(e) or e.dying or (e in already_hit):
			continue
		# Closest point on enemy vertical torso capsule [feet..head]
		var e_pos := e.global_position
		var clamped_y: float = clampf(limb_pos.y, e_pos.y + 0.15, e_pos.y + 1.75)
		var closest := Vector3(e_pos.x, clamped_y, e_pos.z)
		var hit_dist := limb_pos.distance_to(closest)
		# Enemy capsule body radius ~0.35m + limb sphere radius (0.5m)
		if hit_dist <= radius + 0.35:
			already_hit.append(e)
			e.stun_timer = maxf(e.stun_timer, 0.75)
			var push_spd := 10.5 if dmg >= 60.0 else 5.8
			e.velocity += fwd * push_spd + Vector3(0.0, 1.6 if dmg >= 60.0 else 0.4, 0.0)
			if "stumble_timer" in e:
				e.stumble_timer = maxf(e.stumble_timer, 0.55 if dmg >= 60.0 else 0.38)
			if "stumble_side" in e:
				e.stumble_side = -1.0 if randf() < 0.5 else 1.0
			spawn_shockwave(limb_pos, Color(0.28, 0.78, 1.0), 1.4 if dmg >= 60.0 else 1.0)
			if player != null:
				player.shake = maxf(player.shake, 0.16 if dmg >= 60.0 else 0.10)
			var blade_hit_y: float = clampf(limb_pos.y, e_pos.y + 1.22, e_pos.y + 1.56)
			var dmg_pos := Vector3(limb_pos.x, blade_hit_y, limb_pos.z)
			e.take_damage(dmg, false, dmg_pos, fwd)

func shield_dash_hit(pos: Vector3, radius: float, dmg: float, fwd: Vector3, already_hit: Array) -> void:
	for e in enemies:
		if not is_instance_valid(e) or e.dying or (e in already_hit):
			continue
		var e_pos := e.global_position
		var clamped_y: float = clampf(pos.y, e_pos.y + 0.15, e_pos.y + 1.75)
		var closest := Vector3(e_pos.x, clamped_y, e_pos.z)
		if pos.distance_to(closest) <= radius + 0.35:
			already_hit.append(e)
			e.stun_timer = maxf(e.stun_timer, 1.1)
			e.velocity += fwd * 14.0 + Vector3(0.0, 2.8, 0.0)
			if "stumble_timer" in e:
				e.stumble_timer = maxf(e.stumble_timer, 0.75)
			spawn_shockwave(pos, Color(0.22, 0.68, 1.0), 2.2)
			play_sfx("claw")
			if player != null:
				player.shake = maxf(player.shake, 0.24)
			# Direct limb dismemberment on shield dash impact!
			var did_dismember := false
			var banner_txt := ""
			if e.enemy_type != "drone" and e.has_method("_sever_limb"):
				var choices := [
					["left_arm", "mixamorig_LeftForeArm", Vector3(0.14, 0.24, 0.14), "SHIELD SEVER: ARM!"],
					["right_arm", "mixamorig_RightForeArm", Vector3(0.14, 0.24, 0.14), "SHIELD SEVER: ARM!"],
					["left_shoulder", "mixamorig_LeftShoulder", Vector3(0.18, 0.18, 0.18), "SHIELD SEVER: SHOULDER!"],
					["head", "mixamorig_Head", Vector3(0.28, 0.28, 0.28), "SHIELD DECAP!"],
				]
				var pick: Array = choices[randi() % choices.size()]
				e._sever_limb(str(pick[0]), str(pick[1]), pos, fwd, pick[2], str(pick[3]))
				banner_txt = str(pick[3])
				show_banner(banner_txt, Color(0.28, 0.82, 1.0))
				did_dismember = true
			var lethal_or_heavy: bool = (e.hp - dmg <= 0.0) or (dmg >= 60.0)
			e.take_damage(dmg, false, pos, fwd)
			# Flying severed parts / shrapnel blast forward into enemies behind the first target!
			if did_dismember or lethal_or_heavy:
				var shrapnel_hits := 0
				for e2 in enemies:
					if not is_instance_valid(e2) or e2 == e or e2.dying or (e2 in already_hit):
						continue
					var to_e2: Vector3 = e2.global_position - e_pos
					var d2 := Vector2(to_e2.x, to_e2.z).length()
					if d2 > 0.15 and d2 <= 6.5 and absf(to_e2.y) < 2.2:
						var dir2 := Vector3(to_e2.x, 0.0, to_e2.z).normalized()
						if dir2.dot(fwd) > 0.42:
							already_hit.append(e2)
							var fall_u := clampf(d2 / 6.5, 0.0, 1.0)
							var sh_dmg := lerpf(55.0, 25.0, fall_u)
							e2.stun_timer = maxf(e2.stun_timer, 0.75)
							e2.velocity += dir2 * 10.5 + Vector3(0.0, 2.0, 0.0)
							spawn_blood_spray(e2.global_position + Vector3(0.0, 1.25, 0.0), false, dir2)
							e2.take_damage(sh_dmg, false, e2.global_position + Vector3(0.0, 1.25, 0.0), dir2)
							shrapnel_hits += 1
				if shrapnel_hits > 0:
					spawn_physics_debris(pos + fwd * 0.6, fwd, 6, true)
					show_banner("SHIELD SHRAPNEL x%d!" % shrapnel_hits, Color(1.0, 0.58, 0.22))
			break # Stop processing after the first enemy hit!

var _binbun_ground_fx: PackedScene = null
var _binbun_air_fx: PackedScene = null

func trigger_explosion(pos: Vector3, radius: float, max_dmg: float, label: String) -> void:
	play_sfx("explosion")
	if player != null:
		player.shake = maxf(player.shake, 0.62)
	show_banner(label, Color(0.98, 0.55, 0.14))

	# 0. BinbunVFX_Vol2 (CC0) stylized explosion VFX!
	if _binbun_ground_fx == null and ResourceLoader.exists("res://assets/BinbunVFX_Vol2/ExplosionFX/effects/ground/vfx_ground_explosion_01.tscn"):
		_binbun_ground_fx = load("res://assets/BinbunVFX_Vol2/ExplosionFX/effects/ground/vfx_ground_explosion_01.tscn")
	if _binbun_air_fx == null and ResourceLoader.exists("res://assets/BinbunVFX_Vol2/ExplosionFX/effects/air/vfx_air_explosion_01.tscn"):
		_binbun_air_fx = load("res://assets/BinbunVFX_Vol2/ExplosionFX/effects/air/vfx_air_explosion_01.tscn")
	var chosen_fx: PackedScene = _binbun_ground_fx if (pos.y < 1.8 and _binbun_ground_fx != null) else (_binbun_air_fx if _binbun_air_fx != null else _binbun_ground_fx)
	if chosen_fx != null:
		var vfx := chosen_fx.instantiate() as Node3D
		if vfx != null:
			vfx.position = pos
			var sc := clampf(radius / 5.5, 0.55, 2.2)
			vfx.scale = Vector3.ONE * sc
			add_child(vfx)
			if vfx.has_method("play"):
				vfx.call("play")
			get_tree().create_timer(3.6).timeout.connect(func() -> void:
				if is_instance_valid(vfx):
					vfx.queue_free()
			)

	# 1. Ground pressure shockwave rings
	spawn_shockwave(pos, Color(1.0, 0.55, 0.12), radius * 1.15)
	spawn_shockwave(pos, Color(1.0, 0.9, 0.45), radius * 0.72)

	# 2. Scorched large blast crater decal + bouncing marble rubble
	spawn_wall_impact(Vector3(pos.x, maxf(0.05, pos.y), pos.z), Vector3.UP)
	if crater_tex != null:
		var blast_decal := Decal.new()
		blast_decal.texture_albedo = crater_tex
		blast_decal.size = Vector3(4.2, 1.2, 4.2)
		blast_decal.position = Vector3(pos.x, 0.05, pos.z)
		add_child(blast_decal)
		bullet_decals.append(blast_decal)

	var is_sticky_fx: bool = (label == "STICKY BOOM!" or label == "EXPLOSIONSPFEIL!" or label.find("STICKY") >= 0)
	var flash_mult: float = 0.75 # 75% flash intensity for all explosions (stickys, grenades, rockets, kamikaze)

	# 3. Blinding dynamic flash light illuminating the SSR marble floor & columns
	var light_node := OmniLight3D.new()
	light_node.position = pos + Vector3(0, 1.4, 0)
	light_node.light_color = Color(1.0, 0.72, 0.32)
	light_node.light_energy = 28.0 * flash_mult
	light_node.omni_range = radius * 3.0
	add_child(light_node)
	active_fx.append({"node": light_node, "light": light_node, "life": 0.16, "max_life": 0.16, "type": "light"})

	# 3b. Instant white-hot ignition core sphere
	var flash_sph := MeshInstance3D.new()
	var smesh := SphereMesh.new()
	smesh.radius = 1.6
	smesh.height = 3.2
	flash_sph.mesh = smesh
	var fcore_mat := StandardMaterial3D.new()
	fcore_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fcore_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fcore_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fcore_mat.albedo_color = Color(1.0, 0.96, 0.78, 0.48 * flash_mult) # 75% intensity for stickys!
	flash_sph.material_override = fcore_mat
	flash_sph.position = pos + Vector3(0, 0.75, 0)
	add_child(flash_sph)
	active_fx.append({"node": flash_sph, "mat": fcore_mat, "life": 0.04, "max_life": 0.04, "max_scale": 1.68, "type": "ripple"})

	# 4. Multi-stage rising fireball plume (white-hot -> yellow -> orange -> soot) with growth curve & turbulence
	var fire_p := GPUParticles3D.new()
	fire_p.position = pos + Vector3(0, 0.55, 0)
	fire_p.one_shot = true
	fire_p.explosiveness = 0.94
	fire_p.amount = 64
	fire_p.lifetime = 0.24
	var fproc := ParticleProcessMaterial.new()
	fproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fproc.emission_sphere_radius = 0.74
	fproc.direction = Vector3(0, 1, 0)
	fproc.spread = 72.0
	fproc.initial_velocity_min = 4.2
	fproc.initial_velocity_max = 13.5
	fproc.gravity = Vector3(0, 3.2, 0) # Hot buoyancy upward!
	fproc.damping_min = 2.4
	fproc.damping_max = 4.8
	fproc.turbulence_enabled = true
	fproc.turbulence_noise_strength = 2.2
	fproc.scale_min = 1.12
	fproc.scale_max = 2.66
	var fcurve := Curve.new()
	fcurve.add_point(Vector2(0.0, 0.4))
	fcurve.add_point(Vector2(0.25, 1.0))
	fcurve.add_point(Vector2(1.0, 1.65))
	var fcurve_tex := CurveTexture.new()
	fcurve_tex.curve = fcurve
	fproc.scale_curve = fcurve_tex
	var fgrad := Gradient.new()
	fgrad.offsets = PackedFloat32Array([0.0, 0.14, 0.38, 0.72, 1.0])
	fgrad.colors = PackedColorArray([
		Color(1.0, 0.99, 0.9, 0.50),
		Color(1.0, 0.76, 0.18, 0.48),
		Color(0.98, 0.32, 0.04, 0.44),
		Color(0.32, 0.06, 0.03, 0.24),
		Color(0.06, 0.05, 0.05, 0.0)
	])
	var fgrad_tex := GradientTexture1D.new()
	fgrad_tex.gradient = fgrad
	fproc.color_ramp = fgrad_tex
	fire_p.process_material = fproc
	var fquad := QuadMesh.new()
	fquad.size = Vector2(1.68, 1.68)
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fmat.vertex_color_use_as_albedo = true
	fmat.albedo_texture = soft_puff_tex
	fquad.material = fmat
	fire_p.draw_pass_1 = fquad
	add_child(fire_p)
	fire_p.emitting = true
	active_fx.append({"node": fire_p, "life": 0.45, "max_life": 0.45, "type": "particle"})

	# 4b. Ground-hugging radial dust skirt & 5. Smoke column (skipped completely for ALL sticky explosives!)
	if not is_sticky_fx:
		var skirt_p := GPUParticles3D.new()
		skirt_p.position = Vector3(pos.x, 0.35, pos.z)
		skirt_p.one_shot = true
		skirt_p.explosiveness = 0.95
		skirt_p.amount = 36
		skirt_p.lifetime = 0.18 # Smoke fades 2x faster!
		var skproc := ParticleProcessMaterial.new()
		skproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		skproc.emission_ring_radius = 1.2
		skproc.emission_ring_inner_radius = 0.4
		skproc.emission_ring_height = 0.25
		skproc.spread = 15.0
		skproc.direction = Vector3(0, 0.15, 0)
		skproc.initial_velocity_min = 8.0
		skproc.initial_velocity_max = 16.0
		skproc.damping_min = 4.0
		skproc.damping_max = 6.5
		skproc.scale_min = 2.0
		skproc.scale_max = 3.8
		var skgrad := Gradient.new()
		skgrad.colors = PackedColorArray([Color(0.68, 0.64, 0.58, 0.31), Color(0.28, 0.27, 0.25, 0.0)])
		var skgrad_tex := GradientTexture1D.new()
		skgrad_tex.gradient = skgrad
		skproc.color_ramp = skgrad_tex
		skirt_p.process_material = skproc
		var skquad := QuadMesh.new()
		skquad.size = Vector2(2.2, 2.2)
		var skmat := StandardMaterial3D.new()
		skmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		skmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		skmat.vertex_color_use_as_albedo = true
		skmat.albedo_texture = soft_puff_tex
		skquad.material = skmat
		skirt_p.draw_pass_1 = skquad
		add_child(skirt_p)
		skirt_p.emitting = true
		active_fx.append({"node": skirt_p, "life": 0.50, "max_life": 0.50, "type": "particle"})

		# 5. Lingering dark billowing smoke column with turbulence
		var smoke_p := GPUParticles3D.new()
		smoke_p.position = pos + Vector3(0, 0.9, 0)
		smoke_p.one_shot = true
		smoke_p.explosiveness = 0.78
		smoke_p.amount = 48
		smoke_p.lifetime = 0.5
		var sproc := ParticleProcessMaterial.new()
		sproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		sproc.emission_sphere_radius = 1.6
		sproc.direction = Vector3(0, 1, 0)
		sproc.spread = 56.0
		sproc.initial_velocity_min = 2.4
		sproc.initial_velocity_max = 8.4
		sproc.gravity = Vector3(0, 1.8, 0)
		sproc.damping_min = 1.9
		sproc.damping_max = 3.4
		sproc.turbulence_enabled = true
		sproc.turbulence_noise_strength = 1.6
		sproc.scale_min = 2.6
		sproc.scale_max = 5.2
		var sgrad := Gradient.new()
		sgrad.offsets = PackedFloat32Array([0.0, 0.22, 0.7, 1.0])
		sgrad.colors = PackedColorArray([
			Color(0.26, 0.21, 0.18, 0.78),
			Color(0.12, 0.12, 0.12, 0.65),
			Color(0.08, 0.08, 0.08, 0.35),
			Color(0.05, 0.05, 0.05, 0.0)
		])
		var sgrad_tex := GradientTexture1D.new()
		sgrad_tex.gradient = sgrad
		sproc.color_ramp = sgrad_tex
		smoke_p.process_material = sproc
		var squad := QuadMesh.new()
		squad.size = Vector2(2.8, 2.8)
		var smat := StandardMaterial3D.new()
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		smat.vertex_color_use_as_albedo = true
		smat.albedo_texture = soft_puff_tex
		squad.material = smat
		smoke_p.draw_pass_1 = squad
		add_child(smoke_p)
		smoke_p.emitting = true
		active_fx.append({"node": smoke_p, "life": 0.60, "max_life": 0.60, "type": "particle"})

	# 6. High-velocity glowing hot sparks & embers
	var spark_p := GPUParticles3D.new()
	spark_p.position = pos + Vector3(0, 0.6, 0)
	spark_p.one_shot = true
	spark_p.explosiveness = 0.97
	spark_p.amount = 95
	spark_p.lifetime = 0.58
	var kproc := ParticleProcessMaterial.new()
	kproc.direction = Vector3(0, 1, 0)
	kproc.spread = 88.0
	kproc.initial_velocity_min = 10.5
	kproc.initial_velocity_max = 26.0
	kproc.gravity = Vector3(0, -19.0, 0)
	var kgrad := Gradient.new()
	kgrad.colors = PackedColorArray([Color(1.0, 0.97, 0.6, 1.0), Color(1.0, 0.38, 0.05, 0.0)])
	var kgrad_tex := GradientTexture1D.new()
	kgrad_tex.gradient = kgrad
	kproc.color_ramp = kgrad_tex
	spark_p.process_material = kproc
	var kmesh := QuadMesh.new()
	kmesh.size = Vector2(0.14, 0.28)
	var kmat := StandardMaterial3D.new()
	kmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	kmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	kmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	kmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	kmat.vertex_color_use_as_albedo = true
	kmat.albedo_texture = soft_puff_tex
	kmesh.material = kmat
	spark_p.draw_pass_1 = kmesh
	add_child(spark_p)
	spark_p.emitting = true
	active_fx.append({"node": spark_p, "life": 0.80, "max_life": 0.80, "type": "particle"})

	var kills_this_blast := 0
	for e in enemies:
		if is_instance_valid(e) and not e.dying:
			var d: float = e.global_position.distance_to(pos)
			if d < radius:
				e.stun_timer = 1.1
				# Blast impulse knockback away from explosion epicenter!
				var push := (e.global_position - pos).normalized()
				e.velocity += push * (12.0 * (1.0 - d / radius)) + Vector3(0, 6.5, 0)
				e.last_hit_kind = "explosion"
				e.take_damage(max_dmg * (1.0 - (d / radius) * 0.45), false, e.global_position + Vector3(0, 1.2, 0), push)
				if not is_instance_valid(e) or e.dying or e.hp <= 0.0:
					kills_this_blast += 1

	if kills_this_blast == 3:
		show_banner("MULTIKILL!", Color(1.0, 0.82, 0.16))
	elif kills_this_blast == 4:
		show_banner("QUADRAKILL!", Color(1.0, 0.56, 0.12))
	elif kills_this_blast == 5:
		show_banner("PENTAKILL!", Color(1.0, 0.28, 0.20))
	elif kills_this_blast == 6:
		show_banner("SEXTAKILL!", Color(0.95, 0.20, 0.85))
	elif kills_this_blast >= 7:
		show_banner("SEXTAKILL x%d!" % kills_this_blast, Color(1.0, 0.22, 0.92))

	# Persistent Debris & Ragdoll shockwave reaction (Feature #6)!
	for rb in rigid_debris:
		if is_instance_valid(rb):
			var dist := rb.global_position.distance_to(pos)
			if dist < radius * 1.4:
				var pdir := (rb.global_position - pos).normalized()
				rb.apply_central_impulse((pdir + Vector3(0, 0.55, 0)).normalized() * (14.0 * (1.0 - dist / (radius * 1.4))))
	for rg in ragdolls:
		if is_instance_valid(rg):
			if rg.has_method("apply_bone_impulse") and "bodies" in rg and rg.bodies.has("mixamorig_Hips"):
				var hips_b: RigidBody3D = rg.bodies["mixamorig_Hips"]
				if is_instance_valid(hips_b):
					var dist_a := hips_b.global_position.distance_to(pos)
					if dist_a < radius * 1.3:
						var falloff_a := 1.0 - dist_a / (radius * 1.3)
						var pdir_a := (hips_b.global_position - pos).normalized()
						var blast_imp_a := (pdir_a + Vector3(0.0, 0.55, 0.0)).normalized() * (22.0 * falloff_a)
						for bn in rg.bodies.keys():
							rg.apply_bone_impulse(str(bn), blast_imp_a)
			elif rg is RigidBody3D:
				var dist := rg.global_position.distance_to(pos)
				if dist < radius * 1.3:
					var pdir := (rg.global_position - pos).normalized()
					rg.apply_central_impulse((pdir + Vector3(0, 0.45, 0)).normalized() * (18.0 * (1.0 - dist / (radius * 1.3))))

	# Blast damage to nearby DestructiblePillars & DestructibleLights!
	for p in pillars:
		if is_instance_valid(p) and p.stage < 3:
			var pdist := Vector2(p.global_position.x - pos.x, p.global_position.z - pos.z).length()
			if pdist < radius * 1.35:
				var pnorm := (Vector3(pos.x, 2.0, pos.z) - Vector3(p.global_position.x, 2.0, p.global_position.z)).normalized()
				p.take_wall_damage(max_dmg * 0.9 * (1.0 - pdist / (radius * 1.5)), Vector3(p.global_position.x, 2.2, p.global_position.z), pnorm)
	for dl in destructible_lights:
		if is_instance_valid(dl) and not dl.broken:
			if dl.global_position.distance_to(pos) < radius * 2.2:
				dl.take_wall_damage(100.0, dl.global_position, Vector3.DOWN)

func spawn_shell_casing(pos: Vector3, side_dir: Vector3) -> void:
	if is_high_enemy_load():
		return
	# Real Jolt RigidBody3D brass shell casing (bounces on marble & reacts to Gravity Gun / blasts!)
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = 0.08
	if debris_phys != null:
		rb.physics_material_override = debris_phys
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.06, 0.06, 0.13)
	cs.shape = box
	rb.add_child(cs)
	var c := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.025
	cyl.height = 0.12
	c.mesh = cyl
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.95, 0.78, 0.25)
	cmat.metallic = 0.92
	cmat.roughness = 0.2
	c.material_override = cmat
	rb.add_child(c)
	rb.position = pos
	add_child(rb)
	var vel := side_dir * randf_range(2.8, 4.8) + Vector3(randf_range(-0.6, 0.6), randf_range(2.4, 4.2), randf_range(-0.6, 0.6))
	rb.apply_central_impulse(vel * rb.mass)
	rb.angular_velocity = Vector3(randf_range(-16, 16), randf_range(-16, 16), randf_range(-16, 16))
	shell_casings.append(rb)
	if shell_casings.size() > 60:
		var old: RigidBody3D = shell_casings.pop_front()
		if is_instance_valid(old):
			old.queue_free()

func spawn_smoke_puff(pos: Vector3, scale_val: float = 0.65, col: Color = Color(0.85, 0.88, 0.9, 0.42)) -> void:
	if soft_puff_tex == null:
		return
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(scale_val, scale_val)
	mi.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(col.r, col.g, col.b, col.a * 0.5) # 2x more transparent smoke
	mat.albedo_texture = soft_puff_tex
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	active_fx.append({"node": mi, "mat": mat, "life": 0.225, "max_life": 0.225, "max_scale": 2.2, "type": "ripple"}) # Fades 2x faster!

func spawn_blood_splatter(pos: Vector3, is_headshot: bool = false, hit_dir: Vector3 = Vector3.ZERO) -> void:
	# Real projected Godot 3D Decal using decals/textures/paint.png (capped at 45, cleaned on restart!)
	if _decal_paint_tex == null and ResourceLoader.exists("res://decals/textures/paint.png"):
		_decal_paint_tex = load("res://decals/textures/paint.png") as Texture2D
	var decal := Decal.new()
	var base_sz: float = randf_range(0.95, 1.75) if is_headshot else randf_range(0.65, 1.32)
	decal.size = Vector3(base_sz, 0.95, base_sz * randf_range(0.84, 1.22))
	decal.modulate = Color(randf_range(0.46, 0.62), randf_range(0.015, 0.03), randf_range(0.015, 0.03), randf_range(0.82, 0.95))
	if _decal_paint_tex != null:
		decal.texture_albedo = _decal_paint_tex
	elif not blood_splat_variants.is_empty():
		decal.texture_albedo = blood_splat_variants[randi() % blood_splat_variants.size()]
	var flat_dir := Vector3(hit_dir.x, 0.0, hit_dir.z)
	var offset := Vector3.ZERO
	if flat_dir.length_squared() > 0.01:
		offset = flat_dir.normalized() * randf_range(0.35, 1.25 if is_headshot else 0.85) + Vector3(randf_range(-0.28, 0.28), 0.0, randf_range(-0.28, 0.28))
	else:
		offset = Vector3(randf_range(-0.35, 0.35), 0.0, randf_range(-0.35, 0.35))
	decal.position = Vector3(pos.x + offset.x, 0.03, pos.z + offset.z)
	decal.rotation_degrees = Vector3(0.0, randf_range(0.0, 360.0), 0.0)
	add_child(decal)
	bullet_decals.append(decal)
	if bullet_decals.size() > 45:
		var old: Node3D = bullet_decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()

func register_ragdoll(rb: Node3D) -> void:
	ragdolls.append(rb)
	if ragdolls.size() > 5:
		var old: Node3D = ragdolls.pop_front()
		if is_instance_valid(old):
			var puff_pos: Vector3 = old.global_position
			if old.has_method("apply_bone_impulse") and "bodies" in old and old.bodies.has("mixamorig_Hips"):
				var hb_p: RigidBody3D = old.bodies["mixamorig_Hips"]
				if is_instance_valid(hb_p):
					puff_pos = hb_p.global_position
			spawn_smoke_puff(puff_pos + Vector3(0, 0.35, 0), 0.75, Color(0.55, 0.62, 0.60, 0.32))
			old.queue_free()

func spawn_blood_spray(pos: Vector3, is_headshot: bool = false, hit_dir: Vector3 = Vector3.ZERO) -> void:
	# Approved 2-layer organic arterial blood fountain (paint.png droplets + Vefects crimson mist + real gravity!)
	var now_vb := Time.get_ticks_msec()
	if not is_headshot and now_vb - _last_vefects_blood_ms < 35:
		return
	_last_vefects_blood_ms = now_vb
	if _decal_paint_tex == null and ResourceLoader.exists("res://decals/textures/paint.png"):
		_decal_paint_tex = load("res://decals/textures/paint.png") as Texture2D
	if _vefects_splat_radial_tex == null and ResourceLoader.exists("res://Vefects/Free Blood VFX/VFX/Textures/T_VFX_Splat_Radial_01.TGA"):
		_vefects_splat_radial_tex = load("res://Vefects/Free Blood VFX/VFX/Textures/T_VFX_Splat_Radial_01.TGA") as Texture2D

	var f_dir := Vector3.UP
	if not is_headshot and hit_dir.length_squared() > 0.01:
		f_dir = (hit_dir.normalized() + Vector3(0.0, 0.45, 0.0)).normalized()

	var root_b := Node3D.new()
	root_b.name = "VFX_BloodFountain"
	root_b.position = pos
	add_child(root_b)

	# Layer 1: Organic splatter droplets (half size, max ~1.5x head; 60% dark red, 20% black-red, 20% red!)
	var p_drops := GPUParticles3D.new()
	p_drops.amount = 8 if is_headshot else 4
	p_drops.lifetime = 0.52 if is_headshot else 0.40
	p_drops.one_shot = true
	p_drops.explosiveness = 0.94
	var pm := ParticleProcessMaterial.new()
	pm.direction = f_dir
	pm.spread = 28.0 if is_headshot else 24.0
	pm.initial_velocity_min = 1.4 if is_headshot else 1.2
	pm.initial_velocity_max = 3.1 if is_headshot else 2.4
	pm.gravity = Vector3(0.0, -14.5, 0.0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = 0.14 if is_headshot else 0.10
	pm.scale_max = 0.32 if is_headshot else 0.22
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.20, 0.80, 1.0])
	g.colors = PackedColorArray([
		Color(0.68, 0.025, 0.025, 1.0), # 20% red
		Color(0.34, 0.010, 0.012, 0.98), # 60% dark red
		Color(0.10, 0.004, 0.006, 0.90), # 20% black-red
		Color(0.06, 0.002, 0.003, 0.0),
	])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p_drops.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.28, 0.28)
	var qmat := StandardMaterial3D.new()
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.vertex_color_use_as_albedo = true
	qmat.albedo_texture = _decal_paint_tex
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = qmat
	p_drops.draw_pass_1 = qm
	root_b.add_child(p_drops)
	p_drops.emitting = true

	# Layer 2: Compact dark crimson mist (clean alpha PNG, zero black square, max ~1.5x head!)
	if _decal_paint_tex != null:
		var p_mist := GPUParticles3D.new()
		p_mist.position = Vector3(0.0, 0.03, 0.0)
		p_mist.amount = 3 if is_headshot else 2
		p_mist.lifetime = 0.38 if is_headshot else 0.30
		p_mist.one_shot = true
		p_mist.explosiveness = 0.95
		var mm := ParticleProcessMaterial.new()
		mm.direction = f_dir
		mm.spread = 36.0
		mm.initial_velocity_min = 0.5
		mm.initial_velocity_max = 1.4 if is_headshot else 1.0
		mm.gravity = Vector3(0.0, -3.5, 0.0)
		mm.scale_min = 0.24 if is_headshot else 0.16
		mm.scale_max = 0.48 if is_headshot else 0.32
		var gm := Gradient.new()
		gm.offsets = PackedFloat32Array([0.0, 0.20, 0.80, 1.0])
		gm.colors = PackedColorArray([
			Color(0.62, 0.020, 0.020, 0.52), # 20% red
			Color(0.32, 0.008, 0.010, 0.45), # 60% dark red
			Color(0.09, 0.003, 0.005, 0.30), # 20% black-red
			Color(0.05, 0.001, 0.002, 0.0),
		])
		var gmt := GradientTexture1D.new()
		gmt.gradient = gm
		mm.color_ramp = gmt
		p_mist.process_material = mm
		var mq := QuadMesh.new()
		mq.size = Vector2(0.42, 0.42)
		var mmat := StandardMaterial3D.new()
		mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mmat.vertex_color_use_as_albedo = true
		mmat.albedo_texture = _decal_paint_tex # Clean alpha PNG — zero black square!
		mmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mq.material = mmat
		p_mist.draw_pass_1 = mq
		root_b.add_child(p_mist)
		p_mist.emitting = true

	get_tree().create_timer(1.2).timeout.connect(func():
		if is_instance_valid(root_b):
			root_b.queue_free()
	)
	return
	# Fallback if Vefects scene is missing:
	# 1) Fast elongated velocity-aligned liquid droplets exiting along hit_dir
	# 2) Finer dark oxblood scatter droplets
	# 3) Short-lived low-alpha deep hemoglobin mist
	var has_dir: bool = hit_dir.length_squared() > 0.01
	var spray_dir: Vector3 = (hit_dir.normalized() + Vector3(0.0, 0.16, 0.0)).normalized() if has_dir else Vector3(0.0, 0.55, 0.0)

	# --- Layer 1: Elongated arterial liquid droplets ---
	var drops := GPUParticles3D.new()
	drops.position = pos
	drops.one_shot = true
	drops.explosiveness = 0.96
	drops.amount = 6 if is_headshot else 3
	drops.lifetime = 0.68 if is_headshot else 0.56
	drops.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var dproc := ParticleProcessMaterial.new()
	dproc.direction = spray_dir
	dproc.spread = (34.0 if is_headshot else 28.0) if has_dir else 58.0
	dproc.initial_velocity_min = 4.6 if is_headshot else 3.4
	dproc.initial_velocity_max = 12.8 if is_headshot else 8.8
	dproc.gravity = Vector3(0.0, -24.0, 0.0)
	dproc.damping_min = 0.6
	dproc.damping_max = 1.6
	dproc.scale_min = 0.45 if is_headshot else 0.35
	dproc.scale_max = 1.15 if is_headshot else 0.85
	var dgrad := Gradient.new()
	dgrad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	dgrad.colors = PackedColorArray([
		Color(0.58, 0.015, 0.022, 0.98),
		Color(0.32, 0.008, 0.012, 0.92),
		Color(0.14, 0.003, 0.006, 0.0)
	])
	var dgt := GradientTexture1D.new()
	dgt.gradient = dgrad
	dproc.color_ramp = dgt
	drops.process_material = dproc
	var dquad := QuadMesh.new()
	dquad.size = Vector2(0.08, 0.32)
	var dmat := StandardMaterial3D.new()
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.vertex_color_use_as_albedo = true
	dmat.albedo_color = Color(0.65, 0.03, 0.04, 0.96)
	dmat.albedo_texture = blood_drop_tex if blood_drop_tex != null else soft_puff_tex
	dmat.roughness = 0.78
	dmat.metallic = 0.0
	dmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	dmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	dquad.material = dmat
	drops.draw_pass_1 = dquad
	add_child(drops)
	drops.emitting = true
	active_fx.append({"node": drops, "life": 0.95, "max_life": 0.95, "type": "particle"})

	# --- Layer 2: Wide dark oxblood micro-droplets ---
	var scatter := GPUParticles3D.new()
	scatter.position = pos
	scatter.one_shot = true
	scatter.explosiveness = 0.92
	scatter.amount = 4 if is_headshot else 2
	scatter.lifetime = 0.58
	var sproc := ParticleProcessMaterial.new()
	sproc.direction = spray_dir
	sproc.spread = 60.0 if has_dir else 85.0
	sproc.initial_velocity_min = 2.0
	sproc.initial_velocity_max = 6.2 if is_headshot else 4.6
	sproc.gravity = Vector3(0.0, -21.0, 0.0)
	sproc.scale_min = 0.06
	sproc.scale_max = 0.15 if is_headshot else 0.12
	var sgrad := Gradient.new()
	sgrad.colors = PackedColorArray([Color(0.30, 0.008, 0.012, 0.94), Color(0.10, 0.002, 0.004, 0.0)])
	var sgt := GradientTexture1D.new()
	sgt.gradient = sgrad
	sproc.color_ramp = sgt
	scatter.process_material = sproc
	var squad := QuadMesh.new()
	squad.size = Vector2(0.24, 0.24)
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.vertex_color_use_as_albedo = true
	smat.albedo_color = Color(0.45, 0.02, 0.025, 0.92)
	smat.albedo_texture = soft_puff_tex
	smat.roughness = 0.80
	smat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	squad.material = smat
	scatter.draw_pass_1 = squad
	add_child(scatter)
	scatter.emitting = true
	active_fx.append({"node": scatter, "life": 0.85, "max_life": 0.85, "type": "particle"})

	# --- Layer 3: Subtle short-lived deep crimson mist ---
	var mist := GPUParticles3D.new()
	mist.position = pos
	mist.one_shot = true
	mist.explosiveness = 0.90
	mist.amount = 2 if is_headshot else 1
	mist.lifetime = 0.36
	var mproc := ParticleProcessMaterial.new()
	mproc.direction = spray_dir
	mproc.spread = 48.0 if has_dir else 72.0
	mproc.initial_velocity_min = 0.9
	mproc.initial_velocity_max = 3.2 if is_headshot else 2.2
	mproc.gravity = Vector3(0.0, -3.5, 0.0)
	mproc.damping_min = 5.5
	mproc.damping_max = 8.5
	mproc.scale_min = 0.35 if is_headshot else 0.24
	mproc.scale_max = 0.72 if is_headshot else 0.50
	var mgrad := Gradient.new()
	mgrad.colors = PackedColorArray([Color(0.36, 0.012, 0.018, 0.36), Color(0.14, 0.004, 0.008, 0.0)])
	var mgt := GradientTexture1D.new()
	mgt.gradient = mgrad
	mproc.color_ramp = mgt
	mist.process_material = mproc
	var mquad := QuadMesh.new()
	mquad.size = Vector2(0.42, 0.42)
	var mmat := StandardMaterial3D.new()
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mmat.vertex_color_use_as_albedo = true
	mmat.albedo_texture = soft_puff_tex
	mmat.roughness = 0.9
	mquad.material = mmat
	mist.draw_pass_1 = mquad
	add_child(mist)
	mist.emitting = true
	active_fx.append({"node": mist, "life": 0.65, "max_life": 0.65, "type": "particle"})

func on_enemy_hit(e: Enemy, dmg: float, is_headshot: bool, pos: Vector3, hit_dir: Vector3 = Vector3.ZERO) -> void:
	if hud != null:
		hud.flash_hitmarker(is_headshot)
	spawn_blood_spray(pos, is_headshot, hit_dir)
	spawn_blood_splatter(e.global_position, is_headshot, hit_dir)
	if is_headshot:
		spawn_blood_splatter(e.global_position, false, hit_dir + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4)))
	if is_headshot:
		headshots += 1
		var is_sniper_hs: bool = (player != null and "weapon" in player and player.weapon == "sniper")
		play_sfx("sniper_headshot" if is_sniper_hs else "headshot")
		hit_stop_timer = 0.038 # 38ms crisp cinematic headshot hit-stop!
		show_banner("HEADSHOT! -%d" % int(dmg), Color(0.98, 0.82, 0.12))
		spawn_shockwave(pos, Color(0.98, 0.82, 0.12), 2.2)

func register_destruction(pts: float) -> void:
	destruction_points = minf(100.0, destruction_points + pts * destruction_mult)

func on_bullet_dodged(_pos: Vector3) -> void:
	combo += 1
	combo_timer = 4.5
	score += 35
	show_banner("DODGE-TIME!", Color(0.22, 0.92, 1.0))

func gunfu_strike(pos: Vector3, fwd: Vector3) -> void:
	for e in enemies:
		if is_instance_valid(e) and not e.dying and e.global_position.distance_to(pos) < 3.8:
			var is_finisher := (e.hp <= 45.0)
			e.stun_timer = 1.35
			e.velocity += fwd * 14.0 + Vector3(0, 4.5, 0)
			e.take_damage(999.0 if is_finisher else 55.0, is_finisher, e.global_position + Vector3(0, 1.35, 0), fwd)
			if is_finisher:
				show_banner("GUN-FU FINISHER!", Color(0.98, 0.82, 0.12))
			else:
				show_banner("GUN-FU KICK!", Color(0.98, 0.62, 0.16))
			return

func spawn_thrown_weapon(origin: Vector3, vel: Vector3) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup("bullet", origin, vel, true, 58.0, self)
	if p.visual_mesh != null:
		p.visual_mesh.scale = Vector3(2.8, 1.8, 1.2)

func on_light_destroyed(hit_pos: Vector3, hit_norm: Vector3) -> void:
	lights_broken += 1
	register_destruction(3.5)
	play_sfx("glass_break")
	spawn_physics_debris(hit_pos, hit_norm, 8, false)
	show_banner("LIGHT DESTROYED!", Color(0.98, 0.85, 0.25))
	if lights_broken >= 4 and not emergency_mode:
		emergency_mode = true
		show_banner("EMERGENCY LIGHTING ACTIVE!", Color(0.98, 0.2, 0.2))
		for l in lobby_lights:
			if is_instance_valid(l) and l.light_energy > 0.0:
				l.light_color = Color(1.0, 0.18, 0.16)
				l.light_energy = 1.9

func spawn_physics_debris(pos: Vector3, normal: Vector3, count: int = 5, is_marble: bool = true) -> void:
	# Use cached rubble PhysicsMaterial & dust GradientTexture1D (zero per-shot allocations!)
	if rubble_phys_shared == null:
		rubble_phys_shared = PhysicsMaterial.new()
		rubble_phys_shared.bounce = 0.20
		rubble_phys_shared.friction = 0.75
	if dust_quad_shared == null:
		dust_quad_shared = QuadMesh.new()
		dust_quad_shared.size = Vector2(0.55, 0.55)
		var dmat := StandardMaterial3D.new()
		dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		dmat.vertex_color_use_as_albedo = true
		dmat.albedo_texture = soft_puff_tex
		dust_quad_shared.material = dmat

	# Short soft gray dust burst GPUParticles3D at impact point so chunks don't pop out naked!
	var dust := GPUParticles3D.new()
	dust.position = pos + normal * 0.10
	dust.one_shot = true
	dust.explosiveness = 0.94
	dust.amount = 14
	dust.lifetime = 0.55
	var dproc := ParticleProcessMaterial.new()
	dproc.direction = normal if normal.length_squared() > 0.01 else Vector3.UP
	dproc.spread = 58.0
	dproc.initial_velocity_min = 1.2
	dproc.initial_velocity_max = 3.8
	dproc.gravity = Vector3(0.0, -2.6, 0.0)
	dproc.damping_min = 3.5
	dproc.damping_max = 6.0
	dproc.scale_min = 0.25
	dproc.scale_max = 0.65
	if dust_grad_shared != null:
		dproc.color_ramp = dust_grad_shared
	dust.process_material = dproc
	dust.draw_pass_1 = dust_quad_shared
	add_child(dust)
	dust.emitting = true
	_register_fx({"node": dust, "life": 0.78, "max_life": 0.78, "type": "particle"})

	# Small flattened irregular shards (4–11 cm, PrismMesh & 4/5-sided CylinderMesh — NO BoxMesh cubes!)
	for i in count:
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.mass = 0.45
		rb.physics_material_override = rubble_phys_shared
		var s := randf_range(0.04, 0.11) # 4–11 cm realistic chips!
		var sx := s * randf_range(0.85, 1.45)
		var sy := s * randf_range(0.25, 0.55) # flattened shard
		var sz := s * randf_range(0.65, 1.35)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(sx, sy, sz)
		cs.shape = bs
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		if randi() % 2 == 0:
			var pm := PrismMesh.new()
			pm.size = Vector3(sx, sy, sz)
			pm.left_to_right = randf_range(0.15, 0.85)
			mi.mesh = pm
		else:
			var cm := CylinderMesh.new()
			cm.radial_segments = 4 if (randi() % 2 == 0) else 5
			cm.top_radius = sx * 0.42
			cm.bottom_radius = sx * 0.62
			cm.height = sy
			mi.mesh = cm
		var mat := StandardMaterial3D.new()
		if is_marble:
			var shade := randf_range(0.32, 0.52)
			mat.albedo_color = Color(shade, shade * 1.04, shade * 1.01)
			mat.roughness = 0.72
			mat.metallic = 0.0
		else:
			mat.albedo_color = Color(0.68, 0.82, 0.86, 0.85)
			mat.roughness = 0.18
		mi.material_override = mat
		rb.add_child(mi)
		rb.position = pos + normal * 0.18 + Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08), randf_range(-0.08, 0.08))
		rb.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		add_child(rb)
		var impulse := normal * randf_range(2.2, 5.2) + Vector3(randf_range(-2.6, 2.6), randf_range(0.8, 3.2), randf_range(-2.6, 2.6))
		rb.apply_central_impulse(impulse)
		rb.angular_velocity = Vector3(randf_range(-6.5, 6.5), randf_range(-6.5, 6.5), randf_range(-6.5, 6.5))
		rigid_debris.append(rb)
		if rigid_debris.size() > 220:
			var old: RigidBody3D = rigid_debris.pop_front()
			if is_instance_valid(old):
				spawn_smoke_puff(old.global_position, 0.42, Color(0.70, 0.72, 0.70, 0.25))
				old.queue_free()

func on_enemy_killed(e: Enemy, is_headshot: bool) -> void:
	combo += 1
	if is_headshot and player != null:
		# Headshot kills instantly reset throwing knife cooldown!
		player.fire_cooldown = 0.0
		player.throw_cooldown = 0.0
	combo_timer = 4.5
	total_kills += 1
	wave_kills += 1
	if is_headshot:
		wave_headshots += 1
	wave_best_combo = maxi(wave_best_combo, combo)
	var mult := 3 if combo >= 10 else (2 if combo >= 5 else 1)
	var base_pts := 450 if (e.enemy_type == "drone" or e.enemy_type == "assault_giant") else (350 if e.enemy_type == "super_heavy" else (200 if e.enemy_type == "heavy" else 100))
	score += (base_pts + (75 if is_headshot else 0)) * mult
	player.biomass = minf(100.0, player.biomass + 12.0)
	if game_mode == "schwarz_experience":
		var is_elite: bool = (e != null and is_instance_valid(e) and str(e.enemy_type) in ["heavy", "assault_giant", "super_heavy"])
		if is_elite:
			# Elite enemies (heavy / assault_giant / super_heavy) drop a +1 Tier magazine!
			var base_tier: int = 1 if wave <= 3 else (2 if wave <= 8 else (3 if wave <= 16 else (4 if wave <= 29 else 5)))
			var elite_tier: int = clampi(base_tier + 1, 2, 5)
			var e_pool: Array = ENEMY_AMMO_TIERS.get(elite_tier, ENEMY_AMMO_TIERS[5])
			var e_w: String = str(e_pool[randi() % e_pool.size()])
			if not (e_w in player.exp_unlocked_weapons):
				player.exp_unlocked_weapons.append(e_w)
			var emag: int = int(player.call("get_mag_size", e_w))
			player.weapon_ammo_cache[e_w] = int(player.weapon_ammo_cache.get(e_w, 0)) + emag
			if player.weapon == e_w:
				player.ammo += emag
			show_banner("ELITE DROP (T%d): +1 MAG %s" % [elite_tier, e_w.to_upper()], Color(0.98, 0.84, 0.25))
		else:
			var drop_tier: int = 1 if wave <= 3 else (2 if wave <= 8 else (3 if wave <= 16 else (4 if wave <= 29 else 5)))
			var tier_pool: Array = ENEMY_AMMO_TIERS.get(drop_tier, ENEMY_AMMO_TIERS[1])
			var drop_w: String = str(tier_pool[randi() % tier_pool.size()])
			if not (drop_w in player.exp_unlocked_weapons):
				player.exp_unlocked_weapons.append(drop_w)
			player.weapon_ammo_cache[drop_w] = maxi(int(player.weapon_ammo_cache.get(drop_w, 0)), int(player.call("get_mag_size", drop_w)))
			show_banner("LVL %d AMMO: %s" % [drop_tier, drop_w.to_upper()], Color(0.98, 0.84, 0.25) if is_headshot else Color(0.28, 0.96, 0.72))
	else:
		player.grenades += 5
		player.rockets += 5
		player.bullet_time = minf(player.max_bullet_time, player.bullet_time + (3.5 if is_headshot else 2.5))
	# Last enemy of the wave triggers cinematic Kill-Cam slow-mo!
	var alive_left := enemies.filter(func(en): return is_instance_valid(en) and not en.dying).size()
	if alive_left == 0:
		kill_cam_timer = 5.0 # Dramatic 5.0s Enemy-POV Final-Kill Replay Cam (skippable with any key)!
		final_kill_elapsed = 0.0
		final_kill_pos = e.global_position + Vector3(0.0, 1.55, 0.0)
		final_kill_target = e.ragdoll_rb if is_instance_valid(e.ragdoll_rb) else null
		_final_kill_enemy_id = e.get_instance_id()
		_final_replay_frames.clear()
		var last_ep := e.global_position + Vector3(0.0, 1.55, 0.0)
		var last_pp := (player.global_position + Vector3(0.0, 1.25, 0.0)) if player != null else (last_ep + Vector3(0, 0, 1))
		for rf in _replay_buf:
			var epos_map: Dictionary = rf["enemies"]
			var ep_s: Vector3 = epos_map.get(_final_kill_enemy_id, last_ep)
			var pp_s: Vector3 = rf["player"]
			last_ep = ep_s
			_final_replay_frames.append({"ep": ep_s, "pp": pp_s})
		_final_replay_frames.append({"ep": e.global_position + Vector3(0.0, 1.55, 0.0), "pp": last_pp})
		if not bullet_cam_active:
			if is_instance_valid(final_kill_cam):
				final_kill_cam.queue_free()
			final_kill_cam = Camera3D.new()
			final_kill_cam.fov = 62.0
			add_child(final_kill_cam)
			final_kill_cam.current = true
		flow_phase = 1
		flow_timer = 5.4 # Give 5.0s Final-Kill Replay Cam time before black fade -> next wave!
		show_banner(("FINAL HEADSHOT!  [Any Key to Skip]" if is_headshot else "FINAL KILL!  [Any Key to Skip]"), Color(0.98, 0.84, 0.2) if is_headshot else Color(0.32, 0.96, 1.0))
	elif not is_headshot:
		show_banner("+5 GRENADES  +5 ROCKETS", Color(0.29, 0.87, 0.5))

	# Auto-heal directly on kill ONLY outside Schwarz Experience (Schwarz Experience heals to full after each wave!)
	if player != null and game_mode != "schwarz_experience" and game_mode != "schwarz_progress":
		player.hp = minf(player.max_hp, player.hp + (20.0 if is_headshot else 12.0))
		player.biomass = minf(100.0, player.biomass + 35.0)
	elif player != null:
		player.biomass = minf(100.0, player.biomass + 35.0)
	# Red biomass orb drop & blue medkit block removed for cleaner floor + better FPS!

func try_consume_orb(pos: Vector3) -> void:
	for i in range(biomass_orbs.size() - 1, -1, -1):
		var o: Node3D = biomass_orbs[i]
		if is_instance_valid(o) and o.global_position.distance_to(pos) < 5.0:
			o.queue_free()
			biomass_orbs.remove_at(i)
			player.hp = minf(player.max_hp, player.hp + 25.0)
			player.biomass = minf(100.0, player.biomass + 35.0)
			show_banner("CONSUME! +25 HP & +35% BIOMASS", Color(0.29, 0.87, 0.5))
			spawn_shockwave(pos, Color(0.22, 0.85, 0.45), 3.0)
			return

func spawn_ripple(pos: Vector3, dir: Vector3, col: Color, max_scale: float, inner_r: float = 0.12, outer_r: float = 0.2) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 16
	tm.ring_segments = 6
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	if dir.length_squared() > 0.01:
		_safe_look_at(mi, pos + dir)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	active_fx.append({"node": mi, "mat": mat, "life": 0.42, "max_life": 0.42, "max_scale": max_scale, "type": "ripple"})

func spawn_shockwave(pos: Vector3, col: Color, max_scale: float) -> void:
	# Disabled globally so no shockwave ring indicators appear anywhere in the game
	return
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.35
	tm.outer_radius = 0.55
	tm.rings = 24
	tm.ring_segments = 6
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mi.material_override = mat
	mi.position = Vector3(pos.x, maxf(0.2, pos.y), pos.z)
	add_child(mi)
	active_fx.append({"node": mi, "mat": mat, "life": 0.38, "max_life": 0.38, "max_scale": max_scale, "type": "ripple"})

func spawn_weapon_drop(_pos: Vector3) -> void:
	# Yellow ground weapon drops disabled per user request (cleaner floor + better FPS!)
	return

func spawn_wall_impact(pos: Vector3, normal: Vector3) -> void:
	if randf() < 0.32:
		play_sfx("ricochet")
	register_destruction(0.15)
	if is_high_enemy_load():
		return # Skip bullet holes & debris when >= 20 live enemies!

	# Instantiate BulletImpact.tscn (Decal + Debris + DustPuff) aligned cleanly along wall normal!
	if bullet_impact_scene == null:
		bullet_impact_scene = load("res://scenes/BulletImpact.tscn")
	if bullet_impact_scene != null:
		var impact := bullet_impact_scene.instantiate()
		add_child(impact)
		impact.setup(pos, normal, 15.0)
		bullet_decals.append(impact)
		if bullet_decals.size() > 45:
			var old = bullet_decals.pop_front()
			if is_instance_valid(old):
				old.queue_free()

	# Short impact spark OmniLight3D flash
	var sp_l := OmniLight3D.new()
	sp_l.position = pos + normal * 0.16
	sp_l.light_color = Color(1.0, 0.85, 0.35)
	sp_l.light_energy = 3.2
	sp_l.omni_range = 3.2
	add_child(sp_l)
	active_fx.append({"node": sp_l, "light": sp_l, "life": 0.08, "max_life": 0.08, "type": "light"})

	# Real physics bouncing marble chunks!
	spawn_physics_debris(pos, normal, 3, true)

func show_banner(text: String, col: Color) -> void:
	if hud != null:
		hud.show_banner(text, col)

func _process(delta: float) -> void:
	if not is_running or is_paused or is_game_over or choose_weapon_active:
		return

	# Keep 3D rain box centered above the player on open rainy maps
	if weather_rain_particles != null and is_instance_valid(weather_rain_particles) and weather_rain_particles.emitting and player != null:
		weather_rain_particles.global_position = player.global_position + Vector3(0.0, 14.0, 0.0)

	# Centralized Smooth BulletTimeManager (0.15s smooth blend + Sniper Headshot Bullet-Cam!)
	var real_dt := delta / maxf(0.01, Engine.time_scale)
	if bullet_cam_active:
		Engine.time_scale = 0.04 if bullet_cam_phase == 0 else 0.16
		if sfx != null:
			sfx.set_bullet_time_filter(1.0)
		var side := bullet_cam_dir.cross(Vector3.UP).normalized()
		if side.length_squared() < 0.01:
			side = Vector3.RIGHT
		if bullet_cam_phase == 0:
			bullet_cam_t = minf(1.0, bullet_cam_t + real_dt / 1.45)
			var pos_now := bullet_cam_start.lerp(bullet_cam_target, bullet_cam_t)
			if is_instance_valid(bullet_cam_slug):
				bullet_cam_slug.position = pos_now
				if bullet_cam_is_knife:
					var dist_k := bullet_cam_start.distance_to(pos_now)
					_safe_look_at(bullet_cam_slug, bullet_cam_target)
					# Exact same R_x * R_z order as Projectile.gd normal throw!
					bullet_cam_slug.rotate_object_local(Vector3.RIGHT, -(PI + (dist_k / 10.0) * TAU))
					bullet_cam_slug.rotate_object_local(Vector3.BACK, PI * 0.5)
				elif not bullet_cam_is_arrow:
					bullet_cam_slug.rotate_object_local(Vector3.UP, real_dt * 24.0)
			if is_instance_valid(bullet_cam_node):
				var cam_off := -bullet_cam_dir * 1.15 + side * (0.24 * (1.0 - bullet_cam_t * 0.4)) + Vector3(0, 0.14, 0)
				bullet_cam_node.global_position = pos_now + cam_off
				bullet_cam_node.look_at(bullet_cam_target, Vector3.UP)
			if bullet_cam_t >= 1.0:
				bullet_cam_phase = 1
				bullet_cam_hold = 1.52 # +1.0s longer so you watch the real head fly off in slow-mo!
				if is_instance_valid(bullet_cam_slug):
					bullet_cam_slug.visible = false
				if is_instance_valid(bullet_cam_enemy) and not bullet_cam_enemy.dying:
					if bullet_cam_is_knife:
						bullet_cam_enemy.last_hit_kind = "knife"
					bullet_cam_enemy.take_damage(999.0, true, bullet_cam_target, bullet_cam_dir)
		else:
			bullet_cam_hold -= real_dt
			if is_instance_valid(bullet_cam_node):
				bullet_cam_node.global_position = bullet_cam_target - bullet_cam_dir * 2.1 + side * 0.9 + Vector3(0, 0.45, 0)
				bullet_cam_node.look_at(bullet_cam_target, Vector3.UP)
			if bullet_cam_hold <= 0.0:
				_end_sniper_bullet_cam()
		return

	# Record lightweight 20Hz position ring buffer (last 5.0s) for Enemy-POV Final-Kill Replay!
	if kill_cam_timer <= 0.0 and flow_phase == 0 and player != null:
		_replay_sample_t += real_dt
		if _replay_sample_t >= 0.05:
			_replay_sample_t = 0.0
			var emap := {}
			for en in enemies:
				if is_instance_valid(en) and not en.dying:
					emap[en.get_instance_id()] = en.global_position + Vector3(0.0, 1.55, 0.0)
			_replay_buf.append({"player": player.global_position + Vector3(0.0, 1.25, 0.0), "enemies": emap})
			if _replay_buf.size() > 100:
				_replay_buf.pop_front()

	if kill_cam_timer > 0.0:
		kill_cam_timer -= real_dt
		final_kill_elapsed += real_dt
		if is_instance_valid(final_kill_cam):
			# Show the last enemy directly for 5.0s (clean low-angle orbit right on the falling ragdoll!)
			var focus_pt: Vector3 = final_kill_target.global_position if is_instance_valid(final_kill_target) else final_kill_pos
			var u_fk := clampf(final_kill_elapsed / 5.0, 0.0, 1.0)
			var ang_fk := u_fk * 1.45
			var cam_p := focus_pt + Vector3(cos(ang_fk) * 3.4, lerpf(0.90, 1.55, u_fk), sin(ang_fk) * 3.4)
			var sp_fk := get_world_3d().direct_space_state
			if sp_fk != null:
				var q_fk := PhysicsRayQueryParameters3D.create(focus_pt, cam_p)
				q_fk.collision_mask = 1
				var hit_fk := sp_fk.intersect_ray(q_fk)
				if not hit_fk.is_empty():
					var to_cam := (cam_p - focus_pt).normalized()
					var safe_d := maxf(0.65, focus_pt.distance_to(hit_fk["position"] as Vector3) - 0.35)
					cam_p = focus_pt + to_cam * safe_d
			final_kill_cam.global_position = cam_p
			final_kill_cam.look_at(focus_pt, Vector3.UP)
		if kill_cam_timer <= 0.0:
			if is_instance_valid(final_kill_cam):
				final_kill_cam.queue_free()
			final_kill_cam = null
			final_kill_target = null
			if player != null and player.camera != null and not bullet_cam_active:
				player.camera.current = true
	if hit_stop_timer > 0.0:
		hit_stop_timer -= real_dt
		Engine.time_scale = 0.06
		return
	var target_bt := 1.0 if ((player != null and player.bt_active) or kill_cam_timer > 0.0) else 0.0
	bt_blend = move_toward(bt_blend, target_bt, real_dt / 0.15)
	Engine.time_scale = 0.0 if base_time_scale <= 0.001 else lerpf(base_time_scale, 0.18 if kill_cam_timer > 0.0 else 0.224, bt_blend)
	if sfx != null:
		sfx.set_bullet_time_filter(bt_blend)

	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo = 0

	# Subtle realistic fluorescent ceiling buzz/flicker
	if flicker_light != null:
		flicker_time += delta
		flicker_light.light_energy = 2.6 if sin(flicker_time * 17.0) * sin(flicker_time * 3.7) > -0.78 else 1.45

	# Bowling Chain-Reaction: fast-moving ragdolls knock down & damage living enemies!
	for rg in ragdolls:
		if is_instance_valid(rg) and rg is RigidBody3D:
			var r_rb := rg as RigidBody3D
			if not r_rb.freeze and r_rb.linear_velocity.length() > 9.0:
				var rpos := r_rb.global_position
				var r_id := r_rb.get_instance_id()
				for e in enemies:
					if is_instance_valid(e) and not e.dying and e.global_position.distance_to(rpos) < 1.65:
						var pair_key := "%d_%d" % [r_id, e.get_instance_id()]
						if not bowling_hits.has(pair_key):
							bowling_hits[pair_key] = true
							var bdir := r_rb.linear_velocity.normalized()
							e.velocity += Vector3(bdir.x, 0.25, bdir.z) * 12.0
							e.stumble_timer = 1.0
							e.take_damage(38.0, false, e.global_position + Vector3(0, 1.0, 0), bdir)
							show_banner("BOWLING STRIKE!", Color(0.98, 0.84, 0.16))

	# Clean up dead enemy refs & run Schwarz Flow:
	# 0.4s Slow-Mo + "CLEAR!" -> 2.0s breather -> 0.3s black fade -> next map -> 0.8s orientation -> spawn wave!
	# Fade-in AFTER spawn_wave() finishes (MUST run outside `enemies.is_empty()`!)
	if flow_phase == 4:
		flow_timer -= real_dt
		if hud != null:
			hud.set_fade(clampf(flow_timer / 0.35, 0.0, 1.0))
		if flow_timer <= 0.0:
			if hud != null:
				hud.set_fade(0.0)
			flow_phase = 0
			choose_weapon_active = true
			Engine.time_scale = 0.0
			show_banner("CHOOSE YOUR WEAPON  [Scroll / A·D]  ·  Any Key to Start", Color(0.98, 0.84, 0.22))

	enemies = enemies.filter(func(e): return is_instance_valid(e) and not e.dying)
	if enemies.is_empty():
		if flow_phase == 0:
			flow_phase = 1
			flow_timer = 2.0
		if flow_phase == 1:
			flow_timer -= real_dt
			if flow_timer <= 0.0:
				flow_phase = 2
				flow_timer = 0.3
		elif flow_phase == 2:
			flow_timer -= real_dt
			var fade_a: float = 1.0 - clampf(flow_timer / 0.3, 0.0, 1.0)
			if hud != null:
				hud.set_fade(fade_a)
			if flow_timer <= 0.0:
				# Special transition: Clearing the 40 Level-1 rooftop guards unlocks 4 melee weapons & starts Spiral Phase 1!
				if current_level == "spiral" and spiral_phase == 0:
					spiral_phase = 1
					if player != null:
						player.spiral_unlocked_count = 4
						player.select_weapon("dualswords")
						# Reversed spiral starts at (15.5, 0.9, -2.2) facing -Z (cam_yaw = 0.0 -> right shoulder clear!)
						player.global_position = Vector3(15.5, 0.9, -2.2)
						player.cam_yaw = 0.0
						player.rotation.y = 0.0
						player.cam_pitch = -0.05
						player.velocity = Vector3.ZERO
					play_sfx("heal")
					flow_phase = 3
					flow_timer = 0.8
					wave = 0 # flow_phase 3 increments wave to 1 and spawns Spiral Phase 1!
					show_banner("4 LEVEL-1 WEAPONS UNLOCKED! SPIRAL PHASE 1 / 30!", Color(0.28, 1.0, 0.72))
					return
				# Spiral Phase 1..29 -> advance to Phase N+1, unlock & auto-equip +1 new weapon, show English fade card!
				elif current_level == "spiral" and spiral_phase >= 1 and spiral_phase < 30:
					spiral_phase += 1
					var info: Dictionary = {}
					if player != null:
						info = player.unlock_next_spiral_weapon_info()
						if not info.is_empty():
							player.select_weapon(str(info["id"])) # Auto-equip the newly unlocked weapon!
						player.global_position = Vector3(15.5, 0.9, -2.2)
						player.cam_yaw = 0.0
						player.rotation.y = 0.0
						player.cam_pitch = -0.05
						player.velocity = Vector3.ZERO
					play_sfx("heal")
					flow_phase = 3
					wave = spiral_phase - 1
					if not info.is_empty() and hud != null:
						flow_timer = 2.6 # Give time to read the English weapon description during fade-out!
						hud.set_fade(0.92)
						hud.show_weapon_unlock(str(info["name"]), str(info["desc"]))
						show_banner("PHASE %d / 30 — %s" % [spiral_phase, str(info["name"])], Color(0.28, 1.0, 0.72))
					else:
						flow_timer = 0.8
						show_banner("SPIRAL PHASE %d / 30 — ALL 33 WEAPONS UNLOCKED!" % spiral_phase, Color(0.98, 0.84, 0.22))
					return

				# Reload fresh geometry while keeping wave, score, combo & weapons!
				# In random_map_mode pick a random different map; otherwise stay on the chosen map.
				for rg in ragdolls:
					if is_instance_valid(rg):
						rg.queue_free()
				ragdolls.clear()
				var next_lvl: String = current_level
				if random_map_mode:
					var pool: Array = ALL_GUNS_LEVELS if game_mode == "all_guns" else ALL_LEVELS
					var candidates: Array = []
					for m in pool:
						if str(m) != current_level:
							candidates.append(str(m))
					next_lvl = str(candidates[randi() % candidates.size()]) if not candidates.is_empty() else str(pool[0])
				_load_level_geometry(next_lvl)
				if player != null:
					if current_level == "spiral":
						spiral_phase = 1
						player.global_position = Vector3(15.5, 0.9, -2.2)
						player.cam_yaw = 0.0
						player.rotation.y = 0.0
						player.cam_pitch = -0.05
						player.spiral_unlocked_floor = 1
						player.spiral_unlocked_count = 4
						player.select_weapon("dualswords")
					else:
						player.global_position = _get_player_spawn_pos(current_level)
						player.cam_yaw = 0.0
						player.rotation.y = 0.0
						player.cam_pitch = 0.0
					player.velocity = Vector3.ZERO
				flow_phase = 3
				var hs_pct: int = int(round((float(wave_headshots) / float(maxi(1, wave_kills))) * 100.0))
				var elapsed_s: float = maxf(0.1, float(Time.get_ticks_msec() - wave_start_ms) / 1000.0)
				var destr_pct: int = int(clampf(destruction_points, 0.0, 100.0))
				var stats_line := "Kills: %d (%d total)  |  Headshots: %d (%d%% · %d total)\nBest Combo: %dx  |  Time: %.1fs  |  Destruction: %d%%  |  Score: %d" % [
					wave_kills, total_kills, wave_headshots, hs_pct, headshots, wave_best_combo, elapsed_s, destr_pct, score
				]
				print("MAP_CLEARED map=%s wave=%d kills=%d hs=%d hs_pct=%d%% total_kills=%d total_hs=%d combo=%dx time=%.1fs destr=%d%% score=%d" % [
					current_level, wave, wave_kills, wave_headshots, hs_pct, total_kills, headshots, wave_best_combo, elapsed_s, destr_pct, score
				])
				if hud != null:
					flow_timer = 3.4
					hud.set_fade(0.92)
					var next_txt: String = ("Next Map: %s" % next_lvl.to_upper()) if random_map_mode else ("Map: %s (Fresh Reset)" % next_lvl.to_upper())
					hud.show_phase_feedback("Wave %d Cleared — %s" % [wave, next_txt], stats_line)
				else:
					flow_timer = 0.8
				show_banner("MAP: %s" % next_lvl.to_upper(), Color(0.28, 1.0, 0.72))
		elif flow_phase == 3:
			flow_timer -= real_dt
			if hud != null:
				hud.set_fade(1.0) # Keep screen pitch black until ALL enemies & geometry finish loading!
			if flow_timer <= 0.0:
				wave += 1
				wave_cooldown = 0.0
				spawn_wave(wave)
				flow_phase = 4
				flow_timer = 0.35

	# Update Attack Dogs (Labrador Retriever sprints to target & bites off the exact struck limb!)
	for i in range(attack_dogs.size() - 1, -1, -1):
		var dg: Dictionary = attack_dogs[i]
		var dn: Node3D = dg["node"]
		dg["life"] = float(dg["life"]) - delta
		if float(dg["life"]) <= 0.0 or not is_instance_valid(dn):
			if is_instance_valid(dn):
				dn.queue_free()
			attack_dogs.remove_at(i)
			continue
		var gt: float = float(dg["gallop_t"]) + delta * 17.0
		dg["gallop_t"] = gt
		var ph: int = int(dg["phase"])
		if ph == 0:
			var tgt: Enemy = dg["target"]
			if not is_instance_valid(tgt) or tgt.dying:
				tgt = null
				var best_d := 1e9
				for e in enemies:
					if is_instance_valid(e) and not e.dying:
						var ed := Vector2(e.global_position.x - dn.position.x, e.global_position.z - dn.position.z).length()
						if ed < best_d:
							best_d = ed
							tgt = e
				dg["target"] = tgt
			var cur_dir: Vector3 = dg["dir"]
			if tgt != null:
				var to_t := Vector3(tgt.global_position.x - dn.position.x, 0.0, tgt.global_position.z - dn.position.z)
				var dist := to_t.length()
				if dist > 0.01:
					cur_dir = cur_dir.lerp(to_t.normalized(), minf(1.0, delta * 9.5)).normalized()
					dg["dir"] = cur_dir
				if dist < 1.85:
					# LUNGE & BITE OFF THE STRUCK PART!
					dg["phase"] = 1
					dg["phase_t"] = 0.0
					var bh: float = float(dg["bite_h"])
					var bite_pt := tgt.global_position + Vector3(0.0, bh, 0.0)
					var is_hs: bool = tgt.is_headshot_pos(bite_pt) if tgt.has_method("is_headshot_pos") else false
					tgt.take_damage(95.0 if is_hs else 75.0, is_hs, bite_pt, cur_dir)
					play_sfx("claw")
					spawn_blood_spray(bite_pt, is_hs, cur_dir)
					show_banner("WOOF! BITTEN OFF!", Color(0.95, 0.72, 0.34))
					continue
			dn.position += cur_dir * (22.0 * delta)
			dn.position.y = absf(sin(gt)) * 0.24 # Lively bounding gallop!
			dn.look_at(dn.position + cur_dir, Vector3.UP)
			dn.rotation.x = sin(gt) * 0.18
			dn.rotation.z = sin(gt * 0.5) * 0.08
		elif ph == 1:
			var pt: float = float(dg["phase_t"]) + delta
			dg["phase_t"] = pt
			var u: float = minf(1.0, pt / 0.35)
			dn.position.y = sin(u * PI) * float(dg["bite_h"]) * 0.72
			dn.rotation.x = lerpf(0.38, -0.25, u)
			if pt >= 0.35:
				dg["phase"] = 2
				dg["phase_t"] = 0.0
		else:
			var pt2: float = float(dg["phase_t"]) + delta
			dg["phase_t"] = pt2
			var d_out: Vector3 = dg["dir"]
			dn.position += d_out * (16.0 * delta)
			dn.position.y = absf(sin(gt)) * 0.18
			dn.rotation.x = sin(gt) * 0.14
			if pt2 >= 0.8:
				dn.queue_free()
				attack_dogs.remove_at(i)

	# Update Land Sharks (swim through concrete -> home -> breach upward & swallow enemy!)
	for i in range(land_sharks.size() - 1, -1, -1):
		var ls: Dictionary = land_sharks[i]
		var sn: Node3D = ls["node"]
		ls["life"] = float(ls["life"]) - delta
		if float(ls["life"]) <= 0.0 or not is_instance_valid(sn):
			if is_instance_valid(sn):
				sn.queue_free()
			land_sharks.remove_at(i)
			continue
		if int(ls["phase"]) == 0:
			# Find nearest living enemy
			var tgt: Enemy = null
			var best_d := 1e9
			for e in enemies:
				if is_instance_valid(e) and not e.dying:
					var ed := Vector2(e.global_position.x - sn.position.x, e.global_position.z - sn.position.z).length()
					if ed < best_d:
						best_d = ed
						tgt = e
			var cur_dir: Vector3 = ls["dir"]
			if tgt != null:
				var desired := Vector3(tgt.global_position.x - sn.position.x, 0.0, tgt.global_position.z - sn.position.z).normalized()
				cur_dir = cur_dir.lerp(desired, minf(1.0, delta * 6.5)).normalized()
				ls["dir"] = cur_dir
				if best_d < 2.2:
					# BREACH! Erupt straight up out of the floor and swallow the enemy!
					ls["phase"] = 1
					ls["breach_t"] = 0.0
					ls["target"] = tgt
					sn.position = Vector3(tgt.global_position.x, 0.0, tgt.global_position.z)
					spawn_physics_debris(sn.position + Vector3(0, 0.3, 0), Vector3.UP, 10, true)
					spawn_shockwave(sn.position + Vector3(0, 0.25, 0), Color(0.32, 0.85, 1.0), 4.5)
					if bool(ls.get("sticky_mode", false)):
						# Landshark Sticky Grenade: breach & plant live sticky grenade onto enemy instead of biting!
						var sp_p := Projectile.new()
						add_child(sp_p)
						sp_p.setup("sticky", tgt.global_position + Vector3(0.0, 1.15, 0.0), Vector3.ZERO, true, 210.0, self)
						sp_p.stuck_target = tgt
						sp_p.stuck_offset = Vector3(0.0, 1.15, 0.0)
						sp_p.stuck_fuse = 0.75 # 40% shorter (1.25 -> 0.75)
						play_sfx("sticky_attach", -24.0) # Deep muffled sticky thud at 10% volume!
						show_banner("LANDSHARK STICKY ARMED!", Color(0.22, 0.98, 0.48))
					else:
						play_sfx("claw") # Snappy shark breach bite instead of explosion SFX
						tgt.take_damage(999.0, false, tgt.global_position + Vector3(0, 1.0, 0), Vector3.UP)
						show_banner("LANDSHARK — DEVOURED!!", Color(0.28, 0.92, 1.0))
					continue
			sn.position += cur_dir * (24.0 * delta)
			sn.look_at(sn.position + cur_dir, Vector3.UP)
			ls["dust_timer"] = float(ls["dust_timer"]) - delta
			if float(ls["dust_timer"]) <= 0.0:
				ls["dust_timer"] = 0.06
				spawn_smoke_puff(sn.position + Vector3(0, 0.25, 0), 0.72, Color(0.78, 0.82, 0.82, 0.38))
		else:
			# Dramatic breach jump arc (erupts upward 3.2m then dives back into concrete!)
			var bt: float = float(ls["breach_t"]) + delta
			ls["breach_t"] = bt
			var u := bt / 0.95
			if u >= 1.0:
				sn.queue_free()
				land_sharks.remove_at(i)
			else:
				sn.position.y = sin(u * PI) * 3.4
				sn.rotation.x = lerpf(deg_to_rad(75), deg_to_rad(-75), u)

	# Update Molotov burning fire pools (damage-over-time + flickering light!)
	for i in range(fire_pools.size() - 1, -1, -1):
		var pool: Dictionary = fire_pools[i]
		pool["life"] = float(pool["life"]) - delta
		pool["tick"] = float(pool["tick"]) - delta
		var pn: Node3D = pool["node"]
		var pl: OmniLight3D = pool["light"]
		if float(pool["life"]) <= 0.0 or not is_instance_valid(pn):
			if is_instance_valid(pn):
				pn.queue_free()
			fire_pools.remove_at(i)
			continue
		if is_instance_valid(pl):
			var t_sec: float = Time.get_ticks_msec() * 0.001 + float(pool.get("phase", 0.0))
			var flicker: float = sin(t_sec * 17.3) * 0.85 + sin(t_sec * 31.7) * 0.45 + sin(t_sec * 7.1) * 0.35
			var fade: float = clampf(float(pool["life"]) / 1.2, 0.0, 1.0)
			pl.light_energy = maxf(0.5, (5.5 + flicker) * fade)
		if float(pool["tick"]) <= 0.0:
			pool["tick"] = 0.35
			var ppos: Vector3 = pool["pos"]
			var prad: float = pool["radius"]
			for e in enemies:
				if is_instance_valid(e) and not e.dying and e.global_position.distance_to(ppos) < prad:
					e.last_hit_kind = "fire"
					e.take_damage(26.0, false, e.global_position + Vector3(0, 0.8, 0), Vector3.ZERO)

	# Auto-collect Medkits
	for i in range(medkits.size() - 1, -1, -1):
		var m: Node3D = medkits[i]
		if not is_instance_valid(m):
			medkits.remove_at(i)
			continue
		m.rotation.y += delta * 2.5
		if m.global_position.distance_to(player.global_position) < 2.2:
			player.painkillers += 1
			play_sfx("heal")
			show_banner("+1 PAINKILLER", Color(0.22, 0.74, 0.97))
			m.queue_free()
			medkits.remove_at(i)

	# Auto-collect Healing / Biomass Orbs (gentle magnet pull < 7.0m, instant pickup < 3.0m)
	for i in range(biomass_orbs.size() - 1, -1, -1):
		var o: Node3D = biomass_orbs[i]
		if not is_instance_valid(o):
			biomass_orbs.remove_at(i)
			continue
		var odist: float = o.global_position.distance_to(player.global_position)
		if odist < 3.0:
			o.queue_free()
			biomass_orbs.remove_at(i)
			player.hp = minf(player.max_hp, player.hp + 25.0)
			player.biomass = minf(100.0, player.biomass + 35.0)
			show_banner("PICKUP! +25 HP", Color(0.29, 0.87, 0.5))
			spawn_shockwave(player.global_position, Color(0.22, 0.85, 0.45), 2.8)
		elif odist < 7.0:
			var ptarget := player.global_position + Vector3(0, 1.0, 0)
			o.global_position = o.global_position.lerp(ptarget, minf(1.0, real_dt * 6.5))

	# Disco Level beat-reactive LED floor, pulsing colorful lights & spinning disco ball!
	if current_level == "disco":
		disco_beat_t += real_dt * 2.1 # ~126 BPM pulse
		var beat_step: int = int(disco_beat_t)
		var beat_frac: float = disco_beat_t - float(beat_step)
		var pulse: float = pow(1.0 - beat_frac, 2.2) # Sharp kick pulse on every beat!
		if disco_ball != null and is_instance_valid(disco_ball):
			disco_ball.rotation.y += real_dt * 0.65
		for tinfo in disco_tiles:
			var tmat: StandardMaterial3D = tinfo["mat"]
			var ph: int = int(tinfo["phase"])
			var col: Color = DISCO_PALETTE[(ph + beat_step) % DISCO_PALETTE.size()]
			var on_beat: bool = ((ph + beat_step) % 2 == 0)
			tmat.albedo_color = col * (0.85 if on_beat else 0.32)
			tmat.emission = col
			tmat.emission_energy_multiplier = (0.55 + pulse * 2.85) if on_beat else (0.28 + pulse * 0.75)
		for li in range(disco_lights.size()):
			var dl: OmniLight3D = disco_lights[li]
			if is_instance_valid(dl):
				dl.light_color = DISCO_PALETTE[(li + beat_step) % DISCO_PALETTE.size()]
				dl.light_energy = 1.6 + pulse * 3.6

	# Update Ripples, Shockwaves & Bouncing Marble Debris
	for i in range(active_fx.size() - 1, -1, -1):
		var fx: Dictionary = active_fx[i]
		var n: Node3D = fx["node"]
		fx["life"] -= delta
		if fx["life"] <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			active_fx.remove_at(i)
			continue
		var t: float = 1.0 - (float(fx["life"]) / float(fx["max_life"]))
		if fx["type"] == "light":
			var ln: OmniLight3D = fx["light"]
			ln.light_energy = 18.0 * (1.0 - t) * (1.0 - t)
		elif fx["type"] == "particle":
			pass # GPU particle emitter self-runs and is freed when life expires
		elif fx["type"] == "ripple":
			var sc: float = 1.0 + t * float(fx["max_scale"])
			n.scale = Vector3(sc, sc, sc)
			var mat: StandardMaterial3D = fx["mat"]
			mat.albedo_color.a = (1.0 - t) * 0.65
		else:
			var vel: Vector3 = fx["vel"]
			vel.y -= 20.0 * delta
			n.position += vel * delta
			n.rotate_x(8.0 * delta)
			n.rotate_y(6.0 * delta)
			if n.position.y < 0.1 and vel.y < 0.0:
				n.position.y = 0.1
				vel.y *= -0.38
				vel.x *= 0.65
				vel.z *= 0.65
			fx["vel"] = vel
