class_name WeaponWheel
extends Control

## Two-ring radial weapon wheel for Schwarz:
##   - Inner ring: 6 weapon subcategories (MELEE, SIDEARMS, AUTO, PRECISION, BOWS & THROWN, EXPLOSIVE)
##   - Outer ring: individual weapons belonging to the active subcategory
## Pauses gameplay while open and supports Mouse + Xbox Controller (Stick + A/B/View).

const CATEGORIES := [
	{
		"id": "melee",
		"label": "MELEE",
		"short": "MELEE",
		"weapons": ["melee_fists", "dualswords", "riot_shield", "mjolnir"]
	},
	{
		"id": "sidearms",
		"label": "SIDEARMS",
		"short": "SIDEARMS",
		"weapons": ["pistols", "silenced_pistol", "revolver", "shotgun"]
	},
	{
		"id": "auto",
		"label": "AUTO\nWEAPONS",
		"short": "AUTO WEAPONS",
		"weapons": ["uzi", "mg", "heavy_mg", "nailgun"]
	},
	{
		"id": "precision",
		"label": "PRECISION\n& TECH",
		"short": "PRECISION & TECH",
		"weapons": ["sniper", "emp", "railgun", "telekinesis"]
	},
	{
		"id": "bows_thrown",
		"label": "BOWS &\nTHROWN",
		"short": "BOWS & THROWN",
		"weapons": ["bow", "crossbow", "firecrossbow", "balloon_crossbow", "knife", "glass_bottle", "shuriken", "boomerang", "saw"]
	},
	{
		"id": "explosives",
		"label": "EXPLOSIVE\n& SPECIAL",
		"short": "EXPLOSIVE & SPECIAL",
		"weapons": ["molotov", "sticky", "proximity_mine", "sentry_turret", "golden_turret", "domino", "paintball", "rocket", "flamethrower", "dog", "cat", "landshark", "landshark_sticky"]
	},
]

const SHORT_LABELS := {
	"melee_fists": "MARTIAL\nARTS",
	"dualswords": "DUAL\nSWORDS",
	"riot_shield": "RIOT\nSHIELD",
	"mjolnir": "MJÖLNIR",
	"pistols": "DUAL\nPISTOLS",
	"silenced_pistol": "SILENCED\nPISTOL",
	"revolver": "REVOLVER\n.44",
	"shotgun": "SHOTGUN",
	"uzi": "DUAL\nUZI",
	"mg": "ASSAULT\nRIFLE",
	"heavy_mg": "HEAVY\nMG",
	"nailgun": "NAILGUN",
	"sniper": "SNIPER",
	"emp": "EMP\nCANNON",
	"railgun": "RAILGUN",
	"telekinesis": "TELEKINESIS\nGUN",
	"bow": "BOW &\nARROW",
	"crossbow": "EXPL.\nXBOW",
	"firecrossbow": "FIRE\nXBOW",
	"balloon_crossbow": "BALLOON\nXBOW",
	"knife": "THROW.\nKNIFE",
	"glass_bottle": "GLASS\nBOTTLE",
	"shuriken": "SHURIKEN",
	"boomerang": "BOOMERANG",
	"saw": "SAW\nBLADE",
	"molotov": "MOLOTOV",
	"proximity_mine": "PROXIMITY\nMINE",
	"sentry_turret": "SENTRY\nTURRET",
	"golden_turret": "GOLDEN\nTURRET",
	"domino": "DOMINO\n5M",
	"paintball": "PAINTBALL\nGUN",
	"sticky": "STICKY\nGRENADE",
	"rocket": "ROCKET\nLAUNCH.",
	"flamethrower": "FLAME-\nTHROWER",
	"dog": "LABRADOR\nDOG",
	"cat": "LASER\nCAT",
	"landshark": "LAND\nSHARK",
	"landshark_sticky": "SHARK\nSTICKY",
}

const R_HUB := 84.0
const R_INNER_IN := 94.0
const R_INNER_OUT := 178.0
const R_OUTER_IN := 192.0
const R_OUTER_OUT := 312.0
const ARC_STEPS := 28

var main_ref = null
var active_cat_idx: int = 0
var hovered_weapon_idx: int = -1
var hovered_ring: int = 0 # 0=none, 1=inner, 2=outer
var pending_turret: Node3D = null
var is_open: bool = false
var _prev_time_scale: float = 1.0
var _font: Font = null

func setup(main_node) -> void:
	main_ref = main_node
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = ThemeDB.fallback_font

