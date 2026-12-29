extends CanvasLayer
class_name HUD

## Crisp Neo-Noir HUD for Godot 4:
## HP, Bullet Time, Ammo, Rockets, Grenades, Painkillers,
## Combo Style Rank (D->S), Centered Crosshair, Live Radar, Vignettes & Menus.

var main_ref: Node = null

var hp_bar: ProgressBar
var bt_bar: ProgressBar
var bt_lbl: Label
var bt_bar_top: ProgressBar
var bt_lbl_top: Label
var ammo_lbl: Label
var rockets_lbl: Label
var grenades_lbl: Label
var pk_lbl: Label
var wave_lbl: Label
var enemies_lbl: Label
var score_lbl: Label
var banner_lbl: Label
var choose_weapon_lbl: Label
var combo_lbl: Label
var bt_vig: ColorRect
var hit_vig: ColorRect
var bodycam_rect: ColorRect
var bodycam_lbl: Label
var bodycam_enabled: bool = true
var hit_timer: float = 0.0
var banner_timer: float = 0.0
var hitmarker_timer: float = 0.0
var hitmarker_crit: bool = false
var crosshair_ticks: Array[ColorRect] = []
var crosshair_dot: ColorRect
var crosshair_canvas: Control = null
var crosshair_style: int = 1 # Default: 1=Minimal (Red Dot)
var crosshair_dropdowns: Array[OptionButton] = []
var weather_dropdowns: Array[OptionButton] = []
var weather_idx: int = 0
var controller_panel: PanelContainer = null
var controller_dropdowns: Dictionary = {}
var keyboard_panel: PanelContainer = null
var keyboard_dropdowns: Dictionary = {}
var weapon_wheel: Control = null
const WeaponWheelScript := preload("res://scripts/WeaponWheel.gd")
var info_panel: PanelContainer = null
var unlock_overlay: VBoxContainer = null
var unlock_tag_lbl: Label = null
var unlock_title_lbl: Label = null
var unlock_desc_lbl: Label = null
const WEATHER_IDS := ["auto", "sun", "rain", "fog", "night", "sunrise"]
const WEATHER_NAMES := [
	"Random (Open Maps)",
	"Sun",
	"Rain",
	"Light Fog",
	"Night",
	"Sunrise"
]
var crosshair_color_now: Color = Color(1, 1, 1, 0.92)
var crosshair_dot_color_now: Color = Color(1.0, 0.16, 0.16, 0.96)
const CROSSHAIR_NAMES := [
	"Classic (Plus + Dot)",
	"Minimal (Dot Only)",
	"Tactical (Circle + Dot)",
	"Matrix (X-Cross)",
	"Sniper (Brackets)"
]
var sniper_scope_ctrl: Control = null
var radar_ctrl: RadarControl
var radar_lbl: Label = null
var fps_lbl: Label = null
var _fps_update_cd: float = 0.0
var pause_stats_lbl: Label
var debug_panel: PanelContainer = null
var debug_lbl: Label = null
var weapon_buttons: Dictionary = {}
var weapon_rotator_labels: Array[Label] = []
var active_weapon_lbl: Label = null
var active_weapon_box_style: StyleBoxFlat = null
var active_weapon_cd_bar: ColorRect = null

var start_overlay: PanelContainer
var pause_overlay: PanelContainer
var fade_rect: ColorRect = null
var gameover_overlay: PanelContainer
var gameover_desc: Label
var level_cards: Dictionary = {}
var mode_buttons: Dictionary = {}
var bt_mode_buttons: Dictionary = {}
var selected_start_level: String = "lobby"
var selected_game_mode: String = "schwarz_experience"
var selected_unlimited_bt: bool = true

func setup(p_main: Node) -> void:
	main_ref = p_main
	_build_ui()

