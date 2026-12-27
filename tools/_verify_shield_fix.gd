extends SceneTree

var _frames := 0
var _main: Node = null
var _cam: Camera3D = null
var _sb: Node3D = null

func _init() -> void:
	_main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(_main)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 10:
		_main.call("switch_level", "lobby")
		_main.call("start_game")
		# Spawn a fresh shield_breacher cleanly in front of a side-angle closeup camera
		var es: GDScript = load("res://scripts/Enemy.gd")
		_sb = es.new() as Node3D
		_main.add_child(_sb)
		_sb.call("setup", "shield_breacher", 1, _main, _main.player)
		_sb.global_position = Vector3(0.0, 0.0, 0.0)
		_sb.rotation_degrees = Vector3(0.0, 0.0, 0.0)
		_cam = Camera3D.new()
		_cam.fov = 45.0
		_cam.current = true
		root.add_child(_cam)
		var l1 := OmniLight3D.new()
		l1.position = Vector3(2.2, 2.2, -2.2)
		l1.light_energy = 8.0
		l1.omni_range = 12.0
		root.add_child(l1)
		var l2 := OmniLight3D.new()
		l2.position = Vector3(-2.0, 1.8, -1.6)
		l2.light_energy = 5.0
		l2.omni_range = 12.0
		root.add_child(l2)
		_cam.look_at_from_position(Vector3(1.85, 1.35, -0.55), Vector3(0.0, 1.12, -0.42), Vector3.UP)
	if _frames == 30:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screens"))
		var img := root.get_texture().get_image()
		if img:
			img.save_png(ProjectSettings.globalize_path("res://screens/shield_breacher_fixed.png"))
			print("SAVED: screens/shield_breacher_fixed.png")
		quit(0)
		return true
	return false
