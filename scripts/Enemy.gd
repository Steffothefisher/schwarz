extends CharacterBody3D
class_name Enemy

## Articulated 3D Enemy (Trooper / Heavy / Quadcopter Drone) with full environment
## collision, line-of-sight raycast, enemy separation, walk animation & 2.5x headshots.

static var _monster_volume_cache: Dictionary = {}
var monster_speed: float = 3.95
var monster_dmg_mult: float = 1.0
var monster_kb_resist: float = 1.0
var monster_attack_cd: float = 1.05
var monster_reach: float = 2.6
var monster_volume: float = 0.90
var cached_skel: Skeleton3D = null
var cached_head_idx: int = -1
var cached_spine2_idx: int = -1
var _los_check_cd: float = 0.0
var enemy_type: String = "trooper" # "trooper", "heavy", "super_heavy", "drone", "support_drone", "shield_breacher", "laser_sniper", "katana_ninja", "kamikaze", "shotgun_flanker", "monster_rusher"
var custom_model_path: String = "" # Optional Mixamo FBX override (e.g. Character_Killer.fbx / Character_Monster.fbx)
static var _soldier_hips_q: Quaternion = Quaternion.IDENTITY
static var _soldier_hips_pos: Vector3 = Vector3(-0.1602, 1.147488, 106.1308)
static var _soldier_char_q: Quaternion = Quaternion.IDENTITY
static var _soldier_hips_len: float = 106.0
static var _soldier_grest_q: Dictionary = {}
static var _soldier_prest_q: Dictionary = {}
static var _soldier_bone_dir_w: Dictionary = {} # World-space rest direction to primary child (aligns A-pose -> T-pose!)
static var _soldier_hips_init: bool = false
static var _remapped_lib_cache: Dictionary = {}
const KILLER_MODELS := [
	"res://assets/models/killers/Character_Killer.fbx",
	"res://assets/models/killers/Character_Killer_01.fbx",
	"res://assets/models/killers/Character_Killer_02.fbx",
	"res://assets/models/killers/Character_Killer_03.fbx",
	"res://assets/models/killers/Character_Killer_04.fbx",
	"res://assets/models/killers/Character_Killer_05.fbx",
	"res://assets/models/killers/Character_Killer_06.fbx",
	"res://assets/models/killers/Character_Killer_07.fbx",
]
const MONSTER_MODELS := [
	"res://assets/models/killers/Character_Monster.fbx",
	"res://assets/models/killers/Character_Monster_01.fbx",
	"res://assets/models/killers/Character_Monster_02.fbx",
	"res://assets/models/killers/Character_Monster_03.fbx",
	"res://assets/models/killers/Character_Monster_04.fbx",
	"res://assets/models/killers/Character_Monster_05.fbx",
]
const CUSTOM_MODEL_SCALES := {
	"Character_Killer.fbx": 0.420,
	"Character_Killer_01.fbx": 0.432,
	"Character_Killer_02.fbx": 0.423,
	"Character_Killer_03.fbx": 0.414,
	"Character_Killer_04.fbx": 0.427,
	"Character_Killer_05.fbx": 0.430,
	"Character_Killer_06.fbx": 0.432,
	"Character_Killer_07.fbx": 0.425,
	"Character_Monster.fbx": 0.379,
	"Character_Monster_01.fbx": 0.394,
	"Character_Monster_02.fbx": 0.475,
	"Character_Monster_03.fbx": 0.401,
	"Character_Monster_04.fbx": 0.380,
	"Character_Monster_05.fbx": 0.375,
}
var floor_tier: int = 1 # 1..10 vertical scaling tier (Spiral Tower Onion-Layer spec)
var dmg_mult: float = 1.0
var hp: float = 80.0
var weapon_boosted: bool = false
var enemy_shield_mesh: Node3D = null
var enemy_weapon_node: Node3D = null
var heal_beam_mesh: MeshInstance3D = null
var bomb_pack_mesh: MeshInstance3D = null
var ninja_katana_mesh: MeshInstance3D = null
var dodge_cd: float = 0.0
var kamikaze_beep_cd: float = 0.0
var kamikaze_exploded: bool = false
var ambush_active: bool = false
var max_hp: float = 80.0
var fire_timer: float = 1.2
var vet_precision_bonus: float = 0.0 # +2% aim lead precision per overflow level
var vet_spread_mult: float = 1.0     # -2% bullet spread per overflow level
var vet_reaction_mult: float = 1.0   # +2% faster telegraph reaction per overflow level
var vet_firerate_mult: float = 1.0   # +2% higher fire rate per overflow level
var burst_shots_left: int = 0
var burst_shot_timer: float = 0.0
var burst_aim_target: Vector3 = Vector3.ZERO
var stun_timer: float = 0.0
var stumble_timer: float = 0.0
var stumble_side: float = 1.0
var flank_timer: float = 0.0
var flank_sign: float = 1.0
var ai_role: String = "suppressor" # "rusher" (~60%) or "suppressor" (~40%)
var pounce_cooldown: float = 0.0
var pounce_timer: float = 0.0
var pounce_vel: Vector3 = Vector3.ZERO
enum MoveRole { DIRECT, FLANK_LEFT, FLANK_RIGHT, COVER_HOP }
var move_role: MoveRole = MoveRole.DIRECT
var strafe_phase: float = 0.0
var hold_timer: float = 0.0
var ramp_climb_idx: int = -1 # 0=SW, 1=SO, 2=NW, 3=NO
var ramp_climb_t: float = 0.0
var _stuck_check_timer: float = 0.5
var _stuck_last_pos: Vector3 = Vector3.ZERO
var _stuck_strikes: int = 0
var ai_fsm_state: String = "CHASE" # Simple deterministic FSM: CHASE, FLANK, COVER, TELEGRAPH, FIRE, STAGGER, DEAD
var curve_angle: float = 0.0
var enemy_step_timer: float = 0.0
var muzzle_tell: OmniLight3D = null
var ai_state: String = "seek_cover" # Half-Life Schedules: "SCHED_TAKE_COVER", "SCHED_RANGE_ATTACK", "SCHED_FLANK", "SCHED_RELOAD", "SCHED_EVADE_DANGER"
var schedule: String = "SCHED_TAKE_COVER"
var cond_see_enemy: bool = false
var memory_timer: float = 0.0
var last_known_player_pos: Vector3 = Vector3.ZERO
var retreat_cd: float = 0.0
var cond_hear_danger: bool = false
var cond_heavy_damage: bool = false
var mag_ammo: int = 6
var max_mag_ammo: int = 6
var reload_timer: float = 0.0
var suppression: float = 0.0
var telegraph_timer: float = 0.0
var recoil_follow_timer: float = 0.0
var shoot_anim_timer: float = 0.0
var turn_lag: float = 0.0
var prev_yaw: float = 0.0
var telegraph_target: Vector3 = Vector3.ZERO
var laser_mesh: Node3D = null # Holds red '!' Label3D telegraph above head
var callout_lbl: Label3D = null # Tactical radio/shout callout above enemy head
var callout_timer: float = 0.0
var radio_cooldown: float = 0.0
var vertical_callout_cd: float = 3.0
var danger_pos: Vector3 = Vector3.INF
var state_timer: float = 0.0
var cover_pillar: Node3D = null
var peek_side: float = 1.0
var hit_flash: float = 0.0
var hit_recoil_timer: float = 0.0
var hit_overlay_timer: float = 0.0
var hit_overlay_side: float = 1.0
var squash_y: float = 1.0
var was_on_floor_e: bool = true
var hit_recoil_bone: String = ""
var hit_recoil_euler: Vector3 = Vector3.ZERO
var hit_recoil_base: Quaternion = Quaternion.IDENTITY
var hit_recoil_skel: Skeleton3D = null
var anim_phase: float = 0.0
var dying: bool = false
var death_timer: float = 4.0
var ragdoll_rb: RigidBody3D = null

var main_ref: Node = null
var player_ref: CharacterBody3D = null

var rig_root: Node3D = null
var skin_variant: int = -1
var anim_player: AnimationPlayer = null
static var shared_schwarz_lib: AnimationLibrary = null
static var shared_pin_script: GDScript = null
static var shared_pop_script: GDScript = null
var current_anim: String = ""
var head_node: Node3D = null
var left_leg: Node3D = null
var right_leg: Node3D = null
var left_arm: Node3D = null
var right_arm: Node3D = null
var rotors: Array[Node3D] = []
var body_mat: StandardMaterial3D = null
var enemy_mats: Array[StandardMaterial3D] = []
var severed_limbs: Dictionary = {}
var _bullet_wounds: Array = [] # Max 8 BoneAttachment3D bullet holes per enemy
var _bolt_ons: Array = [] # Max 6 stuck nail/knife BoneAttachment3D bolt-ons per enemy
static var _wound_mesh: CylinderMesh = null
static var _wound_mat: StandardMaterial3D = null
static var _gore_cap_mesh: SphereMesh = null
static var _gore_cap_mat: StandardMaterial3D = null
static var _bolt_mesh: CylinderMesh = null
static var _bolt_mat: StandardMaterial3D = null
# GHOUL-Engine zone reactions
var last_hit_amount: float = 0.0
var arm_clutch_timer: float = 0.0
var arm_clutch_side: float = 0.0
var leg_limp_timer: float = 0.0
var leg_limp_side: float = 0.0
var limb_damage: Dictionary = {} # Accumulated unscaled damage per limb key (20 hand/foot, 30 forearm/shin, 40 arm/thigh)
var last_hit_kind: String = "bullet"
var balloon_state: int = 0 # 0=none, 1=rising/floating, 2=falling to death
var balloon_timer: float = 0.0
var balloon_base_y: float = 0.0
var balloon_target_y: float = 0.0
var balloon_node: Node3D = null
var pinned_ragdolls: Array[Dictionary] = []
var hp_fill: MeshInstance3D = null
var hp_mat: StandardMaterial3D = null
var hp_bar_root: Node3D = null

func setup(p_type: String, p_wave: int, p_main: Node, p_player: CharacterBody3D) -> void:
	enemy_type = p_type
	main_ref = p_main
	player_ref = p_player
	# Auto-assign Killer skin for standard humanoids & Monster skin for monster_rusher!
	if custom_model_path == "" and enemy_type not in ["drone", "support_drone"]:
		if enemy_type == "monster_rusher":
			custom_model_path = MONSTER_MODELS[randi() % MONSTER_MODELS.size()]
		else:
			custom_model_path = KILLER_MODELS[randi() % KILLER_MODELS.size()]
	ai_role = "rusher" if (enemy_type in ["super_heavy", "monster_rusher"] or (enemy_type == "trooper" and randf() < 0.60)) else "suppressor"
	strafe_phase = randf() * TAU
	if enemy_type in ["katana_ninja", "shotgun_flanker", "monster_rusher"]:
		move_role = MoveRole.FLANK_LEFT if randf() < 0.5 else MoveRole.FLANK_RIGHT
		hold_timer = 0.0 # Immediate flank sprint around columns!
	elif enemy_type in ["heavy", "super_heavy"]:
		move_role = MoveRole.DIRECT
		hold_timer = 0.5 # Steady central pressure!
	else:
		var r_pick: int = randi() % 4
		move_role = [MoveRole.DIRECT, MoveRole.FLANK_LEFT, MoveRole.FLANK_RIGHT, MoveRole.COVER_HOP][r_pick]
		hold_timer = randf_range(0.0, 2.2) # Staggered wave advance (no conveyor belt!)
	ai_fsm_state = "COVER" if ai_role == "suppressor" else "CHASE"
	curve_angle = randf_range(0.28, 0.56) * (1.0 if randf() > 0.5 else -1.0)
	enemy_step_timer = randf_range(0.2, 0.6)
	if ai_role == "suppressor" and main_ref != null:
		cover_pillar = _pick_cover_pillar()
	anim_phase = randf() * TAU
	fire_timer = 0.4 + randf() * 0.7 # 2x faster initial engagement!

	collision_layer = 4 # Enemy
	collision_mask = 1 | 2 | 4 # Collides with walls/columns, Player & other enemies!

	if enemy_type == "super_heavy":
		max_hp = 220.0 + float(maxi(0, p_wave - 15)) * 12.0
	elif enemy_type == "shield_breacher":
		max_hp = 110.0 + p_wave * 6.0
	elif enemy_type == "heavy":
		max_hp = 120.0 + p_wave * 8.0
	elif enemy_type == "monster_rusher":
		max_hp = 80.0 + p_wave * 4.5
		_apply_monster_volume_scaling()
	elif enemy_type == "katana_ninja":
		max_hp = 75.0 + p_wave * 4.0
	elif enemy_type == "kamikaze":
		max_hp = 55.0 + p_wave * 3.0
	elif enemy_type == "laser_sniper":
		max_hp = 65.0 + p_wave * 4.0
	elif enemy_type == "shotgun_flanker":
		max_hp = 85.0 + p_wave * 5.0
	elif enemy_type == "assault_giant":
		max_hp = 165.0 + p_wave * 8.0
	elif enemy_type == "drone" or enemy_type == "support_drone":
		max_hp = 65.0 + p_wave * 4.0
	else:
		max_hp = 65.0 + p_wave * 4.0
	hp = max_hp
	if main_ref != null and "game_mode" in main_ref and main_ref.game_mode in ["all_guns", "schwarz_experience", "schwarz_progress", "thor_experience"]:
		# Smooth damage curve: W1 = 0.45x, W10 = 0.81x, W20 = 1.20x, W30 = 1.60x, W40+ = 2.00x
		dmg_mult = clampf(0.45 + (float(maxi(1, p_wave) - 1) / 29.0) * 1.15, 0.45, 2.0)

	# Tight form-fitting Capsule collider matching actual silhouette
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	if enemy_type == "drone" or enemy_type == "support_drone":
		shape.radius = 0.56
		shape.height = 1.12
	elif enemy_type == "assault_giant":
		shape.radius = 0.42
		shape.height = 2.92
		col.position.y = 1.46
	elif enemy_type == "super_heavy":
		shape.radius = 0.38
		shape.height = 2.68
		col.position.y = 1.34
	elif enemy_type == "heavy":
		shape.radius = 0.32
		shape.height = 2.28
		col.position.y = 1.14
	else:
		shape.radius = 0.26
		shape.height = 1.94
		col.position.y = 0.97
	col.shape = shape
	add_child(col)

	rig_root = Node3D.new()
	add_child(rig_root)

	if enemy_type == "drone" or enemy_type == "support_drone":
		_build_drone_rig()
		if enemy_type == "support_drone":
			heal_beam_mesh = MeshInstance3D.new()
			var hcyl := CylinderMesh.new(); hcyl.top_radius = 0.06; hcyl.bottom_radius = 0.06; hcyl.height = 1.0
			heal_beam_mesh.mesh = hcyl
			var hmat := StandardMaterial3D.new()
			hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			hmat.albedo_color = Color(0.22, 1.0, 0.52, 0.72)
			heal_beam_mesh.material_override = hmat
			heal_beam_mesh.visible = false
			add_child(heal_beam_mesh)
	else:
		var rig_scale: float = 1.5 if enemy_type == "assault_giant" else (1.38 if enemy_type == "super_heavy" else (1.18 if enemy_type == "heavy" else 1.0))
		_build_humanoid_rig(rig_scale)
		_build_archetype_gear()

	# Exclamation mark (!) telegraph disabled per user request
	laser_mesh = null

	# Callout SFX only (floating text labels disabled per user request)
	callout_lbl = null

	# Subtle amber-red muzzle glint tell right before firing!
	muzzle_tell = OmniLight3D.new()
	muzzle_tell.position = Vector3(0.0, 0.0 if enemy_type == "drone" else 1.45, -0.55)
	muzzle_tell.light_color = Color(1.0, 0.36, 0.10)
	muzzle_tell.light_energy = 0.0
	muzzle_tell.omni_range = 4.0
	muzzle_tell.shadow_enabled = false
	muzzle_tell.visible = false
	add_child(muzzle_tell)
	_los_check_cd = randf_range(0.0, 0.14)
	if rig_root != null:
		cached_skel = _find_skeleton(rig_root)
		if cached_skel != null:
			cached_head_idx = cached_skel.find_bone("mixamorig_Head")
			cached_spine2_idx = cached_skel.find_bone("mixamorig_Spine2")

	# Enemy HP bar removed per user request (cleaner look + fewer draw calls!)

func _build_coat_fold_normal() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var wave := cos(float(x) * 0.45 + sin(float(y) * 0.16) * 1.2) * 0.42
			img.set_pixel(x, y, Color(clampf(0.5 + wave * 0.4, 0.0, 1.0), 0.5, 0.92))
	return ImageTexture.create_from_image(img)

func _build_humanoid_rig(s: float) -> void:
	rig_root.scale = Vector3.ONE * s
	# Brighter cool tactical slate / amber palette so enemies read clearly against the dark lobby!
	var coat_col := Color(0.54, 0.34, 0.28) if enemy_type == "super_heavy" else (Color(0.48, 0.44, 0.36) if enemy_type == "heavy" else Color(0.42, 0.46, 0.48))
	var emis_col := Color(1.0, 0.26, 0.14) if enemy_type == "super_heavy" else (Color(0.95, 0.48, 0.1) if enemy_type == "heavy" else Color(0.88, 0.14, 0.24))

	body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = coat_col
	var lobby_glow := 1.20 if (main_ref != null and "current_level" in main_ref and main_ref.current_level == "lobby") else 1.0
	body_mat.emission_enabled = true
	body_mat.emission = emis_col * 0.35
	body_mat.emission_energy_multiplier = 0.55 * lobby_glow
	body_mat.roughness = 0.80
	body_mat.metallic = 0.06
	body_mat.clearcoat_enabled = false
	body_mat.clearcoat = 0.0
	body_mat.normal_enabled = true
	body_mat.normal_texture = _build_coat_fold_normal()
	body_mat.normal_scale = 0.65
	body_mat.rim_enabled = true
	body_mat.rim = 0.55
	body_mat.rim_tint = 0.65

	# Optional custom Mixamo FBX model (all 14 Killer & Monster skins with auto-remapped schwarz_anim_lib!)
	if custom_model_path != "" and ResourceLoader.exists(custom_model_path):
		var c_scene: PackedScene = load(custom_model_path)
		if c_scene != null:
			var cmodel: Node3D = c_scene.instantiate()
			var c_fname := custom_model_path.get_file()
			var c_sc: float = float(CUSTOM_MODEL_SCALES.get(c_fname, 0.42))
			cmodel.scale = Vector3.ONE * c_sc
			cmodel.rotation_degrees.y = 180.0 # All 14 FBX skins face +Z; Godot Enemy faces -Z!
			rig_root.add_child(cmodel)
			var cskel := _find_skeleton(cmodel)
			if cskel != null and cskel.find_bone("mixamorig_Head") >= 0:
				var h_idx_c := cskel.find_bone("mixamorig_Head")
				cskel.set_bone_pose_scale(h_idx_c, Vector3.ONE * 0.85) # Roadmap 1.8: heads -15%
				var h_att_c := BoneAttachment3D.new()
				h_att_c.bone_name = "mixamorig_Head"
				cskel.add_child(h_att_c)
				head_node = h_att_c
			anim_player = _find_anim_player(cmodel)
			if anim_player != null and cskel != null:
				if shared_schwarz_lib == null:
					shared_schwarz_lib = load("res://assets/animations/schwarz_anim_lib.tres") as AnimationLibrary
				var mapped := _get_remapped_lib(shared_schwarz_lib, cmodel, cskel, custom_model_path)
				if mapped != null:
					if anim_player.has_animation_library(&"schwarz"):
						anim_player.remove_animation_library(&"schwarz")
					anim_player.add_animation_library(&"schwarz", mapped)
					var start_anim := &"schwarz/jog" if is_monster_skin() else &"schwarz/pistol_idle"
					if anim_player.has_animation(start_anim):
						anim_player.play(start_anim)
						current_anim = str(start_anim)
					elif anim_player.has_animation(&"schwarz/jog"):
						anim_player.play(&"schwarz/jog")
						current_anim = "schwarz/jog"
			if head_node == null:
				head_node = Node3D.new()
				head_node.position = Vector3(0, 1.72, 0)
				rig_root.add_child(head_node)
			return

	# Real rigged & animated tactical soldier (Soldier.glb: Idle / Walk / Run!)
	var sol_scene: PackedScene = load("res://assets/models/Soldier.glb")
	if sol_scene != null:
		var model: Node3D = sol_scene.instantiate()
		model.scale = Vector3.ONE * 1.15
		model.rotation_degrees.y = 0.0
		rig_root.add_child(model)
		_apply_enemy_mat(model)
		# Attach reflective tactical visor / sunglasses directly to enemy head bone!
		var eskel := _find_skeleton(model)
		if eskel != null and eskel.find_bone("mixamorig_Head") >= 0:
			var h_att := BoneAttachment3D.new()
			h_att.bone_name = "mixamorig_Head"
			eskel.add_child(h_att)
			var visor := MeshInstance3D.new()
			var vbm := BoxMesh.new()
			vbm.size = Vector3(0.2, 0.055, 0.06)
			visor.mesh = vbm
			visor.position = Vector3(0.0, 0.095, 0.09)
			var vmat := StandardMaterial3D.new()
			vmat.albedo_color = Color(0.03, 0.03, 0.04)
			vmat.metallic = 1.0
			vmat.roughness = 0.05
			vmat.emission_enabled = true
			vmat.emission = Color(1.0, 0.16, 0.14)
			vmat.emission_energy_multiplier = 5.5 # Crisp red visor LED readable in pitch darkness!
			visor.material_override = vmat
			h_att.add_child(visor)
			head_node = h_att # Track exact animated mixamorig_Head bone for precise headshots!
		anim_player = _find_anim_player(model)
		if anim_player != null:
			if shared_schwarz_lib == null:
				shared_schwarz_lib = load("res://assets/animations/schwarz_anim_lib.tres") as AnimationLibrary
			if shared_schwarz_lib != null and not anim_player.has_animation_library(&"schwarz"):
				anim_player.add_animation_library(&"schwarz", shared_schwarz_lib)
			if anim_player.has_animation("Idle"):
				for aname in ["Idle", "Walk", "Run"]:
					if anim_player.has_animation(aname):
						var a := anim_player.get_animation(aname)
						if a != null:
							a.loop_mode = Animation.LOOP_LINEAR
				anim_player.play("Idle")
				current_anim = "Idle"

	# Fallback head anchor if skeleton bone was missing
	if head_node == null:
		head_node = Node3D.new()
		head_node.position = Vector3(0, 1.72, 0)
		rig_root.add_child(head_node)

	# Grounded contact blob shadow decal beneath enemy (inspired by tps-demo effects_shared/blob_shadow.tres)
	if main_ref != null and "blob_shadow_tex" in main_ref and main_ref.blob_shadow_tex != null:
		var bdec := Decal.new()
		bdec.texture_albedo = main_ref.blob_shadow_tex
		bdec.size = Vector3(1.25 * s, 2.4, 1.25 * s)
		bdec.position = Vector3(0.0, -0.35, 0.0)
		bdec.modulate = Color(1, 1, 1, 0.68)
		bdec.cull_mask = 1
		add_child(bdec)