func _build_ui() -> void:
	# Unified smooth rounded sans-serif font (Nunito-Regular.ttf) for ALL UI elements
	var ui_font: Font = null
	var f_res: FontFile = load("res://assets/fonts/Nunito-Regular.ttf") as FontFile
	if f_res == null:
		var ff := FontFile.new()
		if ff.load_dynamic_font(ProjectSettings.globalize_path("res://assets/fonts/Nunito-Regular.ttf")) == OK:
			f_res = ff
	if f_res != null:
		f_res.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		f_res.hinting = TextServer.HINTING_LIGHT
		f_res.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		f_res.multichannel_signed_distance_field = false
		f_res.generate_mipmaps = true
		f_res.oversampling = 0.0 # Auto-match native monitor HiDPI resolution!
		ui_font = f_res
	else:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Nunito", "Segoe UI", "Calibri", "Arial"])
		sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		sf.hinting = TextServer.HINTING_NONE
		sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		ui_font = sf
	var ui_theme := Theme.new()
	ui_theme.default_font = ui_font
	ui_theme.default_font_size = 14
	# Apply unified font to all controls added to this CanvasLayer via scene-level theme propagation
	var _root_theme_setter := func(n: Node) -> void:
		if n is Control and (n as Control).theme == null:
			(n as Control).theme = ui_theme
	child_entered_tree.connect(_root_theme_setter)

	# Bullet Time & Hit Vignettes
	bt_vig = ColorRect.new()
	bt_vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	bt_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bt_vig.color = Color(0.01, 0.225, 0.39, 0.0) # 50% darker slow-mo overlay
	add_child(bt_vig)

	hit_vig = ColorRect.new()
	hit_vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit_vig.color = Color(0.88, 0.12, 0.15, 0.0)
	add_child(hit_vig)

	# Optional Bodycam Fullscreen Post-Processing Shader (toggle with [B])
	bodycam_rect = ColorRect.new()
	bodycam_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bodycam_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bodycam_rect.visible = bodycam_enabled
	var bc_shader := Shader.new()
	bc_shader.code = """
shader_type canvas_item;
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float distortion : hint_range(0.0, 0.25) = 0.0;
uniform float aberration : hint_range(0.0, 0.01) = 0.0026;
uniform float grain_strength : hint_range(0.0, 0.15) = 0.0;
uniform float vignette_strength : hint_range(0.0, 1.5) = 0.58;

float rand(vec2 co) {
	return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - 0.5;
	float r2 = dot(centered, centered);
	// Subtle fisheye barrel distortion
	vec2 dist_uv = centered * (1.0 + distortion * r2 * 3.2) + 0.5;
	if (dist_uv.x < 0.0 || dist_uv.x > 1.0 || dist_uv.y < 0.0 || dist_uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		// Edge chromatic aberration
		vec2 ca_off = centered * aberration * (1.0 + r2 * 5.0);
		float r = texture(SCREEN_TEXTURE, dist_uv + ca_off).r;
		float g = texture(SCREEN_TEXTURE, dist_uv).g;
		float b = texture(SCREEN_TEXTURE, dist_uv - ca_off).b;
		vec3 col = vec3(r, g, b);
		// Desaturated gritty bodycam contrast + cool tint
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(vec3(lum), col, 0.78);
		col = (col - 0.5) * 1.12 + 0.5;
		// Animated sensor film grain
		float n = (rand(dist_uv * vec2(1280.0, 720.0) + vec2(TIME * 17.0, TIME * 29.0)) - 0.5) * grain_strength;
		col += vec3(n);
		// Lens vignette
		float vig = clamp(1.0 - r2 * vignette_strength * 2.2, 0.0, 1.0);
		col *= vig;
		COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	}
}
"""
	var bc_mat := ShaderMaterial.new()
	bc_mat.shader = bc_shader
	bodycam_rect.material = bc_mat
	add_child(bodycam_rect)

	fps_lbl = Label.new()
	fps_lbl.text = "FPS --"
	fps_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fps_lbl.offset_left = -108.0
	fps_lbl.offset_right = -14.0
	fps_lbl.offset_top = 56.0
	fps_lbl.offset_bottom = 78.0
	fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_lbl.add_theme_font_size_override("font_size", 14)
	fps_lbl.add_theme_color_override("font_color", Color(0.28, 0.96, 0.56))
	fps_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	fps_lbl.add_theme_constant_override("shadow_offset_x", 1)
	fps_lbl.add_theme_constant_override("shadow_offset_y", 1)
	add_child(fps_lbl)

	bodycam_lbl = Label.new()
	bodycam_lbl.text = "● REC  BODYCAM-04"
	bodycam_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bodycam_lbl.offset_left = -220
	bodycam_lbl.offset_right = -20
	bodycam_lbl.offset_top = 128
	bodycam_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bodycam_lbl.add_theme_color_override("font_color", Color(1.0, 0.22, 0.22, 0.92))
	bodycam_lbl.add_theme_font_size_override("font_size", 14)
	bodycam_lbl.visible = false # Hidden per user request
	add_child(bodycam_lbl)

	# Fullscreen Sniper Scope Overlay (visible when Sniper [7] + Right Mouse Button!)
	var scope_script := GDScript.new()
	scope_script.source_code = """
extends Control
func _draw() -> void:
	var sz := get_viewport_rect().size
	var c := sz * 0.5
	var r := minf(sz.x, sz.y) * 0.42
	# Solid black mask outside the circular scope lens
	var ring_steps := 72
	for i in range(ring_steps):
		var a0 := (float(i) / float(ring_steps)) * TAU
		var a1 := (float(i + 1) / float(ring_steps)) * TAU
		var p0 := c + Vector2(cos(a0), sin(a0)) * r
		var p1 := c + Vector2(cos(a1), sin(a1)) * r
		var far0 := c + Vector2(cos(a0), sin(a0)) * (maxf(sz.x, sz.y) * 1.2)
		var far1 := c + Vector2(cos(a1), sin(a1)) * (maxf(sz.x, sz.y) * 1.2)
		draw_colored_polygon(PackedVector2Array([p0, p1, far1, far0]), Color(0.0, 0.0, 0.0, 0.98))
	# Crisp metallic glass scope bezel ring
	draw_arc(c, r, 0.0, TAU, 72, Color(0.25, 0.34, 0.3, 0.9), 4.0)
	draw_arc(c, r - 3.0, 0.0, TAU, 72, Color(0.55, 0.95, 0.78, 0.35), 1.5)
	# Ultra-fine Mil-Dot crosshair lines
	draw_line(Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), Color(0.1, 0.14, 0.12, 0.85), 1.2)
	draw_line(Vector2(c.x, c.y - r), Vector2(c.x, c.y + r), Color(0.1, 0.14, 0.12, 0.85), 1.2)
	# Rangefinder mil-dot ticks
	for t in [-5, -4, -3, -2, -1, 1, 2, 3, 4, 5]:
		var off := float(t) * (r * 0.13)
		var tlen := 8.0 if abs(t) % 2 == 0 else 4.5
		draw_line(Vector2(c.x + off, c.y - tlen), Vector2(c.x + off, c.y + tlen), Color(0.15, 0.2, 0.18, 0.9), 1.3)
		draw_line(Vector2(c.x - tlen, c.y + off), Vector2(c.x + tlen, c.y + off), Color(0.15, 0.2, 0.18, 0.9), 1.3)
	# Glowing red precision center dot
	draw_circle(c, 3.0, Color(1.0, 0.18, 0.18, 0.95))
"""
	scope_script.reload()
	sniper_scope_ctrl = Control.new()
	sniper_scope_ctrl.set_script(scope_script)
	sniper_scope_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	sniper_scope_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sniper_scope_ctrl.visible = false
	add_child(sniper_scope_ctrl)

	# Exact Center Crosshair (custom vector Control supporting 5 selectable styles!)
	var ch_draw := Control.new()
	ch_draw.size = Vector2(44, 44)
	ch_draw.set_anchors_preset(Control.PRESET_CENTER)
	ch_draw.offset_left = -22
	ch_draw.offset_top = -22
	ch_draw.offset_right = 22
	ch_draw.offset_bottom = 22
	ch_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ch_draw.draw.connect(_draw_crosshair)
	add_child(ch_draw)
	crosshair_canvas = ch_draw

	var ch_outer := ColorRect.new()
	ch_outer.size = Vector2(22, 22)
	ch_outer.set_anchors_preset(Control.PRESET_CENTER)
	ch_outer.offset_left = -11
	ch_outer.offset_top = -11
	ch_outer.offset_right = 11
	ch_outer.offset_bottom = 11
	ch_outer.color = Color(1, 1, 1, 0.0)
	ch_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ch_outer.visible = false # Drawn crisply by crosshair_canvas now!
	add_child(ch_outer)

	var dot := ColorRect.new()
	dot.size = Vector2(4, 4)
	dot.position = Vector2(9, 9)
	dot.color = Color(0.22, 0.85, 1.0, 0.95)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ch_outer.add_child(dot)
	crosshair_dot = dot
	for rect_args in [
		[Vector2(10, 0), Vector2(2, 6)],
		[Vector2(10, 16), Vector2(2, 6)],
		[Vector2(0, 10), Vector2(6, 2)],
		[Vector2(16, 10), Vector2(6, 2)]
	]:
		var tick := ColorRect.new()
		tick.position = rect_args[0]
		tick.size = rect_args[1]
		tick.color = Color(1, 1, 1, 0.92)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ch_outer.add_child(tick)
		crosshair_ticks.append(tick)

	# Live Schwarz Lobby Radar (top-left below HUD bar)
	radar_ctrl = RadarControl.new()
	radar_ctrl.main_ref = main_ref
	radar_ctrl.position = Vector2(14, 78)
	radar_ctrl.size = Vector2(132, 132)
	add_child(radar_ctrl)
	var rl := Label.new()
	rl.text = "LOBBY RADAR"
	radar_lbl = rl
	rl.position = Vector2(14, 212)
	rl.custom_minimum_size = Vector2(132, 18)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rl.add_theme_font_size_override("font_size", 11)
	rl.add_theme_color_override("font_color", Color(0.42, 0.92, 0.72))
	add_child(rl)

	# Top Bar Container
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 14
	top.offset_top = 12
	top.offset_right = -14
	top.offset_bottom = 66
	var top_style := StyleBoxFlat.new()
	top_style.bg_color = Color(0.06, 0.07, 0.08, 0.56)
	top_style.corner_radius_top_left = 8
	top_style.corner_radius_top_right = 8
	top_style.corner_radius_bottom_left = 8
	top_style.corner_radius_bottom_right = 8
	top_style.border_color = Color(1, 1, 1, 0.08)
	top_style.set_border_width_all(1)
	top.add_theme_stylebox_override("panel", top_style)
	add_child(top)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.add_child(hbox)

	var logo_tex: Texture2D = load("res://assets/textures/schwarz_logo.png") as Texture2D
	if logo_tex == null:
		var limg := Image.load_from_file(ProjectSettings.globalize_path("res://assets/textures/schwarz_logo.png"))
		if limg != null and not limg.is_empty():
			logo_tex = ImageTexture.create_from_image(limg)
	if logo_tex != null:
		var brand_logo := TextureRect.new()
		brand_logo.texture = logo_tex
		brand_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		brand_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		brand_logo.custom_minimum_size = Vector2(146, 22)
		hbox.add_child(brand_logo)
	else:
		var brand := Label.new()
		brand.text = "SCHWARZ"
		brand.add_theme_color_override("font_color", Color(0.95, 0.28, 0.28))
		brand.add_theme_font_size_override("font_size", 14)
		hbox.add_child(brand)

	hp_bar = _make_bar(hbox, Color(0.22, 0.82, 0.45), "HP")
	bt_bar_top = _make_bar(hbox, Color(0.22, 0.74, 0.97), "BULLET TIME")
	bt_lbl_top = bt_lbl

	ammo_lbl = _make_stat(hbox, "AMMO 24/24")
	rockets_lbl = _make_stat(hbox, "RKT 5")
	grenades_lbl = _make_stat(hbox, "GRN 5")
	pk_lbl = _make_stat(hbox, "MED 2")
	wave_lbl = _make_stat(hbox, "W1")
	enemies_lbl = _make_stat(hbox, "FOES 0")
	score_lbl = _make_stat(hbox, "0 PTS")

	# Concept-art centered "FOCUS // BULLET TIME" segmented bar above bottom dock!
	var focus_box := VBoxContainer.new()
	focus_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	focus_box.offset_left = -130
	focus_box.offset_right = 130
	focus_box.offset_top = -98
	focus_box.offset_bottom = -62
	focus_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(focus_box)
	var focus_bar := ProgressBar.new()
	focus_bar.show_percentage = false
	focus_bar.custom_minimum_size = Vector2(240, 6)
	focus_bar.value = 100
	var fbg := StyleBoxFlat.new()
	fbg.bg_color = Color(0.08, 0.09, 0.10, 0.52)
	fbg.set_corner_radius_all(3)
	focus_bar.add_theme_stylebox_override("background", fbg)
	var ffill := StyleBoxFlat.new()
	ffill.bg_color = Color(0.32, 0.72, 0.60, 0.66)
	ffill.set_corner_radius_all(3)
	focus_bar.add_theme_stylebox_override("fill", ffill)
	focus_box.add_child(focus_bar)
	var flbl := Label.new()
	flbl.text = "FOCUS // BULLET TIME"
	flbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flbl.add_theme_font_size_override("font_size", 11)
	flbl.add_theme_color_override("font_color", Color(0.76, 0.82, 0.80, 0.70))
	focus_box.add_child(flbl)
	bt_bar = focus_bar
	bt_lbl = flbl

	# Action Banner (top center, non-blocking with crisp outline)
	banner_lbl = Label.new()
	banner_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner_lbl.offset_left = -300
	banner_lbl.offset_right = 300
	banner_lbl.offset_top = 82
	banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_lbl.add_theme_font_size_override("font_size", 28)
	banner_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	banner_lbl.add_theme_constant_override("outline_size", 5)
	banner_lbl.modulate.a = 0.0
	banner_lbl.visible = false
	add_child(banner_lbl)

	# Dedicated always-crisp Choose Your Weapon prompt (never frozen by Engine.time_scale = 0!)
	choose_weapon_lbl = Label.new()
	choose_weapon_lbl.text = "CHOOSE YOUR WEAPON\n[Scroll / A·D]  ·  Any Key to Start"
	choose_weapon_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	choose_weapon_lbl.offset_left = -360
	choose_weapon_lbl.offset_right = 360
	choose_weapon_lbl.offset_top = -195
	choose_weapon_lbl.offset_bottom = -125
	choose_weapon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	choose_weapon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	choose_weapon_lbl.add_theme_font_size_override("font_size", 28)
	choose_weapon_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.22))
	choose_weapon_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
	choose_weapon_lbl.add_theme_constant_override("shadow_offset_y", 2)
	choose_weapon_lbl.visible = false
	add_child(choose_weapon_lbl)

	# Combo Label (top right)
	combo_lbl = Label.new()
	combo_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	combo_lbl.offset_left = -180
	combo_lbl.offset_right = -20
	combo_lbl.offset_top = 84
	combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	combo_lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.12))
	combo_lbl.add_theme_font_size_override("font_size", 28)
	combo_lbl.text = ""
	combo_lbl.visible = false # Hidden per user request
	add_child(combo_lbl)

	# Bottom Weapon Dock (subtle semi-transparent dark gray)
	var dock_panel := PanelContainer.new()
	dock_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock_panel.offset_left = 14
	dock_panel.offset_right = -14
	dock_panel.offset_top = -48
	dock_panel.offset_bottom = -10
	var dock_style := StyleBoxFlat.new()
	dock_style.bg_color = Color(0.06, 0.07, 0.08, 0.52)
	dock_style.border_color = Color(1, 1, 1, 0.07)
	dock_style.set_border_width_all(1)
	dock_style.set_corner_radius_all(6)
	dock_panel.add_theme_stylebox_override("panel", dock_style)
	add_child(dock_panel)

	var dock := HBoxContainer.new()
	dock.alignment = BoxContainer.ALIGNMENT_CENTER
	dock.add_theme_constant_override("separation", 14)
	dock_panel.add_child(dock)

	# Sleek 7-slot Weapon Rotator Banner: [-3] [-2] [-1] [ACTIVE] [+1] [+2] [+3]
	weapon_rotator_labels.clear()
	var slot_sizes := [11, 11, 11, 14, 11, 11, 11]
	var slot_alphas := [0.24, 0.44, 0.72, 1.0, 0.72, 0.44, 0.24]
	for si in range(7):
		var rlbl := Label.new()
		rlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rlbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		rlbl.clip_text = true
		rlbl.add_theme_font_size_override("font_size", int(slot_sizes[si]))
		if si == 3:
			rlbl.custom_minimum_size = Vector2(260, 28)
			rlbl.add_theme_color_override("font_color", Color(0.28, 1.0, 0.72, 1.0))
			active_weapon_lbl = rlbl
			var center_box := PanelContainer.new()
			var csb := StyleBoxFlat.new()
			csb.bg_color = Color(0.10, 0.14, 0.14, 0.78)
			csb.border_color = Color(0.28, 1.0, 0.72, 0.45)
			csb.set_border_width_all(1)
			csb.set_corner_radius_all(5)
			csb.set_content_margin_all(4)
			active_weapon_box_style = csb
			center_box.add_theme_stylebox_override("panel", csb)
			var slot_stack := Control.new()
			slot_stack.custom_minimum_size = Vector2(260, 28)
			active_weapon_cd_bar = ColorRect.new()
			active_weapon_cd_bar.color = Color(0.24, 0.88, 0.66, 0.55)
			active_weapon_cd_bar.anchor_left = 0.0
			active_weapon_cd_bar.anchor_top = 0.0
			active_weapon_cd_bar.anchor_bottom = 1.0
			active_weapon_cd_bar.anchor_right = 0.0
			active_weapon_cd_bar.visible = false
			active_weapon_cd_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_stack.add_child(active_weapon_cd_bar)
			rlbl.set_anchors_preset(Control.PRESET_FULL_RECT)
			slot_stack.add_child(rlbl)
			center_box.add_child(slot_stack)
			dock.add_child(center_box)
		else:
			rlbl.custom_minimum_size = Vector2(168 if (si == 2 or si == 4) else (136 if (si == 1 or si == 5) else 112), 26)
			rlbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rlbl.add_theme_color_override("font_color", Color(0.76, 0.80, 0.84, float(slot_alphas[si])))
			dock.add_child(rlbl)
		weapon_rotator_labels.append(rlbl)
	set_active_weapon("pistols")

	# F3 Debug Overlay (hidden by default, toggle with F3)
	debug_panel = PanelContainer.new()
	debug_panel.position = Vector2(14, 236)
	debug_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	debug_panel.visible = false
	var dbg_style := StyleBoxFlat.new()
	dbg_style.bg_color = Color(0.03, 0.05, 0.04, 0.72)
	dbg_style.border_color = Color(0.32, 0.85, 0.62, 0.42)
	dbg_style.set_border_width_all(1)
	dbg_style.set_corner_radius_all(6)
	dbg_style.set_content_margin_all(8)
	debug_panel.add_theme_stylebox_override("panel", dbg_style)
	add_child(debug_panel)
	debug_lbl = Label.new()
	debug_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	debug_lbl.add_theme_font_size_override("font_size", 11)
	debug_lbl.add_theme_color_override("font_color", Color(0.68, 0.96, 0.82, 0.92))
	debug_panel.add_child(debug_lbl)

	# Overlays
	start_overlay = _make_overlay(
		"S C H W A R Z",
		"33 Weapons  ·  10 Arenas  ·  Bullet Time  ·  Dismemberment",
		"START MISSION",
		func(): main_ref.start_game()
	)
	add_child(start_overlay)

	pause_overlay = _make_overlay(
		"PAUSE — MENU",
		"WASD Move | F Zipline | MMB Melee | Ctrl Crouch | Space x2 Wallrun | G Dodge\nZ Gun-Fu | E Grenade | Shift BT | P Inf BT | O Auto | N Track | B Cam | H Heal",
		"RESUME",
		func(): main_ref.set_paused(false),
		true
	)
	pause_overlay.visible = false
	add_child(pause_overlay)

	# Fullscreen black fade rect for smooth 0.3s map transitions
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade_rect)

	gameover_overlay = _make_overlay(
		"SYSTEM TERMINATED",
		"",
		"NEW MISSION",
		func(): main_ref.start_game(),
		false
	)
	gameover_overlay.visible = false
	add_child(gameover_overlay)

	weapon_wheel = WeaponWheelScript.new()
	weapon_wheel.setup(main_ref)
	add_child(weapon_wheel)

