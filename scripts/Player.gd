extends CharacterBody3D
class_name Player

## Articulated 3D TPS Player (Schwarz):
## Over-the-Shoulder SpringArm3D camera, 3D Wallrunning, Double Jump,
## Bullet Time (0.224x world / 0.464x player), Shootdodge, Dual Pistols + Reload,
## Bio-Claws, Hammerfists, Rocket Launcher, Grenades, Consume, Devastator & Painkillers.

var main_ref: Node = null

var hp: float = 100.0
var max_hp: float = 100.0
var ammo: int = 24
var max_ammo: int = 24
var reload_timer: float = 0.0
var bullet_time: float = 8.0
var max_bullet_time: float = 8.0
var biomass: float = 0.0
var grenades: int = 5
var rockets: int = 5
var painkillers: int = 2
# Per-mode player model override (keeps all non-Thor modes 100% isolated on Soldier.glb!)
const DEFAULT_PLAYER_MODEL_PATH := "res://assets/models/Soldier.glb"
const THOR_PLAYER_MODEL_PATH := "res://assets/models/thor_player.glb" # Rigged 22-bone Mixamo Thor skin for THOR EXPERIENCE!
static var pending_player_model_path: String = ""
var active_player_model_path: String = DEFAULT_PLAYER_MODEL_PATH

static func get_model_path_for_mode(mode: String) -> String:
	if mode == "thor_experience" and THOR_PLAYER_MODEL_PATH != "" and ResourceLoader.exists(THOR_PLAYER_MODEL_PATH):
		return THOR_PLAYER_MODEL_PATH
	return DEFAULT_PLAYER_MODEL_PATH
const WEAPON_ORDER := [
	# Sorted by projectile speed (melee/special -> thrown/arc -> bows -> pistols/SMG -> rifles -> sniper/beam)
	"melee_fists", "dualswords", "riot_shield", "mjolnir",
	"dog", "cat", "landshark", "landshark_sticky",
	"molotov", "sticky", "proximity_mine", "sentry_turret", "golden_turret", "domino", "paintball", "flamethrower", "saw", "boomerang", "knife", "glass_bottle", "shuriken", "rocket",
	"balloon_crossbow", "firecrossbow", "crossbow", "bow",
	"silenced_pistol", "shotgun", "uzi", "pistols", "nailgun", "revolver",
	"mg", "heavy_mg", "sniper", "emp", "railgun", "telekinesis"
]
const WEAPON_LABELS := {
	"pistols": "DUAL PISTOLS",
	"mg": "ASSAULT RIFLE",
	"heavy_mg": "HEAVY MG (200 ROUNDS)",
	"knife": "THROWING KNIFE",
	"glass_bottle": "GLASS BOTTLE",
	"boomerang": "BOOMERANG",
	"molotov": "MOLOTOV",
	"rocket": "ROCKET LAUNCHER",
	"sniper": "SNIPER (WALLBANG)",
	"nailgun": "NAILGUN (WALL-PIN)",
	"shotgun": "SHOTGUN",
	"harpoon": "HARPOON",
	"saw": "SAW BLADE (3x RICOCHET)",
	"uzi": "DUAL UZI",
	"emp": "EMP CANNON",
	"sticky": "STICKY GRENADES",
	"proximity_mine": "PROXIMITY MINE",
	"sentry_turret": "SENTRY TURRET",
	"golden_turret": "GOLDEN TURRET",
	"domino": "DOMINO LAUNCHER",
	"paintball": "PAINTBALL GUN",
	"railgun": "RAILGUN",
	"telekinesis": "TELEKINESIS GUN",
	"shuriken": "SHURIKEN BURST",
	"flamethrower": "FLAMETHROWER",
	"bow": "BOW & ARROW",
	"crossbow": "EXPLOSIVE CROSSBOW",
	"firecrossbow": "FIRE CROSSBOW",
	"balloon_crossbow": "BALLOON CROSSBOW",
	"revolver": "REVOLVER (.44 MAGNUM)",
	"silenced_pistol": "SILENCED PISTOL (12 SHOTS)",
	"landshark": "LAND SHARK GUN",
	"landshark_sticky": "LANDSHARK STICKY",
	"dog": "DOG ATTACK (LABRADOR)",
	"cat": "CAT (LASER POINTER)",
	"dualswords": "DUAL SWORDS (AUTO-DEFLECT)",
	"melee_fists": "MARTIAL ARTS (COMBO)",
	"riot_shield": "RIOT SHIELD (BLOCK & DASH)",
	"mjolnir": "MJÖLNIR"
}
var weapon: String = "pistols" # 1..33
var spiral_unlocked_floor: int = 1
var spiral_unlocked_count: int = 4 # 4 melee start weapons after rooftop intro, +1 weapon per Spiral Phase (1..30 -> 33 total!)
const SPIRAL_UNLOCK_QUEUE := [
	# Phase 0 (after clearing 40 rooftop guards) -> 4 start weapons:
	"melee_fists", "dualswords", "riot_shield", "mjolnir",
	# +1 weapon after each Spiral Phase (all weapons preserved for spiral_levels & all_guns!):
	"pistols", "silenced_pistol", "revolver", "knife",
	"uzi", "mg", "shotgun", "boomerang",
	"sniper", "nailgun", "shuriken", "bow",
	"molotov", "flamethrower", "saw", "firecrossbow",
	"balloon_crossbow", "sticky",
	"heavy_mg", "crossbow", "rocket",
	"emp", "railgun",
	"landshark", "dog", "landshark_sticky",
]

const WEAPON_DESC_EN := {
	"pistols": "Dual 9mm handguns. Balanced, fast, and reliable.",
	"silenced_pistol": "Suppressed 12-round sidearm. Quiet precision shots.",
	"revolver": "Heavy .44 Magnum with massive single-shot punch.",
	"knife": "Silent throwing blade. Pins enemies cleanly.",
	"glass_bottle": "Green glass bottle that shatters into glittering shards and stuns foes.",
	"uzi": "Twin rapid-fire SMGs built to shred close rooms.",
	"mg": "Full-auto rifle for sustained suppression fire.",
	"shotgun": "Brutal close-quarters scattergun for tight corners.",
	"boomerang": "Curving blade that hits enemies behind cover.",
	"sniper": "Wall-piercing precision rifle. One-shot headshots.",
	"nailgun": "Fires steel nails that pin limbs to concrete.",
	"shuriken": "Fast 3-star burst thrown in a tight forward line.",
	"bow": "Deadly silent bow with crisp pinpoint accuracy.",
	"molotov": "Glass firebomb that forces squads out of cover.",
	"flamethrower": "Long-range stream of burning fuel with gravity arc.",
	"saw": "Spinning blade that ricochets 3 times off concrete.",
	"firecrossbow": "Crossbow firing blazing bolts that ignite floors.",
	"harpoon": "Heavy iron bolt that reels in or impales targets.",
	"balloon_crossbow": "Inflates a balloon to lift enemies 3m before falling.",
	"sticky": "Adhesive grenades that cling to walls and enemies.",
	"proximity_mine": "Sticks to floors or walls. Detonates when enemies step near.",
	"sentry_turret": "Deploys a rotating twin-barrel turret that tracks and shoots foes.",
	"golden_turret": "Deploy a golden turret and pick ANY weapon from the wheel to mount!",
	"domino": "LMB: Place giant 5m dominoes. RMB: Explosive DASH to topple the chain!",
	"paintball": "Splatters vibrant neon paint across walls, floors, and foes.",
	"heavy_mg": "200-round beast that suppresses entire squads.",
	"crossbow": "Explosive-tipped bolts for heavy armored targets.",
	"rocket": "Shoulder-fired launcher with massive blast radius.",
	"emp": "Disables shields, drones, and electronic hazards.",
	"railgun": "Hyper-velocity beam piercing cover in a line.",
	"telekinesis": "Pure precision. Headshots explode instantly. Misses do nothing.",
	"landshark": "Summons a concrete-tunneling shark to devour foes.",
	"dog": "Whistle for a loyal Labrador to tear off a target limb.",
	"cat": "Right-click toggles a laser pointer. Your cat sprints and bites foes every 1s.",
	"landshark_sticky": "Sticks to any foe or boss and triggers shark panic.",
	"melee_fists": "Fast martial-arts combo strikes at close range.",
	"dualswords": "Twin blades with auto-deflect against gunfire.",
	"riot_shield": "Auto-blocks frontal shots; attack to dash & sever.",
	"mjolnir": "Throws a spinning lightning hammer 8m that erupts in a shock sphere and returns.",
}

func unlock_next_spiral_weapon_info() -> Dictionary:
	if spiral_unlocked_count < SPIRAL_UNLOCK_QUEUE.size():
		var w: String = SPIRAL_UNLOCK_QUEUE[spiral_unlocked_count]
		spiral_unlocked_count += 1
		return {
			"id": w,
			"name": str(WEAPON_LABELS.get(w, w)),
			"desc": str(WEAPON_DESC_EN.get(w, "New tactical weapon unlocked.")),
		}
	return {}

func unlock_next_spiral_weapon() -> String:
	var info := unlock_next_spiral_weapon_info()
	return str(info.get("name", ""))

func get_weapon_floor(w: String) -> int:
	var idx: int = SPIRAL_UNLOCK_QUEUE.find(w)
	if idx < 0 or idx < 4:
		return 1
	return idx - 2 # Phase when unlocked (approximate display)

var exp_unlocked_weapons: Array[String] = ["melee_fists", "dualswords", "riot_shield", "knife", "silenced_pistol"]
var exp_pistol_reserve_mags: int = 0
var zip_charges_left: int = 999

func is_weapon_unlocked(w: String) -> bool:
	if w == "telekinesis" or w == "proximity_mine" or w == "paintball" or w == "cat" or w == "glass_bottle" or w == "sentry_turret" or w == "golden_turret" or w == "domino":
		return main_ref != null and "game_mode" in main_ref and main_ref.game_mode == "all_guns"
	if main_ref == null:
		return true
	if "game_mode" in main_ref and main_ref.game_mode == "thor_experience":
		return (w == "mjolnir")
	if "game_mode" in main_ref and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"]:
		if w == "dualswords" and "wave" in main_ref and int(main_ref.wave) >= 2:
			return false
		if w == "knife":
			return true
		return w in exp_unlocked_weapons
	if "game_mode" in main_ref and main_ref.game_mode == "all_guns":
		return true
	if not ("current_level" in main_ref) or main_ref.current_level != "spiral":
		return true
	var idx: int = SPIRAL_UNLOCK_QUEUE.find(w)
	if idx < 0:
		return true
	return idx < spiral_unlocked_count

func _update_spiral_unlocks() -> void:
	# Weapons unlock after each completed Spiral Phase (1..30) instead of raw Y-height!
	pass

var jumps_left: int = 2
var wall_running: bool = false
var wall_normal: Vector3 = Vector3.ZERO
var wall_kick_lock: float = 0.0
var shootdodge_timer: float = 0.0
var slide_timer: float = 0.0
var zip_active: bool = false
var zip_phase: int = 0 # 0=idle, 1=flying, 2=latching, 3=pulling
var zip_hook_pos: Vector3 = Vector3.ZERO
var zip_latch_timer: float = 0.0
var zip_target: Vector3 = Vector3.ZERO
var zip_cable_mesh: MeshInstance3D = null
var zip_hook_mesh: Node3D = null
var zip_hook_collar_mat: StandardMaterial3D = null
var zip_hook_spin: float = 0.0
var roll_timer: float = 0.0
var roll_duration: float = 0.68
var roll_dir_x: float = 0.0 # +1 backward dive, -1 forward dive (Max Payne horizontal pose)
var roll_dir_z: float = 0.0 # +1 left side dive, -1 right side dive
var player_skel: Skeleton3D = null
var player_ragdoll: RigidBody3D = null
var gunfu_cooldown: float = 0.0
var shuriken_burst_left: int = 0
var shuriken_burst_timer: float = 0.0
var shuriken_burst_dir: Vector3 = Vector3.FORWARD
var sword_deflect_timer: float = 0.0
var sword_deflect_side: float = 1.0
var sword_combo_idx: int = 0
var melee_combo_idx: int = 0
var melee_windup_timer: float = 0.0
var melee_active_timer: float = 0.0
var melee_active_duration: float = 0.45
var melee_active_dmg: float = 42.0
var melee_active_radius: float = 0.5
var melee_active_clip: String = ""
var melee_hit_enemies: Array = []
var prev_right_tip: Vector3 = Vector3.ZERO
var prev_left_tip: Vector3 = Vector3.ZERO
var blade_tips_valid: bool = false
var sword_trail_mesh: MeshInstance3D = null
var sword_trail_im: ImmediateMesh = null
var sword_trail_points: Array = [] # [hilt, tip, life]
var shield_hit_enemies: Array = []
var debug_melee_hitbox: bool = false
var require_fire_release: bool = false
var martial_arts_hitbox_mesh: MeshInstance3D = null
var martial_arts_hitbox_mat: StandardMaterial3D = null
var used_ninja_jump: bool = false
var pending_throw_timer: float = 0.0
var pending_throw_cb: Callable = Callable()
var throw_anim_boost_timer: float = 0.0
var throw_cooldown: float = 0.0
var fire_cooldown: float = 0.0
var recoil: float = 0.0
var shake: float = 0.0
var shake_time: float = 0.0
var shake_noise: FastNoiseLite = FastNoiseLite.new()
var gun_hand: float = 1.0
var footstep_timer: float = 0.0
var wall_dust_timer: float = 0.0
var squash_y: float = 1.0
var was_on_floor: bool = true
var prev_move_spd: float = 0.0
var anim_time: float = 0.0
var cam_yaw: float = 0.0
var cam_pitch: float = -0.1
var cam_roll: float = 0.0
var bt_active: bool = false
var sniper_scoped: bool = false
var gravity_held_body: RigidBody3D = null
var gravity_grab_cooldown: float = 0.0
var gravity_gun_rig: Node3D = null
var gravity_claws: Array[Node3D] = []
var gravity_core_light: OmniLight3D = null
var gravity_claw_kick: float = 0.0
var gravity_beam_mesh: MeshInstance3D = null
var gravity_beam_im: ImmediateMesh = null
var gravity_beam_mat: StandardMaterial3D = null
var gravity_grab_light: OmniLight3D = null
static var shared_grav_impact_script: GDScript = null
var infinite_bt: bool = false
var infinite_fire: bool = false
var autopilot_enabled: bool = false
var _ap_move_dir: Vector3 = Vector3.ZERO
var _ap_strafe_sign: float = 1.0
var _ap_strafe_timer: float = 1.8
var _ap_want_bt: bool = false

var cam_pivot: Node3D = null
var spring_arm: SpringArm3D = null
var shoulder_side: float = 1.0 # +1.0 = right (+0.75m), -1.0 = left (-0.75m), toggled with [Q]
var camera: Camera3D = null
var flashlight: SpotLight3D = null
var flashlight_on: bool = true
var knife_arc_mesh: MeshInstance3D = null
var knife_arc_im: ImmediateMesh = null
var knife_arc_marker: MeshInstance3D = null
var knife_arc_marker_mat: StandardMaterial3D = null
var knife_arc_mat: ShaderMaterial = null
var knife_arc_alpha: float = 0.0
const BOW_WEAPONS := ["bow", "crossbow", "firecrossbow", "balloon_crossbow"]
var bow_drawing: bool = false
var bow_draw_time: float = 0.0
const WEAPON_MAG_SIZES := {
	"uzi": 48,
	"shotgun": 8,
	"sniper": 5,
	"nailgun": 30,
	"emp": 6,
	"railgun": 3,
	"telekinesis": 6,
	"flamethrower": 60,
	"harpoon": 4,
	"bow": 12,
	"crossbow": 6,
	"firecrossbow": 6,
	"balloon_crossbow": 6,
	"knife": 5,
	"glass_bottle": 6,
	"boomerang": 2,
	"molotov": 3,
	"sticky": 4,
	"proximity_mine": 5,
	"sentry_turret": 3,
	"golden_turret": 2,
	"domino": 99,
	"paintball": 60,
	"shuriken": 6,
	"saw": 4,
}
var weapon_ammo_cache: Dictionary = {}
var weapon_reserve_cache: Dictionary = {}

func get_mag_size(w: String) -> int:
	if WEAPON_MAG_SIZES.has(w):
		return int(WEAPON_MAG_SIZES[w])
	match w:
		"revolver":
			return 6
		"silenced_pistol":
			return 12
		"heavy_mg":
			return 200
		"rocket":
			return 1
		_:
			return 24
var rig_root: Node3D = null
var anim_player: AnimationPlayer = null
var anim_tree: AnimationTree = null
var current_blend_pos: Vector2 = Vector2.ZERO
var current_anim_ts: float = 1.0
var current_anim_state: String = "walk"
var airborne_time: float = 0.0
var current_anim: String = ""
const MIN_AIRBORNE_TIME: float = 0.1
const MAX_TRAUMA: float = 1.2
var pelvis: Node3D = null
var left_arm: Node3D = null
var right_arm: Node3D = null
var left_weapon: Node3D = null
var right_weapon: Node3D = null
var left_hand_attach: BoneAttachment3D = null
var right_hand_attach: BoneAttachment3D = null
var weapon_base_offset: Vector3 = Vector3(0.0, 0.08, 0.02)
var left_pistol_model: Node3D = null
var right_pistol_model: Node3D = null
var left_sword_mesh: MeshInstance3D = null
var right_sword_mesh: MeshInstance3D = null
var riot_shield_mesh: Node3D = null
var mjolnir_mesh: Node3D = null
var mjolnir_state: int = 0 # 0=HELD, 1=FLYING_OUT, 2=STUCK, 3=RETURNING
var mjolnir_throw_active: bool = false
var mjolnir_pos: Vector3 = Vector3.ZERO
var mjolnir_throw_dir: Vector3 = Vector3.FORWARD
var mjolnir_throw_spin: float = 0.0
var mjolnir_recall_total_dist: float = 1.0
var mjolnir_apex_fired: bool = false
var mjolnir_hit_out: Array = []
var mjolnir_hit_back: Array = []
var mjolnir_orb_mesh: Node3D = null
var mjolnir_orb_light: OmniLight3D = null
var mjolnir_orb_timer: float = 0.0
var mjolnir_orb_duration: float = 0.48
var mjolnir_orb_start_r: float = 0.40
var mjolnir_orb_end_r: float = 3.00
var mjolnir_orb_near_dmg: float = 150.0
var mjolnir_orb_far_dmg: float = 30.0
var mjolnir_orb_pos: Vector3 = Vector3.ZERO
var mjolnir_orb_hit_enemies: Array = []
var mjolnir_orb_hit_env: Array = []
# Second Mjölnir (Left Hand, RMB) — exact same throw/stick/pierce/recall/headshot mechanics!
var mjolnir_l_mesh: Node3D = null
var mjolnir_l_state: int = 0 # 0=HELD, 1=FLYING_OUT, 2=STUCK, 3=RETURNING
var mjolnir_l_pos: Vector3 = Vector3.ZERO
var mjolnir_l_throw_dir: Vector3 = Vector3.FORWARD
var mjolnir_l_throw_spin: float = 0.0
var mjolnir_l_recall_total_dist: float = 1.0
var mjolnir_l_hit_out: Array = []
var mjolnir_l_hit_back: Array = []
var bow_mesh: Node3D = null
var sticky_mesh: Node3D = null
var fc_weapon_models: Dictionary = {} # weapon_id -> Node3D (CC0 PBR weapon scenes)
var fc_weapon_scales: Dictionary = {} # weapon_id -> constant scale (never read back from rotated transform!)
var shield_raised: bool = false
var shield_dash_timer: float = 0.0
var shield_dash_dir: Vector3 = Vector3.ZERO
var shield_throw_active: bool = false
var shield_throw_t: float = 0.0
var shield_throw_duration: float = 0.75
var shield_throw_start: Vector3 = Vector3.ZERO
var shield_throw_dir: Vector3 = Vector3.FORWARD
var shield_throw_right: Vector3 = Vector3.RIGHT
var shield_throw_spin: float = 0.0
var shield_throw_hit_out: Array = []
var shield_throw_hit_back: Array = []
var rocket_model: Node3D = null
var left_leg: Node3D = null
var right_leg: Node3D = null
var accent_mat: StandardMaterial3D = null
var muzzle_light: OmniLight3D = null
var muzzle_flash_mesh: MeshInstance3D = null
var muzzle_timer: float = 0.0

func setup(p_main: Node) -> void:
	main_ref = p_main
	load_joy_bindings()
	load_key_bindings()
	collision_layer = 2 # Player
	collision_mask = 1 | 4 # World | Enemy (stops walking through living enemies!)
	# Smooth ramp climbing (curved spiral ramps & steep walkways never snag!)
	floor_max_angle = deg_to_rad(58.0)
	floor_snap_length = 0.35
	floor_constant_speed = true
	floor_stop_on_slope = true

	# Capsule collider snugly matching Xbot.glb silhouette & exact floor contact (bottom at y = 0.000)
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.44
	shape.height = 2.15
	col.position.y = 1.075
	col.shape = shape
	add_child(col)

	_build_articulated_rig()
	_build_camera_rig()
	select_weapon("pistols")

