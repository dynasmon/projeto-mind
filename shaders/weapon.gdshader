shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Armas em 1 draw call. Cor de vertice: R desgaste, G oclusao, B livre, UV2.x id do material (paleta).
uniform vec4 pal_color[16] : source_color;
uniform vec4 pal_mr[16]; // x metal, y rugosidade, z escala do detalhe, w emissao
uniform sampler2D runes_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 rune_color : source_color = vec4(1.0, 0.06, 0.10, 1.0);
instance uniform float charge : hint_range(0.0, 1.0) = 0.15;
instance uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
global uniform float g_wetness;
varying flat int vid;
varying vec3 opos;
void vertex() { vid = int(UV2.x * 16.0); opos = VERTEX; }
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void fragment() {
	vec4 c = pal_color[vid]; vec4 k = pal_mr[vid];
	if (dissolve > 0.001) {
		float n = hash(floor(opos * 95.0)); float th = dissolve * 1.12;
		if (n < th - 0.06) { discard; }
		EMISSION += rune_color.rgb * smoothstep(0.10, 0.0, abs(n - th)) * 6.0;
	}
	vec3 d = texture(detail_orm, UV * 6.0).rgb;
	float wear = clamp(COLOR.r * 1.4 - 0.12 + (d.g - 0.5) * 0.25, 0.0, 1.0);
	float metal = k.x;
	vec3 a = mix(c.rgb, mix(c.rgb * 1.9 + 0.10, vec3(0.78, 0.76, 0.74), 0.55 * metal), wear * mix(0.35, 0.85, metal));
	a *= mix(0.82, 1.0, d.r);
	ALBEDO = a * mix(0.45, 1.0, COLOR.g);
	METALLIC = metal;
	ROUGHNESS = clamp(k.y + (d.g - 0.5) * 0.30 - wear * 0.10 - g_wetness * 0.06, 0.06, 1.0);
	SPECULAR = 0.5;
	AO = COLOR.g; AO_LIGHT_AFFECT = 0.4;
	NORMAL_MAP = texture(detail_normal, UV * 6.0).rgb;
	NORMAL_MAP_DEPTH = k.z;
	if (vid == 6) {
		vec2 r = texture(runes_tex, UV).rg;
		float pulse = 0.75 + 0.25 * sin(TIME * 2.6 - UV.x * 9.0);
		EMISSION += rune_color.rgb * (r.r * (0.9 + 9.0 * charge) + r.g * (0.12 + 2.4 * charge)) * pulse;
		ALBEDO *= mix(1.0, 0.3, r.r);
	} else if (vid == 5) {
		float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		EMISSION += rune_color.rgb * (0.5 + f * 1.6 + 4.0 * charge);
	}
}
