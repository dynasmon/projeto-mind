shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add, skip_vertex_transform;
// Respingos no chao, tambem 100% na GPU.
uniform float area = 15.0;
uniform float life = 0.34;
uniform vec4 color : source_color = vec4(0.66, 0.76, 0.95, 1.0);
global uniform float g_rain;
varying float k; varying float vis; varying flat float kind;
float h(float n) { return fract(sin(n * 91.345) * 47453.5453); }
void vertex() {
	float id = float(INSTANCE_ID) + INSTANCE_CUSTOM.x * 31.0;
	float t = TIME / life + INSTANCE_CUSTOM.y;
	float cyc = floor(t); k = fract(t);
	vec3 cam = CAMERA_POSITION_WORLD + CAMERA_DIRECTION_WORLD * vec3(6.0, 0.0, 6.0);
	vec2 p = (vec2(h(id + cyc * 1.31), h(id * 1.7 + cyc * 2.17)) - 0.5) * 2.0 * area + cam.xz;
	float y = abs(p.x) > 13.0 ? 0.175 : 0.015;
	kind = mod(id, 2.0);
	vec3 c = vec3(p.x, y, p.y), w;
	float s = mix(0.05, 0.12, h(id + 5.0));
	if (kind < 0.5) { w = c + vec3(VERTEX.x, 0.0, VERTEX.y) * s * (0.4 + 1.5 * k); }
	else { vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - c)); w = c + r * VERTEX.x * s * (0.45 + 0.5 * k) + vec3(0.0, (VERTEX.y + 0.5) * s * (1.5 * sin(k * PI) + 0.05), 0.0); }
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	vis = step(INSTANCE_CUSTOM.z, g_rain) * smoothstep(area * 1.1, area * 0.5, distance(c, CAMERA_POSITION_WORLD)) * step(-17.8, p.y);
}
void fragment() {
	float a;
	if (kind < 0.5) { float r = length(UV - 0.5) * 2.0; a = smoothstep(0.16, 0.0, abs(r - 0.82)) * (1.0 - k); }
	else { vec2 q = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y); a = smoothstep(0.30, 0.0, abs(abs(q.x) - q.y * 0.75)) * (1.0 - q.y) * (1.0 - k) * 0.9; }
	ALBEDO = color.rgb * 0.30;
	ALPHA = a * vis;
}
