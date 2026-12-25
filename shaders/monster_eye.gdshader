shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Olho em brasa: a iris do canal alfa brilha no escuro e apaga quando o monstro cai.
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 glow_color : source_color = vec4(1.0, 0.35, 0.05, 1.0);
uniform float energy = 7.0;
instance uniform float dissolve : hint_range(0.0, 1.0), instance_index(2) = 0.0;
instance uniform float eyes : hint_range(0.0, 1.0), instance_index(4) = 0.6;
void fragment() {
	if (dissolve > 0.55) { discard; }
	vec4 t = texture(tex, UV);
	ALBEDO = t.rgb * 0.35 * glow_color.rgb;
	ROUGHNESS = 0.08; SPECULAR = 0.7;
	float l = max(t.r, max(t.g, t.b));
	EMISSION = mix(glow_color.rgb, vec3(1.0), l * l * 0.35) * l * t.a * energy * eyes;
}
