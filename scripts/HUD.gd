extends CanvasLayer
class_name HUD

## Crisp Neo-Noir HUD for Godot 4:
## HP, Bullet Time, Biomass, Ammo, Rockets, Grenades, Painkillers,
## Combo Style Rank (D->S), Centered Crosshair, Live Radar, Vignettes & Menus.

var main_ref: Node = null

var hp_bar: ProgressBar
var bt_bar: ProgressBar
var bt_lbl: Label
var bio_bar: ProgressBar
var ammo_lbl: Label
var rockets_lbl: Label
var grenades_lbl: Label
var pk_lbl: Label
var wave_lbl: Label
var score_lbl: Label
var banner_lbl: Label
var combo_lbl: Label
var bt_vig: ColorRect
var hit_vig: ColorRect
var bodycam_rect: ColorRect
var bodycam_lbl: Label
var bodycam_enabled: bool = false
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
var unlock_overlay: VBoxContainer = null
var unlock_title_lbl: Label = null
var unlock_desc_lbl: Label = null
const WEATHER_IDS := ["auto", "sun", "rain", "fog", "night", "sunrise"]
const WEATHER_NAMES := [
	"Zufall (Offene Maps)",
	"Sonne",
	"Regen",
	"Leichter Nebel",
	"Nacht",
	"Sonnenaufgang"
]
var crosshair_color_now: Color = Color(1, 1, 1, 0.92)
var crosshair_dot_color_now: Color = Color(1.0, 0.16, 0.16, 0.96)
const CROSSHAIR_NAMES := [
	"Klassisch (Plus + Punkt)",
	"Minimal (Nur Punkt)",
	"Taktisch (Kreis + Punkt)",
	"Matrix (X-Kreuz)",
	"Sniper (Klammern)"
]
var sniper_scope_ctrl: Control = null
var radar_ctrl: RadarControl
var pause_stats_lbl: Label
var debug_panel: PanelContainer = null
var debug_lbl: Label = null
var weapon_buttons: Dictionary = {}
var active_weapon_lbl: Label = null

var start_overlay: PanelContainer
var pause_overlay: PanelContainer
var fade_rect: ColorRect = null
var gameover_overlay: PanelContainer
var gameover_desc: Label
var level_cards: Dictionary = {}
var selected_start_level: String = "lobby"

func setup(p_main: Node) -> void:
	main_ref = p_main
	_build_ui()

