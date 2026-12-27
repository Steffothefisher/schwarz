extends SceneTree

var _frames := 0
var _t_start := 0
var _scene: Node = null

func _init() -> void:
	_scene = load("res://scenes/AlpineValleyPlayable.tscn").instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 40:
		_t_start = Time.get_ticks_usec()
	if _frames == 120:
		var dt := float(Time.get_ticks_usec() - _t_start) / 1000000.0
		var fps := 80.0 / maxf(dt, 0.001)
		var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var vram := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
		print("ALPINE_INGAME_STATS: steady_fps=%.1f draws=%d prims=%d vram_mb=%.1f" % [fps, draws, prims, vram])
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screens"))
		var img := root.get_texture().get_image()
		if img:
			img.save_png(ProjectSettings.globalize_path("res://screens/alpine_valley_ingame_preview.png"))
			print("SAVED: screens/alpine_valley_ingame_preview.png (%dx%d)" % [img.get_width(), img.get_height()])
		quit(0)
		return true
	return false