func _make_bar(parent: Control, col: Color, label_text: String) -> ProgressBar:
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(128, 0)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 3)
	var l := Label.new()
	l.text = label_text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(0.76, 0.80, 0.82, 0.78))
	if label_text == "BULLET TIME":
		bt_lbl = l
	vb.add_child(l)
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(120, 8)
	pb.value = 100
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.09, 0.10, 0.55)
	bg.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("background", bg)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(col.r, col.g, col.b, 0.65)
	fill.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("fill", fill)
	vb.add_child(pb)
	parent.add_child(vb)
	return pb

func _make_stat(parent: Control, txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	parent.add_child(l)
	return l

func _make_overlay(title: String, desc: String, btn_text: String, cb: Callable, is_pause: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -455
	p.offset_right = 455
	p.offset_top = -290
	p.offset_bottom = 290
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.035, 0.042, 0.055, 0.94)
	st.border_color = Color(1.0, 1.0, 1.0, 0.14)
	st.set_border_width_all(1)
	st.set_corner_radius_all(12)
	st.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", st)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 11)
	p.add_child(vb)

	if title == "S C H W A R Z":
		var hdr_tex: Texture2D = load("res://assets/textures/schwarz_logo.png") as Texture2D
		if hdr_tex == null:
			var himg := Image.load_from_file(ProjectSettings.globalize_path("res://assets/textures/schwarz_logo.png"))
			if himg != null and not himg.is_empty():
				hdr_tex = ImageTexture.create_from_image(himg)
		if hdr_tex != null:
			var hdr_logo := TextureRect.new()
			hdr_logo.texture = hdr_tex
			hdr_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			hdr_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			hdr_logo.custom_minimum_size = Vector2(360, 50)
			hdr_logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			vb.add_child(hdr_logo)
		else:
			var t_fb := Label.new()
			t_fb.text = title
			t_fb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			t_fb.add_theme_font_size_override("font_size", 28)
			t_fb.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
			vb.add_child(t_fb)
	else:
		var t := Label.new()
		t.text = title
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", 28)
		t.add_theme_color_override("font_color", Color(0.98, 0.35, 0.35))
		vb.add_child(t)

	if is_pause:
		pause_stats_lbl = Label.new()
		pause_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pause_stats_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.22))
		pause_stats_lbl.add_theme_font_size_override("font_size", 14)
		vb.add_child(pause_stats_lbl)

		# Sandbox / Mutator Panel (Feature #20)
		var mut_grid := GridContainer.new()
		mut_grid.columns = 2
		mut_grid.add_theme_constant_override("h_separation", 12)
		mut_grid.add_theme_constant_override("v_separation", 6)
		vb.add_child(mut_grid)

		var g_lbl := Label.new()
		g_lbl.text = "Gravity: 1.0x"
		g_lbl.add_theme_font_size_override("font_size", 11)
		mut_grid.add_child(g_lbl)
		var g_sl := HSlider.new()
		g_sl.min_value = 0.3
		g_sl.max_value = 1.5
		g_sl.step = 0.1
		g_sl.value = 1.0
		g_sl.custom_minimum_size = Vector2(180, 16)
		g_sl.value_changed.connect(func(v: float):
			if main_ref != null and "game_mode" in main_ref and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"]:
				g_sl.set_value_no_signal(1.0)
				if main_ref.has_method("set_gravity_scale"):
					main_ref.set_gravity_scale(1.0)
				g_lbl.text = "Gravity: 1.0x (FIXED)"
				return
			if main_ref != null and main_ref.has_method("set_gravity_scale"):
				main_ref.set_gravity_scale(v)
			elif main_ref != null:
				main_ref.gravity_scale = v
			g_lbl.text = "Gravity: %.1fx" % v
			if main_ref != null and main_ref.has_method("save_settings"):
				main_ref.save_settings()
		)
		mut_grid.add_child(g_sl)

		var t_lbl := Label.new()
		t_lbl.text = "Base Speed: 0.8x"
		t_lbl.add_theme_font_size_override("font_size", 11)
		mut_grid.add_child(t_lbl)
		var t_sl := HSlider.new()
		t_sl.min_value = 0.0
		t_sl.max_value = 1.4
		t_sl.step = 0.1
		t_sl.value = 0.8
		t_sl.custom_minimum_size = Vector2(180, 16)
		t_sl.value_changed.connect(func(v: float):
			if main_ref != null and "game_mode" in main_ref and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"]:
				t_sl.set_value_no_signal(0.8)
				main_ref.base_time_scale = 0.8
				t_lbl.text = "Base Speed: 0.8x (FIXED)"
				return
			if main_ref != null:
				main_ref.base_time_scale = v
			t_lbl.text = "Base Speed: %.1fx" % v
			if main_ref != null and main_ref.has_method("save_settings"):
				main_ref.save_settings()
		)
		mut_grid.add_child(t_sl)

		var d_lbl := Label.new()
		d_lbl.text = "Destruction: 1.0x"
		d_lbl.add_theme_font_size_override("font_size", 11)
		mut_grid.add_child(d_lbl)
		var d_sl := HSlider.new()
		d_sl.min_value = 1.0
		d_sl.max_value = 4.0
		d_sl.step = 0.5
		d_sl.value = 1.0
		d_sl.custom_minimum_size = Vector2(180, 16)
		d_sl.value_changed.connect(func(v: float):
			if main_ref != null and "game_mode" in main_ref and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"]:
				d_sl.set_value_no_signal(1.0)
				main_ref.destruction_mult = 1.0
				d_lbl.text = "Destruction: 1.0x (FIXED)"
				return
			if main_ref != null:
				main_ref.destruction_mult = v
			d_lbl.text = "Destruction: %.1fx" % v
			if main_ref != null and main_ref.has_method("save_settings"):
				main_ref.save_settings()
		)
		mut_grid.add_child(d_sl)

		var m_lbl := Label.new()
		m_lbl.text = "Mouse Sens: 0.5x"
		m_lbl.add_theme_font_size_override("font_size", 11)
		mut_grid.add_child(m_lbl)
		var m_sl := HSlider.new()
		m_sl.min_value = 0.2
		m_sl.max_value = 3.0
		m_sl.step = 0.1
		m_sl.value = 0.5
		m_sl.custom_minimum_size = Vector2(180, 16)
		m_sl.value_changed.connect(func(v: float):
			if main_ref != null:
				main_ref.mouse_sensitivity = v
			m_lbl.text = "Mouse Sens: %.1fx" % v
			if main_ref != null and main_ref.has_method("save_settings"):
				main_ref.save_settings()
		)
		mut_grid.add_child(m_sl)

	var d := Label.new()
	d.text = desc
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	vb.add_child(d)
	if title == "SYSTEM TERMINATED":
		gameover_desc = d

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	vb.add_child(btn_row)

	var btn := Button.new()
	btn.text = btn_text
	btn.custom_minimum_size = Vector2(180, 42)
	btn.pressed.connect(cb)
	btn_row.add_child(btn)

	if title == "S C H W A R Z":
		var mode_lbl := Label.new()
		mode_lbl.text = "GAME MODE"
		mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mode_lbl.add_theme_font_size_override("font_size", 11)
		mode_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.25))
		vb.add_child(mode_lbl)

		var mode_row := HBoxContainer.new()
		mode_row.alignment = BoxContainer.ALIGNMENT_CENTER
		mode_row.add_theme_constant_override("separation", 12)
		vb.add_child(mode_row)

		for mpair in [
			["schwarz_experience", "1. SCHWARZ EXPERIENCE", "Melee start · 10s BT · 1 Grn · 5 Zip/W · Tier ammo"],
			["schwarz_progress", "2. SCHWARZ PROGRESS", "Saves unlocks · Starts w/ best gun + 2 mags below"],
			["thor_experience", "3. THOR EXPERIENCE", "Only Mjölnir · Infinite Zipline"],
			["all_guns", "4. ALL GUNS", "All weapons unlocked · classic maps"],
			["spiral_levels", "5. LEVEL SPIRAL", "10-floor spiral · Unlock 1 gun per phase"]
		]:
			var m_id: String = mpair[0]
			var m_btn := Button.new()
			m_btn.text = "%s\n%s" % [mpair[1], mpair[2]]
			m_btn.custom_minimum_size = Vector2(212, 52)
			m_btn.add_theme_font_size_override("font_size", 11)
			m_btn.pressed.connect(func():
				set_game_mode(m_id)
			)
			mode_row.add_child(m_btn)
			mode_buttons[m_id] = m_btn
		_highlight_mode_buttons(selected_game_mode)

		var map_subpanel := PanelContainer.new()
		map_subpanel.visible = false
		var msp_style := StyleBoxFlat.new()
		msp_style.bg_color = Color(0.04, 0.06, 0.08, 0.96)
		msp_style.border_width_left = 1; msp_style.border_width_right = 1
		msp_style.border_width_top = 1; msp_style.border_width_bottom = 1
		msp_style.border_color = Color(0.28, 1.0, 0.72, 0.45)
		msp_style.corner_radius_top_left = 6; msp_style.corner_radius_top_right = 6
		msp_style.corner_radius_bottom_left = 6; msp_style.corner_radius_bottom_right = 6
		msp_style.content_margin_left = 12; msp_style.content_margin_right = 12
		msp_style.content_margin_top = 10; msp_style.content_margin_bottom = 10
		map_subpanel.add_theme_stylebox_override("panel", msp_style)

		var map_toggle_btn := Button.new()
		map_toggle_btn.text = "MAP: %s  ▾" % selected_start_level.to_upper()
		map_toggle_btn.custom_minimum_size = Vector2(280, 38)
		map_toggle_btn.add_theme_font_size_override("font_size", 12)
		map_toggle_btn.add_theme_color_override("font_color", Color(0.55, 0.96, 0.78))
		map_toggle_btn.pressed.connect(func():
			map_subpanel.visible = not map_subpanel.visible
			map_toggle_btn.text = "MAP: %s  %s" % [selected_start_level.to_upper(), "▴" if map_subpanel.visible else "▾"]
		)
		vb.add_child(map_toggle_btn)
		vb.add_child(map_subpanel)

		var map_grid := GridContainer.new()
		map_grid.columns = 5
		map_grid.add_theme_constant_override("h_separation", 8)
		map_grid.add_theme_constant_override("v_separation", 8)
		map_subpanel.add_child(map_grid)

		var maps := [
			["lobby", "LOBBY", "2 Levels · Marble"],
			["warehouse", "WAREHOUSE", "Test Arena · Concrete"],
			["castle", "CASTLE", "Neuschwanstein"],
			["cave", "CAVE", "3 Levels · Crystal"],
			["forest", "FOREST", "3 Levels · Canopy"],
			["alpine", "ALPINE", "Daylight · Valley"],
			["city", "CITY", "3 Levels · Neon Roof"],
			["cellar", "MEGA CELLAR", "3 Levels · Vaults"],
			["subway", "SUBWAY", "3 Levels · Platform"],
			["disco", "DISCO", "LED Floor · Beat Lights"],
			["warehouse_rave", "WAREHOUSE RAVE", "LED Ceiling · 3D DJ · Lasers"],
			["dust2", "DUST 2", "3-Lane · 2x Enemies"],
			["spiral", "SPIRAL TOWER", "10 Floors · Cars"],
			["random", "RANDOM MAP", "Switch Every Wave"],
			["ai_arena", "AI ARENA 20v20", "(Alpha) · Blue vs Red"],
			["monster_test", "MONSTER-TEST", "All 14 New Skins"],
			["melee_test", "MELEE TEST", "Small Room · 10 Dummies"],
		]
		for m in maps:
			var mid: String = m[0]
			var card := Button.new()
			card.text = "%s\n%s" % [m[1], m[2]]
			card.custom_minimum_size = Vector2(138, 46)
			card.add_theme_font_size_override("font_size", 11)
			card.pressed.connect(func():
				selected_start_level = mid
				_highlight_level_card(mid)
				map_subpanel.visible = false
				map_toggle_btn.text = "MAP: %s  ▾" % str(m[1])
				if main_ref != null:
					main_ref.switch_level(mid)
			)
			map_grid.add_child(card)
			level_cards[mid] = card
		_highlight_level_card(selected_start_level)
		if level_cards.has("spiral"):
			var sc_init: Button = level_cards["spiral"]
			sc_init.disabled = (selected_game_mode == "all_guns")
			sc_init.modulate.a = 0.35 if (selected_game_mode == "all_guns") else 1.0

	# Compact single-row settings bar (Crosshair | Weather | Wave) — sleek & zero overflow!
	var opts_row := HBoxContainer.new()
	opts_row.alignment = BoxContainer.ALIGNMENT_CENTER
	opts_row.add_theme_constant_override("separation", 16)
	vb.add_child(opts_row)

	var ch_box := HBoxContainer.new()
	ch_box.add_theme_constant_override("separation", 6)
	opts_row.add_child(ch_box)
	var ch_lbl := Label.new()
	ch_lbl.text = "CROSSHAIR"
	ch_lbl.add_theme_font_size_override("font_size", 11)
	ch_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.74))
	ch_box.add_child(ch_lbl)
	var ch_opt := OptionButton.new()
	ch_opt.custom_minimum_size = Vector2(170, 30)
	for cname in CROSSHAIR_NAMES:
		ch_opt.add_item(cname)
	ch_opt.selected = crosshair_style
	ch_opt.item_selected.connect(func(idx: int): set_crosshair_style(idx))
	ch_box.add_child(ch_opt)
	crosshair_dropdowns.append(ch_opt)

	var wt_box := HBoxContainer.new()
	wt_box.add_theme_constant_override("separation", 6)
	opts_row.add_child(wt_box)
	var wt_lbl := Label.new()
	wt_lbl.text = "WEATHER"
	wt_lbl.add_theme_font_size_override("font_size", 11)
	wt_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.74))
	wt_box.add_child(wt_lbl)
	var wt_opt := OptionButton.new()
	wt_opt.custom_minimum_size = Vector2(165, 30)
	for wname in WEATHER_NAMES:
		wt_opt.add_item(wname)
	wt_opt.selected = weather_idx
	wt_opt.item_selected.connect(func(idx: int): set_weather_style(idx))
	wt_box.add_child(wt_opt)
	weather_dropdowns.append(wt_opt)

	if title == "S C H W A R Z":
		var wv_box := HBoxContainer.new()
		wv_box.add_theme_constant_override("separation", 6)
		opts_row.add_child(wv_box)
		var wv_lbl := Label.new()
		wv_lbl.text = "WAVE"
		wv_lbl.add_theme_font_size_override("font_size", 11)
		wv_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.74))
		wv_box.add_child(wv_lbl)
		var wv_opt := OptionButton.new()
		wv_opt.custom_minimum_size = Vector2(115, 30)
		for wi in range(1, 51):
			wv_opt.add_item("Wave %d" % wi, wi)
		wv_opt.selected = 0
		wv_opt.item_selected.connect(func(idx: int):
			if main_ref != null and "start_wave" in main_ref:
				main_ref.start_wave = wv_opt.get_item_id(idx)
		)
		wv_box.add_child(wv_opt)

		var mus_box := HBoxContainer.new()
		mus_box.add_theme_constant_override("separation", 6)
		opts_row.add_child(mus_box)
		var mus_lbl := Label.new()
		mus_lbl.text = "MUSIC"
		mus_lbl.add_theme_font_size_override("font_size", 11)
		mus_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.74))
		mus_box.add_child(mus_lbl)
		var mus_opt := OptionButton.new()
		mus_opt.custom_minimum_size = Vector2(105, 30)
		mus_opt.add_item("Techno", 0)
		mus_opt.add_item("Metal", 1)
		mus_opt.add_item("Viking Rave", 2)
		mus_opt.selected = 1
		mus_opt.item_selected.connect(func(idx: int):
			if main_ref != null and "sfx" in main_ref and main_ref.sfx != null:
				var genre_id := "viking" if idx == 2 else ("metal" if idx == 1 else "techno")
				var info_txt: String = main_ref.sfx.set_music_genre(genre_id)
				if info_txt != "" and main_ref.has_method("show_banner"):
					main_ref.show_banner("MUSIC: " + info_txt, Color(0.28, 0.92, 1.0))
		)
		mus_box.add_child(mus_opt)

		var bt_chk := CheckBox.new()
		bt_chk.text = "UNLIMITED BT"
		bt_chk.button_pressed = selected_unlimited_bt
		bt_chk.add_theme_font_size_override("font_size", 11)
		bt_chk.add_theme_color_override("font_color", Color(0.28, 0.88, 1.0))
		bt_chk.toggled.connect(func(on: bool):
			set_bt_mode(on)
		)
		opts_row.add_child(bt_chk)

		var bc_chk := CheckBox.new()
		bc_chk.text = "BODYCAM"
		bc_chk.button_pressed = bodycam_enabled
		bc_chk.add_theme_font_size_override("font_size", 11)
		bc_chk.add_theme_color_override("font_color", Color(0.82, 0.88, 0.94))
		bc_chk.toggled.connect(func(on: bool):
			bodycam_enabled = on
			if bodycam_rect != null:
				bodycam_rect.visible = on
			if bodycam_lbl != null:
				bodycam_lbl.visible = false
		)
		opts_row.add_child(bc_chk)

		var rel_row := HBoxContainer.new()
		rel_row.alignment = BoxContainer.ALIGNMENT_CENTER
		rel_row.add_theme_constant_override("separation", 10)
		vb.add_child(rel_row)
		var rel_cur: float = float(main_ref.reload_speed_mult) if (main_ref != null and "reload_speed_mult" in main_ref) else 2.0
		var rel_lbl := Label.new()
		rel_lbl.text = "RELOAD SPEED: %.1fx" % rel_cur
		rel_lbl.custom_minimum_size = Vector2(150, 22)
		rel_lbl.add_theme_font_size_override("font_size", 11)
		rel_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.74))
		rel_row.add_child(rel_lbl)
		var rel_sl := HSlider.new()
		rel_sl.min_value = 0.5
		rel_sl.max_value = 2.0
		rel_sl.step = 0.1
		rel_sl.value = rel_cur
		rel_sl.custom_minimum_size = Vector2(220, 22)
		rel_sl.value_changed.connect(func(v: float):
			var snapped: float = snappedf(v, 0.1)
			rel_lbl.text = "RELOAD SPEED: %.1fx" % snapped
			if main_ref != null and "reload_speed_mult" in main_ref:
				main_ref.reload_speed_mult = snapped
				if main_ref.has_method("save_settings"):
					main_ref.save_settings()
		)
		rel_row.add_child(rel_sl)

	var bind_row := HBoxContainer.new()
	bind_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bind_row.add_theme_constant_override("separation", 12)
	vb.add_child(bind_row)

	var kb_btn := Button.new()
	kb_btn.text = "KEYBOARD BINDINGS"
	kb_btn.custom_minimum_size = Vector2(180, 34)
	kb_btn.pressed.connect(func(): open_keyboard_panel())
	bind_row.add_child(kb_btn)

	var ctrl_btn := Button.new()
	ctrl_btn.text = "CONTROLLER BINDINGS"
	ctrl_btn.custom_minimum_size = Vector2(190, 34)
	ctrl_btn.pressed.connect(func(): open_controller_panel())
	bind_row.add_child(ctrl_btn)

	var info_btn := Button.new()
	info_btn.text = "INFO"
	info_btn.custom_minimum_size = Vector2(110, 34)
	info_btn.pressed.connect(func(): open_info_panel())
	bind_row.add_child(info_btn)

	if title == "SYSTEM TERMINATED":
		var go_smbtn := Button.new()
		go_smbtn.text = "START MENU"
		go_smbtn.custom_minimum_size = Vector2(160, 42)
		go_smbtn.pressed.connect(func():
			if main_ref != null and main_ref.has_method("return_to_start_menu"):
				main_ref.return_to_start_menu()
		)
		btn_row.add_child(go_smbtn)

	if is_pause:
		var lbtn := Button.new()
		lbtn.text = "SWITCH MAP"
		lbtn.custom_minimum_size = Vector2(170, 42)
		lbtn.pressed.connect(func():
			var pool: Array = ["lobby", "warehouse", "castle", "cave", "forest", "alpine", "city", "cellar", "subway"]
			if main_ref != null and "game_mode" in main_ref and main_ref.game_mode == "all_guns" and "ALL_GUNS_LEVELS" in main_ref:
				pool = main_ref.ALL_GUNS_LEVELS
			elif main_ref != null and "ALL_LEVELS" in main_ref:
				pool = main_ref.ALL_LEVELS
			var cur_i: int = pool.find(main_ref.current_level)
			var next_lvl: String = str(pool[(cur_i + 1) % pool.size()])
			main_ref.switch_level(next_lvl)
		)
		btn_row.add_child(lbtn)

		var rbtn := Button.new()
		rbtn.text = "RESTART"
		rbtn.custom_minimum_size = Vector2(120, 42)
		rbtn.pressed.connect(func(): main_ref.start_game())
		btn_row.add_child(rbtn)

		var smbtn := Button.new()
		smbtn.text = "START MENU"
		smbtn.custom_minimum_size = Vector2(140, 42)
		smbtn.pressed.connect(func():
			if main_ref != null and main_ref.has_method("return_to_start_menu"):
				main_ref.return_to_start_menu()
		)
		btn_row.add_child(smbtn)

		var qbtn := Button.new()
		qbtn.text = "QUIT"
		qbtn.custom_minimum_size = Vector2(110, 42)
		qbtn.pressed.connect(func(): main_ref.get_tree().quit())
		btn_row.add_child(qbtn)
	return p

