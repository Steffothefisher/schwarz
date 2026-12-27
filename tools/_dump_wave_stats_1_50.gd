extends SceneTree

var _main: Node = null
var _w := 1
var _frames := 0
var _lines: Array[String] = []

func _init() -> void:
	_main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(_main)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 5:
		_main.call("switch_level", "lobby")
		_main.call("start_game")
		_lines.append("# Schwarz — Echte Gegner-Übersicht (Wave 1–50)")
		_lines.append("")
		_lines.append("| Wave | Gegner | Gesamt-HP | dmg_mult | Typen (Anzahl) |")
		_lines.append("| ---: | ---: | ---: | ---: | --- |")
	if _frames >= 8 and _w <= 50:
		for e in _main.enemies:
			if is_instance_valid(e):
				e.queue_free()
		_main.enemies.clear()
		_main.set("wave", _w)
		_main.call("spawn_wave", _w)

		var total_hp := 0.0
		var cnt := 0
		var dm := 0.0
		var by_type := {}
		for e in _main.enemies:
			if not is_instance_valid(e):
				continue
			cnt += 1
			total_hp += float(e.get("max_hp"))
			dm = float(e.get("dmg_mult"))
			var t := str(e.get("enemy_type"))
			by_type[t] = int(by_type.get(t, 0)) + 1

		var parts: Array[String] = []
		var keys := by_type.keys()
		keys.sort()
		for k in keys:
			parts.append("%s:%d" % [str(k), int(by_type[k])])
		var row := "| %d | %d | %.0f | %.2fx | %s |" % [_w, cnt, total_hp, dm, ", ".join(parts)]
		_lines.append(row)
		print(row)
		_w += 1
	elif _w > 50:
		var out_path := ProjectSettings.globalize_path("res://WAVE_1_50_OVERVIEW.md")
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(_lines) + "\n")
			f.close()
			print("SAVED: WAVE_1_50_OVERVIEW.md")
		quit(0)
		return true
	return false
