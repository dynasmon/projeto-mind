shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
// Raio: fita de 40 segmentos entre dois pontos, quebrada por ruido que salta a 24 quadros por segundo.
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float energy = 6.0;
instance uniform vec4 tint : source_color, instance_index(0) = vec4(0.7, 0.5, 1.0, 1.0);
instance uniform vec3 p0 : instance_index(1);
instance uniform vec3 p1 : instance_index(2);
instance uniform float width : instance_index(3) = 0.10;
instance uniform float life : instance_index(4) = 1.0;
instance uniform float seed : instance_index(5) = 0.0;
instance uniform float pure : hint_range(0.0, 1.0), instance_index(7) = 0.0;       // 1: sem miolo branco (cortes do Requiem)
instance uniform float jag : instance_index(6) = 0.16;        // desvio em fracao do comprimento
vec3 bend(float t, float len, float s) {
	float a = textureLod(noise_tex, vec2(t * 0.55 * max(len * 0.25, 1.0) + s * 0.73, s * 0.37), 0.0).r - 0.5;
	float b = textureLod(noise_tex, vec2(t * 0.55 * max(len * 0.25, 1.0) + s * 0.31, s * 0.91 + 0.5), 0.0).g - 0.5;
	float c = textureLod(noise_tex, vec2(t * 2.6 * max(len * 0.25, 1.0) + s, s * 0.17), 0.0).a - 0.5;
	float d = textureLod(noise_tex, vec2(t * 2.6 * max(len * 0.25, 1.0) - s, s * 0.57), 0.0).b - 0.5;
	return vec3(a * 1.6 + c * 0.55, b * 1.6 + d * 0.55, 0.0);
}
vec3 at(float t, vec3 u, vec3 w, float len, float s) {
	vec3 k = bend(t, len, s) * sin(clamp(t, 0.0, 1.0) * PI) * jag * min(len, 7.0);
	return mix(p0, p1, t) + u * k.x + w * k.y;
}
void vertex() {
	vec3 d = p1 - p0; float len = max(length(d), 0.001); vec3 f = d / len;
	vec3 u = normalize(cross(f, abs(f.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), w = cross(f, u);
	float s = floor(TIME * 24.0) * 0.137 + seed;
	float t = VERTEX.y;
	vec3 c = at(t, u, w, len, s), n = at(t + 0.012, u, w, len, s);
	vec3 side = normalize(cross(n - c + f * 1e-4, CAMERA_POSITION_WORLD - c));
	float px = distance(CAMERA_POSITION_WORLD, c) * 0.004;
	c += side * VERTEX.x * 2.0 * max(width, px) * (0.55 + 0.45 * sin(t * PI)) * 3.0;
	VERTEX = (VIEW_MATRIX * vec4(c, 1.0)).xyz;
}
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float core = smoothstep(0.17, 0.05, x), halo = exp(-x * x * 7.0) * 0.42;
	float fl = 0.7 + 0.3 * step(0.35, fract(sin(floor(TIME * 24.0) * 12.9898 + seed * 7.0) * 43758.5453));
	ALBEDO = mix(tint.rgb, vec3(1.0), core * 0.85 * (1.0 - pure)) * energy * mix(0.55, 1.6, core) * mix(1.0, 0.34, pure);
	ALPHA = clamp(core + halo, 0.0, 1.0) * life * fl;
}
