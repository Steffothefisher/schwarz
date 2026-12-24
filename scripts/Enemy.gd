extends CharacterBody3D
class_name Enemy

## Articulated 3D Enemy (Trooper / Heavy / Quadcopter Drone) with full environment
## collision, line-of-sight raycast, enemy separation, walk animation & 2.5x headshots.

var enemy_type: String = "trooper" # "trooper", "heavy", "super_heavy", "drone", "support_drone", "shield_breacher", "laser_sniper", "katana_ninja", "kamikaze", "shotgun_flanker"
var floor_tier: int = 1 # 1..10 vertical scaling tier (Spiral Tower Onion-Layer spec)
var dmg_mult: float = 1.0
var hp: float = 80.0
var weapon_boosted: bool = false
var enemy_shield_mesh: MeshInstance3D = null
var heal_beam_mesh: MeshInstance3D = null
var bomb_pack_mesh: MeshInstance3D = null
var ninja_katana_mesh: MeshInstance3D = null
var dodge_cd: float = 0.0
var kamikaze_beep_cd: float = 0.0
var kamikaze_exploded: bool = false
var ambush_active: bool = false
var max_hp: float = 80.0
var fire_timer: float = 1.2
var burst_shots_left: int = 0
var burst_shot_timer: float = 0.0
var burst_aim_target: Vector3 = Vector3.ZERO
var stun_timer: float = 0.0
var stumble_timer: float = 0.0
var stumble_side: float = 1.0
var flank_timer: float = 0.0
var flank_sign: float = 1.0
var ai_role: String = "suppressor" # "rusher" (~60%) or "suppressor" (~40%)
enum MoveRole { DIRECT, FLANK_LEFT, FLANK_RIGHT, COVER_HOP }
var move_role: MoveRole = MoveRole.DIRECT
var strafe_phase: float = 0.0
var hold_timer: float = 0.0
var ramp_climb_idx: int = -1 # 0=SW, 1=SO, 2=NW, 3=NO
var ramp_climb_t: float = 0.0
var ai_fsm_state: String = "CHASE" # Simple deterministic FSM: CHASE, FLANK, COVER, TELEGRAPH, FIRE, STAGGER, DEAD
var curve_angle: float = 0.0
var enemy_step_timer: float = 0.0
var muzzle_tell: OmniLight3D = null
var ai_state: String = "seek_cover" # Half-Life Schedules: "SCHED_TAKE_COVER", "SCHED_RANGE_ATTACK", "SCHED_FLANK", "SCHED_RELOAD", "SCHED_EVADE_DANGER"
var schedule: String = "SCHED_TAKE_COVER"
var cond_see_enemy: bool = false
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
	ai_role = "rusher" if (enemy_type == "super_heavy" or (enemy_type == "trooper" and randf() < 0.60)) else "suppressor"
	strafe_phase = randf() * TAU
	if enemy_type in ["katana_ninja", "shotgun_flanker"]:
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
	collision_mask = 1 | 4 # Collides with Schwarz Lobby walls/columns & other enemies!

	if enemy_type == "super_heavy":
		max_hp = 220.0 + float(maxi(0, p_wave - 15)) * 12.0
	elif enemy_type == "shield_breacher":
		max_hp = 110.0 + p_wave * 6.0
	elif enemy_type == "heavy":
		max_hp = 120.0 + p_wave * 8.0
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
	if main_ref != null and "game_mode" in main_ref and main_ref.game_mode == "all_guns":
		# Smooth damage curve: W1 = 0.45x, W10 = 0.81x, W20 = 1.20x, W30 = 1.60x, W40+ = 2.00x
		dmg_mult = clampf(0.45 + (float(maxi(1, p_wave) - 1) / 29.0) * 1.15, 0.45, 2.0)

	# Tight form-fitting Capsule collider matching actual silhouette
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	if enemy_type == "drone" or enemy_type == "support_drone":
		shape.radius = 0.56
		shape.height = 1.12
	elif enemy_type == "assault_giant":
		shape.radius = 0.54
		shape.height = 2.96
		col.position.y = 1.48
	elif enemy_type == "super_heavy":
		shape.radius = 0.50
		shape.height = 2.72
		col.position.y = 1.36
	elif enemy_type == "heavy":
		shape.radius = 0.42
		shape.height = 2.32
		col.position.y = 1.16
	else:
		shape.radius = 0.34
		shape.height = 1.98
		col.position.y = 0.99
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

	# Crisp red exclamation mark (!) telegraph above enemy's head before firing (MGS-style!)
	var alert_lbl := Label3D.new()
	alert_lbl.text = "!"
	alert_lbl.font_size = 112
	alert_lbl.pixel_size = 0.0085
	alert_lbl.modulate = Color(1.0, 0.14, 0.14, 1.0)
	alert_lbl.outline_modulate = Color(0.0, 0.0, 0.0, 0.9)
	alert_lbl.outline_size = 18
	alert_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	alert_lbl.no_depth_test = true
	alert_lbl.position = Vector3(0.0, 1.65 if enemy_type == "drone" else (4.02 if enemy_type == "assault_giant" else (3.72 if enemy_type == "super_heavy" else (3.25 if enemy_type == "heavy" else 2.88))), 0.0)
	alert_lbl.visible = false
	add_child(alert_lbl)
	laser_mesh = alert_lbl

	# Callout SFX only (floating text labels disabled per user request)
	callout_lbl = null

	# Subtle amber-red muzzle glint tell right before firing!
	muzzle_tell = OmniLight3D.new()
	muzzle_tell.position = Vector3(0.0, 0.0 if enemy_type == "drone" else 1.45, -0.55)
	muzzle_tell.light_color = Color(1.0, 0.36, 0.10)
	muzzle_tell.light_energy = 0.0
	muzzle_tell.omni_range = 5.0
	muzzle_tell.visible = false
	add_child(muzzle_tell)

	_build_hp_bar()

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
			vmat.emission = emis_col
			vmat.emission_energy_multiplier = 3.0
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

