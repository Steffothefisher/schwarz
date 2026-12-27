shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform vec4 core_color : source_color = vec4(0.22, 0.72, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.75, 0.96, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 3.0) = 1.0;
uniform float soft_fade : hint_range(0.05, 2.0) = 0.55;
uniform float time_speed : hint_range(0.1, 8.0) = 2.6;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0,0,0));
	float n100 = hash31(i + vec3(1,0,0));
	float n010 = hash31(i + vec3(0,1,0));
	float n110 = hash31(i + vec3(1,1,0));
	float n001 = hash31(i + vec3(0,0,1));
	float n101 = hash31(i + vec3(1,0,1));
	float n011 = hash31(i + vec3(0,1,1));
	float n111 = hash31(i + vec3(1,1,1));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z
	);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise3(p);
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	// Soft depth-intersection fade against floor, walls & pillars (zero hard cutting line!)
	float scene_depth = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, scene_depth);
	vec4 view_p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_p.xyz /= view_p.w;
	float dist_diff = max(0.0, (-view_p.z) - (-VERTEX.z));
	float intersect_fade = clamp(dist_diff / soft_fade, 0.0, 1.0);
	// Bright electric seam right where the dome touches the floor/walls!
	float seam_glow = (1.0 - intersect_fade) * exp(-dist_diff * 5.0);

	// True 3D animated lightning veins in local object direction (no flat billboard!)
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.1);

	float t = TIME * time_speed;
	vec3 wp = normalize(MODEL_NORMAL_MATRIX * NORMAL) * 3.4;
	float n1 = fbm(wp + vec3(t * 0.7, -t * 0.5, t * 0.4));
	float n2 = fbm(wp * 1.4 - vec3(t * 0.6, t * 0.8, -t * 0.3));
	// Ridged lightning arcs!
	float arc1 = pow(clamp(1.0 - abs(n1 - 0.5) * 4.2, 0.0, 1.0), 3.0);
	float arc2 = pow(clamp(1.0 - abs(n2 - 0.5) * 4.8, 0.0, 1.0), 3.5);
	float bolts = clamp(arc1 + arc2 * 0.9, 0.0, 1.0);

	float shell = fresnel * 0.85 + bolts * 1.15 + seam_glow * 1.4;
	vec3 col = mix(core_color.rgb, edge_color.rgb, clamp(fresnel * 0.7 + bolts * 0.8 + seam_glow, 0.0, 1.0));
	ALBEDO = col * shell * intensity * 1.8;
	ALPHA = clamp(shell * intensity * mix(0.35, 1.0, intersect_fade + seam_glow), 0.0, 1.0);
}
