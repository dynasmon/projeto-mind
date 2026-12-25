shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled;
// Marca projetada no chao. mode: 0 rachaduras que esfriam, 1 sangue negro, 2 queimadura eletrica (Lichtenberg).
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
instance uniform vec4 tint : source_color, instance_index(0) = vec4(1.0, 0.4, 0.1, 1.0);
instance uniform float open : hint_range(0.0, 1.0), instance_index(1) = 1.0;
instance uniform float life : hint_range(0.0, 1.0), instance_index(2) = 1.0;
instance uniform float mode : instance_index(3) = 0.0;
instance uniform float seed : instance_index(4) = 0.0;
varying vec3 center;
varying float rad;
void vertex() { center = MODEL_MATRIX[3].xyz; rad = length(MODEL_MATRIX[0].xyz); }
vec2 h2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
float cracks(vec2 p) {     // borda entre celulas de Voronoi
	vec2 i = floor(p), f = fract(p); float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y)); vec2 o = g + h2(i + g + seed) - f; float d = dot(o, o);
		if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	return sqrt(b) - sqrt(a);
}
void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
#else
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
#endif
	vec3 w = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	vec3 face = normalize(cross(dFdx(w), dFdy(w)));       // so' pinta o que esta' deitado: pernas e paredes ficam de fora
	vec2 p = (w.xz - center.xz) / rad;
	float r = length(p);
	if (r > 1.0) { discard; }
	float up = (1.0 - smoothstep(0.18, 0.40, abs(w.y - center.y - 0.03))) * smoothstep(0.35, 0.65, abs(face.y));
	vec2 q = p * rad;
	float n = texture(noise_tex, q * 0.17 + seed * 0.37).r, m = texture(noise_tex, q * 0.55 + seed * 0.71).a;
	vec3 col = vec3(0.0); float dark = 0.0;
	if (mode < 0.5) {
		vec2 warp = q + (vec2(n, m) - 0.5) * 0.7;
		float c = min(cracks(warp * 0.95), cracks(warp * 2.1 + 7.0) + 0.12 + r * 0.25);
		float reach = smoothstep(open, open - 0.35, r + (n - 0.5) * 0.45);
		float crack = smoothstep(0.075, 0.0, c) * reach;
		float hot = pow(life, 2.2);
		dark = max(crack * 0.95, reach * 0.42 * smoothstep(1.0, 0.0, r) * (0.5 + n)) * smoothstep(0.0, 0.25, life);
		col = mix(tint.rgb, vec3(1.0, 0.95, 0.85), smoothstep(0.03, 0.0, c) * hot) * crack * hot * 7.0 + tint.rgb * exp(-c * 11.0) * reach * hot * 0.55;
	} else if (mode < 1.5) {
		float a = atan(p.x, p.y);
		float edge = 0.42 + 0.26 * texture(noise_tex, vec2(a / TAU * 1.7 + seed, seed * 0.3)).r + 0.34 * pow(texture(noise_tex, vec2(a / TAU * 4.0 + seed, 0.7)).a, 3.0);
		float body = smoothstep(edge * open + 0.03, edge * open - 0.05, r);
		float drops = smoothstep(0.80, 0.86, texture(noise_tex, q * 1.35 + seed).g) * smoothstep(1.0, 0.45, r) * open;
		dark = clamp(max(body, drops), 0.0, 1.0) * 0.90 * smoothstep(0.0, 0.5, life);
		col = tint.rgb * dark * (0.035 + 0.05 * m);
	} else {
		float a = atan(p.x, p.y); float d = 9.0;
		float z = (texture(noise_tex, vec2(r * 0.9 + seed, a * 0.11)).r - 0.5) * 1.7 + (texture(noise_tex, vec2(r * 2.6, a * 0.31 + seed)).a - 0.5) * 0.7;
		float k = abs(fract((a + z) / TAU * 9.0) - 0.5) / 9.0 * TAU * r, k2 = abs(fract((a - z * 1.4) / TAU * 21.0 + 0.3) - 0.5) / 21.0 * TAU * r + r * 0.012;
		d = min(k, k2);
		float reach = smoothstep(open, open - 0.25, r + (n - 0.5) * 0.35);
		float vein = smoothstep(0.022, 0.0, d) * reach;
		float hot = pow(life, 2.6) * (0.75 + 0.25 * sin(TIME * 41.0 + a * 3.0));
		dark = max(vein * 0.85, exp(-r * 3.2) * 0.75 * reach) * smoothstep(0.0, 0.3, life);
		col = mix(tint.rgb, vec3(1.0), 0.45) * vein * hot * 8.0 + tint.rgb * exp(-d * 30.0) * reach * hot * 0.7;
	}
	dark *= up; col *= up;
	ALBEDO = col;
	ALPHA = clamp(dark, 0.0, 1.0);
}