func _measure_model_volume(path: String) -> float:
	if _monster_volume_cache.has(path):
		return float(_monster_volume_cache[path])
	var vol := 0.90
	if path != "" and ResourceLoader.exists(path):
		var ps: PackedScene = load(path)
		if ps != null:
			var inst := ps.instantiate()
			var aabb := _collect_mesh_aabb(inst)
			var sc: float = float(CUSTOM_MODEL_SCALES.get(path.get_file(), 0.42))
			if aabb.size != Vector3.ZERO:
				var sz := aabb.size * sc
				vol = maxf(0.2, sz.x * sz.y * sz.z)
			inst.free()
	_monster_volume_cache[path] = vol
	return vol

func _collect_mesh_aabb(n: Node) -> AABB:
	var res := AABB()
	var first := true
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		res = (n as MeshInstance3D).mesh.get_aabb()
		first = false
	for c in n.get_children():
		var sub := _collect_mesh_aabb(c)
		if sub.size != Vector3.ZERO:
			if first:
				res = sub; first = false
			else:
				res = res.merge(sub)
	return res

func _apply_monster_volume_scaling() -> void:
	monster_volume = _measure_model_volume(custom_model_path)
	var vol_ratio := clampf(monster_volume / 0.90, 0.35, 3.5)
	max_hp *= pow(vol_ratio, 0.75)
	hp = max_hp
	monster_speed = clampf(3.95 * pow(1.0 / vol_ratio, 0.32), 2.5, 5.4)
	monster_dmg_mult = pow(vol_ratio, 0.35)
	monster_kb_resist = clampf(1.0 / vol_ratio, 0.35, 1.35)
	monster_attack_cd = clampf(1.05 * pow(vol_ratio, 0.25), 0.75, 1.38)
	monster_reach = 3.1 if monster_volume >= 1.8 else 2.6
	if monster_volume >= 1.8:
		move_role = MoveRole.DIRECT # Heavy Brute marches straight at player!

func is_monster_skin() -> bool:
	return enemy_type == "monster_rusher" or custom_model_path.contains("Character_Monster")

func _get_remapped_lib(src_lib: AnimationLibrary, root_n: Node, skel_n: Skeleton3D, cache_key: String) -> AnimationLibrary:
	if src_lib == null or skel_n == null:
		return null
	if _remapped_lib_cache.has(cache_key):
		return _remapped_lib_cache[cache_key] as AnimationLibrary
	if not _soldier_hips_init:
		_soldier_hips_init = true
		var s_scn: PackedScene = load("res://assets/models/Soldier.glb")
		if s_scn != null:
			var s_inst := s_scn.instantiate()
			var s_char := s_inst.get_node_or_null("Character") as Node3D
			if s_char != null:
				_soldier_char_q = s_char.transform.basis.get_rotation_quaternion().normalized()
			var s_skel := _find_skeleton(s_inst)
			if s_skel != null:
				const PRIMARY_CHILD := {
					"mixamorig_LeftArm": "mixamorig_LeftForeArm",
					"mixamorig_RightArm": "mixamorig_RightForeArm",
					"mixamorig_LeftForeArm": "mixamorig_LeftHand",
					"mixamorig_RightForeArm": "mixamorig_RightHand",
					"mixamorig_LeftUpLeg": "mixamorig_LeftLeg",
					"mixamorig_RightUpLeg": "mixamorig_RightLeg",
					"mixamorig_LeftLeg": "mixamorig_LeftFoot",
					"mixamorig_RightLeg": "mixamorig_RightFoot",
				}
				for bi in range(s_skel.get_bone_count()):
					var bn := s_skel.get_bone_name(bi)
					_soldier_grest_q[bn] = s_skel.get_bone_global_rest(bi).basis.get_rotation_quaternion().normalized()
					var pi := s_skel.get_bone_parent(bi)
					_soldier_prest_q[bn] = s_skel.get_bone_global_rest(pi).basis.get_rotation_quaternion().normalized() if pi >= 0 else Quaternion.IDENTITY
					if PRIMARY_CHILD.has(bn):
						var ci := s_skel.find_bone(PRIMARY_CHILD[bn])
						if ci >= 0:
							var dv := (s_skel.get_bone_global_rest(ci).origin - s_skel.get_bone_global_rest(bi).origin)
							if dv.length_squared() > 0.0001:
								_soldier_bone_dir_w[bn] = (_soldier_char_q * dv).normalized()
				var shi := s_skel.find_bone("mixamorig_Hips")
				if shi >= 0:
					var sr := s_skel.get_bone_global_rest(shi)
					_soldier_hips_q = sr.basis.get_rotation_quaternion().normalized()
					_soldier_hips_pos = sr.origin
					_soldier_hips_len = sr.origin.length()
			s_inst.free()
	var skel_path := str(root_n.get_path_to(skel_n))
	var t_hips_idx := skel_n.find_bone("mixamorig_Hips")
	var t_hips_pos := Vector3.ZERO
	var t_hips_len := 1.0
	if t_hips_idx >= 0:
		var tr := skel_n.get_bone_global_rest(t_hips_idx)
		t_hips_pos = tr.origin
		t_hips_len = tr.origin.length()
	# Exact full-skeleton world-space retargeting (fixes 1.1 belly twist AND 1.7 facing on ALL 14 skins!):
	var q_align := Quaternion.from_euler(Vector3(0.0, PI, 0.0))
	var q_align_inv := q_align.inverse()
	var q_char_inv := _soldier_char_q.inverse()
	var pos_scale := (t_hips_len / maxf(0.001, _soldier_hips_len)) if t_hips_len > 0.05 else 1.0
	const LIMB_CHILD_MAP := {
		"mixamorig_LeftArm": "mixamorig_LeftForeArm",
		"mixamorig_RightArm": "mixamorig_RightForeArm",
		"mixamorig_LeftForeArm": "mixamorig_LeftHand",
		"mixamorig_RightForeArm": "mixamorig_RightHand",
		"mixamorig_LeftUpLeg": "mixamorig_LeftLeg",
		"mixamorig_RightUpLeg": "mixamorig_RightLeg",
		"mixamorig_LeftLeg": "mixamorig_LeftFoot",
		"mixamorig_RightLeg": "mixamorig_RightFoot",
	}
	# Precompute A-pose -> T-pose swing alignment per limb bone in target Skeleton3D space
	var limb_align_q: Dictionary = {}
	for bn_l in LIMB_CHILD_MAP.keys():
		if _soldier_bone_dir_w.has(bn_l):
			var bi_l := skel_n.find_bone(bn_l)
			var ci_l := skel_n.find_bone(LIMB_CHILD_MAP[bn_l])
			if bi_l >= 0 and ci_l >= 0:
				var t_dir := (skel_n.get_bone_global_rest(ci_l).origin - skel_n.get_bone_global_rest(bi_l).origin).normalized()
				var s_dir_in_t: Vector3 = (q_align_inv * (_soldier_bone_dir_w[bn_l] as Vector3)).normalized()
				if t_dir.length_squared() > 0.5 and s_dir_in_t.length_squared() > 0.5:
					limb_align_q[bn_l] = Quaternion(t_dir, s_dir_in_t).normalized()
	var out := AnimationLibrary.new()
	for aname in src_lib.get_animation_list():
		var src_a := src_lib.get_animation(aname)
		if src_a == null:
			continue
		var dup_a := src_a.duplicate(true) as Animation
		for ti in range(dup_a.get_track_count()):
			var tp := str(dup_a.track_get_path(ti))
			var colon_idx := tp.find(":")
			var bname := tp.substr(colon_idx + 1) if colon_idx >= 0 else ""
			var is_hips := (bname == "mixamorig_Hips")
			if tp.begins_with("Character/Skeleton3D:"):
				dup_a.track_set_path(ti, NodePath(tp.replace("Character/Skeleton3D:", skel_path + ":")))
			if dup_a.track_get_type(ti) == Animation.TYPE_ROTATION_3D and _soldier_grest_q.has(bname):
				var t_bi := skel_n.find_bone(bname)
				if t_bi >= 0:
					var s_gq: Quaternion = _soldier_grest_q[bname]
					var s_pq: Quaternion = _soldier_prest_q[bname]
					var t_gq: Quaternion = skel_n.get_bone_global_rest(t_bi).basis.get_rotation_quaternion().normalized()
					var t_pi := skel_n.get_bone_parent(t_bi)
					var t_pq: Quaternion = skel_n.get_bone_global_rest(t_pi).basis.get_rotation_quaternion().normalized() if t_pi >= 0 else Quaternion.IDENTITY
					# Compensate parent & self A-pose -> T-pose swing so arms & hands stay straight!
					var p_bname := skel_n.get_bone_name(t_pi) if t_pi >= 0 else ""
					if limb_align_q.has(bname):
						t_gq = ((limb_align_q[bname] as Quaternion) * t_gq).normalized()
					elif (bname == "mixamorig_LeftHand" or bname == "mixamorig_RightHand") and limb_align_q.has(p_bname):
						t_gq = ((limb_align_q[p_bname] as Quaternion) * t_gq).normalized()
					if limb_align_q.has(p_bname):
						t_pq = ((limb_align_q[p_bname] as Quaternion) * t_pq).normalized()
					var s_gq_inv := s_gq.inverse()
					var t_pq_inv := t_pq.inverse()
					for ki in range(dup_a.track_get_key_count(ti)):
						var rv: Quaternion = dup_a.track_get_key_value(ti, ki)
						var d_world := (_soldier_char_q * (s_pq * rv * s_gq_inv) * q_char_inv).normalized()
						var new_q := (t_pq_inv * (q_align_inv * d_world * q_align * t_gq)).normalized()
						dup_a.track_set_key_value(ti, ki, new_q)
			elif is_hips and dup_a.track_get_type(ti) == Animation.TYPE_POSITION_3D:
				for ki in range(dup_a.track_get_key_count(ti)):
					var pv: Vector3 = dup_a.track_get_key_value(ti, ki)
					var p_delta := _soldier_char_q * (pv - _soldier_hips_pos)
					dup_a.track_set_key_value(ti, ki, t_hips_pos + (q_align_inv * p_delta) * pos_scale)
		out.add_animation(aname, dup_a)
	_remapped_lib_cache[cache_key] = out
	return out

func _apply_enemy_mat(n: Node) -> void:
	if skin_variant < 0:
		skin_variant = randi() % 5 # 5 distinct tactical enemy armor skins!
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		var mesh := mi.mesh
		if mesh != null:
			# 5 cohesive dark tactical Soldier.glb skins (gritty armor + subtle Fresnel rim, NO self-lit glowing bodies!)
			var skin_albedos := [
				Color(0.32, 0.33, 0.35), # Charcoal
				Color(0.42, 0.43, 0.45), # Gunmetal
				Color(0.36, 0.40, 0.31), # Olive Drab
				Color(0.50, 0.44, 0.35), # Desert Tan
				Color(0.44, 0.41, 0.39), # Ash Urban
			]
			var base_alb: Color = skin_albedos[skin_variant % 5]
			var base_emi := Color(0.14, 0.12, 0.11)
			for s_idx in range(mesh.get_surface_count()):
				var orig_m: Material = mesh.surface_get_material(s_idx)
				if orig_m is StandardMaterial3D:
					var m: StandardMaterial3D = orig_m.duplicate()
					m.albedo_color = base_alb if enemy_type == "trooper" else (Color(0.48, 0.39, 0.35) if enemy_type == "super_heavy" else base_alb.lerp(Color.WHITE, 0.08))
					m.roughness = 0.76
					m.metallic = 0.22 if enemy_type == "super_heavy" else 0.10
					m.clearcoat_enabled = false
					m.clearcoat = 0.0
					# Subtle silhouette rim only — keeps armor dark and gritty!
					m.rim_enabled = true
					m.rim = 0.65
					m.rim_tint = 0.35
					m.emission_enabled = true
					m.emission = (Color(0.28, 0.16, 0.12) * 0.35) if enemy_type == "super_heavy" else base_emi
					m.emission_energy_multiplier = 0.16
					mi.set_surface_override_material(s_idx, m)
					enemy_mats.append(m)
				else:
					mi.set_surface_override_material(s_idx, body_mat)
		else:
			mi.material_override = body_mat
	for c in n.get_children():
		_apply_enemy_mat(c)

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r != null:
			return r
	return null

func _build_red_robot_rig() -> void:
	# Combat Mech inspired by godotengine/tps-demo enemies/red_robot/!
	var armor_mat := StandardMaterial3D.new()
	armor_mat.albedo_color = Color(0.76, 0.12, 0.14)
	armor_mat.metallic = 0.55
	armor_mat.roughness = 0.36
	armor_mat.rim_enabled = true
	armor_mat.rim = 0.48
	armor_mat.rim_tint = 0.6
	if main_ref != null and "current_level" in main_ref and main_ref.current_level == "lobby":
		armor_mat.emission_enabled = true
		armor_mat.emission = Color(0.82, 0.16, 0.18)
		armor_mat.emission_energy_multiplier = 0.20
	body_mat = armor_mat
	enemy_mats.append(armor_mat)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.16, 0.18, 0.20)
	frame_mat.metallic = 0.72
	frame_mat.roughness = 0.44
	enemy_mats.append(frame_mat)

	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(1.0, 0.35, 0.12)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.24, 0.08)
	eye_mat.emission_energy_multiplier = 4.0
	enemy_mats.append(eye_mat)

	# Heavy armored legs
	_make_box(Vector3(0.32, 0.96, 0.36), Vector3(-0.34, 0.48, 0.0), frame_mat, rig_root)
	_make_box(Vector3(0.32, 0.96, 0.36), Vector3(0.34, 0.48, 0.0), frame_mat, rig_root)
	_make_box(Vector3(0.38, 0.52, 0.42), Vector3(-0.34, 0.62, 0.04), armor_mat, rig_root)
	_make_box(Vector3(0.38, 0.52, 0.42), Vector3(0.34, 0.62, 0.04), armor_mat, rig_root)

	# Broad crimson torso core
	_make_box(Vector3(1.12, 0.98, 0.74), Vector3(0.0, 1.56, 0.0), armor_mat, rig_root)
	_make_box(Vector3(0.68, 0.28, 0.80), Vector3(0.0, 1.18, 0.0), frame_mat, rig_root)

	# Signature twin armored shoulder shields (PartShield1 & PartShield2)
	_make_box(Vector3(0.32, 0.86, 0.88), Vector3(-0.78, 1.88, 0.0), armor_mat, rig_root)
	_make_box(Vector3(0.32, 0.86, 0.88), Vector3(0.78, 1.88, 0.0), armor_mat, rig_root)

	# Heavy forearm laser cannons
	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.78, 1.48, 0.0)
	rig_root.add_child(left_arm)
	_make_box(Vector3(0.24, 0.28, 0.88), Vector3(0.0, 0.0, -0.35), frame_mat, left_arm)

	right_arm = Node3D.new()
	right_arm.position = Vector3(0.78, 1.48, 0.0)
	rig_root.add_child(right_arm)
	_make_box(Vector3(0.24, 0.28, 0.88), Vector3(0.0, 0.0, -0.35), frame_mat, right_arm)

	# Mech Head + Glowing Laser Emitter Eye (precision headshot target!)
	var head_m := _make_box(Vector3(0.56, 0.44, 0.56), Vector3(0.0, 2.28, 0.04), armor_mat, rig_root)
	var eye_m := _make_box(Vector3(0.42, 0.14, 0.12), Vector3(0.0, 0.04, -0.26), eye_mat, head_m)
	eye_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head_node = head_m

	# Grounded contact blob shadow decal
	if main_ref != null and "blob_shadow_tex" in main_ref and main_ref.blob_shadow_tex != null:
		var bdec := Decal.new()
		bdec.texture_albedo = main_ref.blob_shadow_tex
		bdec.size = Vector3(1.85, 2.4, 1.85)
		bdec.position = Vector3(0.0, -0.35, 0.0)
		bdec.modulate = Color(1, 1, 1, 0.78)
		bdec.cull_mask = 1
		add_child(bdec)

func _build_drone_rig() -> void:
	body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.98, 0.82, 0.12)
	body_mat.emission_enabled = true
	body_mat.emission = Color(0.92, 0.72, 0.05)
	body_mat.emission_energy_multiplier = 0.85
	body_mat.roughness = 0.28
	body_mat.metallic = 0.55

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.18, 0.22, 0.28)
	frame_mat.metallic = 0.8

	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(1.0, 0.15, 0.18)

	var chassis := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.52
	sph.height = 0.82
	chassis.mesh = sph
	chassis.material_override = body_mat
	rig_root.add_child(chassis)
	head_node = chassis

	var eye := MeshInstance3D.new()
	var es := SphereMesh.new()
	es.radius = 0.18
	es.height = 0.36
	eye.mesh = es
	eye.position = Vector3(0, 0, -0.45)
	eye.material_override = eye_mat
	rig_root.add_child(eye)

	# Quadcopter arms + 4 spinning rotors
	var a1 := _make_box(Vector3(2.1, 0.08, 0.14), Vector3(0, 0.35, 0), frame_mat, rig_root)
	a1.rotation_degrees.y = 45
	var a2 := _make_box(Vector3(2.1, 0.08, 0.14), Vector3(0, 0.35, 0), frame_mat, rig_root)
	a2.rotation_degrees.y = -45

	var rotor_mat := StandardMaterial3D.new()
	rotor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rotor_mat.albedo_color = Color(0.92, 0.96, 1.0)
	for pos in [Vector3(-0.74, 0.44, -0.74), Vector3(0.74, 0.44, -0.74), Vector3(-0.74, 0.44, 0.74), Vector3(0.74, 0.44, 0.74)]:
		var r := _make_box(Vector3(0.66, 0.04, 0.09), pos, rotor_mat, rig_root)
		rotors.append(r)

func _build_hp_bar() -> void:
	hp_bar_root = Node3D.new()
	hp_bar_root.position.y = 1.25 if enemy_type == "drone" else (3.55 if enemy_type == "assault_giant" else (3.30 if enemy_type == "super_heavy" else (2.82 if enemy_type == "heavy" else 2.48)))
	add_child(hp_bar_root)

	var bg := MeshInstance3D.new()
	var bg_quad := QuadMesh.new()
	bg_quad.size = Vector2(1.3, 0.16)
	bg.mesh = bg_quad
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.albedo_color = Color(0.03, 0.04, 0.06, 0.85)
	bg_mat.render_priority = 0 # Always behind hp_fill!
	bg.material_override = bg_mat
	hp_bar_root.add_child(bg)

	hp_fill = MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2(1.22, 0.1)
	hp_fill.mesh = fq
	hp_mat = StandardMaterial3D.new()
	hp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hp_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	hp_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hp_mat.albedo_color = Color(0.20, 0.88, 0.36, 1.0)
	hp_mat.render_priority = 2 # Always drawn cleanly ON TOP of black background from every 360 deg angle!
	hp_fill.material_override = hp_mat
	hp_fill.position = Vector3.ZERO
	hp_bar_root.add_child(hp_fill)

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

