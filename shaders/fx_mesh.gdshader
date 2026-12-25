shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
// Corpos das magias (espinhos, lancas, pinaculos, luas, elos): materia escura e brilhante com contorno aceso.
// Em MultiMesh, INSTANCE_CUSTOM = (atraso 0..1, semente, altura extra, 0). grow: 0 enterrado -> 1 erguido.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 body : source_color = vec4(0.02, 0.012, 0.018, 1.0);
uniform float gloss : hint_range(0.0, 1.0) = 0.8;
uniform float veins : hint_range(0.0, 2.0) = 0.7;
uniform float glow : hint_range(0.0, 2.0) = 1.0;
uniform float span = 2.4;                 // altura da malha
uniform bool rises = true;                // brota do chao; senao so' aparece
instance uniform vec4 tint : source_color, instance_index(0) = vec4(1.0, 0.08, 0.14, 1.0);
instance uniform float grow : instance_index(1) = 1.0;
instance uniform float life : hint_range(0.0, 1.0), instance_index(2) = 1.0;
varying vec3 op;
varying float sd;
varying float hot;
void vertex() {
	op = VERTEX; sd = INSTANCE_CUSTOM.y;
	float k = clamp((grow - INSTANCE_CUSTOM.x) / max(1.0 - INSTANCE_CUSTOM.x, 0.05) * 1.0, 0.0, 1.0);
	hot = 1.0 - k;
	if (rises) {
		float e = 1.0 - pow(1.0 - k, 3.0); e += sin(k * PI) * 0.12;
		VERTEX.y = (VERTEX.y - span * (1.0 - e) * 1.05) ;
		VERTEX.xz *= mix(0.55, 1.0, e);
		if (k <= 0.0) { VERTEX.y -= 40.0; }
	}
}
void fragment() {
	float n = texture(noise_tex, op.xy * 0.45 + op.z * 0.3 + sd).r * 0.6 + texture(noise_tex, op.zy * 1.6 + sd * 3.0).a * 0.4;
	float th = 1.0 - life;
	float k = clamp((n - 0.25) / 0.5, 0.0, 1.0) * 0.8 + clamp(op.y / span, 0.0, 1.0) * 0.2;
	if (life < 0.999 && k < th * 1.08) { discard; }
	float rimd = life < 0.999 ? smoothstep(0.14, 0.0, k - th * 1.08) : 0.0;
	float f = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	float v = pow(1.0 - abs(texture(noise_tex, vec2(op.x * 0.9 + op.z, op.y * 0.35 - TIME * 0.12) + sd).g * 2.0 - 1.0), 7.0);
	ALBEDO = body.rgb * (0.5 + n);
	ROUGHNESS = mix(0.85, 0.10, gloss) + n * 0.1;
	METALLIC = 0.25; SPECULAR = 0.8;
	AO = COLOR.g; AO_LIGHT_AFFECT = 0.5;
	EMISSION = glow * (tint.rgb * (f * 2.0 + v * veins * 1.8 + COLOR.r * 0.7 + rimd * 6.0 + hot * hot * 2.5) + mix(tint.rgb, vec3(1.0), 0.6) * pow(f, 3.0) * 1.6);
}
