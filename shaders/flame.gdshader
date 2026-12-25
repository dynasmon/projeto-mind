shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add, skip_vertex_transform;
// Chama procedural em um unico quad que gira no eixo Y para a camera.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 size = vec2(0.95, 1.35);
uniform float seed = 0.0;
uniform float energy = 2.6;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - o));
	vec3 w = o + r * VERTEX.x * size.x + vec3(0.0, (VERTEX.y + 0.5) * size.y, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
}
void fragment() {
	vec2 uv = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = TIME * 0.85 + seed * 7.3;
	float n1 = texture(noise_tex, vec2(uv.x * 0.55 + seed, uv.y * 0.42 - t * 0.55)).r;
	float n2 = texture(noise_tex, vec2(uv.x * 1.25 - seed, uv.y * 0.85 - t * 0.95)).g;
	float n = n1 * 0.62 + n2 * 0.38;
	float x = uv.x + (n - 0.5) * 0.42 * uv.y;
	float w = mix(0.40, 0.03, pow(uv.y, 0.72)) * smoothstep(-0.02, 0.10, uv.y);
	float body = 1.0 - smoothstep(w * 0.25, w + 0.05, abs(x));
	float f = body * smoothstep(uv.y * 0.95 - 0.10, uv.y * 0.95 + 0.30, n + 0.14);
	f *= smoothstep(1.0, 0.55, uv.y);
	vec3 c = mix(vec3(0.85, 0.10, 0.02), vec3(1.0, 0.44, 0.10), smoothstep(0.10, 0.55, f));
	c = mix(c, vec3(1.0, 0.86, 0.52), smoothstep(0.55, 1.0, f * (1.15 - uv.y * 0.6)));
	ALBEDO = c * energy * (0.4 + f);
	ALPHA = clamp(f * 1.2, 0.0, 1.0);
}
