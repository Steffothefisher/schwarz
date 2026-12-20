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
var bullet_time: float = 250.0
var max_bullet_time: float = 250.0
var biomass: float = 0.0
var grenades: int = 5
var rockets: int = 5
var painkillers: int = 2
var weapon: String = "pistols" # "pistols", "claws", "hammer", "rocket"

var jumps_left: int = 2
var wall_running: bool = false
var wall_normal: Vector3 = Vector3.ZERO
var wall_kick_lock: float = 0.0
var shootdodge_timer: float = 0.0
var slide_timer: float = 0.0
var zip_active: bool = false
var zip_target: Vector3 = Vector3.ZERO
var zip_cable_mesh: MeshInstance3D = null
var roll_timer: float = 0.0
var roll_duration: float = 0.68
var roll_dir_x: float = 0.0 # +1 backward dive, -1 forward dive (Max Payne horizontal pose)
var roll_dir_z: float = 0.0 # +1 left side dive, -1 right side dive
var player_skel: Skeleton3D = null
var player_ragdoll: RigidBody3D = null
var gunfu_cooldown: float = 0.0
var throw_cooldown: float = 0.0
var fire_cooldown: float = 0.0
var recoil: float = 0.0
var shake: float = 0.0
var gun_hand: float = 1.0
var footstep_timer: float = 0.0
var wall_dust_timer: float = 0.0
var anim_time: float = 0.0
var cam_yaw: float = 0.0
var cam_pitch: float = -0.1
var cam_roll: float = 0.0
var bt_active: bool = false
var sniper_scoped: bool = false
var infinite_bt: bool = false
var infinite_fire: bool = false

var cam_pivot: Node3D = null
var spring_arm: SpringArm3D = null
var camera: Camera3D = null
var rig_root: Node3D = null
var anim_player: AnimationPlayer = null
var current_anim: String = ""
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
var rocket_model: Node3D = null
var left_leg: Node3D = null
var right_leg: Node3D = null
var accent_mat: StandardMaterial3D = null
var muzzle_light: OmniLight3D = null
var muzzle_flash_mesh: MeshInstance3D = null
var muzzle_timer: float = 0.0