func _build_articulated_rig() -> void:
	rig_root = Node3D.new()
	add_child(rig_root)

	accent_mat = StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.22, 0.74, 0.97)
	accent_mat.emission_enabled = true
	accent_mat.emission = Color(0.22, 0.74, 0.97)
	accent_mat.emission_energy_multiplier = 2.4

	# Custom Mixamo Player Skin (respect pending_player_model_path for Thor Experience FIRST, else player_ch15.scn, else Soldier.glb!)
	var chosen_model_path := ""
	var is_custom_player := false
	if pending_player_model_path != "" and pending_player_model_path != DEFAULT_PLAYER_MODEL_PATH and ResourceLoader.exists(pending_player_model_path):
		chosen_model_path = pending_player_model_path
		is_custom_player = true
	elif ResourceLoader.exists("res://assets/models/player_ch15.scn"):
		chosen_model_path = "res://assets/models/player_ch15.scn"
		is_custom_player = true
	else:
		chosen_model_path = DEFAULT_PLAYER_MODEL_PATH
		is_custom_player = false
	active_player_model_path = chosen_model_path
	var xbot_scene: PackedScene = load(chosen_model_path)
	var skel: Skeleton3D = null
	if xbot_scene != null:
		var model: Node3D = xbot_scene.instantiate()
		model.name = "PlayerModelRoot"
		var m_sc: float = 1.04 if chosen_model_path == THOR_PLAYER_MODEL_PATH else (1.15 if is_custom_player else 1.18)
		model.scale = Vector3.ONE * m_sc
		model.rotation_degrees.y = 180.0 if is_custom_player else 0.0 # Mixamo +Z -> Godot Player -Z!
		rig_root.add_child(model)
		if not is_custom_player:
			_tint_player_meshes(model)
		skel = _find_skeleton(model)
		player_skel = skel
		if skel != null:
			var spm := SwordPitchModifier.new()
			spm.name = "SwordPitchModifier"
			spm.player_ref = self
			skel.add_child(spm)
		if skel != null and not is_custom_player:
			_attach_trenchcoat_and_shades(skel)
		anim_player = _find_anim_player(model)
		if anim_player == null and skel != null:
			anim_player = AnimationPlayer.new()
			anim_player.name = "AnimationPlayer"
			model.add_child(anim_player)
		if anim_player != null:
			if is_custom_player and skel != null:
				var raw_lib: AnimationLibrary = load("res://assets/animations/schwarz_anim_lib.tres") as AnimationLibrary
				var tmp_e: Node = load("res://scripts/Enemy.gd").new()
				var mapped_lib: AnimationLibrary = tmp_e.call("_get_remapped_lib", raw_lib, model, skel, chosen_model_path)
				tmp_e.free()
				if mapped_lib != null:
					if anim_player.has_animation_library(&"schwarz"):
						anim_player.remove_animation_library(&"schwarz")
					anim_player.add_animation_library(&"schwarz", mapped_lib)
			for aname in ["Idle", "Walk", "Run", "idle", "run"]:
				if anim_player.has_animation(aname):
					var a := anim_player.get_animation(aname)
					if a != null:
						a.loop_mode = Animation.LOOP_LINEAR
						for ti in range(a.get_track_count()):
							if a.track_get_type(ti) == Animation.TYPE_POSITION_3D and str(a.track_get_path(ti)).ends_with(":root"):
								for ki in range(a.track_get_key_count(ti)):
									var kv: Vector3 = a.track_get_key_value(ti, ki)
									a.track_set_key_value(ti, ki, Vector3(0.0, kv.y, 0.0))
			var start_a := "Idle" if anim_player.has_animation("Idle") else ("schwarz/pistol_idle" if anim_player.has_animation(&"schwarz/pistol_idle") else "idle")
			if anim_player.has_animation(start_a):
				current_anim = start_a
			_setup_animation_tree(model, anim_player)

	# Subtle contact blob shadow decal beneath player (inspired by tps-demo effects_shared/blob_shadow.tres)
	if main_ref != null and "blob_shadow_tex" in main_ref and main_ref.blob_shadow_tex != null:
		var bdec := Decal.new()
		bdec.texture_albedo = main_ref.blob_shadow_tex
		bdec.size = Vector3(1.15, 2.6, 1.15)
		bdec.position = Vector3(0.0, -0.35, 0.0)
		bdec.modulate = Color(1, 1, 1, 0.72)
		bdec.cull_mask = 1
		add_child(bdec)

	shake_noise.seed = randi()
	shake_noise.fractal_octaves = 1
	shake_noise.fractal_lacunarity = 1.0

	# Subtle rim/backlight so the player's silhouette & armor details stay readable in dark shadow pools
	var rim_fill := OmniLight3D.new()
	rim_fill.position = Vector3(0.0, 2.1, 1.35)
	rim_fill.light_color = Color(0.72, 0.86, 0.84)
	rim_fill.light_energy = 0.72
	rim_fill.omni_range = 3.8
	rim_fill.shadow_enabled = false
	rig_root.add_child(rim_fill)

	# Attach weapons directly to Xbot's Mixamo hand bones so they never float in mid-air!
	left_weapon = Node3D.new()
	right_weapon = Node3D.new()

	var lh_bone := "hand.L" if (skel != null and skel.find_bone("hand.L") >= 0) else "mixamorig_LeftHand"
	var rh_bone := "hand.R" if (skel != null and skel.find_bone("hand.R") >= 0) else "mixamorig_RightHand"
	if skel != null and skel.find_bone(lh_bone) >= 0 and skel.find_bone(rh_bone) >= 0:
		left_hand_attach = BoneAttachment3D.new()
		left_hand_attach.bone_name = lh_bone
		skel.add_child(left_hand_attach)
		left_hand_attach.add_child(left_weapon)
		left_weapon.position = weapon_base_offset
		left_weapon.rotation_degrees = Vector3(0.0, 0.0, 0.0)

		right_hand_attach = BoneAttachment3D.new()
		right_hand_attach.bone_name = rh_bone
		skel.add_child(right_hand_attach)
		right_hand_attach.add_child(right_weapon)
		right_weapon.position = weapon_base_offset
		right_weapon.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	else:
		# Fallback if skeleton is missing
		left_weapon.position = Vector3(-0.46, 1.08, -0.36)
		rig_root.add_child(left_weapon)
		right_weapon.position = Vector3(0.46, 1.08, -0.36)
		rig_root.add_child(right_weapon)

	var pistol_scene: PackedScene = load("res://assets/models/scifi_pistol1.glb")
	if pistol_scene != null:
		left_pistol_model = pistol_scene.instantiate()
		left_pistol_model.scale = Vector3.ONE * 0.037 # 20% scale compensated for 1.18x rig
		left_pistol_model.rotation_degrees = Vector3(-90, 0, 180)
		left_weapon.add_child(left_pistol_model)

		right_pistol_model = pistol_scene.instantiate()
		right_pistol_model.scale = Vector3.ONE * 0.037 # 20% scale compensated for 1.18x rig
		right_pistol_model.rotation_degrees = Vector3(-90, 0, 180)
		right_weapon.add_child(right_pistol_model)

	var gun_scene: PackedScene = load("res://assets/models/scifi_gun1.glb")
	if gun_scene != null:
		rocket_model = gun_scene.instantiate()
		rocket_model.scale = Vector3.ONE * 0.047 # 20% scale compensated for 1.18x rig
		rocket_model.rotation_degrees = Vector3(-90, 0, 180)
		rocket_model.visible = false
		right_weapon.add_child(rocket_model)

	# Detailed 3D Tactical Katanas for Dual Swords (grip, pommel, tsuba guard, habaki, steel blade, edge & tip!)
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.76, 0.80, 0.84)
	steel_mat.metallic = 0.96
	steel_mat.roughness = 0.16
	var edge_mat := StandardMaterial3D.new()
	edge_mat.albedo_color = Color(0.92, 0.98, 0.96)
	edge_mat.metallic = 1.0
	edge_mat.roughness = 0.06
	edge_mat.emission_enabled = true
	edge_mat.emission = Color(0.22, 1.0, 0.72)
	edge_mat.emission_energy_multiplier = 1.25
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.08, 0.08, 0.09)
	grip_mat.roughness = 0.88
	var guard_mat := StandardMaterial3D.new()
	guard_mat.albedo_color = Color(0.18, 0.20, 0.22)
	guard_mat.metallic = 0.90
	guard_mat.roughness = 0.28
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.84, 0.68, 0.28)
	brass_mat.metallic = 0.92
	brass_mat.roughness = 0.24

	var katana_res: Mesh = load("res://assets/weapons/styloo/katana.res")
	var axe_res: Mesh = load("res://assets/weapons/styloo/axe.res")

	var build_katana := func(x_off: float) -> MeshInstance3D:
		# Sleek 1:1 real-world tactical katana (fixed scale = 1.0, blade points forward -Z!)
		var root_mi := MeshInstance3D.new()
		root_mi.visible = false
		root_mi.position = Vector3(x_off, 1.18, -0.52)
		add_child(root_mi)
		# Slim dark wrapped grip (tsuka) extending slightly back (+Z)
		var grip := MeshInstance3D.new()
		var gm := CylinderMesh.new(); gm.top_radius = 0.017; gm.bottom_radius = 0.019; gm.height = 0.26; gm.radial_segments = 10
		grip.mesh = gm; grip.material_override = grip_mat
		grip.rotation_degrees = Vector3(90, 0, 0); grip.position = Vector3(0, 0, 0.06)
		root_mi.add_child(grip)
		# Pommel cap (kashira)
		var pom := MeshInstance3D.new()
		var pm := CylinderMesh.new(); pm.top_radius = 0.021; pm.bottom_radius = 0.018; pm.height = 0.026; pm.radial_segments = 10
		pom.mesh = pm; pom.material_override = brass_mat
		pom.rotation_degrees = Vector3(90, 0, 0); pom.position = Vector3(0, 0, 0.195)
		root_mi.add_child(pom)
		# Sleek oval guard (tsuba)
		var guard := MeshInstance3D.new()
		var tm := CylinderMesh.new(); tm.top_radius = 0.052; tm.bottom_radius = 0.052; tm.height = 0.014; tm.radial_segments = 12
		guard.mesh = tm; guard.material_override = guard_mat
		guard.rotation_degrees = Vector3(90, 0, 0); guard.position = Vector3(0, 0, -0.075)
		root_mi.add_child(guard)
		# Brass collar (habaki)
		var hab := MeshInstance3D.new()
		var hm := BoxMesh.new(); hm.size = Vector3(0.022, 0.040, 0.036)
		hab.mesh = hm; hab.material_override = brass_mat
		hab.position = Vector3(0, 0, -0.098)
		root_mi.add_child(hab)
		# Razor-thin brushed steel blade spine (mune) pointing forward (-Z)
		var spine := MeshInstance3D.new()
		var sm := BoxMesh.new(); sm.size = Vector3(0.011, 0.032, 0.82)
		spine.mesh = sm; spine.material_override = steel_mat
		spine.position = Vector3(0, 0.005, -0.52)
		root_mi.add_child(spine)
		# Subtle gleaming razor edge (ha)
		var edge := MeshInstance3D.new()
		var em := BoxMesh.new(); em.size = Vector3(0.005, 0.012, 0.82)
		edge.mesh = em; edge.material_override = edge_mat
		edge.position = Vector3(0, -0.015, -0.52)
		root_mi.add_child(edge)
		# Pointed katana tip (kissaki) facing forward (-Z)
		var tip := MeshInstance3D.new()
		var km := PrismMesh.new(); km.size = Vector3(0.011, 0.14, 0.036)
		tip.mesh = km; tip.material_override = edge_mat
		tip.rotation_degrees = Vector3(-90, 0, 0); tip.position = Vector3(0, 0.0, -0.99)
		root_mi.add_child(tip)
		return root_mi

	left_sword_mesh = build_katana.call(-0.36)
	right_sword_mesh = build_katana.call(0.36)
	# Reparent swords directly onto animated BoneAttachment3D hands for ZERO frame lag / drift!
	if left_hand_attach != null:
		left_sword_mesh.reparent(left_hand_attach, false)
		left_sword_mesh.position = Vector3(0.0, 0.02, 0.0)
		left_sword_mesh.rotation_degrees = Vector3(84.0, 0.0, 14.0)
	if right_hand_attach != null:
		right_sword_mesh.reparent(right_hand_attach, false)
		right_sword_mesh.position = Vector3(0.0, 0.02, 0.0)
		right_sword_mesh.rotation_degrees = Vector3(84.0, 0.0, -14.0)

	# Glowing cyan katana slash ribbon driven directly by real blade hilt->tip positions
	sword_trail_im = ImmediateMesh.new()
	sword_trail_mesh = MeshInstance3D.new()
	sword_trail_mesh.name = "SwordSlashTrail"
	sword_trail_mesh.mesh = sword_trail_im
	var st_mat := StandardMaterial3D.new()
	st_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	st_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st_mat.albedo_color = Color(0.32, 0.94, 1.0, 0.55)
	st_mat.render_priority = 4
	sword_trail_mesh.material_override = st_mat
	sword_trail_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child.call_deferred(sword_trail_mesh)

	# Fire Axe (heavy_axe) removed per user request

	# Real 3D PBR Firearms (zees-games/fc-weapons CC0 .scn scenes) — barrel ALREADY points -Z, grip at z≈0!
	var fc_map := {
		"revolver": ["revolver.scn", 0.72, Vector3.ZERO],
		"shotgun": ["pump_shotgun.scn", 0.58, Vector3.ZERO],
		"sniper": ["sniper_ph.scn", 0.58, Vector3.ZERO],
		"heavy_mg": ["lmg.scn", 0.72, Vector3.ZERO],
		"mg": ["smg.scn", 0.58, Vector3.ZERO],
		"uzi": ["smg.scn", 0.46, Vector3.ZERO],
		"rocket": ["rocket_launcher.scn", 0.62, Vector3(0.0, 180.0, 0.0)],
		"railgun": ["energy_rifle.scn", 0.60, Vector3.ZERO],
		"emp": ["energy_rifle.scn", 0.56, Vector3.ZERO],
		"silenced_pistol": ["pistol_ph.scn", 0.78, Vector3.ZERO],
	}
	for wid in fc_map.keys():
		var spec: Array = fc_map[wid]
		var wscn: PackedScene = load("res://assets/weapons/fc/" + str(spec[0]))
		if wscn != null:
			var wnode := wscn.instantiate() as Node3D
			wnode.scale = Vector3.ONE * float(spec[1])
			wnode.rotation_degrees = spec[2] # Exact forward -Z barrel orientation!
			wnode.position = Vector3(0.32, 1.18, -0.58) if wid == "heavy_mg" else Vector3(0.28, 1.20, -0.45)
			wnode.visible = false
			add_child(wnode)
			fc_weapon_models[wid] = wnode
			fc_weapon_scales[wid] = float(spec[1])

	# Detailed procedural Tactical Ballistic Riot Shield (steel frame, recessed glass viewport, rivets, rear grip/straps)
	const ShieldBuilder = preload("res://scripts/TacticalShieldBuilder.gd")
	riot_shield_mesh = ShieldBuilder.build(true)
	riot_shield_mesh.position = Vector3(-0.38, 1.15, -0.78)
	riot_shield_mesh.visible = false
	add_child(riot_shield_mesh)

	# Procedural Thor Hammer (Mjolnir) + 1.0m-diameter electric lightning sphere VFX
	const HammerBuilder = preload("res://scripts/ThorHammerBuilder.gd")
	mjolnir_mesh = HammerBuilder.build()
	mjolnir_mesh.scale = Vector3.ONE * 0.70 # 30% smaller
	mjolnir_mesh.visible = false
	add_child(mjolnir_mesh)

	mjolnir_l_mesh = HammerBuilder.build()
	mjolnir_l_mesh.scale = Vector3.ONE * 0.70 # Matching left-hand Mjölnir (RMB)!
	mjolnir_l_mesh.visible = false
	add_child(mjolnir_l_mesh)

	# True 3D soft-intersection electric lightning dome (SphereMesh r=1.0 scaled directly by cur_radius!)
	var orb_mi := MeshInstance3D.new()
	orb_mi.name = "MjolnirLightningSphere"
	var orb_sm := SphereMesh.new()
	orb_sm.radius = 1.0
	orb_sm.height = 2.0
	orb_sm.radial_segments = 48
	orb_sm.rings = 24
	orb_mi.mesh = orb_sm
	var orb_smat := ShaderMaterial.new()
	orb_smat.shader = load("res://assets/shaders/lightning_sphere.gdshader")
	orb_smat.set_shader_parameter("intensity", 1.0)
	orb_mi.material_override = orb_smat
	orb_mi.visible = false
	orb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mjolnir_orb_mesh = orb_mi
	get_parent().add_child.call_deferred(mjolnir_orb_mesh)

	mjolnir_orb_light = OmniLight3D.new()
	mjolnir_orb_light.light_color = Color(0.35, 0.90, 1.0)
	mjolnir_orb_light.light_energy = 10.0
	mjolnir_orb_light.omni_range = 10.0
	mjolnir_orb_light.visible = false
	get_parent().add_child.call_deferred(mjolnir_orb_light)

	# Sleek 1:1 tactical recurve bow held upright in the left hand (only visible when weapon == "bow"!)
	bow_mesh = Node3D.new()
	bow_mesh.visible = false
	var riser_mat := StandardMaterial3D.new()
	riser_mat.albedo_color = Color(0.14, 0.15, 0.18)
	riser_mat.metallic = 0.78
	riser_mat.roughness = 0.30
	var limb_mat := StandardMaterial3D.new()
	limb_mat.albedo_color = Color(0.22, 0.24, 0.28)
	limb_mat.metallic = 0.50
	limb_mat.roughness = 0.38
	var str_mat := StandardMaterial3D.new()
	str_mat.albedo_color = Color(0.82, 0.85, 0.90)
	str_mat.roughness = 0.55
	var riser := MeshInstance3D.new()
	var r_bm := BoxMesh.new(); r_bm.size = Vector3(0.038, 0.36, 0.055)
	riser.mesh = r_bm; riser.material_override = riser_mat
	bow_mesh.add_child(riser)
	for s_y in [-1.0, 1.0]:
		var limb1 := MeshInstance3D.new()
		var l1 := BoxMesh.new(); l1.size = Vector3(0.028, 0.38, 0.034)
		limb1.mesh = l1; limb1.material_override = limb_mat
		limb1.position = Vector3(0.0, s_y * 0.34, 0.045)
		limb1.rotation_degrees = Vector3(-s_y * 16.0, 0.0, 0.0)
		bow_mesh.add_child(limb1)
		var limb2 := MeshInstance3D.new()
		var l2 := BoxMesh.new(); l2.size = Vector3(0.020, 0.26, 0.024)
		limb2.mesh = l2; limb2.material_override = limb_mat
		limb2.position = Vector3(0.0, s_y * 0.58, 0.14)
		limb2.rotation_degrees = Vector3(-s_y * 32.0, 0.0, 0.0)
		bow_mesh.add_child(limb2)
	var bstring := MeshInstance3D.new()
	var st_c := CylinderMesh.new(); st_c.top_radius = 0.004; st_c.bottom_radius = 0.004; st_c.height = 1.32; st_c.radial_segments = 6
	bstring.mesh = st_c; bstring.material_override = str_mat
	bstring.position = Vector3(0.0, 0.0, 0.22)
	bow_mesh.add_child(bstring)
	var nocked := Projectile.build_tactical_arrow()
	nocked.position = Vector3(0.0, 0.0, -0.10)
	bow_mesh.add_child(nocked)
	add_child(bow_mesh)

	sticky_mesh = Projectile.build_sticky_grenade()
	sticky_mesh.visible = false
	add_child(sticky_mesh)

	# Half-Life 2 Zero-Point Gravity Gun Rig (3 articulated metal claws + glowing orange OmniLight3D core!)
	gravity_gun_rig = Node3D.new()
	gravity_gun_rig.position = Vector3(0.32, 1.38, -0.78)
	gravity_gun_rig.visible = false
	add_child(gravity_gun_rig)
	var g_metal := StandardMaterial3D.new()
	g_metal.albedo_color = Color(0.24, 0.26, 0.28)
	g_metal.metallic = 0.85
	g_metal.roughness = 0.28
	var g_core := MeshInstance3D.new()
	var g_sph := SphereMesh.new()
	g_sph.radius = 0.10
	g_sph.height = 0.20
	g_core.mesh = g_sph
	var g_cmat := StandardMaterial3D.new()
	g_cmat.albedo_color = Color(1.0, 0.56, 0.14)
	g_cmat.emission_enabled = true
	g_cmat.emission = Color(1.0, 0.56, 0.14)
	g_cmat.emission_energy_multiplier = 3.2
	g_core.material_override = g_cmat
	gravity_gun_rig.add_child(g_core)
	gravity_core_light = OmniLight3D.new()
	gravity_core_light.light_color = Color(1.0, 0.56, 0.14)
	gravity_core_light.light_energy = 1.4
	gravity_core_light.omni_range = 6.5
	gravity_gun_rig.add_child(gravity_core_light)
	gravity_claws.clear()
	for ci in range(3):
		var pivot := Node3D.new()
		pivot.rotation.z = float(ci) * (TAU / 3.0)
		var prong := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(0.045, 0.06, 0.34)
		prong.mesh = pbm
		prong.position = Vector3(0.0, 0.16, -0.18)
		prong.material_override = g_metal
		pivot.add_child(prong)
		gravity_gun_rig.add_child(pivot)
		gravity_claws.append(pivot)

	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.92, 0.42)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 11.0
	muzzle_light.position = Vector3(0.4, 1.45, -1.2)
	rig_root.add_child(muzzle_light)

	# Radial starburst muzzle-flash sprite (procedural 64x64 RGBA texture, zero square box!)
	muzzle_flash_mesh = MeshInstance3D.new()
	var mq := QuadMesh.new()
	mq.size = Vector2(0.42, 0.42)
	muzzle_flash_mesh.mesh = mq
	var m_img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for my in range(64):
		for mx in range(64):
			var dx := (float(mx) - 31.5) / 31.5
			var dy := (float(my) - 31.5) / 31.5
			var dist := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			var spikes := 0.62 + 0.38 * pow(absf(cos(ang * 4.0)), 4.0)
			var a := clampf(1.0 - dist / spikes, 0.0, 1.0)
			a = a * a * a
			var col := Color(1.0, lerpf(0.45, 0.98, a), lerpf(0.08, 0.82, a * a), a * 0.95)
			m_img.set_pixel(mx, my, col)
	var m_tex := ImageTexture.create_from_image(m_img)
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mmat.albedo_texture = m_tex
	muzzle_flash_mesh.material_override = mmat
	muzzle_flash_mesh.position = muzzle_light.position
	muzzle_flash_mesh.visible = false
	rig_root.add_child(muzzle_flash_mesh)

	# Realistic braided steel Zipline / Grapple Cable (pure gunmetal twist shader)
	zip_cable_mesh = MeshInstance3D.new()
	var zcyl := CylinderMesh.new()
	zcyl.top_radius = 0.015
	zcyl.bottom_radius = 0.015
	zcyl.radial_segments = 10
	zcyl.rings = 1
	zcyl.height = 1.0
	zip_cable_mesh.mesh = zcyl
	var zmat := ShaderMaterial.new()
	var zsh := Shader.new()
	zsh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;
