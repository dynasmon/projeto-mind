shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Bonecos de treino: textura (estopa/madeira/pedra) ou paleta por vertice, clarao de impacto e dissolucao em brasas.
uniform bool use_palette = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 pal_color[16] : source_color;
uniform vec4 pal_mr[16];
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float absorb : hint_range(0.0, 1.0) = 0.4;
uniform vec4 ember : source_color = vec4(1.0, 0.24, 0.06, 1.0);
global uniform float g_wetness;
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 flash_color : source_color = vec4(1.0);
instance uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
instance uniform float eyes : hint_range(0.0, 1.0) = 0.35;
varying flat int vid;
varying vec3 op;
void vertex() { vid = int(UV2.x * 16.0); op = VERTEX; }
void fragment() {
	vec3 glow = vec3(0.0);
	if (dissolve > 0.001) {
		float n = texture(noise_tex, op.xy * 0.55 + op.z * 0.31).r * 0.72 + texture(noise_tex, op.zy * 1.9 + op.x).a * 0.28;
		n = clamp((n - 0.22) / 0.56, 0.0, 1.0) * 0.75 + (1.0 - clamp(op.y / 2.0, 0.0, 1.0)) * 0.25;
		float th = dissolve * 1.10 - 0.04;
		if (n < th) { discard; }
		glow = ember.rgb * smoothstep(0.09, 0.0, n - th) * 7.0 + ember.rgb * smoothstep(0.25, 0.0, n - th) * 0.6;
	}
	vec2 uv = UV * uv_scale;
	vec3 a; vec3 arm = vec3(1.0, 0.8, 0.0); float det = normal_strength;
	if (use_palette) {
		vec3 d = texture(arm_tex, UV * 5.0).rgb;
		a = pal_color[vid].rgb * mix(0.75, 1.15, d.g);
		float wear = clamp(COLOR.r * 1.3 - 0.15, 0.0, 1.0) * pal_mr[vid].x;
		a = mix(a, vec3(0.55, 0.52, 0.50), wear * 0.7);
		arm = vec3(1.0, clamp(pal_mr[vid].y + (d.g - 0.5) * 0.3, 0.05, 1.0), pal_mr[vid].x);
		NORMAL_MAP = texture(normal_tex, UV * 5.0).rgb; det *= pal_mr[vid].z;
		if (vid == 5) { glow += vec3(1.0, 0.10, 0.05) * (0.6 + 7.0 * eyes); }
	} else {
		a = texture(albedo_tex, uv).rgb * tint.rgb;
		arm = texture(arm_tex, uv).rgb;
		NORMAL_MAP = texture(normal_tex, uv).rgb;
	}
	float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5, 0.0, 1.0);
	float wet = g_wetness * mix(0.45, 1.0, up) * (1.0 - arm.b);
	ALBEDO = a * mix(1.0, 1.0 - absorb, wet) * mix(0.45, 1.0, COLOR.g);
	AO = arm.r * COLOR.g; AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = mix(arm.g, arm.g * 0.62, wet);
	METALLIC = arm.b;
	SPECULAR = 0.45;
	NORMAL_MAP_DEPTH = det;
	RIM = 0.10; RIM_TINT = 0.6;
	// o clarao do golpe acende as bordas e preserva o volume do boneco
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	EMISSION = glow + flash_color.rgb * flash * (0.32 + 1.9 * edge);
}
