shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Tracante: quad esticado entre dois pontos, sempre de frente para a camera.
uniform float energy = 5.0;
instance uniform vec4 tint : source_color = vec4(1.0, 0.89, 0.63, 1.0);
instance uniform vec3 p0;
instance uniform vec3 p1;
instance uniform float width = 0.02;
instance uniform float life = 1.0;
void vertex() {
	vec3 d = p1 - p0;
	vec3 w = p0 + d * (VERTEX.y + 0.5);
	vec3 side = normalize(cross(normalize(d + vec3(1e-5)), CAMERA_POSITION_WORLD - w));
	float px = distance(CAMERA_POSITION_WORLD, w) * 0.0012;
	w += side * VERTEX.x * 2.0 * max(width, px);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
}
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float core = exp(-x * x * 9.0);
	float along = smoothstep(0.0, 0.25, UV.y) * mix(0.35, 1.0, 1.0 - UV.y);
	ALBEDO = mix(tint.rgb, vec3(1.0), core * 0.6) * energy;
	ALPHA = core * life * along;
}