func is_headshot_pos(hit_pos: Vector3) -> bool:
	if enemy_type == "drone" or enemy_type == "support_drone" or head_node == null:
		return false
	var head_rad: float = 0.21 if enemy_type == "assault_giant" else (0.19 if enemy_type == "super_heavy" else (0.17 if enemy_type == "heavy" else 0.14))
	var head_center: Vector3 = head_node.global_position + Vector3(0.0, 0.08, 0.0)
	# Tight realistic skull box so near-misses fly cleanly past instead of falsely registering!
	var l_hit: Vector3 = global_transform.basis.inverse() * (hit_pos - head_center)
	var xy_dist: float = Vector2(l_hit.x, l_hit.y).length()
	return xy_dist < head_rad and absf(l_hit.z) < 0.28

func promote_to_level2() -> void:
	# Veteran +1 level (replaces overflow beyond MAX_ENEMIES = 40 without inflating size!)
	max_hp *= 1.5
	hp = max_hp
	vet_precision_bonus = minf(0.37, vet_precision_bonus + 0.02) # +2% precision
	vet_spread_mult *= 0.98                                       # -2% spread
	vet_reaction_mult *= 0.98                                     # +2% reaction speed
	vet_firerate_mult *= 0.98                                     # +2% fire rate
	if main_ref != null and "game_mode" in main_ref and main_ref.game_mode == "all_guns":
		dmg_mult = 2.0 # Double enemy damage in all_guns mode!
	# Keep distinct archetype silhouettes/colors readable even at Wave 45!
	if enemy_type in ["trooper", "heavy", "super_heavy"]:
		if body_mat != null:
			body_mat.emission_enabled = true
			body_mat.emission = Color(1.0, 0.72, 0.16) * 0.45
			body_mat.emission_energy_multiplier = maxf(body_mat.emission_energy_multiplier, 0.95)
		for em in enemy_mats:
			em.emission_enabled = true
			em.emission = Color(1.0, 0.68, 0.14) * 0.35
			em.emission_energy_multiplier = maxf(em.emission_energy_multiplier, 0.85)

func promote_to_level3() -> void:
	# Elite Level-3 drone enemy (spawns from Wave 20+!)
	max_hp *= 2.0
	hp = max_hp
	if main_ref != null and "game_mode" in main_ref and main_ref.game_mode == "all_guns":
		dmg_mult = 2.0 # Double enemy damage in all_guns mode!
	if rig_root != null:
		rig_root.scale *= 1.15
	if body_mat != null:
		body_mat.emission_enabled = true
		body_mat.emission = Color(0.85, 0.22, 1.0) * 0.65
		body_mat.emission_energy_multiplier = maxf(body_mat.emission_energy_multiplier, 1.4)

func apply_floor_tier(tier: int) -> void:
	floor_tier = clampi(tier, 1, 10)
	if floor_tier <= 2:
		max_hp *= 1.0
		dmg_mult = 1.0
		fire_timer *= 1.25
	elif floor_tier == 3:
		max_hp *= 1.3
		dmg_mult = 1.2
		fire_timer *= 1.08
	elif floor_tier <= 5:
		max_hp *= 1.6
		dmg_mult = 1.5
		fire_timer *= 0.95
	elif floor_tier <= 7:
		max_hp *= 2.0
		dmg_mult = 1.8
		fire_timer *= 0.84
	elif floor_tier <= 9:
		max_hp *= 2.5
		dmg_mult = 2.2
		fire_timer *= 0.74
		if body_mat != null:
			body_mat.emission_enabled = true
			body_mat.emission = Color(1.0, 0.16, 0.18) * 0.55
			body_mat.emission_energy_multiplier = maxf(body_mat.emission_energy_multiplier, 1.15)
	else:
		# Etage 10 / Dach Boss!
		max_hp *= 4.0
		dmg_mult = 2.5
		fire_timer *= 0.68
		if rig_root != null:
			rig_root.scale *= 1.22
		if body_mat != null:
			body_mat.emission_enabled = true
			body_mat.emission = Color(1.0, 0.28, 0.08) * 0.85
			body_mat.emission_energy_multiplier = maxf(body_mat.emission_energy_multiplier, 1.6)
	hp = max_hp
	if main_ref != null and "game_mode" in main_ref and main_ref.game_mode == "all_guns":
		var w_cur: int = int(main_ref.wave) if ("wave" in main_ref) else tier
		dmg_mult = clampf(0.45 + (float(maxi(1, w_cur) - 1) / 29.0) * 1.15, 0.45, 2.0)

