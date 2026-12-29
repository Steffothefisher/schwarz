extends Node3D
class_name ProximityMine

var main_ref = null
var vel: Vector3 = Vector3.ZERO
var stuck: bool = false
var armed: bool = false
var arm_timer: float = 0.55
var life: float = 45.0
var blink_t: float = 0.0
var led_mi: MeshInstance3D = null
var ring_mi: MeshInstance3D = null

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return

	if not stuck:
		vel.y -= 24.0 * delta
		var next_p: Vector3 = global_position + vel * delta
		var sp := get_world_3d().direct_space_state
		if sp != null:
			var q := PhysicsRayQueryParameters3D.create(global_position, next_p)
			q.collision_mask = 1
			var hit := sp.intersect_ray(q)
			if not hit.is_empty():
				var hp: Vector3 = hit["position"]
				var hn: Vector3 = (hit["normal"] as Vector3).normalized()
				global_position = hp + hn * 0.04
				if absf(hn.dot(Vector3.UP)) < 0.99:
					var up_b := hn
					var fwd_b := up_b.cross(Vector3.UP).normalized()
					if fwd_b.length_squared() < 0.01:
						fwd_b = Vector3.FORWARD
					var right_b := fwd_b.cross(up_b).normalized()
					global_transform.basis = Basis(right_b, up_b, fwd_b).orthonormalized()
				stuck = true
				if main_ref != null and main_ref.has_method("play_sfx"):
					main_ref.play_sfx("wall_kick")
				return
		global_position = next_p
		return

	if not armed:
		arm_timer -= delta
		if arm_timer <= 0.0:
			armed = true
			if ring_mi != null:
				# Always project the trigger ring flat onto the floor below (even when mine is mounted vertically on a wall!)
				var ring_pos := global_position
				var sp_r := get_world_3d().direct_space_state
				if sp_r != null:
					var qr := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.2, 0.0), global_position - Vector3(0.0, 6.0, 0.0))
					qr.collision_mask = 1
					var hr := sp_r.intersect_ray(qr)
					if not hr.is_empty():
						ring_pos = hr["position"] as Vector3
				ring_mi.visible = true
				ring_mi.global_transform = Transform3D(Basis.IDENTITY, ring_pos + Vector3(0.0, 0.03, 0.0))
		return

	blink_t += delta
	if led_mi != null:
		led_mi.visible = fmod(blink_t, 0.5) < 0.22

	if main_ref != null and "enemies" in main_ref:
		for e in main_ref.enemies:
			if is_instance_valid(e) and not e.dying:
				if e.global_position.distance_to(global_position) <= 3.2:
					main_ref.trigger_explosion(global_position + Vector3(0.0, 0.25, 0.0), 5.0, 220.0, "PROXIMITY MINE")
					queue_free()
					return
