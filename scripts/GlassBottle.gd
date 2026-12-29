extends Node3D
class_name GlassBottle

var main_ref = null
var vel: Vector3 = Vector3.ZERO
var life: float = 4.5
var spin_axis: Vector3 = Vector3(1.0, 0.35, 0.2).normalized()

func _ready() -> void:
	_build_bottle_mesh()

func _build_bottle_mesh() -> void:
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.16, 0.62, 0.26, 0.72)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.roughness = 0.08
	gmat.metallic = 0.15
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.85, 0.68, 0.22)
	cap_mat.metallic = 0.85
	cap_mat.roughness = 0.25

	# Bottle body
	var body := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.068
	bm.bottom_radius = 0.072
	bm.height = 0.24
	bm.radial_segments = 14
	body.mesh = bm
	body.material_override = gmat
	add_child(body)

	# Shoulder taper
	var sh := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.026
	sm.bottom_radius = 0.068
	sm.height = 0.08
	sm.radial_segments = 14
	sh.mesh = sm
	sh.position = Vector3(0.0, 0.16, 0.0)
	sh.material_override = gmat
	add_child(sh)

	# Narrow neck
	var neck := MeshInstance3D.new()
	var nm := CylinderMesh.new()
	nm.top_radius = 0.024
	nm.bottom_radius = 0.026
	nm.height = 0.10
	nm.radial_segments = 12
	neck.mesh = nm
	neck.position = Vector3(0.0, 0.25, 0.0)
	neck.material_override = gmat
	add_child(neck)

	# Gold bottle cap
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.027
	cm.bottom_radius = 0.027
	cm.height = 0.024
	cm.radial_segments = 12
	cap.mesh = cm
	cap.position = Vector3(0.0, 0.305, 0.0)
	cap.material_override = cap_mat
	add_child(cap)

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return

	vel.y -= 24.0 * delta
	rotate(spin_axis, 11.0 * delta)
	var next_p: Vector3 = global_position + vel * delta
	var sp := get_world_3d().direct_space_state
	if sp != null:
		var q := PhysicsRayQueryParameters3D.create(global_position, next_p)
		q.collision_mask = 1 | 4 | 8
		var hit := sp.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			var hn: Vector3 = (hit["normal"] as Vector3).normalized()
			var col_obj = hit["collider"]
			if main_ref != null:
				if main_ref.has_method("spawn_glass_shatter"):
					main_ref.spawn_glass_shatter(hp, hn)
				if main_ref.has_method("play_sfx"):
					main_ref.play_sfx("glass_break")
				if col_obj is Enemy and is_instance_valid(col_obj) and not col_obj.dying:
					var is_hs: bool = hp.y >= col_obj.global_position.y + 1.25
					col_obj.stun_timer = maxf(col_obj.stun_timer, 1.6)
					col_obj.take_damage(120.0 if is_hs else 45.0, is_hs, hp, vel.normalized())
			queue_free()
			return
	global_position = next_p