func set_fade(alpha: float) -> void:
	if fade_rect != null:
		fade_rect.color.a = clampf(alpha, 0.0, 1.0)
	if unlock_overlay != null and alpha <= 0.05:
		unlock_overlay.visible = false

func show_weapon_unlock(wname: String, wdesc: String) -> void:
	show_phase_feedback(wname, wdesc, "NEW WEAPON UNLOCKED")

func show_phase_feedback(title_text: String, desc_text: String, tag_text: String = "STAGE CLEAR") -> void:
	if unlock_overlay == null:
		unlock_overlay = VBoxContainer.new()
		unlock_overlay.set_anchors_preset(Control.PRESET_CENTER)
		unlock_overlay.offset_left = -380
		unlock_overlay.offset_right = 380
		unlock_overlay.offset_top = -70
		unlock_overlay.offset_bottom = 70
		unlock_overlay.alignment = BoxContainer.ALIGNMENT_CENTER
		unlock_overlay.add_theme_constant_override("separation", 10)
		unlock_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(unlock_overlay)

		unlock_tag_lbl = Label.new()
		unlock_tag_lbl.text = tag_text
		unlock_tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unlock_tag_lbl.add_theme_font_size_override("font_size", 14)
		unlock_tag_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.25))
		unlock_overlay.add_child(unlock_tag_lbl)

		unlock_title_lbl = Label.new()
		unlock_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unlock_title_lbl.add_theme_font_size_override("font_size", 28)
		unlock_title_lbl.add_theme_color_override("font_color", Color(0.28, 1.0, 0.72))
		unlock_overlay.add_child(unlock_title_lbl)

		unlock_desc_lbl = Label.new()
		unlock_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unlock_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		unlock_desc_lbl.add_theme_font_size_override("font_size", 14)
		unlock_desc_lbl.add_theme_color_override("font_color", Color(0.90, 0.94, 0.92))
		unlock_overlay.add_child(unlock_desc_lbl)

	if unlock_tag_lbl != null:
		unlock_tag_lbl.text = tag_text
	unlock_title_lbl.text = title_text
	unlock_desc_lbl.text = desc_text
	unlock_overlay.visible = true