func _build_ui() -> void:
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
	bodycam_rect.visible = false
	var bc_shader := Shader.new()
	bc_shader.code = """
shader_type canvas_item;
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float distortion : hint_range(0.0, 0.25) = 0.075;
uniform float aberration : hint_range(0.0, 0.01) = 0.0026;
uniform float grain_strength : hint_range(0.0, 0.15) = 0.045;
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

	bodycam_lbl = Label.new()
	bodycam_lbl.text = "● REC  BODYCAM-04"
	bodycam_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bodycam_lbl.offset_left = -220
	bodycam_lbl.offset_right = -20
	bodycam_lbl.offset_top = 128
	bodycam_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bodycam_lbl.add_theme_color_override("font_color", Color(1.0, 0.22, 0.22, 0.92))
	bodycam_lbl.add_theme_font_size_override("font_size", 14)
	bodycam_lbl.visible = false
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
	rl.position = Vector2(14, 212)
	rl.custom_minimum_size = Vector2(132, 18)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rl.add_theme_font_size_override("font_size", 10)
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
	hbox.add_theme_constant_override("separation", 14)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(hbox)

	var brand := Label.new()
	brand.text = "SCHWARZ"
	brand.add_theme_color_override("font_color", Color(0.95, 0.28, 0.28))
	brand.add_theme_font_size_override("font_size", 14)
	hbox.add_child(brand)

	hp_bar = _make_bar(hbox, Color(0.22, 0.82, 0.45), "HP")
	bt_bar = _make_bar(hbox, Color(0.22, 0.74, 0.97), "BULLET TIME")
	bio_bar = _make_bar(hbox, Color(0.95, 0.24, 0.36), "BIOMASSE")

	ammo_lbl = _make_stat(hbox, "AMMO 24/24")
	rockets_lbl = _make_stat(hbox, "RKT 5")
	grenades_lbl = _make_stat(hbox, "GRN 5")
	pk_lbl = _make_stat(hbox, "MED 2")
	wave_lbl = _make_stat(hbox, "W1")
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
	flbl.add_theme_font_size_override("font_size", 10)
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
	add_child(banner_lbl)

	# Combo Label (top right)
	combo_lbl = Label.new()
	combo_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	combo_lbl.offset_left = -180
	combo_lbl.offset_right = -20
	combo_lbl.offset_top = 84
	combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	combo_lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.12))
	combo_lbl.add_theme_font_size_override("font_size", 26)
	combo_lbl.text = ""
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
	dock.add_theme_constant_override("separation", 8)
	dock_panel.add_child(dock)
	for entry in [
		["pistols", "[1] Dual Pistols"],
		["mg", "[2] MG"],
		["knife", "[3] Messer"],
		["boomerang", "[4] Boomerang"],
		["molotov", "[5] Molotov"],
		["rocket", "[6] Rocket"],
		["sniper", "[7] Sniper"],
		["nailgun", "[8] Nailgun"]
	]:
		var btn := Label.new()
		btn.text = "  " + entry[1] + "  "
		btn.add_theme_font_size_override("font_size", 12)
		btn.add_theme_color_override("font_color", Color(0.68, 0.72, 0.74, 0.62))
		dock.add_child(btn)
		weapon_buttons[entry[0]] = btn

	active_weapon_lbl = Label.new()
	active_weapon_lbl.text = "[1/22] DUAL PISTOLS"
	active_weapon_lbl.add_theme_color_override("font_color", Color(0.86, 0.82, 0.68, 0.86))
	active_weapon_lbl.add_theme_font_size_override("font_size", 13)
	dock.add_child(active_weapon_lbl)

	var hint := Label.new()
	hint.text = "  |  Mausrad / 1–0: 22 Waffen  |  Strg Zipline  |  Space x2 Wallrun  |  MMB Granate  |  P BT  |  O Auto  |  B Bodycam  |  ESC"
	hint.add_theme_color_override("font_color", Color(0.66, 0.70, 0.74, 0.58))
	hint.add_theme_font_size_override("font_size", 11)
	dock.add_child(hint)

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
		"SCHWARZ",
		"Vulkan Forward+ Schwarz Lobby | SSR Reflexionen | SDFGI | 3D Wallrunning & Double Jump\nBullet Time (0.224x) | Shootdodge | 2.5x Headshots | Rocket Launcher & Grenades (+5 pro Kill)\n\nKlicke STARTEN für Pointer Lock.",
		"EINSATZ STARTEN",
		func(): main_ref.start_game()
	)
	add_child(start_overlay)

	pause_overlay = _make_overlay(
		"PAUSE — MENÜ",
		"WASD Bewegen | Strg Zipline | Space x2 Wallrun | E Shootdodge | F Gun-Fu | T Wurf | 1-8 Waffen\nMMB/G Granate | Shift/RMB BT | P Unendlich BT | O Dauerfeuer | N Track | B Bodycam | H Heal",
		"WEITERSPIELEN",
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
		"SYSTEM TERMINIERT",
		"",
		"NEUER EINSATZ",
		func(): main_ref.start_game(),
		false
	)
	gameover_overlay.visible = false
	add_child(gameover_overlay)

func _make_bar(parent: Control, col: Color, label_text: String) -> ProgressBar:
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(120, 0)
	var l := Label.new()
	l.text = label_text
	l.add_theme_font_size_override("font_size", 10)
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
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	parent.add_child(l)
	return l

func _make_overlay(title: String, desc: String, btn_text: String, cb: Callable, is_pause: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -430
	p.offset_right = 430
	p.offset_top = -235
	p.offset_bottom = 235
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.06, 0.1, 0.92)
	st.border_color = Color(0.92, 0.25, 0.25, 0.7)
	st.set_border_width_all(2)
	st.set_corner_radius_all(18)
	st.set_content_margin_all(26)
	p.add_theme_stylebox_override("panel", st)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	p.add_child(vb)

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
		pause_stats_lbl.add_theme_font_size_override("font_size", 15)
		vb.add_child(pause_stats_lbl)

		# Sandbox / Mutator Panel (Feature #20)
		var mut_grid := GridContainer.new()
		mut_grid.columns = 2
		mut_grid.add_theme_constant_override("h_separation", 12)
		mut_grid.add_theme_constant_override("v_separation", 6)
		vb.add_child(mut_grid)

		var g_lbl := Label.new()
		g_lbl.text = "Schwerkraft: 1.0x"
		g_lbl.add_theme_font_size_override("font_size", 12)
		mut_grid.add_child(g_lbl)
		var g_sl := HSlider.new()
		g_sl.min_value = 0.3
		g_sl.max_value = 1.5
		g_sl.step = 0.1
		g_sl.value = 1.0
		g_sl.custom_minimum_size = Vector2(180, 16)
		g_sl.value_changed.connect(func(v: float):
			if main_ref != null and main_ref.has_method("set_gravity_scale"):
				main_ref.set_gravity_scale(v)
			elif main_ref != null:
				main_ref.gravity_scale = v
			g_lbl.text = "Schwerkraft: %.1fx" % v
			if main_ref != null and main_ref.has_method("save_settings"):
				main_ref.save_settings()
		)
		mut_grid.add_child(g_sl)

		var t_lbl := Label.new()
		t_lbl.text = "Base-Speed: 0.8x"
		t_lbl.add_theme_font_size_override("font_size", 12)
		mut_grid.add_child(t_lbl)
		var t_sl := HSlider.new()
		t_sl.min_value = 0.4
		t_sl.max_value = 1.2
		t_sl.step = 0.1
		t_sl.value = 0.8
		t_sl.custom_minimum_size = Vector2(180, 16)
		t_sl.value_changed.connect(func(v: float):
			if main_ref != null:
				main_ref.base_time_scale = v
			t_lbl.text = "Base-Speed: %.1fx" % v
			if main_ref != null and main_ref.has_method("save_settings"):
				main_ref.save_settings()
		)
		mut_grid.add_child(t_sl)

		var d_lbl := Label.new()
		d_lbl.text = "Zerstörung: 1.0x"
		d_lbl.add_theme_font_size_override("font_size", 12)
		mut_grid.add_child(d_lbl)
		var d_sl := HSlider.new()
		d_sl.min_value = 1.0
		d_sl.max_value = 4.0
		d_sl.step = 0.5
		d_sl.value = 1.0
		d_sl.custom_minimum_size = Vector2(180, 16)
		d_sl.value_changed.connect(func(v: float):
			if main_ref != null:
				main_ref.destruction_mult = v
			d_lbl.text = "Zerstörung: %.1fx" % v
			if main_ref != null and main_ref.has_method("save_settings"):
				main_ref.save_settings()
		)
		mut_grid.add_child(d_sl)

		var m_lbl := Label.new()
		m_lbl.text = "Maus-Sens: 0.5x"
		m_lbl.add_theme_font_size_override("font_size", 12)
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
			m_lbl.text = "Maus-Sens: %.1fx" % v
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
	if title == "SYSTEM TERMINIERT":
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

	if title == "SCHWARZ":
		var grid_lbl := Label.new()
		grid_lbl.text = "LEVEL AUSWÄHLEN (9 MAPS · HOOK [Z] FÜR ETAGE 1–3)"
		grid_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid_lbl.add_theme_font_size_override("font_size", 11)
		grid_lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 0.75))
		vb.add_child(grid_lbl)

		var map_grid := GridContainer.new()
		map_grid.columns = 3
		map_grid.add_theme_constant_override("h_separation", 8)
		map_grid.add_theme_constant_override("v_separation", 8)
		vb.add_child(map_grid)

		var maps := [
			["lobby", "LOBBY", "2 Ebenen · Marmor"],
			["warehouse", "LAGERRAUM", "Test-Arena · Beton"],
			["castle", "SCHLOSS", "Neuschwanstein"],
			["cave", "HÖHLE", "3 Ebenen · Kristall"],
			["forest", "WALD", "3 Ebenen · Baumstege"],
			["city", "STADT", "3 Ebenen · Neon-Dach"],
			["cellar", "RIESENKELLER", "3 Ebenen · Gewölbe"],
			["subway", "U-BAHN", "3 Ebenen · Bahnsteig"],
			["spiral", "SPIRALTURM", "2,5 Runden · Autos"],
		]
		for m in maps:
			var mid: String = m[0]
			var card := Button.new()
			card.text = "%s\n%s" % [m[1], m[2]]
			card.custom_minimum_size = Vector2(184, 54)
			card.add_theme_font_size_override("font_size", 11)
			card.pressed.connect(func():
				selected_start_level = mid
				_highlight_level_card(mid)
				if main_ref != null:
					main_ref.switch_level(mid)
			)
			map_grid.add_child(card)
			level_cards[mid] = card
		_highlight_level_card(selected_start_level)

	# Crosshair Style Dropdown (available in Start & Pause menus, kept synced!)
	var ch_row := HBoxContainer.new()
	ch_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ch_row.add_theme_constant_override("separation", 10)
	vb.add_child(ch_row)
	var ch_lbl := Label.new()
	ch_lbl.text = "CROSSHAIR:"
	ch_lbl.add_theme_font_size_override("font_size", 12)
	ch_lbl.add_theme_color_override("font_color", Color(0.75, 0.85, 0.82))
	ch_row.add_child(ch_lbl)
	var ch_opt := OptionButton.new()
	ch_opt.custom_minimum_size = Vector2(220, 32)
	for cname in CROSSHAIR_NAMES:
		ch_opt.add_item(cname)
	ch_opt.selected = crosshair_style
	ch_opt.item_selected.connect(func(idx: int): set_crosshair_style(idx))
	ch_row.add_child(ch_opt)
	crosshair_dropdowns.append(ch_opt)

	# Weather / Time-of-Day Dropdown (only affects open maps: Castle, Forest, City, Spiral!)
	var wt_row := HBoxContainer.new()
	wt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wt_row.add_theme_constant_override("separation", 10)
	vb.add_child(wt_row)
	var wt_lbl := Label.new()
	wt_lbl.text = "WETTER:"
	wt_lbl.add_theme_font_size_override("font_size", 12)
	wt_lbl.add_theme_color_override("font_color", Color(0.75, 0.85, 0.82))
	wt_row.add_child(wt_lbl)
	var wt_opt := OptionButton.new()
	wt_opt.custom_minimum_size = Vector2(220, 32)
	for wname in WEATHER_NAMES:
		wt_opt.add_item(wname)
	wt_opt.selected = weather_idx
	wt_opt.item_selected.connect(func(idx: int): set_weather_style(idx))
	wt_row.add_child(wt_opt)
	weather_dropdowns.append(wt_opt)

	var ctrl_btn := Button.new()
	ctrl_btn.text = "CONTROLLER-TASTEN"
	ctrl_btn.custom_minimum_size = Vector2(220, 34)
	ctrl_btn.pressed.connect(func(): open_controller_panel())
	vb.add_child(ctrl_btn)

	if is_pause:
		var lbtn := Button.new()
		lbtn.text = "MAP WECHSELN"
		lbtn.custom_minimum_size = Vector2(170, 42)
		lbtn.pressed.connect(func():
			var lvls: Array = main_ref.ALL_LEVELS if (main_ref != null and "ALL_LEVELS" in main_ref) else ["lobby", "warehouse", "castle"]
			var cur_i: int = lvls.find(main_ref.current_level)
			var next_lvl: String = str(lvls[(cur_i + 1) % lvls.size()])
			main_ref.switch_level(next_lvl)
		)
		btn_row.add_child(lbtn)

		var rbtn := Button.new()
		rbtn.text = "NEUSTART"
		rbtn.custom_minimum_size = Vector2(140, 42)
		rbtn.pressed.connect(func(): main_ref.start_game())
		btn_row.add_child(rbtn)

		var qbtn := Button.new()
		qbtn.text = "BEENDEN"
		qbtn.custom_minimum_size = Vector2(130, 42)
		qbtn.pressed.connect(func(): main_ref.get_tree().quit())
		btn_row.add_child(qbtn)
	return p

func set_fade(alpha: float) -> void:
	if fade_rect != null:
		fade_rect.color.a = clampf(alpha, 0.0, 1.0)
	if unlock_overlay != null and alpha <= 0.05:
		unlock_overlay.visible = false

func show_weapon_unlock(wname: String, wdesc: String) -> void:
	if unlock_overlay == null:
		unlock_overlay = VBoxContainer.new()
		unlock_overlay.set_anchors_preset(Control.PRESET_CENTER)
		unlock_overlay.offset_left = -360
		unlock_overlay.offset_right = 360
		unlock_overlay.offset_top = -70
		unlock_overlay.offset_bottom = 70
		unlock_overlay.alignment = BoxContainer.ALIGNMENT_CENTER
		unlock_overlay.add_theme_constant_override("separation", 10)
		unlock_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(unlock_overlay)

		var tag := Label.new()
		tag.text = "NEW WEAPON UNLOCKED"
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size", 14)
		tag.add_theme_color_override("font_color", Color(0.98, 0.84, 0.25))
		unlock_overlay.add_child(tag)

		unlock_title_lbl = Label.new()
		unlock_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unlock_title_lbl.add_theme_font_size_override("font_size", 32)
		unlock_title_lbl.add_theme_color_override("font_color", Color(0.28, 1.0, 0.72))
		unlock_overlay.add_child(unlock_title_lbl)

		unlock_desc_lbl = Label.new()
		unlock_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unlock_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		unlock_desc_lbl.add_theme_font_size_override("font_size", 18)
		unlock_desc_lbl.add_theme_color_override("font_color", Color(0.90, 0.94, 0.92))
		unlock_overlay.add_child(unlock_desc_lbl)

	unlock_title_lbl.text = wname
	unlock_desc_lbl.text = wdesc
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
			main_ref.show_banner("WETTER: " + WEATHER_NAMES[weather_idx].to_upper(), Color(0.65, 0.88, 1.0))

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
	title.text = "XBOX CONTROLLER — TASTENBELEGUNG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.28, 1.0, 0.72))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Stick L: Laufen | Stick R: Zielen | RT: Feuern | LT: Bullet-Time/Aim | Start: Pause"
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
		lbl.add_theme_font_size_override("font_size", 12)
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
	save_btn.text = "SPEICHERN"
	save_btn.custom_minimum_size = Vector2(140, 38)
	save_btn.pressed.connect(func():
		if main_ref != null and main_ref.player != null:
			for act_id in controller_dropdowns.keys():
				var opt: OptionButton = controller_dropdowns[act_id]
				main_ref.player.joy_bindings[act_id] = opt.get_selected_id()
			main_ref.player.save_joy_bindings()
			main_ref.show_banner("CONTROLLER-BELEGUNG GESPEICHERT!", Color(0.28, 1.0, 0.72))
		controller_panel.visible = false
	)
	btn_row.add_child(save_btn)

	var reset_btn := Button.new()
	reset_btn.text = "STANDARD"
	reset_btn.custom_minimum_size = Vector2(120, 38)
	reset_btn.pressed.connect(func():
		if main_ref != null and main_ref.player != null:
			main_ref.player.reset_joy_bindings()
			_sync_controller_dropdowns()
			main_ref.show_banner("STANDARD-BELEGUNG GELADEN", Color(0.95, 0.78, 0.25))
	)
	btn_row.add_child(reset_btn)

	var close_btn := Button.new()
	close_btn.text = "SCHLIESSEN"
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

func _highlight_level_card(active_id: String) -> void:
	for k in level_cards.keys():
		var b: Button = level_cards[k]
		if k == active_id:
			b.add_theme_color_override("font_color", Color(0.28, 1.0, 0.72))
		else:
			b.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))

func set_active_weapon(w: String) -> void:
	for k in weapon_buttons.keys():
		var lbl: Label = weapon_buttons[k]
		lbl.add_theme_color_override("font_color", Color(0.92, 0.44, 0.38, 0.92) if k == w else Color(0.68, 0.72, 0.74, 0.60))
	if active_weapon_lbl != null and main_ref != null and main_ref.player != null:
		var idx: int = main_ref.player.WEAPON_ORDER.find(w)
		var label_txt: String = str(main_ref.player.WEAPON_LABELS.get(w, w.to_upper()))
		active_weapon_lbl.text = "  [%d/%d] %s  " % [idx + 1, main_ref.player.WEAPON_ORDER.size(), label_txt]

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
		bodycam_lbl.visible = bodycam_enabled
	return bodycam_enabled

func show_banner(text: String, col: Color) -> void:
	banner_lbl.text = text
	banner_lbl.add_theme_color_override("font_color", col)
	banner_lbl.modulate.a = 1.0
	banner_timer = 1.9 if "KILL" in text else 1.2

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
		pause_stats_lbl.text = "Welle %d  |  %d Punkte  |  %d Headshots  |  Zerstörung: %d%%  |  Best: %d" % [main_ref.wave, main_ref.score, main_ref.headshots, int(main_ref.destruction_points), main_ref.best_score]

func show_gameover(wave: int, score: int, headshots: int, best: int = 0) -> void:
	var dest := int(main_ref.destruction_points) if main_ref != null else 0
	gameover_desc.text = "Welle %d erreicht  |  %d Punkte  |  %d Headshots  |  Zerstörung: %d%%\nHighscore: %d Punkte" % [wave, score, headshots, dest, best]
	gameover_overlay.visible = true

func hide_gameover() -> void:
	gameover_overlay.visible = false

func _process(delta: float) -> void:
	var raw_dt := delta / maxf(0.05, Engine.time_scale)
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
		var hide_aim: bool = main_ref.bullet_cam_active
		var show_scope: bool = p.sniper_scoped and not hide_aim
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
	bt_bar.value = (p.bullet_time / p.max_bullet_time) * 100.0
	if bt_lbl != null:
		bt_lbl.text = "BULLET TIME ∞ [P]" if p.infinite_bt else "FOCUS // BULLET TIME"
		bt_lbl.add_theme_color_override("font_color", Color(0.42, 0.82, 0.88, 0.85) if p.infinite_bt else Color(0.76, 0.82, 0.80, 0.70))
	bio_bar.value = p.biomass
	if p.infinite_fire:
		ammo_lbl.text = "AMMO ∞ [O]"
		ammo_lbl.add_theme_color_override("font_color", Color(0.98, 0.78, 0.16))
	else:
		ammo_lbl.text = "RELOAD %.1fs" % p.reload_timer if p.reload_timer > 0.0 else "AMMO %d/%d" % [p.ammo, p.max_ammo]
		ammo_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	rockets_lbl.text = "RKT %d" % p.rockets
	grenades_lbl.text = "GRN %d" % p.grenades
	pk_lbl.text = "MED %d" % p.painkillers
	wave_lbl.text = "W%d" % main_ref.wave
	score_lbl.text = "%d PTS" % main_ref.score
	if debug_panel != null and debug_panel.visible and debug_lbl != null:
		var rdr: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))
		debug_lbl.text = "DEBUG [F3]\nFPS: %d  |  TimeScale: %.2fx\nMap: %s  |  Renderer: %s\nGegner: %d  |  Ragdolls: %d\nHülsen: %d  |  Debris: %d  |  FX: %d" % [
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
	if main_ref.combo >= 2:
		var rank := "S" if main_ref.combo >= 10 else ("A" if main_ref.combo >= 7 else ("B" if main_ref.combo >= 5 else "C"))
		combo_lbl.text = "%s  %dx" % [rank, main_ref.combo]
	else:
		combo_lbl.text = ""
