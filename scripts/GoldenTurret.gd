extends Node3D
class_name GoldenTurret

var main_ref = null
var weapon_id: String = "pistols"
var life: float = 180.0
var fire_cd: float = 0.25
var range_m: float = 34.0
var scan_angle: float = 0.0
var head_node: Node3D = null
var muzzle_left: Node3D = null
var muzzle_right: Node3D = null
var eye_mat: StandardMaterial3D = null
var label_3d: Label3D = null
var barrel_flip: bool = false

func _ready() -> void:
	_build_turret_mesh()
	_refresh_label()

func set_weapon_id(wid: String) -> void:
	weapon_id = wid
	fire_cd = 0.15
	_refresh_label()

func _refresh_label() -> void:
	if label_3d != null:
		label_3d.text = weapon_id.replace("_", " ").to_upper()

func _build_turret_mesh() -> void:
	# Gleaming metallic GOLD finish!
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.80, 0.18)
	gold.metallic = 0.94
	gold.roughness = 0.18

	var gold_dark := StandardMaterial3D.new()
	gold_dark.albedo_color = Color(0.68, 0.48, 0.08)
	gold_dark.metallic = 0.88
	gold_dark.roughness = 0.28

	eye_mat = StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(1.0, 0.92, 0.35)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.88, 0.25)
	eye_mat.emission_energy_multiplier = 3.0

	# 3 angled gold tripod legs
	for i in range(3):
		var ang := (TAU / 3.0) * float(i)
		var leg := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.044
		lm.bottom_radius = 0.034
		lm.height = 0.84
		leg.mesh = lm
		leg.position = Vector3(cos(ang) * 0.29, 0.35, sin(ang) * 0.29)
		leg.look_at_from_position(leg.position, Vector3(0.0, 0.74, 0.0), Vector3.UP)
		leg.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		leg.material_override = gold_dark
		add_child(leg)

	# Central gold pedestal hub
	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.17
	hm.bottom_radius = 0.21
	hm.height = 0.28
	hub.mesh = hm
	hub.position = Vector3(0.0, 0.74, 0.0)
	hub.material_override = gold
	add_child(hub)

	# Rotating golden turret head
	head_node = Node3D.new()
	head_node.position = Vector3(0.0, 0.98, 0.0)
	add_child(head_node)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.46, 0.30, 0.56)
	body.mesh = bm
	body.material_override = gold
	head_node.add_child(body)

	# Glowing targeting eye on front (-Z)
	var eye := MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.072
	em.height = 0.144
	eye.mesh = em
	eye.position = Vector3(0.0, 0.06, -0.29)
	eye.material_override = eye_mat
	head_node.add_child(eye)

	# Dual golden barrels pointing forward along -Z
	for side in [-1.0, 1.0]:
		var barrel := MeshInstance3D.new()
		var br := CylinderMesh.new()
		br.top_radius = 0.032
		br.bottom_radius = 0.040
		br.height = 0.62
		barrel.mesh = br
		barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		barrel.position = Vector3(side * 0.19, -0.02, -0.46)
		barrel.material_override = gold_dark
		head_node.add_child(barrel)

		var mz := Node3D.new()
		mz.position = Vector3(side * 0.19, -0.02, -0.80)
		head_node.add_child(mz)
		if side < 0.0:
			muzzle_left = mz
		else:
			muzzle_right = mz

	# Floating gold label showing mounted weapon name
	label_3d = Label3D.new()
	label_3d.position = Vector3(0.0, 1.48, 0.0)
	label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label_3d.font_size = 28
	label_3d.modulate = Color(1.0, 0.88, 0.25)
	label_3d.outline_size = 6
	label_3d.outline_modulate = Color(0.08, 0.06, 0.02)
	add_child(label_3d)

func _find_target():
	if main_ref == null or not ("enemies" in main_ref):
		return null
	var sp := get_world_3d().direct_space_state
	var eye_pos := global_position + Vector3(0.0, 0.98, 0.0)
	var best = null
	var best_d := range_m
	for e in main_ref.enemies:
		if not is_instance_valid(e) or e.dying:
			continue
		var ep: Vector3 = e.global_position + Vector3(0.0, 1.25, 0.0)
		var d := eye_pos.distance_to(ep)
		if d >= best_d:
			continue
		if sp != null:
			var q := PhysicsRayQueryParameters3D.create(eye_pos, ep)
			q.collision_mask = 1
			if not sp.intersect_ray(q).is_empty():
				continue
		best_d = d
		best = e
	return best