func _apply_enemy_mat(n: Node) -> void:
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		var mesh := mi.mesh
		if mesh != null:
			for s_idx in range(mesh.get_surface_count()):
				var orig_m: Material = mesh.surface_get_material(s_idx)
				if orig_m is StandardMaterial3D:
					var m: StandardMaterial3D = orig_m.duplicate()
					# Preserve Soldier.glb's real textures at full brightness with matte roughness & clear rim!
					m.albedo_color = Color(0.95, 0.98, 0.98) if enemy_type == "trooper" else (Color(1.0, 0.78, 0.70) if enemy_type == "super_heavy" else Color(1.0, 0.92, 0.78))
					m.roughness = 0.76
					m.metallic = 0.22 if enemy_type == "super_heavy" else 0.08
					m.clearcoat_enabled = false
					m.clearcoat = 0.0
					m.rim_enabled = true
					m.rim = 0.65 if enemy_type == "super_heavy" else 0.55
					m.rim_tint = 0.65
					var lobby_glow_m := 1.20 if (main_ref != null and "current_level" in main_ref and main_ref.current_level == "lobby") else 1.0
					m.emission_enabled = true
					m.emission = Color(0.88, 0.22, 0.28) * 0.28 if enemy_type == "trooper" else (Color(1.0, 0.28, 0.14) * 0.40 if enemy_type == "super_heavy" else Color(0.98, 0.55, 0.18) * 0.30)
					m.emission_energy_multiplier = 0.62 * lobby_glow_m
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
	if enemy_type == "drone" or head_node == null:
		return false
	var head_rad: float = 0.39 if enemy_type == "assault_giant" else (0.36 if enemy_type == "super_heavy" else (0.32 if enemy_type == "heavy" else 0.27))
	var head_center: Vector3 = head_node.global_position + Vector3(0, 0.08, 0)
	return hit_pos.distance_to(head_center) < head_rad

func promote_to_level2() -> void:
	# Veteran Level-2 enemy (replaces overflow beyond MAX_ENEMIES = 60!)
	max_hp *= 1.5
	hp = max_hp
	if main_ref != null and "game_mode" in main_ref and main_ref.game_mode == "all_guns":
		dmg_mult = 2.0 # Double enemy damage in all_guns mode!
	if rig_root != null:
		rig_root.scale *= 1.08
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

