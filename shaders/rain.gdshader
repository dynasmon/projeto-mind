shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add, skip_vertex_transform;
// Chuva 100% na GPU: um MultiMesh de tiras que se repetem numa caixa ao redor da camera.
uniform sampler2D tex : filter_linear_mipmap;
uniform vec3 box = vec3(22.0, 14.0, 22.0);
uniform vec3 vel = vec3(1.6, -15.5, 0.9);
uniform vec2 size = vec2(0.010, 0.62);
uniform vec4 color : source_color = vec4(0.62, 0.72, 0.92, 1.0);
global uniform float g_rain;
global uniform float g_flash;
varying float a;
void vertex() {
	vec3 rnd = INSTANCE_CUSTOM.xyz;
	float sp = mix(0.8, 1.25, INSTANCE_CUSTOM.w);
	vec3 cam = CAMERA_POSITION_WORLD + CAMERA_DIRECTION_WORLD * 5.0;
	vec3 p = rnd * box + vel * sp * TIME;
	p = mod(p - cam + box * 0.5, box) - box * 0.5 + cam;
	vec3 dir = normalize(vel);
	vec3 view = normalize(p - CAMERA_POSITION_WORLD);
	vec3 side = normalize(cross(dir, view));
	float d = distance(p, CAMERA_POSITION_WORLD);
	vec3 w = p + side * VERTEX.x * size.x * (1.0 + d * 0.09) + dir * VERTEX.y * size.y * sp;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	a = step(INSTANCE_CUSTOM.w, g_rain) * smoothstep(0.5, 2.2, d) * smoothstep(box.x * 0.55, box.x * 0.30, d) * step(0.02, w.y);
}
void fragment() {
	ALBEDO = color.rgb * (0.16 + 1.2 * g_flash);
	ALPHA = texture(tex, UV).a * a * 0.55;
}
