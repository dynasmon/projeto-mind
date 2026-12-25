shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
// Sol negro: disco de sombra, anel de fotons, coroa de plasma e a luz do fundo entortada em volta. Quad sempre de frente.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float energy = 3.0;
instance uniform vec4 tint : source_color, instance_index(0) = vec4(0.75, 0.84, 1.0, 1.0);
instance uniform float life : hint_range(0.0, 1.0), instance_index(1) = 1.0;
instance uniform float bend_ : instance_index(2) = 1.0;       // forca da distorcao
instance uniform float hole : instance_index(3) = 0.26;       // raio do disco (o quad tem raio 1)
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float s = length(MODEL_MATRIX[0].xyz);
	vec3 f = normalize(CAMERA_POSITION_WORLD - o), r = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	VERTEX = (VIEW_MATRIX * vec4(o + (r * VERTEX.x + cross(f, r) * VERTEX.y) * 2.0 * s, 1.0)).xyz;
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0; float r = length(p), a = atan(p.y, p.x);
	if (r > 1.0) { discard; }
	float h = hole * mix(0.3, 1.0, life);
	float fall = smoothstep(1.0, 0.55, r);
	float pull = bend_ * h * h / max(r * r, 0.01) * 0.16 * fall * life;
	vec2 dir = p / max(r, 1e-3); float swirl = pull * 1.4;
	vec2 off = vec2(-dir.x, dir.y) * pull + vec2(-dir.y, -dir.x) * swirl * 0.35;
	vec3 bg = vec3(textureLod(screen, SCREEN_UV + off * 0.92, 0.0).r, textureLod(screen, SCREEN_UV + off, 0.0).g, textureLod(screen, SCREEN_UV + off * 1.08, 0.0).b);
	bg *= mix(1.0, 0.35, smoothstep(0.95, h, r) * life);
	float disc = smoothstep(h + 0.012, h - 0.012, r);
	float ring = exp(-abs(r - h * 1.06) * 70.0) * 1.8 + exp(-max(r - h, 0.0) * 13.0) * 0.40;
	float n1 = texture(noise_tex, vec2(a / TAU * 2.0 + TIME * 0.06, r * 0.7 - TIME * 0.35)).r, n2 = texture(noise_tex, vec2(a / TAU * 5.0 - TIME * 0.10, r * 1.6 - TIME * 0.6)).a;
	float cor = smoothstep(0.35, 0.95, n1 * 0.65 + n2 * 0.45) * exp(-(r - h) * 4.4) * step(h, r);
	float ray = pow(texture(noise_tex, vec2(a / TAU * 6.0, TIME * 0.05)).g, 5.0) * exp(-(r - h) * 3.6) * step(h, r) * 3.2;
	vec3 glow = mix(tint.rgb, vec3(1.0), clamp(ring * 0.6, 0.0, 1.0)) * (ring + (cor * 0.9 + ray) * tint.a) * mix(0.5, 1.0, tint.a) * energy * life;      // tint.a: coroa plena ou so' o anel
	ALBEDO = mix(bg, vec3(0.0), disc) + glow * (1.0 - disc);
	ALPHA = clamp(fall * 1.6, 0.0, 1.0) * smoothstep(0.0, 0.08, life);
}