func set_crosshair_style(idx: int) -> void:
	crosshair_style = clampi(idx, 0, CROSSHAIR_NAMES.size() - 1)
	for dd in crosshair_dropdowns:
		if is_instance_valid(dd) and dd.selected != crosshair_style:
			dd.selected = crosshair_style
	if crosshair_canvas != null:
		crosshair_canvas.queue_redraw()

func set_weather_style(idx: int) -> void:
	weather_idx = clampi(idx, 0, WEATHER_IDS.size() - 1)
	for dd in weather_dropdowns:
		if is_instance_valid(dd) and dd.selected != weather_idx:
			dd.selected = weather_idx
	if main_ref != null and main_ref.has_method("set_weather_preference"):
		main_ref.set_weather_preference(WEATHER_IDS[weather_idx])
		if main_ref.current_level in ["castle", "forest", "city", "spiral"]:
			main_ref.show_banner("WEATHER: " + WEATHER_NAMES[weather_idx].to_upper(), Color(0.65, 0.88, 1.0))

func open_info_panel() -> void:
	if info_panel == null:
		_build_info_panel()
	info_panel.visible = true

func _build_info_panel() -> void:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -410
	p.offset_right = 410
	p.offset_top = -290
	p.offset_bottom = 290
	p.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.09, 0.97)
	sb.border_color = Color(0.98, 0.84, 0.25, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(20)
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	info_panel = p

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)

	var title := Label.new()
	title.text = "WEAPONS INFO — 33 ARSENAL ENTRIES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.98, 0.84, 0.25))
	vb.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(760, 440)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 6)
	scroll.add_child(list_vb)

	var p_script: GDScript = load("res://scripts/Player.gd")
	var order: Array = p_script.WEAPON_ORDER
	var labels: Dictionary = p_script.WEAPON_LABELS
	var descs: Dictionary = p_script.WEAPON_DESC_EN
	for i in range(order.size()):
		var wid: String = str(order[i])
		var row_bg := PanelContainer.new()
		var rsb := StyleBoxFlat.new()
		rsb.bg_color = Color(0.09, 0.11, 0.13, 0.82) if (i % 2 == 0) else Color(0.07, 0.09, 0.11, 0.72)
		rsb.set_corner_radius_all(4)
		rsb.set_content_margin_all(8)
		row_bg.add_theme_stylebox_override("panel", rsb)
		list_vb.add_child(row_bg)

		var rvb := VBoxContainer.new()
		rvb.add_theme_constant_override("separation", 2)
		row_bg.add_child(rvb)

		var name_lbl := Label.new()
		name_lbl.text = "#%02d  %s" % [i + 1, str(labels.get(wid, wid.to_upper()))]
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", Color(0.28, 1.0, 0.72))
		rvb.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(descs.get(wid, "Tactical weapon."))
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))
		rvb.add_child(desc_lbl)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(140, 36)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func(): info_panel.visible = false)
	vb.add_child(close_btn)

