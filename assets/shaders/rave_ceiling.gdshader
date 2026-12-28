shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D vortex_tex : source_color, filter_linear_mipmap;
uniform float speed : hint_range(0.2, 4.0) = 0.85;
uniform float brightness : hint_range(0.5, 4.0) = 1.65;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float t = TIME * speed;
	float r = length(uv);
	float ang = atan(uv.y, uv.x);

	// Slow hypnotic vortex rotation + subtle pulse matching the reference warehouse ceiling
	float twist = ang + t * 0.42 + sin(r * 10.0 - t * 2.2) * 0.25;
	vec2 ruv = vec2(cos(twist), sin(twist)) * r + vec2(0.5);
	vec3 tex_col = texture(vortex_tex, clamp(ruv, vec2(0.0), vec2(1.0))).rgb;

	// Electric cyan-blue + warm amber energy ring overlay
	float ring = smoothstep(0.45, 0.96, sin(r * 22.0 - t * 3.8) * 0.5 + 0.5);
	vec3 arc_col = mix(vec3(0.10, 0.78, 1.0), vec3(1.0, 0.58, 0.16), sin(ang * 3.0 + t * 1.4) * 0.5 + 0.5);
	float beat = 0.84 + 0.16 * sin(t * 6.28318 * 1.15);

	// Subtle LED truss-panel grid
	vec2 g = abs(fract(UV * vec2(20.0, 32.0)) - 0.5);
	float grid = smoothstep(0.44, 0.49, max(g.x, g.y));

	vec3 final_col = (tex_col * 1.15 + arc_col * ring * 0.42) * beat * brightness;
	final_col *= (1.0 - grid * 0.35);

	ALBEDO = final_col;
	EMISSION = final_col;
}
