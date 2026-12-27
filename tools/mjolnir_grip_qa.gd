extends SceneTree

const OUT_DIR := "C:/Users/w3rti/.gemini/antigravity/brain/2489369a-7fa1-451b-83cf-61eb02c44bfa/mjolnir_grip_qa"

func _init() -> void:
	call_deferred("_run")

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _save_shot(filename: String) -> void:
	await _wait_frames(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/" + filename)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await _wait_frames(10)
	main.game_mode = "thor_experience"
	main.start_game()
	await _wait_frames(12)

	var p = main.player
	p.autopilot_enabled = false
	p.cam_yaw = 0.0
	p.cam_pitch = 0.0
	p.global_position = Vector3(0.0, 0.05, 10.0)
	p.velocity = Vector3.ZERO
	await _wait_frames(8)

	var rh: Vector3 = p.right_hand_attach.global_position
	var lh: Vector3 = p.left_hand_attach.global_position
	var rg: Vector3 = p.mjolnir_mesh.to_global(Vector3(0.0, 0.16, 0.0))
	var lg: Vector3 = p.mjolnir_l_mesh.to_global(Vector3(0.0, 0.16, 0.0))
	print("RIGHT_GRIP_GAP: %.3fm  (hand=%s grip=%s)" % [rh.distance_to(rg), rh, rg])
	print("LEFT_GRIP_GAP:  %.3fm  (hand=%s grip=%s)" % [lh.distance_to(lg), lh, lg])

	var cam := Camera3D.new()
	cam.fov = 50.0
	main.add_child(cam)
	cam.current = true
	var light := OmniLight3D.new()
	light.light_color = Color(0.96, 0.98, 1.0)
	light.light_energy = 8.0
	light.omni_range = 16.0
	main.add_child(light)

	# Rear view (same angle as user's screenshot!)
	light.global_position = p.global_position + Vector3(0.8, 2.2, 2.0)
	cam.global_position = p.global_position + Vector3(0.25, 1.45, 2.6)
	cam.look_at(p.global_position + Vector3(0.0, 1.15, 0.0), Vector3.UP)
	await _save_shot("thor_grip_rear.png")

	# Front view
	light.global_position = p.global_position + Vector3(-0.8, 2.2, -2.0)
	cam.global_position = p.global_position + Vector3(0.0, 1.40, -2.6)
	cam.look_at(p.global_position + Vector3(0.0, 1.15, 0.0), Vector3.UP)
	await _save_shot("thor_grip_front.png")

	# Close-up right hand
	light.global_position = rh + Vector3(0.8, 0.9, 0.8)
	cam.global_position = rh + Vector3(0.85, 0.15, 0.55)
	cam.look_at(rh, Vector3.UP)
	await _save_shot("thor_grip_right_close.png")

	# Close-up left hand
	light.global_position = lh + Vector3(-0.8, 0.9, 0.8)
	cam.global_position = lh + Vector3(-0.85, 0.15, 0.55)
	cam.look_at(lh, Vector3.UP)
	await _save_shot("thor_grip_left_close.png")

	quit(0)