func open_keyboard_panel() -> void:
	if keyboard_panel == null:
		_build_keyboard_panel()
	_sync_keyboard_dropdowns()
	keyboard_panel.visible = true

func _build_keyboard_panel() -> void:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -350
	p.offset_right = 350
	p.offset_top = -280
	p.offset_bottom = 280
	p.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.07, 0.96)
	sb.border_color = Color(0.28, 0.88, 1.0, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(20)
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	keyboard_panel = p

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	p.add_child(vb)

	var title := Label.new()
	title.text = "KEYBOARD — KEY BINDINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.28, 0.88, 1.0))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "WASD / Arrows: Move | Mouse: Aim | LMB: Fire | RMB: Aim/BT | 1–0: Weapons | ESC: Pause"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", Color(0.72, 0.82, 0.80))
	vb.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)

	var p_script: GDScript = load("res://scripts/Player.gd")
	keyboard_dropdowns.clear()
	for pair in p_script.KEY_ACTIONS:
		var act_id: String = pair[0]
		var act_lbl: String = pair[1]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		grid.add_child(row)
		var lbl := Label.new()
		lbl.text = act_lbl
		lbl.custom_minimum_size = Vector2(165, 28)
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color(0.88, 0.94, 0.92))
		row.add_child(lbl)
		var opt := OptionButton.new()
		opt.custom_minimum_size = Vector2(126, 28)
		for kpair in p_script.KEY_OPTIONS:
			opt.add_item(str(kpair[1]), int(kpair[0]))
		row.add_child(opt)
		keyboard_dropdowns[act_id] = opt

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vb.add_child(btn_row)

	var save_btn := Button.new()
	save_btn.text = "SAVE"
	save_btn.custom_minimum_size = Vector2(140, 38)
	save_btn.pressed.connect(func():
		if main_ref != null and main_ref.player != null:
			for act_id in keyboard_dropdowns.keys():
				var opt: OptionButton = keyboard_dropdowns[act_id]
				main_ref.player.key_bindings[act_id] = opt.get_selected_id()
			main_ref.player.save_key_bindings()
		keyboard_panel.visible = false
	)
	btn_row.add_child(save_btn)

	var reset_btn := Button.new()
	reset_btn.text = "DEFAULT"
	reset_btn.custom_minimum_size = Vector2(120, 38)
	reset_btn.pressed.connect(func():
		if main_ref != null and main_ref.player != null:
			main_ref.player.reset_key_bindings()
			_sync_keyboard_dropdowns()
	)
	btn_row.add_child(reset_btn)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(120, 38)
	close_btn.pressed.connect(func(): keyboard_panel.visible = false)
	btn_row.add_child(close_btn)

func _sync_keyboard_dropdowns() -> void:
	if main_ref == null or main_ref.player == null:
		return
	var p_script: GDScript = load("res://scripts/Player.gd")
	for act_id in keyboard_dropdowns.keys():
		var opt: OptionButton = keyboard_dropdowns[act_id]
		var target_id: int = int(main_ref.player.key_bindings.get(act_id, p_script.DEFAULT_KEY_BINDINGS[act_id]))
		for i in range(opt.item_count):
			if opt.get_item_id(i) == target_id:
				opt.selected = i
				break

func open_controller_panel() -> void:
	if controller_panel == null:
		_build_controller_panel()
	_sync_controller_dropdowns()
	controller_panel.visible = true

func _build_controller_panel() -> void:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -340
	p.offset_right = 340
	p.offset_top = -270
	p.offset_bottom = 270
	p.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.07, 0.96)
	sb.border_color = Color(0.28, 0.96, 0.72, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(20)
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	controller_panel = p

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	p.add_child(vb)

	var title := Label.new()
	title.text = "XBOX CONTROLLER — BUTTON BINDINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.28, 1.0, 0.72))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Stick L: Move | Stick R: Aim | RT: Fire | LT: Bullet-Time/Aim | Start: Pause"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", Color(0.72, 0.82, 0.80))
	vb.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)

	var p_script: GDScript = load("res://scripts/Player.gd")
	controller_dropdowns.clear()
	for pair in p_script.JOY_ACTIONS:
		var act_id: String = pair[0]
		var act_lbl: String = pair[1]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		grid.add_child(row)
		var lbl := Label.new()
		lbl.text = act_lbl
		lbl.custom_minimum_size = Vector2(165, 28)
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color(0.88, 0.94, 0.92))
		row.add_child(lbl)
		var opt := OptionButton.new()
		opt.custom_minimum_size = Vector2(126, 28)
		for bpair in p_script.JOY_BUTTON_OPTIONS:
			opt.add_item(str(bpair[1]), int(bpair[0]))
		row.add_child(opt)
		controller_dropdowns[act_id] = opt

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vb.add_child(btn_row)

	var save_btn := Button.new()
	save_btn.text = "SAVE"
	save_btn.custom_minimum_size = Vector2(140, 38)
	save_btn.pressed.connect(func():
		if main_ref != null and main_ref.player != null:
			for act_id in controller_dropdowns.keys():
				var opt: OptionButton = controller_dropdowns[act_id]
				main_ref.player.joy_bindings[act_id] = opt.get_selected_id()
			main_ref.player.save_joy_bindings()
			main_ref.show_banner("CONTROLLER BINDINGS SAVED!", Color(0.28, 1.0, 0.72))
		controller_panel.visible = false
	)
	btn_row.add_child(save_btn)

	var reset_btn := Button.new()
	reset_btn.text = "DEFAULT"
	reset_btn.custom_minimum_size = Vector2(120, 38)
	reset_btn.pressed.connect(func():
		if main_ref != null and main_ref.player != null:
			main_ref.player.reset_joy_bindings()
			_sync_controller_dropdowns()
			main_ref.show_banner("DEFAULT BINDINGS LOADED", Color(0.95, 0.78, 0.25))
	)
	btn_row.add_child(reset_btn)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(120, 38)
	close_btn.pressed.connect(func(): controller_panel.visible = false)
	btn_row.add_child(close_btn)

