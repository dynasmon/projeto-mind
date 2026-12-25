shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, shadows_disabled;
// Vidro/bulbo das luminarias: cor por instancia, para um unico material servir a todas.
uniform float energy = 5.0;
uniform bool is_bulb = false;
instance uniform vec4 lamp_color : source_color = vec4(1.0, 0.77, 0.5, 1.0);
instance uniform float lamp_power = 1.0;
void fragment() {
	float f = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)) * (FRONT_FACING ? 1.0 : -1.0), 0.0, 1.0), 0.8);
	ALBEDO = lamp_color.rgb * 0.2;
	ROUGHNESS = 0.25;
	EMISSION = mix(lamp_color.rgb, vec3(1.0), is_bulb ? 0.45 : 0.12 * f) * energy * lamp_power * mix(0.55, 1.0, f);
}
