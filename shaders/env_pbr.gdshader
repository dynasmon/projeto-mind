shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Superficies do cenario: PBR + variacao macro + sujeira + agua escorrendo.
group_uniforms Texturas;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
group_uniforms Ajustes;
uniform vec4 tint : source_color = vec4(1.0);
uniform float desaturate : hint_range(0.0, 1.0) = 0.0;
uniform vec2 uv_scale = vec2(1.0);
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float rough_mul : hint_range(0.0, 2.0) = 1.0;
uniform float metal_mul : hint_range(0.0, 1.0) = 1.0;
uniform float vertex_ao : hint_range(0.0, 1.0) = 0.0;
uniform float edge_wear : hint_range(0.0, 1.0) = 0.0;
uniform float grime : hint_range(0.0, 1.0) = 0.4;
uniform float porosity : hint_range(0.0, 1.0) = 0.45;
uniform float wet_rough : hint_range(0.0, 1.0) = 0.22;

global uniform float g_wetness;
global uniform float g_flash;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 a = texture(albedo_tex, uv).rgb;
	vec3 arm = texture(arm_tex, uv).rgb;
	a = mix(a, vec3(dot(a, vec3(0.299, 0.587, 0.114))), desaturate) * tint.rgb;
	float side = wpos.x + wpos.z;
	vec4 macro = texture(noise_tex, vec2(side, wpos.y) * 0.035 + wpos.z * 0.013);
	float streak = texture(noise_tex, vec2(side * 0.42, wpos.y * 0.028)).a;
	float vert = 1.0 - abs(wnrm.y);
	a *= mix(1.0, mix(0.62, 1.22, macro.r), 0.7);
	a *= 1.0 - grime * vert * smoothstep(0.42, 0.85, streak) * 0.65;
	a *= 1.0 - grime * 0.55 * smoothstep(1.6, 0.0, wpos.y + macro.g * 0.8);
	float ao = mix(1.0, COLOR.g, vertex_ao);
	a = mix(a, a * 1.7 + 0.03, clamp(COLOR.r, 0.0, 1.0) * edge_wear);
	float wet = g_wetness * clamp(max(wnrm.y, 0.0) + vert * (0.35 + 0.85 * smoothstep(0.35, 0.75, streak)), 0.0, 1.0);
	ALBEDO = a * mix(1.0, 1.0 - porosity, wet) * mix(1.0, ao, 0.45);
	METALLIC = arm.b * metal_mul;
	float r = clamp(arm.g * rough_mul, 0.04, 1.0);
	ROUGHNESS = mix(r, min(r, wet_rough + r * 0.25), wet);
	SPECULAR = mix(0.45, 0.6, wet);
	AO = arm.r * ao;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength * mix(1.0, 0.8, wet);
}