func _attach_enemy_weapon(scn_name: String, sc: float, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var wscn: PackedScene = load("res://assets/weapons/fc/" + scn_name)
	if wscn == null:
		return
	var wnode := wscn.instantiate() as Node3D
	if wnode == null:
		return
	wnode.scale = Vector3.ONE * sc
	wnode.rotation_degrees = rot_deg
	wnode.position = pos
	add_child(wnode)

func _build_archetype_gear() -> void:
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
			# Iconic blue 5-sided pentagonal Riot Shield blocking frontal non-headshot/non-leg fire!
			_attach_enemy_weapon("pistol_ph.scn", 0.70, Vector3(0.34, 1.22, -0.42))
			enemy_shield_mesh = MeshInstance3D.new()
			var sh_cyl := CylinderMesh.new()
			sh_cyl.radial_segments = 5
			sh_cyl.top_radius = 0.62
			sh_cyl.bottom_radius = 0.62
			sh_cyl.height = 0.08
			enemy_shield_mesh.mesh = sh_cyl
			var sh_mat := StandardMaterial3D.new()
			sh_mat.albedo_color = Color(0.14, 0.48, 0.98)
			sh_mat.metallic = 0.55
			sh_mat.roughness = 0.25
			sh_mat.emission_enabled = true
			sh_mat.emission = Color(0.16, 0.52, 1.0)
			sh_mat.emission_energy_multiplier = 0.55
			enemy_shield_mesh.material_override = sh_mat
			enemy_shield_mesh.rotation_degrees = Vector3(90.0, 0.0, 18.0)
			enemy_shield_mesh.position = Vector3(0.0, 1.24, -0.68)
			add_child(enemy_shield_mesh)
		"katana_ninja":
			# Real Styloo katana blade held forward!
			var k_res: Mesh = load("res://assets/weapons/styloo/katana.res")
			if k_res != null:
				ninja_katana_mesh = MeshInstance3D.new()
				ninja_katana_mesh.mesh = k_res
				var kmat := StandardMaterial3D.new()
				kmat.albedo_color = Color(0.86, 0.90, 0.94)
				kmat.metallic = 0.96
				kmat.roughness = 0.14
				ninja_katana_mesh.material_override = kmat
				ninja_katana_mesh.scale = Vector3.ONE * 112.5 # 50% smaller than 225.0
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
	# 1. Riot-Shield Breacher blocks frontal mid-body hits (shoot feet, flank, or use explosives!)
	if enemy_type == "shield_breacher" and enemy_shield_mesh != null and not is_headshot and (hit_pos == Vector3.ZERO or (hit_pos.y - global_position.y) > 0.72):
		var fwd := -global_transform.basis.z
		if hit_dir.length_squared() > 0.01 and hit_dir.normalized().dot(fwd) < -0.25:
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
	hp -= eff_amount
	hit_flash = 0.08 # Crisp 0.08s bright hit-flash on every hit
	hit_overlay_timer = 0.30 # 0.25–0.35s stagger reaction window
	hit_overlay_side = 1.0 if randf() > 0.5 else -1.0
	squash_y = 0.82 # Crisp impact compression!
	fire_timer = maxf(fire_timer, 0.30) # Crisp 0.30s shooting pause on hit!
	if not dying:
		ai_fsm_state = "STAGGER"
	cond_heavy_damage = true
	stun_timer = max(stun_timer, 0.32 if is_headshot else 0.26)
	# Realistic hit stagger flinch backward along shot direction (extra strong for Nailgun, zero for Fire!)
	var is_fire := (last_hit_kind == "fire")
	if enemy_type != "drone" and not is_fire:
		var back := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else ((global_position - player_ref.global_position).normalized() if player_ref != null else Vector3.ZERO)
		var kb := 16.0 if last_hit_kind == "nail" else (5.5 if is_headshot else 3.2)
		velocity += Vector3(back.x, 0, back.z) * kb

	# Limb dismemberment:
	# - Accumulates full unscaled weapon damage per limb (limb_damage):
	#   hands/feet/toes >= 20, forearms/shins >= 30, upper arms/shoulders/thighs >= 40!
	# - Also severs on kill (hp <= 0.0), headshot, or Nailgun ("nail").
	if enemy_type != "drone" and rig_root != null and (hp <= 0.0 or is_headshot or is_leg_hit or last_hit_kind == "nail" or amount >= 15.0):
		var dskel := _find_skeleton(rig_root)
		if dskel != null:
			if is_headshot and (hp <= 0.0 or amount >= 32.0):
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
		hp_bar_root.visible = false
		if main_ref != null and main_ref.squad != null:
			main_ref.squad.release_all(get_instance_id())
		_spawn_ragdoll(burst_pos, hit_dir, is_headshot)
		if main_ref != null:
			main_ref.on_enemy_killed(self, is_headshot)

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
	if limb_key == "head" and head_node != null:
		head_node.visible = false
	# Instant death on headshot, fatal core sever (hips/spine/chest/neck), or losing BOTH legs/feet (no limbless living torsos!)
	if limb_key == "head" or limb_key in ["hips", "spine", "chest", "upper_chest", "neck"]:
		hp = 0.0
	var left_leg_gone := severed_limbs.has("left_leg") or severed_limbs.has("left_shin") or severed_limbs.has("left_foot")
	var right_leg_gone := severed_limbs.has("right_leg") or severed_limbs.has("right_shin") or severed_limbs.has("right_foot")
	if left_leg_gone and right_leg_gone:
		hp = 0.0

	# Spawn flying physics severed limb chunk (Jolt Physics!)
	var rb := RigidBody3D.new()
	rb.collision_layer = 8 # Shootable severed limb chunk!
	rb.collision_mask = 1
	rb.mass = 0.55
	rb.position = hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0, 1.3, 0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = chunk_size
	cs.shape = bs
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = chunk_size
	mi.mesh = bm
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.32, 0.06, 0.06)
	cmat.roughness = 0.42
	mi.material_override = cmat
	rb.add_child(mi)
	get_parent().add_child(rb)
	var idir := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)).normalized()
	if last_hit_kind == "nail":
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

