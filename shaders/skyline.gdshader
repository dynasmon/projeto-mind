shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Predios distantes: caixas simples com janelas procedurais em espaco de mundo.
uniform vec4 base : source_color = vec4(0.030, 0.033, 0.045, 1.0);
uniform vec4 warm : source_color = vec4(1.0, 0.62, 0.30, 1.0);
uniform vec4 cold : source_color = vec4(0.55, 0.70, 1.0, 1.0);
uniform float energy = 1.6;
uniform float lit : hint_range(0.0, 1.0) = 0.16;
varying vec3 wp; varying vec3 wn;
float h(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	ALBEDO = base.rgb; ROUGHNESS = 1.0;
	if (abs(wn.y) < 0.25 && wp.y > 2.0) {
		float u = abs(wn.x) > abs(wn.z) ? wp.z : wp.x;
		vec2 g = vec2(u / 1.9, wp.y / 3.1); vec2 id = floor(g); vec2 f = fract(g);
		float side = floor((abs(wn.x) > abs(wn.z) ? wp.x : wp.z) * 0.35);
		float r = h(vec3(id, side));
		vec2 fw = fwidth(g);
		float w = smoothstep(0.28 - fw.x, 0.28 + fw.x, f.x) * smoothstep(0.72 + fw.x, 0.72 - fw.x, f.x) * smoothstep(0.25 - fw.y, 0.25 + fw.y, f.y) * smoothstep(0.78 + fw.y, 0.78 - fw.y, f.y);
		float on = step(1.0 - lit, r);
		vec3 c = mix(warm.rgb, cold.rgb, step(0.8, h(vec3(id.yx, side + 3.0)))) * (0.35 + 0.65 * h(vec3(id, side + 9.0)));
		EMISSION = c * w * on * energy + base.rgb * w * 0.5;
	}
}