func setup(p_main: Node) -> void:
	main_ref = p_main
	collision_layer = 2 # Player
	collision_mask = 1 # World

	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.52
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

	# Real rigged & skeletal-animated 3D humanoid model (Xbot.glb)!
	var xbot_scene: PackedScene = load("res://assets/models/Xbot.glb")
	var skel: Skeleton3D = null
	if xbot_scene != null:
		var model: Node3D = xbot_scene.instantiate()
		model.scale = Vector3.ONE * 1.18
		model.rotation_degrees.y = 180.0 # Face forward (-Z)
		rig_root.add_child(model)
		_tint_player_meshes(model)
		skel = _find_skeleton(model)
		player_skel = skel
		if skel != null:
			_attach_trenchcoat_and_shades(skel)
		anim_player = _find_anim_player(model)
		if anim_player != null and anim_player.has_animation("idle"):
			var idle_a := anim_player.get_animation("idle")
			if idle_a != null:
				idle_a.loop_mode = Animation.LOOP_LINEAR
			if anim_player.has_animation("run"):
				var run_a := anim_player.get_animation("run")
				if run_a != null:
					run_a.loop_mode = Animation.LOOP_LINEAR
			anim_player.play("idle")
			current_anim = "idle"

	# Attach weapons directly to Xbot's Mixamo hand bones so they never float in mid-air!
	left_weapon = Node3D.new()
	right_weapon = Node3D.new()

	if skel != null and skel.find_bone("mixamorig_LeftHand") >= 0 and skel.find_bone("mixamorig_RightHand") >= 0:
		left_hand_attach = BoneAttachment3D.new()
		left_hand_attach.bone_name = "mixamorig_LeftHand"
		skel.add_child(left_hand_attach)
		left_hand_attach.add_child(left_weapon)
		left_weapon.position = weapon_base_offset
		left_weapon.rotation_degrees = Vector3(0.0, 0.0, 0.0)

		right_hand_attach = BoneAttachment3D.new()
		right_hand_attach.bone_name = "mixamorig_RightHand"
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

	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.92, 0.42)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 11.0
	muzzle_light.position = Vector3(0.4, 1.45, -1.2)
	rig_root.add_child(muzzle_light)

	# Additive muzzle-flash glow star visible on every shot
	muzzle_flash_mesh = MeshInstance3D.new()
	var mq := QuadMesh.new()
	mq.size = Vector2(0.28, 0.28)
	muzzle_flash_mesh.mesh = mq
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mmat.albedo_color = Color(1.0, 0.94, 0.58, 0.45)
	muzzle_flash_mesh.material_override = mmat
	muzzle_flash_mesh.position = muzzle_light.position
	muzzle_flash_mesh.visible = false
	rig_root.add_child(muzzle_flash_mesh)

	# Sleek tensioned Zipline / Grapple Cable mesh (shown while zipping with Strg/Ctrl!)
	zip_cable_mesh = MeshInstance3D.new()
	var zcyl := CylinderMesh.new()
	zcyl.top_radius = 0.022
	zcyl.bottom_radius = 0.022
	zcyl.height = 1.0
	zip_cable_mesh.mesh = zcyl
	var zmat := StandardMaterial3D.new()
	zmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	zmat.albedo_color = Color(0.28, 0.96, 0.72)
	zmat.emission_enabled = true
	zmat.emission = Color(0.22, 0.95, 0.68)
	zmat.emission_energy_multiplier = 2.0
	zip_cable_mesh.material_override = zmat
	zip_cable_mesh.visible = false
	get_parent().add_child.call_deferred(zip_cable_mesh)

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
		shades_mat.rim = 1.0
		var shades := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.18, 0.042, 0.045)
		shades.mesh = sbm
		shades.position = Vector3(0.0, 0.09, 0.095)
		shades.material_override = shades_mat
		head_att.add_child(shades)

	# Draped dark-green trenchcoat skirt with vertical folds attached to hips
	var coat_mat := StandardMaterial3D.new()
	coat_mat.albedo_color = Color(0.025, 0.09, 0.055)
	coat_mat.metallic = 0.32
	coat_mat.roughness = 0.38
	coat_mat.normal_enabled = true
	coat_mat.normal_texture = _build_coat_fold_normal()
	coat_mat.normal_scale = 0.95
	coat_mat.rim_enabled = true
	coat_mat.rim = 1.0
	coat_mat.rim_tint = 0.85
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
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.025, 0.13, 0.07) # Deep dark emerald-charcoal coat
		mat.metallic = 0.56
		mat.roughness = 0.28
		mat.clearcoat_enabled = true
		mat.clearcoat = 0.35
		mat.clearcoat_roughness = 0.22
		mat.normal_enabled = true
		mat.normal_texture = fold_norm
		mat.normal_scale = 0.65
		mat.emission_enabled = true
		mat.emission = Color(0.06, 0.38, 0.2) # Crisp dark-green silhouette glow
		mat.emission_energy_multiplier = 0.42
		mat.rim_enabled = true
		mat.rim = 1.0
		mat.rim_tint = 0.92
		mi.material_override = mat
	for c in n.get_children():
		_tint_player_meshes_rec(c, fold_norm)

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r != null:
			return r
	return null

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
	cam_pivot.position = Vector3(0.82, 1.72, 0.0) # Over-the-right-shoulder pivot!
	add_child(cam_pivot)

	spring_arm = SpringArm3D.new()
	spring_arm.spring_length = 3.7
	spring_arm.collision_mask = 1 # World walls/pillars prevent clipping!
	spring_arm.margin = 0.25
	cam_pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.fov = 68.0
	camera.current = true
	spring_arm.add_child(camera)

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
	weapon = w
	var col := Color(0.22, 0.74, 0.97)
	var sc := Vector3.ONE
	if w == "mg":
		col = Color(0.95, 0.72, 0.16)
		sc = Vector3(1.15, 1.15, 1.35)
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
	elif w == "rocket":
		col = Color(0.18, 0.85, 0.42)
		sc = Vector3(2.0, 2.0, 3.4)
	accent_mat.albedo_color = col
	accent_mat.emission = col
	var w_is_heavy := (w == "rocket" or w == "mg" or w == "sniper" or w == "nailgun")
	if left_pistol_model != null:
		left_pistol_model.visible = not w_is_heavy
	if right_pistol_model != null:
		right_pistol_model.visible = not w_is_heavy
	if rocket_model != null:
		rocket_model.visible = w_is_heavy
	left_weapon.scale = sc
	right_weapon.scale = Vector3.ONE if w_is_heavy else sc
	if main_ref != null and main_ref.hud != null:
		main_ref.hud.set_active_weapon(w)

