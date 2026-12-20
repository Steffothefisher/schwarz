extends CharacterBody3D
class_name Enemy

## Articulated 3D Enemy (Trooper / Heavy / Quadcopter Drone) with full environment
## collision, line-of-sight raycast, enemy separation, walk animation & 2.5x headshots.

var enemy_type: String = "trooper" # "trooper", "heavy", "drone"
var hp: float = 80.0
var max_hp: float = 80.0
var fire_timer: float = 1.2
var stun_timer: float = 0.0
var hit_flash: float = 0.0
var hit_recoil_timer: float = 0.0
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
var current_anim: String = ""
var head_node: Node3D = null
var left_leg: Node3D = null
var right_leg: Node3D = null
var left_arm: Node3D = null
var right_arm: Node3D = null
var rotors: Array[Node3D] = []
var body_mat: StandardMaterial3D = null
var hp_fill: MeshInstance3D = null
var hp_mat: StandardMaterial3D = null
var hp_bar_root: Node3D = null

func setup(p_type: String, p_wave: int, p_main: Node, p_player: CharacterBody3D) -> void:
	enemy_type = p_type
	main_ref = p_main
	player_ref = p_player
	anim_phase = randf() * TAU
	fire_timer = 0.8 + randf() * 1.4

	collision_layer = 4 # Enemy
	collision_mask = 1 | 4 # Collides with Schwarz Lobby walls/columns & other enemies!

	if enemy_type == "heavy":
		max_hp = 145.0 + p_wave * 15.0
	elif enemy_type == "drone":
		max_hp = 75.0 + p_wave * 6.0
	else:
		max_hp = 80.0 + p_wave * 8.0
	hp = max_hp

	# Capsule collider
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	if enemy_type == "drone":
		shape.radius = 0.72
		shape.height = 1.44
	elif enemy_type == "heavy":
		shape.radius = 0.62
		shape.height = 2.55
		col.position.y = 1.275
	else:
		shape.radius = 0.5
		shape.height = 2.15
		col.position.y = 1.075
	col.shape = shape
	add_child(col)

	rig_root = Node3D.new()
	add_child(rig_root)

	if enemy_type == "drone":
		_build_drone_rig()
	else:
		_build_humanoid_rig(1.18 if enemy_type == "heavy" else 1.0)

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
	# Desaturated cool charcoal/slate-green palette with hard crimson/amber rim contrast!
	var coat_col := Color(0.09, 0.11, 0.1) if enemy_type == "heavy" else Color(0.11, 0.13, 0.14)
	var emis_col := Color(0.95, 0.48, 0.1) if enemy_type == "heavy" else Color(0.88, 0.14, 0.24)

	body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = coat_col
	body_mat.emission_enabled = true
	body_mat.emission = emis_col * 0.35
	body_mat.emission_energy_multiplier = 0.65
	body_mat.roughness = 0.34
	body_mat.metallic = 0.48
	body_mat.clearcoat_enabled = true
	body_mat.clearcoat = 0.28
	body_mat.normal_enabled = true
	body_mat.normal_texture = _build_coat_fold_normal()
	body_mat.normal_scale = 0.72
	body_mat.rim_enabled = true
	body_mat.rim = 1.0
	body_mat.rim_tint = 0.85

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
			vmat.emission_energy_multiplier = 2.4
			visor.material_override = vmat
			h_att.add_child(visor)
		anim_player = _find_anim_player(model)
		if anim_player != null and anim_player.has_animation("Idle"):
			for aname in ["Idle", "Walk", "Run"]:
				if anim_player.has_animation(aname):
					var a := anim_player.get_animation(aname)
					if a != null:
						a.loop_mode = Animation.LOOP_LINEAR
			anim_player.play("Idle")
			current_anim = "Idle"

	# Invisible/glowing head anchor marker for crisp 2.5x Headshot detection!
	head_node = Node3D.new()
	head_node.position = Vector3(0, 1.85, 0)
	rig_root.add_child(head_node)