func open_wheel() -> void:
	if is_open or main_ref == null or main_ref.player == null:
		return
	if not main_ref.is_running or main_ref.is_game_over or main_ref.is_paused:
		return
	is_open = true
	visible = true
	_prev_time_scale = Engine.time_scale if Engine.time_scale > 0.0 else main_ref.base_time_scale
	main_ref.is_paused = true
	Engine.time_scale = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Focus the category containing the currently equipped weapon
	var cur_w: String = main_ref.player.weapon
	hovered_weapon_idx = -1
	hovered_ring = 1
	for ci in range(CATEGORIES.size()):
		var wl: Array = CATEGORIES[ci]["weapons"]
		var wi: int = wl.find(cur_w)
		if wi >= 0:
			active_cat_idx = ci
			hovered_weapon_idx = wi
			break
	queue_redraw()

func close_wheel(confirm: bool) -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	if confirm and main_ref != null and main_ref.player != null:
		var wl: Array = CATEGORIES[active_cat_idx]["weapons"]
		if hovered_weapon_idx >= 0 and hovered_weapon_idx < wl.size():
			var wid: String = str(wl[hovered_weapon_idx])
			if pending_turret != null and is_instance_valid(pending_turret) and pending_turret.has_method("set_weapon_id"):
				if wid == "golden_turret" or wid == "sentry_turret":
					wid = "mg"
				pending_turret.call("set_weapon_id", wid)
				if main_ref.has_method("show_banner"):
					main_ref.show_banner("GOLDEN TURRET: %s" % wid.replace("_", " ").to_upper(), Color(1.0, 0.84, 0.22))
			elif main_ref.player.is_weapon_unlocked(wid):
				main_ref.player.select_weapon(wid)
			else:
				main_ref.show_banner("WEAPON LOCKED", Color(0.95, 0.42, 0.32))
	pending_turret = null
	if main_ref != null and main_ref.player != null:
		main_ref.player.require_fire_release = true # Prevent the menu-confirm click from firing a shot!
	if main_ref != null:
		main_ref.is_paused = false
		Engine.time_scale = _prev_time_scale if _prev_time_scale > 0.0 else main_ref.base_time_scale
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _angle_to_sector(ang: float, count: int) -> int:
	var a := fmod(ang + PI * 0.5 + TAU * 2.0, TAU)
	return clampi(int(floor(a / (TAU / float(count)))), 0, count - 1)

func _sector_angles(idx: int, count: int, gap_rad: float) -> Vector2:
	var step := TAU / float(count)
	var a0 := -PI * 0.5 + float(idx) * step + gap_rad * 0.5
	var a1 := -PI * 0.5 + float(idx + 1) * step - gap_rad * 0.5
	return Vector2(a0, a1)

func _update_hover_from_pos(pos: Vector2) -> void:
	var center := size * 0.5
	var dvec := pos - center
	var dist := dvec.length()
	var sc := _ui_scale()
	if dist < R_HUB * sc:
		hovered_ring = 0
		return
	var ang := atan2(dvec.y, dvec.x)
	if dist <= R_INNER_OUT * sc:
		hovered_ring = 1
		var new_cat := _angle_to_sector(ang, CATEGORIES.size())
		if new_cat != active_cat_idx:
			active_cat_idx = new_cat
			hovered_weapon_idx = -1
			var wl: Array = CATEGORIES[active_cat_idx]["weapons"]
			for i in range(wl.size()):
				if main_ref != null and main_ref.player != null and main_ref.player.is_weapon_unlocked(str(wl[i])):
					hovered_weapon_idx = i
					break
	else:
		hovered_ring = 2
		var wl: Array = CATEGORIES[active_cat_idx]["weapons"]
		if wl.size() > 0:
			hovered_weapon_idx = _angle_to_sector(ang, wl.size())
	queue_redraw()

