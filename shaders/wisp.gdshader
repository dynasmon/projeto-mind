shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// Particula de chama ou fumaca corroida por ruido. COLOR.rgb cor, COLOR.a idade invertida (1 nasce, 0 some).
// dark = quanto encobre o fundo: 0 chama pura, 1 fumaca negra com borda acesa.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float energy = 3.0;
uniform float dark : hint_range(0.0, 1.0) = 0.0;
uniform float soft = 0.5;
varying float sd;
void vertex() {
	sd = float(INSTANCE_ID) * 0.6180339;
	mat4 b = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float a = INSTANCE_CUSTOM.x, c = cos(a), s = sin(a);
	b = b * mat4(vec4(c, s, 0.0, 0.0), vec4(-s, c, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * b * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	// contorno torcido e rasgado pelo ruido: fumaca, nunca uma bolha
	vec2 w = vec2(texture(noise_tex, UV * 0.70 + vec2(sd, sd * 1.7) + vec2(0.0, TIME * 0.08)).r, texture(noise_tex, UV * 0.70 + vec2(sd * 2.9, -sd) + vec2(TIME * 0.05, 0.0)).g) - 0.48;
	vec2 p = (UV - 0.5) * 2.0;
	float quad = smoothstep(1.0, 0.70, max(abs(p.x), abs(p.y)));      // a torcao nao pode mostrar o recorte do quadrado
	float r = length(p + w * 1.7);
	float n = texture(noise_tex, UV * 0.55 + vec2(sd, sd * 1.7) + vec2(0.0, TIME * 0.10)).r * 0.62 + texture(noise_tex, UV * 1.35 + vec2(sd * 2.3, sd) + vec2(0.0, TIME * 0.22)).a * 0.38;
	float age = 1.0 - COLOR.a;
	float body = (smoothstep(1.05, 0.10, r) * 1.20 - (1.0 - n) * (0.62 + age * 1.15)) * quad;
	float a = smoothstep(0.0, mix(0.28, 0.50, dark), body);
	float edge = smoothstep(0.0, 0.10, body) * smoothstep(0.34, 0.10, body);
	float z = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, z) * 2.0 - 1.0, 1.0);
#else
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
#endif
	float near = clamp((VERTEX.z - v.z / v.w) / soft, 0.0, 1.0);
	a *= near; edge *= near;
	// cristas do ruido viram filetes: sem elas o miolo da chama e' uma mancha chapada
	float rn = texture(noise_tex, UV * 0.80 + vec2(sd * 3.1, sd * 0.4) + vec2(0.0, TIME * 0.26)).r;
	float vein = pow(1.0 - abs(rn * 2.0 - 1.0), 5.0);
	float heat = clamp(body * 1.6, 0.0, 1.0) * (1.0 - age) * vein;
	vec3 fire = mix(COLOR.rgb, vec3(1.0), heat * 0.55) * (a * (1.0 - dark) * (0.09 + 0.80 * vein) + edge * mix(0.30, 0.12 + 2.1 * vein * vein, dark)) * energy * mix(1.0, COLOR.a, 0.5);
	ALBEDO = fire;
	ALPHA = a * dark * 0.92;
}