func _apply_enemy_mat(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = body_mat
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
	hp_bar_root.position.y = 1.25 if enemy_type == "drone" else (2.82 if enemy_type == "heavy" else 2.48)
	add_child(hp_bar_root)

	var bg := MeshInstance3D.new()
	var bg_quad := QuadMesh.new()
	bg_quad.size = Vector2(1.3, 0.16)
	bg.mesh = bg_quad
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.albedo_color = Color(0.03, 0.04, 0.06, 0.85)
	bg.material_override = bg_mat
	hp_bar_root.add_child(bg)

	hp_fill = MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2(1.22, 0.1)
	hp_fill.mesh = fq
	hp_mat = StandardMaterial3D.new()
	hp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hp_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hp_mat.albedo_color = Color(0.29, 0.87, 0.5)
	hp_fill.material_override = hp_mat
	hp_fill.position = Vector3(0, 0, 0.01)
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
	return hit_pos.distance_to(head_node.global_position) < 0.62

func take_damage(amount: float, is_headshot: bool = false, hit_pos: Vector3 = Vector3.ZERO, hit_dir: Vector3 = Vector3.ZERO) -> void:
	if dying:
		return
	hp -= amount
	hit_flash = 0.14
	stun_timer = max(stun_timer, 0.28 if is_headshot else 0.15)
	# Realistic hit stagger flinch backward
	if player_ref != null and enemy_type != "drone":
		var back := (global_position - player_ref.global_position).normalized()
		velocity += Vector3(back.x, 0, back.z) * (4.5 if is_headshot else 2.2)

	# Active-Ragdoll Partial Hit Reaction (spring-back flinch on struck bone while still alive!)
	if hp > 0.0 and enemy_type != "drone" and rig_root != null:
		var hskel := _find_skeleton(rig_root)
		if hskel != null:
			var lhit := to_local(hit_pos) if hit_pos != Vector3.ZERO else Vector3(0, 1.3, 0)
			var bname := "mixamorig_Head" if is_headshot else ("mixamorig_LeftArm" if lhit.x < -0.25 else ("mixamorig_RightArm" if lhit.x > 0.25 else "mixamorig_Spine2"))
			var bidx := hskel.find_bone(bname)
			if bidx >= 0:
				hit_recoil_skel = hskel
				hit_recoil_bone = bname
				hit_recoil_base = hskel.get_bone_pose_rotation(bidx)
				hit_recoil_euler = Vector3(-0.78 if is_headshot else -0.45, randf_range(-0.32, 0.32), 0.55 if lhit.x > 0.25 else (-0.55 if lhit.x < -0.25 else randf_range(-0.22, 0.22)))
				hit_recoil_timer = 0.28

	if hp_fill != null:
		var pct: float = clampf(hp / max_hp, 0.01, 1.0)
		hp_fill.scale.x = pct
		hp_mat.albedo_color = Color(0.29, 0.87, 0.5) if pct > 0.5 else (Color(0.98, 0.8, 0.08) if pct > 0.25 else Color(0.94, 0.27, 0.27))

	var burst_pos := hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0, 1.3, 0)
	if main_ref != null:
		main_ref.on_enemy_hit(self, amount, is_headshot, burst_pos)

	if hp <= 0.0:
		dying = true
		collision_layer = 0
		collision_mask = 0
		hp_bar_root.visible = false
		_spawn_ragdoll(burst_pos, hit_dir, is_headshot)
		if main_ref != null:
			main_ref.on_enemy_killed(self, is_headshot)

func _spawn_ragdoll(hit_pos: Vector3, hit_dir: Vector3 = Vector3.ZERO, is_headshot: bool = false) -> void:
	if anim_player != null:
		anim_player.stop()
	# Transfer enemy mesh into a real physics RigidBody3D driven by the EXACT bullet impact point & direction!
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1 # World floor, columns & walls
	rb.mass = 1.8 if enemy_type == "heavy" else 1.2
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
	impulse_dir.y = clampf(impulse_dir.y + (0.28 if is_headshot else 0.16), -0.4, 0.75)
	impulse_dir = impulse_dir.normalized()

	var force := (14.5 if is_headshot else 9.5) * (1.15 if enemy_type == "heavy" else 1.0)
	# Local offset from ragdoll center (e.g. high offset for headshot -> sharp backward snap; side hit -> spin!)
	var offset := (hit_pos - rb.position) if hit_pos != Vector3.ZERO else Vector3(0, 0.85 if is_headshot else 0.15, 0)
	offset = offset.limit_length(1.1)
	rb.apply_impulse(impulse_dir * force, offset)
	# Explicit rotational kick from lever-arm cross product so headshots snap back and side hits spin crisply
	# (also assign angular_velocity directly because freshly added RigidBody3D may not have computed inertia yet)
	var torque_axis := offset.cross(impulse_dir)
	if torque_axis.length_squared() > 0.001:
		var spin_strength := 7.5 if is_headshot else 4.2
		rb.angular_velocity = torque_axis.normalized() * clampf(torque_axis.length() * spin_strength, 2.0, 12.0)

	# Articulated per-limb physics so individual arms, forearms, legs, shins, spine & head move independently!
	var skel := _find_skeleton(rig_root)
	if skel != null:
		var limb_ctrl_script: GDScript = load("res://scripts/RagdollLimbController.gd")
		var limb_ctrl: Node = limb_ctrl_script.new()
		rb.add_child(limb_ctrl)
		limb_ctrl.setup(rb, skel, impulse_dir, offset, is_headshot)

	ragdoll_rb = rb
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

