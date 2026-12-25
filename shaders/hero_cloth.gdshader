shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Tecido/couro do protagonista: PBR + umidade da chuva + leve luz de contorno.

group_uniforms Texturas;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
group_uniforms Ajustes;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 lining : source_color = vec4(0.25, 0.02, 0.03, 1.0);
uniform bool use_lining = false;
uniform float uv_scale = 1.0;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float roughness_mul : hint_range(0.0, 2.0) = 1.0;
uniform float specular : hint_range(0.0, 1.0) = 0.5;
uniform float metallic_mul : hint_range(0.0, 1.0) = 1.0;
uniform float absorb : hint_range(0.0, 1.0) = 0.35;
uniform float wet_rough : hint_range(0.0, 1.0) = 0.42;
uniform float backlight_amount : hint_range(0.0, 1.0) = 0.0;
uniform float rim_amount : hint_range(0.0, 1.0) = 0.15;

global uniform float g_wetness;
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 flash_color : source_color = vec4(1.0);

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 a = texture(albedo_tex, uv).rgb * tint.rgb;
	vec3 orm = texture(orm_tex, uv).rgb;
	if (use_lining && !FRONT_FACING) { a = lining.rgb * (0.55 + 0.45 * orm.r); }
	float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5, 0.0, 1.0);
	float wet = g_wetness * mix(0.55, 1.0, up);
	ALBEDO = a * mix(1.0, 1.0 - absorb, wet);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = clamp(mix(orm.g * roughness_mul, min(orm.g * roughness_mul, wet_rough + (orm.g - 0.5) * 0.35), wet), 0.05, 1.0);
	METALLIC = orm.b * metallic_mul;
	SPECULAR = specular;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	RIM = rim_amount;
	RIM_TINT = 0.6;
	BACKLIGHT = a * backlight_amount;
	EMISSION = flash_color.rgb * flash * 1.6;
}