func _unhandled_input(event: InputEvent) -> void:
	if main_ref == null or not main_ref.is_running or main_ref.is_paused or main_ref.is_game_over:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var fov_scale: float = clampf(camera.fov / 68.0, 0.15, 1.2) if camera != null else 1.0
		var sens: float = (main_ref.mouse_sensitivity if main_ref != null else 1.0) * fov_scale
		cam_yaw -= event.relative.x * 0.0024 * sens
		cam_pitch = clampf(cam_pitch - event.relative.y * 0.0022 * sens, -1.05, 1.05)

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
		_throw_grenade()

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				_handle_jump()
			KEY_E:
				_trigger_shootdodge()
			KEY_R:
				_start_reload()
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
			KEY_G:
				_throw_grenade()
			KEY_C:
				main_ref.try_consume_orb(global_position)
			KEY_X:
				_trigger_devastator()
			KEY_H:
				_use_painkiller()
			KEY_P:
				toggle_infinite_bt()
			KEY_O:
				toggle_infinite_fire()
			KEY_CTRL:
				_toggle_zipline()
			KEY_F:
				_trigger_gunfu()
			KEY_T:
				_throw_weapon()
			KEY_N:
				if main_ref != null and main_ref.sfx != null:
					var tname: String = main_ref.sfx.next_track()
					main_ref.show_banner("TRACK: " + tname, Color(0.32, 0.92, 0.72))
			KEY_M:
				if main_ref != null and main_ref.sfx != null:
					var muted: bool = main_ref.sfx.toggle_music_mute()
					main_ref.show_banner("MUSIK: AUS [M]" if muted else "MUSIK: AN [M]", Color(0.75, 0.85, 0.92))
			KEY_B:
				if main_ref != null and main_ref.hud != null:
					var on: bool = main_ref.hud.toggle_bodycam()
					main_ref.show_banner("BODYCAM-LOOK: AN [B]" if on else "BODYCAM-LOOK: AUS [B]", Color(0.95, 0.35, 0.35) if on else Color(0.75, 0.85, 0.92))

func _handle_jump() -> void:
	if zip_active:
		zip_active = false
		if zip_cable_mesh != null:
			zip_cable_mesh.visible = false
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
		main_ref.play_sfx("wall_kick")
		main_ref.show_banner("WALL-KICK!", Color(0.98, 0.45, 0.45))
		main_ref.spawn_shockwave(global_position, Color(0.95, 0.25, 0.25), 2.4)
		return
	if is_on_floor():
		velocity.y = 13.5
		jumps_left = 1
		_start_jump_roll()
		main_ref.play_sfx("jump")
		return
	if jumps_left > 0:
		velocity.y = 12.6
		jumps_left -= 1
		_start_jump_roll()
		main_ref.play_sfx("double_jump")
		main_ref.show_banner("DOUBLE JUMP!", Color(0.22, 0.74, 0.97))
		main_ref.spawn_shockwave(global_position, Color(0.22, 0.74, 0.97), 2.6)