func _process(_delta: float) -> void:
	if not is_open:
		return
	var lx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var ly := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	var lvec := Vector2(lx, ly)
	if lvec.length() > 0.45:
		var new_cat := _angle_to_sector(atan2(lvec.y, lvec.x), CATEGORIES.size())
		if new_cat != active_cat_idx:
			active_cat_idx = new_cat
			hovered_ring = 1
			hovered_weapon_idx = 0
			queue_redraw()
	var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	var rvec := Vector2(rx, ry)
	if rvec.length() > 0.45:
		var wl: Array = CATEGORIES[active_cat_idx]["weapons"]
		if wl.size() > 0:
			var new_w := _angle_to_sector(atan2(rvec.y, rvec.x), wl.size())
			if new_w != hovered_weapon_idx or hovered_ring != 2:
				hovered_weapon_idx = new_w
				hovered_ring = 2
				queue_redraw()

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		_update_hover_from_pos(event.position)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_update_hover_from_pos(event.position)
			if hovered_ring == 2 or hovered_ring == 1:
				close_wheel(true)
			get_viewport().set_input_as_handled()
			return
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			close_wheel(false)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var wheel_key := KEY_C
		if main_ref != null and main_ref.player != null:
			wheel_key = int(main_ref.player.key_bindings.get("weapon_wheel", KEY_C)) as Key
		if event.keycode == KEY_ESCAPE:
			close_wheel(false)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == wheel_key or event.keycode in [KEY_ENTER, KEY_SPACE]:
			close_wheel(true)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventJoypadButton and event.pressed:
		var wheel_btn := JOY_BUTTON_BACK
		if main_ref != null and main_ref.player != null:
			wheel_btn = int(main_ref.player.joy_bindings.get("weapon_wheel", JOY_BUTTON_BACK))
		if event.button_index == JOY_BUTTON_B:
			close_wheel(false)
			get_viewport().set_input_as_handled()
			return
		if event.button_index == JOY_BUTTON_A or int(event.button_index) == wheel_btn:
			close_wheel(true)
			get_viewport().set_input_as_handled()
			return
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			active_cat_idx = posmod(active_cat_idx - 1, CATEGORIES.size())
			hovered_weapon_idx = 0
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			active_cat_idx = posmod(active_cat_idx + 1, CATEGORIES.size())
			hovered_weapon_idx = 0
			queue_redraw()
			get_viewport().set_input_as_handled()
			return

func _ui_scale() -> float:
	var min_dim := minf(size.x, size.y)
	if min_dim <= 0.0:
		return 1.0
	return clampf(min_dim / 760.0, 0.72, 1.25)

