extends CanvasLayer

var main_ref: Node = null
var panel: PanelContainer = null
var hint_lbl: Label = null
var sliders: Dictionary = {0: {}, 1: {}}

func setup(p_main: Node) -> void:
	main_ref = p_main
	layer = 18
	_build_ui()
	visible = true
	panel.visible = false
	hint_lbl.visible = true

func toggle_open() -> void:
	panel.visible = not panel.visible
	if hint_lbl != null:
		hint_lbl.visible = not panel.visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if panel.visible else Input.MOUSE_MODE_CAPTURED

func set_panel_visible(show_p: bool) -> void:
	panel.visible = show_p
	if hint_lbl != null:
		hint_lbl.visible = not show_p
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if show_p else Input.MOUSE_MODE_CAPTURED

func _build_ui() -> void:
	panel = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -390.0
	panel.offset_top = -310.0
	panel.offset_right = 390.0
	panel.offset_bottom = 310.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.11, 0.94)
	sb.border_color = Color(0.28, 0.88, 1.0, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	panel.add_child(root_vb)

	var title := Label.new()
	title.text = "AI ARENA 20v20 — BOT PROFILES ([B] Toggle · [K] Reset)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	root_vb.add_child(title)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	root_vb.add_child(cols)

	_build_team_col(cols, 0, "TEAM BLUE", Color(0.28, 0.72, 1.0))
	_build_team_col(cols, 1, "TEAM RED", Color(1.0, 0.34, 0.30))

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	root_vb.add_child(btn_row)

	var start_b := Button.new()
	start_b.text = "START / RESET 20v20"
	start_b.custom_minimum_size = Vector2(210, 36)
	start_b.pressed.connect(func():
		if main_ref != null and main_ref.has_method("start_ai_arena_battle"):
			main_ref.start_ai_arena_battle()
		set_panel_visible(false)
	)
	btn_row.add_child(start_b)

	var close_b := Button.new()
	close_b.text = "CLOSE [B]"
	close_b.custom_minimum_size = Vector2(120, 36)
	close_b.pressed.connect(func():
		set_panel_visible(false)
	)
	btn_row.add_child(close_b)

	# Bottom-right tooltip while in AI Arena
	hint_lbl = Label.new()
	hint_lbl.text = "Press B to enter Bot Settings"
	hint_lbl.anchor_left = 1.0
	hint_lbl.anchor_top = 1.0
	hint_lbl.anchor_right = 1.0
	hint_lbl.anchor_bottom = 1.0
	hint_lbl.offset_left = -250.0
	hint_lbl.offset_top = -38.0
	hint_lbl.offset_right = -18.0
	hint_lbl.offset_bottom = -12.0
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_lbl.add_theme_font_size_override("font_size", 13)
	hint_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0, 0.85))
	hint_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	hint_lbl.add_theme_constant_override("outline_size", 4)
	add_child(hint_lbl)

