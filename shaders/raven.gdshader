shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_opaque, shadows_disabled;
// Corvo: as asas batem no proprio shader; cada ave tem seu ritmo. Silhueta negra com um fio de luz na borda.
uniform vec4 body : source_color = vec4(0.006, 0.006, 0.010, 1.0);
instance uniform vec4 tint : source_color, instance_index(0) = vec4(0.45, 0.55, 1.0, 1.0);
varying float x;
void vertex() {
	x = abs(VERTEX.x);
	float ph = float(INSTANCE_ID) * 2.399 + TIME * (15.0 + 4.0 * fract(float(INSTANCE_ID) * 0.618));
	float w = smoothstep(0.03, 0.60, x), s = sign(VERTEX.x);
	float a = sin(ph) * 0.95 * w + sin(ph - 1.1) * 0.55 * w * w;
	VERTEX.y += sin(a) * x; VERTEX.x = s * x * mix(1.0, cos(a), 0.9);
}
void fragment() {
	float f = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	if (COLOR.a < 0.02) { discard; }
	ALBEDO = body.rgb + tint.rgb * f * 0.55;
}
