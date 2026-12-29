extends Node3D
class_name Paintball

var main_ref = null
var vel: Vector3 = Vector3.ZERO
var paint_color: Color = Color(1.0, 0.12, 0.62)
var life: float = 2.5

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return

	vel.y -= 9.8 * delta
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
				if col_obj is Enemy and is_instance_valid(col_obj):
					main_ref._splat_enemy_limb(col_obj, hp, hn, paint_color)
					if not col_obj.dying:
						col_obj.take_damage(1.0, false, hp, vel.normalized())
				else:
					main_ref._spawn_paint_splat(hp, hn, paint_color)
			queue_free()
			return
	global_position = next_p
