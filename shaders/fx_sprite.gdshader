shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Sprite de efeito: de frente para a camera ou deitado no chao, com giro e escala por instancia.
uniform sampler2D tex : filter_linear_mipmap;
uniform float energy = 3.0;
uniform float soft_push = 0.25;        // puxa para a camera e evita corte na geometria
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
	ALBEDO = mix(tint.rgb, vec3(1.0), smoothstep(0.55, 1.0, a) * 0.8) * energy;
	ALPHA = clamp(a, 0.0, 1.0) * life * tint.a;
}
