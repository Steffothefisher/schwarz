extends Node3D

## Playable Alpine Valley Prototype (Terrain3D 1.1.0 + Procedural Ridged Crags + Alpha-Cutout Foliage):
##   - Real Terrain3D heightmap displacement (NO vertex-breaking shader_override!)
##   - Deep alpine blue sky with FBM cumulus cloud bank behind the central peak
##   - Dramatic craggy central mountain peak & left waterfall cliff
##   - Cascading waterfall ribbon + billowing mist spray
##   - Winding reflective rocky alpine river with foam & boulders
##   - Procedural alpha-cutout broadleaf trees, layered alpine pines, shrubs & grass tufts

var terrain: Node = null
var cam: Camera3D = null
var _rng := RandomNumberGenerator.new()

var _rock_mat: StandardMaterial3D = null
var _rock_dark_mat: StandardMaterial3D = null
var _trunk_mat: StandardMaterial3D = null
var _leaf_mat: StandardMaterial3D = null
var _leaf_light_mat: StandardMaterial3D = null
var _pine_mat: StandardMaterial3D = null
var _bush_mat: StandardMaterial3D = null
var _grass_mat: StandardMaterial3D = null

func _ready() -> void:
	_rng.seed = 42077
	_build_procedural_materials()
	_setup_sky_and_sun()
	_setup_terrain()
	_setup_valley_ground_mesh()
	_setup_craggy_mountains()
	_setup_river()
	_setup_waterfall()
	_setup_foliage_and_rocks()

