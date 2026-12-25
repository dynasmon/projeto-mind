shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
// Feixe de luz falso (barato) para lampioes e vitrais, com desvanecimento suave.
uniform vec4 color : source_color = vec4(1.0, 0.8, 0.5, 1.0);
uniform float strength = 0.10;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float f = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.8);
	float v = pow(1.0 - UV.y, 1.35) * smoothstep(0.0, 0.05, UV.y);
	float n = texture(noise_tex, wp.xz * 0.12 + vec2(TIME * 0.02, wp.y * 0.1 - TIME * 0.03)).r;
	ALBEDO = color.rgb;
	ALPHA = f * v * strength * mix(0.6, 1.25, n);
}