func _sync_controller_dropdowns() -> void:
	if main_ref == null or main_ref.player == null:
		return
	var p_script: GDScript = load("res://scripts/Player.gd")
	for act_id in controller_dropdowns.keys():
		var opt: OptionButton = controller_dropdowns[act_id]
		var target_id: int = int(main_ref.player.joy_bindings.get(act_id, p_script.DEFAULT_JOY_BINDINGS[act_id]))
		for i in range(opt.item_count):
			if opt.get_item_id(i) == target_id:
				opt.selected = i
				break

func _draw_crosshair() -> void:
	if crosshair_canvas == null:
		return
	var c := Vector2(22.0, 22.0)
	var col := crosshair_color_now
	var dcol := crosshair_dot_color_now
	# Telekinesis Gun: ONLY the sniper dot + crisp 1.0s circular cooldown arc while recharging
	if main_ref != null and main_ref.player != null and main_ref.player.weapon == "telekinesis":
		var tk_cd: float = clampf(main_ref.player.fire_cooldown, 0.0, 1.0)
		var dot_col := Color(1.0, 0.16, 0.16, 0.98) if tk_cd <= 0.0 else Color(0.55, 0.58, 0.65, 0.72)
		crosshair_canvas.draw_circle(c, 3.8, Color(0.0, 0.0, 0.0, 0.78))
		crosshair_canvas.draw_circle(c, 2.5, dot_col)
		if tk_cd > 0.0:
			var prog := 1.0 - tk_cd
			crosshair_canvas.draw_arc(c, 9.5, 0.0, TAU, 28, Color(0.0, 0.0, 0.0, 0.45), 2.4, true)
			crosshair_canvas.draw_arc(c, 9.5, -PI * 0.5, -PI * 0.5 + TAU * prog, 28, Color(0.28, 0.92, 1.0, 0.95), 2.0, true)
		return
	match crosshair_style:
		0: # Klassisch (Plus + Punkt)
			crosshair_canvas.draw_rect(Rect2(c.x - 1.0, c.y - 11.0, 2.0, 6.0), col)
			crosshair_canvas.draw_rect(Rect2(c.x - 1.0, c.y + 5.0, 2.0, 6.0), col)
			crosshair_canvas.draw_rect(Rect2(c.x - 11.0, c.y - 1.0, 6.0, 2.0), col)
			crosshair_canvas.draw_rect(Rect2(c.x + 5.0, c.y - 1.0, 6.0, 2.0), col)
			crosshair_canvas.draw_circle(c, 2.0, dcol)
		1: # Minimal (Nur Punkt)
			crosshair_canvas.draw_circle(c, 3.2, Color(0.0, 0.0, 0.0, 0.7))
			crosshair_canvas.draw_circle(c, 2.2, dcol)
		2: # Taktisch (Kreis + Punkt)
			crosshair_canvas.draw_arc(c, 10.5, 0.0, TAU, 28, col, 1.8, true)
			crosshair_canvas.draw_circle(c, 1.8, dcol)
		3: # Matrix (X-Kreuz)
			for dir in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				crosshair_canvas.draw_line(c + dir * 4.0, c + dir * 10.5, col, 2.0, true)
			crosshair_canvas.draw_circle(c, 1.6, dcol)
		4: # Sniper (Klammern)
			# Left & right vertical brackets
			crosshair_canvas.draw_line(Vector2(c.x - 13.0, c.y - 7.0), Vector2(c.x - 13.0, c.y + 7.0), col, 2.0)
			crosshair_canvas.draw_line(Vector2(c.x - 13.0, c.y - 7.0), Vector2(c.x - 8.5, c.y - 7.0), col, 2.0)
			crosshair_canvas.draw_line(Vector2(c.x - 13.0, c.y + 7.0), Vector2(c.x - 8.5, c.y + 7.0), col, 2.0)
			crosshair_canvas.draw_line(Vector2(c.x + 13.0, c.y - 7.0), Vector2(c.x + 13.0, c.y + 7.0), col, 2.0)
			crosshair_canvas.draw_line(Vector2(c.x + 13.0, c.y - 7.0), Vector2(c.x + 8.5, c.y - 7.0), col, 2.0)
			crosshair_canvas.draw_line(Vector2(c.x + 13.0, c.y + 7.0), Vector2(c.x + 8.5, c.y + 7.0), col, 2.0)
			crosshair_canvas.draw_circle(c, 1.8, dcol)

func set_game_mode(mode_id: String) -> void:
	selected_game_mode = mode_id
	_highlight_mode_buttons(mode_id)
	if level_cards.has("spiral"):
		var sc: Button = level_cards["spiral"]
		sc.disabled = (mode_id == "all_guns")
		sc.modulate.a = 0.35 if (mode_id == "all_guns") else 1.0
	if level_cards.has("random"):
		var rc: Button = level_cards["random"]
		rc.disabled = (mode_id == "spiral_levels")
		rc.modulate.a = 0.35 if (mode_id == "spiral_levels") else 1.0
	if main_ref != null:
		main_ref.game_mode = mode_id
		if mode_id == "spiral_levels":
			selected_start_level = "spiral"
			_highlight_level_card("spiral")
			main_ref.switch_level("spiral")
		elif selected_start_level == "spiral":
			selected_start_level = "lobby"
			_highlight_level_card("lobby")
			main_ref.switch_level("lobby")

func set_bt_mode(unlimited: bool) -> void:
	selected_unlimited_bt = unlimited
	_highlight_bt_mode_buttons(unlimited)
	if main_ref != null:
		main_ref.unlimited_bt_mode = unlimited
		if main_ref.player != null:
			main_ref.player.infinite_bt = unlimited
			if unlimited:
				main_ref.player.bullet_time = main_ref.player.max_bullet_time

func _highlight_bt_mode_buttons(unlimited: bool) -> void:
	for k in bt_mode_buttons.keys():
		var b: Button = bt_mode_buttons[k]
		if bool(k) == unlimited:
			b.add_theme_color_override("font_color", Color(0.28, 0.88, 1.0))
		else:
			b.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))

func _highlight_mode_buttons(active_mode: String) -> void:
	for k in mode_buttons.keys():
		var b: Button = mode_buttons[k]
		if k == active_mode:
			b.add_theme_color_override("font_color", Color(0.28, 1.0, 0.72))
		else:
			b.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))

func _highlight_level_card(active_id: String) -> void:
	for k in level_cards.keys():
		var b: Button = level_cards[k]
		if k == active_id:
			b.add_theme_color_override("font_color", Color(0.28, 1.0, 0.72))
		else:
			b.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))

func set_active_weapon(w: String) -> void:
	if weapon_rotator_labels.size() != 7:
		return
	var p_script: GDScript = load("res://scripts/Player.gd")
	var order: Array = main_ref.player.WEAPON_ORDER if (main_ref != null and main_ref.player != null) else p_script.WEAPON_ORDER
	var labels: Dictionary = main_ref.player.WEAPON_LABELS if (main_ref != null and main_ref.player != null) else p_script.WEAPON_LABELS
	var total: int = order.size()
	if total <= 0:
		return
	var idx: int = order.find(w)
	if idx < 0:
		idx = 0
	var slot_alphas := [0.24, 0.44, 0.72, 1.0, 0.72, 0.44, 0.24]
	for si in range(7):
		var off: int = si - 3
		var w_idx: int = posmod(idx + off, total)
		var wid: String = str(order[w_idx])
		var w_name: String = str(labels.get(wid, wid.to_upper()))
		var rlbl: Label = weapon_rotator_labels[si]
		if si == 3:
			rlbl.text = "[%d/%d] %s" % [w_idx + 1, total, w_name]
			rlbl.add_theme_color_override("font_color", Color(0.28, 1.0, 0.72, 1.0))
		else:
			rlbl.text = w_name
			rlbl.add_theme_color_override("font_color", Color(0.76, 0.80, 0.84, float(slot_alphas[si])))

func toggle_debug() -> bool:
	if debug_panel == null:
		return false
	debug_panel.visible = not debug_panel.visible
	return debug_panel.visible

func toggle_bodycam() -> bool:
	bodycam_enabled = not bodycam_enabled
	if bodycam_rect != null:
		bodycam_rect.visible = bodycam_enabled
	if bodycam_lbl != null:
		bodycam_lbl.visible = false
	return bodycam_enabled

func show_banner(_text: String, _col: Color) -> void:
	# Top-center big banners disabled per user preference
	if banner_lbl != null:
		banner_lbl.visible = false
		banner_lbl.modulate.a = 0.0
	banner_timer = 0.0

func flash_hit() -> void:
	hit_timer = 0.22

func flash_hitmarker(is_crit: bool = false) -> void:
	hitmarker_timer = 0.14
	hitmarker_crit = is_crit

func show_start(show: bool) -> void:
	start_overlay.visible = show

func show_pause(show: bool) -> void:
	pause_overlay.visible = show
	if show and pause_stats_lbl != null and main_ref != null:
		pause_stats_lbl.text = "Wave %d  |  %d Points  |  %d Headshots  |  Destruction: %d%%  |  Best: %d" % [main_ref.wave, main_ref.score, main_ref.headshots, int(main_ref.destruction_points), main_ref.best_score]