func _build_team_col(parent: HBoxContainer, team_id: int, label_txt: String, col: Color) -> void:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 5)
	parent.add_child(vb)

	var hdr := Label.new()
	hdr.text = label_txt
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", col)
	vb.add_child(hdr)

	var prow := HBoxContainer.new()
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	prow.add_theme_constant_override("separation", 4)
	vb.add_child(prow)
	for pn in ["rush", "tactical", "sniper", "chaos"]:
		var pb := Button.new()
		pb.text = pn.to_upper()
		pb.add_theme_font_size_override("font_size", 11)
		pb.pressed.connect(func(): _apply_preset(team_id, pn))
		prow.add_child(pb)

	# Swappable Callable tactic dropdowns per team (Tactics.gd -> TeamConfig.gd)!
	var tac_script: GDScript = load("res://scripts/Tactics.gd")
	var fn_defs := [
		["TARGET", "pick_target_name", tac_script.TARGET_MODES],
		["MOVE", "movement_name", tac_script.MOVE_MODES],
		["SPECIAL", "special_name", tac_script.SPECIAL_MODES],
	]
	for fd in fn_defs:
		var frow := HBoxContainer.new()
		frow.add_theme_constant_override("separation", 6)
		vb.add_child(frow)
		var flbl := Label.new()
		flbl.text = str(fd[0])
		flbl.custom_minimum_size = Vector2(96, 20)
		flbl.add_theme_font_size_override("font_size", 11)
		frow.add_child(flbl)
		var opt := OptionButton.new()
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var modes: Array = fd[2]
		var prop_k: String = str(fd[1])
		var cur_cfg = _get_config(team_id)
		var cur_val: String = str(cur_cfg.get(prop_k)) if cur_cfg != null else str(modes[0])
		var sel_idx := 0
		for mi in range(modes.size()):
			var mv: String = str(modes[mi])
			opt.add_item(mv.to_upper())
			if mv == cur_val:
				sel_idx = mi
		opt.select(sel_idx)
		opt.item_selected.connect(func(idx: int):
			var cfg = _get_config(team_id)
			if cfg != null:
				cfg.set(prop_k, str(modes[idx]))
				cfg.call("bind_callables")
		)
		frow.add_child(opt)

	var defs := [
		["aggression", "Aggression", 0.0, 1.0, 0.05],
		["preferred_range", "Range (m)", 2.0, 35.0, 1.0],
		["retreat_hp_ratio", "Retreat HP", 0.0, 1.0, 0.05],
		["flank_chance", "Flank", 0.0, 1.0, 0.05],
		["strafe_intensity", "Strafe", 0.0, 1.0, 0.05],
		["jump_dodge_chance", "Jump Dodge", 0.0, 1.0, 0.05],
		["separation_radius", "Separation", 0.5, 4.0, 0.1],
		["focus_fire", "Focus Fire", 0.0, 1.0, 0.05],
		["suppression_fear", "Cover Fear", 0.0, 1.0, 0.05],
		["reaction_time", "Reaction (s)", 0.2, 2.0, 0.05],
	]
	for d in defs:
		var prop: String = str(d[0])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		vb.add_child(row)
		var lbl := Label.new()
		lbl.text = str(d[1])
		lbl.custom_minimum_size = Vector2(96, 18)
		lbl.add_theme_font_size_override("font_size", 11)
		row.add_child(lbl)
		var sl := HSlider.new()
		sl.min_value = float(d[2])
		sl.max_value = float(d[3])
		sl.step = float(d[4])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var prof = _get_profile(team_id)
		sl.value = float(prof.get(prop)) if prof != null else float(d[2])
		var val_l := Label.new()
		val_l.custom_minimum_size = Vector2(36, 18)
		val_l.text = "%.2f" % sl.value if float(d[4]) < 1.0 else "%.0f" % sl.value
		val_l.add_theme_font_size_override("font_size", 11)
		sl.value_changed.connect(func(v: float):
			var pf = _get_profile(team_id)
			if pf != null:
				pf.set(prop, v)
			val_l.text = "%.2f" % v if float(d[4]) < 1.0 else "%.0f" % v
		)
		row.add_child(sl)
		row.add_child(val_l)
		sliders[team_id][prop] = sl

func _get_profile(team_id: int):
	if main_ref == null:
		return null
	return main_ref.arena_blue_profile if team_id == 0 else main_ref.arena_red_profile

func _get_config(team_id: int):
	if main_ref == null:
		return null
	return main_ref.arena_blue_config if team_id == 0 else main_ref.arena_red_config

func _apply_preset(team_id: int, preset_name: String) -> void:
	if main_ref == null:
		return
	var bp_script: GDScript = load("res://scripts/BotProfile.gd")
	var new_p = bp_script.call("make_preset", preset_name)
	if team_id == 0:
		main_ref.arena_blue_profile = new_p
	else:
		main_ref.arena_red_profile = new_p
	for prop in sliders[team_id].keys():
		var sl: HSlider = sliders[team_id][prop]
		sl.value = float(new_p.get(prop))