func _disable_shadows_recursive(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_disable_shadows_recursive(c)

func _attach_enemy_weapon(scn_name: String, sc: float, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var wscn: PackedScene = load("res://assets/weapons/fc/" + scn_name)
	if wscn == null:
		return
	var wnode := wscn.instantiate() as Node3D
	if wnode == null:
		return
	_disable_shadows_recursive(wnode) # Huge FPS win: tiny enemy weapons don't need full shadow passes!
	if rig_root != null:
		var wskel := _find_skeleton(rig_root)
		if wskel != null and wskel.find_bone("mixamorig_RightHand") >= 0:
			var rh := BoneAttachment3D.new()
			rh.bone_name = "mixamorig_RightHand"
			wskel.add_child(rh)
			# Compensate for cmodel/Soldier rig scale so every enemy weapon sits cleanly in the right hand!
			var base_sc: float = float(CUSTOM_MODEL_SCALES.get(custom_model_path.get_file(), 0.42)) if custom_model_path != "" else maxf(0.2, rig_root.scale.x)
			var inv_sc := 1.0 / maxf(0.2, base_sc)
			wnode.scale = Vector3.ONE * (sc * inv_sc)
			wnode.position = Vector3(0.0, 0.12, 0.06) * inv_sc
			wnode.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			rh.add_child(wnode)
			enemy_weapon_node = wnode
			return
	wnode.scale = Vector3.ONE * sc
	wnode.rotation_degrees = rot_deg
	wnode.position = pos
	add_child(wnode)
	enemy_weapon_node = wnode

func _build_archetype_gear() -> void:
	if is_monster_skin() and enemy_type == "trooper":
		ai_role = "rusher"
	# Roadmap 1.3: Monsters are pure melee rushers (no guns!); Killers get visible weapons in hand!
	if is_monster_skin():
		return
	match enemy_type:
		"trooper":
			_attach_enemy_weapon("pistol_ph.scn", 0.72, Vector3(0.28, 1.24, -0.44))
		"assault_giant":
			# 1.5x Giant Rifleman with Assault Rifle firing 3-round bursts!
			_attach_enemy_weapon("energy_rifle.scn", 0.84, Vector3(0.42, 1.72, -0.66))
			if body_mat != null:
				body_mat.emission_enabled = true
				body_mat.emission = Color(0.28, 0.82, 1.0) * 0.40
				body_mat.emission_energy_multiplier = 0.95
		"heavy":
			_attach_enemy_weapon("energy_rifle.scn", 0.62, Vector3(0.32, 1.38, -0.52))
		"super_heavy":
			_attach_enemy_weapon("lmg.scn", 0.68, Vector3(0.38, 1.56, -0.58))
		"shield_breacher":
			# Detailed procedural Tactical Ballistic Riot Shield (blocks frontal torso shots; head/legs remain exposed!)
			_attach_enemy_weapon("pistol_ph.scn", 0.70, Vector3(0.36, 1.22, -0.38))
			const ShieldBuilder = preload("res://scripts/TacticalShieldBuilder.gd")
			enemy_shield_mesh = ShieldBuilder.build(false)
			# Pushed forward & slightly lower so heads/helmets NEVER clip through during walk/run/shield_idle!
			enemy_shield_mesh.position = Vector3(-0.08, 0.94, -0.78)
			add_child(enemy_shield_mesh)
		"katana_ninja":
			# Real Styloo katana attached directly to RightHand bone so it never floats!
			var k_res: Mesh = load("res://assets/weapons/styloo/katana.res")
			if k_res != null:
				ninja_katana_mesh = MeshInstance3D.new()
				ninja_katana_mesh.mesh = k_res
				var kmat := StandardMaterial3D.new()
				kmat.albedo_color = Color(0.86, 0.90, 0.94)
				kmat.metallic = 0.96
				kmat.roughness = 0.14
				ninja_katana_mesh.material_override = kmat
				var kskel := _find_skeleton(rig_root) if rig_root != null else null
				if kskel != null and kskel.find_bone("mixamorig_RightHand") >= 0:
					var krh := BoneAttachment3D.new()
					krh.bone_name = "mixamorig_RightHand"
					kskel.add_child(krh)
					var k_base_sc: float = float(CUSTOM_MODEL_SCALES.get(custom_model_path.get_file(), 0.42)) if custom_model_path != "" else maxf(0.2, rig_root.scale.x)
					ninja_katana_mesh.scale = Vector3.ONE * (112.5 / maxf(0.2, k_base_sc))
					ninja_katana_mesh.rotation_degrees = Vector3(-12.0, 180.0, 0.0)
					ninja_katana_mesh.position = Vector3(0.0, 0.10, 0.0) / maxf(0.2, k_base_sc)
					krh.add_child(ninja_katana_mesh)
				else:
					ninja_katana_mesh.scale = Vector3.ONE * 112.5
					ninja_katana_mesh.rotation_degrees = Vector3(28.0, 180.0, 0.0)
					ninja_katana_mesh.position = Vector3(0.32, 1.22, -0.52)
					add_child(ninja_katana_mesh)
		"kamikaze":
			# Bright pulsing red explosive canister backpack!
			bomb_pack_mesh = MeshInstance3D.new()
			var b_cyl := CylinderMesh.new()
			b_cyl.top_radius = 0.28
			b_cyl.bottom_radius = 0.28
			b_cyl.height = 0.68
			bomb_pack_mesh.mesh = b_cyl
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color(1.0, 0.16, 0.12)
			bmat.emission_enabled = true
			bmat.emission = Color(1.0, 0.16, 0.12)
			bmat.emission_energy_multiplier = 2.6
			bomb_pack_mesh.material_override = bmat
			bomb_pack_mesh.position = Vector3(0.0, 1.38, 0.34)
			add_child(bomb_pack_mesh)
			if body_mat != null:
				body_mat.emission_enabled = true
				body_mat.emission = Color(1.0, 0.12, 0.10) * 0.5
				body_mat.emission_energy_multiplier = 1.2
		"shotgun_flanker":
			# Distinct amber aura + real Pump Shotgun model!
			_attach_enemy_weapon("pump_shotgun.scn", 0.66, Vector3(0.30, 1.24, -0.46))
			if body_mat != null:
				body_mat.emission_enabled = true
				body_mat.emission = Color(1.0, 0.48, 0.08) * 0.42
				body_mat.emission_energy_multiplier = 0.95

func take_damage(amount: float, is_headshot: bool = false, hit_pos: Vector3 = Vector3.ZERO, hit_dir: Vector3 = Vector3.ZERO) -> void:
	if dying:
		return
	memory_timer = 5.0 # Immediately turns awareness onto player when hit!
	# 1. Riot-Shield Breacher blocks frontal hits that actually land on the visible shield plate!
	if enemy_type == "shield_breacher" and enemy_shield_mesh != null and is_instance_valid(enemy_shield_mesh) and not is_headshot:
		var fwd := -global_transform.basis.z
		if hit_dir.length_squared() > 0.01 and hit_dir.normalized().dot(fwd) < -0.25:
			var on_plate := (hit_pos == Vector3.ZERO)
			if not on_plate:
				var lp := enemy_shield_mesh.to_local(hit_pos)
				on_plate = (absf(lp.x) <= 0.44 and absf(lp.y) <= 0.64)
			if on_plate:
				if main_ref != null:
					main_ref.play_sfx("ricochet")
					main_ref.show_banner("SHIELD BLOCKED!", Color(0.28, 0.68, 1.0))
				return
	# 3. Katana-Ninja occasionally dodges frontal bullets sideways!
	if enemy_type == "katana_ninja" and dodge_cd <= 0.0 and not is_headshot and randf() < 0.35:
		dodge_cd = 1.6
		var side := global_transform.basis.x * (1.0 if randf() > 0.5 else -1.0)
		velocity += Vector3(side.x, 0.0, side.z) * 14.0
		if main_ref != null:
			main_ref.play_sfx("claw")
		return
	# Headshot-only instant lethality: limb/foot/leg hits deal reduced 0.45x damage so enemies stumble instead of insta-dying!
	var is_leg_hit := false
	if enemy_type != "drone" and hit_pos != Vector3.ZERO:
		is_leg_hit = (hit_pos.y - global_position.y) < 0.85
	var eff_amount := amount if is_headshot else (amount * 0.45 if is_leg_hit else amount)
	last_hit_amount = amount
	hp -= eff_amount
	# GHOUL-Engine zone reactions: arm clutch vs leg limp!
	if enemy_type != "drone" and enemy_type != "support_drone" and hit_pos != Vector3.ZERO:
		var rel_y: float = hit_pos.y - global_position.y
		var rel_local: Vector3 = global_transform.basis.inverse() * (hit_pos - global_position)
		if is_leg_hit:
			leg_limp_timer = maxf(leg_limp_timer, 4.0)
			leg_limp_side = -1.0 if rel_local.x < 0.0 else 1.0
		elif rel_y > 0.92 and rel_y < 1.58 and absf(rel_local.x) > 0.16:
			arm_clutch_timer = maxf(arm_clutch_timer, 1.8)
			arm_clutch_side = -1.0 if rel_local.x < 0.0 else 1.0
			fire_timer = maxf(fire_timer, 0.85) # Briefly stops shooting to clutch wounded arm!
	hit_flash = 0.0 # Roadmap 1.2: disabled white emissive hit-flash!
	hit_overlay_timer = 0.24 # Crisp procedural directional upper-body flinch (no stiff full-body clip pop!)
	hit_overlay_side = 1.0 if randf() > 0.5 else -1.0
	if not dying and hp > 0.0 and cached_skel != null and enemy_type != "drone" and enemy_type != "support_drone":
		# Directional procedural flinch driven by exact bullet direction (keeps legs/running/aiming natural!)
		var loc_hit_dir: Vector3 = global_transform.basis.inverse() * (hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector3.BACK)
		var f_bone := "mixamorig_Head" if is_headshot else "mixamorig_Spine2"
		var f_idx := cached_skel.find_bone(f_bone)
		if f_idx >= 0:
			hit_recoil_skel = cached_skel
			hit_recoil_bone = f_bone
			hit_recoil_base = cached_skel.get_bone_pose_rotation(f_idx)
			var f_pitch := clampf(-loc_hit_dir.z * (0.48 if is_headshot else 0.34), -0.45, 0.45)
			var f_roll := clampf(loc_hit_dir.x * 0.32, -0.32, 0.32)
			hit_recoil_euler = Vector3(f_pitch, f_roll * 0.65, f_roll)
			hit_recoil_timer = 0.22
	squash_y = 0.90 # Subtle impact compression (was 0.82 which ballooned waist!)
	fire_timer = maxf(fire_timer, 0.30) # Crisp 0.30s shooting pause on hit!
	if not dying:
		ai_fsm_state = "STAGGER"
	cond_heavy_damage = true
	stun_timer = max(stun_timer, 0.32 if is_headshot else 0.26)
	# Realistic hit stagger flinch backward along shot direction (extra strong for Nailgun, zero for Fire!)
	var is_fire := (last_hit_kind == "fire")
	if not is_fire and hit_pos != Vector3.ZERO and enemy_type != "drone" and enemy_type != "support_drone":
		if last_hit_kind == "nail":
			_attach_bolt_on(hit_pos, hit_dir) # Ghoul-II stuck nail/knife bolt-on!
		else:
			_add_bullet_wound(hit_pos, hit_dir)
	if enemy_type != "drone" and not is_fire:
		var back := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else ((global_position - player_ref.global_position).normalized() if player_ref != null else Vector3.ZERO)
		var kb := (16.0 if last_hit_kind == "nail" else (5.5 if is_headshot else 3.2)) * (monster_kb_resist if enemy_type == "monster_rusher" else 1.0)
		velocity += Vector3(back.x, 0, back.z) * kb

	# Limb dismemberment:
	# - Accumulates full unscaled weapon damage per limb (limb_damage):
	#   hands/feet/toes >= 20, forearms/shins >= 30, upper arms/shoulders/thighs >= 40!
	# - Also severs on kill (hp <= 0.0), headshot, or Nailgun ("nail").
	if enemy_type != "drone" and rig_root != null and (hp <= 0.0 or is_headshot or is_leg_hit or last_hit_kind == "nail" or amount >= 15.0):
		var dskel := _find_skeleton(rig_root)
		if dskel != null:
			if is_headshot and (hp <= 0.0 or amount >= 110.0):
				_sever_limb("head", "mixamorig_Head", hit_pos, hit_dir, Vector3(0.28, 0.28, 0.28), "HEAD OFF!")
			else:
				var candidates := [
					# Neck (never scale down Hips/Spine/Chest root bones so the enemy body never vanishes!)
					["neck", "mixamorig_Neck", Vector3(0.16, 0.16, 0.16), "NECK SEVERED!", 0.36],
					# Shoulders
					["left_shoulder", "mixamorig_LeftShoulder", Vector3(0.18, 0.18, 0.18), "LEFT SHOULDER OFF!", 0.42],
					["right_shoulder", "mixamorig_RightShoulder", Vector3(0.18, 0.18, 0.18), "RIGHT SHOULDER OFF!", 0.42],
					# Hands (distal)
					["left_hand", "mixamorig_LeftHand", Vector3(0.11, 0.14, 0.08), "LEFT HAND OFF!", 0.40],
					["right_hand", "mixamorig_RightHand", Vector3(0.11, 0.14, 0.08), "RIGHT HAND OFF!", 0.40],
					# Forearms (mid)
					["left_forearm", "mixamorig_LeftForeArm", Vector3(0.13, 0.34, 0.13), "LEFT FOREARM OFF!", 0.44],
					["right_forearm", "mixamorig_RightForeArm", Vector3(0.13, 0.34, 0.13), "RIGHT FOREARM OFF!", 0.44],
					# Upper arms (proximal)
					["left_arm", "mixamorig_LeftArm", Vector3(0.16, 0.42, 0.16), "LEFT ARM OFF!", 0.50],
					["right_arm", "mixamorig_RightArm", Vector3(0.16, 0.42, 0.16), "RIGHT ARM OFF!", 0.50],
					# Toes (distal)
					["left_toes", "mixamorig_LeftToeBase", Vector3(0.12, 0.08, 0.14), "LEFT TOES OFF!", 0.36],
					["right_toes", "mixamorig_RightToeBase", Vector3(0.12, 0.08, 0.14), "RIGHT TOES OFF!", 0.36],
					# Feet (distal)
					["left_foot", "mixamorig_LeftFoot", Vector3(0.14, 0.12, 0.26), "LEFT FOOT OFF!", 0.44],
					["right_foot", "mixamorig_RightFoot", Vector3(0.14, 0.12, 0.26), "RIGHT FOOT OFF!", 0.44],
					# Shins / Lower legs (mid)
					["left_shin", "mixamorig_LeftLeg", Vector3(0.16, 0.42, 0.16), "LEFT SHIN OFF!", 0.50],
					["right_shin", "mixamorig_RightLeg", Vector3(0.16, 0.42, 0.16), "RIGHT SHIN OFF!", 0.50],
					# Thighs / Upper legs (proximal)
					["left_leg", "mixamorig_LeftUpLeg", Vector3(0.20, 0.48, 0.20), "LEFT THIGH OFF!", 0.58],
					["right_leg", "mixamorig_RightUpLeg", Vector3(0.20, 0.48, 0.20), "RIGHT THIGH OFF!", 0.58],
				]
				# Sort intact bones by distance to hit_pos!
				var scored: Array = []
				var force_any := (hp <= 0.0) # Guaranteed dismemberment on EVERY kill (no strict cutoff!)
				for c in candidates:
					if is_headshot and c[0] == "neck":
						continue # Non-lethal headshot must never insta-kill via neck sever while leaving head attached!
					if severed_limbs.has(c[0]):
						continue
					var bi := dskel.find_bone(c[1])
					if bi < 0:
						continue
					var bworld: Vector3 = dskel.to_global(dskel.get_bone_global_pose(bi).origin)
					var dist: float = hit_pos.distance_to(bworld)
					if force_any or dist < float(c[4]):
						scored.append([dist, c])
				scored.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
				# Strictly 1 bone severed per shot for ALL weapons (prevents multi-bone chain instakills!)
				var is_nail_like := (last_hit_kind == "nail")
				var max_severs: int = 1
				if is_nail_like:
					# Nailgun only severs if the nail actually hit close to that bone (< 0.45m)
					scored = scored.filter(func(entry): return float(entry[0]) < 0.45)
				var severed_now := 0
				for entry in scored:
					if severed_now >= max_severs:
						break
					var chosen: Array = entry[1]
					var lk := String(chosen[0])
					# Per-limb damage threshold: 20 hands/feet/toes, 30 forearms/shins, 40 upper arms/shoulders/thighs
					var req_dmg: float = 20.0 if (lk.find("hand") >= 0 or lk.find("foot") >= 0 or lk.find("toes") >= 0) else (30.0 if (lk.find("forearm") >= 0 or lk.find("shin") >= 0) else (40.0 if (lk.find("arm") >= 0 or lk.find("shoulder") >= 0 or lk.find("leg") >= 0) else 25.0))
					var acc_dmg: float = float(limb_damage.get(lk, 0.0)) + amount
					limb_damage[lk] = acc_dmg
					if hp > 0.0 and not is_nail_like and acc_dmg < req_dmg:
						continue
					_sever_limb(chosen[0], chosen[1], hit_pos, hit_dir, chosen[2], chosen[3])
					severed_now += 1
					if lk.find("leg") >= 0 or lk.find("shin") >= 0 or lk.find("foot") >= 0 or lk.find("toes") >= 0:
						is_leg_hit = true

	if is_leg_hit and enemy_type != "drone":
		# Keep upper body steady (NO stumble rotation / tilt on leg/foot hits!)
		stun_timer = maxf(stun_timer, 0.28)
		if main_ref != null and hp > 0.0:
			main_ref.show_banner("LEG HIT!", Color(0.98, 0.72, 0.18))

	if hp > 0.0 and enemy_type != "drone" and rig_root != null:
		# Subtle push-back only (no upper-body hit_chest/knockback clip whipping the head out of crosshair!)
		if not is_headshot and not is_leg_hit:
			var push_dir := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else ((global_position - player_ref.global_position).normalized() if player_ref != null else Vector3.ZERO)
			velocity += Vector3(push_dir.x, 0.0, push_dir.z) * 1.8
		var hskel := _find_skeleton(rig_root)
		if hskel != null and (is_headshot or is_leg_hit):
			var lhit := to_local(hit_pos) if hit_pos != Vector3.ZERO else Vector3(0, 1.3, 0)
			var bname := "mixamorig_Head" if is_headshot else ("mixamorig_LeftUpLeg" if lhit.x < 0.0 else "mixamorig_RightUpLeg")
			var bidx := hskel.find_bone(bname)
			if bidx >= 0:
				hit_recoil_skel = hskel
				hit_recoil_bone = bname
				hit_recoil_base = hskel.get_bone_pose_rotation(bidx)
				hit_recoil_euler = Vector3(-0.35 if is_headshot else 0.72, randf_range(-0.14, 0.14), randf_range(-0.12, 0.12))
				hit_recoil_timer = 0.28 if is_leg_hit else 0.18

	if hp_fill != null:
		var pct: float = clampf(hp / max_hp, 0.0, 1.0)
		hp_fill.scale.x = maxf(0.01, pct)
		hp_fill.position.x = -(1.0 - pct) * 0.61 # Drain smoothly from right to left (half of 1.22 width)
		var bar_col := Color(0.95, 0.18, 0.18).lerp(Color(0.98, 0.80, 0.12), clampf(pct * 2.0, 0.0, 1.0)) if pct < 0.5 else Color(0.98, 0.80, 0.12).lerp(Color(0.20, 0.88, 0.36), clampf((pct - 0.5) * 2.0, 0.0, 1.0))
		hp_mat.albedo_color = bar_col

	var burst_pos := hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0, 1.3, 0)
	if main_ref != null and not is_fire:
		main_ref.on_enemy_hit(self, amount, is_headshot, burst_pos, hit_dir)
	elif main_ref != null and is_fire and main_ref.hud != null:
		main_ref.hud.flash_hitmarker(false)

	if hp <= 0.0:
		# 5. Kamikaze explodes on death -> chain reaction in its squad!
		if enemy_type == "kamikaze" and not kamikaze_exploded:
			kamikaze_exploded = true
			if main_ref != null:
				main_ref.trigger_explosion(global_position + Vector3(0.0, 1.0, 0.0), 7.2, 180.0, "KAMIKAZE CHAIN REACTION!")
		# 9. Dramatic Last-Stand Dying Shot (John Woo Bullet-Time reaction!)
		elif not is_headshot and enemy_type in ["trooper", "heavy", "super_heavy", "shotgun_flanker"] and randf() < 0.30 and main_ref != null and player_ref != null:
			var d_pos := global_position + Vector3(0.0, 1.3, 0.0)
			var d_dir := (player_ref.global_position + Vector3(0.0, 1.2, 0.0) - d_pos + Vector3(randf_range(-1.8, 1.8), randf_range(-0.6, 0.8), randf_range(-1.8, 1.8))).normalized()
			main_ref.spawn_bullet(d_pos, d_dir, false, 7.0 * dmg_mult, 68.0, 4.5)
			main_ref.play_sfx_at("shoot", d_pos)
		# 7. Drop glowing weapon pickup for nearby allies to grab!
		if main_ref != null and enemy_type in ["trooper", "heavy", "shotgun_flanker"] and randf() < 0.38 and main_ref.has_method("spawn_weapon_drop"):
			main_ref.spawn_weapon_drop(global_position + Vector3(0.0, 0.4, 0.0))
		dying = true
		ai_fsm_state = "DEAD"
		collision_layer = 0
		collision_mask = 0
		if hp_bar_root != null:
			hp_bar_root.visible = false
		if main_ref != null and main_ref.squad != null:
			main_ref.squad.release_all(get_instance_id())
		_spawn_ragdoll(burst_pos, hit_dir, is_headshot)
		if main_ref != null:
			main_ref.on_enemy_killed(self, is_headshot)

func _attach_gore_cap(skel: Skeleton3D, severed_bidx: int, cap_r: float) -> void:
	var parent_bidx := skel.get_bone_parent(severed_bidx)
	if parent_bidx < 0:
		return
	if _gore_cap_mesh == null:
		_gore_cap_mesh = SphereMesh.new()
		_gore_cap_mesh.radius = 1.0
		_gore_cap_mesh.height = 1.4
		_gore_cap_mesh.radial_segments = 10
		_gore_cap_mesh.rings = 6
		_gore_cap_mat = StandardMaterial3D.new()
		_gore_cap_mat.albedo_color = Color(0.28, 0.02, 0.02) # Wet dark crimson stump cap
		_gore_cap_mat.roughness = 0.25
		_gore_cap_mat.emission_enabled = true
		_gore_cap_mat.emission = Color(0.22, 0.01, 0.01)
		_gore_cap_mat.emission_energy_multiplier = 0.55
	var ba := BoneAttachment3D.new()
	ba.bone_idx = parent_bidx
	skel.add_child(ba)
	var cap := MeshInstance3D.new()
	cap.mesh = _gore_cap_mesh
	cap.material_override = _gore_cap_mat
	cap.scale = Vector3.ONE * cap_r
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var p_xf: Transform3D = skel.get_bone_global_pose(parent_bidx)
	var c_pos: Vector3 = skel.get_bone_global_pose(severed_bidx).origin
	cap.position = p_xf.affine_inverse() * c_pos
	ba.add_child(cap)

func _attach_bolt_on(hit_pos: Vector3, hit_dir: Vector3) -> void:
	if rig_root == null or not is_instance_valid(rig_root):
		return
	var skel := _find_skeleton(rig_root)
	if skel == null:
		return
	var best_idx := -1
	var best_d := 9999.0
	for bi in range(skel.get_bone_count()):
		var bname := skel.get_bone_name(bi)
		if bname.contains("HandThumb") or bname.contains("HandIndex") or bname.contains("HandMiddle") or bname.contains("HandRing") or bname.contains("HandPinky"):
			continue
		var bw: Vector3 = (skel.global_transform * skel.get_bone_global_pose(bi)).origin
		var d: float = bw.distance_to(hit_pos)
		if d < best_d:
			best_d = d
			best_idx = bi
	if best_idx < 0:
		return
	if _bolt_mesh == null:
		_bolt_mesh = CylinderMesh.new()
		_bolt_mesh.top_radius = 0.012
		_bolt_mesh.bottom_radius = 0.022
		_bolt_mesh.height = 0.44
		_bolt_mesh.radial_segments = 8
		_bolt_mat = StandardMaterial3D.new()
		_bolt_mat.albedo_color = Color(0.84, 0.88, 0.92) # Gleaming steel nail/knife spike
		_bolt_mat.metallic = 0.92
		_bolt_mat.roughness = 0.20
	if _bolt_ons.size() >= 6:
		var old_b = _bolt_ons.pop_front()
		if is_instance_valid(old_b):
			old_b.queue_free()
	var ba := BoneAttachment3D.new()
	ba.bone_idx = best_idx
	skel.add_child(ba)
	var mi := MeshInstance3D.new()
	mi.mesh = _bolt_mesh
	mi.material_override = _bolt_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ba.add_child(mi)
	var b_xf: Transform3D = skel.global_transform * skel.get_bone_global_pose(best_idx)
	var w_dir: Vector3 = hit_dir.normalized() if hit_dir.length_squared() > 0.001 else Vector3.FORWARD
	var w_pos := hit_pos - w_dir * 0.14 # Leaves shaft visibly protruding out of armor!
	mi.position = b_xf.affine_inverse() * w_pos
	var loc_dir: Vector3 = (b_xf.basis.inverse() * w_dir).normalized()
	if absf(loc_dir.dot(Vector3.UP)) < 0.96:
		var x_ax := loc_dir.cross(Vector3.UP).normalized()
		var z_ax := x_ax.cross(loc_dir).normalized()
		mi.basis = Basis(x_ax, loc_dir, z_ax).orthonormalized()
	_bolt_ons.append(ba)

func _add_bullet_wound(hit_pos: Vector3, hit_dir: Vector3) -> void:
	if rig_root == null or not is_instance_valid(rig_root):
		return
	var skel := _find_skeleton(rig_root)
	if skel == null:
		return
	var best_idx := -1
	var best_d := 9999.0
	for bi in range(skel.get_bone_count()):
		var bname := skel.get_bone_name(bi)
		if bname.contains("HandThumb") or bname.contains("HandIndex") or bname.contains("HandMiddle") or bname.contains("HandRing") or bname.contains("HandPinky"):
			continue
		var b_world: Vector3 = (skel.global_transform * skel.get_bone_global_pose(bi)).origin
		var d: float = b_world.distance_to(hit_pos)
		if d < best_d:
			best_d = d
			best_idx = bi
	if best_idx < 0:
		return

	if _wound_mesh == null:
		_wound_mesh = CylinderMesh.new()
		_wound_mesh.top_radius = 0.055
		_wound_mesh.bottom_radius = 0.068
		_wound_mesh.height = 0.014
		_wound_mesh.radial_segments = 10
		_wound_mat = StandardMaterial3D.new()
		_wound_mat.albedo_color = Color(0.16, 0.015, 0.015) # Deep dark crimson bullet wound
		_wound_mat.roughness = 0.35
		_wound_mat.emission_enabled = true
		_wound_mat.emission = Color(0.28, 0.01, 0.01)
		_wound_mat.emission_energy_multiplier = 0.65

	# Enforce crisp cap of 8 bullet holes per enemy!
	if _bullet_wounds.size() >= 8:
		var old_w = _bullet_wounds.pop_front()
		if is_instance_valid(old_w):
			old_w.queue_free()

	var ba := BoneAttachment3D.new()
	ba.bone_idx = best_idx
	skel.add_child(ba)

	var mi := MeshInstance3D.new()
	mi.mesh = _wound_mesh
	mi.material_override = _wound_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ba.add_child(mi)

	var face_n: Vector3 = -hit_dir.normalized() if hit_dir.length_squared() > 0.001 else Vector3.BACK
	var bone_xf: Transform3D = skel.global_transform * skel.get_bone_global_pose(best_idx)
	var world_pos := hit_pos + face_n * 0.025 # Slight outward offset to prevent Z-fighting
	mi.position = bone_xf.affine_inverse() * world_pos
	# Orient flat cylinder cap facing back toward the shooter
	var local_n: Vector3 = (bone_xf.basis.inverse() * face_n).normalized()
	if absf(local_n.dot(Vector3.UP)) < 0.96:
		var x_ax := local_n.cross(Vector3.UP).normalized()
		var z_ax := x_ax.cross(local_n).normalized()
		mi.basis = Basis(x_ax, local_n, z_ax).orthonormalized()
	_bullet_wounds.append(ba)

func _sever_limb(limb_key: String, bone_name: String, hit_pos: Vector3, hit_dir: Vector3, chunk_size: Vector3, label: String) -> void:
	if severed_limbs.has(limb_key) or rig_root == null:
		return
	var skel := _find_skeleton(rig_root)
	if skel == null:
		return
	var bidx := skel.find_bone(bone_name)
	if bidx < 0:
		return
	# Store bone index in severed_limbs so AnimationPlayer can never regrow a shot-off limb!
	severed_limbs[limb_key] = bidx
	skel.set_bone_pose_scale(bidx, Vector3.ONE * 0.001)
	if main_ref != null:
		main_ref.play_sfx_at("dismember", hit_pos if hit_pos != Vector3.ZERO else global_position, -2.0, 28.0)
		main_ref.play_sfx_at("hit", hit_pos if hit_pos != Vector3.ZERO else global_position, -6.0, 24.0)
	if limb_key == "head" and head_node != null:
		head_node.visible = false
	# Ghoul-II Gore Stump Cap attached to the parent bone at the exact severed joint!
	_attach_gore_cap(skel, bidx, 0.13 if limb_key == "head" else 0.09)
	# Instant death on headshot, fatal core sever (hips/spine/chest/neck), or losing BOTH legs/feet (no limbless living torsos!)
	if limb_key == "head" or limb_key in ["hips", "spine", "chest", "upper_chest", "neck"]:
		hp = 0.0
	var left_leg_gone := severed_limbs.has("left_leg") or severed_limbs.has("left_shin") or severed_limbs.has("left_foot")
	var right_leg_gone := severed_limbs.has("right_leg") or severed_limbs.has("right_shin") or severed_limbs.has("right_foot")
	if left_leg_gone and right_leg_gone:
		hp = 0.0

	# Heavy-weapon headshots trigger the organic arterial blood fountain (no cheap red SphereMesh balls!)
	var in_hs_cam: bool = (main_ref != null and "bullet_cam_active" in main_ref and bool(main_ref.bullet_cam_active))
	if limb_key == "head" and last_hit_amount >= 65.0 and not in_hs_cam:
		var h_origin := hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0, 1.65, 0)
		if main_ref != null:
			var idir_e := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector3.UP
			main_ref.spawn_blood_spray(h_origin, true, idir_e)
			main_ref.show_banner("HEAD EXPLODED!", Color(1.0, 0.16, 0.16))
		return

	# Roadmap 1.5: On custom Killer/Monster skins, never spawn mismatched Soldier.glb helmet/limb meshes!
	# For Killer headshots, spawn their OWN extracted masked head mesh (assets/models/heads/<skin>_head.res)!
	var custom_head_path := ""
	if custom_model_path != "" and limb_key == "head":
		var stem := custom_model_path.get_file().get_basename().to_lower()
		var cand := "res://assets/models/heads/%s_head.res" % stem
		if ResourceLoader.exists(cand):
			custom_head_path = cand
	if custom_model_path != "" and custom_head_path == "":
		if main_ref != null:
			var idir_c := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector3.UP
			main_ref.spawn_blood_spray(hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0, 1.3, 0), limb_key == "head", idir_c)
			main_ref.show_banner(label, Color(0.98, 0.28, 0.22))
		return

	# Spawn flying physics severed limb chunk (Jolt Physics!)
	var rb := RigidBody3D.new()
	rb.collision_layer = 8 # Shootable severed limb chunk!
	rb.collision_mask = 1
	rb.mass = 0.55
	rb.gravity_scale = 2.0 # Crisp realistic drop — never floats!
	rb.sleeping = false
	rb.freeze = false
	rb.linear_damp = 0.25
	rb.angular_damp = 0.45
	rb.position = hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0, 1.3, 0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = chunk_size
	cs.shape = bs
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var cmat := StandardMaterial3D.new()
	if limb_key == "head":
		# Real extracted head mesh (Killer's own masked head OR Soldier.glb head!)
		var head_res: Mesh = load(custom_head_path if custom_head_path != "" else "res://assets/models/soldier_head.res")
		if head_res != null:
			mi.mesh = head_res
			if custom_head_path != "":
				mi.scale = Vector3.ONE * (1.5 if enemy_type == "assault_giant" else (1.38 if enemy_type == "super_heavy" else (1.18 if enemy_type == "heavy" else 1.0)))
			else:
				mi.scale = Vector3.ONE * (1.5 if enemy_type == "assault_giant" else (1.38 if enemy_type == "super_heavy" else (1.18 if enemy_type == "heavy" else 1.0)))
	else:
		# Real extracted Soldier.glb limb meshes (original UVs & armor textures — zero fake capsule sausages!)
		var mapped_key := limb_key
		if mapped_key == "left_shoulder": mapped_key = "left_arm"
		elif mapped_key == "right_shoulder": mapped_key = "right_arm"
		elif mapped_key == "left_toes": mapped_key = "left_foot"
		elif mapped_key == "right_toes": mapped_key = "right_foot"
		var limb_path := "res://assets/models/limbs/soldier_%s.res" % mapped_key
		var limb_res: Mesh = load(limb_path) if ResourceLoader.exists(limb_path) else null
		if limb_res == null:
			rb.queue_free()
			return
		mi.mesh = limb_res
		mi.scale = Vector3.ONE * (1.5 if enemy_type == "assault_giant" else (1.38 if enemy_type == "super_heavy" else (1.18 if enemy_type == "heavy" else 1.0)))
	rb.add_child(mi)
	if last_hit_kind == "knife":
		# Real 3D tactical throwing knife stays embedded in the severed head or limb and flies with it!
		var stuck_k := Projectile.build_tactical_knife()
		stuck_k.scale = Vector3.ONE * 1.35
		var kdir := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector3.FORWARD
		stuck_k.transform = Transform3D(Basis.looking_at(kdir, Vector3.UP), -kdir * 0.14)
		rb.add_child(stuck_k)
	get_parent().add_child(rb)
	var idir := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)).normalized()
	if limb_key == "head" and in_hs_cam:
		# Cinematic Headshot-Cam launch: real extracted head rockets straight along shot direction!
		rb.apply_central_impulse(idir * 19.0 + Vector3(0.0, 2.2, 0.0))
		rb.angular_velocity = idir.cross(Vector3.UP) * 3.2 + Vector3(randf_range(-0.8, 0.8), randf_range(-1.0, 1.0), randf_range(-0.8, 0.8))
	elif last_hit_kind == "nail":
		# Nailgun: severed limb flies cleanly straight along exact projectile direction (no explosion scatter!)
		rb.apply_central_impulse(idir * 18.0)
		rb.angular_velocity = idir.cross(Vector3.UP) * 6.0
	else:
		rb.apply_central_impulse((idir + Vector3(randf_range(-0.35, 0.35), 0.55, randf_range(-0.35, 0.35))).normalized() * 10.5)
		rb.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))

	if main_ref != null:
		main_ref.register_ragdoll(rb)
		main_ref.spawn_blood_spray(rb.position, true, idir)
		main_ref.show_banner(label, Color(0.98, 0.28, 0.22))