func show_gameover(wave: int, score: int, headshots: int, best: int = 0) -> void:
	var dest := int(main_ref.destruction_points) if main_ref != null else 0
	gameover_desc.text = "Wave %d reached  |  %d Points  |  %d Headshots  |  Destruction: %d%%\nHighscore: %d Points" % [wave, score, headshots, dest, best]
	gameover_overlay.visible = true

func hide_gameover() -> void:
	gameover_overlay.visible = false

func _process(delta: float) -> void:
	var raw_dt := delta / maxf(0.05, Engine.time_scale)
	if fps_lbl != null:
		_fps_update_cd -= raw_dt
		if _fps_update_cd <= 0.0:
			_fps_update_cd = 0.25
			var f_now: int = int(Engine.get_frames_per_second())
			fps_lbl.text = "%d FPS" % f_now
			var fcol := Color(0.28, 0.96, 0.56) if f_now >= 60 else (Color(0.98, 0.80, 0.20) if f_now >= 30 else Color(1.0, 0.26, 0.22))
			fps_lbl.add_theme_color_override("font_color", fcol)
	if radar_lbl != null and main_ref != null and "current_level" in main_ref:
		var rname := "MONSTER-TEST" if main_ref.current_level == "monster_test" else ("%s RADAR" % str(main_ref.current_level).to_upper().replace("_", " "))
		if radar_lbl.text != rname:
			radar_lbl.text = rname
	if banner_timer > 0.0:
		banner_timer -= raw_dt
		if banner_timer <= 0.0:
			banner_lbl.modulate.a = 0.0
	if hit_timer > 0.0:
		hit_timer -= raw_dt
		hit_vig.color.a = clampf(hit_timer * 1.6, 0.0, 0.36)
	elif main_ref != null and main_ref.player != null and main_ref.player.hp <= 35.0:
		# Subtle low-HP heartbeat pulse
		hit_vig.color.a = 0.08 + maxf(0.0, sin(Time.get_ticks_msec() * 0.008)) * 0.12
	else:
		hit_vig.color.a = 0.0

	if hitmarker_timer > 0.0:
		hitmarker_timer -= raw_dt
		var hc := Color(0.98, 0.82, 0.12, 1.0) if hitmarker_crit else Color(0.98, 0.24, 0.24, 1.0)
		crosshair_color_now = hc
		crosshair_dot_color_now = hc
		for tk in crosshair_ticks:
			tk.color = hc
		if crosshair_dot != null:
			crosshair_dot.color = hc
	else:
		crosshair_color_now = Color(1, 1, 1, 0.92)
		crosshair_dot_color_now = Color(1.0, 0.16, 0.16, 0.96)
		for tk in crosshair_ticks:
			tk.color = Color(1, 1, 1, 0.92)
		if crosshair_dot != null:
			crosshair_dot.color = Color(1.0, 0.16, 0.16, 0.96)

	if main_ref == null or main_ref.player == null:
		return
	var p: Player = main_ref.player
	if sniper_scope_ctrl != null:
		var hide_aim: bool = main_ref.bullet_cam_active or (("flow_phase" in main_ref) and int(main_ref.flow_phase) == 1)
		var is_tk_zoom: bool = (p.weapon == "telekinesis" and p.sniper_scoped)
		var show_scope: bool = (p.sniper_scoped and not is_tk_zoom) and not hide_aim
		sniper_scope_ctrl.visible = show_scope
		if show_scope:
			sniper_scope_ctrl.queue_redraw()
		if crosshair_canvas != null:
			crosshair_canvas.visible = not show_scope and not hide_aim
			if crosshair_canvas.visible:
				crosshair_canvas.queue_redraw()
		for tk in crosshair_ticks:
			tk.visible = false
		if crosshair_dot != null:
			crosshair_dot.visible = false
	bt_vig.color.a = lerpf(bt_vig.color.a, 0.09 if p.bt_active else 0.0, 0.14) # 50% less opaque slow-mo tint
	var hp_pct := clampf(p.hp / maxf(1.0, p.max_hp), 0.0, 1.0)
	hp_bar.value = hp_pct * 100.0
	var hp_fill_style: StyleBoxFlat = hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if hp_fill_style != null:
		var hp_col := Color(0.95, 0.18, 0.18).lerp(Color(0.98, 0.80, 0.12), clampf(hp_pct * 2.0, 0.0, 1.0)) if hp_pct < 0.5 else Color(0.98, 0.80, 0.12).lerp(Color(0.20, 0.88, 0.36), clampf((hp_pct - 0.5) * 2.0, 0.0, 1.0))
		hp_fill_style.bg_color = Color(hp_col.r, hp_col.g, hp_col.b, 0.78)
	var bt_pct: float = (p.bullet_time / maxf(0.01, p.max_bullet_time)) * 100.0
	var bt_text: String = "BULLET TIME ∞ [P]" if p.infinite_bt else "BULLET TIME %.1fs / %.0fs" % [p.bullet_time, p.max_bullet_time]
	var bt_col: Color = Color(0.42, 0.82, 0.88, 0.85) if p.infinite_bt else Color(0.76, 0.82, 0.80, 0.70)
	bt_bar.value = bt_pct
	if bt_bar_top != null:
		bt_bar_top.value = bt_pct
	if bt_lbl != null:
		bt_lbl.text = bt_text
		bt_lbl.add_theme_color_override("font_color", bt_col)
	if bt_lbl_top != null:
		bt_lbl_top.text = bt_text
		bt_lbl_top.add_theme_color_override("font_color", bt_col)
	if p.infinite_fire:
		ammo_lbl.text = "AMMO ∞ [O]"
		ammo_lbl.add_theme_color_override("font_color", Color(0.98, 0.78, 0.16))
	else:
		if p.reload_timer > 0.0:
			ammo_lbl.text = "RELOAD %.1fs" % p.reload_timer
		elif main_ref != null and "game_mode" in main_ref and main_ref.game_mode in ["schwarz_experience", "schwarz_progress"]:
			if p.weapon in ["knife", "bow", "melee_fists", "dualswords", "riot_shield"]:
				ammo_lbl.text = "AMMO ∞"
			else:
				var res_cnt: int = int(p.weapon_reserve_cache.get(p.weapon, 0)) if "weapon_reserve_cache" in p else 0
				ammo_lbl.text = "AMMO %d/%d (%d)" % [p.ammo, p.max_ammo, res_cnt]
		else:
			ammo_lbl.text = "AMMO %d/%d" % [p.ammo, p.max_ammo]
		ammo_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	rockets_lbl.text = "RKT %d" % p.rockets
	# Visual cooldown bar & bright/dark background on the bottom Throwing Knife slot!
	if active_weapon_box_style != null and active_weapon_cd_bar != null:
		if p.weapon == "knife":
			if p.fire_cooldown <= 0.0:
				active_weapon_box_style.bg_color = Color(0.24, 0.52, 0.44, 0.94)
				active_weapon_box_style.border_color = Color(0.42, 1.0, 0.78, 0.95)
				active_weapon_cd_bar.visible = false
				if active_weapon_lbl != null:
					active_weapon_lbl.add_theme_color_override("font_color", Color(0.95, 1.0, 0.98, 1.0))
			else:
				var prog: float = clampf(1.0 - (p.fire_cooldown / 0.8), 0.0, 1.0)
				active_weapon_box_style.bg_color = Color(0.05, 0.06, 0.07, 0.92)
				active_weapon_box_style.border_color = Color(0.22, 0.34, 0.30, 0.65)
				active_weapon_cd_bar.visible = true
				active_weapon_cd_bar.anchor_right = prog
				if active_weapon_lbl != null:
					active_weapon_lbl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.82, 0.92))
		else:
			active_weapon_box_style.bg_color = Color(0.10, 0.14, 0.14, 0.78)
			active_weapon_box_style.border_color = Color(0.28, 1.0, 0.72, 0.45)
			active_weapon_cd_bar.visible = false
			if active_weapon_lbl != null:
				active_weapon_lbl.add_theme_color_override("font_color", Color(0.28, 1.0, 0.72, 1.0))
	grenades_lbl.text = "GRN %d" % p.grenades
	pk_lbl.text = "MED %d" % p.painkillers
	wave_lbl.text = "W%d" % main_ref.wave
	if enemies_lbl != null:
		var alive_cnt := 0
		for en in main_ref.enemies:
			if is_instance_valid(en) and not en.dying:
				alive_cnt += 1
		enemies_lbl.text = "FOES %d" % alive_cnt
		enemies_lbl.add_theme_color_override("font_color", Color(0.98, 0.36, 0.32) if alive_cnt > 0 else Color(0.29, 0.87, 0.50))
	score_lbl.text = "%d PTS" % main_ref.score
	if choose_weapon_lbl != null and main_ref != null and "choose_weapon_active" in main_ref:
		choose_weapon_lbl.visible = bool(main_ref.choose_weapon_active)
	if debug_panel != null and debug_panel.visible and debug_lbl != null:
		var rdr: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))
		debug_lbl.text = "DEBUG [F3]\nFPS: %d  |  TimeScale: %.2fx\nMap: %s  |  Renderer: %s\nEnemies: %d  |  Ragdolls: %d\nCasings: %d  |  Debris: %d  |  FX: %d" % [
			Engine.get_frames_per_second(),
			Engine.time_scale,
			main_ref.current_level.to_upper(),
			rdr,
			main_ref.enemies.size(),
			main_ref.ragdolls.size(),
			main_ref.shell_casings.size(),
			main_ref.rigid_debris.size(),
			main_ref.active_fx.size()
		]
	if combo_lbl != null:
		combo_lbl.text = ""
		combo_lbl.visible = false