func _physics_process(delta: float) -> void:
	if main_ref == null or main_ref.is_paused or main_ref.is_game_over:
		return

	if dying:
		death_timer -= delta
		if death_timer <= 0.0:
			queue_free()
		return

	if hit_flash > 0.0:
		hit_flash -= delta
		body_mat.emission_energy_multiplier = 2.6
	else:
		body_mat.emission_energy_multiplier = 0.85 if enemy_type == "drone" else 0.65

	# Smooth spring-back active-ragdoll bone flinch while enemy is still alive
	if hit_recoil_timer > 0.0 and hit_recoil_skel != null and is_instance_valid(hit_recoil_skel):
		hit_recoil_timer = maxf(0.0, hit_recoil_timer - delta)
		var bidx := hit_recoil_skel.find_bone(hit_recoil_bone)
		if bidx >= 0:
			var w := hit_recoil_timer / 0.28
			var cur_q := hit_recoil_skel.get_bone_pose_rotation(bidx)
			hit_recoil_skel.set_bone_pose_rotation(bidx, cur_q * Quaternion.from_euler(hit_recoil_euler * w))

	if stun_timer > 0.0:
		stun_timer -= delta
		return

	if player_ref == null:
		return

	var to_player: Vector3 = player_ref.global_position - global_position
	var flat := Vector3(to_player.x, 0.0, to_player.z)
	var flat_dist := flat.length()
	var move_dir := flat.normalized() if flat_dist > 0.01 else Vector3.ZERO

	# Look horizontally toward player
	if flat_dist > 0.1:
		look_at(Vector3(player_ref.global_position.x, global_position.y, player_ref.global_position.z), Vector3.UP)

	if enemy_type == "drone":
		for r in rotors:
			r.rotation.y += delta * 34.0
		var spd := 5.6
		velocity.x = move_dir.x * spd if flat_dist > 9.0 else 0.0
		velocity.z = move_dir.z * spd if flat_dist > 9.0 else 0.0
		velocity.y = ((player_ref.global_position.y + 6.5) - global_position.y) * 1.4
		move_and_slide()
	else:
		var spd := 3.3 if enemy_type == "heavy" else 4.9
		var steer_dir := move_dir
		if flat_dist > 7.5 and move_dir.length_squared() > 0.01:
			# Obstacle avoidance whisker raycasts around marble columns & reception desk
			var sp := get_world_3d().direct_space_state
			var ray_o := global_position + Vector3(0, 1.1, 0)
			var fwd_q := PhysicsRayQueryParameters3D.create(ray_o, ray_o + move_dir * 2.8)
			fwd_q.collision_mask = 1
			if not sp.intersect_ray(fwd_q).is_empty():
				var left_dir := move_dir.rotated(Vector3.UP, deg_to_rad(55))
				var right_dir := move_dir.rotated(Vector3.UP, deg_to_rad(-55))
				var lq := PhysicsRayQueryParameters3D.create(ray_o, ray_o + left_dir * 3.2)
				lq.collision_mask = 1
				var rq := PhysicsRayQueryParameters3D.create(ray_o, ray_o + right_dir * 3.2)
				rq.collision_mask = 1
				if sp.intersect_ray(lq).is_empty():
					steer_dir = left_dir
				elif sp.intersect_ray(rq).is_empty():
					steer_dir = right_dir

		# Soft enemy-to-enemy separation so squads don't clump
		var sep := Vector3.ZERO
		for other in main_ref.enemies:
			if other == self or not is_instance_valid(other) or other.dying or other.enemy_type == "drone":
				continue
			var diff: Vector3 = global_position - other.global_position
			diff.y = 0.0
			var dist := diff.length()
			if dist > 0.01 and dist < 2.2:
				sep += diff.normalized() * ((2.2 - dist) * 2.8)

		velocity.x = (steer_dir.x * spd if flat_dist > 7.5 else 0.0) + sep.x
		velocity.z = (steer_dir.z * spd if flat_dist > 7.5 else 0.0) + sep.z
		if not is_on_floor():
			velocity.y -= 28.0 * delta
		else:
			velocity.y = 0.0
		move_and_slide()

		# Skeletal Animation switching (Soldier.glb: Run / Idle!)
		var move_spd := Vector2(velocity.x, velocity.z).length()
		if anim_player != null:
			var target_a := "Run" if move_spd > 0.6 else "Idle"
			if target_a != current_anim and anim_player.has_animation(target_a):
				anim_player.play(target_a, 0.2)
				current_anim = target_a

	# Line-of-Sight check (no shooting blind through marble columns!)
	fire_timer -= delta
	if fire_timer <= 0.0:
		var gun_pos := global_position + Vector3(0, 0.0 if enemy_type == "drone" else 1.45, 0)
		var target_pos := player_ref.global_position + Vector3(0, 1.25, 0)
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(gun_pos, target_pos)
		q.collision_mask = 1 # World walls/pillars only
		var blocked := space.intersect_ray(q)
		if blocked.is_empty():
			fire_timer = 1.25 if enemy_type == "heavy" else 1.85
			var dmg := 14.0 if enemy_type == "heavy" else 9.0
			main_ref.spawn_bullet(gun_pos, (target_pos - gun_pos).normalized(), false, dmg, 24.0)
		else:
			fire_timer = 0.45