func sever_post_mortem(hit_pos: Vector3, hit_dir: Vector3, amount: float = 40.0) -> void:
	# Allows shooting falling/dead ragdolls (Layer 8) to sever remaining arms, legs, or head!
	if enemy_type == "drone" or rig_root == null or not is_instance_valid(rig_root):
		return
	var dskel := _find_skeleton(rig_root)
	if dskel == null:
		return
	var pm_candidates := [
		["head", "mixamorig_Head", Vector3(0.28, 0.28, 0.28), "HEAD OFF!"],
		["left_hand", "mixamorig_LeftHand", Vector3(0.11, 0.14, 0.08), "LEFT HAND OFF!"],
		["right_hand", "mixamorig_RightHand", Vector3(0.11, 0.14, 0.08), "RIGHT HAND OFF!"],
		["left_forearm", "mixamorig_LeftForeArm", Vector3(0.13, 0.34, 0.13), "LEFT FOREARM OFF!"],
		["right_forearm", "mixamorig_RightForeArm", Vector3(0.13, 0.34, 0.13), "RIGHT FOREARM OFF!"],
		["left_arm", "mixamorig_LeftArm", Vector3(0.16, 0.42, 0.16), "LEFT ARM OFF!"],
		["right_arm", "mixamorig_RightArm", Vector3(0.16, 0.42, 0.16), "RIGHT ARM OFF!"],
		["left_foot", "mixamorig_LeftFoot", Vector3(0.14, 0.12, 0.26), "LEFT FOOT OFF!"],
		["right_foot", "mixamorig_RightFoot", Vector3(0.14, 0.12, 0.26), "RIGHT FOOT OFF!"],
		["left_shin", "mixamorig_LeftLeg", Vector3(0.16, 0.42, 0.16), "LEFT SHIN OFF!"],
		["right_shin", "mixamorig_RightLeg", Vector3(0.16, 0.42, 0.16), "RIGHT SHIN OFF!"],
		["left_leg", "mixamorig_LeftUpLeg", Vector3(0.20, 0.48, 0.20), "LEFT THIGH OFF!"],
		["right_leg", "mixamorig_RightUpLeg", Vector3(0.20, 0.48, 0.20), "RIGHT THIGH OFF!"],
	]
	var best_c: Array = []
	var best_d := 1e9
	for c in pm_candidates:
		if severed_limbs.has(c[0]):
			continue
		var bi := dskel.find_bone(c[1])
		if bi < 0:
			continue
		var bworld: Vector3 = dskel.to_global(dskel.get_bone_global_pose(bi).origin)
		var dist: float = hit_pos.distance_to(bworld)
		if dist < best_d:
			best_d = dist
			best_c = c
	if not best_c.is_empty():
		_sever_limb(best_c[0], best_c[1], hit_pos, hit_dir, best_c[2], best_c[3])
		if amount >= 100.0:
			# Bonus extra limb on massive post-mortem hit!
			for c2 in pm_candidates:
				if not severed_limbs.has(c2[0]):
					_sever_limb(c2[0], c2[1], hit_pos, hit_dir, c2[2], c2[3])
					break

func gib_into_pieces(blast_pos: Vector3) -> void:
	if dying or enemy_type == "drone" or enemy_type == "support_drone":
		return
	if custom_model_path != "":
		# Roadmap 1.5: Custom Killer/Monster skins use their own articulated ragdoll instead of Soldier.glb limbs!
		last_hit_kind = "explosion"
		take_damage(9999.0, false, global_position + Vector3(0, 1.0, 0), (global_position - blast_pos).normalized())
		return
	dying = true
	hp = 0.0
	ai_fsm_state = "DEAD"
	collision_layer = 0
	collision_mask = 0
	if anim_player != null:
		anim_player.stop()
	if enemy_weapon_node != null and is_instance_valid(enemy_weapon_node):
		enemy_weapon_node.queue_free()
		enemy_weapon_node = null
	if enemy_shield_mesh != null and is_instance_valid(enemy_shield_mesh):
		enemy_shield_mesh.queue_free()
		enemy_shield_mesh = null
	if hp_bar_root != null:
		hp_bar_root.visible = false
	if main_ref != null and main_ref.squad != null:
		main_ref.squad.release_all(get_instance_id())
	if rig_root != null:
		rig_root.visible = false

	var origin := global_position + Vector3(0.0, 1.0, 0.0)
	var sc_mult := 1.5 if enemy_type == "assault_giant" else (1.38 if enemy_type == "super_heavy" else (1.18 if enemy_type == "heavy" else 1.0))
	var piece_paths := [
		["res://assets/models/soldier_head.res", 1.65, 0.35],
		["res://assets/models/limbs/soldier_left_arm.res", 1.35, 0.45],
		["res://assets/models/limbs/soldier_right_arm.res", 1.35, 0.45],
		["res://assets/models/limbs/soldier_left_forearm.res", 1.15, 0.55],
		["res://assets/models/limbs/soldier_right_forearm.res", 1.15, 0.55],
		["res://assets/models/limbs/soldier_left_leg.res", 0.78, 0.50],
		["res://assets/models/limbs/soldier_right_leg.res", 0.78, 0.50],
		["res://assets/models/limbs/soldier_left_shin.res", 0.42, 0.48],
		["res://assets/models/limbs/soldier_right_shin.res", 0.42, 0.48],
		["res://assets/models/limbs/soldier_left_foot.res", 0.14, 0.45],
		["res://assets/models/limbs/soldier_right_foot.res", 0.14, 0.45],
	]
	for pp in piece_paths:
		var path: String = str(pp[0])
		if not ResourceLoader.exists(path):
			continue
		var m: Mesh = load(path)
		if m == null:
			continue
		var rb := RigidBody3D.new()
		rb.collision_layer = 8
		rb.collision_mask = 1
		rb.mass = float(pp[2])
		rb.gravity_scale = 1.4 # Heavy, readable collapse (was 2.0)
		rb.linear_damp = 0.95
		rb.angular_damp = 1.85
		rb.position = global_position + Vector3(randf_range(-0.22, 0.22), float(pp[1]) * sc_mult, randf_range(-0.22, 0.22))
		var cs := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.12 * sc_mult
		cs.shape = sph
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.scale = Vector3.ONE * sc_mult
		rb.add_child(mi)
		get_parent().add_child(rb)
		var burst_dir := (rb.position - blast_pos).normalized()
		if burst_dir.length_squared() < 0.01:
			burst_dir = Vector3(randf_range(-1.0, 1.0), 0.6, randf_range(-1.0, 1.0)).normalized()
		burst_dir = (burst_dir + Vector3(randf_range(-0.35, 0.35), randf_range(0.18, 0.48), randf_range(-0.35, 0.35))).normalized()
		rb.apply_central_impulse(burst_dir * randf_range(1.6, 3.2)) # Slow, heavy break-apart (was 8.5..16.5)
		rb.angular_velocity = Vector3(randf_range(-2.2, 2.2), randf_range(-2.2, 2.2), randf_range(-2.2, 2.2))
		if main_ref != null:
			main_ref.register_ragdoll(rb)

	if main_ref != null:
		main_ref.spawn_blood_spray(origin, true, Vector3.UP)
		main_ref.spawn_blood_splatter(global_position, true, Vector3.ZERO)
		main_ref.on_enemy_killed(self, true)
	queue_free()

func _spawn_ragdoll(hit_pos: Vector3, hit_dir: Vector3 = Vector3.ZERO, is_headshot: bool = false) -> void:
	if anim_player != null:
		anim_player.stop()
	# Despawn riot shield & enemy weapon immediately on death (zero floating weapons!)
	if enemy_weapon_node != null and is_instance_valid(enemy_weapon_node):
		enemy_weapon_node.queue_free()
		enemy_weapon_node = null
	if enemy_shield_mesh != null and is_instance_valid(enemy_shield_mesh):
		enemy_shield_mesh.queue_free()
		enemy_shield_mesh = null
	# Immediately clear hit_flash & emission so dead corpses/limbs never freeze in bright white/pink glow!
	hit_flash = 0.0
	if body_mat != null:
		body_mat.emission_energy_multiplier = 0.0
	for em in enemy_mats:
		em.emission_energy_multiplier = 0.0

	var is_nail := (last_hit_kind == "nail")
	var is_fire := (last_hit_kind == "fire")
	var is_explosion := (last_hit_kind == "explosion")
	var impulse_dir := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector3.ZERO
	if impulse_dir == Vector3.ZERO:
		if player_ref != null:
			impulse_dir = (global_position - player_ref.global_position).normalized()
		else:
			impulse_dir = Vector3(randf_range(-1, 1), 0.25, randf_range(-1, 1)).normalized()

	# Use the 1:1 world-scale Jolt articulated ragdoll for all humanoid deaths (except Nailgun wall-pinning)!
	var skel_art := _find_skeleton(rig_root)
	if skel_art != null and not is_nail and enemy_type != "drone" and enemy_type != "support_drone":
		if not is_fire and hit_pos != Vector3.ZERO:
			_add_bullet_wound(hit_pos, hit_dir)
		last_hit_kind = "bullet"
		for lk in severed_limbs.keys():
			skel_art.set_bone_pose_scale(int(severed_limbs[lk]), Vector3.ONE * 0.001)
		if is_headshot:
			var hidx_a := skel_art.find_bone("mixamorig_Head")
			if hidx_a >= 0:
				skel_art.set_bone_pose_scale(hidx_a, Vector3.ONE * 0.001)
			if head_node != null:
				head_node.visible = false

		var world_p := get_parent()
		var saved_rig_xform := rig_root.global_transform
		var old_p := rig_root.get_parent()
		if old_p != null:
			old_p.remove_child(rig_root)

		var RagdollRigScript: GDScript = load("res://scripts/SoldierRagdollBuilder.gd")
		var rrig: Node3D = RagdollRigScript.new()
		world_p.add_child(rrig)
		rrig.add_child(rig_root)
		rig_root.global_transform = saved_rig_xform
		rrig.setup(skel_art, world_p, 8, 1) # Layer 8 = shootable dead ragdoll, Mask 1 = world floor & walls
		for lk in severed_limbs.keys():
			rrig.hidden_bones[int(severed_limbs[lk])] = true
		if is_headshot:
			var hidx_hid := skel_art.find_bone("mixamorig_Head")
			if hidx_hid >= 0:
				rrig.hidden_bones[hidx_hid] = true
		rrig.start_simulation()

		# Inherit live enemy velocity so running/moving foes collapse naturally from momentum!
		var carry_vel := Vector3(velocity.x, 0.0, velocity.z) * 0.55
		if carry_vel.length_squared() > 0.01:
			for bn in rrig.bodies.keys():
				var rb_v: RigidBody3D = rrig.bodies[bn]
				rb_v.linear_velocity = carry_vel

		# Pick exact hit bone & apply directional bullet/explosion impulse!
		if is_explosion:
			# Full radial blast wave across all 12 bones (scaled by distance from blast epicenter)!
			var blast_dir := (impulse_dir + Vector3(0.0, 0.52, 0.0)).normalized()
			var blast_scale := clampf(last_hit_amount / 180.0, 0.55, 1.35)
			for bn in rrig.bodies.keys():
				var rb_b: RigidBody3D = rrig.bodies[bn]
				var mass_scale := clampf(rb_b.mass / 7.5, 0.45, 1.65)
				rrig.apply_bone_impulse(str(bn), blast_dir * (24.0 * blast_scale * mass_scale))
		else:
			var target_bone := "mixamorig_Head" if is_headshot else "mixamorig_Spine2"
			if not is_headshot and hit_pos != Vector3.ZERO:
				var best_d := 999.0
				for bn in rrig.bodies.keys():
					var rb_c: RigidBody3D = rrig.bodies[bn]
					var dc := hit_pos.distance_to(rb_c.global_position)
					if dc < best_d:
						best_d = dc
						target_bone = str(bn)
			var imp_mag: float = 0.0 if is_fire else (26.0 if is_headshot else 30.0)
			if imp_mag > 0.0:
				rrig.apply_bone_impulse(target_bone, impulse_dir * imp_mag)
		if rrig.bodies.has("mixamorig_Hips"):
			ragdoll_rb = rrig.bodies["mixamorig_Hips"]
			for bn in rrig.bodies.keys():
				(rrig.bodies[bn] as RigidBody3D).set_meta("dismember_owner", self)
		if main_ref != null:
			main_ref.register_ragdoll(rrig)
		return

	# Transfer enemy mesh into a real physics RigidBody3D driven by the EXACT bullet impact point & direction!
	var rb := RigidBody3D.new()
	rb.collision_layer = 8 # Shootable ragdoll layer so bullets push & dismember dead bodies!
	rb.collision_mask = 1 # World floor, columns & walls
	rb.set_meta("dismember_owner", self)
	rb.mass = 2.4 if enemy_type == "super_heavy" else (1.8 if enemy_type == "heavy" else 1.2)
	rb.gravity_scale = 2.0 # Strong realistic gravity so dead bodies drop flat instead of floating!
	rb.sleeping = false
	rb.freeze = false
	rb.linear_damp = 0.20
	rb.angular_damp = 0.35
	if main_ref != null and "debris_phys" in main_ref and main_ref.debris_phys != null:
		rb.physics_material_override = main_ref.debris_phys
	rb.position = global_position + Vector3(0, 1.0, 0)
	var cs := CollisionShape3D.new()
	# Slight horizontal Capsule/Box shape settles flat on the floor instead of balancing upright!
	var box_sh := BoxShape3D.new()
	box_sh.size = Vector3(0.55, 0.38, 1.45)
	cs.shape = box_sh
	cs.position = Vector3(0, -0.35, 0)
	rb.add_child(cs)
	get_parent().add_child(rb)

	# Fallback impulse direction / flags (already computed above for articulated ragdoll path)
	var old_parent := rig_root.get_parent()
	if old_parent != null:
		old_parent.remove_child(rig_root)
	rig_root.position = Vector3(0, -0.95, 0)
	rb.add_child(rig_root)

	if not is_fire and hit_pos != Vector3.ZERO and enemy_type != "drone" and enemy_type != "support_drone":
		if last_hit_kind == "nail":
			_attach_bolt_on(hit_pos, hit_dir) # Ghoul-II stuck nail/knife bolt-on!
		else:
			_add_bullet_wound(hit_pos, hit_dir)
	last_hit_kind = "bullet"
	if is_fire:
		# Physically realistic fire death: enemy simply collapses/slumps where they stand (no explosion!)
		impulse_dir = Vector3(randf_range(-0.35, 0.35), -0.35, randf_range(-0.35, 0.35)).normalized()
	else:
		impulse_dir.y = clampf(impulse_dir.y + (0.08 if is_nail else (0.28 if is_headshot else 0.16)), -0.4, 0.75)
		impulse_dir = impulse_dir.normalized()

	var force := (0.9 if is_fire else (34.0 if is_nail else (14.5 if is_headshot else 9.5))) * (1.15 if enemy_type == "heavy" else 1.0)
	# Local offset from ragdoll center (e.g. high offset for headshot -> sharp backward snap; side hit -> spin!)
	var offset := (hit_pos - rb.position) if hit_pos != Vector3.ZERO else Vector3(0, 0.85 if is_headshot else 0.15, 0)
	offset = offset.limit_length(1.1)
	rb.apply_impulse(impulse_dir * force, offset)
	# Explicit rotational kick from lever-arm cross product so headshots snap back and side hits spin crisply
	# (also assign angular_velocity directly because freshly added RigidBody3D may not have computed inertia yet)
	var torque_axis := offset.cross(impulse_dir)
	if torque_axis.length_squared() > 0.001:
		var spin_strength := 1.1 if is_fire else (7.5 if is_headshot else (2.8 if is_nail else 4.2))
		rb.angular_velocity = torque_axis.normalized() * clampf(torque_axis.length() * spin_strength, 0.6 if is_fire else 2.0, 2.2 if is_fire else 12.0)

	# Nailgun Wall-Pinning helper: watches flying ragdoll & staples it to the first wall/pillar it hits!
	if is_nail:
		if shared_pin_script == null:
			shared_pin_script = GDScript.new()
			shared_pin_script.source_code = """
extends Node
var rb: RigidBody3D = null
var dir: Vector3 = Vector3(0, 0, -1)
var main_ref: Node = null
var life: float = 2.4
var pinned: bool = false
func _physics_process(delta: float) -> void:
	if pinned or rb == null or not is_instance_valid(rb):
		return
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var sp := rb.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(rb.global_position, rb.global_position + dir * 1.45)
	q.collision_mask = 1 # Walls & pillars
	var hit := sp.intersect_ray(q)
	if not hit.is_empty():
		var hnorm: Vector3 = hit[\"normal\"]
		if absf(hnorm.y) < 0.72: # Vertical wall or marble pillar!
			pinned = true
			rb.global_position = (hit[\"position\"] as Vector3) + hnorm * 0.38
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
			rb.freeze = true
			# Visual steel nail sticking into the wall
			var nail := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.018
			cyl.bottom_radius = 0.028
			cyl.height = 0.9
			nail.mesh = cyl
			nail.position = Vector3(0, 0.25, 0)
			var nmat := StandardMaterial3D.new()
			nmat.albedo_color = Color(0.86, 0.92, 0.98)
			nmat.metallic = 0.95
			nmat.roughness = 0.15
			nail.material_override = nmat
			rb.add_child(nail)
			if main_ref != null:
				main_ref.play_sfx(\"ricochet\")
				main_ref.show_banner(\"AN DIE WAND GETACKERT!\", Color(0.32, 0.94, 1.0))
"""
			shared_pin_script.reload()
		var pin_node: Node = shared_pin_script.new()
		pin_node.rb = rb
		pin_node.dir = impulse_dir
		pin_node.main_ref = main_ref
		rb.add_child(pin_node)

	# Articulated per-limb physics so individual arms, forearms, legs, shins, spine & head move independently!
	var skel := _find_skeleton(rig_root)
	if skel != null:
		for lk in severed_limbs.keys():
			skel.set_bone_pose_scale(int(severed_limbs[lk]), Vector3.ONE * 0.001)
		if is_headshot and enemy_type != "drone":
			var hidx := skel.find_bone("mixamorig_Head")
			if hidx >= 0:
				skel.set_bone_pose_scale(hidx, Vector3.ONE * 0.001)
			if head_node != null:
				head_node.visible = false
		var limb_ctrl_script: GDScript = load("res://scripts/RagdollLimbController.gd")
		var limb_ctrl: Node = limb_ctrl_script.new()
		rb.add_child(limb_ctrl)
		limb_ctrl.setup(rb, skel, impulse_dir, offset, is_headshot)

	ragdoll_rb = rb
	if main_ref != null and enemy_type == "super_heavy" and not is_fire:
		# Heavy armored shatter impact on Super Heavy death
		main_ref.spawn_shockwave(global_position + Vector3(0, 1.4, 0), Color(1.0, 0.32, 0.12), 4.0)
		main_ref.spawn_smoke_puff(global_position + Vector3(0, 1.6, 0), 1.9, Color(0.28, 0.24, 0.24, 0.68))
		for _i in range(4):
			var shard := RigidBody3D.new()
			shard.collision_layer = 0
			shard.collision_mask = 1
			shard.mass = 0.65
			shard.position = global_position + Vector3(randf_range(-0.6, 0.6), randf_range(0.8, 2.0), randf_range(-0.6, 0.6))
			var scs := CollisionShape3D.new()
			var sbs := BoxShape3D.new()
			sbs.size = Vector3(0.38, 0.38, 0.45)
			scs.shape = sbs
			shard.add_child(scs)
			var smi := MeshInstance3D.new()
			var sbm := BoxMesh.new()
			sbm.size = sbs.size
			smi.mesh = sbm
			smi.material_override = body_mat
			shard.add_child(smi)
			get_parent().add_child(shard)
			shard.apply_central_impulse(Vector3(randf_range(-7.5, 7.5), randf_range(4.0, 9.5), randf_range(-7.5, 7.5)))
			main_ref.register_ragdoll(shard)

	if main_ref != null:
		main_ref.register_ragdoll(rb)

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null

func apply_suppression(_bullet_pos: Vector3) -> void:
	if ai_role == "rusher" or enemy_type == "monster_rusher":
		return # Rushers never crouch or take cover!
	suppression = minf(2.0, suppression + 0.55)
	if suppression >= 1.0 and schedule != "SCHED_EVADE_DANGER" and schedule != "SCHED_RELOAD":
		schedule = "SCHED_TAKE_COVER"
		ai_state = "suppressed"
		telegraph_timer = 0.0
		if laser_mesh != null:
			laser_mesh.visible = false
		if main_ref != null and radio_cooldown <= 0.0:
			radio_cooldown = 3.2
			main_ref.play_sfx("radio")

func _say_callout(_txt: String, _col: Color, sfx_name: String = "radio") -> void:
	if main_ref != null and player_ref != null and global_position.distance_to(player_ref.global_position) < 34.0:
		main_ref.play_sfx(sfx_name)

func _pick_cover_pillar() -> Node3D:
	if main_ref == null or not ("pillars" in main_ref) or player_ref == null:
		return null
	var best: Node3D = null
	var best_score := 1e9
	for p in main_ref.pillars:
		if not is_instance_valid(p) or p.stage >= 3:
			continue
		var d_self: float = global_position.distance_to(p.global_position)
		var d_player: float = p.global_position.distance_to(player_ref.global_position)
		if d_player < 4.5 or d_player > 42.0:
			continue
		var score := d_self + absf(d_player - 18.0) * 0.45
		if score < best_score:
			best_score = score
			best = p
	return best

func _compute_cover_spot(pillar: Node3D, peeking: bool) -> Vector3:
	var ppos := Vector3(pillar.global_position.x, 0.0, pillar.global_position.z)
	var away := (ppos - Vector3(player_ref.global_position.x, 0.0, player_ref.global_position.z)).normalized()
	if away.length_squared() < 0.01:
		away = Vector3(0, 0, -1)
	if peeking:
		var side := away.cross(Vector3.UP).normalized() * peek_side
		return ppos + away * 1.1 + side * 2.85
	return ppos + away * 2.75

