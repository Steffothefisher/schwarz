extends Node3D
class_name GlassHazard

var main_ref = null
var radius: float = 1.6
var life: float = 6.5
var tick_cd: float = 0.25

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	tick_cd -= delta
	if tick_cd > 0.0:
		return
	tick_cd = 0.45
	if main_ref != null and "enemies" in main_ref:
		for e in main_ref.enemies:
			if is_instance_valid(e) and not e.dying:
				var flat_d := Vector2(e.global_position.x - global_position.x, e.global_position.z - global_position.z).length()
				var dy := absf(e.global_position.y - global_position.y)
				if flat_d <= radius and dy <= 1.2:
					e.stun_timer = maxf(e.stun_timer, 0.2)
					e.take_damage(10.0, false, e.global_position + Vector3(0.0, 0.15, 0.0), Vector3.UP)
					if main_ref.has_method("play_sfx"):
						main_ref.play_sfx("glass_step")
