extends SceneTree
func _init():
	var main_scene := load("res://scenes/Main.tscn") as PackedScene
	var main := main_scene.instantiate()
	root.add_child(main)
	call_deferred("_test_proj", main)

func _test_proj(main: Node) -> void:
	main.call("start_game")
	await physics_frame
	await physics_frame
	var p: Node = main.pillars[0]
	var origin: Vector3 = p.global_position + Vector3(0.0, -12.0, 6.0)
	var target: Vector3 = p.global_position + Vector3(0.0, -12.0, 0.0)
	var dir: Vector3 = (target - origin).normalized()
	print("PILLAR_BEFORE: broken=%d stage=%d intact=%s hp=%.1f" % [p.chunks_broken, p.stage, str(p.intact_active), p.hp])
	main.call("spawn_bullet", origin, dir, true, 50.0, 120.0, 0.0)
	for _i in range(20):
		await physics_frame
	print("PILLAR_AFTER_BULLET: broken=%d stage=%d intact=%s hp=%.1f" % [p.chunks_broken, p.stage, str(p.intact_active), p.hp])
	print("DESTR_PTS=%.1f DEBRIS=%d" % [main.destruction_points, main.rigid_debris.size()])
	var dl: Node = main.destructible_lights[0]
	print("LIGHT_BEFORE: intact=%s" % str(dl.get("broken")))
	main.call("spawn_explosion", dl.global_position, 10.0, 150.0, "TEST")
	for _i in range(5):
		await physics_frame
	print("LIGHT_AFTER_EXP: broken=%s" % str(dl.get("broken")))
	print("DESTR_PTS_AFTER_EXP=%.1f" % main.destruction_points)
	quit(0)