# ---------------------------------------------------------------------------
# Procedural Textures & Materials (zero external asset deps, crisp detail)
# ---------------------------------------------------------------------------
func _make_noise_texture(size: int, base_a: Color, base_b: Color, freq: float, seed_off: int, is_normal := false) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 1337 + seed_off
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 5
	n.frequency = freq
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var v := n.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			if is_normal:
				var vx := n.get_noise_2d(float(x + 1), float(y)) * 0.5 + 0.5
				var vy := n.get_noise_2d(float(x), float(y + 1)) * 0.5 + 0.5
				var dx := (v - vx) * 4.5
				var dy := (v - vy) * 4.5
				var nrm := Vector3(dx, dy, 1.0).normalized()
				img.set_pixel(x, y, Color(nrm.x * 0.5 + 0.5, nrm.y * 0.5 + 0.5, nrm.z * 0.5 + 0.5, 1.0))
			else:
				img.set_pixel(x, y, base_a.lerp(base_b, clampf(v, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _make_leaf_cluster_texture(size: int, pine_style: bool, seed_off: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var r := RandomNumberGenerator.new()
	r.seed = 8801 + seed_off
	var count := 210 if not pine_style else 260
	for _i in range(count):
		var ang := r.randf_range(0.0, TAU)
		var rad := sqrt(r.randf()) * (size * (0.42 if not pine_style else 0.45))
		var cx := size * 0.5 + cos(ang) * rad * (1.0 if not pine_style else 1.15)
		var cy := size * 0.5 + sin(ang) * rad * (0.95 if not pine_style else 0.72)
		var rx := r.randf_range(5.0, 11.5) if not pine_style else r.randf_range(2.2, 5.2)
		var ry := r.randf_range(3.2, 7.0) if not pine_style else r.randf_range(7.0, 14.0)
		var rot := r.randf_range(0.0, TAU) if not pine_style else r.randf_range(-0.65, 0.65)
		var shade := clampf(1.0 - (cy / float(size)) * 0.48 + r.randf_range(-0.16, 0.16), 0.25, 1.0)
		var col: Color
		if pine_style:
			col = Color(0.09, 0.20, 0.08).lerp(Color(0.22, 0.36, 0.14), shade)
		else:
			col = Color(0.12, 0.24, 0.09).lerp(Color(0.36, 0.50, 0.19), shade)
		var ca := cos(rot)
		var sa := sin(rot)
		var bx := int(ceil(maxf(rx, ry))) + 1
		for dy in range(-bx, bx + 1):
			for dx in range(-bx, bx + 1):
				var lx := (float(dx) * ca + float(dy) * sa) / rx
				var ly := (-float(dx) * sa + float(dy) * ca) / ry
				if lx * lx + ly * ly <= 1.0:
					var px := int(cx) + dx
					var py := int(cy) + dy
					if px >= 0 and px < size and py >= 0 and py < size:
						img.set_pixel(px, py, Color(col.r, col.g, col.b, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_procedural_materials() -> void:
	var rock_alb := _make_noise_texture(512, Color(0.14, 0.15, 0.17), Color(0.42, 0.43, 0.42), 0.018, 1)
	var rock_nrm := _make_noise_texture(512, Color.BLACK, Color.WHITE, 0.026, 2, true)
	_rock_mat = StandardMaterial3D.new()
	_rock_mat.albedo_texture = rock_alb
	_rock_mat.normal_enabled = true
	_rock_mat.normal_texture = rock_nrm
	_rock_mat.normal_scale = 2.6
	_rock_mat.roughness = 0.90
	_rock_mat.uv1_scale = Vector3(0.055, 0.055, 0.055)
	_rock_mat.uv1_triplanar = true
	_rock_mat.uv1_triplanar_sharpness = 4.0

	var rock_dark_alb := _make_noise_texture(512, Color(0.08, 0.09, 0.10), Color(0.28, 0.29, 0.31), 0.020, 3)
	_rock_dark_mat = StandardMaterial3D.new()
	_rock_dark_mat.albedo_texture = rock_dark_alb
	_rock_dark_mat.normal_enabled = true
	_rock_dark_mat.normal_texture = rock_nrm
	_rock_dark_mat.normal_scale = 2.8
	_rock_dark_mat.roughness = 0.88
	_rock_dark_mat.uv1_scale = Vector3(0.065, 0.065, 0.065)
	_rock_dark_mat.uv1_triplanar = true
	_rock_dark_mat.uv1_triplanar_sharpness = 4.0

	var bark_tex := _make_noise_texture(128, Color(0.16, 0.11, 0.07), Color(0.30, 0.22, 0.15), 0.12, 4)
	_trunk_mat = StandardMaterial3D.new()
	_trunk_mat.albedo_texture = bark_tex
	_trunk_mat.roughness = 0.95
	_trunk_mat.uv1_scale = Vector3(2.0, 5.0, 2.0)

	var leaf_tex := _make_leaf_cluster_texture(192, false, 10)
	_leaf_mat = StandardMaterial3D.new()
	_leaf_mat.albedo_texture = leaf_tex
	_leaf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_leaf_mat.alpha_scissor_threshold = 0.42
	_leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_leaf_mat.roughness = 0.78
	_leaf_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	var leaf_light_tex := _make_leaf_cluster_texture(192, false, 22)
	_leaf_light_mat = StandardMaterial3D.new()
	_leaf_light_mat.albedo_texture = leaf_light_tex
	_leaf_light_mat.albedo_color = Color(1.06, 1.08, 0.95)
	_leaf_light_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_leaf_light_mat.alpha_scissor_threshold = 0.42
	_leaf_light_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_leaf_light_mat.roughness = 0.76

	var pine_tex := _make_leaf_cluster_texture(192, true, 33)
	_pine_mat = StandardMaterial3D.new()
	_pine_mat.albedo_texture = pine_tex
	_pine_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_pine_mat.alpha_scissor_threshold = 0.40
	_pine_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_pine_mat.roughness = 0.82

	var bush_tex := _make_leaf_cluster_texture(128, false, 44)
	_bush_mat = StandardMaterial3D.new()
	_bush_mat.albedo_texture = bush_tex
	_bush_mat.albedo_color = Color(0.84, 0.94, 0.70)
	_bush_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_bush_mat.alpha_scissor_threshold = 0.40
	_bush_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bush_mat.roughness = 0.85

	# Procedural grass tuft texture
	var gimg := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	gimg.fill(Color(0, 0, 0, 0))
	var gr := RandomNumberGenerator.new(); gr.seed = 909
	for _bi in range(18):
		var bx := gr.randf_range(8.0, 56.0)
		var bh := gr.randf_range(26.0, 54.0)
		var lean := gr.randf_range(-10.0, 10.0)
		var w := gr.randf_range(1.6, 2.8)
		for py in range(int(64 - bh), 64):
			var t := float(64 - py) / bh # 0 base -> 1 tip
			var cx := bx + lean * t * t
			var hw := w * (1.0 - t * 0.82)
			var col := Color(0.16, 0.28, 0.08).lerp(Color(0.38, 0.50, 0.16), t)
			for px in range(int(cx - hw), int(cx + hw) + 1):
				if px >= 0 and px < 64 and py >= 0 and py < 64:
					gimg.set_pixel(px, py, Color(col.r, col.g, col.b, 1.0))
	gimg.generate_mipmaps()
	_grass_mat = StandardMaterial3D.new()
	_grass_mat.albedo_texture = ImageTexture.create_from_image(gimg)
	_grass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_grass_mat.alpha_scissor_threshold = 0.4
	_grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_grass_mat.roughness = 0.85

# ---------------------------------------------------------------------------
# Sky, Clouds & Crisp Alpine Sun
# ---------------------------------------------------------------------------
func _setup_sky_and_sun() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	var sky_sh := Shader.new()
	sky_sh.code = """
shader_type sky;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.05;
		a *= 0.5;
	}
	return v;
}

void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 zenith = vec3(0.08, 0.24, 0.64);
	vec3 mid = vec3(0.18, 0.42, 0.80);
	vec3 horizon = vec3(0.56, 0.72, 0.90);
	vec3 col = mix(horizon, mid, smoothstep(0.0, 0.22, h));
	col = mix(col, zenith, smoothstep(0.18, 0.72, h));

	if (EYEDIR.y > 0.02) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.20) * 0.95;
		float n = fbm(uv + vec2(0.8 + TIME * 0.006, -0.4 - TIME * 0.003));
		float detail = fbm(uv * 2.8 - vec2(1.4, 2.1));
		float cloud = smoothstep(0.54, 0.80, n * 0.78 + detail * 0.28);
		float h_fade = smoothstep(0.02, 0.16, EYEDIR.y);
		float lit = smoothstep(0.46, 0.74, fbm(uv + vec2(0.62, -0.52)));
		vec3 c_col = mix(vec3(0.68, 0.74, 0.84), vec3(0.98, 0.99, 1.0), lit);
		col = mix(col, c_col, cloud * h_fade * 0.92);
	}
	COLOR = col;
}
"""
	sky_mat.shader = sky_sh
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.84
	env.fog_enabled = true
	env.fog_light_color = Color(0.48, 0.64, 0.84)
	env.fog_density = 0.0020
	env.fog_aerial_perspective = 0.28
	env.glow_enabled = false
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, 42, 0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.95
	sun.shadow_enabled = true
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 180.0
	add_child(sun)

	cam = Camera3D.new()
	cam.fov = 54.0
	cam.look_at_from_position(Vector3(0.8, 3.8, 34.0), Vector3(-1.5, 9.8, -36.0), Vector3.UP)
	add_child(cam)

# ---------------------------------------------------------------------------
# Valley Height Function (shared by Terrain3D, Trees, Rocks & Riverbed)
# ---------------------------------------------------------------------------
func _river_center_x(wz: float) -> float:
	return sin(wz * 0.062) * 4.8 + sin(wz * 0.025 + 0.4) * 2.2 - 1.0

func _height_at(wx: float, wz: float) -> float:
	var rx := _river_center_x(wz)
	var d_river := absf(wx - rx)
	var river_carve := smoothstep(2.4, 9.5, d_river)

	# Rolling grassy valley slopes rising on left and right
	var left_bank := 0.0
	if wx < rx:
		left_bank = pow(clampf((rx - wx - 2.6) / 28.0, 0.0, 1.5), 1.38) * 11.5
	var right_bank := 0.0
	if wx > rx:
		right_bank = pow(clampf((wx - rx - 2.6) / 26.0, 0.0, 1.5), 1.32) * 9.5

	# Organic undulation
	var detail := sin(wx * 0.14 + 0.4) * cos(wz * 0.13) * 1.15 + sin(wx * 0.31 - wz * 0.24) * 0.42
	# Gently rising back valley
	var slope_back := clampf((-wz + 30.0) * 0.055, 0.0, 5.2)

	var h := (left_bank + right_bank + detail + slope_back) * river_carve

	# Carve riverbed flat just below water surface (y = 0.35)
	if d_river < 4.2 and wz > -38.0:
		var bed := -0.78 + (d_river / 4.2) * 1.10
		h = minf(h, bed)

	return h

# ---------------------------------------------------------------------------
# Terrain3D (keeps native heightmap vertex displacement intact!)
# ---------------------------------------------------------------------------
func _setup_terrain() -> void:
	if not ClassDB.class_exists("Terrain3D"):
		push_error("Terrain3D GDExtension not loaded")
		return
	terrain = ClassDB.instantiate("Terrain3D")
	add_child(terrain)

	var sz := 256
	var h_img := Image.create(sz, sz, false, Image.FORMAT_RF)
	var c_img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 303
	noise.fractal_octaves = 4
	noise.frequency = 0.065

	for z in range(sz):
		for x in range(sz):
			var wx := float(x) - 128.0
			var wz := float(z) - 128.0
			var hy := _height_at(wx, wz)
			h_img.set_pixel(x, z, Color(hy, 0.0, 0.0, 1.0))

	for z in range(sz):
		for x in range(sz):
			var wx := float(x) - 128.0
			var wz := float(z) - 128.0
			var hy := _height_at(wx, wz)
			var rx := _river_center_x(wz)
			var d_river := absf(wx - rx)
			var n := noise.get_noise_2d(wx, wz) * 0.5 + 0.5
			var n2 := noise.get_noise_2d(wx * 2.7 + 17.0, wz * 2.7) * 0.5 + 0.5

			# Rich olive/emerald alpine meadow, wet dark pebble gravel near river, rocky scree on steep banks
			var grass := Color(0.20, 0.34, 0.11).lerp(Color(0.36, 0.48, 0.18), n * 0.72 + n2 * 0.28)
			var moss := Color(0.14, 0.24, 0.09)
			grass = grass.lerp(moss, smoothstep(0.60, 0.85, n2) * 0.45)

			var gravel := Color(0.20, 0.20, 0.19).lerp(Color(0.36, 0.35, 0.33), n2)
			var scree := Color(0.26, 0.26, 0.27).lerp(Color(0.42, 0.42, 0.41), n)

			var col := gravel
			col = col.lerp(grass, smoothstep(3.2, 6.8, d_river))
			# Rocky patches right next to riverbanks & back valley wall
			var bank_rock := smoothstep(2.8, 5.2, d_river) * (1.0 - smoothstep(5.2, 9.2, d_river)) * smoothstep(0.35, 0.75, n)
			col = col.lerp(scree, bank_rock * 0.85)
			col = col.lerp(scree, smoothstep(8.5, 16.0, hy) * 0.72)
			c_img.set_pixel(x, z, Color(col.r, col.g, col.b, 1.0))

	var t_data = terrain.get("data")
	if t_data != null and t_data.has_method("import_images"):
		t_data.call("import_images", [h_img, null, c_img], Vector3(-128.0, 0.0, -128.0), 0.0, 1.0)

	# Keep Terrain3D hidden visually (it can still drive physics/LOD once assets are assigned)
	terrain.visible = false

func _setup_valley_ground_mesh() -> void:
	# High-detail sculpted valley floor directly matching _height_at() with rich sunlit grass/gravel/moss shader!
	var segs := 112
	var span_x := 110.0
	var span_z := 110.0
	var z_off := -12.0
	var grid := []
	for iz in range(segs + 1):
		var row := []
		var wz := (float(iz) / float(segs) - 0.5) * span_z + z_off
		for ix in range(segs + 1):
			var wx := (float(ix) / float(segs) - 0.5) * span_x
			row.append(Vector3(wx, _height_at(wx, wz), wz))
		grid.append(row)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var eps := 0.45
	for iz in range(segs):
		for ix in range(segs):
			var pts: Array[Vector3] = [
				grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix],
				grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix],
			]
			for p in pts:
				var hx := _height_at(p.x + eps, p.z) - _height_at(p.x - eps, p.z)
				var hz := _height_at(p.x, p.z + eps) - _height_at(p.x, p.z - eps)
				st.set_normal(Vector3(-hx, 2.0 * eps, -hz).normalized())
				st.add_vertex(p)

	var ground := MeshInstance3D.new()
	ground.mesh = st.commit()
	var gmat := ShaderMaterial.new()
	var gsh := Shader.new()
	gsh.code = """
shader_type spatial;
varying vec3 v_wpos;
varying vec3 v_wnrm;

float h21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p *= 2.07; a *= 0.5; }
	return v;
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float rx = sin(v_wpos.z * 0.062) * 4.8 + sin(v_wpos.z * 0.025 + 0.4) * 2.2 - 1.0;
	float d_river = abs(v_wpos.x - rx);
	float slope = 1.0 - clamp(v_wnrm.y, 0.0, 1.0);
	float n1 = fbm(v_wpos.xz * 0.18);
	float n2 = fbm(v_wpos.xz * 1.15);
	float n3 = vnoise(v_wpos.xz * 5.2);

	vec3 grass_a = vec3(0.09, 0.19, 0.05);
	vec3 grass_b = vec3(0.19, 0.29, 0.08);
	vec3 grass = mix(grass_a, grass_b, clamp(n1 * 0.72 + n2 * 0.28, 0.0, 1.0));
	grass *= (0.82 + 0.32 * n3);

	vec3 gravel = mix(vec3(0.10, 0.10, 0.10), vec3(0.24, 0.23, 0.21), n2 * 0.65 + n3 * 0.35);
	vec3 rock = mix(vec3(0.13, 0.14, 0.15), vec3(0.29, 0.30, 0.30), n1 * 0.6 + n2 * 0.4);

	float grass_mask = smoothstep(3.2, 6.2, d_river + (n1 - 0.5) * 2.2);
	vec3 col = mix(gravel, grass, grass_mask);
	// Rocky pebble scree along banks and steeper slopes
	float bank_scree = smoothstep(0.18, 0.44, slope) * 0.85;
	float shore_rock = (1.0 - smoothstep(4.2, 7.6, d_river)) * smoothstep(0.42, 0.75, n1) * 0.75;
	col = mix(col, rock, max(bank_scree, shore_rock));
	col = mix(col, rock, smoothstep(8.5, 15.0, v_wpos.y) * 0.65);

	ALBEDO = col;
	ROUGHNESS = mix(0.62, 0.92, grass_mask);
	SPECULAR = mix(0.45, 0.18, grass_mask);
}
"""
	gmat.shader = gsh
	ground.material_override = gmat
	add_child(ground)

# ---------------------------------------------------------------------------
# Crisp Ridged Alpine Peak & Left Waterfall Cliff (sharp rocky facets)
# ---------------------------------------------------------------------------
func _build_crag_mountain(center: Vector3, radius_x: float, radius_z: float, peak_h: float, ridge_bias: float, seed_off: int, mat: Material, sharpness := 1.25, plateau_cap := 1.0) -> MeshInstance3D:
	var n := FastNoiseLite.new()
	n.seed = seed_off
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.fractal_octaves = 5
	n.frequency = 0.062

	var n_sec := FastNoiseLite.new()
	n_sec.seed = seed_off + 99
	n_sec.fractal_octaves = 4
	n_sec.frequency = 0.14

	var segs := 68
	var grid := []
	for iz in range(segs + 1):
		var row := []
		var vz := float(iz) / float(segs) * 2.0 - 1.0
		for ix in range(segs + 1):
			var vx := float(ix) / float(segs) * 2.0 - 1.0
			var dist := sqrt(vx * vx + vz * vz)
			# Rounded base / craggy pyramid silhouette (no needle spire!)
			var base := maxf(0.0, 1.0 - dist)
			var falloff := pow(base, sharpness)
			if plateau_cap < 0.99:
				falloff = minf(falloff, plateau_cap)
			else:
				# Slightly blunt the very tip for realistic rocky summit
				falloff = minf(falloff, 0.86) + maxf(0.0, falloff - 0.86) * 0.25
			var lx := vx * radius_x
			var lz := vz * radius_z
			var r_val := n.get_noise_2d(lx * 0.9, lz * 0.9) * 0.5 + 0.5
			var detail := n_sec.get_noise_2d(lx, lz) * 0.5 + 0.5
			var ridge := pow(r_val, ridge_bias) * 0.48 + detail * 0.16
			var h := falloff * peak_h * (0.72 + ridge)
			if h > 2.0:
				h += sin(h * 0.85 + lx * 0.22) * 0.65 * falloff
			var p := Vector3(center.x + lx, center.y + h - 1.8, center.z + lz)
			row.append(p)
		grid.append(row)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(segs):
		for ix in range(segs):
			var p00: Vector3 = grid[iz][ix]
			var p10: Vector3 = grid[iz][ix + 1]
			var p01: Vector3 = grid[iz + 1][ix]
			var p11: Vector3 = grid[iz + 1][ix + 1]
			if maxf(maxf(p00.y, p10.y), maxf(p01.y, p11.y)) <= center.y - 1.4:
				continue
			st.add_vertex(p00); st.add_vertex(p10); st.add_vertex(p01)
			st.add_vertex(p10); st.add_vertex(p11); st.add_vertex(p01)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

func _setup_craggy_mountains() -> void:
	# 1. Central jagged rocky pyramid peak (hero silhouette!)
	var hero := _build_crag_mountain(Vector3(-0.5, 0.0, -56.0), 30.0, 27.0, 32.0, 1.35, 701, _rock_mat, 1.12, 1.0)
	add_child(hero)
	# Secondary craggy shoulder to the right
	var shoulder := _build_crag_mountain(Vector3(17.5, 0.0, -53.0), 23.0, 21.0, 20.5, 1.3, 702, _rock_mat, 1.25, 1.0)
	add_child(shoulder)
	# 2. Broad, flat-topped dark craggy waterfall cliff bluff on the left!
	var cliff := _build_crag_mountain(Vector3(-25.5, 0.0, -25.0), 23.0, 22.0, 27.5, 1.2, 703, _rock_dark_mat, 0.58, 0.72)
	add_child(cliff)
	# Lower flanking ridge on the far right horizon
	var far_right := _build_crag_mountain(Vector3(46.0, 0.0, -40.0), 26.0, 24.0, 16.0, 1.25, 704, _rock_dark_mat, 1.15, 0.85)
	add_child(far_right)

# ---------------------------------------------------------------------------
# Winding Reflective Alpine Stream
# ---------------------------------------------------------------------------
func _setup_river() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z_start := 44.0
	var z_end := -42.0
	var segs := 72
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var z0 := lerpf(z_start, z_end, t0)
		var z1 := lerpf(z_start, z_end, t1)
		var x0 := _river_center_x(z0)
		var x1 := _river_center_x(z1)
		var hw0 := lerpf(4.0, 2.2, t0)
		var hw1 := lerpf(4.0, 2.2, t1)
		var y0 := 0.35 + maxf(0.0, (-z0 + 18.0) * 0.016)
		var y1 := 0.35 + maxf(0.0, (-z1 + 18.0) * 0.016)
		var v00 := Vector3(x0 - hw0, y0, z0)
		var v01 := Vector3(x0 + hw0, y0, z0)
		var v10 := Vector3(x1 - hw1, y1, z1)
		var v11 := Vector3(x1 + hw1, y1, z1)
		st.set_uv(Vector2(0, t0 * 16.0)); st.set_normal(Vector3.UP); st.add_vertex(v00)
		st.set_uv(Vector2(1, t0 * 16.0)); st.set_normal(Vector3.UP); st.add_vertex(v01)
		st.set_uv(Vector2(0, t1 * 16.0)); st.set_normal(Vector3.UP); st.add_vertex(v10)
		st.set_uv(Vector2(1, t0 * 16.0)); st.set_normal(Vector3.UP); st.add_vertex(v01)
		st.set_uv(Vector2(1, t1 * 16.0)); st.set_normal(Vector3.UP); st.add_vertex(v11)
		st.set_uv(Vector2(0, t1 * 16.0)); st.set_normal(Vector3.UP); st.add_vertex(v10)

	var water := MeshInstance3D.new()
	water.mesh = st.commit()
	var wmat := ShaderMaterial.new()
	var wsh := Shader.new()
	wsh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, specular_schlick_ggx;
void fragment() {
	float flow = TIME * 1.15;
	float r1 = sin(UV.y * 9.0 + flow + sin(UV.x * 8.0) * 1.6) * 0.5 + 0.5;
	float r2 = sin(UV.y * 19.0 + flow * 1.6 - UV.x * 13.0) * 0.5 + 0.5;
	float edge = abs(UV.x - 0.5) * 2.0;
	float foam = smoothstep(0.68, 0.94, r1 * r2 * 0.9 + pow(edge, 2.2) * 0.58);
	vec3 deep = vec3(0.05, 0.14, 0.29);
	vec3 sky_refl = vec3(0.18, 0.36, 0.62);
	vec3 base = mix(deep, sky_refl, r1 * 0.58 + 0.12);
	ALBEDO = mix(base, vec3(0.88, 0.93, 1.0), foam * 0.76);
	ROUGHNESS = mix(0.06, 0.38, foam);
	METALLIC = 0.28;
	ALPHA = 0.90;
	NORMAL = normalize(vec3((r1 - 0.5) * 0.22, 1.0, (r2 - 0.5) * 0.22));
}
"""
	wmat.shader = wsh
	water.material_override = wmat
	add_child(water)

# ---------------------------------------------------------------------------
# Left Cliff Waterfall (animated foaming ribbon + mist spray particles)
# ---------------------------------------------------------------------------
func _setup_waterfall() -> void:
	# Soft animated cascading ribbon right in front of the left cliff face
	var ribbon := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.9, 13.5)
	pm.subdivide_depth = 16
	ribbon.mesh = pm
	ribbon.position = Vector3(-16.2, 10.6, -10.8)
	ribbon.rotation_degrees = Vector3(86.0, 18.0, 0.0)
	var rmat := ShaderMaterial.new()
	var rsh := Shader.new()
	rsh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
void fragment() {
	float t = TIME * 1.45;
	float streaks = sin(UV.x * 26.0 + sin(UV.y * 10.0 - t * 3.2)) * 0.5 + 0.5;
	float streaks2 = sin(UV.x * 46.0 - t * 0.4 + UV.y * 16.0 - t * 5.0) * 0.5 + 0.5;
	float edge_x = 1.0 - smoothstep(0.18, 0.50, abs(UV.x - 0.5));
	float fade_top = smoothstep(0.0, 0.08, UV.y);
	float fade_bot = 1.0 - smoothstep(0.68, 1.0, UV.y);
	float foam = (0.55 + 0.45 * (streaks * 0.65 + streaks2 * 0.35));
	ALBEDO = mix(vec3(0.76, 0.85, 0.94), vec3(0.98, 0.99, 1.0), foam);
	ALPHA = edge_x * fade_top * fade_bot * (0.48 + 0.42 * foam);
}
"""
	rmat.shader = rsh
	ribbon.material_override = rmat
	add_child(ribbon)

	# Billowing soft mist spray at the waterfall base
	var mist := GPUParticles3D.new()
	mist.position = Vector3(-16.2, 6.2, -13.6)
	mist.amount = 65
	mist.lifetime = 2.4
	var mpm := ParticleProcessMaterial.new()
	mpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mpm.emission_box_extents = Vector3(1.8, 0.6, 1.2)
	mpm.direction = Vector3(0.15, 0.65, 0.35)
	mpm.spread = 48.0
	mpm.initial_velocity_min = 0.8
	mpm.initial_velocity_max = 2.2
	mpm.gravity = Vector3(0.0, -0.5, 0.0)
	mpm.scale_min = 2.6
	mpm.scale_max = 5.4
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(0.94, 0.97, 1.0, 0.0), Color(0.94, 0.97, 1.0, 0.36), Color(0.94, 0.97, 1.0, 0.0)])
	var gt := GradientTexture1D.new(); gt.gradient = g
	mpm.color_ramp = gt
	mist.process_material = mpm

	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var d := Vector2((x - 31.5) / 31.5, (y - 31.5) / 31.5).length()
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 1.8)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var qm := QuadMesh.new(); qm.size = Vector2(2.6, 2.6)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_texture = ImageTexture.create_from_image(img)
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.vertex_color_use_as_albedo = true
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = qmat
	mist.draw_pass_1 = qm
	add_child(mist)

# ---------------------------------------------------------------------------
# Natural Alpha-Cutout Broadleaf Trees, Alpine Pines, Shrubs & Jagged Rocks
# ---------------------------------------------------------------------------
func _make_broadleaf_tree(scale_f: float, light_variant: bool) -> Node3D:
	var root_n := Node3D.new()
	var trunk_h := _rng.randf_range(3.6, 4.8)
	var trunk := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14; cm.bottom_radius = 0.28; cm.height = trunk_h; cm.radial_segments = 7
	trunk.mesh = cm
	trunk.position = Vector3(0.0, trunk_h * 0.5, 0.0)
	trunk.material_override = _trunk_mat
	root_n.add_child(trunk)

	# 2 visible angled branches
	for bi in range(2):
		var br := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.06; bm.bottom_radius = 0.12; bm.height = 2.0; bm.radial_segments = 6
		br.mesh = bm
		br.position = Vector3(-0.6 if bi == 0 else 0.55, trunk_h - 0.5, 0.18 if bi == 0 else -0.15)
		br.rotation_degrees = Vector3(12 if bi == 0 else -14, 0, 34 if bi == 0 else -30)
		br.material_override = _trunk_mat
		root_n.add_child(br)

	var mat := _leaf_light_mat if light_variant else _leaf_mat
	var qm := QuadMesh.new()
	qm.size = Vector2(3.6, 3.2)
	for ci in range(11):
		var card := MeshInstance3D.new()
		card.mesh = qm
		var ang := float(ci) * 1.15 + _rng.randf_range(-0.25, 0.25)
		var rad := _rng.randf_range(0.25, 1.55)
		card.position = Vector3(cos(ang) * rad, trunk_h + _rng.randf_range(-0.2, 2.05), sin(ang) * rad)
		card.rotation_degrees = Vector3(_rng.randf_range(-24, 24), _rng.randf_range(0, 180), _rng.randf_range(-18, 18))
		card.scale = Vector3.ONE * _rng.randf_range(0.85, 1.25)
		card.material_override = mat
		root_n.add_child(card)

	root_n.scale = Vector3.ONE * scale_f
	return root_n

func _make_pine_tree(scale_f: float) -> Node3D:
	var root_n := Node3D.new()
	var h := _rng.randf_range(7.2, 9.8)
	var trunk := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.08; cm.bottom_radius = 0.24; cm.height = h * 0.72; cm.radial_segments = 6
	trunk.mesh = cm
	trunk.position = Vector3(0.0, h * 0.36, 0.0)
	trunk.material_override = _trunk_mat
	root_n.add_child(trunk)

	for ti in range(7):
		var t := float(ti) / 6.0
		var y := lerpf(1.9, h - 0.6, t)
		var w := lerpf(4.4, 1.35, t)
		var card_mesh := QuadMesh.new()
		card_mesh.size = Vector2(w, lerpf(2.9, 1.9, t))
		for ai in range(3):
			var card := MeshInstance3D.new()
			card.mesh = card_mesh
			card.position = Vector3(0.0, y, 0.0)
			card.rotation_degrees = Vector3(_rng.randf_range(-8, 8), float(ai) * 60.0 + _rng.randf_range(-10, 10), _rng.randf_range(-6, 6))
			card.material_override = _pine_mat
			root_n.add_child(card)
	root_n.scale = Vector3.ONE * scale_f
	return root_n

func _make_jagged_rock(rad: float, dark: bool) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 1.45
	sm.radial_segments = 8
	sm.rings = 5
	var mdt := MeshDataTool.new()
	var arr := ArrayMesh.new()
	arr.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sm.surface_get_arrays(0))
	mdt.create_from_surface(arr, 0)
	for vi in range(mdt.get_vertex_count()):
		var v := mdt.get_vertex(vi)
		var j := 1.0 + sin(v.x * 4.5 + float(vi)) * 0.18 + cos(v.z * 5.2 - v.y * 3.1) * 0.16
		v.x *= j; v.y *= j * 0.78; v.z *= j
		mdt.set_vertex(vi, v)
	arr.clear_surfaces()
	mdt.commit_to_surface(arr)
	var st := SurfaceTool.new()
	st.create_from(arr, 0)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _rock_dark_mat if dark else _rock_mat
	return mi