func _start_jump_roll() -> void:
	roll_dir_x = 0.0
	roll_dir_z = 0.0
	if Input.is_key_pressed(KEY_W):
		roll_dir_x = -1.0 # Forward horizontal dive!
	elif Input.is_key_pressed(KEY_S):
		roll_dir_x = 1.0 # Iconic backward dive!
	if Input.is_key_pressed(KEY_A):
		roll_dir_z = 1.0 # Side dive left!
	elif Input.is_key_pressed(KEY_D):
		roll_dir_z = -1.0 # Side dive right!
	if roll_dir_x != 0.0 or roll_dir_z != 0.0:
		roll_timer = roll_duration
		main_ref.spawn_smoke_puff(global_position + Vector3(0, 0.25, 0), 0.32, Color(0.85, 0.9, 0.88, 0.12))

func toggle_infinite_bt() -> void:
	infinite_bt = not infinite_bt
	if infinite_bt:
		bullet_time = max_bullet_time
		main_ref.play_sfx("double_jump")
		main_ref.show_banner("UNENDLICH BULLET TIME: AN [P]", Color(0.22, 0.88, 1.0))
	else:
		main_ref.show_banner("UNENDLICH BULLET TIME: AUS [P]", Color(0.75, 0.82, 0.9))

func toggle_infinite_fire() -> void:
	infinite_fire = not infinite_fire
	if infinite_fire:
		reload_timer = 0.0
		ammo = max_ammo
		main_ref.play_sfx("reload")
		main_ref.show_banner("DAUERFEUER OHNE NACHLADEN: AN [O]", Color(0.98, 0.78, 0.16))
	else:
		main_ref.show_banner("DAUERFEUER OHNE NACHLADEN: AUS [O]", Color(0.75, 0.82, 0.9))

func _toggle_zipline() -> void:
	if zip_active:
		zip_active = false
		if zip_cable_mesh != null:
			zip_cable_mesh.visible = false
		return
	var vp := get_viewport().get_visible_rect().size * 0.5
	var ray_from := camera.project_ray_origin(vp)
	var ray_dir := camera.project_ray_normal(vp)
	var q := PhysicsRayQueryParameters3D.create(ray_from, ray_from + ray_dir * 95.0)
	q.collision_mask = 1 # World walls, pillars, balconies & ceiling
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		main_ref.show_banner("KEIN ZIPLINE-ANKER!", Color(0.75, 0.8, 0.88))
		return
	zip_target = hit["position"]
	zip_active = true
	wall_running = false
	slide_timer = 0.0
	main_ref.play_sfx("wall_kick")
	main_ref.show_banner("ZIPLINE!", Color(0.28, 0.96, 0.72))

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
	main_ref.show_banner("MARMOR-SLIDE!", Color(0.42, 0.92, 0.72))
	main_ref.spawn_smoke_puff(global_position + Vector3(0, 0.2, 0), 0.7, Color(0.85, 0.88, 0.86, 0.45))

func _trigger_gunfu() -> void:
	if gunfu_cooldown > 0.0:
		return
	gunfu_cooldown = 0.45
	recoil = 0.45
	shake = maxf(shake, 0.16)
	var fwd := -global_transform.basis.z
	velocity += fwd * 5.0
	main_ref.play_sfx("claw")
	main_ref.spawn_shockwave(global_position + Vector3(0, 1.1, 0) + fwd * 1.4, Color(0.98, 0.72, 0.18), 2.5)
	main_ref.gunfu_strike(global_position, fwd)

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
	main_ref.show_banner("WAFFENWURF! (+RELOAD)", Color(0.98, 0.82, 0.16))

func _trigger_shootdodge() -> void:
	if shootdodge_timer > 0.0 or (not infinite_bt and bullet_time < 15.0):
		return
	var dir := _get_move_input_dir()
	if dir.length_squared() < 0.01:
		dir = -global_transform.basis.z
	dir = dir.normalized()
	velocity.x = dir.x * 17.5
	velocity.z = dir.z * 17.5
	velocity.y = 6.2
	shootdodge_timer = 0.72
	main_ref.play_sfx("double_jump")
	main_ref.show_banner("SHOOTDODGE!", Color(0.22, 0.74, 0.97))

func _start_reload() -> void:
	if reload_timer > 0.0 or ammo >= max_ammo:
		return
	reload_timer = 1.1
	main_ref.play_sfx("reload")
	main_ref.show_banner("NACHLADEN...", Color(0.22, 0.74, 0.97))

