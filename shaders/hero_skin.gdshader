shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, sss_mode_skin;
// Pele: dispersao subsuperficial, poros e brilho molhado.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sss : hint_range(0.0, 1.0) = 0.30;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.8;
global uniform float g_wetness;
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 flash_color : source_color = vec4(1.0);
void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb * tint.rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = a * mix(1.0, 0.90, g_wetness);
	ROUGHNESS = mix(orm.g, orm.g * 0.62, g_wetness);
	SPECULAR = 0.42;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	SSS_STRENGTH = sss;
	RIM = 0.12; RIM_TINT = 0.7;
	EMISSION = flash_color.rgb * flash * 1.6;
}
