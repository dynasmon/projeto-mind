shader_type spatial;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = texture(noise_tex, wp.xz * 0.9 + TIME * 0.05).r * texture(noise_tex, wp.zx * 1.7 - TIME * 0.03).g * 2.2;
	ALBEDO = vec3(0.03, 0.02, 0.02);
	ROUGHNESS = 1.0;
	EMISSION = mix(vec3(0.7, 0.06, 0.01), vec3(1.0, 0.42, 0.08), n) * (0.5 + n * 3.5);
}