func _use_painkiller() -> void:
	if painkillers <= 0 or hp >= max_hp:
		return
	painkillers -= 1
	hp = minf(max_hp, hp + 35.0)
	main_ref.play_sfx("heal")
	main_ref.show_banner("PAINKILLER +35 HP", Color(0.29, 0.87, 0.5))

func _trigger_devastator() -> void:
	if biomass < 100.0:
		main_ref.show_banner("BIOMASSE < 100%!", Color(0.65, 0.72, 0.8))
		return
	biomass = 0.0
	main_ref.trigger_explosion(global_position, 18.0, 260.0, "BIO-DEVASTATOR!!")

func _get_aim_point() -> Vector3:
	var vp := get_viewport().get_visible_rect().size * 0.5
	var ray_from := camera.project_ray_origin(vp)
	var ray_dir := camera.project_ray_normal(vp)
	var ray_to := ray_from + ray_dir * 90.0
	var q := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
	q.collision_mask = 1 | 4 # World | Enemy
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		return hit["position"]
	return ray_to

func _throw_grenade() -> void:
	if grenades <= 0:
		main_ref.show_banner("KEINE GRANATEN!", Color(0.65, 0.72, 0.8))
		return
	grenades -= 1
	var origin := global_position + Vector3(0, 1.7, 0)
	var aim := _get_aim_point()
	var dir := (aim - origin).normalized()
	main_ref.spawn_grenade(origin, dir * 22.0 + Vector3(0, 5.5, 0))
	main_ref.show_banner("GRANATE! (%d übrig)" % grenades, Color(0.29, 0.87, 0.5))

func _handle_attack() -> void:
	if fire_cooldown > 0.0 or reload_timer > 0.0:
		return
	var origin := global_position + Vector3(0, 1.48, 0)
	var aim := _get_aim_point()
	var dir := (aim - origin).normalized()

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
		muzzle_light.position = Vector3(gun_hand * 0.048, 1.48, -1.1)
		muzzle_light.light_energy = 5.2
		muzzle_timer = 0.05
		main_ref.play_sfx("shoot")
		main_ref.spawn_bullet(gun_origin, gun_dir, true, 32.0, 99.0, 2.45) # 9mm pistol (+50% precision)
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
		var mg_origin := origin + global_transform.basis.x * 0.175
		muzzle_light.position = Vector3(0.175, 1.48, -1.1)
		muzzle_light.light_energy = 4.6
		muzzle_timer = 0.04
		main_ref.play_sfx("shoot")
		main_ref.spawn_bullet(mg_origin, mg_dir, true, 24.0, 111.0, 1.55) # MG (+50% precision)
		main_ref.spawn_shell_casing(mg_origin, global_transform.basis.x)
		if not infinite_fire and ammo == 0:
			_start_reload()
	elif weapon == "knife":
		fire_cooldown = 0.32 if infinite_fire else 0.42
		recoil = 0.38
		shake = maxf(shake, 0.06)
		main_ref.play_sfx("claw")
		main_ref.spawn_knife(origin, dir * 78.0 + Vector3(0, 0.9, 0)) # +50% knife precision
		main_ref.show_banner("WURFMESSER!", Color(0.82, 0.92, 1.0))
	elif weapon == "boomerang":
		fire_cooldown = 0.55 if infinite_fire else 0.85
		recoil = 0.42
		shake = maxf(shake, 0.07)
		main_ref.play_sfx("double_jump")
		main_ref.spawn_boomerang(origin, dir * 51.0)
		main_ref.show_banner("BOOMERANG!", Color(0.98, 0.84, 0.14))
	elif weapon == "molotov":
		fire_cooldown = 0.65 if infinite_fire else 1.05
		recoil = 0.36
		shake = maxf(shake, 0.09)
		main_ref.play_sfx("jump")
		main_ref.spawn_molotov(origin, dir * 36.0 + Vector3(0, 3.1, 0)) # +50% molotov precision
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
		muzzle_light.position = Vector3(0.35, 1.48, -1.2)
		muzzle_light.light_energy = 7.0
		muzzle_timer = 0.06
		main_ref.play_sfx("shoot")
		main_ref.spawn_bullet(origin, dir, true, 95.0, 125.0, 0.65, true) # Dead-center wall-piercing sniper slug!
	elif weapon == "nailgun":
		fire_cooldown = 0.16 if infinite_fire else 0.24
		recoil = 0.22
		shake = maxf(shake, 0.06)
		muzzle_light.position = Vector3(0.18, 1.48, -1.1)
		muzzle_light.light_energy = 4.2
		muzzle_timer = 0.04
		main_ref.play_sfx("ricochet")
		main_ref.spawn_nail(origin, (aim - origin).normalized() * 118.0) # Laser-precise center trajectory!
	elif weapon == "rocket":
		if not infinite_fire:
			if rockets <= 0:
				main_ref.show_banner("KEINE ROCKETS!", Color(0.65, 0.72, 0.8))
				return
			rockets -= 1
		fire_cooldown = 0.28 if infinite_fire else 0.55
		recoil = 0.65
		shake = maxf(shake, 0.28)
		main_ref.play_sfx("rocket")
		main_ref.spawn_rocket(origin, dir * 38.0)
		main_ref.spawn_smoke_puff(origin - dir * 0.9, 0.85, Color(0.65, 0.65, 0.68, 0.14)) # Very transparent rear backblast wisp
		main_ref.show_banner("ROCKET ∞!" if infinite_fire else ("ROCKET! (%d übrig)" % rockets), Color(0.98, 0.5, 0.12))

