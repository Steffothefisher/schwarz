extends Node3D
class_name LaserCat

var main_ref = null
var player_ref: Node3D = null
var pointer_active: bool = false
var pointer_target: Vector3 = Vector3.ZERO
var bite_cd: float = 0.0
var run_t: float = 0.0
var tail_node: Node3D = null
var legs: Array[Node3D] = []
var body_root: Node3D = null

func _ready() -> void:
	_build_cat_mesh()

func _build_cat_mesh() -> void:
	body_root = Node3D.new()
	add_child(body_root)

	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color(0.11, 0.11, 0.13) # Sleek black cat
	fur.roughness = 0.72
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.92, 0.92, 0.95)
	white.roughness = 0.75
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(0.35, 1.0, 0.25)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(0.35, 1.0, 0.25)
	eye_mat.emission_energy_multiplier = 2.2
	var nose_mat := StandardMaterial3D.new()
	nose_mat.albedo_color = Color(1.0, 0.45, 0.58)

	# Torso
	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.16
	tm.height = 0.56
	torso.mesh = tm
	torso.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	torso.position = Vector3(0.0, 0.28, 0.0)
	torso.material_override = fur
	body_root.add_child(torso)

	# White chest tuft
	var chest := MeshInstance3D.new()
	var chm := SphereMesh.new()
	chm.radius = 0.11
	chm.height = 0.22
	chest.mesh = chm
	chest.position = Vector3(0.0, 0.28, -0.22)
	chest.material_override = white
	body_root.add_child(chest)

	# Head
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.15
	hm.height = 0.26
	head.mesh = hm
	head.position = Vector3(0.0, 0.42, -0.30)
	head.material_override = fur
	body_root.add_child(head)

	# Pointy ears
	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		var em := CylinderMesh.new()
		em.top_radius = 0.0
		em.bottom_radius = 0.055
		em.height = 0.12
		ear.mesh = em
		ear.position = Vector3(side * 0.09, 0.56, -0.28)
		ear.rotation_degrees = Vector3(8.0, 0.0, -side * 16.0)
		ear.material_override = fur
		body_root.add_child(ear)

		# Glowing green eyes
		var eye := MeshInstance3D.new()
		var eym := SphereMesh.new()
		eym.radius = 0.026
		eym.height = 0.052
		eye.mesh = eym
		eye.position = Vector3(side * 0.058, 0.44, -0.425)
		eye.material_override = eye_mat
		body_root.add_child(eye)

	# Pink nose
	var nose := MeshInstance3D.new()
	var nm := SphereMesh.new()
	nm.radius = 0.02
	nm.height = 0.036
	nose.mesh = nm
	nose.position = Vector3(0.0, 0.39, -0.445)
	nose.material_override = nose_mat
	body_root.add_child(nose)

	# 4 Legs with white paws
	legs.clear()
	for lp in [
		Vector3(-0.10, 0.18, -0.18),
		Vector3(0.10, 0.18, -0.18),
		Vector3(-0.10, 0.18, 0.18),
		Vector3(0.10, 0.18, 0.18),
	]:
		var pivot := Node3D.new()
		pivot.position = lp
		var leg := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.042
		lm.bottom_radius = 0.036
		lm.height = 0.22
		leg.mesh = lm
		leg.position = Vector3(0.0, -0.10, 0.0)
		leg.material_override = fur
		pivot.add_child(leg)
		var paw := MeshInstance3D.new()
		var pm := SphereMesh.new()
		pm.radius = 0.042
		pm.height = 0.06
		paw.mesh = pm
		paw.position = Vector3(0.0, -0.20, -0.02)
		paw.material_override = white
		pivot.add_child(paw)
		body_root.add_child(pivot)
		legs.append(pivot)

	# Expressive upright tail
	tail_node = Node3D.new()
	tail_node.position = Vector3(0.0, 0.34, 0.26)
	var tail := MeshInstance3D.new()
	var tlm := CylinderMesh.new()
	tlm.top_radius = 0.025
	tlm.bottom_radius = 0.042
	tlm.height = 0.42
	tail.mesh = tlm
	tail.position = Vector3(0.0, 0.18, 0.10)
	tail.rotation_degrees = Vector3(-32.0, 0.0, 0.0)
	tail.material_override = fur
	tail_node.add_child(tail)
	body_root.add_child(tail_node)

func _physics_process(delta: float) -> void:
	if player_ref == null or not is_instance_valid(player_ref):
		queue_free()
		return
	bite_cd = maxf(0.0, bite_cd - delta)

	# Decide where the cat wants to run
	var p_right := player_ref.global_transform.basis.x
	var p_fwd := -player_ref.global_transform.basis.z
	var home_pos := player_ref.global_position + p_right * 1.15 + p_fwd * 0.65
	home_pos.y = player_ref.global_position.y
	var dest := pointer_target if pointer_active else home_pos

	# If pointer is ON, snap toward nearest enemy near the laser dot!
	var bite_target = null
	if pointer_active and main_ref != null and "enemies" in main_ref:
		var best_d := 5.5
		for e in main_ref.enemies:
			if is_instance_valid(e) and not e.dying:
				var de: float = e.global_position.distance_to(pointer_target)
				if de < best_d:
					best_d = de
					bite_target = e
		if bite_target != null:
			dest = bite_target.global_position

	var flat_to := Vector3(dest.x - global_position.x, 0.0, dest.z - global_position.z)
	var dist := flat_to.length()
	var speed := 15.5 if pointer_active else 12.5
	var moving := dist > 1.25
	if moving:
		var dir := flat_to / dist
		global_position += dir * minf(dist - 0.85, speed * delta)
		var target_yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 14.0))
	global_position.y = lerpf(global_position.y, dest.y, minf(1.0, delta * 10.0))

	# Cute run cycle + tail wag
	run_t += delta * (18.0 if moving else 3.2)
	for i in range(legs.size()):
		var ph := 0.0 if (i == 0 or i == 3) else PI
		legs[i].rotation.x = sin(run_t + ph) * (0.68 if moving else 0.04)
	if tail_node != null:
		tail_node.rotation.z = sin(run_t * 0.6) * (0.45 if pointer_active else 0.25)
	if body_root != null:
		body_root.position.y = absf(sin(run_t)) * (0.08 if moving else 0.01)

	# Bite enemy once per second while laser pointer is active!
	if pointer_active and bite_target != null and is_instance_valid(bite_target) and not bite_target.dying:
		if bite_cd <= 0.0 and global_position.distance_to(bite_target.global_position) <= 2.4:
			bite_cd = 0.33
			var bp: Vector3 = bite_target.global_position + Vector3(0.0, 0.75, 0.0)
			bite_target.take_damage(35.0, false, bp, Vector3.UP)
			if body_root != null:
				body_root.position.y = 0.28 # Pounce hop!
			if main_ref != null and main_ref.has_method("play_sfx"):
				main_ref.play_sfx("claw")
