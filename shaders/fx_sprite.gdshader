shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Sprite de efeito: de frente para a camera ou deitado no chao, com giro e escala por instancia.
uniform sampler2D tex : filter_linear_mipmap;
uniform float energy = 3.0;
uniform float soft_push = 0.25;        // puxa para a camera e evita corte na geometria
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float rough : hint_range(0.0, 1.0) = 0.0;   // aneis: 1 rasga o circulo em arcos, como onda de choque
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float life = 1.0;
instance uniform float spin = 0.0;
instance uniform float flat_on_ground = 0.0;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	vec2 q = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * VERTEX.xy * s;
	vec3 w;
	if (flat_on_ground > 0.5) { w = o + vec3(q.x, 0.0, q.y); }
	else {
		vec3 to = CAMERA_POSITION_WORLD - o;
		vec3 f = to / max(length(to), 1e-3);
		vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), f));
		w = o + r * q.x + cross(f, r) * q.y + f * soft_push;
	}
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
}
void fragment() {
	float a = texture(tex, UV).a;
	if (rough > 0.0) {
		float ang = atan(UV.y - 0.5, UV.x - 0.5) / TAU;
		float n = textureLod(noise_tex, vec2(ang * 2.0 + spin, 0.2 + life * 0.18), 0.0).r * 0.65 + textureLod(noise_tex, vec2(ang * 7.0 - spin, 0.6 - life * 0.3), 0.0).a * 0.35;
		a *= mix(1.0, smoothstep(0.40, 0.66, n) * 1.5, rough);
	}
	ALBEDO = mix(tint.rgb, vec3(1.0), smoothstep(0.55, 1.0, a) * 0.8) * energy;
	ALPHA = clamp(a, 0.0, 1.0) * life * tint.a;
}
