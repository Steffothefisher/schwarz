extends SceneTree

const OUT_DIR := "C:/Users/w3rti/.gemini/antigravity/brain/2489369a-7fa1-451b-83cf-61eb02c44bfa/warehouse_rave_qa"

func _init() -> void:
	call_deferred("_run")

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await _wait_frames(10)
	main.switch_level("warehouse_rave")
	main.hud.show_start(false)
	await _wait_frames(20)

	var cam := Camera3D.new()
	cam.fov = 68.0
	main.add_child(cam)
	cam.current = true
	cam.global_position = Vector3(0.0, 6.2, 24.0)
	cam.look_at(Vector3(0.0, 8.2, -30.0), Vector3.UP)
	await _wait_frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT_DIR + "/rave_wide.png")

	await _wait_frames(25)
	cam.global_position = Vector3(-16.0, 4.5, 6.0)
	cam.look_at(Vector3(0.0, 9.0, -32.0), Vector3.UP)
	await _wait_frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT_DIR + "/rave_angle.png")
	quit(0)
