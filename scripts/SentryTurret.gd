extends Node3D
class_name SentryTurret

var main_ref = null
var life: float = 28.0
var fire_cd: float = 0.25
var range_m: float = 32.0
var scan_angle: float = 0.0
var head_node: Node3D = null
var muzzle_left: Node3D = null
var muzzle_right: Node3D = null
var eye_mat: StandardMaterial3D = null
var barrel_flip: bool = false

func _ready() -> void:
	_build_turret_mesh()

func _build_turret_mesh() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.18, 0.21, 0.25)
	metal.metallic = 0.80
	metal.roughness = 0.30

	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.09, 0.10, 0.12)
	dark.metallic = 0.65
	dark.roughness = 0.42

	eye_mat = StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(0.12, 0.88, 1.0)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(0.12, 0.88, 1.0)
	eye_mat.emission_energy_multiplier = 2.6

	# Use custom 3D sentry turret GLB when available (replaces primitive box/tripod mesh!)
	var custom_scene: PackedScene = load("res://assets/models/custom/sentry_turret.glb") if ResourceLoader.exists("res://assets/models/custom/sentry_turret.glb") else null
	if custom_scene != null:
		head_node = Node3D.new()
		head_node.position = Vector3(0.0, 0.0, 0.0)
		add_child(head_node)
		var tmodel := custom_scene.instantiate() as Node3D
		if tmodel != null:
			head_node.add_child(tmodel)
		var ceye := MeshInstance3D.new()
		var cem := SphereMesh.new()
		cem.radius = 0.055
		cem.height = 0.11
		ceye.mesh = cem
		ceye.position = Vector3(0.0, 0.92, -0.34)
		ceye.material_override = eye_mat
		head_node.add_child(ceye)
		for side in [-1.0, 1.0]:
			var cmz := Node3D.new()
			cmz.position = Vector3(side * 0.14, 0.85, -0.66)
			head_node.add_child(cmz)
			if side < 0.0:
				muzzle_left = cmz
			else:
				muzzle_right = cmz
		return

	# 3 angled tripod legs
	for i in range(3):
		var ang := (TAU / 3.0) * float(i)
		var leg := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.042
		lm.bottom_radius = 0.032
		lm.height = 0.82
		leg.mesh = lm
		leg.position = Vector3(cos(ang) * 0.28, 0.34, sin(ang) * 0.28)
		leg.look_at_from_position(leg.position, Vector3(0.0, 0.72, 0.0), Vector3.UP)
		leg.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		leg.material_override = dark
		add_child(leg)

	# Central pedestal hub
	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.16
	hm.bottom_radius = 0.20
	hm.height = 0.28
	hub.mesh = hm
	hub.position = Vector3(0.0, 0.72, 0.0)
	hub.material_override = metal
	add_child(hub)

	# Rotating turret head
	head_node = Node3D.new()
	head_node.position = Vector3(0.0, 0.96, 0.0)
	add_child(head_node)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.28, 0.52)
	body.mesh = bm
	body.material_override = metal
	head_node.add_child(body)

	# Glowing targeting sensor eye on front (-Z)
	var eye := MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.065
	em.height = 0.13
	eye.mesh = em
	eye.position = Vector3(0.0, 0.05, -0.27)
	eye.material_override = eye_mat
	head_node.add_child(eye)

	# Dual gun barrels pointing forward along -Z
	for side in [-1.0, 1.0]:
		var barrel := MeshInstance3D.new()
		var br := CylinderMesh.new()
		br.top_radius = 0.028
		br.bottom_radius = 0.036
		br.height = 0.58
		barrel.mesh = br
		barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		barrel.position = Vector3(side * 0.17, -0.02, -0.44)
		barrel.material_override = dark
		head_node.add_child(barrel)

		var mz := Node3D.new()
		mz.position = Vector3(side * 0.17, -0.02, -0.76)
		head_node.add_child(mz)
		if side < 0.0:
			muzzle_left = mz
		else:
			muzzle_right = mz

func _find_target():
	if main_ref == null or not ("enemies" in main_ref):
		return null
	var sp := get_world_3d().direct_space_state
	var eye_pos := global_position + Vector3(0.0, 0.96, 0.0)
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
		head_node.rotation.y = lerp_angle(head_node.rotation.y, target_yaw, minf(1.0, delta * 12.0))
		var flat_d := maxf(0.01, Vector2(to_t.x, to_t.z).length())
		var target_pitch := clampf(atan2(to_t.y, flat_d), -0.45, 0.55)
		head_node.rotation.x = lerpf(head_node.rotation.x, target_pitch, minf(1.0, delta * 10.0))

		if fire_cd <= 0.0 and absf(angle_difference(head_node.rotation.y, target_yaw)) < 0.28:
			fire_cd = 0.22
			barrel_flip = not barrel_flip
			var mz := muzzle_left if barrel_flip else muzzle_right
			var from_p := mz.global_position if (mz != null and is_instance_valid(mz)) else head_node.global_position
			if main_ref != null:
				var shoot_dir := (tp - from_p).normalized()
				if main_ref.has_method("spawn_bullet"):
					main_ref.spawn_bullet(from_p, shoot_dir, true, 18.0, 92.0, 2.2)
				if main_ref.has_method("play_sfx"):
					main_ref.play_sfx("rifle")
	elif head_node != null:
		if eye_mat != null:
			eye_mat.albedo_color = Color(0.12, 0.88, 1.0)
			eye_mat.emission = Color(0.12, 0.88, 1.0)
		scan_angle += delta * 1.15
		head_node.rotation.y = sin(scan_angle) * 1.35
		head_node.rotation.x = lerpf(head_node.rotation.x, 0.0, minf(1.0, delta * 5.0))
