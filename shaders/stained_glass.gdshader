shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
// Vitral retroiluminado: a cor sai do interior da catedral; o chumbo (alfa baixo) fica escuro e metalico.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float energy = 3.2;
uniform float flicker : hint_range(0.0, 1.0) = 0.14;
global uniform float g_flash;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 t = texture(tex, UV);
	float glass = smoothstep(0.25, 0.75, t.a);
	float n = texture(noise_tex, wp.xy * 0.045 + vec2(TIME * 0.010, TIME * 0.016)).r;
	float k = mix(1.0 - flicker, 1.0 + flicker, n) * (0.72 + 0.56 * texture(noise_tex, wp.xy * 0.11).g);
	ALBEDO = mix(vec3(0.02), t.rgb * 0.25, glass);
	METALLIC = 1.0 - glass;
	ROUGHNESS = mix(0.45, 0.10, glass);
	SPECULAR = 0.6;
	EMISSION = t.rgb * glass * energy * k * (1.0 + g_flash * 0.8);
}
