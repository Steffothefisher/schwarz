extends RefCounted
class_name LevelBuilder

## Modular builder for 5 multi-level (3-floor) themed maps with obstacles, destructible pillars,
## and glowing magnetic Hook/Zipline anchors so players can zip between floors 1–3 instantly.
## Maps: "cave" (Höhle), "forest" (Wald), "city" (Stadt), "cellar" (Riesenkeller), "subway" (U-Bahn)

static func build_map(main: Node, lvl: String) -> bool:
	match lvl:
		"cave":
			_build_cave(main)
			return true
		"forest":
			_build_forest(main)
			return true
		"city":
			_build_city(main)
			return true
		"cellar":
			_build_cellar(main)
			return true
		"subway":
			_build_subway(main)
			return true
	return false

static func _make_mat(col: Color, rough: float = 0.78, metal: float = 0.05, tex_src: StandardMaterial3D = null, uv_s: float = 0.25) -> StandardMaterial3D:
	var m: StandardMaterial3D = tex_src.duplicate() if tex_src != null else StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.clearcoat_enabled = false
	if tex_src != null:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(uv_s, uv_s, uv_s)
	return m

static func _add_mesh(main: Node, mesh: Mesh, pos: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	main.level_root.add_child(mi)
	return mi

static func _add_cyl_col(main: Node, pos: Vector3, r: float, h: float, mat: Material) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = r * 0.92
	cyl.bottom_radius = r
	cyl.height = h
	cyl.radial_segments = 12
	_add_mesh(main, cyl, pos, Vector3.ZERO, mat)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var cs := CollisionShape3D.new()
	var cs_cyl := CylinderShape3D.new()
	cs_cyl.radius = r
	cs_cyl.height = h
	cs.shape = cs_cyl
	sb.add_child(cs)
	main.level_root.add_child(sb)

static func _add_pillar(main: Node, pos: Vector3, sz: Vector3, mat: StandardMaterial3D) -> void:
	var dp := DestructiblePillar.new()
	main.level_root.add_child(dp)
	dp.setup(pos, sz, mat, main)
	main.pillars.append(dp)

static func _add_cover(main: Node, pos: Vector3, sz: Vector3, body_mat: Material, cap_mat: Material) -> void:
	main._add_static_box(pos, sz, body_mat)
	main._add_static_box(pos + Vector3(0, sz.y * 0.5 + 0.08, 0), Vector3(sz.x + 0.16, 0.16, sz.z + 0.16), cap_mat, false)

static func _add_hook_anchor(main: Node, pos: Vector3, glow_col: Color = Color(0.28, 0.98, 0.72)) -> void:
	# Register world position for magnetic hook snapping (Ctrl/Strg)
	main.hook_anchors.append(pos)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.52
	torus.outer_radius = 0.72
	torus.rings = 16
	torus.ring_segments = 10
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = glow_col
	mat.emission_enabled = true
	mat.emission = glow_col
	mat.emission_energy_multiplier = 2.6
	_add_mesh(main, torus, pos, Vector3(90, 0, 0), mat)

	var orb := SphereMesh.new()
	orb.radius = 0.2
	_add_mesh(main, orb, pos, Vector3.ZERO, mat)

static func _add_light(main: Node, pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	main.level_root.add_child(l)
	main.lobby_lights.append(l)

static func _set_env(main: Node, bg: Color, amb_col: Color, amb_e: float, sun_col: Color, sun_e: float, exposure: float = 1.0) -> void:
	if main.world_env != null:
		main.world_env.background_color = bg
		main.world_env.ambient_light_color = amb_col
		main.world_env.ambient_light_energy = amb_e
		main.world_env.fog_enabled = false
		main.world_env.volumetric_fog_enabled = false
		main.world_env.tonemap_mode = Environment.TONE_MAPPER_ACES
		main.world_env.tonemap_exposure = exposure
	if main.sun_light != null:
		main.sun_light.light_color = sun_col
		main.sun_light.light_energy = sun_e

# ─────────────────────────────────────────────────────────────────────────────
# 1. HÖHLE ("cave") — 3 Ebenen: Höhlenboden (0m), Felsbrücken (7.5m), Galerie (15m)
# ─────────────────────────────────────────────────────────────────────────────
static func _build_cave(main: Node) -> void:
	_set_env(main, Color(0.03, 0.04, 0.06), Color(0.24, 0.34, 0.42), 0.38, Color(0.6, 0.8, 1.0), 0.0, 1.1)
	var rock_mat := _make_mat(Color(0.32, 0.30, 0.28), 0.9, 0.04, main.concrete_mat_pbr, 0.22)
	var floor_mat := _make_mat(Color(0.26, 0.24, 0.22), 0.86, 0.02, main.concrete_mat_pbr, 0.26)
	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.albedo_color = Color(0.24, 0.92, 0.96)
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color(0.18, 0.82, 0.95)
	crystal_mat.emission_energy_multiplier = 2.6
	crystal_mat.roughness = 0.14
	var torch_mat := StandardMaterial3D.new()
	torch_mat.albedo_color = Color(1.0, 0.58, 0.18)
	torch_mat.emission_enabled = true
	torch_mat.emission = Color(1.0, 0.46, 0.1)
	torch_mat.emission_energy_multiplier = 3.2

	var w := 92.0; var l := 124.0; var h := 28.0
	# Cavern floor, vaulted walls & high ceiling
	main._add_static_box(Vector3(0, -1, 0), Vector3(w, 2, l), floor_mat)
	main._add_static_box(Vector3(0, h + 0.5, 0), Vector3(w, 1.5, l), rock_mat)
	main._add_static_box(Vector3(-w * 0.5, h * 0.5, 0), Vector3(3.0, h, l), rock_mat)
	main._add_static_box(Vector3(w * 0.5, h * 0.5, 0), Vector3(3.0, h, l), rock_mat)
	main._add_static_box(Vector3(0, h * 0.5, -l * 0.5), Vector3(w, h, 3.0), rock_mat)
	main._add_static_box(Vector3(0, h * 0.5, l * 0.5), Vector3(w, h, 3.0), rock_mat)

	# Tier 2 (y = 7.5m): wide natural rock ledges + central bridge
	main._add_static_box(Vector3(-28, 7.0, 0), Vector3(16, 1.0, 88), rock_mat)
	main._add_static_box(Vector3(28, 7.0, 0), Vector3(16, 1.0, 88), rock_mat)
	main._add_static_box(Vector3(0, 7.0, -10), Vector3(42, 0.9, 9.0), rock_mat)
	main._add_static_box(Vector3(0, 7.0, 22), Vector3(42, 0.9, 7.5), rock_mat)

	# Tier 3 (y = 15.0m): high upper crystal ridge ledges
	main._add_static_box(Vector3(-34, 14.5, -16), Vector3(14, 1.0, 72), rock_mat)
	main._add_static_box(Vector3(34, 14.5, -16), Vector3(14, 1.0, 72), rock_mat)
	main._add_static_box(Vector3(0, 14.5, -42), Vector3(56, 1.0, 12), rock_mat)

	# Destructible stalagmite/rock pillars
	for cz in [-36.0, -18.0, 0.0, 18.0, 36.0]:
		for cx in [-13.0, 13.0]:
			_add_pillar(main, Vector3(cx, 13.5, cz), Vector3(3.2, 27.0, 3.2), rock_mat)

	# Cover boulders & glowing crystal clusters
	for cp in [
		[Vector3(-6, 1.3, 14), Vector3(4.2, 2.6, 3.4)],
		[Vector3(6, 1.1, 4), Vector3(3.8, 2.2, 3.2)],
		[Vector3(-9, 1.4, -22), Vector3(4.4, 2.8, 3.6)],
		[Vector3(8, 1.5, -26), Vector3(4.8, 3.0, 3.0)],
		[Vector3(0, 1.2, 30), Vector3(5.0, 2.4, 2.6)],
	]:
		_add_cover(main, cp[0], cp[1], rock_mat, floor_mat)

	for cz in [-40.0, -16.0, 8.0, 32.0]:
		for side in [-1.0, 1.0]:
			var x: float = float(side) * 22.0
			_add_mesh(main, PrismMesh.new(), Vector3(x, 1.6, cz), Vector3(12, 22 * side, 0), crystal_mat).scale = Vector3(2.4, 4.0, 2.4)
			_add_light(main, Vector3(x, 3.4, cz), Color(0.28, 0.92, 1.0), 4.6, 28.0)
			_add_light(main, Vector3(side * 30.0, 17.5, cz - 8.0), Color(1.0, 0.62, 0.24), 4.0, 26.0)
			_add_mesh(main, SphereMesh.new(), Vector3(side * 30.0, 16.0, cz - 8.0), Vector3.ZERO, torch_mat).scale = Vector3.ONE * 0.5

	# Hook Anchors connecting Floor 1 -> 2 -> 3 quickly!
	for az in [-38.0, -10.0, 22.0]:
		_add_hook_anchor(main, Vector3(-22, 8.8, az), Color(0.28, 0.96, 1.0))
		_add_hook_anchor(main, Vector3(22, 8.8, az), Color(0.28, 0.96, 1.0))
	for az in [-42.0, -16.0, 10.0]:
		_add_hook_anchor(main, Vector3(-28, 16.5, az), Color(1.0, 0.68, 0.2))
		_add_hook_anchor(main, Vector3(28, 16.5, az), Color(1.0, 0.68, 0.2))
	_add_hook_anchor(main, Vector3(0, 16.5, -42), Color(1.0, 0.68, 0.2))

# ─────────────────────────────────────────────────────────────────────────────
# 2. WALD ("forest") — 3 Ebenen: Waldboden (0m), Holzplattformen (7.2m), Baumkronen-Stege (14.5m)
# ─────────────────────────────────────────────────────────────────────────────
static func _build_forest(main: Node) -> void:
	_set_env(main, Color(0.16, 0.24, 0.22), Color(0.45, 0.62, 0.52), 0.55, Color(0.92, 0.96, 0.85), 1.35, 1.05)
	var grass_mat := _make_mat(Color(0.22, 0.34, 0.18), 0.92, 0.0, main.concrete_mat_pbr, 0.18)
	var bark_mat := _make_mat(Color(0.32, 0.22, 0.14), 0.9, 0.0, main.concrete_mat_pbr, 0.35)
	var wood_mat := _make_mat(Color(0.48, 0.32, 0.18), 0.82, 0.0, main.concrete_mat_pbr, 0.32)
	var leaf_mat := _make_mat(Color(0.14, 0.36, 0.16), 0.88, 0.0)
	var stone_mat := _make_mat(Color(0.44, 0.46, 0.44), 0.84, 0.0, main.concrete_mat_pbr, 0.3)

	var w := 112.0; var l := 132.0
	main._add_static_box(Vector3(0, -1, 0), Vector3(w, 2, l), grass_mat)
	# Surrounding rock/forest perimeter
	main._add_static_box(Vector3(-w * 0.5, 9, 0), Vector3(2.5, 18, l), stone_mat)
	main._add_static_box(Vector3(w * 0.5, 9, 0), Vector3(2.5, 18, l), stone_mat)
	main._add_static_box(Vector3(0, 9, -l * 0.5), Vector3(w, 18, 2.5), stone_mat)
	main._add_static_box(Vector3(0, 9, l * 0.5), Vector3(w, 18, 2.5), stone_mat)

	# Massive tree trunks + canopies across the forest
	var tree_positions := [
		Vector3(-24, 0, -34), Vector3(24, 0, -34), Vector3(-26, 0, -6), Vector3(26, 0, -6),
		Vector3(-24, 0, 22), Vector3(24, 0, 22), Vector3(-40, 0, -20), Vector3(40, 0, -20),
		Vector3(-40, 0, 12), Vector3(40, 0, 12), Vector3(0, 0, -44)
	]
	for tp in tree_positions:
		_add_cyl_col(main, tp + Vector3(0, 11.5, 0), 2.1, 23.0, bark_mat)
		var canopy := SphereMesh.new()
		canopy.radius = 6.8
		canopy.height = 8.4
		_add_mesh(main, canopy, tp + Vector3(0, 22.0, 0), Vector3.ZERO, leaf_mat)

	# Tier 2 (y = 7.2m): Wooden treehouse platforms & catwalk bridges
	for z in [-34.0, -6.0, 22.0]:
		main._add_static_box(Vector3(-24, 6.8, z), Vector3(11.0, 0.7, 11.0), wood_mat)
		main._add_static_box(Vector3(24, 6.8, z), Vector3(11.0, 0.7, 11.0), wood_mat)
		main._add_static_box(Vector3(0, 6.8, z), Vector3(38.0, 0.55, 4.2), wood_mat)

	# Tier 3 (y = 14.5m): High canopy sniper walkways
	main._add_static_box(Vector3(-24, 14.1, -6), Vector3(7.5, 0.65, 68.0), wood_mat)
	main._add_static_box(Vector3(24, 14.1, -6), Vector3(7.5, 0.65, 68.0), wood_mat)
	main._add_static_box(Vector3(0, 14.1, -34), Vector3(44.0, 0.65, 5.5), wood_mat)

	# Destructible timber/rock cover pillars
	for cz in [-20.0, 8.0, 32.0]:
		for cx in [-11.0, 11.0]:
			_add_pillar(main, Vector3(cx, 3.5, cz), Vector3(2.4, 7.0, 2.4), bark_mat)

	# Boulders & wooden supply stacks for ground cover
	for cp in [
		[Vector3(-7, 1.1, 14), Vector3(4.2, 2.2, 2.8)],
		[Vector3(8, 1.2, 0), Vector3(3.6, 2.4, 3.4)],
		[Vector3(0, 1.1, -18), Vector3(5.0, 2.2, 2.4)],
		[Vector3(-12, 1.3, -28), Vector3(3.8, 2.6, 3.2)],
		[Vector3(14, 1.2, 26), Vector3(4.4, 2.4, 2.8)],
	]:
		_add_cover(main, cp[0], cp[1], stone_mat, wood_mat)

	# Hook Anchors on treehouse tiers 2 & 3
	for az in [-34.0, -6.0, 22.0]:
		_add_hook_anchor(main, Vector3(-19, 8.6, az), Color(0.55, 1.0, 0.42))
		_add_hook_anchor(main, Vector3(19, 8.6, az), Color(0.55, 1.0, 0.42))
		_add_hook_anchor(main, Vector3(-21, 16.0, az), Color(1.0, 0.85, 0.28))
		_add_hook_anchor(main, Vector3(21, 16.0, az), Color(1.0, 0.85, 0.28))

# ─────────────────────────────────────────────────────────────────────────────
# 3. STADT ("city") — 3 Ebenen: Straße (0m), Balkone/Skywalks (8m), Dächer (16m)
# ─────────────────────────────────────────────────────────────────────────────
static func _build_city(main: Node) -> void:
	_set_env(main, Color(0.05, 0.08, 0.14), Color(0.32, 0.40, 0.56), 0.44, Color(0.82, 0.88, 1.0), 0.65, 1.08)
	var asphalt_mat := _make_mat(Color(0.22, 0.23, 0.26), 0.86, 0.04, main.concrete_mat_pbr, 0.22)
	var tower_mat := _make_mat(Color(0.36, 0.39, 0.44), 0.65, 0.15, main.concrete_mat_pbr, 0.25)
	var glass_mat := _make_mat(Color(0.14, 0.28, 0.42), 0.18, 0.72, main.wall_mat_pbr, 0.3)
	var car_mat := _make_mat(Color(0.55, 0.18, 0.22), 0.36, 0.55)
	var car2_mat := _make_mat(Color(0.18, 0.36, 0.58), 0.36, 0.55)
	var neon_c := StandardMaterial3D.new()
	neon_c.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	neon_c.albedo_color = Color(0.18, 0.88, 1.0)
	neon_c.emission_enabled = true
	neon_c.emission = Color(0.18, 0.88, 1.0)
	neon_c.emission_energy_multiplier = 2.4
	var neon_m := StandardMaterial3D.new()
	neon_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	neon_m.albedo_color = Color(1.0, 0.24, 0.62)
	neon_m.emission_enabled = true
	neon_m.emission = Color(1.0, 0.24, 0.62)
	neon_m.emission_energy_multiplier = 2.4

	var w := 104.0; var l := 136.0
	main._add_static_box(Vector3(0, -1, 0), Vector3(w, 2, l), asphalt_mat)
	# Perimeter skyscraper walls
	main._add_static_box(Vector3(-w * 0.5, 16, 0), Vector3(4.0, 32, l), tower_mat)
	main._add_static_box(Vector3(w * 0.5, 16, 0), Vector3(4.0, 32, l), tower_mat)
	main._add_static_box(Vector3(0, 16, -l * 0.5), Vector3(w, 32, 4.0), tower_mat)
	main._add_static_box(Vector3(0, 16, l * 0.5), Vector3(w, 32, 4.0), tower_mat)

	# Flanked buildings forming a multi-tier urban canyon!
	for side in [-1.0, 1.0]:
		var bx: float = float(side) * 34.0
		# Tier 2 balconies / fire escapes (y = 8.0m)
		main._add_static_box(Vector3(side * 22.0, 7.6, 0), Vector3(7.5, 0.8, 104.0), tower_mat)
		main._add_static_box(Vector3(side * 18.4, 8.6, 0), Vector3(0.35, 1.2, 104.0), neon_c if side < 0 else neon_m, false)
		# Tier 3 rooftops (y = 16.0m)
		main._add_static_box(Vector3(bx, 15.5, -12.0), Vector3(24.0, 1.0, 98.0), tower_mat)
		main._add_static_box(Vector3(side * 22.2, 16.6, -12.0), Vector3(0.4, 1.2, 98.0), glass_mat, false)
		# Glowing neon signs
		for nz in [-42.0, -14.0, 14.0, 42.0]:
			main._add_static_box(Vector3(side * 46.0, 18.5, nz), Vector3(0.4, 3.2, 12.0), neon_m if side < 0 else neon_c, false)
			_add_light(main, Vector3(side * 20.0, 11.5, nz), Color(0.24, 0.85, 1.0) if side < 0 else Color(1.0, 0.32, 0.65), 4.2, 32.0)

	# Skybridges crossing the street on Tier 2 & Tier 3!
	main._add_static_box(Vector3(0, 7.6, -18), Vector3(38.0, 0.8, 7.0), glass_mat)
	main._add_static_box(Vector3(0, 15.6, 8), Vector3(46.0, 0.8, 6.5), tower_mat)

	# Destructible concrete street columns
	for cz in [-36.0, -12.0, 12.0, 36.0]:
		for cx in [-13.5, 13.5]:
			_add_pillar(main, Vector3(cx, 4.0, cz), Vector3(2.4, 8.0, 2.4), tower_mat)

	# Street cover cars & jersey barricades
	for cp in [
		[Vector3(-6.5, 0.9, 26), Vector3(2.4, 1.8, 4.8), car_mat],
		[Vector3(7.0, 0.9, 6), Vector3(2.4, 1.8, 4.8), car2_mat],
		[Vector3(-5.0, 0.9, -24), Vector3(4.8, 1.8, 2.4), car_mat],
		[Vector3(8.5, 0.9, -32), Vector3(2.4, 1.8, 4.8), car2_mat],
		[Vector3(0.0, 0.75, 14), Vector3(6.0, 1.5, 1.2), tower_mat],
	]:
		_add_cover(main, cp[0], cp[1], cp[2], glass_mat)

	# Hook Anchors on Tier 2 & Tier 3 rooftops
	for az in [-38.0, -18.0, 8.0, 34.0]:
		_add_hook_anchor(main, Vector3(-19, 9.6, az), Color(0.18, 0.88, 1.0))
		_add_hook_anchor(main, Vector3(19, 9.6, az), Color(1.0, 0.24, 0.62))
		_add_hook_anchor(main, Vector3(-24, 17.6, az), Color(1.0, 0.88, 0.25))
		_add_hook_anchor(main, Vector3(24, 17.6, az), Color(1.0, 0.88, 0.25))

# ─────────────────────────────────────────────────────────────────────────────
# 4. RIESENKELLER ("cellar") — 3 Ebenen: Gewölbeboden (0m), Ziegel-Galerien (6.8m), Stahlstege (13.6m)
# ─────────────────────────────────────────────────────────────────────────────
static func _build_cellar(main: Node) -> void:
	_set_env(main, Color(0.04, 0.03, 0.02), Color(0.38, 0.28, 0.20), 0.36, Color(1.0, 0.75, 0.45), 0.0, 1.12)
	var brick_mat := _make_mat(Color(0.46, 0.26, 0.20), 0.86, 0.04, main.concrete_mat_pbr, 0.32)
	var floor_mat := _make_mat(Color(0.28, 0.24, 0.20), 0.78, 0.05, main.floor_mat_pbr, 0.28)
	var steel_mat := _make_mat(Color(0.26, 0.28, 0.30), 0.42, 0.68)
	var barrel_mat := _make_mat(Color(0.44, 0.28, 0.14), 0.78, 0.08)

	var w := 88.0; var l := 124.0; var h := 22.0
	main._add_static_box(Vector3(0, -1, 0), Vector3(w, 2, l), floor_mat)
	main._add_static_box(Vector3(0, h + 0.5, 0), Vector3(w, 1.5, l), brick_mat)
	main._add_static_box(Vector3(-w * 0.5, h * 0.5, 0), Vector3(2.4, h, l), brick_mat)
	main._add_static_box(Vector3(w * 0.5, h * 0.5, 0), Vector3(2.4, h, l), brick_mat)
	main._add_static_box(Vector3(0, h * 0.5, -l * 0.5), Vector3(w, h, 2.4), brick_mat)
	main._add_static_box(Vector3(0, h * 0.5, l * 0.5), Vector3(w, h, 2.4), brick_mat)

	# Tier 2 (y = 6.8m): Brick cellar galleries
	main._add_static_box(Vector3(-28, 6.3, 0), Vector3(14.0, 0.9, 102.0), brick_mat)
	main._add_static_box(Vector3(28, 6.3, 0), Vector3(14.0, 0.9, 102.0), brick_mat)
	main._add_static_box(Vector3(0, 6.3, -24), Vector3(44.0, 0.8, 6.5), steel_mat)
	main._add_static_box(Vector3(0, 6.3, 18), Vector3(44.0, 0.8, 6.5), steel_mat)

	# Tier 3 (y = 13.6m): Suspended iron catwalks
	main._add_static_box(Vector3(-20, 13.2, -4), Vector3(7.0, 0.65, 86.0), steel_mat)
	main._add_static_box(Vector3(20, 13.2, -4), Vector3(7.0, 0.65, 86.0), steel_mat)
	main._add_static_box(Vector3(0, 13.2, -42), Vector3(46.0, 0.7, 7.0), steel_mat)

	# Overhead brick vault ribs + warm cellar lanterns
	for rz in [-42.0, -21.0, 0.0, 21.0, 42.0]:
		main._add_static_box(Vector3(0, h - 1.2, rz), Vector3(w - 2.0, 1.8, 2.2), brick_mat, false)
		_add_light(main, Vector3(-16, 10.5, rz), Color(1.0, 0.70, 0.34), 4.8, 30.0)
		_add_light(main, Vector3(16, 10.5, rz), Color(1.0, 0.70, 0.34), 4.8, 30.0)

	# 12 Destructible stone vault columns
	for cz in [-36.0, -20.0, -4.0, 12.0, 28.0, 44.0]:
		for cx in [-13.0, 13.0]:
			_add_pillar(main, Vector3(cx, h * 0.5, cz), Vector3(2.8, h, 2.8), brick_mat)

	# Large oak cellar barrel cover stacks
	for bp in [Vector3(-6, 1.2, 24), Vector3(7, 1.2, 8), Vector3(-8, 1.2, -10), Vector3(6, 1.2, -28), Vector3(0, 1.2, 0)]:
		_add_cyl_col(main, bp, 1.6, 2.4, barrel_mat)

	# Hook Anchors connecting Floor 1 -> 2 -> 3
	for az in [-38.0, -14.0, 14.0, 38.0]:
		_add_hook_anchor(main, Vector3(-23, 8.2, az), Color(1.0, 0.68, 0.24))
		_add_hook_anchor(main, Vector3(23, 8.2, az), Color(1.0, 0.68, 0.24))
		_add_hook_anchor(main, Vector3(-20, 15.0, az), Color(1.0, 0.44, 0.16))
		_add_hook_anchor(main, Vector3(20, 15.0, az), Color(1.0, 0.44, 0.16))

# ─────────────────────────────────────────────────────────────────────────────
# 5. U-BAHN / BAHNHOF ("subway") — 3 Ebenen: Gleisbett (0m), Bahnsteige (6.5m), Brücken (13.2m)
# ─────────────────────────────────────────────────────────────────────────────
static func _build_subway(main: Node) -> void:
	_set_env(main, Color(0.03, 0.04, 0.05), Color(0.42, 0.48, 0.46), 0.34, Color(0.85, 0.96, 0.9), 0.0, 1.1)
	var tile_mat := _make_mat(Color(0.58, 0.62, 0.60), 0.68, 0.04, main.floor_mat_pbr, 0.32)
	var concrete_mat := _make_mat(Color(0.36, 0.38, 0.40), 0.80, 0.05, main.concrete_mat_pbr, 0.28)
	var train_mat := _make_mat(Color(0.18, 0.42, 0.68), 0.30, 0.62)
	var steel_mat := _make_mat(Color(0.32, 0.34, 0.36), 0.38, 0.72)
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.98, 0.78, 0.12)
	stripe_mat.emission_enabled = true
	stripe_mat.emission = Color(0.95, 0.72, 0.1)
	stripe_mat.emission_energy_multiplier = 0.9

	var w := 92.0; var l := 136.0; var h := 21.0
	# Trackbed floor (Tier 1: y = 0m)
	main._add_static_box(Vector3(0, -1, 0), Vector3(w, 2, l), concrete_mat)
	main._add_static_box(Vector3(0, h + 0.5, 0), Vector3(w, 1.5, l), concrete_mat)
	main._add_static_box(Vector3(-w * 0.5, h * 0.5, 0), Vector3(2.4, h, l), tile_mat)
	main._add_static_box(Vector3(w * 0.5, h * 0.5, 0), Vector3(2.4, h, l), tile_mat)
	main._add_static_box(Vector3(0, h * 0.5, -l * 0.5), Vector3(w, h, 2.4), tile_mat)
	main._add_static_box(Vector3(0, h * 0.5, l * 0.5), Vector3(w, h, 2.4), tile_mat)

	# Steel rail tracks along center
	for rx in [-7.5, -5.0, 5.0, 7.5]:
		main._add_static_box(Vector3(rx, 0.12, 0), Vector3(0.24, 0.24, l - 6.0), steel_mat, false)

	# Subway train cars as iconic long cover obstacles on Tier 1!
	main._add_static_box(Vector3(-6.2, 1.9, -18.0), Vector3(3.4, 3.8, 28.0), train_mat)
	main._add_static_box(Vector3(6.2, 1.9, 14.0), Vector3(3.4, 3.8, 28.0), train_mat)
	main._add_static_box(Vector3(-6.2, 2.3, -18.0), Vector3(3.55, 0.22, 28.0), stripe_mat, false)
	main._add_static_box(Vector3(6.2, 2.3, 14.0), Vector3(3.55, 0.22, 28.0), stripe_mat, false)

	# Tier 2 (y = 6.5m): Elevated passenger platforms & yellow safety strips
	main._add_static_box(Vector3(-28, 6.0, 0), Vector3(18.0, 1.0, 114.0), tile_mat)
	main._add_static_box(Vector3(28, 6.0, 0), Vector3(18.0, 1.0, 114.0), tile_mat)
	main._add_static_box(Vector3(-19.1, 6.56, 0), Vector3(0.55, 0.12, 114.0), stripe_mat, false)
	main._add_static_box(Vector3(19.1, 6.56, 0), Vector3(0.55, 0.12, 114.0), stripe_mat, false)

	# Tier 3 (y = 13.2m): Overhead steel pedestrian bridges & concourse deck
	main._add_static_box(Vector3(0, 12.7, -36.0), Vector3(68.0, 0.85, 8.5), steel_mat)
	main._add_static_box(Vector3(0, 12.7, 0.0), Vector3(68.0, 0.85, 8.5), steel_mat)
	main._add_static_box(Vector3(0, 12.7, 36.0), Vector3(68.0, 0.85, 8.5), steel_mat)

	# Station lighting strips
	for sz in [-48.0, -24.0, 0.0, 24.0, 48.0]:
		_add_light(main, Vector3(0, 18.5, sz), Color(0.86, 0.96, 0.94), 4.6, 36.0)
		_add_light(main, Vector3(-28, 10.8, sz), Color(0.95, 0.92, 0.82), 3.4, 24.0)
		_add_light(main, Vector3(28, 10.8, sz), Color(0.95, 0.92, 0.82), 3.4, 24.0)

	# 12 Destructible tiled subway support pillars
	for cz in [-40.0, -24.0, -8.0, 8.0, 24.0, 40.0]:
		for cx in [-15.5, 15.5]:
			_add_pillar(main, Vector3(cx, h * 0.5, cz), Vector3(2.4, h, 2.4), tile_mat)

	# Hook Anchors connecting trackbed (1) -> platforms (2) -> bridges (3)
	for az in [-36.0, 0.0, 36.0]:
		_add_hook_anchor(main, Vector3(-20, 8.2, az), Color(0.98, 0.82, 0.16))
		_add_hook_anchor(main, Vector3(20, 8.2, az), Color(0.98, 0.82, 0.16))
		_add_hook_anchor(main, Vector3(-12, 14.6, az), Color(0.28, 0.96, 1.0))
		_add_hook_anchor(main, Vector3(12, 14.6, az), Color(0.28, 0.96, 1.0))