func attach_balloon(lift_height: float = 3.0, float_duration: float = 1.5) -> void:
	if dying or enemy_type == "drone":
		return
	if is_instance_valid(balloon_node):
		balloon_node.queue_free()
	balloon_node = Node3D.new()
	var top_y: float = 2.6 if enemy_type == "super_heavy" else (2.25 if enemy_type == "heavy" else 1.95)
	balloon_node.position = Vector3(0.0, top_y, 0.0)
	add_child(balloon_node)

	# Taut string connecting enemy head/back to balloon
	var string_h: float = 1.05
	var string_mi := MeshInstance3D.new()
	var s_cyl := CylinderMesh.new()
	s_cyl.top_radius = 0.012
	s_cyl.bottom_radius = 0.012
	s_cyl.height = string_h
	string_mi.mesh = s_cyl
	string_mi.position = Vector3(0.0, string_h * 0.5, 0.0)
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.95, 0.95, 0.95)
	string_mi.material_override = s_mat
	balloon_node.add_child(string_mi)

	# Glossy colorful balloon
	var colors := [Color(1.0, 0.24, 0.68), Color(0.18, 0.86, 1.0), Color(1.0, 0.84, 0.14), Color(1.0, 0.28, 0.22)]
	var b_col: Color = colors[randi() % colors.size()]
	var b_mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.52
	sph.height = 1.24
	b_mi.mesh = sph
	b_mi.position = Vector3(0.0, string_h + 0.56, 0.0)
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = b_col
	b_mat.roughness = 0.18
	b_mat.clearcoat_enabled = true
	b_mat.clearcoat = 0.85
	b_mat.emission_enabled = true
	b_mat.emission = b_col * 0.35
	b_mi.material_override = b_mat
	balloon_node.add_child(b_mi)

	# Shootable hitbox on layer 4 so any projectile can pop the balloon early!
	var b_body := StaticBody3D.new()
	b_body.name = "BalloonHitbox"
	b_body.collision_layer = 4
	b_body.collision_mask = 0
	b_body.position = b_mi.position
	var b_shape_node := CollisionShape3D.new()
	var b_sph := SphereShape3D.new()
	b_sph.radius = 0.60
	b_shape_node.shape = b_sph
	b_body.add_child(b_shape_node)
	if shared_pop_script == null:
		shared_pop_script = GDScript.new()
		shared_pop_script.source_code = """
extends StaticBody3D
var owner_enemy: Node = null
func take_damage(_dmg: float, _hs: bool = false, _pos: Vector3 = Vector3.ZERO, _dir: Vector3 = Vector3.ZERO) -> void:
	if owner_enemy != null and is_instance_valid(owner_enemy) and owner_enemy.has_method("pop_balloon"):
		owner_enemy.pop_balloon(true)
func is_headshot_pos(_pos: Vector3) -> bool:
	return false
"""
		shared_pop_script.reload()
	b_body.set_script(shared_pop_script)
	b_body.set("owner_enemy", self)
	balloon_node.add_child(b_body)

	balloon_base_y = global_position.y
	balloon_target_y = balloon_base_y + lift_height
	balloon_timer = float_duration
	balloon_state = 1
	velocity = Vector3.ZERO
	stun_timer = 0.0
	if laser_mesh != null:
		laser_mesh.visible = false

func pop_balloon(shot_early: bool = false) -> void:
	if balloon_state != 1:
		return
	if is_instance_valid(balloon_node):
		if main_ref != null:
			var pop_pos: Vector3 = balloon_node.global_position + Vector3(0, 1.3, 0)
			main_ref.spawn_shockwave(pop_pos, Color(1.0, 0.35, 0.78), 2.1 if shot_early else 1.8)
			if shot_early:
				main_ref.play_sfx("headshot")
			if shot_early:
				main_ref.show_banner("BALLOON POPPED!", Color(1.0, 0.35, 0.78))
		balloon_node.queue_free()
	balloon_node = null
	balloon_state = 2
	velocity = Vector3(0.0, -3.5 if shot_early else -2.5, 0.0)