func _build_annulus_poly(center: Vector2, r_in: float, r_out: float, a0: float, a1: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(ARC_STEPS + 1):
		var t := float(i) / float(ARC_STEPS)
		var a := lerpf(a0, a1, t)
		pts.append(center + Vector2(cos(a), sin(a)) * r_out)
	for i in range(ARC_STEPS, -1, -1):
		var t := float(i) / float(ARC_STEPS)
		var a := lerpf(a0, a1, t)
		pts.append(center + Vector2(cos(a), sin(a)) * r_in)
	return pts

func _draw_centered_multiline(pos: Vector2, text: String, font_size: int, col: Color) -> void:
	if _font == null:
		return
	var lines := text.split("\n")
	var line_h := float(font_size) * 1.22
	var total_h := line_h * float(lines.size())
	var y := pos.y - total_h * 0.5 + float(font_size) * 0.85
	for ln in lines:
		var sz := _font.get_string_size(ln, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		draw_string(_font, Vector2(pos.x - sz.x * 0.5, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
		y += line_h

func _draw() -> void:
	if not is_open:
		return
	var center := size * 0.5
	var sc := _ui_scale()
	var r_hub := R_HUB * sc
	var r_in0 := R_INNER_IN * sc
	var r_in1 := R_INNER_OUT * sc
	var r_out0 := R_OUTER_IN * sc
	var r_out1 := R_OUTER_OUT * sc

	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.025, 0.032, 0.68), true)
	draw_arc(center, (r_out0 + r_out1) * 0.5, 0.0, TAU, 96, Color(0.06, 0.10, 0.12, 0.35), (r_out1 - r_out0) + 6.0 * sc, true)

	var p = main_ref.player if main_ref != null else null
	var cur_w: String = p.weapon if p != null else ""

	var cat_count := CATEGORIES.size()
	for ci in range(cat_count):
		var angs := _sector_angles(ci, cat_count, 0.045)
		var poly := _build_annulus_poly(center, r_in0, r_in1, angs.x, angs.y)
		var is_active := (ci == active_cat_idx)
		var fill := Color(0.11, 0.42, 0.32, 0.90) if is_active else Color(0.06, 0.09, 0.11, 0.86)
		var border := Color(0.28, 1.0, 0.72, 0.95) if is_active else Color(0.22, 0.34, 0.36, 0.55)
		draw_colored_polygon(poly, fill)
		var outline := poly.duplicate()
		outline.append(poly[0])
		draw_polyline(outline, border, 2.2 * sc if is_active else 1.2 * sc, true)
		var mid_a := (angs.x + angs.y) * 0.5
		var lbl_pos := center + Vector2(cos(mid_a), sin(mid_a)) * ((r_in0 + r_in1) * 0.5)
		var lbl_col := Color(0.95, 1.0, 0.98) if is_active else Color(0.72, 0.82, 0.84)
		_draw_centered_multiline(lbl_pos, str(CATEGORIES[ci]["label"]), maxi(10, int(round(12.0 * sc))), lbl_col)

	var wl: Array = CATEGORIES[active_cat_idx]["weapons"]
	var w_count := wl.size()
	for wi in range(w_count):
		var wid: String = str(wl[wi])
		var unlocked: bool = true
		if p != null:
			unlocked = p.is_weapon_unlocked(wid)
		var is_hov := (wi == hovered_weapon_idx)
		var is_cur := (wid == cur_w)
		var angs := _sector_angles(wi, w_count, 0.04)
		var poly := _build_annulus_poly(center, r_out0, r_out1, angs.x, angs.y)

		var fill: Color
		if not unlocked:
			fill = Color(0.06, 0.06, 0.07, 0.55)
		elif is_hov:
			fill = Color(0.16, 0.54, 0.40, 0.94)
		elif is_cur:
			fill = Color(0.12, 0.28, 0.34, 0.92)
		else:
			fill = Color(0.05, 0.08, 0.10, 0.84)

		var border: Color
		if is_hov and unlocked:
			border = Color(0.32, 1.0, 0.75, 1.0)
		elif is_cur:
			border = Color(0.45, 0.90, 1.0, 0.95)
		elif unlocked:
			border = Color(0.24, 0.36, 0.38, 0.60)
		else:
			border = Color(0.22, 0.18, 0.18, 0.35)

		draw_colored_polygon(poly, fill)
		var outline := poly.duplicate()
		outline.append(poly[0])
		draw_polyline(outline, border, 2.8 * sc if is_hov else (2.0 * sc if is_cur else 1.1 * sc), true)
		var mid_a := (angs.x + angs.y) * 0.5
		var lbl_pos := center + Vector2(cos(mid_a), sin(mid_a)) * ((r_out0 + r_out1) * 0.5)
		var short_lbl: String = str(SHORT_LABELS.get(wid, wid.to_upper()))
		if not unlocked:
			short_lbl += "\n[LOCKED]"
		var tcol := Color(0.50, 0.48, 0.48) if not unlocked else (Color(1.0, 1.0, 1.0) if is_hov else Color(0.84, 0.92, 0.90))
		_draw_centered_multiline(lbl_pos, short_lbl, maxi(10, int(round(12.0 * sc))), tcol)

	draw_circle(center, r_hub, Color(0.03, 0.05, 0.06, 0.95))
	draw_arc(center, r_hub, 0.0, TAU, 64, Color(0.28, 1.0, 0.72, 0.80), 2.2 * sc, true)
	var cat_name: String = str(CATEGORIES[active_cat_idx]["short"])
	_draw_centered_multiline(center + Vector2(0, -24.0 * sc), cat_name, maxi(9, int(round(10.0 * sc))), Color(0.28, 1.0, 0.72, 0.92))

	var sel_title := "SELECT"
	var sel_desc := ""
	if hovered_weapon_idx >= 0 and hovered_weapon_idx < wl.size():
		var swid: String = str(wl[hovered_weapon_idx])
		if p != null:
			sel_title = str(p.WEAPON_LABELS.get(swid, swid.to_upper()))
			sel_desc = str(p.WEAPON_DESC_EN.get(swid, ""))
			if not p.is_weapon_unlocked(swid):
				sel_title += " [LOCKED]"
	_draw_centered_multiline(center + Vector2(0, 6.0 * sc), sel_title.replace(" (", "\n("), maxi(10, int(round(12.0 * sc))), Color(0.96, 0.99, 0.98))

	var hint_y := center.y + r_out1 + 28.0 * sc
	if sel_desc != "":
		_draw_centered_multiline(Vector2(center.x, hint_y), sel_desc, maxi(11, int(round(13.0 * sc))), Color(0.86, 0.94, 0.92))
	_draw_centered_multiline(Vector2(center.x, hint_y + 26.0 * sc), "LMB / A / ENTER: EQUIP    •    RMB / ESC / B: CANCEL    •    L-STICK / R-STICK: SELECT", maxi(10, int(round(11.0 * sc))), Color(0.58, 0.70, 0.72))
