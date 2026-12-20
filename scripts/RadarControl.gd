extends Control
class_name RadarControl

## Live Schwarz Lobby Radar / Minimap drawn via _draw() inside HUD.

var main_ref: Node = null

func _ready() -> void:
	custom_minimum_size = Vector2(132, 132)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.07, 0.05, 0.84), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.22, 0.85, 0.6, 0.55), false, 1.5)

	if main_ref == null or main_ref.player == null:
		return

	var hall_w: float = 78.0
	var hall_l: float = 135.0
	var sx: float = w / hall_w
	var sz: float = h / hall_l

	# Marble columns (16 columns across 1.5x larger lobby)
	for cz in [-45.0, -31.5, -18.0, -4.5, 9.0, 22.5, 36.0, 49.5]:
		for cx in [-14.2, 14.2]:
			var px: float = (float(cx) + hall_w * 0.5) * sx
			var py: float = (float(cz) + hall_l * 0.5) * sz
			draw_rect(Rect2(px - 2.0, py - 2.0, 4.0, 4.0), Color(0.65, 0.95, 0.82, 0.42), true)

	# Reception desk
	draw_rect(Rect2(((-7.25) + hall_w * 0.5) * sx, ((-36.0) + hall_l * 0.5) * sz - 1.5, 14.5 * sx, 3.0), Color(0.3, 0.9, 0.65, 0.55), true)

	# Biomass Orbs
	for o in main_ref.biomass_orbs:
		if is_instance_valid(o):
			var op: Vector3 = o.global_position
			draw_circle(Vector2((op.x + hall_w * 0.5) * sx, (op.z + hall_l * 0.5) * sz), 2.2, Color(0.98, 0.25, 0.35))

	# Painkiller Medkits
	for m in main_ref.medkits:
		if is_instance_valid(m):
			var mp: Vector3 = m.global_position
			var mx: float = (mp.x + hall_w * 0.5) * sx
			var my: float = (mp.z + hall_l * 0.5) * sz
			draw_rect(Rect2(mx - 2.0, my - 2.0, 4.0, 4.0), Color(0.25, 0.82, 1.0), true)

	# Enemies
	for e in main_ref.enemies:
		if is_instance_valid(e) and not e.dying:
			var ep: Vector3 = e.global_position
			var col := Color(0.98, 0.82, 0.12) if e.enemy_type == "drone" else (Color(0.98, 0.45, 0.08) if e.enemy_type == "heavy" else Color(0.95, 0.22, 0.28))
			draw_circle(Vector2((ep.x + hall_w * 0.5) * sx, (ep.z + hall_l * 0.5) * sz), 3.0, col)

	# Player + facing line
	var p: CharacterBody3D = main_ref.player
	var ppx: float = (p.global_position.x + hall_w * 0.5) * sx
	var ppy: float = (p.global_position.z + hall_l * 0.5) * sz
	var yaw: float = p.cam_yaw
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	draw_line(Vector2(ppx, ppy), Vector2(ppx, ppy) + fwd * 12.0, Color(0.22, 0.85, 1.0), 1.8)
	draw_circle(Vector2(ppx, ppy), 3.6, Color(0.22, 0.85, 1.0))