void fragment() {
	float twist = sin(UV.y * 160.0 + UV.x * 18.84955) * 0.5 + 0.5;
	float strand = smoothstep(0.25, 0.85, twist);
	vec3 dark_steel = vec3(0.08, 0.09, 0.10);
	vec3 light_steel = vec3(0.32, 0.34, 0.37);
	ALBEDO = mix(dark_steel, light_steel, strand);
	METALLIC = 0.86;
	ROUGHNESS = mix(0.58, 0.30, strand);
}
"""
	zmat.shader = zsh
	zip_cable_mesh.material_override = zmat
	zip_cable_mesh.visible = false
	get_parent().add_child.call_deferred(zip_cable_mesh)

	# Tactical 3-Prong Grappling Hook mesh (rides at cable tip, spins in flight, latches cleanly!)
	zip_hook_mesh = _build_grapple_hook_mesh()
	zip_hook_mesh.visible = false
	get_parent().add_child.call_deferred(zip_hook_mesh)

	# Martial Arts ("melee_fists") dynamic limb-tracked hitbox: blue sphere, 90% transparent, radius 0.5m
	martial_arts_hitbox_mesh = MeshInstance3D.new()
	martial_arts_hitbox_mesh.name = "MartialArtsHitbox"
	var hb_sphere := SphereMesh.new()
	hb_sphere.radius = 0.5
	hb_sphere.height = 1.0
	hb_sphere.radial_segments = 24
	hb_sphere.rings = 14
	martial_arts_hitbox_mesh.mesh = hb_sphere
	martial_arts_hitbox_mesh.position = Vector3(0.0, 1.3, -0.5)
	martial_arts_hitbox_mat = StandardMaterial3D.new()
	martial_arts_hitbox_mat.albedo_color = Color(0.15, 0.50, 1.0, 0.10) # Blue, 90% transparent
	martial_arts_hitbox_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	martial_arts_hitbox_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	martial_arts_hitbox_mat.cull_mode = BaseMaterial3D.CULL_BACK
	martial_arts_hitbox_mat.render_priority = 1
	martial_arts_hitbox_mesh.material_override = martial_arts_hitbox_mat
	martial_arts_hitbox_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	martial_arts_hitbox_mesh.visible = false
	add_child(martial_arts_hitbox_mesh)

func _build_grapple_hook_mesh() -> Node3D:
	var h := Node3D.new()
	h.name = "ZiplineGrappleHook"
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.56, 0.60, 0.65)
	steel.metallic = 0.88
	steel.roughness = 0.24
	var dark_iron := StandardMaterial3D.new()
	dark_iron.albedo_color = Color(0.18, 0.20, 0.23)
	dark_iron.metallic = 0.82
	dark_iron.roughness = 0.36
	zip_hook_collar_mat = StandardMaterial3D.new()
	zip_hook_collar_mat.albedo_color = Color(0.24, 0.96, 0.72)
	zip_hook_collar_mat.emission_enabled = true
	zip_hook_collar_mat.emission = Color(0.20, 0.95, 0.68)
	zip_hook_collar_mat.emission_energy_multiplier = 1.6
	zip_hook_collar_mat.roughness = 0.25

	# Orientation: -Z is forward (tip), +Z is rear (rope eyelet), matching Node3D.look_at()!
	# 1. Rear eyelet ring where the cable ties in
	var eye := MeshInstance3D.new()
	var em := TorusMesh.new()
	em.inner_radius = 0.042; em.outer_radius = 0.068; em.rings = 14; em.ring_segments = 8
	eye.mesh = em
	eye.position = Vector3(0.0, 0.0, 0.21)
	eye.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	eye.material_override = dark_iron
	h.add_child(eye)

	# 2. Machined shaft body
	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.042; sm.bottom_radius = 0.032; sm.height = 0.30; sm.radial_segments = 10
	shaft.mesh = sm
	shaft.position = Vector3(0.0, 0.0, 0.05)
	shaft.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	shaft.material_override = dark_iron
	h.add_child(shaft)

	# 3. Clean machined steel collar band (no glowing blue/mint ring)
	var collar := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.050; cm.bottom_radius = 0.050; cm.height = 0.045; cm.radial_segments = 12
	collar.mesh = cm
	collar.position = Vector3(0.0, 0.0, -0.02)
	collar.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	collar.material_override = steel
	h.add_child(collar)

	# 4. Forward hub & sharp armor-piercing tip
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.004; tm.bottom_radius = 0.046; tm.height = 0.16; tm.radial_segments = 10
	tip.mesh = tm
	tip.position = Vector3(0.0, 0.0, -0.17)
	tip.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	tip.material_override = steel
	h.add_child(tip)

	# 5. Three seamless curved, tapered barbed steel grapple claws spaced 120° apart
	var claw_mesh := _build_curved_claw_mesh()
	for ci in range(3):
		var claw := MeshInstance3D.new()
		claw.mesh = claw_mesh
		claw.position = Vector3(0.0, 0.0, -0.07)
		claw.rotation.z = float(ci) * (TAU / 3.0)
		claw.material_override = steel
		h.add_child(claw)

	h.scale = Vector3.ONE * 1.45 # Readable tactical scale in 3rd-person view
	return h

func _build_curved_claw_mesh() -> ArrayMesh:
	# Sweeps a sleek tapered diamond/hex cross-section along a curved grappling-hook arc
	var arc_pts: Array[Vector3] = [
		Vector3(0.0, 0.025, -0.02),
		Vector3(0.0, 0.075, -0.01),
		Vector3(0.0, 0.130,  0.020),
		Vector3(0.0, 0.168,  0.070),
		Vector3(0.0, 0.175,  0.125),
		Vector3(0.0, 0.155,  0.175),
		Vector3(0.0, 0.112,  0.208),
		Vector3(0.0, 0.068,  0.220),
	]
	var radii: Array[Vector2] = [
		Vector2(0.020, 0.024),
		Vector2(0.018, 0.022),
		Vector2(0.016, 0.020),
		Vector2(0.014, 0.018),
		Vector2(0.012, 0.015),
		Vector2(0.009, 0.012),
		Vector2(0.005, 0.007),
		Vector2(0.001, 0.001),
	]
	var sides := 6
	var rings := []
	for i in range(arc_pts.size()):
		var p := arc_pts[i]
		var t_dir := (arc_pts[mini(i + 1, arc_pts.size() - 1)] - arc_pts[maxi(i - 1, 0)]).normalized()
		var side_x := Vector3.RIGHT
		var up_n := t_dir.cross(side_x).normalized()
		var rx := radii[i].x
		var ry := radii[i].y
		var ring := []
		for s in range(sides):
			var ang := float(s) * TAU / float(sides)
			ring.append(p + side_x * (cos(ang) * rx) + up_n * (sin(ang) * ry))
		rings.append(ring)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for s in range(sides):
			var sn := (s + 1) % sides
			st.add_vertex(r0[s]); st.add_vertex(r0[sn]); st.add_vertex(r1[s])
			st.add_vertex(r0[sn]); st.add_vertex(r1[sn]); st.add_vertex(r1[s])
	st.generate_normals()
	return st.commit()

func _build_coat_fold_normal() -> ImageTexture:
	# Procedural vertical fabric fold normal-map for trenchcoat depth & shadows
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var wave := cos(float(x) * 0.42 + sin(float(y) * 0.14) * 1.4) * 0.45
			var nx := clampf(0.5 + wave * 0.42, 0.0, 1.0)
			var ny := clampf(0.5 + sin(float(y) * 0.2) * 0.08, 0.0, 1.0)
			img.set_pixel(x, y, Color(nx, ny, 0.92))
	return ImageTexture.create_from_image(img)

func _attach_trenchcoat_and_shades(skel: Skeleton3D) -> void:
	# Reflective black sunglasses on head bone with crisp green-white mirror gleam
	if skel.find_bone("mixamorig_Head") >= 0:
		var head_att := BoneAttachment3D.new()
		head_att.bone_name = "mixamorig_Head"
		skel.add_child(head_att)
		var shades_mat := StandardMaterial3D.new()
		shades_mat.albedo_color = Color(0.02, 0.05, 0.04)
		shades_mat.metallic = 1.0
		shades_mat.roughness = 0.04
		shades_mat.emission_enabled = true
		shades_mat.emission = Color(0.45, 0.92, 0.68)
		shades_mat.emission_energy_multiplier = 0.48
		shades_mat.rim_enabled = true
		shades_mat.rim = 0.22
		shades_mat.rim_tint = 0.5
		var shades := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.18, 0.042, 0.045)
		shades.mesh = sbm
		shades.position = Vector3(0.0, 0.09, 0.095)
		shades.material_override = shades_mat
		head_att.add_child(shades)

	# Draped dark-green trenchcoat skirt with vertical folds attached to hips
	var coat_mat := StandardMaterial3D.new()
	coat_mat.albedo_color = Color(0.12, 0.14, 0.13)
	coat_mat.metallic = 0.05
	coat_mat.roughness = 0.78
	coat_mat.clearcoat_enabled = false
	coat_mat.normal_enabled = true
	coat_mat.normal_texture = _build_coat_fold_normal()
	coat_mat.normal_scale = 0.65
	coat_mat.rim_enabled = true
	coat_mat.rim = 0.36
	coat_mat.rim_tint = 0.55
	coat_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	if skel.find_bone("mixamorig_Hips") >= 0:
		var hip_att := BoneAttachment3D.new()
		hip_att.bone_name = "mixamorig_Hips"
		skel.add_child(hip_att)
		for side in [-1.0, 1.0]:
			var flap := MeshInstance3D.new()
			var fbm := BoxMesh.new()
			fbm.size = Vector3(0.24, 0.66, 0.045)
			flap.mesh = fbm
			flap.position = Vector3(side * 0.14, -0.32, -0.14)
			flap.rotation_degrees = Vector3(-12.0, side * 14.0, side * -6.0)
			flap.material_override = coat_mat
			flap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			hip_att.add_child(flap)

	# Sharp high trenchcoat collar on neck
	if skel.find_bone("mixamorig_Neck") >= 0:
		var neck_att := BoneAttachment3D.new()
		neck_att.bone_name = "mixamorig_Neck"
		skel.add_child(neck_att)
		var col := MeshInstance3D.new()
		var cmesh := CylinderMesh.new()
		cmesh.top_radius = 0.13
		cmesh.bottom_radius = 0.11
		cmesh.height = 0.11
		col.mesh = cmesh
		col.position = Vector3(0.0, 0.04, 0.0)
		col.material_override = coat_mat
		neck_att.add_child(col)

func _tint_player_meshes(n: Node) -> void:
	var fold_norm := _build_coat_fold_normal()
	_tint_player_meshes_rec(n, fold_norm)

func _tint_player_meshes_rec(n: Node, fold_norm: ImageTexture) -> void:
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		var mesh := mi.mesh
		if mesh != null:
			for s_idx in range(mesh.get_surface_count()):
				var orig_m: Material = mesh.surface_get_material(s_idx)
				var mat: StandardMaterial3D = (orig_m.duplicate() if orig_m is StandardMaterial3D else StandardMaterial3D.new())
				# Keep real tactical gear/strap/jacket textures dark anthracite!
				mat.albedo_color = Color(0.12, 0.14, 0.13)
				mat.metallic = 0.08
				mat.roughness = 0.76
				mat.clearcoat_enabled = false
				mat.clearcoat = 0.0
				mat.normal_enabled = true
				if mat.normal_texture == null:
					mat.normal_texture = fold_norm
				mat.normal_scale = 0.5
				mat.emission_enabled = true
				mat.emission = Color(0.09, 0.26, 0.18)
				mat.emission_energy_multiplier = 0.16
				mat.rim_enabled = true
				mat.rim = 0.38
				mat.rim_tint = 0.55
				mi.set_surface_override_material(s_idx, mat)
	for c in n.get_children():
		_tint_player_meshes_rec(c, fold_norm)

class SwordPitchModifier extends SkeletonModifier3D:
	var player_ref: Node = null
	func _process_modification() -> void:
		if player_ref == null or not is_instance_valid(player_ref):
			return
		if player_ref.weapon != "dualswords":
			return
		var sk := get_skeleton()
		if sk == null:
			return
		# Keep the spine upright & natural! Raise ONLY the arms to slash at chest/neck/head height.
		var cam_tilt: float = clampf(float(player_ref.cam_pitch), -0.85, 0.85) * 0.35
		if absf(cam_tilt) >= 0.01:
			var q_sp := Quaternion(Vector3.RIGHT, -cam_tilt)
			for bn in ["mixamorig_Spine1", "mixamorig_Spine2"]:
				var bi := sk.find_bone(bn)
				if bi >= 0:
					sk.set_bone_pose_rotation(bi, sk.get_bone_pose_rotation(bi) * q_sp)
		var arm_lift: float = clampf(float(player_ref.cam_pitch), -0.85, 0.85) * 0.45 + 0.52
		var q_arm := Quaternion(Vector3.RIGHT, -arm_lift)
		for abn in ["mixamorig_LeftArm", "mixamorig_RightArm"]:
			var abi := sk.find_bone(abn)
			if abi >= 0:
				sk.set_bone_pose_rotation(abi, q_arm * sk.get_bone_pose_rotation(abi))

func _setup_animation_tree(model: Node3D, ap: AnimationPlayer) -> void:
	# Load retargeted Quaternius UAL1 & UAL2 AnimationLibrary (mapped to mixamorig_* bones!)
	var schwarz_lib: AnimationLibrary = load("res://assets/animations/schwarz_anim_lib.tres") as AnimationLibrary
	if schwarz_lib != null and not ap.has_animation_library(&"schwarz"):
		ap.add_animation_library(&"schwarz", schwarz_lib)

	# Properly world-delta retargeted Quaternius UAL1/UAL2 clips (aligned to Character -90X & 180Y facing!)
	var idle_clip: StringName = &"Idle" if ap.has_animation(&"Idle") else (&"schwarz/pistol_idle" if ap.has_animation(&"schwarz/pistol_idle") else &"schwarz/jog")
	var walk_clip: StringName = &"schwarz/jog" if ap.has_animation(&"schwarz/jog") else (&"schwarz/walk" if ap.has_animation(&"schwarz/walk") else (&"Walk" if ap.has_animation(&"Walk") else idle_clip))
	var run_clip: StringName = &"schwarz/jog" if ap.has_animation(&"schwarz/jog") else (&"Run" if ap.has_animation(&"Run") else walk_clip)
	var str_f: StringName = &"schwarz/jog" if ap.has_animation(&"schwarz/jog") else run_clip
	var str_b: StringName = &"schwarz/strafe_back" if ap.has_animation(&"schwarz/strafe_back") else walk_clip
	var str_l: StringName = &"schwarz/strafe_left" if ap.has_animation(&"schwarz/strafe_left") else walk_clip
	var str_r: StringName = &"schwarz/strafe_right" if ap.has_animation(&"schwarz/strafe_right") else walk_clip
	var jmp_u: StringName = &"schwarz/jump_start" if ap.has_animation(&"schwarz/jump_start") else run_clip
	var jmp_d: StringName = &"schwarz/jump_air" if ap.has_animation(&"schwarz/jump_air") else idle_clip
	var crouch_clip: StringName = &"schwarz/crouch_idle" if ap.has_animation(&"schwarz/crouch_idle") else idle_clip
	var roll_clip: StringName = &"schwarz/roll" if ap.has_animation(&"schwarz/roll") else run_clip
	var slide_clip: StringName = &"schwarz/slide_loop" if ap.has_animation(&"schwarz/slide_loop") else crouch_clip
	var ninja_clip: StringName = &"schwarz/ninja_air" if ap.has_animation(&"schwarz/ninja_air") else jmp_d

	var tree := AnimationTree.new()
	tree.name = "AnimationTree"
	var root_node := model.get_node_or_null(".")
	model.add_child(tree)
	tree.anim_player = tree.get_path_to(ap)
	if root_node != null:
		tree.root_node = tree.get_path_to(root_node)

	var blend_tree := AnimationNodeBlendTree.new()

	var bs := AnimationNodeBlendSpace2D.new()
	bs.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED
	bs.min_space = Vector2(-1.0, -1.0)
	bs.max_space = Vector2(1.0, 1.0)
	bs.auto_triangles = true

	var n_idle := AnimationNodeAnimation.new(); n_idle.animation = idle_clip
	bs.add_blend_point(n_idle, Vector2(0.0, 0.0), -1, &"idle")
	var n_walk_f := AnimationNodeAnimation.new(); n_walk_f.animation = walk_clip
	bs.add_blend_point(n_walk_f, Vector2(0.0, 0.45), -1, &"walk_forward")
	var n_run := AnimationNodeAnimation.new(); n_run.animation = run_clip
	bs.add_blend_point(n_run, Vector2(0.0, 1.0), -1, &"run_forward")
	var n_back := AnimationNodeAnimation.new(); n_back.animation = str_b
	bs.add_blend_point(n_back, Vector2(0.0, -1.0), -1, &"strafe_back")
	var n_left := AnimationNodeAnimation.new(); n_left.animation = str_l
	bs.add_blend_point(n_left, Vector2(-1.0, 0.0), -1, &"strafe_left")
	var n_right := AnimationNodeAnimation.new(); n_right.animation = str_r
	bs.add_blend_point(n_right, Vector2(1.0, 0.0), -1, &"strafe_right")
	if ap.has_animation(&"schwarz/jog_fwd_l"):
		var n_fl := AnimationNodeAnimation.new(); n_fl.animation = &"schwarz/jog_fwd_l"
		bs.add_blend_point(n_fl, Vector2(-0.7, 0.7), -1, &"jog_fwd_l")
	if ap.has_animation(&"schwarz/jog_fwd_r"):
		var n_fr := AnimationNodeAnimation.new(); n_fr.animation = &"schwarz/jog_fwd_r"
		bs.add_blend_point(n_fr, Vector2(0.7, 0.7), -1, &"jog_fwd_r")
	if ap.has_animation(&"schwarz/jog_bwd_l"):
		var n_bl := AnimationNodeAnimation.new(); n_bl.animation = &"schwarz/jog_bwd_l"
		bs.add_blend_point(n_bl, Vector2(-0.7, -0.7), -1, &"jog_bwd_l")
	if ap.has_animation(&"schwarz/jog_bwd_r"):
		var n_br := AnimationNodeAnimation.new(); n_br.animation = &"schwarz/jog_bwd_r"
		bs.add_blend_point(n_br, Vector2(0.7, -0.7), -1, &"jog_bwd_r")
	blend_tree.add_node(&"movement_blend", bs)

	# Dedicated 4-way strafe BlendSpace2D (combat/aiming/bullet-time!)
	var strafe_bs := AnimationNodeBlendSpace2D.new()
	strafe_bs.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED
	strafe_bs.min_space = Vector2(-1.0, -1.0)
	strafe_bs.max_space = Vector2(1.0, 1.0)
	strafe_bs.auto_triangles = true
	var s_idle := AnimationNodeAnimation.new(); s_idle.animation = idle_clip
	strafe_bs.add_blend_point(s_idle, Vector2(0.0, 0.0), -1, &"idle")
	var s_f := AnimationNodeAnimation.new(); s_f.animation = str_f
	strafe_bs.add_blend_point(s_f, Vector2(0.0, 1.0), -1, &"strafe_front")
	var s_b := AnimationNodeAnimation.new(); s_b.animation = str_b
	strafe_bs.add_blend_point(s_b, Vector2(0.0, -1.0), -1, &"strafe_back")
	var s_l := AnimationNodeAnimation.new(); s_l.animation = str_l
	strafe_bs.add_blend_point(s_l, Vector2(-1.0, 0.0), -1, &"strafe_left")
	var s_r := AnimationNodeAnimation.new(); s_r.animation = str_r
	strafe_bs.add_blend_point(s_r, Vector2(1.0, 0.0), -1, &"strafe_right")
	blend_tree.add_node(&"strafe_blend", strafe_bs)

	# State Transition node (walk / strafe / jump_up / jump_down / crouch / roll / slide / ninja_air â€” snappy 0.10s xfade!)
	var state_tr := AnimationNodeTransition.new()
	state_tr.input_count = 8
	state_tr.xfade_time = 0.10 # Snappy responsive crossfade (0.08â€“0.12s, zero floatiness!)
	state_tr.set_input_name(0, &"walk")
	state_tr.set_input_name(1, &"strafe")
	state_tr.set_input_name(2, &"jump_up")
	state_tr.set_input_name(3, &"jump_down")
	state_tr.set_input_name(4, &"crouch")
	state_tr.set_input_name(5, &"roll")
	state_tr.set_input_name(6, &"slide")
	state_tr.set_input_name(7, &"ninja_air")
	blend_tree.add_node(&"state", state_tr)

	var jump_u_node := AnimationNodeAnimation.new(); jump_u_node.animation = jmp_u
	blend_tree.add_node(&"jump_up_anim", jump_u_node)
	var jump_d_node := AnimationNodeAnimation.new(); jump_d_node.animation = jmp_d
	blend_tree.add_node(&"jump_down_anim", jump_d_node)
	var crouch_bs := AnimationNodeBlendSpace2D.new()
	var cb_pts := [
		[Vector2(0.0, 0.0), crouch_clip],
		[Vector2(0.0, 1.0), &"schwarz/crouch_walk" if ap.has_animation(&"schwarz/crouch_walk") else crouch_clip],
		[Vector2(0.0, -1.0), &"schwarz/crouch_back" if ap.has_animation(&"schwarz/crouch_back") else crouch_clip],
		[Vector2(-1.0, 0.0), &"schwarz/crouch_left" if ap.has_animation(&"schwarz/crouch_left") else crouch_clip],
		[Vector2(1.0, 0.0), &"schwarz/crouch_right" if ap.has_animation(&"schwarz/crouch_right") else crouch_clip],
	]
	for bp in cb_pts:
		var cn := AnimationNodeAnimation.new()
		cn.animation = bp[1]
		crouch_bs.add_blend_point(cn, bp[0])
	blend_tree.add_node(&"crouch_blend", crouch_bs)
	var roll_node := AnimationNodeAnimation.new(); roll_node.animation = roll_clip
	blend_tree.add_node(&"roll_anim", roll_node)
	var slide_node := AnimationNodeAnimation.new(); slide_node.animation = slide_clip
	blend_tree.add_node(&"slide_anim", slide_node)
	var ninja_node := AnimationNodeAnimation.new(); ninja_node.animation = ninja_clip
	blend_tree.add_node(&"ninja_anim", ninja_node)

	# OneShot node for crisp combat clips (reload, throw, gunfu_kick, sword_slash, sword_parry, wall_kick_flip, consume)
	var action_anim_node := AnimationNodeAnimation.new()
	action_anim_node.animation = &"schwarz/reload_pistol" if ap.has_animation(&"schwarz/reload_pistol") else idle_clip
	blend_tree.add_node(&"action_anim", action_anim_node)
	var oneshot := AnimationNodeOneShot.new()
	oneshot.fadein_time = 0.05
	oneshot.fadeout_time = 0.08
	# Pre-register Upper-Body Bone Filter so legs keep running from Quaternius while arms/torso aim, reload, slash & throw!
	var sk_node := _find_skeleton(model)
	if sk_node != null:
		var sk_path_str: String = String(model.get_path_to(sk_node))
		var upper_bones := [
			"mixamorig_Spine", "mixamorig_Spine1", "mixamorig_Spine2",
			"mixamorig_Neck", "mixamorig_Head",
			"mixamorig_LeftShoulder", "mixamorig_LeftArm", "mixamorig_LeftForeArm", "mixamorig_LeftHand",
			"mixamorig_RightShoulder", "mixamorig_RightArm", "mixamorig_RightForeArm", "mixamorig_RightHand",
		]
		for bn in upper_bones:
			if sk_node.find_bone(bn) >= 0:
				oneshot.set_filter_path(NodePath(sk_path_str + ":" + bn), true)
	oneshot.filter_enabled = true
	blend_tree.add_node(&"action_oneshot", oneshot)

	var ts := AnimationNodeTimeScale.new()
	blend_tree.add_node(&"TimeScale", ts)

	blend_tree.connect_node(&"state", 0, &"movement_blend")
	blend_tree.connect_node(&"state", 1, &"strafe_blend")
	blend_tree.connect_node(&"state", 2, &"jump_up_anim")
	blend_tree.connect_node(&"state", 3, &"jump_down_anim")
	blend_tree.connect_node(&"state", 4, &"crouch_blend")
	blend_tree.connect_node(&"state", 5, &"roll_anim")
	blend_tree.connect_node(&"state", 6, &"slide_anim")
	blend_tree.connect_node(&"state", 7, &"ninja_anim")
	blend_tree.connect_node(&"action_oneshot", 0, &"state")
	blend_tree.connect_node(&"action_oneshot", 1, &"action_anim")
	blend_tree.connect_node(&"TimeScale", 0, &"action_oneshot")
	blend_tree.connect_node(&"output", 0, &"TimeScale")

	tree.tree_root = blend_tree
	tree.active = true
	tree.set("parameters/movement_blend/blend_position", Vector2.ZERO)
	tree.set("parameters/strafe_blend/blend_position", Vector2.ZERO)
	tree.set("parameters/state/transition_request", "walk")
	tree.set("parameters/TimeScale/scale", 1.0)
	anim_tree = tree

const FULL_BODY_ACTIONS := ["wall_kick_flip", "jump_land", "ninja_land", "gunfu_kick", "shield_dash", "sword_slash_l", "sword_slash_r", "death", "dodge_left", "dodge_right", "backflip"]

func play_action_anim(clip_name: String) -> void:
	# Plays any retargeted Quaternius action clip via AnimationNodeOneShot.
	# Upper-body actions keep the Bone Filter ON so legs keep moving smoothly!
	if anim_tree == null or anim_player == null:
		return
	var full_name := StringName("schwarz/" + clip_name)
	if not anim_player.has_animation(full_name):
		return
	# Never play pistol_shoot while holding melee/non-gun weapons!
	if clip_name == "pistol_shoot" and weapon in ["dualswords", "melee_fists", "riot_shield", "mjolnir"]:
		return
	var btree: AnimationNodeBlendTree = anim_tree.tree_root as AnimationNodeBlendTree
	if btree != null:
		var oneshot: AnimationNodeOneShot = btree.get_node(&"action_oneshot") as AnimationNodeOneShot
		if oneshot != null:
			var is_air_sword: bool = clip_name.begins_with("sword_") and not is_on_floor()
			oneshot.filter_enabled = is_air_sword or (not (clip_name in FULL_BODY_ACTIONS))
		var anode: AnimationNodeAnimation = btree.get_node(&"action_anim") as AnimationNodeAnimation
		if anode != null:
			anode.animation = full_name
			anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func _queue_throw(cb: Callable, delay: float = 0.14) -> void:
	# Snappy Option 3: overhand_throw plays at 1.6x speed and releases projectile at 0.14s!
	play_action_anim("overhand_throw")
	throw_anim_boost_timer = 0.52
	pending_throw_timer = delay
	pending_throw_cb = cb

func cancel_action_anim() -> void:
	# Instant animation cancel on Dodge / Jump / Wall-Kick so the player never feels stuck in melee recovery!
	if anim_tree == null:
		return
	anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	gunfu_cooldown = minf(gunfu_cooldown, 0.12)
	fire_cooldown = minf(fire_cooldown, 0.10)

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r != null:
			return r
	return null

func apply_mode_model(desired_path: String) -> void:
	## Live-swaps the player character mesh when entering/leaving THOR EXPERIENCE (no F5 reload required!).
	var target_path := ""
	if desired_path != "" and desired_path != DEFAULT_PLAYER_MODEL_PATH and ResourceLoader.exists(desired_path):
		target_path = desired_path
	elif ResourceLoader.exists("res://assets/models/player_ch15.scn"):
		target_path = "res://assets/models/player_ch15.scn"
	else:
		target_path = DEFAULT_PLAYER_MODEL_PATH
	if active_player_model_path == target_path or rig_root == null:
		return
	var packed := load(target_path) as PackedScene
	if packed == null:
		return
	var is_custom := (target_path != DEFAULT_PLAYER_MODEL_PATH)
	# Safely park weapon holders & swords before freeing old skeleton
	if left_weapon != null and is_instance_valid(left_weapon):
		left_weapon.reparent(rig_root, false)
	if right_weapon != null and is_instance_valid(right_weapon):
		right_weapon.reparent(rig_root, false)
	if left_sword_mesh != null and is_instance_valid(left_sword_mesh):
		left_sword_mesh.reparent(rig_root, false)
	if right_sword_mesh != null and is_instance_valid(right_sword_mesh):
		right_sword_mesh.reparent(rig_root, false)
	for ch in rig_root.get_children():
		if ch != null and str(ch.name).begins_with("PlayerModelRoot"):
			rig_root.remove_child(ch)
			ch.queue_free()
	if anim_tree != null and is_instance_valid(anim_tree):
		if anim_tree.get_parent() != null:
			anim_tree.get_parent().remove_child(anim_tree)
		anim_tree.queue_free()
		anim_tree = null

	var model: Node3D = packed.instantiate()
	model.name = "PlayerModelRoot"
	var m_sc: float = 1.04 if target_path == THOR_PLAYER_MODEL_PATH else (1.15 if is_custom else 1.18)
	model.scale = Vector3.ONE * m_sc
	model.rotation_degrees.y = 180.0 if is_custom else 0.0
	rig_root.add_child(model)
	if not is_custom:
		_tint_player_meshes(model)
	var skel := _find_skeleton(model)
	player_skel = skel
	if skel != null:
		var spm := SwordPitchModifier.new()
		spm.name = "SwordPitchModifier"
		spm.player_ref = self
		skel.add_child(spm)
		if not is_custom:
			_attach_trenchcoat_and_shades(skel)
	anim_player = _find_anim_player(model)
	if anim_player == null and skel != null:
		anim_player = AnimationPlayer.new()
		anim_player.name = "AnimationPlayer"
		model.add_child(anim_player)
	if anim_player != null:
		if is_custom and skel != null:
			var raw_lib: AnimationLibrary = load("res://assets/animations/schwarz_anim_lib.tres") as AnimationLibrary
			var tmp_e: Node = load("res://scripts/Enemy.gd").new()
			var mapped_lib: AnimationLibrary = tmp_e.call("_get_remapped_lib", raw_lib, model, skel, target_path)
			tmp_e.free()
			if mapped_lib != null:
				if anim_player.has_animation_library(&"schwarz"):
					anim_player.remove_animation_library(&"schwarz")
				anim_player.add_animation_library(&"schwarz", mapped_lib)
		_setup_animation_tree(model, anim_player)
	# Rebind hand attachments onto new skeleton
	if skel != null:
		var lh_bone := "hand.L" if skel.find_bone("hand.L") >= 0 else "mixamorig_LeftHand"
		var rh_bone := "hand.R" if skel.find_bone("hand.R") >= 0 else "mixamorig_RightHand"
		if skel.find_bone(lh_bone) >= 0 and skel.find_bone(rh_bone) >= 0:
			left_hand_attach = BoneAttachment3D.new()
			left_hand_attach.bone_name = lh_bone
			skel.add_child(left_hand_attach)
			right_hand_attach = BoneAttachment3D.new()
			right_hand_attach.bone_name = rh_bone
			skel.add_child(right_hand_attach)
			if left_weapon != null:
				left_weapon.reparent(left_hand_attach, false)
			if right_weapon != null:
				right_weapon.reparent(right_hand_attach, false)
			if left_sword_mesh != null:
				left_sword_mesh.reparent(left_hand_attach, false)
				left_sword_mesh.position = Vector3(0.0, 0.02, 0.0)
				left_sword_mesh.rotation_degrees = Vector3(84.0, 0.0, 14.0)
			if right_sword_mesh != null:
				right_sword_mesh.reparent(right_hand_attach, false)
				right_sword_mesh.position = Vector3(0.0, 0.02, 0.0)
				right_sword_mesh.rotation_degrees = Vector3(84.0, 0.0, -14.0)
	active_player_model_path = target_path

func get_model_path_for_mode_static_compat() -> String:
	return active_player_model_path

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null

func _make_arm(side: float, coat_mat: Material, armor_mat: Material, is_left: bool) -> Node3D:
	var arm := Node3D.new()
	arm.position = Vector3(side * 0.48, 0.72, 0)
	pelvis.add_child(arm)
	_make_box(Vector3(0.28, 0.22, 0.28), Vector3.ZERO, accent_mat, arm)
	_make_box(Vector3(0.19, 0.34, 0.19), Vector3(0, -0.18, 0), coat_mat, arm)
	_make_box(Vector3(0.16, 0.3, 0.16), Vector3(0, -0.42, -0.04), armor_mat, arm)
	var w := _make_box(Vector3(0.12, 0.12, 0.52), Vector3(0, -0.52, -0.3), accent_mat, arm)
	if is_left:
		left_weapon = w
	else:
		right_weapon = w
	return arm

func _make_leg(side: float, coat_mat: Material, armor_mat: Material) -> Node3D:
	var leg := Node3D.new()
	leg.position = Vector3(side * 0.2, 0.92, 0)
	rig_root.add_child(leg)
	_make_box(Vector3(0.24, 0.48, 0.25), Vector3(0, -0.24, 0), coat_mat, leg)
	_make_box(Vector3(0.26, 0.16, 0.12), Vector3(0, -0.46, -0.11), accent_mat, leg)
	_make_box(Vector3(0.21, 0.3, 0.21), Vector3(0, -0.62, 0), armor_mat, leg)
	_make_box(Vector3(0.25, 0.22, 0.36), Vector3(0, -0.82, -0.06), armor_mat, leg)
	return leg

func _build_camera_rig() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0.75, 1.65, 0.0) # Over-the-shoulder pivot (+0.75 right, 1.65 up)
	add_child(cam_pivot)

	spring_arm = SpringArm3D.new()
	spring_arm.spring_length = 3.0 # Punchy action Over-the-Shoulder distance
	spring_arm.collision_mask = 1 # World walls/pillars prevent clipping!
	var arm_sh := SphereShape3D.new()
	arm_sh.radius = 0.28 # Real sphere sweep so camera never clips corners or thin walls!
	spring_arm.shape = arm_sh
	spring_arm.margin = 0.20
	spring_arm.add_excluded_object(get_rid())
	cam_pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.fov = 68.0
	camera.current = true
	spring_arm.add_child(camera)

	# Tight long-range tactical flashlight beam with real dynamic shadows (toggle with [L]!)
	flashlight = SpotLight3D.new()
	flashlight.light_color = Color(0.95, 0.98, 1.0)
	flashlight.light_energy = 9.5
	flashlight.spot_range = 85.0
	flashlight.spot_angle = 13.5
	flashlight.spot_attenuation = 0.65
	flashlight.spot_angle_attenuation = 1.4
	flashlight.shadow_enabled = true
	flashlight.position = Vector3(0.18, -0.14, -0.25)
	flashlight.visible = flashlight_on
	camera.add_child(flashlight)

	# Tactical Radar-Mint dashed shader trajectory ribbon (Aim/Bullet-Time only, 0.15s fade, 3.8m hint!)
	knife_arc_im = ImmediateMesh.new()
	knife_arc_mesh = MeshInstance3D.new()
	knife_arc_mesh.mesh = knife_arc_im
	knife_arc_mesh.top_level = true
	knife_arc_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ka_shader := Shader.new()
	ka_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 tint : source_color = vec4(0.45, 0.92, 0.80, 0.28);
uniform float fade_end = 0.35;
uniform float speed = 1.8;
uniform float alpha_mult : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float start_fade = smoothstep(0.0, 0.08, UV.x);
	float end_fade = 1.0 - smoothstep(0.12, fade_end, UV.x);
	float pulse = 0.75 + 0.25 * sin(UV.x * 28.0 - TIME * speed * 6.28);
	float width = pow(max(1.0 - abs(UV.y - 0.5) * 2.0, 0.0), 3.0);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * start_fade * end_fade * pulse * width * alpha_mult;
}
"""
	knife_arc_mat = ShaderMaterial.new()
	knife_arc_mat.shader = ka_shader
	knife_arc_mat.set_shader_parameter("tint", Color(0.45, 0.92, 0.80, 0.28))
	knife_arc_mat.set_shader_parameter("alpha_mult", 0.0)
	knife_arc_mesh.material_override = knife_arc_mat
	knife_arc_mesh.visible = false
	add_child(knife_arc_mesh)

	knife_arc_marker = MeshInstance3D.new()
	var m_torus := TorusMesh.new()
	m_torus.inner_radius = 0.042 # Half size (was 0.085)
	m_torus.outer_radius = 0.062 # Half size (was 0.125)
	m_torus.rings = 18
	m_torus.ring_segments = 8
	knife_arc_marker.mesh = m_torus
	knife_arc_marker.top_level = true
	knife_arc_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	knife_arc_marker_mat = StandardMaterial3D.new()
	knife_arc_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	knife_arc_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	knife_arc_marker_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	knife_arc_marker_mat.albedo_color = Color(0.32, 0.94, 1.0, 0.65)
	knife_arc_marker.material_override = knife_arc_marker_mat
	knife_arc_marker.visible = false
	add_child(knife_arc_marker)