func _get_move_input_dir() -> Vector3:
	var f := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var r := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var d := Vector3.ZERO
	if Input.is_key_pressed(KEY_W):
		d += f
	if Input.is_key_pressed(KEY_S):
		d -= f
	if Input.is_key_pressed(KEY_D):
		d += r
	if Input.is_key_pressed(KEY_A):
		d -= r
	return d.normalized() if d.length_squared() > 0.01 else Vector3.ZERO

func take_damage(amount: float, _is_headshot: bool = false, _hit_pos: Vector3 = Vector3.ZERO, _hit_dir: Vector3 = Vector3.ZERO) -> void:
	if main_ref == null or main_ref.is_game_over:
		return
	hp -= amount
	shake = maxf(shake, 0.22)
	main_ref.play_sfx("hit")
	main_ref.hud.flash_hit()
	if hp <= 0.0:
		hp = 0.0
		_spawn_death_ragdoll(_hit_dir)
		main_ref.trigger_game_over()

func _spawn_death_ragdoll(hit_dir: Vector3) -> void:
	if player_ragdoll != null and is_instance_valid(player_ragdoll):
		return
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = 1.3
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

	# Bullet Time intent passed to centralized BulletTimeManager in Main.gd!
	var want_bt := infinite_bt or ((Input.is_key_pressed(KEY_SHIFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or shootdodge_timer > 0.0) and bullet_time > 1.0)
	bt_active = want_bt

	# Real-time delta compensating for Engine.time_scale so player moves crisply at 0.464x in BT
	var raw_dt := delta / maxf(0.05, Engine.time_scale)
	var player_dt := raw_dt * lerpf(0.8, 0.464, main_ref.bt_blend)
	anim_time += player_dt

	if infinite_bt:
		bullet_time = max_bullet_time
	elif want_bt:
		bullet_time = maxf(0.0, bullet_time - raw_dt * 7.0)
	else:
		bullet_time = minf(max_bullet_time, bullet_time + raw_dt * 16.0)

	if reload_timer > 0.0:
		reload_timer -= player_dt
		if reload_timer <= 0.0:
			ammo = max_ammo
			main_ref.show_banner("MAGAZIN VOLL (24)", Color(0.29, 0.87, 0.5))

	if muzzle_timer > 0.0:
		muzzle_timer -= raw_dt
		if muzzle_flash_mesh != null:
			muzzle_flash_mesh.position = muzzle_light.position
			muzzle_flash_mesh.visible = true
			muzzle_flash_mesh.rotation.z += raw_dt * 30.0
		if muzzle_timer <= 0.0:
			muzzle_light.light_energy = 0.0
			if muzzle_flash_mesh != null:
				muzzle_flash_mesh.visible = false

	fire_cooldown = maxf(0.0, fire_cooldown - player_dt)
	recoil = maxf(0.0, recoil - player_dt * 2.5)
	shake = maxf(0.0, shake - raw_dt * 1.8)
	wall_kick_lock = maxf(0.0, wall_kick_lock - raw_dt)
	gunfu_cooldown = maxf(0.0, gunfu_cooldown - raw_dt)
	throw_cooldown = maxf(0.0, throw_cooldown - raw_dt)

	# Movement
	var move_dir := _get_move_input_dir()
	var grav_mult: float = main_ref.gravity_scale if main_ref != null else 1.0
	if zip_active:
		var hand_p := global_position + Vector3(0, 1.35, 0)
		var to_zip := zip_target - hand_p
		var zdist := to_zip.length()
		if zdist < 3.0:
			zip_active = false
			if zip_cable_mesh != null:
				zip_cable_mesh.visible = false
			velocity.y = maxf(velocity.y, 9.5) # Smooth upward vault onto balconies!
			jumps_left = 1
		else:
			velocity = to_zip.normalized() * 38.0
			if zip_cable_mesh != null:
				zip_cable_mesh.visible = true
				zip_cable_mesh.scale = Vector3(1.0, maxf(0.5, zdist), 1.0)
				zip_cable_mesh.global_position = hand_p.lerp(zip_target, 0.5)
				zip_cable_mesh.look_at(zip_target, Vector3.UP)
				zip_cable_mesh.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	else:
		if zip_cable_mesh != null and zip_cable_mesh.visible:
			zip_cable_mesh.visible = false
		if shootdodge_timer > 0.0:
			shootdodge_timer -= raw_dt
		elif slide_timer > 0.0:
			slide_timer -= raw_dt
			velocity.x = lerpf(velocity.x, 0.0, minf(1.0, player_dt * 2.2))
			velocity.z = lerpf(velocity.z, 0.0, minf(1.0, player_dt * 2.2))
		elif wall_kick_lock <= 0.0:
			var spd := 15.5 if wall_running else 11.5
			velocity.x = lerpf(velocity.x, move_dir.x * spd, minf(1.0, player_dt * 12.0))
			velocity.z = lerpf(velocity.z, move_dir.z * spd, minf(1.0, player_dt * 12.0))

		if wall_running:
			velocity.y = maxf(-1.6, velocity.y - 8.0 * grav_mult * player_dt)
		else:
			velocity.y -= 32.0 * grav_mult * player_dt

	move_and_slide()

	if is_on_floor():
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
	cam_pivot.rotation.x = cam_pitch

	# Sniper Scope Zoom (Right Mouse Button while Sniper [7] is equipped!)
	sniper_scoped = (weapon == "sniper" and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not main_ref.bullet_cam_active)

	# Dynamic TPS zoom-in (ultra-tight 16 deg FOV when Sniper Scoped!)
	var aim_up := maxf(0.0, cam_pitch)
	var target_len := 0.25 if sniper_scoped else maxf(1.75, (2.5 if want_bt else 3.7) - aim_up * 1.45)
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_len, 0.26 if sniper_scoped else 0.16)
	camera.fov = lerpf(camera.fov, 16.0 if sniper_scoped else (76.0 if zip_active else (44.0 if weapon == "sniper" else (52.0 if want_bt else 68.0))), 0.26 if sniper_scoped else 0.16)

	# Realistic head-bob + marble bootstep audio + wallrun boot dust!
	var move_spd := Vector2(velocity.x, velocity.z).length()
	if slide_timer > 0.0:
		cam_pivot.position.y = lerpf(cam_pivot.position.y, 0.92, 0.28)
	elif is_on_floor() and move_spd > 1.8:
		cam_pivot.position.y = 1.72 + sin(anim_time * 13.0) * 0.055
		footstep_timer -= player_dt
		if footstep_timer <= 0.0:
			footstep_timer = 0.34 if move_spd > 7.5 else 0.46
			main_ref.play_sfx("footstep")
	else:
		cam_pivot.position.y = 1.72 + sin(anim_time * 2.2) * 0.015

	if wall_running:
		wall_dust_timer -= player_dt
		if wall_dust_timer <= 0.0:
			wall_dust_timer = 0.07
			main_ref.spawn_smoke_puff(global_position + Vector3(0, 0.25, 0), 0.45, Color(0.88, 0.9, 0.88, 0.42))

	var target_roll := (wall_normal.dot(Vector3(cos(cam_yaw), 0, -sin(cam_yaw))) * 0.16) if wall_running else 0.0
	if main_ref != null and main_ref.hud != null and main_ref.hud.bodycam_enabled:
		target_roll += sin(Time.get_ticks_msec() * 0.0042) * 0.022 # Subtle handheld bodycam sway
	cam_roll = lerpf(cam_roll, target_roll, 0.14)
	camera.rotation.z = cam_roll
	if shake > 0.0:
		camera.h_offset = randf_range(-shake, shake)
		camera.v_offset = randf_range(-shake, shake)
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0

	# Skeletal animation switching (Xbot.glb: idle / run) + Shootdodge/Wallrun tilt!
	var mspd := Vector2(velocity.x, velocity.z).length()
	if anim_player != null:
		var target_anim := "run" if mspd > 1.2 else "idle"
		if target_anim != current_anim and anim_player.has_animation(target_anim):
			anim_player.play(target_anim, 0.18)
			current_anim = target_anim
		anim_player.speed_scale = 1.0 if want_bt else 1.2
	if roll_timer > 0.0:
		roll_timer = maxf(0.0, roll_timer - player_dt)
		# Smooth Max-Payne-style horizontal directional dive (ease in -> hold outstretched mid-air -> smooth recovery!)
		var u := 1.0 - (roll_timer / roll_duration)
		var env := sin(clampf(u, 0.0, 1.0) * PI)
		env = pow(env, 0.62) # Crisp fast launch, longer outstretched mid-air hang
		var target_x := deg_to_rad(-68.0 if roll_dir_x < 0.0 else (62.0 if roll_dir_x > 0.0 else 0.0)) * env
		var target_z := deg_to_rad(62.0 * roll_dir_z) * env
		rig_root.position.y = lerpf(rig_root.position.y, 0.42 * env, 0.24)
		rig_root.rotation.x = lerpf(rig_root.rotation.x, target_x, 0.26)
		rig_root.rotation.z = lerpf(rig_root.rotation.z, target_z, 0.26)
		# Keep head tilted slightly upward so the player reads as aiming smoothly through the dive
		if player_skel != null and is_instance_valid(player_skel):
			var hidx := player_skel.find_bone("mixamorig_Head")
			if hidx >= 0:
				player_skel.set_bone_pose_rotation(hidx, Quaternion.from_euler(Vector3(-target_x * 0.45, 0.0, -target_z * 0.35)))
	else:
		rig_root.position.y = lerpf(rig_root.position.y, 0.0, 0.22)
		rig_root.rotation.z = lerpf(rig_root.rotation.z, 0.0, 0.22)
		var base_rx := deg_to_rad(-66) if shootdodge_timer > 0.0 else (deg_to_rad(-42) if slide_timer > 0.0 else (deg_to_rad(-12) if wall_running else 0.0))
		rig_root.rotation.x = lerpf(rig_root.rotation.x, base_rx, 0.22)
	if left_hand_attach != null and right_hand_attach != null:
		left_weapon.position = weapon_base_offset + Vector3(0.0, recoil * 0.04, 0.0)
		right_weapon.position = weapon_base_offset + Vector3(0.0, recoil * 0.04, 0.0)
	else:
		left_weapon.position.y = 1.08 + sin(anim_time * 4.0) * 0.02 + recoil * 0.08
		right_weapon.position.y = 1.08 + sin(anim_time * 4.0) * 0.02 + recoil * 0.08

	if (infinite_fire or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_handle_attack()