func _spawn_cosmo_tree(preset_path: String, seed_val: int, pos: Vector3, scale_f: float) -> void:
	if not ClassDB.class_exists("CosmoTreeGen") and not ResourceLoader.exists("res://addons/cosmo_tree_gen/core/cosmo_tree_gen.gd"):
		return
	var preset: Resource = load(preset_path)
	if preset == null:
		return
	var tree_script: GDScript = load("res://addons/cosmo_tree_gen/core/cosmo_tree_gen.gd") as GDScript
	var t := tree_script.new() as Node3D
	t.set("auto_generate", false)
	t.set("noise_seed", seed_val)
	t.position = pos
	t.rotation.y = _rng.randf_range(0.0, TAU)
	t.scale = Vector3.ONE * scale_f
	add_child(t)
	if t.has_method("apply_preset"):
		t.call("apply_preset", preset)
	if t.has_method("generate"):
		t.call("generate")

func _setup_foliage_and_rocks() -> void:
	# Real CosmoTreeGen broadleaf framing trees (ash.tres)
	var broadleaf_coords := [
		Vector3(-9.8, 0.0, -7.5),   # Lush tree screening waterfall base on left
		Vector3(-12.5, 0.0, -10.0),
		Vector3(-11.2, 0.0, 21.0),  # Foreground left framing edge
		Vector3(6.8, 0.0, 9.5),     # Mid-right grove
		Vector3(10.5, 0.0, 5.5),
		Vector3(12.2, 0.0, -2.5),
		Vector3(8.8, 0.0, -6.5),
		Vector3(14.5, 0.0, 14.0),
		Vector3(11.5, 0.0, 25.0),
	]
	for i in range(broadleaf_coords.size()):
		var bc: Vector3 = broadleaf_coords[i]
		var pos := Vector3(bc.x, _height_at(bc.x, bc.z) - 0.15, bc.z)
		_spawn_cosmo_tree("res://addons/cosmo_tree_gen/presets/ash.tres", 100 + i * 17, pos, _rng.randf_range(0.95, 1.35))

	# Real CosmoTreeGen conifers (spruce.tres + pine.tres) at valley neck & mountain base
	var pine_coords := [
		Vector3(-18.5, 0.0, -1.5), Vector3(-21.0, 0.0, -16.0),
		Vector3(16.0, 0.0, -14.0), Vector3(19.5, 0.0, -18.5), Vector3(12.5, 0.0, -23.0),
		Vector3(5.0, 0.0, -28.0),  Vector3(8.8, 0.0, -30.0),  Vector3(2.5, 0.0, -31.5),
		Vector3(22.0, 0.0, -4.0),  Vector3(24.5, 0.0, -10.0), Vector3(26.0, 0.0, 4.0),
		Vector3(18.0, 0.0, 8.0),   Vector3(-7.0, 0.0, -22.0), Vector3(-4.2, 0.0, -27.5),
	]
	for i in range(pine_coords.size()):
		var pc: Vector3 = pine_coords[i]
		var pos := Vector3(pc.x, _height_at(pc.x, pc.z) - 0.2, pc.z)
		var preset_p := "res://addons/cosmo_tree_gen/extra/extra_presets/spruce.tres" if (i % 3 != 0) else "res://addons/cosmo_tree_gen/extra/extra_presets/pine.tres"
		var sc := _rng.randf_range(0.95, 1.45) if (i % 3 != 0) else _rng.randf_range(1.45, 2.05)
		_spawn_cosmo_tree(preset_p, 400 + i * 23, pos, sc)

	# Real CosmoTreeGen bushes (bush.tres) along both alpine slopes
	for bi in range(18):
		var side := -1.0 if _rng.randf() < 0.56 else 1.0
		var bz := _rng.randf_range(-16.0, 29.0)
		var bx := _river_center_x(bz) + side * _rng.randf_range(4.2, 14.5)
		var by := _height_at(bx, bz) - 0.08
		_spawn_cosmo_tree("res://addons/cosmo_tree_gen/presets/bush.tres", 800 + bi * 11, Vector3(bx, by, bz), _rng.randf_range(0.85, 1.35))

	# Fine foreground grass tufts
	var grass_qm := QuadMesh.new(); grass_qm.size = Vector2(1.05, 0.85)
	for _gi in range(65):
		var gz := _rng.randf_range(4.0, 32.0)
		var gx := _river_center_x(gz) + (-1.0 if _rng.randf() < 0.65 else 1.0) * _rng.randf_range(3.6, 12.5)
		var gy := _height_at(gx, gz)
		for ci in range(2):
			var gc := MeshInstance3D.new()
			gc.mesh = grass_qm
			gc.position = Vector3(gx, gy + 0.34, gz)
			gc.rotation_degrees = Vector3(0.0, float(ci) * 75.0 + _rng.randf_range(-20, 20), 0.0)
			gc.scale = Vector3.ONE * _rng.randf_range(0.8, 1.35)
			gc.material_override = _grass_mat
			add_child(gc)

	# Jagged boulders lining both rocky riverbanks & poking out of the stream!
	for ri in range(44):
		var rz := _rng.randf_range(-24.0, 32.0)
		var rx_c := _river_center_x(rz)
		var in_stream := (ri % 5 == 0)
		var rx := rx_c + (_rng.randf_range(-2.2, 2.2) if in_stream else (1.0 if ri % 2 == 0 else -1.0) * _rng.randf_range(2.6, 6.2))
		var rrad := _rng.randf_range(0.38, 0.72) if in_stream else _rng.randf_range(0.65, 1.65)
		var rock := _make_jagged_rock(rrad, (ri % 3 == 0))
		rock.position = Vector3(rx, _height_at(rx, rz) + (0.05 if not in_stream else 0.32), rz)
		rock.scale = Vector3(_rng.randf_range(0.9, 1.5), _rng.randf_range(0.55, 0.95), _rng.randf_range(0.9, 1.4))
		rock.rotation_degrees = Vector3(_rng.randf_range(-12, 12), _rng.randf_range(0, 360), _rng.randf_range(-12, 12))
		add_child(rock)