func _make_box(sz: Vector3, pos: Vector3, mat: Material, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func select_weapon(w: String) -> void:
	if not is_weapon_unlocked(w):
		if main_ref != null:
			main_ref.show_banner("LOCKED — UNLOCKS AT PHASE %d!" % maxi(1, get_weapon_floor(w)), Color(1.0, 0.55, 0.22))
		return
	var prev_w := weapon
	if prev_w != w:
		weapon_ammo_cache[prev_w] = ammo
		bow_drawing = false
		bow_draw_time = 0.0
	weapon = w
	if WEAPON_MAG_SIZES.has(w):
		max_ammo = int(WEAPON_MAG_SIZES[w])
		if prev_w != w:
			ammo = int(weapon_ammo_cache.get(w, max_ammo))
	elif w == "revolver":
		max_ammo = 6
		if prev_w != "revolver":
			ammo = int(weapon_ammo_cache.get(w, 6))
	elif w == "silenced_pistol":
		max_ammo = 12
		if prev_w != "silenced_pistol":
			ammo = int(weapon_ammo_cache.get(w, 12))
	elif w == "heavy_mg":
		max_ammo = 200
		if prev_w != "heavy_mg":
			ammo = int(weapon_ammo_cache.get(w, 200))
	else:
		max_ammo = 24
		if prev_w != w:
			ammo = int(weapon_ammo_cache.get(w, max_ammo))
	var col := Color(0.22, 0.74, 0.97)
	var sc := Vector3.ONE
	if w == "mg":
		col = Color(0.95, 0.72, 0.16)
		sc = Vector3(1.15, 1.15, 1.35)
	elif w == "heavy_mg":
		col = Color(1.0, 0.45, 0.08)
		sc = Vector3(1.55, 1.45, 2.25) # Massive heavyweight LMG silhouette!
	elif w == "knife":
		col = Color(0.82, 0.92, 1.0)
		sc = Vector3(0.85, 0.85, 0.85)
	elif w == "boomerang":
		col = Color(0.98, 0.85, 0.12)
		sc = Vector3(1.0, 1.0, 1.0)
	elif w == "molotov":
		col = Color(1.0, 0.42, 0.08)
		sc = Vector3(1.0, 1.0, 1.0)
	elif w == "sniper":
		col = Color(0.95, 0.95, 0.45)
		sc = Vector3(1.2, 1.2, 2.2)
	elif w == "nailgun":
		col = Color(0.35, 0.94, 1.0)
		sc = Vector3(1.3, 1.3, 1.6)
	elif w == "shotgun":
		col = Color(0.98, 0.52, 0.16)
		sc = Vector3(1.5, 1.3, 1.8)
	elif w == "harpoon":
		col = Color(0.98, 0.84, 0.22)
		sc = Vector3(1.2, 1.2, 2.0)
	elif w == "gravity":
		col = Color(1.0, 0.65, 0.14)
		sc = Vector3(1.8, 1.6, 1.6)
	elif w == "saw":
		col = Color(0.98, 0.28, 0.22)
		sc = Vector3(1.4, 1.1, 1.6)
	elif w == "uzi":
		col = Color(0.45, 0.95, 0.85)
		sc = Vector3(0.95, 0.95, 1.1)
	elif w == "emp":
		col = Color(0.28, 0.82, 1.0)
		sc = Vector3(1.3, 1.3, 1.8)
	elif w == "sticky":
		col = Color(0.25, 0.98, 0.48)
		sc = Vector3(1.4, 1.4, 1.5)
	elif w == "railgun":
		col = Color(0.25, 1.0, 0.72)
		sc = Vector3(1.4, 1.4, 2.4)
	elif w == "shuriken":
		col = Color(0.88, 0.94, 1.0)
		sc = Vector3(0.85, 0.85, 0.85)
	elif w == "flamethrower":
		col = Color(1.0, 0.42, 0.08)
		sc = Vector3(1.6, 1.5, 2.1)
	elif w == "bow":
		col = Color(0.68, 0.48, 0.24)
		sc = Vector3(1.2, 1.8, 1.1)
	elif w == "crossbow":
		col = Color(1.0, 0.25, 0.18)
		sc = Vector3(1.7, 1.1, 1.8)
	elif w == "firecrossbow":
		col = Color(1.0, 0.56, 0.12)
		sc = Vector3(1.7, 1.1, 1.8)
	elif w == "balloon_crossbow":
		col = Color(1.0, 0.28, 0.72)
		sc = Vector3(1.7, 1.1, 1.8)
	elif w == "revolver":
		col = Color(0.86, 0.88, 0.92)
		sc = Vector3(1.25, 1.32, 1.55)
	elif w == "silenced_pistol":
		col = Color(0.32, 0.36, 0.40)
		sc = Vector3(0.95, 1.05, 1.85) # Sleek long suppressor profile!
	elif w == "landshark":
		col = Color(0.28, 0.78, 1.0)
		sc = Vector3(1.9, 1.4, 2.2)
	elif w == "landshark_sticky":
		col = Color(0.22, 0.98, 0.48)
		sc = Vector3(1.9, 1.4, 2.2)
	elif w == "dog":
		col = Color(0.95, 0.72, 0.34)
		sc = Vector3(1.0, 1.0, 1.0)
	elif w == "dualswords":
		col = Color(0.22, 1.0, 0.72)
		sc = Vector3(1.0, 1.0, 1.0)
	elif w == "melee_fists":
		col = Color(0.98, 0.78, 0.22)
		sc = Vector3(1.0, 1.0, 1.0)
	elif w == "riot_shield":
		col = Color(0.28, 0.68, 0.98)
		sc = Vector3(1.6, 2.2, 0.6)
	elif w == "force_push":
		col = Color(0.66, 0.36, 1.0)
		sc = Vector3(1.0, 1.0, 1.0)
	elif w == "rocket":
		col = Color(0.18, 0.85, 0.42)
		sc = Vector3(2.0, 2.0, 3.4)
	accent_mat.albedo_color = col
	accent_mat.emission = col
	var w_is_swords := (w == "dualswords")
	var w_is_sticky := (w == "sticky")
	var w_is_heavy := (w in ["rocket", "mg", "heavy_mg", "sniper", "nailgun", "shotgun", "harpoon", "gravity", "saw", "emp", "railgun", "telekinesis", "flamethrower", "crossbow", "firecrossbow", "balloon_crossbow", "landshark", "landshark_sticky"])
	var has_fc_model: bool = fc_weapon_models.has(w)
	for wid in fc_weapon_models.keys():
		var wn: Node3D = fc_weapon_models[wid]
		if is_instance_valid(wn):
			wn.visible = (wid == w)
	var w_is_no_pistol := (w in ["melee_fists", "riot_shield", "mjolnir", "bow", "knife", "shuriken", "boomerang", "molotov", "force_push"])
	if left_pistol_model != null:
		left_pistol_model.visible = (not w_is_heavy and not w_is_swords and not w_is_sticky and not w_is_no_pistol and not has_fc_model)
	if right_pistol_model != null:
		right_pistol_model.visible = (not w_is_heavy and not w_is_swords and not w_is_sticky and not w_is_no_pistol and not has_fc_model)
	if rocket_model != null:
		rocket_model.visible = (w_is_heavy and not has_fc_model)
	if left_sword_mesh != null:
		left_sword_mesh.visible = w_is_swords
	if right_sword_mesh != null:
		right_sword_mesh.visible = w_is_swords
	if riot_shield_mesh != null:
		riot_shield_mesh.visible = (w == "riot_shield")
	if mjolnir_mesh != null:
		mjolnir_mesh.visible = (w == "mjolnir" or mjolnir_throw_active)
	if mjolnir_l_mesh != null:
		mjolnir_l_mesh.visible = (w == "mjolnir" and main_ref != null and "game_mode" in main_ref and main_ref.game_mode == "thor_experience") or mjolnir_l_state != 0
	if bow_mesh != null:
		bow_mesh.visible = (w == "bow")
	if sticky_mesh != null:
		sticky_mesh.visible = w_is_sticky
	if gravity_gun_rig != null:
		gravity_gun_rig.visible = false
	left_weapon.scale = sc
	right_weapon.scale = Vector3.ONE if w_is_heavy else sc
	if main_ref != null and main_ref.hud != null:
		main_ref.hud.set_active_weapon(w)

const JOY_CONFIG_PATH := "user://controller_map.cfg"
const JOY_ACTIONS := [
	["jump", "Jump / Double Jump"],
	["crouch", "Crouch / Slide (hold)"],
	["reload", "Reload"],
	["grenade", "Throw Grenade"],
	["prev_weapon", "Previous Weapon"],
	["next_weapon", "Next Weapon"],
	["shootdodge", "Shootdodge / Dive"],
	["quick_melee", "Quick Melee"],
	["heal", "Painkiller / Heal"],
	["zipline", "Zipline Hook"],
	["shoulder", "Swap Shoulder"],
	["gunfu", "Gun-Fu"],
	["weapon_wheel", "Weapon Wheel"],
]
const JOY_BUTTON_OPTIONS := [
	[JOY_BUTTON_A, "A"],
	[JOY_BUTTON_B, "B"],
	[JOY_BUTTON_X, "X"],
	[JOY_BUTTON_Y, "Y"],
	[JOY_BUTTON_LEFT_SHOULDER, "LB"],
	[JOY_BUTTON_RIGHT_SHOULDER, "RB"],
	[JOY_BUTTON_LEFT_STICK, "L3 (Stick L)"],
	[JOY_BUTTON_RIGHT_STICK, "R3 (Stick R)"],
	[JOY_BUTTON_DPAD_UP, "D-Pad ↑"],
	[JOY_BUTTON_DPAD_DOWN, "D-Pad ↓"],
	[JOY_BUTTON_DPAD_LEFT, "D-Pad ←"],
	[JOY_BUTTON_DPAD_RIGHT, "D-Pad →"],
	[JOY_BUTTON_BACK, "View / Back"],
	[-1, "— None —"],
]
const DEFAULT_JOY_BINDINGS := {
	"jump": JOY_BUTTON_A,
	"crouch": JOY_BUTTON_B,
	"reload": JOY_BUTTON_X,
	"grenade": JOY_BUTTON_Y,
	"prev_weapon": JOY_BUTTON_LEFT_SHOULDER,
	"next_weapon": JOY_BUTTON_RIGHT_SHOULDER,
	"shootdodge": JOY_BUTTON_LEFT_STICK,
	"quick_melee": JOY_BUTTON_RIGHT_STICK,
	"heal": JOY_BUTTON_DPAD_UP,
	"zipline": JOY_BUTTON_DPAD_DOWN,
	"shoulder": JOY_BUTTON_DPAD_LEFT,
	"gunfu": JOY_BUTTON_DPAD_RIGHT,
	"weapon_wheel": JOY_BUTTON_BACK,
}
var joy_bindings: Dictionary = DEFAULT_JOY_BINDINGS.duplicate()

func load_joy_bindings() -> void:
	joy_bindings = DEFAULT_JOY_BINDINGS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(JOY_CONFIG_PATH) == OK:
		for pair in JOY_ACTIONS:
			var act: String = pair[0]
			if cfg.has_section_key("xbox", act):
				joy_bindings[act] = int(cfg.get_value("xbox", act, DEFAULT_JOY_BINDINGS[act]))

func save_joy_bindings() -> void:
	var cfg := ConfigFile.new()
	for pair in JOY_ACTIONS:
		var act: String = pair[0]
		cfg.set_value("xbox", act, int(joy_bindings.get(act, DEFAULT_JOY_BINDINGS[act])))
	cfg.save(JOY_CONFIG_PATH)

func reset_joy_bindings() -> void:
	joy_bindings = DEFAULT_JOY_BINDINGS.duplicate()
	save_joy_bindings()

const KEY_CONFIG_PATH := "user://keyboard_bindings.cfg"
const KEY_ACTIONS := [
	["jump", "Jump / Wallrun"],
	["crouch", "Crouch / Slide"],
	["bullet_time", "Bullet Time"],
	["shootdodge", "Shootdodge"],
	["reload", "Reload"],
	["grenade", "Grenade"],
	["zipline", "Zipline Hook"],
	["gunfu", "Gun-Fu Kick"],
	["quick_melee", "Quick Melee"],
	["shoulder", "Switch Shoulder"],
	["throw_weapon", "Throw Weapon"],
	["heal", "Painkiller / Heal"],
	["weapon_wheel", "Weapon Wheel"],
	["consume", "Consume Orb"],
	["devastator", "Devastator"],
	["inf_bt", "Infinite Bullet Time"],
]
const KEY_OPTIONS := [
	[KEY_SPACE, "Space"],
	[KEY_SHIFT, "Shift"],
	[KEY_CTRL, "Ctrl"],
	[KEY_ALT, "Alt"],
	[KEY_TAB, "Tab"],
	[KEY_A, "A"], [KEY_B, "B"], [KEY_C, "C"], [KEY_D, "D"], [KEY_E, "E"],
	[KEY_F, "F"], [KEY_G, "G"], [KEY_H, "H"], [KEY_I, "I"], [KEY_J, "J"],
	[KEY_K, "K"], [KEY_L, "L"], [KEY_M, "M"], [KEY_N, "N"], [KEY_O, "O"],
	[KEY_P, "P"], [KEY_Q, "Q"], [KEY_R, "R"], [KEY_S, "S"], [KEY_T, "T"],
	[KEY_U, "U"], [KEY_V, "V"], [KEY_W, "W"], [KEY_X, "X"], [KEY_Y, "Y"],
	[KEY_Z, "Z"],
]
const DEFAULT_KEY_BINDINGS := {
	"jump": KEY_SPACE,
	"crouch": KEY_CTRL,
	"bullet_time": KEY_SHIFT,
	"shootdodge": KEY_G,
	"reload": KEY_R,
	"grenade": KEY_E,
	"zipline": KEY_F,
	"gunfu": KEY_Z,
	"quick_melee": KEY_V,
	"shoulder": KEY_Q,
	"throw_weapon": KEY_T,
	"heal": KEY_H,
	"weapon_wheel": KEY_C,
	"consume": KEY_U,
	"devastator": KEY_X,
	"inf_bt": KEY_P,
}
var key_bindings: Dictionary = DEFAULT_KEY_BINDINGS.duplicate()

func load_key_bindings() -> void:
	key_bindings = DEFAULT_KEY_BINDINGS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(KEY_CONFIG_PATH) == OK:
		for pair in KEY_ACTIONS:
			var act: String = pair[0]
			if cfg.has_section_key("keyboard", act):
				key_bindings[act] = int(cfg.get_value("keyboard", act, DEFAULT_KEY_BINDINGS[act]))

func save_key_bindings() -> void:
	var cfg := ConfigFile.new()
	for pair in KEY_ACTIONS:
		var act: String = pair[0]
		cfg.set_value("keyboard", act, int(key_bindings.get(act, DEFAULT_KEY_BINDINGS[act])))
	cfg.save(KEY_CONFIG_PATH)

func reset_key_bindings() -> void:
	key_bindings = DEFAULT_KEY_BINDINGS.duplicate()
	save_key_bindings()

func _is_fire_held() -> bool:
	var raw_held: bool = (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.35
	if require_fire_release:
		if not raw_held:
			require_fire_release = false
		return false
	return raw_held

func _is_alt_held() -> bool:
	return (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.35

func _rumble(weak: float = 0.25, strong: float = 0.45, dur: float = 0.12) -> void:
	if Input.get_connected_joypads().size() > 0:
		Input.start_joy_vibration(0, weak, strong, dur)

func _update_autopilot(dt: float) -> void:
	_ap_want_bt = false
	if main_ref == null or not ("enemies" in main_ref):
		_ap_move_dir = Vector3.ZERO
		return
	if hp < 50.0 and painkillers > 0:
		_use_painkiller()
	if ammo <= 0 and reload_timer <= 0.0:
		_start_reload()

	var eye := global_position + Vector3(0.0, 1.48, 0.0)
	var space := get_world_3d().direct_space_state
	var best_e: Node3D = null
	var best_score := 999999.0
	var nearby_count := 0
	for en in main_ref.enemies:
		if not is_instance_valid(en) or en.dying:
			continue
		var d: float = eye.distance_to(en.global_position)
		if d < 14.0:
			nearby_count += 1
		var head_pt: Vector3 = en.global_position + Vector3(0.0, 1.55, 0.0)
		var q := PhysicsRayQueryParameters3D.create(eye, head_pt)
		q.collision_mask = 1 # World geometry only
		var los_clear: bool = space.intersect_ray(q).is_empty()
		var sc: float = d + (0.0 if los_clear else 28.0)
		if sc < best_score:
			best_score = sc
			best_e = en

	if best_e == null:
		_ap_move_dir = Vector3.ZERO
		return

	# Smoothly track enemy head with human-like cinematic aim!
	var tgt_pos: Vector3 = best_e.global_position + Vector3(0.0, 1.55, 0.0)
	var to_t := tgt_pos - eye
	var flat_d := Vector2(to_t.x, to_t.z).length()
	var desired_yaw := atan2(-to_t.x, -to_t.z)
	var desired_pitch := clampf(atan2(to_t.y, maxf(0.1, flat_d)), -0.85, 0.85)
	cam_yaw = lerp_angle(cam_yaw, desired_yaw, clampf(dt * 8.5, 0.0, 1.0))
	cam_pitch = lerpf(cam_pitch, desired_pitch, clampf(dt * 8.5, 0.0, 1.0))
	rotation.y = cam_yaw

	# Dynamic strafing + comfortable combat spacing (~12-18m)
	_ap_strafe_timer -= dt
	if _ap_strafe_timer <= 0.0:
		_ap_strafe_sign *= -1.0
		_ap_strafe_timer = randf_range(1.4, 2.6)
	var fwd_flat := Vector3(to_t.x, 0.0, to_t.z).normalized() if flat_d > 0.1 else Vector3.ZERO
	var right_flat := Vector3(-fwd_flat.z, 0.0, fwd_flat.x)
	var mv := right_flat * _ap_strafe_sign
	if flat_d > 20.0:
		mv += fwd_flat * 0.85
	elif flat_d < 10.0:
		mv -= fwd_flat * 0.75
	_ap_move_dir = mv.normalized() if mv.length() > 0.05 else Vector3.ZERO

	# Cinematic Bullet Time when surrounded!
	if nearby_count >= 3 and (infinite_bt or bullet_time > 0.6):
		_ap_want_bt = true

	# Fire smoothly once aimed reasonably close & LOS clear
	var yaw_err := absf(wrapf(desired_yaw - cam_yaw, -PI, PI))
	var pitch_err := absf(desired_pitch - cam_pitch)
	if yaw_err < 0.24 and pitch_err < 0.24 and reload_timer <= 0.0:
		var fq := PhysicsRayQueryParameters3D.create(eye, tgt_pos)
		fq.collision_mask = 1
		if space.intersect_ray(fq).is_empty():
			_handle_attack()

func _unhandled_input(event: InputEvent) -> void:
	if main_ref != null and "choose_weapon_active" in main_ref and main_ref.choose_weapon_active:
		return # Let Main.gd handle Choose Your Weapon scroll/keys exactly once!
	if main_ref == null or not main_ref.is_running or main_ref.is_paused or main_ref.is_game_over:
		return
	# Invulnerable during Headshot Bullet-Cam / Final-Kill Replay Cam while player cannot move!
	# Keep Mjolnir's expanding lightning sphere ticking smoothly even during Bullet-Cam!
	if (("bullet_cam_active" in main_ref) and main_ref.bullet_cam_active) or (("flow_phase" in main_ref) and int(main_ref.flow_phase) == 1):
		return

	# Full Xbox Controller (XInput) remappable button mapping
	if event is InputEventJoypadButton and event.pressed:
		var b: int = int(event.button_index)
		if b == int(joy_bindings.get("jump", -1)):
			_handle_jump()
		elif b == int(joy_bindings.get("reload", -1)):
			_start_reload()
		elif b == int(joy_bindings.get("grenade", -1)):
			_throw_grenade()
		elif b == int(joy_bindings.get("prev_weapon", -1)):
			_cycle_weapon(-1)
		elif b == int(joy_bindings.get("next_weapon", -1)):
			_cycle_weapon(1)
		elif b == int(joy_bindings.get("shootdodge", -1)):
			_trigger_shootdodge()
		elif b == int(joy_bindings.get("quick_melee", -1)):
			_trigger_quick_melee()
		elif b == int(joy_bindings.get("heal", -1)):
			_use_painkiller()
		elif b == int(joy_bindings.get("zipline", -1)):
			_toggle_zipline()
		elif b == int(joy_bindings.get("shoulder", -1)):
			shoulder_side *= -1.0
			if main_ref != null:
				main_ref.show_banner("RIGHT SHOULDER" if shoulder_side > 0.0 else "LEFT SHOULDER", Color(0.75, 0.88, 0.96))
		elif b == int(joy_bindings.get("gunfu", -1)):
			_trigger_gunfu()
		elif b == int(joy_bindings.get("weapon_wheel", -1)):
			if main_ref != null and main_ref.hud != null and main_ref.hud.weapon_wheel != null:
				main_ref.hud.weapon_wheel.open_wheel()
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var fov_scale: float = clampf(camera.fov / 68.0, 0.15, 1.2) if camera != null else 1.0
		var sens: float = (main_ref.mouse_sensitivity if main_ref != null else 1.0) * fov_scale
		cam_yaw -= event.relative.x * 0.0024 * sens
		cam_pitch = clampf(cam_pitch - event.relative.y * 0.0022 * sens, -1.05, 1.05)

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT and weapon == "riot_shield":
			_trigger_shield_boomerang()
		elif event.button_index == MOUSE_BUTTON_RIGHT and weapon == "mjolnir" and not require_fire_release:
			_throw_left_mjolnir()
		elif event.button_index == MOUSE_BUTTON_RIGHT and weapon == "paintball" and main_ref != null and main_ref.has_method("detonate_paint_blobs"):
			main_ref.detonate_paint_blobs()
		elif event.button_index == MOUSE_BUTTON_RIGHT and weapon == "domino":
			_trigger_domino_dash()
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_trigger_quick_melee()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_weapon(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_weapon(1)

	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = int(event.keycode)
		if kc == int(key_bindings.get("jump", KEY_SPACE)):
			_handle_jump()
		elif kc == int(key_bindings.get("shootdodge", KEY_G)):
			_trigger_shootdodge()
		elif kc == int(key_bindings.get("reload", KEY_R)):
			_start_reload()
		elif kc == int(key_bindings.get("grenade", KEY_E)):
			_throw_grenade()
		elif kc == int(key_bindings.get("weapon_wheel", KEY_C)):
			if main_ref != null and main_ref.hud != null and main_ref.hud.weapon_wheel != null:
				main_ref.hud.weapon_wheel.open_wheel()
		elif kc == int(key_bindings.get("consume", KEY_U)):
			main_ref.try_consume_orb(global_position)
		elif kc == int(key_bindings.get("devastator", KEY_X)):
			_trigger_devastator()
		elif kc == int(key_bindings.get("inf_bt", KEY_P)):
			toggle_infinite_bt()
		elif kc == int(key_bindings.get("heal", KEY_H)):
			_use_painkiller()
		elif kc == int(key_bindings.get("zipline", KEY_F)):
			_toggle_zipline()
		elif kc == int(key_bindings.get("gunfu", KEY_Z)):
			_trigger_gunfu()
		elif kc == int(key_bindings.get("quick_melee", KEY_V)):
			_trigger_quick_melee()
		elif kc == int(key_bindings.get("shoulder", KEY_Q)):
			shoulder_side *= -1.0
			if main_ref != null:
				main_ref.show_banner("RIGHT SHOULDER" if shoulder_side > 0.0 else "LEFT SHOULDER", Color(0.75, 0.88, 0.96))
		elif kc == int(key_bindings.get("throw_weapon", KEY_T)):
			_throw_weapon()
		else:
			match event.keycode:
				KEY_1:
					select_weapon("pistols")
				KEY_2:
					select_weapon("mg")
				KEY_3:
					select_weapon("knife")
				KEY_4:
					select_weapon("boomerang")
				KEY_5:
					select_weapon("molotov")
				KEY_6:
					select_weapon("rocket")
				KEY_7:
					select_weapon("sniper")
				KEY_8:
					select_weapon("nailgun")
				KEY_9:
					select_weapon("shotgun")
				KEY_0:
					select_weapon("harpoon")
				KEY_O:
					toggle_infinite_fire()
				KEY_F8:
					debug_melee_hitbox = not debug_melee_hitbox
					if main_ref != null and main_ref.has_method("show_banner"):
						main_ref.show_banner("MELEE HITBOX: ON [F8]" if debug_melee_hitbox else "MELEE HITBOX: OFF [F8]", Color(0.28, 1.0, 0.72) if debug_melee_hitbox else Color(0.75, 0.85, 0.92))
				KEY_F10:
					autopilot_enabled = not autopilot_enabled
					if not autopilot_enabled:
						_ap_move_dir = Vector3.ZERO
						_ap_want_bt = false
					if main_ref != null and main_ref.has_method("show_banner"):
						main_ref.show_banner("AI AUTOPILOT: ON [F10]" if autopilot_enabled else "AI AUTOPILOT: OFF [F10]", Color(0.28, 1.0, 0.72) if autopilot_enabled else Color(0.75, 0.85, 0.92))
				KEY_N:
					if main_ref != null and main_ref.sfx != null:
						var tname: String = main_ref.sfx.next_track()
						main_ref.show_banner("TRACK: " + tname, Color(0.32, 0.92, 0.72))
				KEY_M:
					if main_ref != null and main_ref.sfx != null:
						var muted: bool = main_ref.sfx.toggle_music_mute()
						main_ref.show_banner("MUSIC: OFF [M]" if muted else "MUSIC: ON [M]", Color(0.75, 0.85, 0.92))
				KEY_L:
					flashlight_on = not flashlight_on
					if flashlight != null:
						flashlight.visible = flashlight_on
					if main_ref != null:
						main_ref.show_banner("FLASHLIGHT: ON [L]" if flashlight_on else "FLASHLIGHT: OFF [L]", Color(0.92, 0.96, 1.0))
				KEY_B:
					if main_ref != null and main_ref.hud != null:
						var on: bool = main_ref.hud.toggle_bodycam()
						main_ref.show_banner("BODYCAM LOOK: ON [B]" if on else "BODYCAM LOOK: OFF [B]", Color(0.95, 0.35, 0.35) if on else Color(0.75, 0.85, 0.92))

func _cycle_weapon(step: int) -> void:
	var idx := WEAPON_ORDER.find(weapon)
	if idx < 0:
		idx = 0
	for _i in range(WEAPON_ORDER.size()):
		idx = posmod(idx + step, WEAPON_ORDER.size())
		if is_weapon_unlocked(WEAPON_ORDER[idx]):
			select_weapon(WEAPON_ORDER[idx])
			return

func _handle_jump() -> void:
	if zip_active:
		zip_active = false
		if zip_cable_mesh != null:
			zip_cable_mesh.visible = false
		if zip_hook_mesh != null:
			zip_hook_mesh.visible = false
		velocity.y = 14.2
		jumps_left = 1
		main_ref.play_sfx("double_jump")
		main_ref.show_banner("ZIPLINE-VAULT!", Color(0.28, 0.96, 0.72))
		return
	if wall_running:
		velocity.y = 13.8
		velocity.x += wall_normal.x * 13.5
		velocity.z += wall_normal.z * 13.5
		wall_running = false
		wall_kick_lock = 0.2
		jumps_left = 1
		used_ninja_jump = true
		play_action_anim("wall_kick_flip")
		main_ref.play_sfx("wall_kick")
		main_ref.show_banner("WALL-KICK!", Color(0.98, 0.45, 0.45))
		main_ref.spawn_shockwave(global_position, Color(0.95, 0.25, 0.25), 2.4)
		return
	if is_on_floor():
		cancel_action_anim()
		velocity.y = 11.4
		jumps_left = 1
		_start_jump_roll()
		main_ref.play_sfx("jump")
		return
	if jumps_left > 0:
		velocity.y = 10.6
		jumps_left -= 1
		used_ninja_jump = true
		play_action_anim("wall_kick_flip")
		_start_jump_roll()
		main_ref.play_sfx("double_jump")
		main_ref.show_banner("DOUBLE JUMP!", Color(0.22, 0.74, 0.97))
		main_ref.spawn_shockwave(global_position, Color(0.22, 0.74, 0.97), 2.6)

func _start_jump_roll() -> void:
	# Normalized directional jump/dive vector (smooth in all 4 directions + diagonals!)
	roll_dir_x = 0.0
	roll_dir_z = 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		roll_dir_x = -1.0 # Forward dive
	elif Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		roll_dir_x = 1.0 # Backward dive
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		roll_dir_z = 1.0 # Left side dive
	elif Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		roll_dir_z = -1.0 # Right side dive
	if roll_dir_x != 0.0 or roll_dir_z != 0.0:
		var dv := Vector2(roll_dir_x, roll_dir_z).normalized()
		roll_dir_x = dv.x
		roll_dir_z = dv.y
		roll_timer = roll_duration
		if absf(roll_dir_z) > absf(roll_dir_x):
			play_action_anim("dodge_left" if roll_dir_z > 0.0 else "dodge_right")
		main_ref.spawn_smoke_puff(global_position + Vector3(0, 0.25, 0), 0.32, Color(0.85, 0.9, 0.88, 0.12))

func trigger_sword_deflect() -> void:
	var is_swinging_sword: bool = (melee_windup_timer > 0.0 or melee_active_timer > 0.0 or melee_active_clip.begins_with("sword_"))
	sword_deflect_timer = 0.24
	sword_deflect_side *= -1.0 # Alternate left/right diagonal cross-slashes on rapid deflects!
	# Block incoming bullets during a swing WITHOUT interrupting the running swing animation!
	if not is_swinging_sword:
		play_action_anim("sword_parry")
	shake = minf(MAX_TRAUMA, shake + 0.08)
	recoil = maxf(recoil, 0.18 if is_swinging_sword else 0.26)
	if muzzle_light != null:
		muzzle_light.light_color = Color(0.28, 1.0, 0.78)
		muzzle_light.position = Vector3(0.22 * sword_deflect_side, 1.4, -0.95)
		muzzle_light.light_energy = 4.2
		muzzle_timer = 0.08

func toggle_infinite_bt() -> void:
	if main_ref != null and "game_mode" in main_ref and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"]:
		infinite_bt = false
		main_ref.show_banner("SCHWARZ EXPERIENCE: 10s BT PER LEVEL ONLY", Color(0.95, 0.72, 0.25))
		return
	infinite_bt = not infinite_bt
	if infinite_bt:
		bullet_time = max_bullet_time
		main_ref.play_sfx("double_jump")
		main_ref.show_banner("INFINITE BULLET TIME: ON [P]", Color(0.22, 0.88, 1.0))
	else:
		main_ref.show_banner("INFINITE BULLET TIME: OFF [P]", Color(0.75, 0.82, 0.9))

func toggle_infinite_fire() -> void:
	infinite_fire = not infinite_fire
	if infinite_fire:
		reload_timer = 0.0
		ammo = max_ammo
		main_ref.play_sfx("reload")
		main_ref.show_banner("FULL-AUTO NO RELOAD: ON [O]", Color(0.98, 0.78, 0.16))
	else:
		main_ref.show_banner("FULL-AUTO NO RELOAD: OFF [O]", Color(0.75, 0.82, 0.9))

func _toggle_zipline() -> void:
	if zip_active:
		zip_active = false
		zip_phase = 0
		if zip_cable_mesh != null:
			zip_cable_mesh.visible = false
		if zip_hook_mesh != null:
			zip_hook_mesh.visible = false
		return
	if main_ref != null and "game_mode" in main_ref and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"] and zip_charges_left <= 0:
		main_ref.show_banner("NO ZIP CHARGES (0/5)!", Color(0.95, 0.42, 0.32))
		return
	var vp := get_viewport().get_visible_rect().size * 0.5
	var ray_from := camera.project_ray_origin(vp)
	var ray_dir := camera.project_ray_normal(vp)
	# Magnetic Hook-Anchor snap (checks glowing floor 1-3 anchors first, falls back to free raycast!)
	var best_anchor := Vector3.INF
	var best_dot := 0.88
	if main_ref != null and "hook_anchors" in main_ref:
		for ap in main_ref.hook_anchors:
			var a_pos: Vector3 = ap
			var to_a := a_pos - ray_from
			var dist := to_a.length()
			if dist > 2.8 and dist < 95.0:
				var d := to_a.normalized().dot(ray_dir)
				if d > best_dot:
					best_dot = d
					best_anchor = a_pos
	if best_anchor.is_finite():
		if main_ref != null and "game_mode" in main_ref and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"]:
			zip_charges_left = maxi(0, zip_charges_left - 1)
		zip_target = best_anchor
		zip_hook_pos = global_position + Vector3(0, 1.35, 0)
		zip_phase = 1 # Fly hook out first!
		zip_latch_timer = 0.0
		zip_active = true
		wall_running = false
		slide_timer = 0.0
		main_ref.play_sfx("claw")
		var z_msg := "HOOK ANCHOR (%d/5)" % zip_charges_left if (main_ref != null and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"]) else "HOOK ANCHOR!"
		main_ref.show_banner(z_msg, Color(0.28, 0.96, 0.72))
		return
	var q := PhysicsRayQueryParameters3D.create(ray_from, ray_from + ray_dir * 95.0)
	q.collision_mask = 1 # World walls, pillars, balconies & ceiling
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		main_ref.show_banner("NO ZIPLINE ANCHOR!", Color(0.75, 0.8, 0.88))
		return
	if main_ref != null and "game_mode" in main_ref and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"]:
		zip_charges_left = maxi(0, zip_charges_left - 1)
	zip_target = hit["position"]
	zip_hook_pos = global_position + Vector3(0, 1.35, 0)
	zip_phase = 1 # Fly hook out first!
	zip_latch_timer = 0.0
	zip_active = true
	wall_running = false
	slide_timer = 0.0
	main_ref.play_sfx("claw")
	var z_msg2 := "ZIPLINE (%d/5)" % zip_charges_left if (main_ref != null and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"]) else "ZIPLINE!"
	main_ref.show_banner(z_msg2, Color(0.28, 0.96, 0.72))

func _trigger_slide() -> void:
	if slide_timer > 0.0 or not is_on_floor():
		return
	var dir := _get_move_input_dir()
	if dir.length_squared() < 0.01:
		dir = -global_transform.basis.z
	dir = dir.normalized()
	velocity.x = dir.x * 19.5
	velocity.z = dir.z * 19.5
	slide_timer = 0.55
	main_ref.play_sfx("footstep")
	main_ref.show_banner("MARBLE SLIDE!", Color(0.42, 0.92, 0.72))
	main_ref.spawn_smoke_puff(global_position + Vector3(0, 0.2, 0), 0.7, Color(0.85, 0.88, 0.86, 0.45))

func _get_active_melee_limb_pos() -> Vector3:
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)
	if player_skel == null:
		return global_position + Vector3(0.0, 1.3, 0.0) + fwd * 0.5
	var candidates: Array[String] = []
	if melee_active_clip == "punch_jab":
		candidates = ["mixamorig_LeftHand", "mixamorig_LeftHandMiddle1", "mixamorig_RightHand"]
	elif melee_active_clip == "punch_cross":
		candidates = ["mixamorig_RightHand", "mixamorig_RightHandMiddle1", "mixamorig_LeftHand"]
	elif melee_active_clip == "gunfu_kick":
		candidates = ["mixamorig_RightFoot", "mixamorig_RightToeBase", "mixamorig_LeftFoot", "mixamorig_LeftToeBase"]
	elif melee_active_clip.begins_with("sword_"):
		candidates = ["mixamorig_RightHand", "mixamorig_LeftHand", "mixamorig_RightHandMiddle1", "mixamorig_LeftHandMiddle1"]
	else:
		candidates = ["mixamorig_LeftHand", "mixamorig_RightHand", "mixamorig_LeftFoot", "mixamorig_RightFoot", "mixamorig_LeftToeBase", "mixamorig_RightToeBase"]
	var best_score := -999.0
	var best_pos := global_position + Vector3(0.0, 1.3, 0.0) + fwd * 0.5
	var prefer_highest: bool = (melee_active_clip == "gunfu_kick")
	for bname in candidates:
		var bi := player_skel.find_bone(bname)
		if bi >= 0:
			var bp := player_skel.global_transform * player_skel.get_bone_global_pose(bi).origin
			# For gunfu_kick, pick the raised kicking foot (y) instead of the planted standing foot!
			var score: float = (bp.y - global_position.y) if prefer_highest else (bp - global_position).dot(fwd)
			if score > best_score:
				best_score = score
				best_pos = bp
	return best_pos

func _trigger_quick_melee() -> void:
	if gunfu_cooldown > 0.0:
		return
	var clips := ["punch_jab", "punch_cross", "gunfu_kick"]
	var chosen: String = clips[melee_combo_idx % clips.size()]
	melee_combo_idx += 1
	play_action_anim(chosen)
	var clip_len := 1.100
	if anim_player != null and anim_player.has_animation("schwarz/" + chosen):
		clip_len = anim_player.get_animation("schwarz/" + chosen).length
	gunfu_cooldown = clip_len # Lock next melee until current animation finishes!
	melee_active_clip = chosen
	melee_active_dmg = 65.0 if chosen == "gunfu_kick" else 42.0
	melee_active_radius = 0.5
	melee_windup_timer = 0.10 # Animation starts FIRST, then hitbox turns active (orange-red)!
	melee_active_duration = clip_len * 0.55
	melee_active_timer = 0.0
	melee_hit_enemies.clear()
	var fwd := -global_transform.basis.z
	velocity += fwd * 4.5
	recoil = 0.28
	shake = maxf(shake, 0.08)
	main_ref.play_sfx("claw")

func _trigger_gunfu() -> void:
	if gunfu_cooldown > 0.0:
		return
	gunfu_cooldown = 1.100 # Exact length of gunfu_kick animation
	recoil = 0.45
	shake = maxf(shake, 0.16)
	var fwd := -global_transform.basis.z
	velocity += fwd * 5.0
	play_action_anim("gunfu_kick")
	# Unified dynamic limb-tracked Gun-Fu kick: animation windup first, then active 0.5m foot hitbox!
	melee_active_clip = "gunfu_kick"
	melee_active_dmg = 65.0
	melee_active_radius = 0.5
	melee_windup_timer = 0.14
	melee_active_duration = 0.52
	melee_active_timer = 0.0
	melee_hit_enemies.clear()
	main_ref.play_sfx("claw")

func _throw_left_mjolnir() -> void:
	var is_thor: bool = (main_ref != null and "game_mode" in main_ref and main_ref.game_mode == "thor_experience")
	if not is_thor or mjolnir_l_state != 0 or weapon != "mjolnir":
		return
	mjolnir_l_state = 1
	mjolnir_l_hit_out.clear()
	mjolnir_l_hit_back.clear()
	mjolnir_l_pos = left_hand_attach.global_position if (left_hand_attach != null and is_instance_valid(left_hand_attach)) else (global_position + Vector3(-0.35, 1.32, 0.0))
	var aim_pt: Vector3 = _get_aim_point()
	var dir_l: Vector3 = aim_pt - mjolnir_l_pos
	mjolnir_l_throw_dir = dir_l.normalized() if dir_l.length_squared() > 0.001 else (-global_transform.basis.z)
	mjolnir_l_throw_spin = 0.0
	play_action_anim("overhand_throw")
	if main_ref != null:
		main_ref.play_sfx("claw")
		main_ref.show_banner("DUAL MJÖLNIR!", Color(0.32, 0.92, 1.0))

func _tick_left_mjolnir(raw_dt: float) -> void:
	if mjolnir_l_mesh == null:
		return
	var is_thor: bool = (main_ref != null and "game_mode" in main_ref and main_ref.game_mode == "thor_experience")
	mjolnir_l_mesh.visible = (is_thor and weapon == "mjolnir") or mjolnir_l_state != 0
	var m_home: Vector3 = left_hand_attach.global_position if (left_hand_attach != null and is_instance_valid(left_hand_attach)) else (global_position + Vector3(-0.35, 1.32, 0.0))
	if (mjolnir_l_state == 1 or mjolnir_l_state == 2) and (not _is_alt_held() or weapon != "mjolnir"):
		mjolnir_l_state = 3
		mjolnir_l_hit_back.clear()
		mjolnir_l_recall_total_dist = maxf(0.5, mjolnir_l_pos.distance_to(m_home))
		_trigger_mjolnir_blast(mjolnir_l_pos)
	if mjolnir_l_state == 1:
		var prev_p := mjolnir_l_pos
		var next_p := prev_p + mjolnir_l_throw_dir * (26.0 * raw_dt)
		var hit_wall := false
		var space := get_world_3d().direct_space_state
		if space != null:
			var excludes: Array = [get_rid()]
			for _step in range(4):
				var q := PhysicsRayQueryParameters3D.create(prev_p, next_p, 1, excludes)
				var res := space.intersect_ray(q)
				if res.is_empty():
					break
				var col: Object = res["collider"]
				var hpos_w: Vector3 = res["position"]
				var hnorm_w: Vector3 = res["normal"]
				if col != null and col.has_method("shatter_complete"):
					col.shatter_complete(hpos_w, mjolnir_l_throw_dir)
					if col is CollisionObject3D:
						excludes.append((col as CollisionObject3D).get_rid())
					continue
				if col != null and col.has_method("take_wall_damage"):
					col.take_wall_damage(9999.0, hpos_w, hnorm_w)
					if col is DestructibleLight and col is CollisionObject3D:
						excludes.append((col as CollisionObject3D).get_rid())
						continue
				next_p = hpos_w
				hit_wall = true
				break
		mjolnir_l_pos = next_p
		mjolnir_l_mesh.global_position = mjolnir_l_pos
		mjolnir_l_mesh.global_basis = (Basis(Vector3.UP, atan2(-mjolnir_l_throw_dir.x, -mjolnir_l_throw_dir.z)) * Basis(Vector3.RIGHT, deg_to_rad(-90.0))).scaled(Vector3.ONE * 0.70)
		if main_ref != null and "enemies" in main_ref:
			for e in main_ref.enemies:
				if not is_instance_valid(e) or e.dying or (e in mjolnir_l_hit_out):
					continue
				var ep: Vector3 = e.global_position
				var closest := Vector3(ep.x, clampf(mjolnir_l_pos.y, ep.y + 0.15, ep.y + 1.75), ep.z)
				if mjolnir_l_pos.distance_to(closest) <= 0.55:
					mjolnir_l_hit_out.append(e)
					e.stun_timer = maxf(e.stun_timer, 0.8)
					e.velocity += mjolnir_l_throw_dir * 9.0 + Vector3(0.0, 1.4, 0.0)
					main_ref.spawn_shockwave(mjolnir_l_pos, Color(0.32, 0.90, 1.0), 1.5)
					main_ref.play_sfx("mjolnir_hit")
					var head_pt_out: Vector3 = e.head_node.global_position + Vector3(0.0, 0.08, 0.0) if ("head_node" in e and e.head_node != null) else (ep + Vector3(0.0, 1.58, 0.0))
					var seg_out := next_p - prev_p
					var proj_out := clampf((head_pt_out - prev_p).dot(seg_out) / maxf(0.0001, seg_out.length_squared()), 0.0, 1.0)
					var near_head_out := prev_p + seg_out * proj_out
					var is_hs_out: bool = (near_head_out.distance_to(head_pt_out) <= 0.42) or (e.has_method("is_headshot_pos") and e.is_headshot_pos(mjolnir_l_pos))
					e.last_hit_kind = "mjolnir"
					if is_hs_out:
						var hpos: Vector3 = head_pt_out
						main_ref.kill_cam_timer = maxf(main_ref.kill_cam_timer, 1.05)
						_trigger_mjolnir_blast(hpos, 0.50, 7.00, 195.0, 45.0, 0.65, "MJÖLNIR HEADSHOT!")
						e.take_damage(170.0, true, hpos, mjolnir_l_throw_dir)
					else:
						e.take_damage(85.0, false, Vector3(mjolnir_l_pos.x, ep.y + 1.25, mjolnir_l_pos.z), mjolnir_l_throw_dir)
		if hit_wall:
			mjolnir_l_state = 2
			if main_ref != null:
				main_ref.play_sfx("mjolnir_hit")
	elif mjolnir_l_state == 2:
		mjolnir_l_mesh.global_position = mjolnir_l_pos
	elif mjolnir_l_state == 3:
		var to_hand := m_home - mjolnir_l_pos
		var rem := to_hand.length()
		if rem <= 1.15:
			mjolnir_l_state = 0
			mjolnir_l_mesh.global_position = m_home
		else:
			var rdir := to_hand / rem
			var prev_r := mjolnir_l_pos
			var next_r := mjolnir_l_pos + rdir * minf(rem, 32.0 * raw_dt)
			var space_r := get_world_3d().direct_space_state
			if space_r != null:
				var excludes_r: Array = [get_rid()]
				for _step_r in range(4):
					var qr := PhysicsRayQueryParameters3D.create(prev_r, next_r, 1, excludes_r)
					var res_r := space_r.intersect_ray(qr)
					if res_r.is_empty():
						break
					var col_r: Object = res_r["collider"]
					var hpos_r: Vector3 = res_r["position"]
					if col_r != null and col_r.has_method("shatter_complete"):
						col_r.shatter_complete(hpos_r, rdir)
						if col_r is CollisionObject3D:
							excludes_r.append((col_r as CollisionObject3D).get_rid())
						continue
					if col_r != null and col_r is DestructibleLight:
						col_r.take_wall_damage(9999.0, hpos_r, res_r["normal"])
						if col_r is CollisionObject3D:
							excludes_r.append((col_r as CollisionObject3D).get_rid())
						continue
					break
			mjolnir_l_pos = next_r
			var ru: float = clampf(1.0 - (mjolnir_l_pos.distance_to(m_home) / maxf(0.5, mjolnir_l_recall_total_dist)), 0.0, 1.0)
			mjolnir_l_throw_spin = ru * TAU * 2.0
			mjolnir_l_mesh.global_position = mjolnir_l_pos
			mjolnir_l_mesh.global_basis = (Basis(Vector3.UP, atan2(-rdir.x, -rdir.z)) * Basis(Vector3.RIGHT, mjolnir_l_throw_spin)).scaled(Vector3.ONE * 0.70)
			if main_ref != null and "enemies" in main_ref:
				for e in main_ref.enemies:
					if not is_instance_valid(e) or e.dying or (e in mjolnir_l_hit_back):
						continue
					var ep: Vector3 = e.global_position
					var closest := Vector3(ep.x, clampf(mjolnir_l_pos.y, ep.y + 0.15, ep.y + 1.75), ep.z)
					if mjolnir_l_pos.distance_to(closest) <= 0.55:
						mjolnir_l_hit_back.append(e)
						e.stun_timer = maxf(e.stun_timer, 0.8)
						e.velocity += rdir * 9.0 + Vector3(0.0, 1.4, 0.0)
						main_ref.spawn_shockwave(mjolnir_l_pos, Color(0.32, 0.90, 1.0), 1.5)
						main_ref.play_sfx("mjolnir_hit")
						var head_pt_b: Vector3 = e.head_node.global_position + Vector3(0.0, 0.08, 0.0) if ("head_node" in e and e.head_node != null) else (ep + Vector3(0.0, 1.58, 0.0))
						var is_hs_back: bool = (mjolnir_l_pos.distance_to(head_pt_b) <= 0.45) or (e.has_method("is_headshot_pos") and e.is_headshot_pos(mjolnir_l_pos))
						e.last_hit_kind = "mjolnir"
						if is_hs_back:
							var hpos_b: Vector3 = head_pt_b
							main_ref.kill_cam_timer = maxf(main_ref.kill_cam_timer, 1.05)
							_trigger_mjolnir_blast(hpos_b, 0.50, 7.00, 195.0, 45.0, 0.65, "MJÖLNIR HEADSHOT!")
							e.take_damage(170.0, true, hpos_b, rdir)
						else:
							e.take_damage(85.0, false, Vector3(mjolnir_l_pos.x, ep.y + 1.25, mjolnir_l_pos.z), rdir)
	elif mjolnir_l_mesh.visible and left_hand_attach != null and is_instance_valid(left_hand_attach):
		var lh_b := left_hand_attach.global_transform.basis.orthonormalized()
		var held_bl := (lh_b * Basis(Vector3.RIGHT, deg_to_rad(90.0))).scaled(Vector3.ONE * 0.70)
		mjolnir_l_mesh.global_basis = held_bl
		mjolnir_l_mesh.global_position = m_home - held_bl.y.normalized() * 0.11

func _trigger_domino_dash() -> void:
	var f := -global_transform.basis.z
	if camera != null:
		f = -camera.global_transform.basis.z
	f.y = 0.0
	if f.length_squared() < 0.01:
		f = Vector3.FORWARD
	f = f.normalized()
	velocity.x = f.x * 30.0
	velocity.z = f.z * 30.0
	velocity.y = maxf(velocity.y, 2.2)
	if main_ref != null:
		if main_ref.has_method("domino_dash_hit"):
			main_ref.domino_dash_hit(global_position, f)
		if main_ref.has_method("play_sfx"):
			main_ref.play_sfx("wall_kick")

func _trigger_shield_boomerang() -> void:
	if shield_throw_active or weapon != "riot_shield":
		return
	shield_throw_active = true
	shield_throw_t = 0.0
	shield_throw_spin = 0.0
	shield_throw_start = global_position + Vector3(0.0, 1.22, 0.0)
	var aim_fwd: Vector3 = (-camera.global_transform.basis.z) if camera != null else (-global_transform.basis.z)
	shield_throw_dir = aim_fwd.normalized() if aim_fwd.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)
	var r_vec := shield_throw_dir.cross(Vector3.UP)
	if r_vec.length_squared() < 0.001:
		r_vec = global_transform.basis.x
	shield_throw_right = r_vec.normalized()
	shield_throw_hit_out.clear()
	shield_throw_hit_back.clear()
	play_action_anim("overhand_throw")
	if main_ref != null:
		main_ref.play_sfx("claw")
		main_ref.show_banner("SHIELD BOOMERANG!", Color(0.28, 0.82, 1.0))

func _trigger_mjolnir_blast(pos: Vector3, start_r: float = 0.40, end_r: float = 3.00, near_dmg: float = 150.0, far_dmg: float = 30.0, dur: float = 0.48, banner: String = "MJÖLNIR RECALL!") -> void:
	# Starts an expanding lightning sphere (start_r -> end_r over dur).
	# Damage is applied live as the expanding wave touches each enemy (1 hit per enemy!).
	mjolnir_orb_pos = pos
	mjolnir_orb_duration = maxf(0.1, dur)
	mjolnir_orb_timer = mjolnir_orb_duration
	mjolnir_orb_start_r = start_r
	mjolnir_orb_end_r = end_r
	mjolnir_orb_near_dmg = near_dmg
	mjolnir_orb_far_dmg = far_dmg
	mjolnir_orb_hit_enemies.clear()
	mjolnir_orb_hit_env.clear()
	if mjolnir_orb_mesh != null:
		mjolnir_orb_mesh.global_position = pos
		mjolnir_orb_mesh.scale = Vector3.ONE * start_r
		mjolnir_orb_mesh.visible = true
	if mjolnir_orb_light != null:
		mjolnir_orb_light.global_position = pos
		mjolnir_orb_light.visible = true
	if main_ref != null:
		main_ref.spawn_shockwave(pos, Color(0.28, 0.88, 1.0), minf(9.0, end_r * 1.15))
		main_ref.play_sfx("mjolnir_thunder")
		shake = maxf(shake, 0.36 if end_r >= 5.0 else 0.26)
		main_ref.show_banner(banner, Color(0.32, 0.92, 1.0))

func _tick_mjolnir_orb(dt: float) -> void:
	if mjolnir_orb_timer <= 0.0:
		return
	mjolnir_orb_timer = maxf(0.0, mjolnir_orb_timer - dt)
	var orb_u: float = clampf(1.0 - mjolnir_orb_timer / maxf(0.1, mjolnir_orb_duration), 0.0, 1.0)
	# Expanding sphere radius from mjolnir_orb_start_r -> mjolnir_orb_end_r in lockstep with damage wave!
	var cur_radius: float = lerpf(mjolnir_orb_start_r, mjolnir_orb_end_r, orb_u)
	# Live radial wave damage as the expanding orb physically touches each enemy (1 hit per enemy!)
	if main_ref != null and "enemies" in main_ref:
		for e in main_ref.enemies:
			if not is_instance_valid(e) or e.dying or (e in mjolnir_orb_hit_enemies):
				continue
			var dist: float = e.global_position.distance_to(mjolnir_orb_pos)
			if dist <= cur_radius:
				mjolnir_orb_hit_enemies.append(e)
				var span: float = maxf(0.1, mjolnir_orb_end_r - mjolnir_orb_start_r)
				var fall_t: float = clampf((dist - mjolnir_orb_start_r) / span, 0.0, 1.0)
				var dmg: float = lerpf(mjolnir_orb_near_dmg, mjolnir_orb_far_dmg, fall_t)
				e.stun_timer = maxf(e.stun_timer, 1.2)
				var bdir: Vector3 = (e.global_position - mjolnir_orb_pos).normalized() if dist > 0.01 else Vector3.FORWARD
				e.velocity += Vector3(bdir.x, 0.45, bdir.z).normalized() * 12.0
				e.take_damage(dmg, false, e.global_position + Vector3(0.0, 1.25, 0.0), bdir)
				main_ref.play_sfx("mjolnir_hit")
	# Heavy environmental destruction: shatter DestructiblePillars, props & DestructibleLights touched by the orb!
	if main_ref != null:
		if "pillars" in main_ref:
			for p in main_ref.pillars:
				if not is_instance_valid(p) or (p in mjolnir_orb_hit_env):
					continue
				if p.global_position.distance_to(mjolnir_orb_pos) <= cur_radius + 0.85:
					mjolnir_orb_hit_env.append(p)
					var pdir: Vector3 = (p.global_position - mjolnir_orb_pos).normalized()
					if pdir.length_squared() < 0.001:
						pdir = Vector3.UP
					if p.has_method("shatter_complete"):
						p.shatter_complete(p.global_position + Vector3(0.0, 1.2, 0.0), pdir)
					else:
						p.take_wall_damage(9999.0, p.global_position + Vector3(0.0, 1.2, 0.0), pdir)
		if "destructible_lights" in main_ref:
			for dl in main_ref.destructible_lights:
				if not is_instance_valid(dl) or (dl in mjolnir_orb_hit_env):
					continue
				if dl.global_position.distance_to(mjolnir_orb_pos) <= cur_radius + 0.85:
					mjolnir_orb_hit_env.append(dl)
					dl.take_wall_damage(999.0, dl.global_position, Vector3.DOWN)
	# Double flash: STRONG primary flash -> brief dip -> WEAKER secondary after-flash -> fade out
	var flash_i: float = 0.0
	if orb_u < 0.22:
		flash_i = lerpf(1.35, 0.95, orb_u / 0.22)
	elif orb_u < 0.40:
		flash_i = 0.14
	elif orb_u < 0.68:
		flash_i = lerpf(0.68, 0.46, (orb_u - 0.40) / 0.28)
	else:
		flash_i = lerpf(0.46, 0.0, (orb_u - 0.68) / 0.32)
	if mjolnir_orb_mesh != null:
		mjolnir_orb_mesh.visible = (mjolnir_orb_timer > 0.0 and flash_i > 0.02)
		mjolnir_orb_mesh.scale = Vector3.ONE * cur_radius
		mjolnir_orb_mesh.rotation.y += dt * 1.8
		var om := (mjolnir_orb_mesh as GeometryInstance3D).material_override as ShaderMaterial
		if om != null:
			om.set_shader_parameter("intensity", clampf(flash_i, 0.0, 1.6))
	if mjolnir_orb_light != null:
		mjolnir_orb_light.visible = (mjolnir_orb_timer > 0.0)
		mjolnir_orb_light.light_energy = 16.0 * flash_i

func _throw_weapon() -> void:
	if throw_cooldown > 0.0:
		return
	throw_cooldown = 0.75
	reload_timer = 0.0
	ammo = max_ammo
	var origin := global_position + Vector3(0, 1.5, 0)
	var aim := _get_aim_point()
	var dir := (aim - origin).normalized()
	main_ref.play_sfx("reload")
	main_ref.spawn_thrown_weapon(origin, dir * 34.0)
	main_ref.show_banner("WEAPON THROW! (+RELOAD)", Color(0.98, 0.82, 0.16))

func _trigger_shootdodge() -> void:
	if shootdodge_timer > 0.0 or (not infinite_bt and bullet_time < 0.25):
		return
	var dir := _get_move_input_dir()
	if dir.length_squared() < 0.01:
		dir = -global_transform.basis.z
	dir = dir.normalized()
	velocity.x = dir.x * 17.5
	velocity.z = dir.z * 17.5
	velocity.y = 6.2
	shootdodge_timer = 0.72
	cancel_action_anim()
	main_ref.play_sfx("double_jump")
	main_ref.show_banner("SHOOTDODGE!", Color(0.22, 0.74, 0.97))

func auto_downgrade_weapon() -> String:
	# Walk backwards down SCHWARZ_EXPERIENCE_LADDER (true strength order!) when in schwarz_experience
	var ladder: Array = main_ref.SCHWARZ_EXPERIENCE_LADDER if (main_ref != null and "game_mode" in main_ref and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"] and "SCHWARZ_EXPERIENCE_LADDER" in main_ref) else WEAPON_ORDER
	var cur_idx: int = ladder.find(weapon)
	if cur_idx < 0:
		cur_idx = ladder.size()
	var endless := ["knife", "bow", "melee_fists", "riot_shield", "dualswords", "mjolnir"]
	for i in range(cur_idx - 1, -1, -1):
		var cand: String = str(ladder[i])
		if not is_weapon_unlocked(cand):
			continue
		if cand in endless or int(weapon_ammo_cache.get(cand, 0)) > 0 or int(weapon_reserve_cache.get(cand, 0)) > 0:
			select_weapon(cand)
			if main_ref != null:
				main_ref.show_banner("EMPTY! -> %s" % str(WEAPON_LABELS.get(cand, cand.to_upper())), Color(0.98, 0.72, 0.18))
			return cand
	# Ultimate fallback: endless Throwing Knife
	select_weapon("knife")
	if main_ref != null:
		main_ref.show_banner("EMPTY! -> THROWING KNIFE", Color(0.98, 0.72, 0.18))
	return "knife"

func _start_reload() -> void:
	if main_ref != null and "game_mode" in main_ref and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"]:
		if weapon in ["melee_fists", "dualswords", "riot_shield", "mjolnir"]:
			return
		if weapon in ["knife", "bow"]:
			# Endless ammo: refill immediately instead of locking at 0!
			ammo = max_ammo
			weapon_ammo_cache[weapon] = max_ammo
			reload_timer = 0.0
			return
		var res_left: int = int(weapon_reserve_cache.get(weapon, 0))
		if res_left <= 0:
			if ammo <= 0:
				weapon_ammo_cache[weapon] = 0
				auto_downgrade_weapon()
			return
		# Has reserve ammo -> fall through to real 1.0x reload!
	if reload_timer > 0.0 or ammo >= max_ammo:
		return
	var rmult: float = 1.0 if (main_ref != null and "game_mode" in main_ref and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"]) else (maxf(0.5, float(main_ref.reload_speed_mult)) if (main_ref != null and "reload_speed_mult" in main_ref) else 2.0)
	reload_timer = 1.1 / rmult # 2.0x = 0.55s, 1.0x = 1.10s, 0.5x = 2.20s
	play_action_anim("reload_pistol")
	main_ref.play_sfx("reload")
	main_ref.show_banner("RELOADING...", Color(0.22, 0.74, 0.97))

func _use_painkiller() -> void:
	if painkillers <= 0 or hp >= max_hp:
		return
	painkillers -= 1
	hp = minf(max_hp, hp + 35.0)
	play_action_anim("consume")
	main_ref.play_sfx("heal")
	main_ref.show_banner("PAINKILLER +35 HP", Color(0.29, 0.87, 0.5))

func _trigger_devastator() -> void:
	if biomass < 100.0:
		main_ref.show_banner("BIOMASS < 100%!", Color(0.65, 0.72, 0.8))
		return
	biomass = 0.0
	main_ref.trigger_explosion(global_position, 18.0, 260.0, "BIO-DEVASTATOR!!")

func _get_aim_point() -> Vector3:
	# Parallax-fix: raycast straight from Camera3D center (excluding player body), 100m fallback!
	var vp := get_viewport().get_visible_rect().size * 0.5
	var ray_from := camera.project_ray_origin(vp)
	var ray_dir := camera.project_ray_normal(vp)
	var ray_to := ray_from + ray_dir * 100.0
	var q := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
	q.collision_mask = 1 | 4 # World | Enemy
	q.exclude = [get_rid()] # Never hit own player capsule!
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		return hit["position"]
	return ray_to

func _get_throw_origin() -> Vector3:
	# Shared right-hand overhand release point for ALL throwing weapons & trajectory previews!
	if right_hand_attach != null and is_instance_valid(right_hand_attach):
		return right_hand_attach.global_position + Vector3(0.0, 0.14, 0.0) - global_transform.basis.z * 0.16
	return global_position + Vector3(0.0, 1.72, 0.0) + global_transform.basis.x * 0.42 - global_transform.basis.z * 0.28

func _throw_grenade() -> void:
	if grenades <= 0:
		main_ref.show_banner("NO GRENADES!", Color(0.65, 0.72, 0.8))
		return
	grenades -= 1
	var aim := _get_aim_point()
	_queue_throw(func():
		if main_ref != null and is_instance_valid(main_ref):
			var th_o := _get_throw_origin()
			var th_d := (aim - th_o).normalized()
			main_ref.spawn_grenade(th_o, th_d * 22.0 + Vector3(0, 5.5, 0))
	)
	main_ref.show_banner("GRENADE! (%d left)" % grenades, Color(0.29, 0.87, 0.5))

func _get_weapon_muzzle_origin(forward_push: float = 0.58) -> Vector3:
	# Unified barrel/hand muzzle origin for ALL weapons (standing, crouch, slide, shootdodge):
	# always at the animated right hand and guaranteed >= 0.92m ahead of player center so bullets & flashes never clip inside the model!
	var fwd := -global_transform.basis.z
	var right := global_transform.basis.x
	if right_hand_attach != null and is_instance_valid(right_hand_attach):
		var hand_p := right_hand_attach.global_position
		var rel_fwd := (hand_p - global_position).dot(fwd)
		var extra_fwd := maxf(forward_push, 0.92 - rel_fwd)
		return hand_p + fwd * extra_fwd
	var is_sliding: bool = (slide_timer > 0.0) or (current_anim_state == "slide")
	var h: float = 0.62 if is_sliding else (0.96 if current_anim_state == "crouch" else 1.42)
	return global_position + Vector3(0.0, h, 0.0) + right * 0.28 + fwd * 0.95

func _handle_attack() -> void:
	if fire_cooldown > 0.0 or reload_timer > 0.0:
		return
	var origin := _get_weapon_muzzle_origin(0.58)
	var aim := _get_aim_point()
	var dir := (aim - origin).normalized()

	if WEAPON_MAG_SIZES.has(weapon):
		if not infinite_fire:
			if ammo <= 0:
				_start_reload()
				return
			ammo -= 1
			if ammo <= 0:
				_start_reload()
		else:
			ammo = max_ammo

	if weapon == "pistols":
		if not infinite_fire:
			if ammo <= 0:
				_start_reload()
				return
			ammo -= 1
		else:
			ammo = max_ammo
		fire_cooldown = 0.075 if infinite_fire else 0.13
		recoil = 0.35
		shake = maxf(shake, 0.07)
		gun_hand = -gun_hand
		var hand_off := global_transform.basis.x * (gun_hand * 0.048) # +50% precision
		var gun_origin := origin + hand_off
		var gun_dir := (aim - gun_origin).normalized()
		muzzle_light.global_position = gun_origin
		muzzle_light.light_energy = 5.2
		muzzle_timer = 0.05
		main_ref.play_sfx("shoot")
		main_ref.spawn_bullet(gun_origin, gun_dir, true, 22.0, 108.0, 2.45) # 9mm dual pistols (balanced: 3 body / 2 HS on trooper)
		main_ref.spawn_shell_casing(gun_origin, global_transform.basis.x * gun_hand)
		if randf() < 0.3:
			main_ref.spawn_smoke_puff(gun_origin + gun_dir * 0.6, 0.11, Color(0.85, 0.88, 0.9, 0.025)) # Ultra-subtle wisp or nothing
		if not infinite_fire and ammo == 0:
			_start_reload()
	elif weapon == "mg":
		if not infinite_fire:
			if ammo <= 0:
				_start_reload()
				return
			ammo -= 1
		else:
			ammo = max_ammo
		fire_cooldown = 0.048 if infinite_fire else 0.068
		recoil = 0.24
		shake = maxf(shake, 0.055)
		var spread := Vector3(randf_range(-0.00625, 0.00625), randf_range(-0.005, 0.005), randf_range(-0.00625, 0.00625)) # +50% MG precision
		var mg_dir := (dir + spread).normalized()
		var mg_origin := _get_weapon_muzzle_origin(0.68)
		muzzle_light.global_position = mg_origin
		muzzle_light.light_energy = 4.6
		muzzle_timer = 0.04
		main_ref.play_sfx("assault_rifle")
		main_ref.spawn_bullet(mg_origin, mg_dir, true, 20.0, 165.0, 1.55) # MG (+50% precision)
		main_ref.spawn_shell_casing(mg_origin, global_transform.basis.x)
		if not infinite_fire and ammo == 0:
			_start_reload()
	elif weapon == "heavy_mg":
		if reload_timer > 0.0:
			return
		if not infinite_fire:
			if ammo <= 0:
				_start_reload()
				return
			ammo -= 1
		else:
			ammo = max_ammo
		fire_cooldown = 0.042 if infinite_fire else 0.062
		recoil = 0.34
		shake = maxf(shake, 0.11)
		var hspread := Vector3(randf_range(-0.011, 0.011), randf_range(-0.008, 0.008), randf_range(-0.011, 0.011))
		var hmg_dir := (dir + hspread).normalized()
		var hmg_origin := _get_weapon_muzzle_origin(0.82)
		muzzle_light.global_position = hmg_origin
		muzzle_light.light_energy = 7.5
		muzzle_timer = 0.06
		main_ref.play_sfx("rocket") # Booming heavyweight rifle roar!
		main_ref.spawn_bullet(hmg_origin, hmg_dir, true, 38.0, 185.0, 1.9)
		main_ref.spawn_shell_casing(hmg_origin, global_transform.basis.x)
		if not infinite_fire and ammo == 0:
			_start_reload()
	elif weapon == "knife":
		fire_cooldown = 0.8 # Max 1 throwing knife every 0.8 seconds (instant reset on headshot!)
		recoil = 0.38
		shake = maxf(shake, 0.06)
		main_ref.play_sfx("claw")
		var k_orig := _get_throw_origin()
		var k_dir := (aim - k_orig).normalized()
		var k_right := k_dir.cross(Vector3.UP).normalized()
		if k_right.length_squared() < 0.001:
			k_right = global_transform.basis.x
		var k_vel := k_dir.rotated(k_right, deg_to_rad(4.0)).normalized() * 42.0 + Vector3(0, 0.9, 0)
		var k_g: float = 6.75 * (main_ref.gravity_scale if (main_ref != null and "gravity_scale" in main_ref) else 1.0)
		# Trigger cinematic bullet cam on knife headshot!
		var b_triggered := false
		var sp_k := get_world_3d().direct_space_state
		if sp_k != null and main_ref != null and main_ref.has_method("start_sniper_bullet_cam") and not main_ref.bullet_cam_active:
			var kp := k_orig
			var kv := k_vel
			for _si in range(36):
				var next_kp := kp + kv * 0.045
				kv.y -= k_g * 0.045
				var qk := PhysicsRayQueryParameters3D.create(kp, next_kp)
				qk.collision_mask = 1 | 4
				qk.exclude = [get_rid()]
				var kh := sp_k.intersect_ray(qk)
				if not kh.is_empty():
					var kc = kh["collider"]
					var khp: Vector3 = kh["position"]
					if kc is Enemy and not kc.dying and kc.has_method("is_headshot_pos") and kc.is_headshot_pos(khp):
						main_ref.start_sniper_bullet_cam(k_orig, khp, (khp - k_orig).normalized(), kc as Enemy, true)
						b_triggered = true
					break
				kp = next_kp
		if not b_triggered:
			_queue_throw(func():
				if main_ref != null and is_instance_valid(main_ref):
					var rel_o := _get_throw_origin()
					var rel_d := (aim - rel_o).normalized()
					var rel_r := rel_d.cross(Vector3.UP).normalized()
					if rel_r.length_squared() < 0.001:
						rel_r = global_transform.basis.x
					# Exact 12m ballistic zeroing for v=42.0 m/s, g=6.75 m/s^2: theta = 0.5 * asin(g*d / v^2) (~1.32 deg)
					var k_spd := 42.0
					var k_grav := 6.75 * (float(main_ref.gravity_scale) if "gravity_scale" in main_ref else 1.0)
					var zero_rad := 0.5 * asin(clampf((k_grav * 12.0) / (k_spd * k_spd), -1.0, 1.0))
					var rel_v := rel_d.rotated(rel_r, zero_rad).normalized() * k_spd
					main_ref.spawn_knife(rel_o, rel_v)
			)
		main_ref.show_banner("THROWING KNIFE!", Color(0.82, 0.92, 1.0))
	elif weapon == "boomerang":
		fire_cooldown = 0.55 if infinite_fire else 0.85
		recoil = 0.42
		shake = maxf(shake, 0.07)
		main_ref.play_sfx("double_jump")
		_queue_throw(func():
			if main_ref != null and is_instance_valid(main_ref):
				var bo := _get_throw_origin()
				main_ref.spawn_boomerang(bo, (aim - bo).normalized() * 51.0)
		)
		main_ref.show_banner("BOOMERANG!", Color(0.98, 0.84, 0.14))
	elif weapon == "molotov":
		fire_cooldown = 0.65 if infinite_fire else 1.05
		recoil = 0.36
		shake = maxf(shake, 0.09)
		main_ref.play_sfx("jump")
		_queue_throw(func():
			if main_ref != null and is_instance_valid(main_ref):
				var mo := _get_throw_origin()
				main_ref.spawn_molotov(mo, (aim - mo).normalized() * 36.0 + Vector3(0, 3.1, 0))
		)
		main_ref.show_banner("MOLOTOV COCKTAIL!", Color(1.0, 0.45, 0.1))
	elif weapon == "sniper":
		fire_cooldown = 0.55 if infinite_fire else 0.95
		recoil = 0.7
		shake = maxf(shake, 0.22)
		var q_sn := PhysicsRayQueryParameters3D.create(origin, origin + dir * 160.0)
		q_sn.collision_mask = 4 # Wallbang: penetrates every wall, desk & pillar!
		var hit_sn := get_world_3d().direct_space_state.intersect_ray(q_sn)
		if not hit_sn.is_empty():
			var hpos: Vector3 = hit_sn["position"]
			var hcol: Object = hit_sn["collider"]
			if hcol != null and hcol.has_method("is_headshot_pos") and hcol.is_headshot_pos(hpos) and hcol is Enemy:
				main_ref.start_sniper_bullet_cam(origin + global_transform.basis.x * 0.3, hpos, dir, hcol as Enemy)
				return
		muzzle_light.global_position = origin
		muzzle_light.light_energy = 7.0
		muzzle_timer = 0.06
		main_ref.play_sfx("sniper")
		main_ref.spawn_bullet(origin, dir, true, 79.0, 260.0, 0.65, true) # Balanced wall-piercing sniper (headshot = instant kill!)
	elif weapon == "nailgun":
		fire_cooldown = 0.16 if infinite_fire else 0.24
		recoil = 0.22
		shake = maxf(shake, 0.06)
		var ng_origin := _get_weapon_muzzle_origin(0.72)
		muzzle_light.global_position = ng_origin
		muzzle_light.light_energy = 4.2
		muzzle_timer = 0.04
		main_ref.play_sfx("ricochet")
		main_ref.spawn_nail(ng_origin, (aim - ng_origin).normalized() * 118.0) # Laser-precise center trajectory!
	elif weapon == "shotgun":
		fire_cooldown = 0.36 if infinite_fire else 0.58
		recoil = 0.65
		shake = maxf(shake, 0.22)
		muzzle_light.global_position = origin
		muzzle_light.light_energy = 6.5
		muzzle_timer = 0.06
		main_ref.play_sfx("rocket")
		for i in range(8):
			var sp := Vector3(randf_range(-0.065, 0.065), randf_range(-0.045, 0.045), randf_range(-0.065, 0.065))
			main_ref.spawn_bullet(origin, (dir + sp).normalized(), true, 18.0, 95.0, 3.8)
	elif weapon == "harpoon":
		fire_cooldown = 0.48 if infinite_fire else 0.72
		recoil = 0.42
		main_ref.fire_harpoon(origin, dir)
	elif weapon == "gravity":
		fire_cooldown = 0.32 if infinite_fire else 0.48
		recoil = 0.55
		shake = maxf(shake, 0.22)
		gravity_claw_kick = 1.0 # Snap claws wide open!
		if gravity_held_body != null and is_instance_valid(gravity_held_body):
			# New Gravity Gun Launch (Punt): apply_central_impulse(dir * 35.0 * mass) + HL2 impact dmg & 28ms hitstop!
			var rb := gravity_held_body
			gravity_held_body = null
			gravity_grab_cooldown = 0.55
			rb.freeze = false
			rb.sleeping = false
			rb.gravity_scale = 1.0
			rb.apply_central_impulse(dir * 35.0 * rb.mass)
			# Attach cached mass*speed enemy-impact watcher (zero per-shot script compile!)
			if shared_grav_impact_script == null:
				shared_grav_impact_script = GDScript.new()
				shared_grav_impact_script.source_code = """
extends Node
var rb: RigidBody3D = null
var main_ref: Node = null
var life: float = 2.0
func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0 or rb == null or not is_instance_valid(rb):
		queue_free()
		return
	var spd: float = rb.linear_velocity.length()
	if spd < 6.0:
		return
	if main_ref != null:
		for e in main_ref.enemies:
			if is_instance_valid(e) and not e.dying and e.global_position.distance_to(rb.global_position) < 1.65:
				var dmg: float = clampf(rb.mass * spd * 2.2, 45.0, 260.0)
				e.take_damage(dmg, false, rb.global_position, rb.linear_velocity.normalized())
				main_ref.hit_stop_timer = 0.028 # Crisp 28ms HL2 impact hit-stop!
				main_ref.play_sfx("slam")
				queue_free()
				return
"""
				shared_grav_impact_script.reload()
			var iw := Node.new()
			iw.set_script(shared_grav_impact_script)
			iw.set("rb", rb)
			iw.set("main_ref", main_ref)
			rb.add_child(iw)
			main_ref.play_sfx("wall_kick") # Punchy kinetic launch thump
			main_ref.show_banner("GRAVITY LAUNCH!", Color(1.0, 0.72, 0.18))
		else:
			# Not holding anything: direct raycast punt on any RigidBody3D within 10m + blast wave & projectile deflect!
			var pq := PhysicsRayQueryParameters3D.create(origin, origin + dir * 10.0)
			pq.exclude = [get_rid()]
			var phit := get_world_3d().direct_space_state.intersect_ray(pq)
			if not phit.is_empty() and phit["collider"] is RigidBody3D:
				var target_rb := phit["collider"] as RigidBody3D
				if target_rb.mass <= 50.0:
					target_rb.freeze = false
					target_rb.sleeping = false
					target_rb.gravity_scale = 1.0
					target_rb.apply_central_impulse(dir * 35.0 * target_rb.mass)
					main_ref.play_sfx("wall_kick")
			main_ref.fire_gravity_gun(origin, dir)
			for node in main_ref.get_children():
				if node is Projectile and not node.from_player:
					if node.global_position.distance_to(origin) < 14.0:
						var to_p: Vector3 = (node.global_position - origin).normalized()
						if to_p.dot(dir) > 0.55:
							node.from_player = true
							node.velocity = dir * maxf(38.0, node.velocity.length() * 1.4)
							main_ref.show_banner("PROJECTILE DEFLECTED!", Color(1.0, 0.62, 0.16))
	elif weapon == "saw":
		fire_cooldown = 0.28 if infinite_fire else 0.44
		recoil = 0.38
		main_ref.play_sfx("claw")
		main_ref.spawn_saw(origin, dir * 48.0)
	elif weapon == "uzi":
		fire_cooldown = 0.035 if infinite_fire else 0.048
		recoil = 0.16
		shake = maxf(shake, 0.04)
		gun_hand = -gun_hand
		var usp := Vector3(randf_range(-0.018, 0.018), randf_range(-0.014, 0.014), randf_range(-0.018, 0.018))
		var u_orig := origin + global_transform.basis.x * (gun_hand * 0.18)
		main_ref.play_sfx("shoot")
		main_ref.spawn_bullet(u_orig, (dir + usp).normalized(), true, 14.0, 102.0, 2.8)
		main_ref.spawn_shell_casing(u_orig, global_transform.basis.x * gun_hand)
	elif weapon == "emp":
		fire_cooldown = 0.42 if infinite_fire else 0.65
		recoil = 0.32
		main_ref.fire_emp_arc(origin, dir)
	elif weapon == "sticky":
		fire_cooldown = 0.38 if infinite_fire else 0.62
		recoil = 0.36
		main_ref.play_sfx("jump")
		_queue_throw(func():
			if main_ref != null and is_instance_valid(main_ref):
				var so := _get_throw_origin()
				main_ref.spawn_sticky(so, (aim - so).normalized() * 34.0 + Vector3(0, 2.8, 0))
		)
	elif weapon == "proximity_mine":
		fire_cooldown = 0.42 if infinite_fire else 0.68
		recoil = 0.28
		main_ref.play_sfx("jump")
		_queue_throw(func():
			if main_ref != null and is_instance_valid(main_ref):
				var so := _get_throw_origin()
				main_ref.spawn_proximity_mine(so, (aim - so).normalized() * 28.0 + Vector3(0, 2.6, 0))
		)
	elif weapon == "sentry_turret":
		fire_cooldown = 0.85
		if main_ref != null and main_ref.has_method("spawn_sentry_turret"):
			main_ref.spawn_sentry_turret(global_position, -global_transform.basis.z)
	elif weapon == "golden_turret":
		fire_cooldown = 0.85
		if main_ref != null and main_ref.has_method("spawn_golden_turret"):
			main_ref.spawn_golden_turret(global_position, -global_transform.basis.z)
	elif weapon == "domino":
		fire_cooldown = 0.24
		if main_ref != null and main_ref.has_method("spawn_domino"):
			main_ref.spawn_domino(origin, dir, global_position, -global_transform.basis.z)
	elif weapon == "paintball":
		fire_cooldown = 0.08 if infinite_fire else 0.11
		recoil = 0.10
		main_ref.fire_paintball(origin, dir)
	elif weapon == "glass_bottle":
		fire_cooldown = 0.36 if infinite_fire else 0.56
		recoil = 0.24
		main_ref.play_sfx("jump")
		_queue_throw(func():
			if main_ref != null and is_instance_valid(main_ref):
				var bo := _get_throw_origin()
				main_ref.spawn_glass_bottle(bo, (aim - bo).normalized() * 34.0 + Vector3(0.0, 3.2, 0.0))
		)
	elif weapon == "cat":
		fire_cooldown = 0.28
		if main_ref != null and main_ref.has_method("toggle_cat_pointer"):
			main_ref.toggle_cat_pointer()
	elif weapon == "railgun":
		fire_cooldown = 0.65 if infinite_fire else 1.15
		recoil = 0.85
		shake = maxf(shake, 0.35)
		main_ref.fire_railgun_beam(origin, dir)
	elif weapon == "telekinesis":
		fire_cooldown = 1.0
		recoil = 0.08
		var vp_tk := get_viewport().get_visible_rect().size * 0.5
		var tk_from := camera.project_ray_origin(vp_tk) if camera != null else origin
		var tk_dir := camera.project_ray_normal(vp_tk) if camera != null else dir
		main_ref.fire_telekinesis(tk_from, tk_dir)
	elif weapon == "shuriken":
		fire_cooldown = 0.42 if infinite_fire else 0.56
		recoil = 0.22
		main_ref.play_sfx("claw")
		var sh_orig := _get_weapon_muzzle_origin(0.45)
		var sh_dir := (aim - sh_orig).normalized()
		shuriken_burst_dir = sh_dir
		main_ref.spawn_shuriken(sh_orig, sh_dir * 52.0 + Vector3(0.0, 0.45, 0.0)) # Shot #1 immediately with pistol_shoot!
		shuriken_burst_left = 2 # Shots #2 & #3 follow cleanly at +0.065s & +0.130s!
		shuriken_burst_timer = 0.065
	elif weapon == "flamethrower":
		fire_cooldown = 0.055
		recoil = 0.08
		var fsp := Vector3(randf_range(-0.08, 0.08), randf_range(-0.03, 0.05), randf_range(-0.08, 0.08))
		main_ref.spawn_flame(origin + dir * 0.8, (dir + fsp).normalized() * 40.0) # +100% flamethrower range with gravity arc!
	elif weapon == "bow":
		fire_cooldown = 0.34 if infinite_fire else 0.52
		recoil = 0.28
		shake = maxf(shake, 0.05)
		main_ref.play_sfx("claw")
		var a_vel := (aim - origin).normalized() * 78.0
		var a_g: float = 3.84 * (main_ref.gravity_scale if (main_ref != null and "gravity_scale" in main_ref) else 1.0)
		var a_cam_triggered := false
		var sp_a := get_world_3d().direct_space_state
		if sp_a != null and main_ref != null and main_ref.has_method("start_sniper_bullet_cam") and not main_ref.bullet_cam_active:
			var ap := origin
			var av := a_vel
			for _si in range(42):
				var next_ap := ap + av * 0.045
				av.y -= a_g * 0.045
				var qa := PhysicsRayQueryParameters3D.create(ap, next_ap)
				qa.collision_mask = 1 | 4
				qa.exclude = [get_rid()]
				var ah := sp_a.intersect_ray(qa)
				if not ah.is_empty():
					var ac = ah["collider"]
					var ahp: Vector3 = ah["position"]
					if ac is Enemy and not ac.dying and ac.has_method("is_headshot_pos") and ac.is_headshot_pos(ahp):
						main_ref.start_sniper_bullet_cam(origin + global_transform.basis.x * 0.25, ahp, (ahp - origin).normalized(), ac as Enemy, false, true)
						a_cam_triggered = true
					break
				ap = next_ap
		if not a_cam_triggered:
			main_ref.spawn_arrow(origin, a_vel) # 100% precision (zero spread, zero loft offset)
	elif weapon == "crossbow":
		fire_cooldown = 0.48 if infinite_fire else 0.78
		recoil = 0.42
		shake = maxf(shake, 0.14)
		main_ref.play_sfx("ricochet")
		main_ref.spawn_explosive_bolt(origin, (aim - origin).normalized() * 92.0 + Vector3(0, 0.6, 0))
	elif weapon == "firecrossbow":
		fire_cooldown = 0.44 if infinite_fire else 0.68
		recoil = 0.36
		shake = maxf(shake, 0.11)
		main_ref.spawn_fire_bolt(origin, (aim - origin).normalized() * 88.0 + Vector3(0, 0.6, 0))
	elif weapon == "balloon_crossbow":
		fire_cooldown = 0.44 if infinite_fire else 0.72
		recoil = 0.34
		shake = maxf(shake, 0.09)
		main_ref.play_sfx("ricochet")
		main_ref.spawn_balloon_bolt(origin, (aim - origin).normalized() * 88.0 + Vector3(0, 0.6, 0))
	elif weapon == "revolver":
		if reload_timer > 0.0:
			return
		if not infinite_fire and ammo <= 0:
			_start_reload()
			return
		if not infinite_fire:
			ammo -= 1
		fire_cooldown = 0.24 if infinite_fire else 0.38
		recoil = 0.46
		shake = maxf(shake, 0.20)
		muzzle_timer = 0.08
		if muzzle_light != null:
			muzzle_light.light_energy = 6.2
		play_action_anim("pistol_shoot")
		main_ref.play_sfx("rocket") # Heavy booming revolver report (same as heavy_mg)!
		var r_sp := Vector3(randf_range(-0.004, 0.004), randf_range(-0.004, 0.004), randf_range(-0.004, 0.004))
		main_ref.spawn_bullet(origin, (dir + r_sp).normalized(), true, 72.0, 128.0, 1.8)
		main_ref.spawn_shell_casing(origin + Vector3(0, 0.1, 0), Vector3(cos(cam_yaw), 0, -sin(cam_yaw)))
		if not infinite_fire and ammo == 0:
			_start_reload()
	elif weapon == "silenced_pistol":
		if reload_timer > 0.0:
			return
		if not infinite_fire and ammo <= 0:
			_start_reload()
			return
		if not infinite_fire:
			ammo -= 1
		fire_cooldown = 0.14 if infinite_fire else 0.18
		recoil = 0.14 # Subtle suppressed recoil
		shake = maxf(shake, 0.04)
		muzzle_timer = 0.03
		if muzzle_light != null:
			muzzle_light.light_energy = 1.1 # Very subtle suppressed flash
		play_action_anim("pistol_shoot")
		main_ref.play_sfx("silenced")
		var s_sp := Vector3(randf_range(-0.002, 0.002), randf_range(-0.002, 0.002), randf_range(-0.002, 0.002))
		main_ref.spawn_bullet(origin, (dir + s_sp).normalized(), true, 34.0, 90.0, 2.2)
		main_ref.spawn_shell_casing(origin + Vector3(0, 0.1, 0), Vector3(cos(cam_yaw), 0, -sin(cam_yaw)))
		if not infinite_fire and ammo == 0:
			_start_reload()
	elif weapon == "landshark":
		fire_cooldown = 0.65 if infinite_fire else 1.2
		recoil = 0.48
		shake = maxf(shake, 0.16)
		main_ref.spawn_land_shark(origin, dir, false)
	elif weapon == "landshark_sticky":
		fire_cooldown = 0.65 if infinite_fire else 1.2
		recoil = 0.48
		shake = maxf(shake, 0.16)
		main_ref.spawn_land_shark(origin, dir, true)
	elif weapon == "dog":
		fire_cooldown = 0.55 if infinite_fire else 0.95
		recoil = 0.18
		shake = maxf(shake, 0.06)
		main_ref.spawn_attack_dog(origin, dir, aim)
	elif weapon == "dualswords":
		recoil = 0.32
		shake = maxf(shake, 0.10)
		# Use snappy, matched-length sword clips only (sword_slash_l=0.433s, sword_slash_r=0.533s)
		var combo_clips := ["sword_slash_l", "sword_slash_r"]
		var chosen_sw: String = combo_clips[sword_combo_idx % combo_clips.size()]
		play_action_anim(chosen_sw)
		sword_combo_idx += 1
		var clip_len: float = 0.433 if chosen_sw == "sword_slash_l" else 0.533
		if anim_player != null and anim_player.has_animation("schwarz/" + chosen_sw):
			clip_len = anim_player.get_animation("schwarz/" + chosen_sw).length
		fire_cooldown = maxf(0.38, clip_len * 0.95)
		melee_active_clip = chosen_sw
		melee_active_dmg = 95.0
		melee_active_radius = 0.42
		# Synchronized with real clip progress (ticked in player_dt so Slow-Mo stays locked!)
		melee_windup_timer = clip_len * 0.25
		melee_active_duration = clip_len * 0.78
		melee_active_timer = 0.0
		blade_tips_valid = false
		melee_hit_enemies.clear()
		var fwd := -global_transform.basis.z
		velocity += fwd * 2.2
		main_ref.play_sfx("claw")
	elif weapon == "melee_fists":
		_trigger_quick_melee()
	elif weapon == "riot_shield":
		fire_cooldown = 1.100 # Exact length of shield_dash animation
		recoil = 0.30
		shake = maxf(shake, 0.16)
		var fwd_s := -global_transform.basis.z
		fwd_s.y = 0.0
		fwd_s = fwd_s.normalized() if fwd_s.length_squared() > 0.01 else Vector3(0, 0, -1)
		shield_dash_dir = fwd_s
		shield_dash_timer = 0.22 # Live charge forward; dismembers enemies on impact!
		shield_hit_enemies.clear()
		play_action_anim("shield_dash")
		main_ref.play_sfx("wall_kick")
		main_ref.spawn_shockwave(origin + fwd_s * 1.4, Color(0.18, 0.58, 1.0), 2.8)
		main_ref.show_banner("SHIELD DASH!", Color(0.28, 0.68, 0.98))
	elif weapon == "mjolnir":
		if mjolnir_state == 0:
			# Hold LMB: Mjolnir flies out (sticks in wall while held); release LMB to recall!
			mjolnir_state = 1
			mjolnir_throw_active = true
			mjolnir_throw_spin = 0.0
			mjolnir_apex_fired = false
			mjolnir_pos = right_hand_attach.global_position if (right_hand_attach != null and is_instance_valid(right_hand_attach)) else (global_position + Vector3(0.0, 1.32, 0.0))
			mjolnir_throw_dir = dir.normalized() if dir.length_squared() > 0.001 else (-global_transform.basis.z)
			mjolnir_hit_out.clear()
			mjolnir_hit_back.clear()
			fire_cooldown = 0.12
			play_action_anim("overhand_throw")
			main_ref.play_sfx("wall_kick")
			main_ref.show_banner("MJÖLNIR!", Color(0.32, 0.90, 1.0))
	elif weapon == "force_push":
		fire_cooldown = 0.48
		recoil = 0.35
		shake = maxf(shake, 0.20)
		play_action_anim("spell_shoot")
		var fwd_f := -global_transform.basis.z
		main_ref.play_sfx("wall_kick")
		main_ref.spawn_shockwave(origin + fwd_f * 2.6, Color(0.66, 0.36, 1.0), 5.6)
		for e in main_ref.enemies:
			if is_instance_valid(e) and not e.dying:
				var to_e: Vector3 = e.global_position - global_position
				if to_e.length() < 11.0 and to_e.normalized().dot(fwd_f) > 0.35:
					e.stun_timer = 1.1
					e.velocity += to_e.normalized() * 22.0 + Vector3(0.0, 6.5, 0.0)
					e.take_damage(45.0, false, e.global_position + Vector3(0, 1.2, 0), fwd_f)
		main_ref.show_banner("FORCE PUSH!", Color(0.66, 0.36, 1.0))
	elif weapon == "rocket":
		if not infinite_fire:
			if rockets <= 0:
				main_ref.show_banner("NO ROCKETS!", Color(0.65, 0.72, 0.8))
				return
			rockets -= 1
		fire_cooldown = 0.28 if infinite_fire else 0.55
		recoil = 0.65
		shake = maxf(shake, 0.28)
		main_ref.play_sfx("rocket")
		main_ref.spawn_rocket(origin, dir * 52.0)
		main_ref.spawn_smoke_puff(origin - dir * 0.9, 0.85, Color(0.65, 0.65, 0.68, 0.14)) # Very transparent rear backblast wisp
		main_ref.show_banner("ROCKET ∞!" if infinite_fire else ("ROCKET! (%d left)" % rockets), Color(0.98, 0.5, 0.12))
	# Trigger upper-body pistol_shoot animation only when upright (avoids Spine/Spine1 twist on crouch/slide/roll!)
	if current_anim_state not in ["crouch", "slide", "roll"] and shootdodge_timer <= 0.0 and weapon not in ["revolver", "silenced_pistol", "dualswords", "melee_fists", "riot_shield", "mjolnir", "knife", "boomerang", "molotov", "sticky", "landshark_sticky", "dog", "force_push"]:
		play_action_anim("pistol_shoot")

func is_crouching_now() -> bool:
	var crouch_btn: int = int(joy_bindings.get("crouch", -1))
	var crouch_key: Key = int(key_bindings.get("crouch", KEY_CTRL)) as Key
	return Input.is_key_pressed(crouch_key) or (crouch_btn >= 0 and Input.is_joy_button_pressed(0, crouch_btn as JoyButton))

func _get_move_input_dir() -> Vector3:
	if autopilot_enabled:
		return _ap_move_dir
	var f := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var r := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var d := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		d += f
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		d -= f
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		d += r
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		d -= r
	# Gamepad Left Stick support (axis 0 = X, axis 1 = Y)
	var jx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var jy := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(jx) > 0.2 or absf(jy) > 0.2:
		d += r * jx - f * jy
	return d.normalized() if d.length_squared() > 0.01 else Vector3.ZERO

func take_damage(amount: float, _is_headshot: bool = false, _hit_pos: Vector3 = Vector3.ZERO, _hit_dir: Vector3 = Vector3.ZERO) -> void:
	if main_ref == null or not main_ref.is_running or main_ref.is_paused or main_ref.is_game_over:
		return
	# Invulnerable during Headshot Bullet-Cam / Final-Kill Replay Cam while player cannot move!
	# Keep Mjolnir's expanding lightning sphere ticking smoothly even during Bullet-Cam!
	if (("bullet_cam_active" in main_ref) and main_ref.bullet_cam_active) or (("flow_phase" in main_ref) and int(main_ref.flow_phase) == 1):
		return
	# Blue pentagonal Riot Shield: RMB raises shield -> 0 damage from the front!
	if weapon == "riot_shield" and amount > 0.0:
		var from_front := true
		if _hit_dir.length_squared() > 0.01:
			var p_fwd := -global_transform.basis.z
			p_fwd.y = 0.0
			var h_flat := Vector3(_hit_dir.x, 0.0, _hit_dir.z)
			if h_flat.length_squared() > 0.01 and p_fwd.length_squared() > 0.01:
				# Shot moving opposite to player's forward vector came from the front!
				from_front = (h_flat.normalized().dot(p_fwd.normalized()) < -0.2)
		if shield_raised and from_front:
			main_ref.play_sfx("ricochet")
			main_ref.show_banner("BLOCKED!", Color(0.28, 0.78, 1.0))
			return # 0 damage from the front!
		amount *= 0.20
		play_action_anim("shield_break" if amount > 8.0 else "shield_idle")
		main_ref.play_sfx("ricochet")
	hp -= amount
	shake = maxf(shake, 0.22)
	main_ref.play_sfx("hit")
	main_ref.hud.flash_hit()
	if hp <= 0.0:
		hp = 0.0
		play_action_anim("death")
		_spawn_death_ragdoll(_hit_dir)
		main_ref.trigger_game_over()
	else:
		play_action_anim("hit_head" if _is_headshot else "hit_chest")

func _spawn_death_ragdoll(hit_dir: Vector3) -> void:
	if player_ragdoll != null and is_instance_valid(player_ragdoll):
		return
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = 1.3
	rb.angular_damp = 2.0 # Prevent wild ragdoll spinning (>= 1.5 per spec)
	rb.linear_damp = 0.6
	rb.position = global_position + Vector3(0, 1.0, 0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.85
	cs.shape = cap
	rb.add_child(cs)
	get_parent().add_child(rb)
	var idir := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector3(0, 0.3, 1)
	idir.y = clampf(idir.y + 0.25, 0.0, 0.7)
	rb.apply_central_impulse(idir.normalized() * 8.5)
	rb.angular_velocity = Vector3(-4.5, randf_range(-2.0, 2.0), randf_range(-3.0, 3.0))
	player_ragdoll = rb
	if main_ref != null:
		main_ref.register_ragdoll(rb)

func _physics_process(delta: float) -> void:
	if main_ref == null or not main_ref.is_running or main_ref.is_paused or main_ref.is_game_over:
		return
	# Invulnerable during Headshot Bullet-Cam / Final-Kill Replay Cam while player cannot move!
	# Keep Mjolnir's expanding lightning sphere ticking smoothly even during Bullet-Cam!
	if (("bullet_cam_active" in main_ref) and main_ref.bullet_cam_active) or (("flow_phase" in main_ref) and int(main_ref.flow_phase) == 1):
		_tick_mjolnir_orb(delta / maxf(0.05, Engine.time_scale))
		return

	# Bullet Time is triggered ONLY by Shift (RMB is pure aim/zoom!)
	var rmb_bt := false
	var bt_key: Key = int(key_bindings.get("bullet_time", KEY_SHIFT)) as Key
	var want_bt := _ap_want_bt or ((Input.is_key_pressed(bt_key) or rmb_bt or shootdodge_timer > 0.0) and (infinite_bt or bullet_time > 0.01))
	bt_active = want_bt

	# Real-time delta compensating for Engine.time_scale so player moves crisply at 0.464x in BT
	var raw_dt := delta / maxf(0.05, Engine.time_scale)
	var player_dt := raw_dt * lerpf(0.8, 0.464, main_ref.bt_blend)
	anim_time += player_dt

	if infinite_bt:
		bullet_time = max_bullet_time
	elif want_bt:
		bullet_time = maxf(0.0, bullet_time - raw_dt) # Real seconds: 8.0s max, +2.5s per kill (+3.5s headshot) & +3.0s per orb!

	if reload_timer > 0.0:
		reload_timer -= player_dt
		if reload_timer <= 0.0:
			if main_ref != null and "game_mode" in main_ref and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"] and not (weapon in ["knife", "bow"]):
				var res_now: int = int(weapon_reserve_cache.get(weapon, 0))
				var need: int = mini(max_ammo - ammo, res_now)
				ammo += need
				weapon_reserve_cache[weapon] = maxi(0, res_now - need)
				weapon_ammo_cache[weapon] = ammo
				main_ref.show_banner("RELOADED (%d/%d (%d))" % [ammo, max_ammo, int(weapon_reserve_cache.get(weapon, 0))], Color(0.29, 0.87, 0.5))
			else:
				ammo = max_ammo
				main_ref.show_banner("MAG FULL (%d)" % max_ammo, Color(0.29, 0.87, 0.5))

	if muzzle_timer > 0.0:
		muzzle_timer -= raw_dt
		if muzzle_flash_mesh != null:
			muzzle_flash_mesh.position = muzzle_light.position
			muzzle_flash_mesh.visible = true
			muzzle_flash_mesh.rotation.z += raw_dt * 32.0
		if muzzle_timer <= 0.0:
			muzzle_light.light_energy = 0.0
			muzzle_light.light_color = Color(1.0, 0.92, 0.42) # Reset color after cyan sword parry flash
			if muzzle_flash_mesh != null:
				muzzle_flash_mesh.visible = false

	fire_cooldown = maxf(0.0, fire_cooldown - player_dt)
	recoil = maxf(0.0, recoil - player_dt * 2.5)
	shake = maxf(0.0, shake - raw_dt * 1.8)
	wall_kick_lock = maxf(0.0, wall_kick_lock - raw_dt)
	gunfu_cooldown = maxf(0.0, gunfu_cooldown - raw_dt)
	# Dynamic windup -> active window ticked in player_dt so animation & hitbox stay 100% locked even in Slow-Mo!
	if melee_windup_timer > 0.0:
		melee_windup_timer = maxf(0.0, melee_windup_timer - player_dt)
		if melee_windup_timer <= 0.0:
			melee_active_timer = melee_active_duration
			blade_tips_valid = false
	var strike_pos: Vector3 = _get_active_melee_limb_pos()
	if melee_active_timer > 0.0:
		melee_active_timer = maxf(0.0, melee_active_timer - player_dt)
		var m_fwd := -global_transform.basis.z
		m_fwd.y = 0.0
		m_fwd = m_fwd.normalized() if m_fwd.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)
		if melee_active_clip.begins_with("sword_") and left_sword_mesh != null and right_sword_mesh != null:
			var r_hilt := right_sword_mesh.to_global(Vector3(0.0, 0.0, -0.05))
			var r_tip := right_sword_mesh.to_global(Vector3(0.0, 0.0, -0.99))
			var l_hilt := left_sword_mesh.to_global(Vector3(0.0, 0.0, -0.05))
			var l_tip := left_sword_mesh.to_global(Vector3(0.0, 0.0, -0.99))
			if not blade_tips_valid:
				prev_right_tip = r_tip
				prev_left_tip = l_tip
				blade_tips_valid = true
			if main_ref != null and main_ref.has_method("melee_blade_sweep"):
				main_ref.melee_blade_sweep(r_hilt, r_tip, prev_right_tip, melee_active_dmg, m_fwd, melee_hit_enemies)
				main_ref.melee_blade_sweep(l_hilt, l_tip, prev_left_tip, melee_active_dmg, m_fwd, melee_hit_enemies)
			sword_trail_points.append([r_hilt, r_tip, 0.16])
			sword_trail_points.append([l_hilt, l_tip, 0.16])
			prev_right_tip = r_tip
			prev_left_tip = l_tip
			strike_pos = r_tip
		else:
			main_ref.melee_damage_dynamic(strike_pos, melee_active_radius, melee_active_dmg, m_fwd, melee_hit_enemies)
		if melee_active_timer <= 0.0:
			melee_active_clip = ""
			blade_tips_valid = false
	# Update glowing cyan sword slash trail ribbon
	if sword_trail_im != null and sword_trail_mesh != null:
		sword_trail_im.clear_surfaces()
		var kept: Array = []
		for tp in sword_trail_points:
			tp[2] = float(tp[2]) - player_dt
			if float(tp[2]) > 0.0:
				kept.append(tp)
		sword_trail_points = kept
		if sword_trail_points.size() >= 2:
			sword_trail_im.surface_begin(Mesh.PRIMITIVE_LINES)
			for tp in sword_trail_points:
				sword_trail_im.surface_add_vertex(tp[0] as Vector3)
				sword_trail_im.surface_add_vertex(tp[1] as Vector3)
			sword_trail_im.surface_end()
			sword_trail_mesh.visible = true
		else:
			sword_trail_mesh.visible = false
	# Live Riot Shield dash impact -> direct limb dismemberment!
	if shield_dash_timer > 0.0:
		var sh_fwd := shield_dash_dir.normalized() if shield_dash_dir.length_squared() > 0.001 else (-global_transform.basis.z)
		main_ref.shield_dash_hit(global_position + sh_fwd * 0.85 + Vector3(0.0, 1.15, 0.0), 0.95, 95.0, sh_fwd, shield_hit_enemies)
	if martial_arts_hitbox_mesh != null:
		var is_swinging: bool = (melee_windup_timer > 0.0 or melee_active_timer > 0.0)
		var show_ma_hb: bool = debug_melee_hitbox and (weapon in ["melee_fists", "dualswords"] or is_swinging)
		martial_arts_hitbox_mesh.visible = show_ma_hb
		if show_ma_hb:
			martial_arts_hitbox_mesh.global_position = strike_pos
			var target_r: float = melee_active_radius if is_swinging else 0.5
			martial_arts_hitbox_mesh.scale = Vector3.ONE * (target_r / 0.5)
			if martial_arts_hitbox_mat != null:
				if melee_active_timer > 0.0:
					# ACTIVE HIT FRAME: bright glowing orange-red!
					martial_arts_hitbox_mat.albedo_color = Color(1.0, 0.22, 0.12, 0.42)
				elif melee_windup_timer > 0.0:
					# WINDUP: yellow warning before hit activates!
					martial_arts_hitbox_mat.albedo_color = Color(1.0, 0.85, 0.15, 0.26)
				else:
					# INACTIVE / IDLE: dim cool blue!
					martial_arts_hitbox_mat.albedo_color = Color(0.15, 0.45, 0.90, 0.08)
	throw_cooldown = maxf(0.0, throw_cooldown - raw_dt)
	if throw_anim_boost_timer > 0.0:
		throw_anim_boost_timer = maxf(0.0, throw_anim_boost_timer - raw_dt)
	if pending_throw_timer > 0.0:
		pending_throw_timer -= raw_dt
		if pending_throw_timer <= 0.0:
			var cb := pending_throw_cb
			pending_throw_cb = Callable()
			if cb.is_valid():
				cb.call()
	if shuriken_burst_left > 0:
		shuriken_burst_timer -= player_dt
		if shuriken_burst_timer <= 0.0:
			shuriken_burst_left -= 1
			shuriken_burst_timer = 0.065
			var b_dir := shuriken_burst_dir.normalized()
			var b_orig := _get_weapon_muzzle_origin(0.45)
			main_ref.play_sfx("claw")
			main_ref.spawn_shuriken(b_orig, b_dir * 52.0 + Vector3(0.0, 0.45, 0.0))

	# Gamepad Right Stick camera look (axis 2 = X, axis 3 = Y)
	var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(rx) > 0.2 or absf(ry) > 0.2:
		var look_spd: float = 2.4 * (float(main_ref.mouse_sensitivity) if main_ref != null else 0.5) * 2.0
		cam_yaw -= rx * look_spd * raw_dt
		cam_pitch = clampf(cam_pitch - ry * look_spd * raw_dt, -0.75, 0.72)
		if cam_pivot != null:
			cam_pivot.rotation.y = cam_yaw
		if spring_arm != null:
			spring_arm.rotation.x = cam_pitch

	# Movement
	var move_dir := _get_move_input_dir()
	var grav_mult: float = main_ref.gravity_scale if main_ref != null else 1.0
	if zip_active:
		var hand_p := global_position + Vector3(0, 1.35, 0)
		var cable_end := zip_hook_pos
		if zip_phase == 1:
			# Phase 1: Hook flies out from hand to target at 46 m/s
			var to_h := zip_target - zip_hook_pos
			var step := 46.0 * player_dt
			if to_h.length() <= step:
				zip_hook_pos = zip_target
				zip_phase = 2
				zip_latch_timer = 0.12 # Crisp latch beat!
				if main_ref != null:
					main_ref.play_sfx("wall_kick")
					main_ref.spawn_shockwave(zip_target, Color(0.28, 0.96, 0.72), 1.4)
			else:
				zip_hook_pos += to_h.normalized() * step
			cable_end = zip_hook_pos
		elif zip_phase == 2:
			# Phase 2: Hook latched in, brief tension beat before pulling
			zip_latch_timer -= player_dt
			cable_end = zip_target
			velocity.x = lerpf(velocity.x, 0.0, minf(1.0, player_dt * 10.0))
			velocity.z = lerpf(velocity.z, 0.0, minf(1.0, player_dt * 10.0))
			if zip_latch_timer <= 0.0:
				zip_phase = 3
		else:
			# Phase 3: Pull player smoothly at 2x walking speed (2 * 6.44 = 12.88 m/s)
			var to_zip := zip_target - hand_p
			var zdist := to_zip.length()
			cable_end = zip_target
			if zdist < 2.6:
				zip_active = false
				zip_phase = 0
				if zip_cable_mesh != null:
					zip_cable_mesh.visible = false
				if zip_hook_mesh != null:
					zip_hook_mesh.visible = false
				velocity.y = maxf(velocity.y, 9.5) # Smooth upward vault onto balconies!
				jumps_left = 1
			else:
				velocity = to_zip.normalized() * 12.88
		if zip_active and zip_cable_mesh != null:
			var c_len := hand_p.distance_to(cable_end)
			if c_len > 0.25:
				zip_cable_mesh.visible = true
				zip_cable_mesh.scale = Vector3(1.0, maxf(0.25, c_len), 1.0)
				zip_cable_mesh.global_position = hand_p.lerp(cable_end, 0.5)
				zip_cable_mesh.look_at(cable_end, Vector3.UP)
				zip_cable_mesh.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		if zip_active and zip_hook_mesh != null:
			zip_hook_mesh.visible = true
			zip_hook_mesh.global_position = cable_end
			var f_dir := (zip_target - hand_p).normalized()
			if f_dir.length_squared() > 0.001:
				var up_ref := Vector3.UP if absf(f_dir.y) < 0.96 else Vector3.RIGHT
				zip_hook_mesh.look_at(cable_end + f_dir, up_ref)
			if zip_phase == 1:
				zip_hook_spin += player_dt * 18.0
				zip_hook_mesh.rotate_object_local(Vector3.FORWARD, zip_hook_spin)
				zip_hook_mesh.scale = Vector3.ONE * 1.45
			elif zip_phase == 2:
				zip_hook_mesh.scale = Vector3.ONE * 1.62 # Brief latch flare!
			else:
				zip_hook_mesh.scale = Vector3.ONE * 1.48
	else:
		if zip_cable_mesh != null and zip_cable_mesh.visible:
			zip_cable_mesh.visible = false
		if zip_hook_mesh != null and zip_hook_mesh.visible:
			zip_hook_mesh.visible = false
		if shootdodge_timer > 0.0:
			shootdodge_timer -= raw_dt
		elif slide_timer > 0.0:
			slide_timer -= raw_dt
			velocity.x = lerpf(velocity.x, 0.0, minf(1.0, player_dt * 2.2))
			velocity.z = lerpf(velocity.z, 0.0, minf(1.0, player_dt * 2.2))
		elif wall_kick_lock <= 0.0:
			# Onion-Layer ("Zwiebel-Prinzip") tempo split:
			# Interior spiral = weighty Duck & Cover (9.2); Exterior facade on spiral = High-Mobility flank (11.4)!
			var on_spiral_ext: bool = (main_ref != null and "current_level" in main_ref and main_ref.current_level == "spiral" and Vector2(global_position.x, global_position.z).length() > 20.6)
			var target_spd := (9.52 if on_spiral_ext else 8.54) if wall_running else (7.98 if on_spiral_ext else 6.44) # 70% speed
			var accel := 54.0 if on_spiral_ext else 46.0
			var friction := 42.0
			var air_control := 15.5 if on_spiral_ext else 12.5
			var target_vel := move_dir * target_spd
			if is_on_floor() or wall_running:
				var rate := accel if move_dir.length_squared() > 0.01 else friction
				velocity.x = move_toward(velocity.x, target_vel.x, rate * player_dt)
				velocity.z = move_toward(velocity.z, target_vel.z, rate * player_dt)
			else:
				velocity.x = move_toward(velocity.x, target_vel.x, air_control * player_dt)
				velocity.z = move_toward(velocity.z, target_vel.z, air_control * player_dt)

		if wall_running:
			velocity.y = maxf(-1.6, velocity.y - 8.0 * grav_mult * player_dt)
		else:
			# Asymmetric Jump Gravity: 1.7x heavier while falling so jumps & dives feel weighty!
			var grav_val := 28.0 if velocity.y > 0.0 else 47.6
			velocity.y -= grav_val * grav_mult * player_dt

	# Update tactical trajectory impact-ring indicator (Throwing Knife + all Bow/Crossbow weapons):
	# Knife: Aim/Bullet-Time only. Bows: while drawing (onclick), Aim, or Bullet-Time!
	if knife_arc_mesh != null and knife_arc_im != null:
		var is_bow_w: bool = weapon in BOW_WEAPONS
		var not_bcam: bool = (main_ref == null or not main_ref.bullet_cam_active)
		var want_arc: bool = not_bcam and (
			(weapon == "knife" and (bt_active or _is_alt_held()))
			or (is_bow_w and (bow_drawing or bt_active or _is_alt_held()))
		)
		knife_arc_alpha = move_toward(knife_arc_alpha, 1.0 if want_arc else 0.0, raw_dt * 8.0) # Crisp 0.125s fade
		knife_arc_im.clear_surfaces()
		if knife_arc_alpha > 0.01:
			var g_scale_arc: float = main_ref.gravity_scale if (main_ref != null and "gravity_scale" in main_ref) else 1.0
			var ko := _get_throw_origin()
			var k_aim := _get_aim_point()
			var kv := Vector3.ZERO
			var kg := 6.75 * g_scale_arc
			var max_arc_len := 12.0
			var max_steps := 32
			if is_bow_w:
				ko = _get_weapon_muzzle_origin(0.58)
				var b_dir := (k_aim - ko).normalized()
				var b_spd := 78.0
				var b_loft := 0.0
				var b_g := 3.84
				if weapon == "crossbow":
					b_spd = 92.0; b_loft = 0.6; b_g = 1.6
				elif weapon == "firecrossbow":
					b_spd = 88.0; b_loft = 0.6; b_g = 2.4
				elif weapon == "balloon_crossbow":
					b_spd = 88.0; b_loft = 0.6; b_g = 2.2
				kv = b_dir * b_spd + Vector3(0.0, b_loft, 0.0)
				kg = b_g * g_scale_arc
				max_arc_len = 110.0
				max_steps = 52
			else:
				var k_dir := (k_aim - ko).normalized()
				var k_right_arc := k_dir.cross(Vector3.UP).normalized()
				if k_right_arc.length_squared() < 0.001:
					k_right_arc = global_transform.basis.x
				kv = k_dir.rotated(k_right_arc, deg_to_rad(4.0)).normalized() * 42.0 + Vector3(0, 0.9, 0)
			var kp := ko
			var sp_ka := get_world_3d().direct_space_state
			var pts: Array[Vector3] = [kp]
			var arc_len := 0.0
			var hit_enemy := false
			var hit_normal := Vector3.UP
			var has_hit := false
			for _si in range(max_steps):
				var next_v := kv + Vector3.DOWN * kg * 0.025
				var next_p := kp + (kv + next_v) * 0.5 * 0.025 # Midpoint integration!
				var seg_len := kp.distance_to(next_p)
				if sp_ka != null:
					var qka := PhysicsRayQueryParameters3D.create(kp, next_p)
					qka.collision_mask = 1 | 4
					qka.exclude = [get_rid()]
					var hit_ka := sp_ka.intersect_ray(qka)
					if not hit_ka.is_empty():
						pts.append(hit_ka["position"] as Vector3)
						hit_normal = (hit_ka["normal"] as Vector3).normalized()
						hit_enemy = (hit_ka["collider"] is Enemy)
						has_hit = true
						break
				pts.append(next_p)
				arc_len += seg_len
				kp = next_p
				kv = next_v
				if arc_len >= max_arc_len:
					break
			var base_col := Color(1.0, 0.24, 0.20) if hit_enemy else Color(0.45, 0.92, 0.80)
			if knife_arc_mat != null:
				knife_arc_mat.set_shader_parameter("tint", Color(base_col.r, base_col.g, base_col.b, 0.28))
				knife_arc_mat.set_shader_parameter("alpha_mult", knife_arc_alpha)
			var anim_phase_k := Time.get_ticks_msec() * 0.008
			var n_pts := pts.size()
			if knife_arc_mesh != null:
				knife_arc_mesh.visible = false # Trajectory ribbon removed — only half-size impact ring!
			if knife_arc_marker != null:
				knife_arc_marker.visible = has_hit
				if has_hit:
					var mpos := pts[n_pts - 1] + hit_normal * 0.02
					var up_ref := Vector3.UP if absf(hit_normal.dot(Vector3.UP)) < 0.92 else Vector3.FORWARD
					var x_ax := hit_normal.cross(up_ref).normalized()
					var z_ax := x_ax.cross(hit_normal).normalized()
					knife_arc_marker.global_transform = Transform3D(Basis(x_ax, hit_normal, z_ax), mpos)
					var draw_tighten := lerpf(1.22, 0.88, clampf(bow_draw_time / 0.35, 0.0, 1.0)) if (is_bow_w and bow_drawing) else 1.0
					var pulse := 1.0 + sin(anim_phase_k * 1.4) * 0.12
					knife_arc_marker.scale = Vector3.ONE * (lerpf(0.6, 1.0, knife_arc_alpha) * pulse * draw_tighten * (1.25 if hit_enemy else 0.9))
					if knife_arc_marker_mat != null:
						knife_arc_marker_mat.albedo_color = Color(base_col.r, base_col.g, base_col.b, (0.72 if hit_enemy else 0.48) * knife_arc_alpha)
		else:
			knife_arc_mesh.visible = false
			if knife_arc_marker != null:
				knife_arc_marker.visible = false

	move_and_slide()
	_update_spiral_unlocks()

	if is_on_floor():
		if not was_on_floor:
			# Heavy landing squash + camera dip!
			squash_y = 0.76
			cam_pivot.position.y = 1.48
		jumps_left = 2
		wall_running = false
	elif is_on_wall() and move_dir.length_squared() > 0.05:
		if not wall_running:
			wall_running = true
			jumps_left = 1
			main_ref.show_banner("3D WALLRUN!", Color(0.95, 0.25, 0.25))
		wall_normal = get_wall_normal()
	else:
		wall_running = false

	# Rotate player & camera rig
	rotation.y = cam_yaw
	cam_pivot.rotation.x = cam_pitch + recoil * 0.032 # Roadmap 3.4: subtle muzzle-climb kick that springs back cleanly!

	# Sniper Scope Zoom (Right Mouse Button while Sniper [7] or Telekinesis Gun is equipped!)
	sniper_scoped = ((weapon == "sniper" or weapon == "telekinesis") and _is_alt_held() and not main_ref.bullet_cam_active)
	if main_ref != null and main_ref.has_method("ensure_cat_for_weapon"):
		main_ref.ensure_cat_for_weapon(weapon == "cat")
		if weapon == "cat" and main_ref.cat_pointer_on:
			var cat_from := _get_weapon_muzzle_origin(0.22)
			var vp_cat := get_viewport().get_visible_rect().size * 0.5
			var c_orig := camera.project_ray_origin(vp_cat) if camera != null else cat_from
			var c_dir := camera.project_ray_normal(vp_cat) if camera != null else (-global_transform.basis.z)
			var cat_aim := c_orig + c_dir * 65.0
			var sp_cat := get_world_3d().direct_space_state
			if sp_cat != null:
				var qc := PhysicsRayQueryParameters3D.create(c_orig, c_orig + c_dir * 95.0)
				qc.collision_mask = 1 | 4 | 8
				qc.exclude = [get_rid()]
				var hc := sp_cat.intersect_ray(qc)
				if not hc.is_empty():
					cat_aim = hc["position"] as Vector3
			main_ref.update_cat_pointer(cat_from, cat_aim)

	# Over-the-Shoulder Camera (+0.75 / -0.75 toggled with [Q], y=1.65, length=3.0 -> zooms to 0.95 / 2.2 in BT!)
	var aim_up := maxf(0.0, cam_pitch)
	var dive_clear := 0.0
	var base_cam_x: float = (0.95 if want_bt else 0.75) * shoulder_side
	var target_cam_x: float = base_cam_x
	var target_cam_y_boost := 0.0
	if roll_timer > 0.0:
		if roll_dir_z < 0.0:
			target_cam_x = 1.28 * shoulder_side
			target_cam_y_boost = 0.24
			dive_clear = 0.50
		elif roll_dir_x > 0.0:
			target_cam_x = 0.92 * shoulder_side
			target_cam_y_boost = 0.28
			dive_clear = 0.45
		else:
			target_cam_x = 0.88 * shoulder_side
			dive_clear = 0.30
	var target_len := 0.25 if sniper_scoped else maxf(1.6, (2.2 if want_bt else 3.0) - aim_up * 0.35 + dive_clear)
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_len, 0.26 if sniper_scoped else 0.18)
	var shoulder_check := target_cam_x
	var sp_cam := get_world_3d().direct_space_state
	if sp_cam != null and absf(target_cam_x) > 0.05:
		var chest_pt := global_position + Vector3(0.0, cam_pivot.position.y, 0.0)
		var side_dir := global_transform.basis.x * signf(target_cam_x)
		var q_side := PhysicsRayQueryParameters3D.create(chest_pt, chest_pt + side_dir * (absf(target_cam_x) + 0.34))
		q_side.collision_mask = 1
		q_side.exclude = [get_rid()]
		var side_hit := sp_cam.intersect_ray(q_side)
		if not side_hit.is_empty():
			var safe_x := maxf(0.0, chest_pt.distance_to(side_hit["position"] as Vector3) - 0.34)
			shoulder_check = safe_x * signf(target_cam_x)
	cam_pivot.position.x = lerpf(cam_pivot.position.x, shoulder_check, minf(1.0, raw_dt * 18.0))
	var dive_fov_kick := 8.0 if (shootdodge_timer > 0.0 or roll_timer > 0.0) else 0.0
	var alt_zoom: bool = _is_alt_held() and weapon != "sniper" and weapon != "riot_shield"
	var target_fov: float = 16.0 if sniper_scoped else (76.0 if zip_active else (44.0 if weapon == "sniper" else ((42.0 if alt_zoom else (56.0 if want_bt else 68.0)) + dive_fov_kick)))
	camera.fov = lerpf(camera.fov, target_fov, 0.26 if sniper_scoped else 0.18)

	# Realistic head-bob + braking/recoil squash & stretch (volume-preserving weight!)
	var move_spd := Vector2(velocity.x, velocity.z).length()
	if was_on_floor and not is_on_floor() and velocity.y > 4.0:
		squash_y = 1.18 # Launch stretch!
	was_on_floor = is_on_floor()
	prev_move_spd = move_spd
	squash_y = lerpf(squash_y, 1.0, minf(1.0, raw_dt * 11.0))
	var sq_xz := 1.0 / sqrt(maxf(0.5, squash_y))
	rig_root.scale = Vector3(sq_xz, squash_y, sq_xz)
	if slide_timer > 0.0:
		cam_pivot.position.y = lerpf(cam_pivot.position.y, 0.92, minf(1.0, raw_dt * 14.0))
	elif is_on_floor() and move_spd > 1.8:
		cam_pivot.position.y = lerpf(cam_pivot.position.y, 1.65 + target_cam_y_boost, minf(1.0, raw_dt * 12.0))
		footstep_timer -= player_dt
		if footstep_timer <= 0.0:
			footstep_timer = 0.34 if move_spd > 7.5 else 0.46
			var step_sfx := "footstep_grass" if (main_ref != null and "current_level" in main_ref and main_ref.current_level == "alpine") else "footstep"
			main_ref.play_sfx(step_sfx)
	else:
		cam_pivot.position.y = lerpf(cam_pivot.position.y, 1.65 + target_cam_y_boost, minf(1.0, raw_dt * 12.0))

	if wall_running:
		wall_dust_timer -= player_dt
		if wall_dust_timer <= 0.0:
			wall_dust_timer = 0.07
			main_ref.spawn_smoke_puff(global_position + Vector3(0, 0.25, 0), 0.45, Color(0.88, 0.9, 0.88, 0.42))

	var target_roll := (wall_normal.dot(Vector3(cos(cam_yaw), 0, -sin(cam_yaw))) * 0.16) if wall_running else 0.0
	cam_roll = lerpf(cam_roll, target_roll, 0.14)
	if shake > 0.0:
		# Smooth FastNoiseLite camera shake with quadratic trauma decay (from godotengine/tps-demo)
		shake_time += raw_dt * 1200.0
		var sq := shake * shake
		shake_noise.seed = 101
		var s_yaw := 0.045 * sq * shake_noise.get_noise_1d(shake_time)
		shake_noise.seed = 202
		var s_pitch := 0.045 * sq * shake_noise.get_noise_1d(shake_time)
		shake_noise.seed = 303
		var s_roll := 0.085 * sq * shake_noise.get_noise_1d(shake_time)
		camera.rotation.x = s_pitch
		camera.rotation.y = s_yaw
		camera.rotation.z = cam_roll + s_roll
		camera.h_offset = s_yaw * 2.2
		camera.v_offset = s_pitch * 2.2
	else:
		camera.rotation.x = 0.0
		camera.rotation.y = 0.0
		camera.rotation.z = cam_roll
		camera.h_offset = 0.0
		camera.v_offset = 0.0

	# TPS-Demo airborne hysteresis & landing feedback (camera trauma + squash)
	airborne_time += player_dt
	if is_on_floor():
		if airborne_time > 0.72:
			shake = minf(MAX_TRAUMA, shake + 0.18)
			squash_y = minf(squash_y, 0.80)
			play_action_anim("ninja_land")
		elif airborne_time > 0.28:
			if airborne_time > 0.5:
				shake = minf(MAX_TRAUMA, shake + 0.16)
				squash_y = minf(squash_y, 0.84)
			play_action_anim("jump_land")
		used_ninja_jump = false
		airborne_time = 0.0
	var is_airborne := airborne_time > MIN_AIRBORNE_TIME

	# Void fall-out safety respawn (from godotengine/tps-demo player.gd)
	if global_position.y < -40.0:
		global_position = Vector3(0.0, 0.4, 42.0 if (main_ref != null and main_ref.current_level == "warehouse") else 44.0)
		velocity = Vector3.ZERO

	# Smooth direct Idle / Walk / Run speed mapping (no sideways Mixamo Hips twist during blend!)
	var mspd := Vector2(velocity.x, velocity.z).length()
	if anim_tree != null and anim_tree.active:
		var crouch_btn: int = int(joy_bindings.get("crouch", -1))
		var crouch_key: Key = int(key_bindings.get("crouch", KEY_CTRL)) as Key
		var is_crouching := Input.is_key_pressed(crouch_key) or (crouch_btn >= 0 and Input.is_joy_button_pressed(0, crouch_btn as JoyButton))
		var target_state := "walk"
		if roll_timer > 0.0 and roll_dir_x < -0.5:
			target_state = "roll" # Only play forward front-flip roll when actually jumping forward!
		elif is_airborne:
			target_state = "ninja_air" if used_ninja_jump else ("jump_up" if velocity.y > 0.0 else "jump_down")
		elif is_crouching:
			target_state = "slide" if mspd > 5.0 else "crouch"
		elif bt_active or sniper_scoped:
			target_state = "strafe"
		if target_state != current_anim_state:
			var prev_state := current_anim_state
			current_anim_state = target_state
			anim_tree.set("parameters/state/transition_request", target_state)
			# Play crisp crouch_enter / crouch_exit transitions when entering or leaving crouch on the ground
			if not is_airborne and melee_active_timer <= 0.0 and melee_windup_timer <= 0.0:
				if target_state == "crouch" and prev_state in ["walk", "strafe"]:
					play_action_anim("crouch_enter")
				elif prev_state == "crouch" and target_state in ["walk", "strafe"]:
					play_action_anim("crouch_exit")

		# Ground the visual rig cleanly during slide/crouch (applied below after roll_timer check!)
		if roll_timer <= 0.0 and target_state == "slide":
			cam_pivot.position.y = lerpf(cam_pivot.position.y, 0.96, minf(1.0, raw_dt * 12.0))

		# Live 8-way UAL1 Pro BlendSpace2D locomotion (continuous speed scaling, zero stepping!)
		var move_blend_mag: float = clampf(mspd / 6.4, 0.0, 1.0)
		var loc_pv: Vector3 = global_transform.basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
		var loc_2d := Vector2(loc_pv.x, -loc_pv.z) # +Y = forward (-Z), +X = right, -X = left
		var blend_vec: Vector2 = Vector2.ZERO if loc_2d.length() < 0.25 else (loc_2d.normalized() * move_blend_mag)
		current_blend_pos = current_blend_pos.lerp(blend_vec, minf(1.0, raw_dt * 9.5))
		anim_tree.set("parameters/movement_blend/blend_position", current_blend_pos)
		anim_tree.set("parameters/strafe_blend/blend_position", current_blend_pos)
		anim_tree.set("parameters/crouch_blend/blend_position", current_blend_pos)
		# Grounding is now baked directly into schwarz_anim_lib.tres Hips POSITION_3D tracks (zero double-offset!)
		if rig_root != null:
			rig_root.position.y = lerpf(rig_root.position.y, 0.0, minf(1.0, raw_dt * 14.0))
		# Smooth Bullet-Time TimeScale compensation (keeps player snappy in slow-mo without double-slowing!)
		var cur_ets: float = maxf(Engine.time_scale, 0.22)
		var ts_comp: float = clampf((1.0 / cur_ets) * 0.85, 0.85, 2.8)
		var speed_factor: float = lerpf(1.0, clampf(mspd / 6.2, 0.78, 1.65), clampf(mspd / 2.5, 0.0, 1.0))
		var boost_t: float = 1.6 if throw_anim_boost_timer > 0.0 else 1.0
		current_anim_ts = lerpf(current_anim_ts, ts_comp * speed_factor * boost_t, minf(1.0, raw_dt * 12.0))
		anim_tree.set("parameters/TimeScale/scale", current_anim_ts)
	elif anim_player != null:
		var run_name := "Run" if anim_player.has_animation("Run") else "run"
		var idle_name := "Idle" if anim_player.has_animation("Idle") else "idle"
		var target_anim := run_name if mspd > 0.85 else idle_name
		if target_anim != current_anim and anim_player.has_animation(target_anim):
			anim_player.play(target_anim, 0.15)
			current_anim = target_anim
	if roll_timer > 0.0:
		roll_timer = maxf(0.0, roll_timer - player_dt)
		# Overhauled smooth 8-direction Max Payne dive around hip center-of-mass (zero floor clipping, zero gimbal twist!)
		var u := clampf(1.0 - (roll_timer / maxf(0.01, roll_duration)), 0.0, 1.0)
		var env := pow(sin(u * PI), 0.72) # Crisp launch, smooth hang, graceful recovery
		var dive_len := Vector2(roll_dir_x, roll_dir_z).length()
		var nx := (roll_dir_x / dive_len) if dive_len > 0.01 else 0.0
		var nz := (roll_dir_z / dive_len) if dive_len > 0.01 else 0.0
		var pitch_deg := (-52.0 if nx < 0.0 else 48.0) * absf(nx)
		var roll_deg := 48.0 * nz
		var target_q := Quaternion.from_euler(Vector3(deg_to_rad(pitch_deg) * env, 0.0, deg_to_rad(roll_deg) * env))
		# Use quaternion directly so rig_root.scale (squash & stretch) is NEVER wiped or snapped!
		rig_root.quaternion = rig_root.quaternion.slerp(target_q, minf(1.0, raw_dt * 12.0))
		# Keep center of mass lifted during horizontal tilt so legs/head never clip the floor
		rig_root.position.y = lerpf(rig_root.position.y, 0.62 * env, minf(1.0, raw_dt * 12.0))
		if roll_timer <= 0.0 and is_on_floor():
			squash_y = minf(squash_y, 0.86)
	else:
		# Momentum-driven lean/tilt into turns & strafes (uses quaternion so scale stays intact!)
		var lvel := global_transform.basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
		var lean_z := clampf(-lvel.x * 0.015, -0.14, 0.14)
		var lean_x := 0.0 # Keep head level during upright fwd/bwd locomotion
		var base_rx := deg_to_rad(-52.0) if shootdodge_timer > 0.0 else (deg_to_rad(-36.0) if slide_timer > 0.0 else (deg_to_rad(-12.0) if wall_running else lean_x))
		var target_q := Quaternion.from_euler(Vector3(base_rx, 0.0, lean_z))
		rig_root.quaternion = rig_root.quaternion.slerp(target_q, minf(1.0, raw_dt * 11.0))
		var rest_y: float = -0.68 if current_anim_state == "slide" else 0.0
		rig_root.position.y = lerpf(rig_root.position.y, rest_y, minf(1.0, raw_dt * 14.0))
		# Runtime anti-clip floor clamp during standing & crouch BlendSpace2D transitions
		if is_on_floor() and player_skel != null and current_anim_state not in ["slide", "roll"] and shootdodge_timer <= 0.0:
			var min_fy: float = 999.0
			for fbn in ["mixamorig_LeftFoot", "mixamorig_RightFoot", "mixamorig_LeftToeBase", "mixamorig_RightToeBase", "mixamorig_LeftToe_End", "mixamorig_RightToe_End"]:
				var fbi: int = player_skel.find_bone(fbn)
				if fbi >= 0:
					var fwy: float = (player_skel.global_transform * player_skel.get_bone_global_pose(fbi).origin).y
					if fwy < min_fy:
						min_fy = fwy
			if min_fy < global_position.y + 0.045:
				rig_root.position.y += (global_position.y + 0.045 - min_fy)
	# Riot Shield is always raised/blocking by default whenever equipped (unless currently thrown!)
	shield_raised = (weapon == "riot_shield" and not shield_throw_active)
	# Snap active world-scale weapons directly into the animated hand bones (position + full hand rotation, true 1.0m scale!)
	if right_hand_attach != null and is_instance_valid(right_hand_attach):
		var rh_pos := right_hand_attach.global_position
		var rh_basis := right_hand_attach.global_transform.basis.orthonormalized()
		if fc_weapon_models.has(weapon):
			var wnode: Node3D = fc_weapon_models[weapon]
			if is_instance_valid(wnode):
				var w_sc: float = float(fc_weapon_scales.get(weapon, 0.60))
				# Snap directly to animated right hand bone with constant scale (zero Basis.scaled drift!)
				var w_yaw := PI if weapon == "rocket" else 0.0
				var aim_basis := (global_transform.basis.orthonormalized() * Basis(Vector3.UP, w_yaw) * Basis(Vector3.RIGHT, clampf(cam_pitch, -0.8, 0.8))).orthonormalized()
				var fwd_off := Vector3(0.0, 0.0, -0.22) if weapon == "heavy_mg" else Vector3.ZERO
				wnode.global_transform = Transform3D(aim_basis * Basis.from_scale(Vector3.ONE * w_sc), rh_pos + aim_basis * fwd_off)
				if weapon == "sniper" or weapon == "telekinesis":
					wnode.visible = not sniper_scoped
		if sticky_mesh != null:
			sticky_mesh.visible = (weapon == "sticky")
			if sticky_mesh.visible:
				var st_basis := (global_transform.basis.orthonormalized() * Basis(Vector3.RIGHT, deg_to_rad(20.0))).orthonormalized()
				sticky_mesh.global_transform = Transform3D(st_basis, rh_pos - global_transform.basis.z * 0.06 + global_transform.basis.y * 0.02)
	if left_hand_attach != null and is_instance_valid(left_hand_attach):
		if bow_mesh != null:
			bow_mesh.visible = (weapon == "bow")
			if bow_mesh.visible:
				var bw_basis := (global_transform.basis.orthonormalized() * Basis(Vector3.RIGHT, clampf(cam_pitch, -0.8, 0.8)) * Basis(Vector3.FORWARD, deg_to_rad(12.0))).orthonormalized()
				bow_mesh.global_transform = Transform3D(bw_basis, left_hand_attach.global_position - global_transform.basis.z * 0.14)

	if riot_shield_mesh != null:
		riot_shield_mesh.visible = (weapon == "riot_shield" or shield_throw_active)
		if shield_throw_active:
			shield_throw_t += raw_dt / maxf(0.1, shield_throw_duration)
			var u := clampf(shield_throw_t, 0.0, 1.0)
			# Smooth boomerang ellipse: reaches 4.5m straight out at u=0.5, curves right back to player hand at u=1.0!
			var forward_dist: float = sin(u * PI) * 4.5
			var curve_side: float = sin(u * TAU) * 0.75
			var home := global_position + Vector3(0.0, 1.22, 0.0)
			var base_p := shield_throw_start.lerp(home, u)
			var fly_pos := base_p + shield_throw_dir * forward_dist + shield_throw_right * curve_side
			riot_shield_mesh.global_position = fly_pos
			var u_spin: float = clampf(u / 0.95, 0.0, 1.0)
			shield_throw_spin = u_spin * TAU * 2.0 # Exact 2.000 full rotations from launch to catch!
			# Flat spinning discus pose like Captain America's shield!
			riot_shield_mesh.global_basis = Basis(Vector3.UP, shield_throw_spin) * Basis(Vector3.RIGHT, deg_to_rad(90.0))
			# Live hit detection: once outbound (u <= 0.5), once returning (u > 0.5)
			if main_ref != null and "enemies" in main_ref:
				var hit_list: Array = shield_throw_hit_out if u <= 0.5 else shield_throw_hit_back
				for e in main_ref.enemies:
					if not is_instance_valid(e) or e.dying or (e in hit_list):
						continue
					var ep: Vector3 = e.global_position
					var closest := Vector3(ep.x, clampf(fly_pos.y, ep.y + 0.15, ep.y + 1.75), ep.z)
					if fly_pos.distance_to(closest) <= 1.05:
						hit_list.append(e)
						e.stun_timer = maxf(e.stun_timer, 0.7)
						var push_d := shield_throw_dir if u <= 0.5 else -shield_throw_dir
						e.velocity += push_d * 7.5 + Vector3(0.0, 1.2, 0.0)
						if "stumble_timer" in e:
							e.stumble_timer = maxf(e.stumble_timer, 0.5)
						main_ref.spawn_shockwave(fly_pos, Color(0.28, 0.82, 1.0), 1.8)
						main_ref.play_sfx("claw")
						shake = maxf(shake, 0.14)
						e.take_damage(75.0, false, Vector3(fly_pos.x, ep.y + 1.25, fly_pos.z), push_d)
			if u >= 0.95:
				shield_throw_active = false
				shield_throw_t = 0.0
				shield_raised = (weapon == "riot_shield")
				var snap_basis := global_transform.basis.orthonormalized()
				riot_shield_mesh.global_position = global_position + snap_basis * Vector3(0.0, 1.18, -0.72)
				riot_shield_mesh.global_basis = snap_basis
		elif riot_shield_mesh.visible:
			var sh_basis := global_transform.basis.orthonormalized()
			if shield_raised:
				var raised_pos := global_position + sh_basis * Vector3(0.0, 1.18, -0.72)
				riot_shield_mesh.global_position = riot_shield_mesh.global_position.lerp(raised_pos, minf(1.0, raw_dt * 16.0))
				riot_shield_mesh.global_basis = sh_basis
			elif left_hand_attach != null and is_instance_valid(left_hand_attach):
				# Grip the rear handle cleanly with the player's animated left hand!
				var grip_pos := left_hand_attach.global_position + sh_basis * Vector3(-0.08, -0.02, -0.20)
				riot_shield_mesh.global_position = grip_pos
				riot_shield_mesh.global_basis = sh_basis
			else:
				riot_shield_mesh.position = riot_shield_mesh.position.lerp(Vector3(-0.34, 1.10, -0.48), minf(1.0, raw_dt * 16.0))
				riot_shield_mesh.basis = Basis.IDENTITY
	_tick_mjolnir_orb(raw_dt)
	if mjolnir_mesh != null:
		mjolnir_mesh.visible = (weapon == "mjolnir" or mjolnir_state != 0)
		# Return trajectory & flight locked cleanly to the player's right hand!
		var m_home: Vector3 = right_hand_attach.global_position if (right_hand_attach != null and is_instance_valid(right_hand_attach)) else (global_position + Vector3(0.35, 1.32, 0.0))
		# Release LMB (or switch weapon) -> immediately recall Mjolnir!
		if (mjolnir_state == 1 or mjolnir_state == 2) and (not _is_fire_held() or weapon != "mjolnir"):
			mjolnir_state = 3
			mjolnir_hit_back.clear()
			mjolnir_recall_total_dist = maxf(0.5, mjolnir_pos.distance_to(m_home))
			_trigger_mjolnir_blast(mjolnir_pos)
		if mjolnir_state == 1:
			# FLYING_OUT: unlimited range at 26 m/s; smashes straight through destructible pillars, props & lights!
			var prev_p := mjolnir_pos
			var next_p := prev_p + mjolnir_throw_dir * (26.0 * raw_dt)
			mjolnir_throw_spin += raw_dt * 36.0
			var hit_wall := false
			var space := get_world_3d().direct_space_state
			if space != null:
				var excludes: Array = [get_rid()]
				for _step in range(4):
					var q := PhysicsRayQueryParameters3D.create(prev_p, next_p, 1, excludes)
					var res := space.intersect_ray(q)
					if res.is_empty():
						break
					var col: Object = res["collider"]
					var hpos_w: Vector3 = res["position"]
					var hnorm_w: Vector3 = res["normal"]
					if col != null and col.has_method("shatter_complete"):
						col.shatter_complete(hpos_w, mjolnir_throw_dir)
						if col is CollisionObject3D:
							excludes.append((col as CollisionObject3D).get_rid())
						continue
					if col != null and col.has_method("take_wall_damage"):
						col.take_wall_damage(9999.0, hpos_w, hnorm_w)
						if col is DestructibleLight and col is CollisionObject3D:
							excludes.append((col as CollisionObject3D).get_rid())
							continue
					next_p = hpos_w
					hit_wall = true
					break
			mjolnir_pos = next_p
			mjolnir_mesh.global_position = mjolnir_pos
			# Head-first straight flight (zero spin): heavy steel hammer head (+Y) points forward (-Z)!
			mjolnir_mesh.global_basis = (Basis(Vector3.UP, atan2(-mjolnir_throw_dir.x, -mjolnir_throw_dir.z)) * Basis(Vector3.RIGHT, deg_to_rad(-90.0))).scaled(Vector3.ONE * 0.70)
			# Hit enemies along outbound flight path
			if main_ref != null and "enemies" in main_ref:
				for e in main_ref.enemies:
					if not is_instance_valid(e) or e.dying or (e in mjolnir_hit_out):
						continue
					var ep: Vector3 = e.global_position
					var closest := Vector3(ep.x, clampf(mjolnir_pos.y, ep.y + 0.15, ep.y + 1.75), ep.z)
					if mjolnir_pos.distance_to(closest) <= 0.55:
						mjolnir_hit_out.append(e)
						e.stun_timer = maxf(e.stun_timer, 0.8)
						e.velocity += mjolnir_throw_dir * 9.0 + Vector3(0.0, 1.4, 0.0)
						main_ref.spawn_shockwave(mjolnir_pos, Color(0.32, 0.90, 1.0), 1.5)
						main_ref.play_sfx("mjolnir_hit")
						var head_pt_out: Vector3 = e.head_node.global_position + Vector3(0.0, 0.08, 0.0) if ("head_node" in e and e.head_node != null) else (ep + Vector3(0.0, 1.58, 0.0))
						var seg_out := next_p - prev_p
						var seg_len_sq := maxf(0.0001, seg_out.length_squared())
						var proj_out := clampf((head_pt_out - prev_p).dot(seg_out) / seg_len_sq, 0.0, 1.0)
						var near_head_out := prev_p + seg_out * proj_out
						var is_hs_out: bool = (near_head_out.distance_to(head_pt_out) <= 0.42) or (e.has_method("is_headshot_pos") and e.is_headshot_pos(mjolnir_pos))
						e.last_hit_kind = "mjolnir"
						if is_hs_out:
							var hpos: Vector3 = head_pt_out
							main_ref.kill_cam_timer = maxf(main_ref.kill_cam_timer, 1.05) # Slow-mo from player's own perspective (hammer keeps flying straight through!)
							_trigger_mjolnir_blast(hpos, 0.50, 7.00, 195.0, 45.0, 0.65, "MJÖLNIR HEADSHOT!")
							e.take_damage(170.0, true, hpos, mjolnir_throw_dir)
						else:
							e.take_damage(85.0, false, Vector3(mjolnir_pos.x, ep.y + 1.25, mjolnir_pos.z), mjolnir_throw_dir)
			if hit_wall:
				mjolnir_state = 2 # STUCK in wall/floor until player releases LMB to trigger recall blast!
				if main_ref != null:
					main_ref.play_sfx("mjolnir_hit")
		elif mjolnir_state == 2:
			# STUCK in wall/floor until player clicks again to recall!
			mjolnir_mesh.global_position = mjolnir_pos
		elif mjolnir_state == 3:
			# RETURNING straight back to player's right hand at 32 m/s!
			var to_hand := m_home - mjolnir_pos
			var rem := to_hand.length()
			if rem <= 1.15:
				mjolnir_state = 0
				mjolnir_throw_active = false
				mjolnir_mesh.global_position = m_home
			else:
				var rdir := to_hand / rem
				var prev_r := mjolnir_pos
				var next_r := mjolnir_pos + rdir * minf(rem, 32.0 * raw_dt)
				var space_r := get_world_3d().direct_space_state
				if space_r != null:
					var excludes_r: Array = [get_rid()]
					for _step_r in range(4):
						var qr := PhysicsRayQueryParameters3D.create(prev_r, next_r, 1, excludes_r)
						var res_r := space_r.intersect_ray(qr)
						if res_r.is_empty():
							break
						var col_r: Object = res_r["collider"]
						var hpos_r: Vector3 = res_r["position"]
						if col_r != null and col_r.has_method("shatter_complete"):
							col_r.shatter_complete(hpos_r, rdir)
							if col_r is CollisionObject3D:
								excludes_r.append((col_r as CollisionObject3D).get_rid())
							continue
						if col_r != null and col_r is DestructibleLight:
							col_r.take_wall_damage(9999.0, hpos_r, res_r["normal"])
							if col_r is CollisionObject3D:
								excludes_r.append((col_r as CollisionObject3D).get_rid())
							continue
						break
				mjolnir_pos = next_r
				var ru: float = clampf(1.0 - (mjolnir_pos.distance_to(m_home) / maxf(0.5, mjolnir_recall_total_dist)), 0.0, 1.0)
				mjolnir_throw_spin = ru * TAU * 2.0 # Exact 2 full rotations on return!
				mjolnir_mesh.global_position = mjolnir_pos
				mjolnir_mesh.global_basis = (Basis(Vector3.UP, atan2(-rdir.x, -rdir.z)) * Basis(Vector3.RIGHT, mjolnir_throw_spin)).scaled(Vector3.ONE * 0.70)
				if main_ref != null and "enemies" in main_ref:
					for e in main_ref.enemies:
						if not is_instance_valid(e) or e.dying or (e in mjolnir_hit_back):
							continue
						var ep: Vector3 = e.global_position
						var closest := Vector3(ep.x, clampf(mjolnir_pos.y, ep.y + 0.15, ep.y + 1.75), ep.z)
						if mjolnir_pos.distance_to(closest) <= 0.55:
							mjolnir_hit_back.append(e)
							e.stun_timer = maxf(e.stun_timer, 0.8)
							e.velocity += rdir * 9.0 + Vector3(0.0, 1.4, 0.0)
							main_ref.spawn_shockwave(mjolnir_pos, Color(0.32, 0.90, 1.0), 1.5)
							main_ref.play_sfx("mjolnir_hit")
							var head_pt_b: Vector3 = e.head_node.global_position + Vector3(0.0, 0.08, 0.0) if ("head_node" in e and e.head_node != null) else (ep + Vector3(0.0, 1.58, 0.0))
							var is_hs_back: bool = (mjolnir_pos.distance_to(head_pt_b) <= 0.45) or (e.has_method("is_headshot_pos") and e.is_headshot_pos(mjolnir_pos))
							e.last_hit_kind = "mjolnir"
							if is_hs_back:
								var hpos_b: Vector3 = head_pt_b
								main_ref.kill_cam_timer = maxf(main_ref.kill_cam_timer, 1.05) # Slow-mo from player's own perspective (hammer keeps flying straight through!)
								_trigger_mjolnir_blast(hpos_b, 0.50, 7.00, 195.0, 45.0, 0.65, "MJÖLNIR HEADSHOT!")
								e.take_damage(170.0, true, hpos_b, rdir)
							else:
								e.take_damage(85.0, false, Vector3(mjolnir_pos.x, ep.y + 1.25, mjolnir_pos.z), rdir)
		elif mjolnir_mesh.visible and right_hand_attach != null and is_instance_valid(right_hand_attach):
			var rh_b := right_hand_attach.global_transform.basis.orthonormalized()
			var held_b := (rh_b * Basis(Vector3.RIGHT, deg_to_rad(90.0))).scaled(Vector3.ONE * 0.70)
			mjolnir_mesh.global_basis = held_b
			mjolnir_mesh.global_position = m_home - held_b.y.normalized() * 0.11
	_tick_left_mjolnir(raw_dt)
	if shield_dash_timer > 0.0:
		# Stop on first enemy hit; severed parts / lethal force blast shrapnel forward into other enemies!
		var hit_enemy_dash := false
		if main_ref != null and "enemies" in main_ref:
			for e in main_ref.enemies:
				if is_instance_valid(e) and not e.dying:
					var to_e: Vector3 = e.global_position - global_position
					var h_dist := Vector2(to_e.x, to_e.z).length()
					if h_dist < 1.35 and absf(to_e.y) < 1.8:
						var h_dir := Vector3(to_e.x, 0.0, to_e.z).normalized() if h_dist > 0.01 else shield_dash_dir
						if h_dir.dot(shield_dash_dir) > 0.25:
							e.velocity += shield_dash_dir * 14.0
							e.stun_timer = maxf(e.stun_timer, 0.65)
							hit_enemy_dash = true
							break
		if hit_enemy_dash:
			# Ensure shield_dash_hit runs on impact before clearing timer
			var sh_fwd_i := shield_dash_dir.normalized() if shield_dash_dir.length_squared() > 0.001 else (-global_transform.basis.z)
			if main_ref != null:
				main_ref.shield_dash_hit(global_position + sh_fwd_i * 0.85 + Vector3(0.0, 1.15, 0.0), 0.95, 95.0, sh_fwd_i, shield_hit_enemies)
			shield_dash_timer = 0.0
			velocity.x = 0.0
			velocity.z = 0.0
			shake = maxf(shake, 0.16)
		else:
			shield_dash_timer = maxf(0.0, shield_dash_timer - player_dt)
			velocity.x = shield_dash_dir.x * 16.7
			velocity.z = shield_dash_dir.z * 16.7

	# Swords remain rigidly locked to their animated hand sockets so 100% of swing motion comes from the clip!
	if sword_deflect_timer > 0.0:
		sword_deflect_timer = maxf(0.0, sword_deflect_timer - raw_dt)
		var su := clampf(1.0 - (sword_deflect_timer / 0.24), 0.0, 1.0)
		var s_arc := sin(su * PI)
		var swing_dir := sword_deflect_side
		var slash_pos := Vector3(swing_dir * 0.28 * s_arc, 0.16 * s_arc, -0.22 * s_arc)
		var slash_rot := Vector3(deg_to_rad(-65.0) * s_arc, deg_to_rad(swing_dir * 52.0) * s_arc, deg_to_rad(swing_dir * 85.0) * s_arc)
		if swing_dir > 0.0:
			right_weapon.position = weapon_base_offset + slash_pos
			right_weapon.rotation = slash_rot
			left_weapon.position = weapon_base_offset
			left_weapon.rotation = left_weapon.rotation.lerp(Vector3.ZERO, minf(1.0, raw_dt * 18.0))
		else:
			left_weapon.position = weapon_base_offset + slash_pos
			left_weapon.rotation = slash_rot
			right_weapon.position = weapon_base_offset
			right_weapon.rotation = right_weapon.rotation.lerp(Vector3.ZERO, minf(1.0, raw_dt * 18.0))
	elif left_hand_attach != null and right_hand_attach != null:
		left_weapon.position = weapon_base_offset + Vector3(0.0, recoil * 0.04, 0.0)
		right_weapon.position = weapon_base_offset + Vector3(0.0, recoil * 0.04, 0.0)
		left_weapon.rotation = left_weapon.rotation.lerp(Vector3.ZERO, minf(1.0, raw_dt * 18.0))
		right_weapon.rotation = right_weapon.rotation.lerp(Vector3.ZERO, minf(1.0, raw_dt * 18.0))
	else:
		left_weapon.position.y = 1.08 + sin(anim_time * 4.0) * 0.02 + recoil * 0.08
		right_weapon.position.y = 1.08 + sin(anim_time * 4.0) * 0.02 + recoil * 0.08

	# Half-Life 2 Gravity Gun: Hold RMB to pull & levitate debris/ragdolls/shells (<150kg, 15m range, 2.8m hold!)
	if gravity_grab_cooldown > 0.0:
		gravity_grab_cooldown = maxf(0.0, gravity_grab_cooldown - raw_dt)
	gravity_claw_kick = maxf(0.0, gravity_claw_kick - raw_dt * 4.5)
	var grav_holding := (gravity_held_body != null and is_instance_valid(gravity_held_body))
	var grav_can_grab := false
	if weapon == "gravity" and gravity_grab_cooldown <= 0.0 and _is_alt_held():
		var g_orig := global_position + Vector3(0, 1.48, 0)
		var g_dir := (_get_aim_point() - g_orig).normalized()
		if not grav_holding:
			var best_rb: RigidBody3D = null
			# 1. Exact center raycast (10m grab distance, max_grab_mass = 50kg)
			var gq := PhysicsRayQueryParameters3D.create(g_orig, g_orig + g_dir * 10.0)
			gq.exclude = [get_rid()]
			var ghit := get_world_3d().direct_space_state.intersect_ray(gq)
			if not ghit.is_empty() and ghit["collider"] is RigidBody3D:
				var crb := ghit["collider"] as RigidBody3D
				if crb.mass <= 50.0:
					best_rb = crb
			# 2. Fallback cone scan on ragdolls / debris / casings within 10m
			if best_rb == null:
				var best_d := 10.0
				for arr in [main_ref.ragdolls, main_ref.rigid_debris, main_ref.shell_casings]:
					for cand in arr:
						if is_instance_valid(cand) and cand.mass <= 50.0:
							var cd: float = cand.global_position.distance_to(g_orig)
							if cd < best_d:
								var to_c: Vector3 = (cand.global_position - g_orig).normalized()
								if to_c.dot(g_dir) > 0.68:
									best_d = cd
									best_rb = cand
			if best_rb != null:
				gravity_held_body = best_rb
				gravity_held_body.freeze = false
				gravity_held_body.sleeping = false
				gravity_held_body.gravity_scale = 0.0
				grav_holding = true
				main_ref.play_sfx("consume")
		if gravity_held_body != null and is_instance_valid(gravity_held_body):
			var hold_pt := g_orig + g_dir * 2.8 # 2.8m spring hold in front of claws!
			var pull := hold_pt - gravity_held_body.global_position
			# Auto-drop if stuck behind a wall or pulled too far away (> 4.5m)
			if pull.length() > 4.5:
				gravity_held_body.gravity_scale = 1.0
				gravity_held_body = null
				grav_holding = false
			else:
				gravity_held_body.linear_velocity = (pull * 18.0).limit_length(32.0)
				gravity_held_body.angular_velocity *= 0.85
	elif gravity_held_body != null:
		if is_instance_valid(gravity_held_body):
			gravity_held_body.gravity_scale = 1.0
		gravity_held_body = null
		grav_holding = false
	# Animate Gravity Gun 3 metal claws + glowing orange core OmniLight3D + HL2 energy arc beam!
	if grav_holding and gravity_held_body != null and is_instance_valid(gravity_held_body):
		if gravity_beam_mesh == null:
			var bcol := Color(1.0, 0.55, 0.1) # HL2-Orange
			gravity_beam_im = ImmediateMesh.new()
			gravity_beam_mesh = MeshInstance3D.new()
			gravity_beam_mesh.mesh = gravity_beam_im
			gravity_beam_mesh.top_level = true
			gravity_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gravity_beam_mat = StandardMaterial3D.new()
			gravity_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			gravity_beam_mat.albedo_color = bcol
			gravity_beam_mat.emission_enabled = true
			gravity_beam_mat.emission = bcol
			gravity_beam_mat.emission_energy_multiplier = 4.0
			gravity_beam_mesh.material_override = gravity_beam_mat
			add_child(gravity_beam_mesh)
			gravity_grab_light = OmniLight3D.new()
			gravity_grab_light.light_color = bcol
			gravity_grab_light.light_energy = 2.5
			gravity_grab_light.omni_range = 4.0
			gravity_grab_light.top_level = true
			gravity_grab_light.visible = false
			add_child(gravity_grab_light)
		var b_from: Vector3 = gravity_gun_rig.global_position if (gravity_gun_rig != null and gravity_gun_rig.visible) else (global_position + Vector3(0.3, 1.4, 0.0))
		var b_to: Vector3 = gravity_held_body.global_position
		var b_segs := 12
		var bt_ms: float = Time.get_ticks_msec() * 0.015
		gravity_beam_im.clear_surfaces()
		gravity_beam_im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, gravity_beam_mat)
		for bi in range(b_segs + 1):
			var frac: float = float(bi) / float(b_segs)
			var bp: Vector3 = b_from.lerp(b_to, frac)
			var jstr: float = sin(frac * PI) * 0.08
			bp.x += sin(bt_ms + bi * 2.1) * jstr
			bp.y += cos(bt_ms * 1.3 + bi * 1.7) * jstr
			bp.z += sin(bt_ms * 0.9 + bi * 2.5) * jstr
			gravity_beam_im.surface_add_vertex(bp)
		gravity_beam_im.surface_end()
		gravity_grab_light.visible = true
		gravity_grab_light.global_position = b_to
		gravity_grab_light.light_energy = 2.2 + sin(bt_ms * 2.0) * 0.5
	elif gravity_beam_im != null:
		gravity_beam_im.clear_surfaces()
		if gravity_grab_light != null:
			gravity_grab_light.visible = false
	if gravity_gun_rig != null and gravity_gun_rig.visible:
		var jitter: float = sin(Time.get_ticks_msec() * 0.045) * 0.03 if grav_holding else 0.0
		var open_amt: float = (0.09 if grav_holding else 0.0) + gravity_claw_kick * 0.16 + jitter
		for ci in range(gravity_claws.size()):
			var ch_node: Node = gravity_claws[ci].get_child(0)
			if ch_node is Node3D:
				(ch_node as Node3D).position.y = 0.14 + open_amt
		if gravity_core_light != null:
			gravity_core_light.light_energy = 6.5 if (grav_holding or gravity_claw_kick > 0.1) else (3.0 if grav_can_grab else 1.4)

	if autopilot_enabled:
		_update_autopilot(raw_dt)
	elif (weapon in BOW_WEAPONS) and not infinite_fire:
		var bow_fire_held := _is_fire_held()
		if bow_fire_held and fire_cooldown <= 0.0 and reload_timer <= 0.0:
			if not bow_drawing:
				bow_drawing = true
				bow_draw_time = 0.0
				_rumble(0.08, 0.10, 0.04)
			else:
				bow_draw_time += raw_dt
		elif bow_drawing and not bow_fire_held:
			bow_drawing = false
			bow_draw_time = 0.0
			_rumble(0.18, 0.28, 0.07)
			_handle_attack()
	elif infinite_fire or _is_fire_held():
		_rumble(0.14, 0.22, 0.06)
		_handle_attack()