func _fire_mounted_weapon(from_p: Vector3, target: Node3D, tp: Vector3) -> void:
	if main_ref == null:
		return
	var dir := (tp - from_p).normalized()
	match weapon_id:
		"rocket":
			fire_cd = 1.15
			main_ref.spawn_rocket(from_p, dir * 48.0)
			main_ref.play_sfx("explosion")
		"saw":
			fire_cd = 0.75
			main_ref.spawn_saw(from_p, dir * 56.0)
			main_ref.play_sfx("claw")
		"shuriken":
			fire_cd = 0.35
			main_ref.spawn_shuriken(from_p, dir * 54.0)
			main_ref.play_sfx("claw")
		"knife":
			fire_cd = 0.42
			main_ref.spawn_knife(from_p, dir * 52.0)
			main_ref.play_sfx("claw")
		"boomerang":
			fire_cd = 0.85
			main_ref.spawn_boomerang(from_p, dir * 44.0)
			main_ref.play_sfx("claw")
		"bow":
			fire_cd = 0.55
			main_ref.spawn_arrow(from_p, dir * 74.0)
			main_ref.play_sfx("claw")
		"crossbow":
			fire_cd = 0.85
			main_ref.spawn_explosive_bolt(from_p, dir * 68.0)
			main_ref.play_sfx("claw")
		"firecrossbow":
			fire_cd = 0.85
			main_ref.spawn_fire_bolt(from_p, dir * 68.0)
			main_ref.play_sfx("claw")
		"nailgun":
			fire_cd = 0.24
			main_ref.spawn_nail(from_p, dir * 86.0, true)
			main_ref.play_sfx("rifle")
		"flamethrower":
			fire_cd = 0.08
			main_ref.spawn_flame(from_p, dir * 36.0)
		"molotov":
			fire_cd = 1.25
			main_ref.spawn_molotov(from_p, dir * 28.0 + Vector3(0.0, 4.0, 0.0))
			main_ref.play_sfx("jump")
		"sticky":
			fire_cd = 1.15
			main_ref.spawn_sticky(from_p, dir * 32.0 + Vector3(0.0, 2.6, 0.0))
			main_ref.play_sfx("jump")
		"proximity_mine":
			fire_cd = 1.35
			main_ref.spawn_proximity_mine(from_p, dir * 24.0 + Vector3(0.0, 2.5, 0.0))
			main_ref.play_sfx("jump")
		"glass_bottle":
			fire_cd = 0.85
			main_ref.spawn_glass_bottle(from_p, dir * 30.0 + Vector3(0.0, 3.0, 0.0))
			main_ref.play_sfx("jump")
		"paintball":
			fire_cd = 0.14
			main_ref.fire_paintball(from_p, dir)
		"railgun":
			fire_cd = 1.10
			main_ref.fire_railgun_beam(from_p, dir)
		"emp":
			fire_cd = 0.90
			main_ref.fire_emp_arc(from_p, dir)
		"harpoon":
			fire_cd = 1.05
			main_ref.fire_harpoon(from_p, dir)
		"telekinesis":
			fire_cd = 1.0
			var hp_pt: Vector3 = target.global_position + Vector3(0.0, 1.55, 0.0)
			main_ref.fire_telekinesis(from_p, (hp_pt - from_p).normalized())
		"shotgun":
			fire_cd = 0.65
			for _i in range(6):
				var sp := Vector3(randf_range(-0.08, 0.08), randf_range(-0.05, 0.05), randf_range(-0.08, 0.08))
				main_ref.spawn_bullet(from_p, (dir + sp).normalized(), true, 16.0, 88.0, 2.0)
			main_ref.play_sfx("rifle")
		"sniper":
			fire_cd = 0.95
			main_ref.spawn_bullet(from_p, dir, true, 160.0, 140.0, 3.0)
			main_ref.play_sfx("sniper")
		"uzi":
			fire_cd = 0.09
			main_ref.spawn_bullet(from_p, dir, true, 14.0, 88.0, 1.8)
			main_ref.play_sfx("rifle")
		"heavy_mg":
			fire_cd = 0.11
			main_ref.spawn_bullet(from_p, dir, true, 24.0, 96.0, 2.2)
			main_ref.play_sfx("rifle")
		"revolver":
			fire_cd = 0.52
			main_ref.spawn_bullet(from_p, dir, true, 62.0, 105.0, 2.5)
			main_ref.play_sfx("rifle")
		_:
			fire_cd = 0.22
			main_ref.spawn_bullet(from_p, dir, true, 22.0, 92.0, 2.2)
			main_ref.play_sfx("rifle")

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	fire_cd = maxf(0.0, fire_cd - delta)
	var target = _find_target()
	if target != null and head_node != null:
		if eye_mat != null:
			eye_mat.albedo_color = Color(1.0, 0.22, 0.18)
			eye_mat.emission = Color(1.0, 0.22, 0.18)
		var tp: Vector3 = target.global_position + Vector3(0.0, 1.2, 0.0)
		var to_t := tp - head_node.global_position
		var target_yaw := atan2(-to_t.x, -to_t.z)
		head_node.rotation.y = lerp_angle(head_node.rotation.y, target_yaw, minf(1.0, delta * 14.0))
		var flat_d := maxf(0.01, Vector2(to_t.x, to_t.z).length())
		var target_pitch := clampf(atan2(to_t.y, flat_d), -0.45, 0.55)
		head_node.rotation.x = lerpf(head_node.rotation.x, target_pitch, minf(1.0, delta * 12.0))
		if fire_cd <= 0.0 and absf(angle_difference(head_node.rotation.y, target_yaw)) < 0.30:
			barrel_flip = not barrel_flip
			var mz := muzzle_left if barrel_flip else muzzle_right
			var from_p := mz.global_position if (mz != null and is_instance_valid(mz)) else head_node.global_position
			_fire_mounted_weapon(from_p, target, tp)
	elif head_node != null:
		if eye_mat != null:
			eye_mat.albedo_color = Color(1.0, 0.92, 0.35)
			eye_mat.emission = Color(1.0, 0.88, 0.25)
		scan_angle += delta * 1.15
		head_node.rotation.y = sin(scan_angle) * 1.35
		head_node.rotation.x = lerpf(head_node.rotation.x, 0.0, minf(1.0, delta * 5.0))
