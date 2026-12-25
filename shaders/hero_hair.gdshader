shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
// Cabelo em cartoes: recorte alfa com cobertura, brilho anisotropico ao longo dos fios.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 tex_size = vec2(2048.0);
uniform float scissor : hint_range(0.0, 1.0) = 0.38;
uniform float roughness_base : hint_range(0.0, 1.0) = 0.42;
uniform float aniso : hint_range(-1.0, 1.0) = 0.75;
global uniform float g_wetness;
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 flash_color : source_color = vec4(1.0);
void fragment() {
	vec4 t = texture(albedo_tex, UV);
	ALBEDO = t.rgb * tint.rgb * mix(1.0, 0.8, g_wetness);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = scissor;
	ALPHA_ANTIALIASING_EDGE = 0.32;
	ALPHA_TEXTURE_COORDINATE = UV * tex_size;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = mix(roughness_base, roughness_base * 0.84, g_wetness);
	SPECULAR = 0.26;
	ANISOTROPY = aniso;
	ANISOTROPY_FLOW = vec2(0.5, 1.0);
	BACKLIGHT = vec3(0.05, 0.035, 0.03);
	EMISSION = flash_color.rgb * flash;
}