func _physics_process(delta: float) -> void:
	if main_ref == null or main_ref.is_paused or main_ref.is_game_over:
		return

	if dying:
		if is_instance_valid(balloon_node):
			balloon_node.queue_free()
			balloon_node = null
		if laser_mesh != null:
			laser_mesh.visible = false
		if heal_beam_mesh != null:
			heal_beam_mesh.visible = false
		death_timer -= delta
		if death_timer <= 0.0:
			queue_free()
		return

	radio_cooldown = maxf(0.0, radio_cooldown - delta)
	suppression = maxf(0.0, suppression - delta * 0.42)

	if hit_flash > 0.0:
		hit_flash = 0.0
	body_mat.emission_energy_multiplier = 0.16 if enemy_type != "drone" else 1.25
	for em in enemy_mats:
		em.emission_energy_multiplier = 0.16

	# Smooth spring-back active-ragdoll bone flinch while enemy is still alive
	if hit_recoil_timer > 0.0 and hit_recoil_skel != null and is_instance_valid(hit_recoil_skel):
		hit_recoil_timer = maxf(0.0, hit_recoil_timer - delta)
		var bidx := hit_recoil_skel.find_bone(hit_recoil_bone)
		if bidx >= 0:
			var w := pow(clampf(hit_recoil_timer / 0.22, 0.0, 1.0), 1.4)
			var cur_q := hit_recoil_skel.get_bone_pose_rotation(bidx)
			hit_recoil_skel.set_bone_pose_rotation(bidx, cur_q * Quaternion.from_euler(hit_recoil_euler * w))

	# Roadmap 1.8: Keep all humanoid enemy heads scaled down by -15% (0.85), unless severed! (uses cached_skel!)
	if enemy_type != "drone" and enemy_type != "support_drone" and cached_skel != null and is_instance_valid(cached_skel):
		for lk in severed_limbs.keys():
			cached_skel.set_bone_pose_scale(int(severed_limbs[lk]), Vector3.ONE * 0.001)
		if not severed_limbs.has("head") and cached_head_idx >= 0:
			cached_skel.set_bone_pose_scale(cached_head_idx, Vector3.ONE * 0.85)

	# Subtle impact compression only (NO rig_root/Spine rotation so headshots stay crisp and steady!)
	if hit_overlay_timer > 0.0 and enemy_type != "drone" and rig_root != null:
		hit_overlay_timer = maxf(0.0, hit_overlay_timer - delta)
		var ov_w := pow(hit_overlay_timer / 0.34, 0.7)
		squash_y = minf(squash_y, 1.0 - 0.06 * ov_w)

	# Volume-preserving Squash & Stretch weight on enemy landing/impact
	var cur_on_floor := is_on_floor()
	if cur_on_floor and not was_on_floor_e:
		squash_y = 0.78
	was_on_floor_e = cur_on_floor
	squash_y = lerpf(squash_y, 1.0, minf(1.0, delta * 10.0))
	if rig_root != null and enemy_type != "drone":
		var es_base: float = 1.18 if enemy_type == "heavy" else 1.0
		var es_xz: float = es_base / sqrt(maxf(0.5, squash_y))
		rig_root.scale = Vector3(es_xz, es_base * squash_y, es_xz)

	# Clear Silhouette Readability + Cubic Easing + Secondary Motion + Anticipation/Follow-Through!
	anim_phase += delta
	if recoil_follow_timer > 0.0:
		recoil_follow_timer = maxf(0.0, recoil_follow_timer - delta)
	if shoot_anim_timer > 0.0:
		shoot_anim_timer = maxf(0.0, shoot_anim_timer - delta)
	var ease_w := 1.0 - pow(1.0 - clampf(delta * 10.0, 0.0, 1.0), 3.0) # Smooth TRANS_CUBIC EASE_OUT!
	if balloon_state != 0:
		if hp_bar_root != null and player_ref != null:
			hp_bar_root.look_at(player_ref.global_position, Vector3.UP)
		if balloon_state == 1:
			balloon_timer -= delta
			var rise_spd: float = (balloon_target_y - global_position.y) * 5.2
			velocity = Vector3(sin(Time.get_ticks_msec() * 0.008) * 0.45, maxf(0.0, rise_spd), cos(Time.get_ticks_msec() * 0.007) * 0.45)
			move_and_slide()
			if anim_player != null and anim_player.has_animation(&"schwarz/ninja_air") and current_anim != "schwarz/ninja_air":
				anim_player.play(&"schwarz/ninja_air", 0.16)
				current_anim = "schwarz/ninja_air"
			if rig_root != null:
				rig_root.rotation.z = sin(Time.get_ticks_msec() * 0.011) * 0.18
			if balloon_timer <= 0.0:
				pop_balloon(false)
		elif balloon_state == 2:
			velocity.x = 0.0
			velocity.z = 0.0
			velocity.y -= 34.0 * delta
			move_and_slide()
			if is_on_floor() or global_position.y <= balloon_base_y + 0.12:
				balloon_state = 0
				# Pure radial dismemberment on ground impact (no explosion!)
				var imp_p := global_position + Vector3(0.0, 0.9, 0.0)
				_sever_limb("head", "mixamorig_Head", imp_p + Vector3(0, 0.6, 0), Vector3(0.0, 1.0, 0.2).normalized(), Vector3(0.28, 0.28, 0.28), "HEAD OFF!")
				_sever_limb("left_arm", "mixamorig_LeftArm", imp_p + Vector3(-0.35, 0.2, 0), Vector3(-1.0, 0.7, 0.2).normalized(), Vector3(0.16, 0.42, 0.16), "LEFT ARM OFF!")
				_sever_limb("right_arm", "mixamorig_RightArm", imp_p + Vector3(0.35, 0.2, 0), Vector3(1.0, 0.7, -0.2).normalized(), Vector3(0.16, 0.42, 0.16), "RIGHT ARM OFF!")
				_sever_limb("left_leg", "mixamorig_LeftUpLeg", imp_p + Vector3(-0.22, -0.35, 0), Vector3(-0.85, 0.5, -0.3).normalized(), Vector3(0.20, 0.48, 0.20), "LEFT THIGH OFF!")
				_sever_limb("right_leg", "mixamorig_RightUpLeg", imp_p + Vector3(0.22, -0.35, 0), Vector3(0.85, 0.5, 0.3).normalized(), Vector3(0.20, 0.48, 0.20), "RIGHT THIGH OFF!")
				if main_ref != null:
					main_ref.play_sfx("claw")
					main_ref.spawn_shockwave(global_position + Vector3(0, 0.15, 0), Color(1.0, 0.28, 0.55), 0.5)
				if not dying:
					take_damage(9999.0, false, global_position + Vector3(0, 0.8, 0), Vector3.DOWN)
		return

	var move_spd_pre := Vector2(velocity.x, velocity.z).length()
	var run_bob := maxf(0.0, sin(anim_phase * 11.5) * 0.045) if move_spd_pre > 1.0 else 0.0
	var run_sway := sin(anim_phase * 5.75) * 0.032 if move_spd_pre > 1.0 else 0.0

	if stumble_timer > 0.0 and enemy_type != "drone" and rig_root != null:
		stumble_timer = maxf(0.0, stumble_timer - delta)
		var st_w := stumble_timer / 1.15
		rig_root.rotation.x = lerpf(rig_root.rotation.x, 0.48 * st_w + sin(anim_phase * 18.0) * 0.14 * st_w, ease_w)
		rig_root.rotation.z = lerpf(rig_root.rotation.z, 0.42 * stumble_side * st_w, ease_w)
		rig_root.position.y = lerpf(rig_root.position.y, 0.0, ease_w) # Keep feet planted!
		squash_y = minf(squash_y, 1.0 - 0.18 * st_w)
	elif rig_root != null and enemy_type != "drone":
		var tgt_rx := 0.0
		var tgt_rz := run_sway + clampf(turn_lag * 0.12, -0.14, 0.14)
		var tgt_y := run_bob
		var tgt_sy := 1.0
		if telegraph_timer > 0.0:
			# Anticipation: braced upright aim stance leaning slightly back before shot!
			tgt_rx = -0.12
			tgt_y = 0.04
		elif recoil_follow_timer > 0.0:
			# Follow-through: damped backward recoil kick after shot!
			var rf := recoil_follow_timer / 0.28
			tgt_rx = 0.26 * rf * rf
			tgt_sy = 1.0 - 0.06 * rf
		elif schedule == "SCHED_RELOAD":
			# Real Quaternius reload_pistol clip plays cleanly — no artificial squash/tilt!
			tgt_rx = 0.0
			tgt_sy = 1.0
			tgt_y = 0.0
		elif ai_state == "suppressed":
			# Real Quaternius crouch_idle / crouch_walk clips play cleanly — no double-squash or tilt!
			tgt_rx = 0.0
			tgt_sy = 1.0
			tgt_y = 0.0
		elif schedule == "SCHED_EVADE_DANGER":
			# Panicked full sprint away from incoming grenade/sticky!
			tgt_rx = -0.26
		elif schedule == "SCHED_FLANK":
			# Aggressive forward sprint lean!
			tgt_rx = -0.2
		var base_sc: float = 1.38 if enemy_type == "super_heavy" else (1.18 if enemy_type == "heavy" else 1.0)
		# Grounding is now baked directly into schwarz_anim_lib.tres Hips POSITION_3D tracks!
		rig_root.rotation.x = lerpf(rig_root.rotation.x, tgt_rx, ease_w)
		rig_root.rotation.z = lerpf(rig_root.rotation.z, tgt_rz, ease_w)
		rig_root.position.y = lerpf(rig_root.position.y, tgt_y, ease_w)
		squash_y = lerpf(squash_y, tgt_sy, ease_w)
		var sc_xz: float = base_sc / sqrt(maxf(0.5, squash_y))
		rig_root.scale = Vector3(sc_xz, base_sc * squash_y, sc_xz)

		# Secondary motion on upper body / right weapon arm during anticipation & recoil! (uses cached_skel!)
		if cached_skel != null and is_instance_valid(cached_skel) and cached_spine2_idx >= 0:
			var sq := cached_skel.get_bone_pose_rotation(cached_spine2_idx)
			var sp_twist := clampf(-turn_lag * 0.22, -0.28, 0.28)
			var sp_pitch := -0.16 if telegraph_timer > 0.0 else (0.28 * (recoil_follow_timer / 0.28) if recoil_follow_timer > 0.0 else 0.0)
			cached_skel.set_bone_pose_rotation(cached_spine2_idx, sq * Quaternion.from_euler(Vector3(sp_pitch, sp_twist, 0.0)))

	if stun_timer > 0.0:
		stun_timer -= delta
		return

	if dodge_cd > 0.0:
		dodge_cd = maxf(0.0, dodge_cd - delta)

	# 4. Support Healing Drone: tether glowing green beam to lowest-HP ally within 16m!
	if enemy_type == "support_drone" and main_ref != null and heal_beam_mesh != null:
		var best_ally: Enemy = null
		var best_pct := 0.99
		for o in main_ref.enemies:
			if o == self or not is_instance_valid(o) or o.dying or o.enemy_type == "support_drone":
				continue
			if global_position.distance_to(o.global_position) < 16.0:
				var opct: float = o.hp / maxf(1.0, o.max_hp)
				if opct < best_pct:
					best_pct = opct
					best_ally = o
		if best_ally != null:
			best_ally.hp = minf(best_ally.max_hp, best_ally.hp + 9.0 * delta)
			var a_pos := best_ally.global_position + Vector3(0.0, 1.3, 0.0)
			heal_beam_mesh.visible = true
			heal_beam_mesh.scale = Vector3(1.0, global_position.distance_to(a_pos), 1.0)
			heal_beam_mesh.global_position = global_position.lerp(a_pos, 0.5)
			heal_beam_mesh.look_at(a_pos, Vector3.UP)
			heal_beam_mesh.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		else:
			heal_beam_mesh.visible = false

	# 5. Kamikaze Sprinter: escalating warning beep + detonate at < 2.6m!
	if enemy_type == "kamikaze" and not kamikaze_exploded and player_ref != null:
		var kdist := global_position.distance_to(player_ref.global_position)
		kamikaze_beep_cd -= delta
		if kamikaze_beep_cd <= 0.0 and kdist < 22.0:
			kamikaze_beep_cd = clampf(kdist * 0.035, 0.14, 0.65)
			if main_ref != null:
				main_ref.play_sfx("radio")
		if kdist < 2.6:
			kamikaze_exploded = true
			if main_ref != null:
				main_ref.trigger_explosion(global_position + Vector3(0.0, 1.0, 0.0), 7.2, 180.0, "KAMIKAZE!")
			hp = 0.0
			dying = true
			return

	# 3. Katana-Ninja melee slash when closing in < 2.6m!
	if enemy_type == "katana_ninja" and player_ref != null:
		var ndist := global_position.distance_to(player_ref.global_position)
		var cam_lock: bool = main_ref != null and ((("bullet_cam_active" in main_ref) and main_ref.bullet_cam_active) or (("flow_phase" in main_ref) and int(main_ref.flow_phase) == 1))
		if not cam_lock and ndist < 2.6 and fire_timer <= 0.0:
			fire_timer = 0.95
			if anim_player != null and anim_player.has_animation_library(&"schwarz"):
				var slash_clip := "schwarz/sword_slash_l" if randf() > 0.5 else "schwarz/sword_slash_r"
				if anim_player.has_animation(slash_clip):
					anim_player.play(slash_clip, 0.06)
					current_anim = slash_clip
			if player_ref.has_method("take_damage"):
				player_ref.take_damage(12.0 * dmg_mult, -global_transform.basis.z)
			if main_ref != null:
				main_ref.play_sfx("claw")

	# Close-range melee attack for rushers (punch / cross / kick) when within 2.6m of the player!
	if not dying and stun_timer <= 0.0 and player_ref != null and ai_role == "rusher" and enemy_type not in ["drone", "support_drone", "kamikaze", "katana_ninja"]:
		var r_dy := absf(global_position.y - player_ref.global_position.y)
		var r_dist := global_position.distance_to(player_ref.global_position)
		var r_reach := monster_reach if enemy_type == "monster_rusher" else 2.6
		var cam_lock_r: bool = main_ref != null and ((("bullet_cam_active" in main_ref) and main_ref.bullet_cam_active) or (("flow_phase" in main_ref) and int(main_ref.flow_phase) == 1))
		if not cam_lock_r and r_dist < r_reach and r_dy < 1.8 and fire_timer <= 0.0:
			fire_timer = monster_attack_cd if enemy_type == "monster_rusher" else 1.05
			shoot_anim_timer = 0.45
			var melee_clips := ["schwarz/punch_jab", "schwarz/punch_cross", "schwarz/gunfu_kick"]
			var mclip: String = melee_clips[randi() % melee_clips.size()]
			if anim_player != null and anim_player.has_animation(mclip):
				anim_player.play(mclip, 0.06)
				current_anim = mclip
			var push_dir := (player_ref.global_position - global_position)
			push_dir.y = 0.0
			push_dir = push_dir.normalized() if push_dir.length_squared() > 0.01 else -global_transform.basis.z
			var melee_dmg := (16.0 if enemy_type == "super_heavy" else (10.0 * monster_dmg_mult if enemy_type == "monster_rusher" else 10.0)) * dmg_mult
			if player_ref.has_method("take_damage"):
				player_ref.take_damage(melee_dmg, push_dir)
			if "velocity" in player_ref:
				player_ref.velocity += push_dir * (8.5 if (enemy_type == "super_heavy" or (enemy_type == "monster_rusher" and monster_volume >= 1.8)) else 5.0)
			if main_ref != null:
				main_ref.play_sfx_at("claw", global_position, -2.0, 22.0)

	# 1. Riot-Shield Breacher holds shield stance ONLY when standing still (so moving/strafing animates properly!)
	if enemy_type == "shield_breacher" and anim_player != null and anim_player.has_animation("schwarz/shield_idle") and Vector2(velocity.x, velocity.z).length() <= 0.6 and current_anim != "schwarz/shield_idle" and stun_timer <= 0.0:
		anim_player.play("schwarz/shield_idle", 0.12)
		current_anim = "schwarz/shield_idle"

	# 7. Dropped weapon pickup bonus (+25% fire rate!)
	if not weapon_boosted and main_ref != null and "weapon_drops" in main_ref and enemy_type in ["trooper", "heavy", "shotgun_flanker"]:
		for wd in main_ref.weapon_drops:
			if is_instance_valid(wd) and global_position.distance_to(wd.global_position) < 2.0:
				weapon_boosted = true
				main_ref.weapon_drops.erase(wd)
				wd.queue_free()
				if main_ref != null:
					main_ref.play_sfx("reload")
				break

	if player_ref == null:
		return

	var to_player: Vector3 = player_ref.global_position - global_position
	var flat := Vector3(to_player.x, 0.0, to_player.z)
	var flat_dist := flat.length()
	var move_dir := flat.normalized() if flat_dist > 0.01 else Vector3.ZERO

	# Smooth cubic yaw turning (no jerky snapping!) + secondary turn_lag for arms/torso
	if flat_dist > 0.1:
		var target_yaw := atan2(to_player.x, to_player.z) + PI
		var new_yaw := lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 6.5))
		turn_lag = lerpf(turn_lag, wrapf(new_yaw - prev_yaw, -PI, PI) * 8.0, minf(1.0, delta * 7.0))
		prev_yaw = new_yaw
		rotation.y = new_yaw

	if enemy_type == "drone" or enemy_type == "support_drone":
		for r in rotors:
			r.rotation.y += delta * 34.0
		var spd := 3.92 # 70% of 5.6
		velocity.x = move_dir.x * spd if flat_dist > 9.0 else 0.0
		velocity.z = move_dir.z * spd if flat_dist > 9.0 else 0.0
		velocity.y = ((player_ref.global_position.y + 6.5) - global_position.y) * 1.4
		move_and_slide()

		# Spiral tower containment: prevent crowded ground enemies from clipping through central core or outer parapet!
		if main_ref != null and "current_level" in main_ref and main_ref.current_level == "spiral" and enemy_type not in ["drone", "support_drone"]:
			var sp_r := Vector2(global_position.x, global_position.z).length()
			if sp_r > 0.1 and sp_r < 21.2:
				var clamped_r := clampf(sp_r, 9.25, 19.75)
				if absf(clamped_r - sp_r) > 0.001:
					var scale_r := clamped_r / sp_r
					global_position.x *= scale_r
					global_position.z *= scale_r

		# Hard anti-void safety net: never let an enemy tunnel even slightly below the floor!
		if global_position.y < (-3.0 if (main_ref != null and main_ref.current_level == "spiral") else -0.15) and enemy_type != "drone" and enemy_type != "support_drone":
			global_position.y = 0.1
			velocity.y = maxf(velocity.y, 0.0)
			if global_position.x < -38.0 or global_position.x > 38.0:
				global_position.x = clampf(global_position.x, -18.0, 18.0)
			if global_position.z < -56.0 or global_position.z > 56.0:
				global_position.z = clampf(global_position.z, -28.0, 28.0)
	else:
		# Extra sluggishness in deep Bullet Time so enemies can never out-walk slow-mo bullets!
		var bt_enemy_scale: float = lerpf(1.0, 0.44, main_ref.bt_blend) if (main_ref != null and "bt_blend" in main_ref) else 1.0 # +20% enemy BT movement penalty (0.55 -> 0.44)
		var spd := (monster_speed if enemy_type == "monster_rusher" else (2.31 if enemy_type == "heavy" else 3.43)) * (0.32 if stumble_timer > 0.0 else 1.0) * (0.42 if ai_state == "suppressed" else 1.0) * bt_enemy_scale # Volume-scaled monster_rusher speed!
		var sq: Node = main_ref.squad if main_ref != null else null
		var my_id := get_instance_id()

		# 1. Evaluate Half-Life / Source Engine CONDITIONS (throttled LOS + 110° FOV cone every 0.14s!)
		memory_timer = maxf(0.0, memory_timer - delta)
		retreat_cd = maxf(0.0, retreat_cd - delta)
		_los_check_cd -= delta
		if _los_check_cd <= 0.0:
			_los_check_cd = 0.14 + randf_range(0.0, 0.04)
			var gun_o := global_position + Vector3(0, 1.45, 0)
			var p_eye := player_ref.global_position + Vector3(0, 1.25, 0)
			var to_p := p_eye - gun_o
			var p_dist := to_p.length()
			var fwd_e := -global_transform.basis.z
			fwd_e.y = 0.0
			var to_p_flat := Vector3(to_p.x, 0.0, to_p.z)
			var in_cone := (p_dist < 3.5) or (memory_timer > 0.0)
			if not in_cone and fwd_e.length_squared() > 0.001 and to_p_flat.length_squared() > 0.001:
				# ~110° horizontal field of view (cos 55° ≈ 0.57)
				in_cone = fwd_e.normalized().dot(to_p_flat.normalized()) >= 0.57
			if in_cone:
				var los_sp := get_world_3d().direct_space_state
				var los_q := PhysicsRayQueryParameters3D.create(gun_o, p_eye)
				los_q.collision_mask = 1
				cond_see_enemy = los_sp.intersect_ray(los_q).is_empty()
			else:
				cond_see_enemy = false
		if cond_see_enemy:
			memory_timer = 4.0
			last_known_player_pos = player_ref.global_position
			if sq != null:
				sq.report_player_seen(player_ref.global_position)

		cond_hear_danger = false
		if sq != null:
			danger_pos = sq.is_danger_near(global_position, 11.5)
			cond_hear_danger = (danger_pos != Vector3.INF)

		if callout_timer > 0.0:
			callout_timer -= delta
			if callout_timer <= 0.0 and callout_lbl != null:
				callout_lbl.visible = false
		vertical_callout_cd = maxf(0.0, vertical_callout_cd - delta)
		if vertical_callout_cd <= 0.0 and cond_see_enemy and absf(player_ref.global_position.y - global_position.y) > 4.0 and radio_cooldown <= 0.0:
			vertical_callout_cd = 9.0
			radio_cooldown = 4.2
			if player_ref.global_position.y > global_position.y:
				_say_callout("UP ON THE RAMP!", Color(0.98, 0.78, 0.28), "callout_flank")
			else:
				_say_callout("DOWN IN THE ATRIUM!", Color(0.55, 0.90, 1.0), "callout_flank")

		# 2. Pick / Interrupt SCHEDULE based on Conditions + Squad Slots
		if cond_hear_danger:
			if schedule != "SCHED_EVADE_DANGER" and radio_cooldown <= 0.0:
				radio_cooldown = 3.2
				_say_callout("GRENADE! RUN!", Color(1.0, 0.38, 0.16), "callout_danger")
			# 10. Squad combo: alert nearby ally to lay down covering fire!
			if sq != null and sq.has_method("report_evade_cover"):
				sq.report_evade_cover()
			schedule = "SCHED_EVADE_DANGER"
			ai_state = "evade"
		elif mag_ammo <= 0:
			if schedule != "SCHED_RELOAD":
				schedule = "SCHED_RELOAD"
				reload_timer = 1.65
				if sq != null:
					sq.release_all(my_id)
				ai_state = "reload"
				if radio_cooldown <= 0.0 and player_ref != null and global_position.distance_to(player_ref.global_position) < 24.0:
					radio_cooldown = 3.8
					_say_callout("RELOADING!", Color(0.85, 0.90, 0.96), "reload")
		elif cond_heavy_damage or (ai_role != "rusher" and enemy_type != "monster_rusher" and cond_see_enemy and max_hp > 0.0 and (hp / max_hp) < 0.35 and retreat_cd <= 0.0):
			var is_low_hp := (not cond_heavy_damage) and ((hp / max_hp) < 0.35)
			cond_heavy_damage = false
			if is_low_hp:
				retreat_cd = 3.5
			cover_pillar = _pick_cover_pillar()
			schedule = "SCHED_TAKE_COVER"
			ai_state = "seek_cover"
			state_timer = randf_range(1.6, 2.5) if is_low_hp else randf_range(1.1, 1.8)
			if radio_cooldown <= 0.0:
				radio_cooldown = 3.8
				_say_callout("FALLING BACK!" if is_low_hp else "TAKING COVER!", Color(1.0, 0.48, 0.22) if is_low_hp else Color(1.0, 0.65, 0.25), "radio")
		else:
			state_timer -= delta
			if state_timer <= 0.0:
				# Request a Squad Slot (Attack vs Flank vs Cover — no enemy grenades!)
				if sq != null and sq.claim_attack(my_id):
					schedule = "SCHED_RANGE_ATTACK"
					ai_state = "peek"
					peek_side = 1.0 if randf() > 0.5 else -1.0
					state_timer = randf_range(1.8, 2.8)
				elif sq != null and sq.claim_flank(my_id):
					schedule = "SCHED_FLANK"
					ai_state = "flank"
					if radio_cooldown <= 0.0:
						radio_cooldown = 4.0
						_say_callout("FLANKING!", Color(0.35, 0.96, 0.78), "callout_flank")
					peek_side = 1.0 if randf() > 0.5 else -1.0
					state_timer = randf_range(2.2, 3.4)
				else:
					schedule = "SCHED_TAKE_COVER"
					ai_state = "in_cover"
					state_timer = randf_range(1.2, 2.0)

		if cover_pillar == null or not is_instance_valid(cover_pillar) or ("stage" in cover_pillar and cover_pillar.stage >= 3):
			cover_pillar = _pick_cover_pillar()

		# 3. Execute current SCHEDULE target position
		var target_pt: Vector3 = (sq.last_known_pos if sq != null else last_known_player_pos) if not cond_see_enemy else player_ref.global_position
		# Sync explicit deterministic FSM state (CHASE / FLANK / COVER / TELEGRAPH / FIRE / STAGGER / DEAD)
		if stun_timer > 0.0:
			ai_fsm_state = "STAGGER"
		elif telegraph_timer > 0.0:
			ai_fsm_state = "TELEGRAPH"
		elif recoil_follow_timer > 0.0:
			ai_fsm_state = "FIRE"
		elif schedule == "SCHED_FLANK":
			ai_fsm_state = "FLANK"
		elif schedule == "SCHED_TAKE_COVER" or schedule == "SCHED_RELOAD" or schedule == "SCHED_EVADE_DANGER":
			ai_fsm_state = "COVER"
		else:
			ai_fsm_state = "CHASE"

		# Role-based engagement distance & curved flanking angle offset (prevents conga-line walking!)
		var role_pref_dist: float = 5.5 if ai_role == "rusher" else 14.0
		var wants_move := (flat_dist > role_pref_dist)
		if ai_role == "rusher" and schedule == "SCHED_RANGE_ATTACK" and flat_dist > 6.0:
			var rotated_off := (target_pt - global_position).rotated(Vector3.UP, curve_angle)
			target_pt = global_position + rotated_off
		match schedule:
			"SCHED_EVADE_DANGER":
				if danger_pos.is_finite():
					var away_d := (global_position - danger_pos)
					away_d.y = 0.0
					if away_d.length_squared() > 0.01:
						target_pt = global_position + away_d.normalized() * 12.0
				wants_move = true
				spd *= 1.65
			"SCHED_RELOAD":
				reload_timer -= delta
				wants_move = false # Roadmap 2.4: enemies stand still while reloading!
				if reload_timer <= 0.0:
					mag_ammo = max_mag_ammo
					schedule = "SCHED_TAKE_COVER"
					state_timer = 0.2
			"SCHED_RANGE_ATTACK":
				if cover_pillar != null and flat_dist > 8.5:
					target_pt = _compute_cover_spot(cover_pillar, true)
					wants_move = global_position.distance_to(Vector3(target_pt.x, global_position.y, target_pt.z)) > 0.9
			"SCHED_FLANK":
				var side_f := move_dir.rotated(Vector3.UP, deg_to_rad(72.0 * peek_side))
				target_pt = global_position + side_f * 8.0
				wants_move = (flat_dist > 7.0)
			"SCHED_TAKE_COVER":
				if cover_pillar != null and flat_dist > 8.5:
					target_pt = _compute_cover_spot(cover_pillar, false)
					wants_move = global_position.distance_to(Vector3(target_pt.x, global_position.y, target_pt.z)) > 1.15

		# Endgame Rush: when fewer than 7 enemies remain, stop camping on balconies & rush the player!
		var want_balcony_jump := false
		if main_ref != null and "enemies" in main_ref:
			var alive_left := 0
			for oe in main_ref.enemies:
				if is_instance_valid(oe) and not oe.dying:
					alive_left += 1
					if alive_left >= 7:
						break
			var on_high_balcony: bool = (global_position.y > 3.5 and player_ref.global_position.y < 2.5)
			var rush_threshold: int = 3 if on_high_balcony else 7 # Keep balcony pressure until < 3 alive!
			if alive_left < rush_threshold:
				target_pt = player_ref.global_position
				wants_move = (flat_dist > 2.5)
				spd *= 1.32
				# Flag jump so it is applied AFTER the floor-reset line right before move_and_slide()!
				if is_on_floor() and on_high_balcony:
					want_balcony_jump = true

		# Staggered advance: hold/strafe briefly at wave start instead of marching in one line!
		if hold_timer > 0.0 and enemy_type != "drone" and enemy_type != "support_drone":
			hold_timer = maxf(0.0, hold_timer - delta)
			if flat_dist > 10.0 and cond_see_enemy:
				wants_move = false

		# Tactical flank angle / zigzag offset (breaks up conveyor-belt shooting lines!)
		if wants_move and player_ref != null and not want_balcony_jump:
			var to_p := Vector3(player_ref.global_position.x - global_position.x, 0.0, player_ref.global_position.z - global_position.z)
			var p_dist := to_p.length()
			if p_dist > 0.1:
				var p_dir := to_p / p_dist
				var p_right := Vector3(-p_dir.z, 0.0, p_dir.x)
				var flank_strength := clampf((p_dist - 6.0) / 14.0, 0.0, 1.0)
				match move_role:
					MoveRole.FLANK_LEFT:
						target_pt -= p_right * (8.5 * flank_strength)
					MoveRole.FLANK_RIGHT:
						target_pt += p_right * (8.5 * flank_strength)
					MoveRole.COVER_HOP:
						var sway := sin(Time.get_ticks_msec() * 0.0025 + strafe_phase) * 5.0
						target_pt += p_right * (sway * flank_strength)

		# Smart Balcony Ramp Climbing: when player is up on a balcony, steer to the nearest corner spiral ramp
		# and follow the 180° arc smoothly up onto the balcony instead of running underneath!
		if main_ref != null and player_ref != null and main_ref.has_method("_get_side_balcony_specs"):
			var r_sp: Dictionary = main_ref._get_side_balcony_specs(main_ref.current_level)
			var p_on_balc: bool = (player_ref.global_position.y >= 3.8)
			if not r_sp.is_empty() and p_on_balc and (ramp_climb_idx >= 0 or global_position.y < float(r_sp["y"]) - 0.8) and enemy_type != "drone" and enemy_type != "support_drone":
				var rbx: float = float(r_sp["bx"])
				var rr: float = float(r_sp["r"])
				var rzs: float = float(r_sp["zs"])
				var rzn: float = float(r_sp["zn"])
				var rtop: float = float(r_sp["y"])
				var ramp_defs := [
					{"c": Vector3(-rbx + rr, 0.0, rzs), "a0": 0.0,    "a1": 180.0},  # SW
					{"c": Vector3(rbx - rr,  0.0, rzs), "a0": 180.0,  "a1": 0.0},    # SO
					{"c": Vector3(-rbx + rr, 0.0, rzn), "a0": 0.0,    "a1": -180.0}, # NW
					{"c": Vector3(rbx - rr,  0.0, rzn), "a0": -180.0, "a1": 0.0},    # NO
				]
				if ramp_climb_idx < 0:
					# Pick nearest ramp entry on the player's side so they climb onto the player's balcony!
					var p_side: float = signf(player_ref.global_position.x)
					var best_ri := 0
					var best_rd := 999999.0
					for ri in range(4):
						var rd_def: Dictionary = ramp_defs[ri]
						var rc: Vector3 = rd_def["c"]
						var a0r: float = deg_to_rad(float(rd_def["a0"]))
						var entry := Vector3(rc.x + cos(a0r) * rr, 0.0, rc.z + sin(a0r) * rr)
						var d_e := Vector2(entry.x - global_position.x, entry.z - global_position.z).length()
						var side_pen := 0.0 if (p_side == 0.0 or signf(rc.x) == p_side) else 18.0
						if d_e + side_pen < best_rd:
							best_rd = d_e + side_pen
							best_ri = ri
					ramp_climb_idx = best_ri
					ramp_climb_t = 0.0
				var cur_def: Dictionary = ramp_defs[ramp_climb_idx]
				var cc: Vector3 = cur_def["c"]
				var ang0: float = deg_to_rad(float(cur_def["a0"]))
				var ang1: float = deg_to_rad(float(cur_def["a1"]))
				var ang_t: float = lerpf(ang0, ang1, clampf(ramp_climb_t, 0.0, 1.0))
				var wp := Vector3(cc.x + cos(ang_t) * rr, rtop * ramp_climb_t, cc.z + sin(ang_t) * rr)
				var wp_dist := Vector2(wp.x - global_position.x, wp.z - global_position.z).length()
				var entry_pt := Vector3(cc.x + cos(ang0) * rr, 0.0, cc.z + sin(ang0) * rr)
				var entry_dist := Vector2(entry_pt.x - global_position.x, entry_pt.z - global_position.z).length()
				# Once at the bottom entry (or already climbing), follow the exact curved centerline up onto the balcony!
				if ramp_climb_t > 0.0 or (entry_dist < 2.4 and global_position.y < 1.5):
					var arc_len: float = maxf(1.0, absf(ang1 - ang0) * rr)
					var climb_spd: float = maxf(2.8, monster_speed if enemy_type == "monster_rusher" else (2.31 if enemy_type == "heavy" else 3.43))
					ramp_climb_t = minf(1.0, ramp_climb_t + (climb_spd / arc_len) * delta)
					var c_ang: float = lerpf(ang0, ang1, ramp_climb_t)
					var c_pos := Vector3(cc.x + cos(c_ang) * rr, rtop * ramp_climb_t + 0.05, cc.z + sin(c_ang) * rr)
					var fwd_tan := c_pos - global_position
					fwd_tan.y = 0.0
					if fwd_tan.length_squared() > 0.0004:
						rotation.y = lerp_angle(rotation.y, atan2(fwd_tan.x, fwd_tan.z), minf(1.0, delta * 10.0))
					global_position = global_position.lerp(c_pos, minf(1.0, delta * 14.0))
					velocity = Vector3.ZERO
					if ramp_climb_t >= 1.0:
						# Step solidly forward onto the balcony walkway instead of slipping off the ramp lip!
						var balc_step_z := cc.z - signf(cc.z) * 1.8
						global_position = Vector3(signf(cc.x) * (rbx + 0.3), rtop + 0.12, balc_step_z)
						ramp_climb_idx = -1
						ramp_climb_t = 0.0
					return
				target_pt = wp
				wants_move = true
			elif ramp_climb_idx >= 0 and not p_on_balc:
				ramp_climb_idx = -1
				ramp_climb_t = 0.0

		var to_tgt := Vector3(target_pt.x - global_position.x, 0.0, target_pt.z - global_position.z)
		var move_dir_ai := to_tgt.normalized() if to_tgt.length() > 0.05 else move_dir
		var steer_dir := move_dir_ai
		if flank_timer > 0.0:
			flank_timer = maxf(0.0, flank_timer - delta)
			steer_dir = move_dir_ai.rotated(Vector3.UP, deg_to_rad(88.0 * flank_sign))
		elif wants_move and move_dir_ai.length_squared() > 0.01:
			# Smart obstacle avoidance & flank steering around reception desk & marble columns
			var sp := get_world_3d().direct_space_state
			var ray_o := global_position + Vector3(0, 1.0, 0)
			var fwd_q := PhysicsRayQueryParameters3D.create(ray_o, ray_o + move_dir_ai * 3.0)
			fwd_q.collision_mask = 1
			if not sp.intersect_ray(fwd_q).is_empty() or is_on_wall():
				var left_dir := move_dir_ai.rotated(Vector3.UP, deg_to_rad(60))
				var right_dir := move_dir_ai.rotated(Vector3.UP, deg_to_rad(-60))
				var lq := PhysicsRayQueryParameters3D.create(ray_o, ray_o + left_dir * 3.8)
				lq.collision_mask = 1
				var rq := PhysicsRayQueryParameters3D.create(ray_o, ray_o + right_dir * 3.8)
				rq.collision_mask = 1
				var left_clear := sp.intersect_ray(lq).is_empty()
				var right_clear := sp.intersect_ray(rq).is_empty()
				if left_clear and not right_clear:
					flank_sign = 1.0
					steer_dir = left_dir
				elif right_clear and not left_clear:
					flank_sign = -1.0
					steer_dir = right_dir
				else:
					flank_sign = -1.0 if global_position.x >= 0.0 else 1.0
					flank_timer = 0.75
					steer_dir = move_dir_ai.rotated(Vector3.UP, deg_to_rad(88.0 * flank_sign))

		# Stronger enemy-to-enemy separation (min_dist 2.8m) so squads never clump into a single nailgun line!
		var sep := Vector3.ZERO
		for other in main_ref.enemies:
			if other == self or not is_instance_valid(other) or other.dying or other.enemy_type == "drone":
				continue
			var diff: Vector3 = global_position - other.global_position
			diff.y = 0.0
			var dist := diff.length()
			if dist > 0.01 and dist < 2.8:
				var on_spiral_lvl: bool = (main_ref != null and "current_level" in main_ref and main_ref.current_level == "spiral")
				var sep_w: float = 0.45 if ramp_climb_idx >= 0 else (0.60 if on_spiral_lvl else 3.5) # Prevent crowding through spiral walls!
				sep += diff.normalized() * (((2.8 - dist) / 2.8) * sep_w)

		# GHOUL-Engine movement & posture penalties (injured leg limp + arm clutch!)
		var one_leg_severed: bool = (severed_limbs.has("left_leg") or severed_limbs.has("left_shin") or severed_limbs.has("left_foot") or severed_limbs.has("right_leg") or severed_limbs.has("right_shin") or severed_limbs.has("right_foot"))
		if leg_limp_timer > 0.0:
			leg_limp_timer = maxf(0.0, leg_limp_timer - delta)
		if arm_clutch_timer > 0.0:
			arm_clutch_timer = maxf(0.0, arm_clutch_timer - delta)
		if leg_limp_timer > 0.0 or one_leg_severed:
			spd *= 0.52 # Dramatic injured limp!
			if rig_root != null and enemy_type != "drone":
				var limp_wave: float = sin(Time.get_ticks_msec() * 0.011 + anim_phase)
				rig_root.rotation.z = lerpf(rig_root.rotation.z, leg_limp_side * 0.18 + limp_wave * 0.10, clampf(delta * 10.0, 0.0, 1.0))
		elif arm_clutch_timer > 0.0:
			spd *= 0.72
			if rig_root != null and enemy_type != "drone":
				rig_root.rotation.z = lerpf(rig_root.rotation.z, arm_clutch_side * 0.16, clampf(delta * 10.0, 0.0, 1.0))
		elif rig_root != null and enemy_type != "drone":
			rig_root.rotation.z = lerpf(rig_root.rotation.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))

		pounce_cooldown = maxf(0.0, pounce_cooldown - delta)
		if pounce_timer > 0.0:
			pounce_timer -= delta
			velocity.x = pounce_vel.x
			velocity.z = pounce_vel.z
			if is_on_floor() and pounce_timer < 0.36:
				pounce_timer = 0.0
		else:
			velocity.x = (steer_dir.x * spd if wants_move else 0.0) + sep.x
			velocity.z = (steer_dir.z * spd if wants_move else 0.0) + sep.z
			# 6m rusher pounce: both killer rushers & monster_rushers, clear LOS only, max once every 10s!
			if (ai_role == "rusher" or enemy_type == "monster_rusher") and enemy_type not in ["drone", "support_drone", "kamikaze", "katana_ninja"] and is_on_floor() and pounce_cooldown <= 0.0 and stun_timer <= 0.0 and flat_dist >= 3.0 and flat_dist <= 6.5 and absf(global_position.y - player_ref.global_position.y) < 2.0:
				var p_sp := get_world_3d().direct_space_state
				var p_from := global_position + Vector3(0.0, 1.1, 0.0)
				var p_to := player_ref.global_position + Vector3(0.0, 1.1, 0.0)
				var pq := PhysicsRayQueryParameters3D.create(p_from, p_to, 1)
				pq.exclude = [get_rid()]
				if p_sp != null and p_sp.intersect_ray(pq).is_empty():
					var p_dir := Vector3(player_ref.global_position.x - global_position.x, 0.0, player_ref.global_position.z - global_position.z).normalized()
					if p_dir.length_squared() > 0.01:
						var p_eg: float = main_ref.gravity_scale if main_ref != null else 1.0
						var g_eff: float = maxf(4.0, 28.0 * p_eg)
						var p_vy := 7.2
						var flight_t := (2.0 * p_vy) / g_eff
						var h_spd := clampf(minf(flat_dist, 6.0) / flight_t, 7.5, 12.2)
						pounce_vel = p_dir * h_spd
						velocity.x = pounce_vel.x
						velocity.z = pounce_vel.z
						velocity.y = p_vy
						pounce_timer = flight_t + 0.12
						pounce_cooldown = 10.0
						if main_ref != null:
							main_ref.play_sfx_at("claw", global_position, -3.0, 24.0)
		if not is_on_floor():
			var eg: float = main_ref.gravity_scale if main_ref != null else 1.0
			velocity.y -= 28.0 * eg * delta
		elif pounce_timer > 0.0:
			pass # Preserve initial pounce velocity.y on launch frame!
		elif ramp_climb_idx >= 0 and target_pt.y > global_position.y + 0.05:
			var r_flat_d := Vector2(target_pt.x - global_position.x, target_pt.z - global_position.z).length()
			if r_flat_d < 3.2:
				velocity.y = maxf(velocity.y, (6.5 if is_on_wall() else 3.2))
		elif want_balcony_jump or (is_on_wall() and global_position.y > 3.2 and player_ref.global_position.y < 2.5):
			velocity.y = 9.5 # Crisp vault jump cleanly over the 0.95m balcony railing!
			velocity.x = move_dir.x * 8.5
			velocity.z = move_dir.z * 8.5
		else:
			velocity.y = 0.0
		# Unstuck recovery: never let an enemy wedge permanently behind the Lobby NW/NO/SW/SO corner stairs!
		if wants_move and flat_dist > 3.5 and enemy_type != "drone" and enemy_type != "support_drone":
			_stuck_check_timer -= delta
			if _stuck_check_timer <= 0.0:
				_stuck_check_timer = 0.5
				var moved_h := Vector2(global_position.x - _stuck_last_pos.x, global_position.z - _stuck_last_pos.z).length()
				_stuck_last_pos = global_position
				if moved_h < 0.45:
					_stuck_strikes += 1
					ramp_climb_idx = -1
					ramp_climb_t = 0.0
					var to_center := Vector3(-global_position.x, 0.0, clampf(-global_position.z, -24.0, 24.0)).normalized()
					if to_center.length_squared() < 0.01:
						to_center = Vector3(1.0, 0.0, 1.0).normalized()
					flank_timer = 0.85
					flank_sign = -flank_sign
					velocity.x = to_center.x * 7.5
					velocity.z = to_center.z * 7.5
					if _stuck_strikes >= 2 and is_on_floor():
						velocity.y = 9.5 # Hop cleanly over stair lip / low barrier!
					if _stuck_strikes >= 4:
						global_position += Vector3(to_center.x * 3.2, 0.25, to_center.z * 3.2)
						_stuck_strikes = 0
				else:
					_stuck_strikes = 0
		else:
			_stuck_strikes = 0
			_stuck_last_pos = global_position

		move_and_slide()

		# Spiral tower containment: prevent crowded ground enemies from clipping through central core or outer parapet!
		if main_ref != null and "current_level" in main_ref and main_ref.current_level == "spiral" and enemy_type not in ["drone", "support_drone"]:
			var sp_r := Vector2(global_position.x, global_position.z).length()
			if sp_r > 0.1 and sp_r < 21.2:
				var clamped_r := clampf(sp_r, 9.25, 19.75)
				if absf(clamped_r - sp_r) > 0.001:
					var scale_r := clamped_r / sp_r
					global_position.x *= scale_r
					global_position.z *= scale_r

		# Hard anti-void safety net: never let an enemy tunnel even slightly below the floor!
		if global_position.y < (-3.0 if (main_ref != null and main_ref.current_level == "spiral") else -0.15) and enemy_type != "drone" and enemy_type != "support_drone":
			global_position.y = 0.1
			velocity.y = maxf(velocity.y, 0.0)
			if global_position.x < -38.0 or global_position.x > 38.0:
				global_position.x = clampf(global_position.x, -18.0, 18.0)
			if global_position.z < -56.0 or global_position.z > 56.0:
				global_position.z = clampf(global_position.z, -28.0, 28.0)

		# Live 8-way UAL1 Pro Skeletal Animation switching (strafe_left/right, strafe_back, crouch_left/right/back!)
		var move_spd := Vector2(velocity.x, velocity.z).length()
		if anim_player != null:
			var loc_vel: Vector3 = global_transform.basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
			var is_side_strafe := (move_spd > 0.6 and absf(loc_vel.x) > absf(loc_vel.z) * 0.85)
			var is_back_move := (move_spd > 0.6 and loc_vel.z > 0.45 and absf(loc_vel.z) >= absf(loc_vel.x) * 0.85)
			var target_a := "Idle"
			if move_spd > 0.6:
				if is_side_strafe:
					target_a = "schwarz/strafe_left" if (loc_vel.x < 0.0 and anim_player.has_animation(&"schwarz/strafe_left")) else ("schwarz/strafe_right" if anim_player.has_animation(&"schwarz/strafe_right") else "Run")
				elif is_back_move and anim_player.has_animation(&"schwarz/strafe_back"):
					target_a = "schwarz/strafe_back"
				else:
					target_a = "schwarz/jog" if anim_player.has_animation(&"schwarz/jog") else "Run"
			if hit_overlay_timer > 0.0 and current_anim.begins_with("schwarz/hit_"):
				target_a = current_anim
			elif shoot_anim_timer > 0.0 and current_anim in ["schwarz/punch_jab", "schwarz/punch_cross", "schwarz/gunfu_kick", "schwarz/sword_slash_l", "schwarz/sword_slash_r"]:
				target_a = current_anim
			elif schedule == "SCHED_RELOAD" and anim_player.has_animation(&"schwarz/reload_pistol"):
				target_a = "schwarz/reload_pistol"
			elif schedule == "SCHED_EVADE_DANGER" and move_spd > 0.6 and anim_player.has_animation(&"schwarz/sprint"):
				target_a = "schwarz/sprint"
			elif ai_state == "suppressed" and ai_role != "rusher" and enemy_type != "monster_rusher":
				if move_spd > 0.6:
					if is_side_strafe:
						target_a = "schwarz/crouch_left" if (loc_vel.x < 0.0 and anim_player.has_animation(&"schwarz/crouch_left")) else ("schwarz/crouch_right" if anim_player.has_animation(&"schwarz/crouch_right") else "schwarz/crouch_walk")
					elif is_back_move and anim_player.has_animation(&"schwarz/crouch_back"):
						target_a = "schwarz/crouch_back"
					elif anim_player.has_animation(&"schwarz/crouch_walk"):
						target_a = "schwarz/crouch_walk"
				elif anim_player.has_animation(&"schwarz/crouch_idle"):
					target_a = "schwarz/crouch_idle"
			elif schedule == "SCHED_FLANK" and move_spd > 1.2 and not is_side_strafe and anim_player.has_animation(&"schwarz/sprint"):
				target_a = "schwarz/sprint"
			elif shoot_anim_timer > 0.0 and move_spd <= 0.8 and anim_player.has_animation(&"schwarz/pistol_shoot"):
				target_a = "schwarz/pistol_shoot"
			elif telegraph_timer > 0.0 and move_spd <= 0.8 and anim_player.has_animation(&"schwarz/pistol_idle"):
				target_a = "schwarz/pistol_idle"
			# Grounding is baked into schwarz_anim_lib.tres Hips POSITION_3D tracks + runtime anti-clip floor clamp
			if rig_root != null and enemy_type != "drone":
				rig_root.position.y = lerpf(rig_root.position.y, 0.0, clampf(delta * 14.0, 0.0, 1.0))
				if is_on_floor() and not dying and not target_a.begins_with("schwarz/crouch_") and cached_skel != null:
					var min_fy: float = 999.0
					for fbn in ["mixamorig_LeftFoot", "mixamorig_RightFoot", "mixamorig_LeftToeBase", "mixamorig_RightToeBase", "mixamorig_LeftToe_End", "mixamorig_RightToe_End"]:
						var fbi: int = cached_skel.find_bone(fbn)
						if fbi >= 0:
							var fwy: float = (cached_skel.global_transform * cached_skel.get_bone_global_pose(fbi).origin).y
							if fwy < min_fy:
								min_fy = fwy
					if min_fy < global_position.y:
						rig_root.position.y += (global_position.y - min_fy)
			if target_a != current_anim and anim_player.has_animation(target_a):
				var blend_t := 0.40 if target_a.begins_with("schwarz/crouch_") else 0.10
				anim_player.play(target_a, blend_t)
				current_anim = target_a
			var is_loco := target_a in ["Run", "schwarz/jog", "schwarz/sprint", "schwarz/strafe_left", "schwarz/strafe_right", "schwarz/strafe_back", "schwarz/crouch_walk", "schwarz/crouch_left", "schwarz/crouch_right", "schwarz/crouch_back"]
			if is_loco:
				var ref_spd := 3.8
				if target_a == "schwarz/sprint":
					ref_spd = 5.6
				elif target_a in ["schwarz/strafe_left", "schwarz/strafe_right", "schwarz/strafe_back"]:
					ref_spd = 3.1
				elif target_a.begins_with("schwarz/crouch_"):
					ref_spd = 1.6
				var target_sc := clampf(move_spd / ref_spd, 0.25, 1.85)
				anim_player.speed_scale = lerpf(anim_player.speed_scale, target_sc, clampf(delta * 12.0, 0.0, 1.0))
			else:
				anim_player.speed_scale = 1.0

		# Audible marble footstep cue when a moving enemy is nearby (< 16m)
		if move_spd > 1.8 and is_on_floor() and main_ref != null and player_ref != null:
			enemy_step_timer -= delta
			if enemy_step_timer <= 0.0:
				enemy_step_timer = 0.44 if ai_role == "rusher" else 0.56
				if global_position.distance_to(player_ref.global_position) < 16.0 and randf() < 0.45:
					main_ref.play_sfx_at("footstep", global_position, -8.0, 26.0)

	# Red exclamation mark (!) telegraph above enemy's head (0.38s aim warning) before firing!
	var gun_pos := global_position + Vector3(0, 0.0 if enemy_type == "drone" else (2.05 if enemy_type == "assault_giant" else 1.45), 0)
	if burst_shots_left > 0 and enemy_type == "assault_giant":
		burst_shot_timer -= delta
		if burst_shot_timer <= 0.0:
			burst_shots_left -= 1
			burst_shot_timer = 0.11
			var b_speed := 115.0
			var b_drop := 2.8
			var b_gscale: float = main_ref.gravity_scale if main_ref != null else 1.0
			var b_dist := gun_pos.distance_to(burst_aim_target)
			var b_ft := b_dist / b_speed
			var b_lead := Vector3(player_ref.velocity.x, 0.0, player_ref.velocity.z) * (b_ft * 0.50) if player_ref != null else Vector3.ZERO
			var b_target := burst_aim_target + b_lead + Vector3(0, 0.5 * b_drop * b_gscale * b_ft * b_ft, 0)
			var b_dir := (b_target - gun_pos).normalized()
			b_dir = (b_dir + Vector3(randf_range(-0.018, 0.018), randf_range(-0.010, 0.010), randf_range(-0.018, 0.018))).normalized()
			main_ref.spawn_bullet(gun_pos, b_dir, false, 10.0 * dmg_mult, b_speed, b_drop)
			if main_ref != null:
				main_ref.play_sfx_at("rifle", gun_pos)
			if muzzle_tell != null:
				muzzle_tell.visible = true
				muzzle_tell.light_energy = 5.5
			recoil_follow_timer = 0.22
			shoot_anim_timer = 0.20
			if burst_shots_left <= 0:
				mag_ammo -= 3
				fire_timer = 1.25 * (0.75 if weapon_boosted else 1.0)
	elif telegraph_timer > 0.0:
		telegraph_timer -= delta
		if laser_mesh != null:
			laser_mesh.visible = true
			var pop_s := 1.0 + sin(clampf(telegraph_timer / 0.38, 0.0, 1.0) * PI) * 0.28
			laser_mesh.scale = Vector3.ONE * pop_s
		if muzzle_tell != null:
			muzzle_tell.visible = true
			muzzle_tell.light_energy = 2.8 + sin(clampf(telegraph_timer / 0.38, 0.0, 1.0) * PI) * 3.5
		if telegraph_timer <= 0.0:
			if laser_mesh != null:
				laser_mesh.visible = false
			if muzzle_tell != null:
				muzzle_tell.visible = false
				muzzle_tell.light_energy = 0.0
			var dmg := 9.0 * dmg_mult
			if enemy_type != "drone" and enemy_type != "support_drone":
				mag_ammo -= 1
			# Distinct weapon firing & SFX per enemy archetype!
			var base_cd := 1.05
			if enemy_type == "assault_giant":
				# Always fire crisp 3-round assault rifle burst!
				burst_aim_target = telegraph_target
				burst_shots_left = 3
				burst_shot_timer = 0.0
				base_cd = 1.25
			elif enemy_type == "shotgun_flanker":
				# Pump Shotgun: 5-pellet spread + booming shotgun SFX!
				for _pi in range(5):
					var s_dir := (telegraph_target - gun_pos).normalized() + Vector3(randf_range(-0.09, 0.09), randf_range(-0.045, 0.045), randf_range(-0.09, 0.09))
					main_ref.spawn_bullet(gun_pos, s_dir.normalized(), false, 6.0 * dmg_mult, 68.0, 4.8)
				if main_ref != null:
					main_ref.play_sfx_at("rocket", gun_pos)
				base_cd = 1.35
			else:
				var e_speed := 82.0
				var e_drop := 4.5
				var e_sfx := "shoot"
				var e_spread := 0.0
				if enemy_type == "heavy":
					# Assault Rifle: fast high-velocity rounds + rifle report!
					dmg = 12.0 * dmg_mult
					e_speed = 115.0
					e_drop = 2.8
					e_sfx = "rifle"
					base_cd = 0.78
				elif enemy_type == "super_heavy":
					# Heavy LMG: heavy suppression fire + booming roar!
					dmg = 15.0 * dmg_mult
					e_speed = 130.0
					e_drop = 2.2
					e_sfx = "rocket"
					e_spread = 0.03
					base_cd = 0.62
				elif enemy_type == "drone" or enemy_type == "support_drone":
					# Tactical pulse turret!
					dmg = 7.5 * dmg_mult
					e_speed = 95.0
					e_drop = 1.5
					e_sfx = "silenced"
					base_cd = 1.05
				elif enemy_type == "shield_breacher":
					# Riot Shield sidearm!
					dmg = 8.5 * dmg_mult
					e_speed = 78.0
					e_drop = 4.5
					e_sfx = "shoot"
					base_cd = 1.20
				var gscale: float = main_ref.gravity_scale if main_ref != null else 1.0
				var dist_t := gun_pos.distance_to(telegraph_target)
				var flight_t := dist_t / e_speed
				var lead_vel := Vector3.ZERO
				if player_ref != null:
					lead_vel = Vector3(player_ref.velocity.x, 0.0, player_ref.velocity.z) * (flight_t * clampf(0.55 + vet_precision_bonus, 0.55, 0.92))
				var blind_off := Vector3(randf_range(-1.8, 1.8), randf_range(-0.7, 0.7), randf_range(-1.8, 1.8)) if suppression >= 0.7 else Vector3.ZERO
				var comp_target := telegraph_target + lead_vel + blind_off + Vector3(0, 0.5 * e_drop * gscale * flight_t * flight_t, 0)
				var fire_dir := (comp_target - gun_pos).normalized()
				var eff_spread := e_spread * vet_spread_mult
				if eff_spread > 0.0:
					fire_dir = (fire_dir + Vector3(randf_range(-eff_spread, eff_spread), randf_range(-eff_spread * 0.5, eff_spread * 0.5), randf_range(-eff_spread, eff_spread))).normalized()
				main_ref.spawn_bullet(gun_pos, fire_dir, false, dmg, e_speed, e_drop)
				if main_ref != null:
					main_ref.play_sfx_at(e_sfx, gun_pos)
			recoil_follow_timer = 0.28 # Smooth damped follow-through recoil settle!
			shoot_anim_timer = 0.24 # Real pistol_shoot animation on standing/peeking enemies!
			if weapon_boosted and enemy_type == "trooper":
				base_cd *= 0.75 # Picked up dropped weapon bonus (trooper only so W30-W40 heavies stay fair!)
			if main_ref != null and main_ref.squad != null and main_ref.squad.has_method("is_cover_fire_needed") and main_ref.squad.is_cover_fire_needed():
				base_cd *= 0.65 # Squad covering fire while teammate flees grenade!
			fire_timer = base_cd * vet_firerate_mult
	else:
		if laser_mesh != null:
			laser_mesh.visible = false
		fire_timer -= delta
		var cam_lock_s: bool = main_ref != null and ((("bullet_cam_active" in main_ref) and main_ref.bullet_cam_active) or (("flow_phase" in main_ref) and int(main_ref.flow_phase) == 1))
		if not cam_lock_s and fire_timer <= 0.0 and not is_monster_skin() and (enemy_type == "drone" or (mag_ammo > 0 and schedule != "SCHED_RELOAD" and schedule != "SCHED_EVADE_DANGER" and suppression < 1.0)):
			var aim_pos := player_ref.global_position + Vector3(0, 1.25, 0)
			if main_ref != null and main_ref.squad != null and not cond_see_enemy and enemy_type != "drone":
				aim_pos = main_ref.squad.last_known_pos + Vector3(0, 1.25, 0)
			var space := get_world_3d().direct_space_state
			var q := PhysicsRayQueryParameters3D.create(gun_pos, aim_pos)
			q.collision_mask = 1 # World walls/pillars only
			var blocked := space.intersect_ray(q)
			if blocked.is_empty():
				telegraph_target = aim_pos
				var base_tg := 0.20 if enemy_type == "drone" else (0.42 if enemy_type in ["super_heavy", "assault_giant"] else (0.34 if enemy_type == "heavy" else 0.26))
				telegraph_timer = base_tg * vet_reaction_mult
			else:
				fire_timer = 0.22