func _spawn_ragdoll(hit_pos: Vector3, hit_dir: Vector3 = Vector3.ZERO, is_headshot: bool = false) -> void:
	if anim_player != null:
		anim_player.stop()
	# Transfer enemy mesh into a real physics RigidBody3D driven by the EXACT bullet impact point & direction!
	var rb := RigidBody3D.new()
	rb.collision_layer = 8 # Shootable ragdoll layer so bullets push & dismember dead bodies!
	rb.collision_mask = 1 # World floor, columns & walls
	rb.set_meta("dismember_owner", self)
	rb.mass = 2.4 if enemy_type == "super_heavy" else (1.8 if enemy_type == "heavy" else 1.2)
	if main_ref != null and "debris_phys" in main_ref and main_ref.debris_phys != null:
		rb.physics_material_override = main_ref.debris_phys
	rb.position = global_position + Vector3(0, 1.0, 0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.85
	cs.shape = cap
	rb.add_child(cs)
	get_parent().add_child(rb)

	# Reparent visual rig onto the physics ragdoll body
	var old_parent := rig_root.get_parent()
	if old_parent != null:
		old_parent.remove_child(rig_root)
	rig_root.position = Vector3(0, -0.95, 0)
	rb.add_child(rig_root)

	# Exact shot direction & lever-arm offset from center of mass!
	var impulse_dir := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector3.ZERO
	if impulse_dir == Vector3.ZERO:
		if player_ref != null:
			impulse_dir = (global_position - player_ref.global_position).normalized()
		else:
			impulse_dir = Vector3(randf_range(-1, 1), 0.25, randf_range(-1, 1)).normalized()
	var is_nail := (last_hit_kind == "nail")
	var is_fire := (last_hit_kind == "fire")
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
		hit_flash -= delta
		body_mat.emission_energy_multiplier = 2.6
		for em in enemy_mats:
			em.emission_energy_multiplier = 3.2
	else:
		body_mat.emission_energy_multiplier = 1.05 if enemy_type != "drone" else 1.25
		for em in enemy_mats:
			em.emission_energy_multiplier = 0.65

	# Smooth spring-back active-ragdoll bone flinch while enemy is still alive
	if hit_recoil_timer > 0.0 and hit_recoil_skel != null and is_instance_valid(hit_recoil_skel):
		hit_recoil_timer = maxf(0.0, hit_recoil_timer - delta)
		var bidx := hit_recoil_skel.find_bone(hit_recoil_bone)
		if bidx >= 0:
			var w := hit_recoil_timer / 0.28
			var cur_q := hit_recoil_skel.get_bone_pose_rotation(bidx)
			hit_recoil_skel.set_bone_pose_rotation(bidx, cur_q * Quaternion.from_euler(hit_recoil_euler * minf(1.2, w)))

	# Keep any severed limbs hidden (scale 0.001) even while AnimationPlayer plays Idle/Run
	if not severed_limbs.is_empty() and rig_root != null:
		var sskel := _find_skeleton(rig_root)
		if sskel != null:
			for lk in severed_limbs.keys():
				sskel.set_bone_pose_scale(int(severed_limbs[lk]), Vector3.ONE * 0.001)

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

		# Hard anti-void safety net: never let an enemy tunnel even slightly below the floor!
		if global_position.y < (-3.0 if (main_ref != null and main_ref.current_level == "spiral") else -0.15) and enemy_type != "drone" and enemy_type != "support_drone":
			global_position.y = 0.1
			velocity.y = maxf(velocity.y, 0.0)
			if global_position.x < -38.0 or global_position.x > 38.0:
				global_position.x = clampf(global_position.x, -18.0, 18.0)
			if global_position.z < -56.0 or global_position.z > 56.0:
				global_position.z = clampf(global_position.z, -28.0, 28.0)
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

		# Hard anti-void safety net: never let an enemy tunnel even slightly below the floor!
		if global_position.y < (-3.0 if (main_ref != null and main_ref.current_level == "spiral") else -0.15) and enemy_type != "drone" and enemy_type != "support_drone":
			global_position.y = 0.1
			velocity.y = maxf(velocity.y, 0.0)
			if global_position.x < -38.0 or global_position.x > 38.0:
				global_position.x = clampf(global_position.x, -18.0, 18.0)
			if global_position.z < -56.0 or global_position.z > 56.0:
				global_position.z = clampf(global_position.z, -28.0, 28.0)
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
		if current_anim == "schwarz/crouch_idle":
			tgt_y = -0.52 * base_sc # Exact measured toe grounding for crouch_idle (min_foot_y=0.532, idle toe=0.014)
		elif current_anim == "schwarz/crouch_walk":
			tgt_y = -0.49 * base_sc # Exact measured toe grounding for crouch_walk (min_foot_y=0.503, idle toe=0.014)
		rig_root.rotation.x = lerpf(rig_root.rotation.x, tgt_rx, ease_w)
		rig_root.rotation.z = lerpf(rig_root.rotation.z, tgt_rz, ease_w)
		rig_root.position.y = lerpf(rig_root.position.y, tgt_y, ease_w)
		squash_y = lerpf(squash_y, tgt_sy, ease_w)
		var sc_xz: float = base_sc / sqrt(maxf(0.5, squash_y))
		rig_root.scale = Vector3(sc_xz, base_sc * squash_y, sc_xz)

		# Secondary motion on upper body / right weapon arm during anticipation & recoil!
		var pskel := _find_skeleton(rig_root)
		if pskel != null:
			var sp_idx := pskel.find_bone("mixamorig_Spine2")
			if sp_idx >= 0:
				var sq := pskel.get_bone_pose_rotation(sp_idx)
				var sp_twist := clampf(-turn_lag * 0.22, -0.28, 0.28)
				var sp_pitch := -0.16 if telegraph_timer > 0.0 else (0.28 * (recoil_follow_timer / 0.28) if recoil_follow_timer > 0.0 else 0.0)
				pskel.set_bone_pose_rotation(sp_idx, sq * Quaternion.from_euler(Vector3(sp_pitch, sp_twist, 0.0)))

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
		if ndist < 2.6 and fire_timer <= 0.0:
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

	# 1. Riot-Shield Breacher holds shield stance when idle/moving!
	if enemy_type == "shield_breacher" and anim_player != null and anim_player.has_animation("schwarz/shield_idle") and current_anim != "schwarz/shield_idle" and stun_timer <= 0.0:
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
		var spd := 5.6
		velocity.x = move_dir.x * spd if flat_dist > 9.0 else 0.0
		velocity.z = move_dir.z * spd if flat_dist > 9.0 else 0.0
		velocity.y = ((player_ref.global_position.y + 6.5) - global_position.y) * 1.4
		move_and_slide()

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
		var bt_enemy_scale: float = lerpf(1.0, 0.55, main_ref.bt_blend) if (main_ref != null and "bt_blend" in main_ref) else 1.0
		var spd := (3.3 if enemy_type == "heavy" else 4.9) * (0.32 if stumble_timer > 0.0 else 1.0) * bt_enemy_scale
		var sq: Node = main_ref.squad if main_ref != null else null
		var my_id := get_instance_id()

		# 1. Evaluate Half-Life / Source Engine CONDITIONS
		var gun_o := global_position + Vector3(0, 1.45, 0)
		var p_eye := player_ref.global_position + Vector3(0, 1.25, 0)
		var los_sp := get_world_3d().direct_space_state
		var los_q := PhysicsRayQueryParameters3D.create(gun_o, p_eye)
		los_q.collision_mask = 1
		cond_see_enemy = los_sp.intersect_ray(los_q).is_empty()
		if cond_see_enemy and sq != null:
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
		elif cond_heavy_damage:
			cond_heavy_damage = false
			cover_pillar = _pick_cover_pillar()
			schedule = "SCHED_TAKE_COVER"
			ai_state = "seek_cover"
			state_timer = randf_range(1.1, 1.8)
			if radio_cooldown <= 0.0:
				radio_cooldown = 3.8
				_say_callout("TAKING COVER!", Color(1.0, 0.65, 0.25), "radio")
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
		var target_pt: Vector3 = sq.last_known_pos if (sq != null and not cond_see_enemy) else player_ref.global_position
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
				if cover_pillar != null:
					target_pt = _compute_cover_spot(cover_pillar, false)
					wants_move = global_position.distance_to(Vector3(target_pt.x, global_position.y, target_pt.z)) > 1.2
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
			if not r_sp.is_empty() and p_on_balc and global_position.y < float(r_sp["y"]) - 1.0 and enemy_type != "drone" and enemy_type != "support_drone":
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
				if wp_dist < 2.8:
					ramp_climb_t = minf(1.0, ramp_climb_t + 0.14)
					if ramp_climb_t >= 1.0:
						ramp_climb_idx = -1
				target_pt = wp
				wants_move = true
			elif ramp_climb_idx >= 0 and (not p_on_balc or global_position.y >= float(r_sp.get("y", 6.0)) - 1.0):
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
				var sep_w: float = 1.75 if ramp_climb_idx >= 0 else 3.5 # Halve separation on spiral ramps so 1.5x giants don't wedge!
				sep += diff.normalized() * (((2.8 - dist) / 2.8) * sep_w)

		velocity.x = (steer_dir.x * spd if wants_move else 0.0) + sep.x
		velocity.z = (steer_dir.z * spd if wants_move else 0.0) + sep.z
		if not is_on_floor():
			var eg: float = main_ref.gravity_scale if main_ref != null else 1.0
			velocity.y -= 28.0 * eg * delta
		elif want_balcony_jump or (is_on_wall() and global_position.y > 3.2 and player_ref.global_position.y < 2.5):
			velocity.y = 9.5 # Crisp vault jump cleanly over the 0.95m balcony railing!
			velocity.x = move_dir.x * 8.5
			velocity.z = move_dir.z * 8.5
		else:
			velocity.y = 0.0
		move_and_slide()

		# Hard anti-void safety net: never let an enemy tunnel even slightly below the floor!
		if global_position.y < (-3.0 if (main_ref != null and main_ref.current_level == "spiral") else -0.15) and enemy_type != "drone" and enemy_type != "support_drone":
			global_position.y = 0.1
			velocity.y = maxf(velocity.y, 0.0)
			if global_position.x < -38.0 or global_position.x > 38.0:
				global_position.x = clampf(global_position.x, -18.0, 18.0)
			if global_position.z < -56.0 or global_position.z > 56.0:
				global_position.z = clampf(global_position.z, -28.0, 28.0)

		# Smooth crossfade Skeletal Animation switching using Soldier.glb + retargeted Quaternius UAL1/UAL2!
		var move_spd := Vector2(velocity.x, velocity.z).length()
		if anim_player != null:
			var target_a := "Run" if move_spd > 0.6 else "Idle"
			if hit_overlay_timer > 0.0 and current_anim.begins_with("schwarz/hit_"):
				target_a = current_anim # Let brief hit stagger play through!
			elif schedule == "SCHED_RELOAD" and anim_player.has_animation(&"schwarz/reload_pistol"):
				target_a = "schwarz/reload_pistol"
			elif schedule == "SCHED_EVADE_DANGER" and move_spd > 0.6 and anim_player.has_animation(&"schwarz/sprint"):
				target_a = "schwarz/sprint" # Panic-sprint away from grenades/stickies instead of floating crouch-walk!
			elif ai_state == "suppressed":
				if move_spd > 0.6 and anim_player.has_animation(&"schwarz/crouch_walk"):
					target_a = "schwarz/crouch_walk"
				elif anim_player.has_animation(&"schwarz/crouch_idle"):
					target_a = "schwarz/crouch_idle"
			elif schedule == "SCHED_FLANK" and move_spd > 1.2 and anim_player.has_animation(&"schwarz/sprint"):
				target_a = "schwarz/sprint" # Fixed world-delta retargeted sprint!
			elif shoot_anim_timer > 0.0 and move_spd <= 1.2 and anim_player.has_animation(&"schwarz/pistol_shoot"):
				target_a = "schwarz/pistol_shoot"
			elif telegraph_timer > 0.0 and move_spd <= 0.6 and anim_player.has_animation(&"schwarz/pistol_idle"):
				target_a = "schwarz/pistol_idle"
			if target_a != current_anim and anim_player.has_animation(target_a):
				anim_player.play(target_a, 0.10) # Snappy 0.10s crossfade!
				current_anim = target_a
			# Do NOT multiply by Engine.time_scale here (AnimationPlayer already scales with Engine.time_scale automatically!)
			var flank_boost: float = 1.22 if schedule == "SCHED_FLANK" else 1.0
			anim_player.speed_scale = clampf((move_spd / 4.2) * flank_boost, 0.72, 1.55) if target_a == "Run" else 1.0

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
					lead_vel = Vector3(player_ref.velocity.x, 0.0, player_ref.velocity.z) * (flight_t * 0.55)
				var blind_off := Vector3(randf_range(-1.8, 1.8), randf_range(-0.7, 0.7), randf_range(-1.8, 1.8)) if suppression >= 0.7 else Vector3.ZERO
				var comp_target := telegraph_target + lead_vel + blind_off + Vector3(0, 0.5 * e_drop * gscale * flight_t * flight_t, 0)
				var fire_dir := (comp_target - gun_pos).normalized()
				if e_spread > 0.0:
					fire_dir = (fire_dir + Vector3(randf_range(-e_spread, e_spread), randf_range(-e_spread * 0.5, e_spread * 0.5), randf_range(-e_spread, e_spread))).normalized()
				main_ref.spawn_bullet(gun_pos, fire_dir, false, dmg, e_speed, e_drop)
				if main_ref != null:
					main_ref.play_sfx_at(e_sfx, gun_pos)
			recoil_follow_timer = 0.28 # Smooth damped follow-through recoil settle!
			shoot_anim_timer = 0.24 # Real pistol_shoot animation on standing/peeking enemies!
			if weapon_boosted and enemy_type == "trooper":
				base_cd *= 0.75 # Picked up dropped weapon bonus (trooper only so W30-W40 heavies stay fair!)
			if main_ref != null and main_ref.squad != null and main_ref.squad.has_method("is_cover_fire_needed") and main_ref.squad.is_cover_fire_needed():
				base_cd *= 0.65 # Squad covering fire while teammate flees grenade!
			fire_timer = base_cd
	else:
		if laser_mesh != null:
			laser_mesh.visible = false
		fire_timer -= delta
		if fire_timer <= 0.0 and (enemy_type == "drone" or (mag_ammo > 0 and schedule != "SCHED_RELOAD" and schedule != "SCHED_EVADE_DANGER" and suppression < 1.0)):
			var aim_pos := player_ref.global_position + Vector3(0, 1.25, 0)
			if main_ref != null and main_ref.squad != null and not cond_see_enemy and enemy_type != "drone":
				aim_pos = main_ref.squad.last_known_pos + Vector3(0, 1.25, 0)
			var space := get_world_3d().direct_space_state
			var q := PhysicsRayQueryParameters3D.create(gun_pos, aim_pos)
			q.collision_mask = 1 # World walls/pillars only
			var blocked := space.intersect_ray(q)
			if blocked.is_empty():
				telegraph_target = aim_pos
				telegraph_timer = 0.20 if enemy_type == "drone" else (0.42 if enemy_type in ["super_heavy", "assault_giant"] else (0.34 if enemy_type == "heavy" else 0.26))
			else:
				fire_timer = 0.22
