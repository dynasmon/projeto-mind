shader_type canvas_item;
// Pos-efeito: aberracao no impacto, linhas de velocidade na esquiva e, nos especiais, noir (preto e branco que so' poupa
// uma cor) e a tela que trinca e desaba em cacos de vitral.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float hit = 0.0;        // 0..1 impacto pesado
uniform float speed = 0.0;      // 0..1 esquiva
uniform float noir : hint_range(0.0, 1.0) = 0.0;
uniform float shatter : hint_range(0.0, 1.0) = 0.0;   // 1 acabou de trincar -> 0 inteiro
uniform vec4 keep : source_color = vec4(1.0, 0.08, 0.19, 1.0);
uniform vec4 hit_color : source_color = vec4(1.0, 0.25, 0.35, 1.0);
float hash(float n) { return fract(sin(n) * 43758.5453); }
vec2 h2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	float crack = 0.0, glint = 0.0;
	if (shatter > 0.001) {
		// cacos: celulas de Voronoi mais finas perto do centro, que escorregam e giram enquanto caem
		vec2 asp = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
		vec2 q = (uv - 0.5) * asp; float r0 = length(q);
		vec2 g = q * mix(9.0, 4.5, smoothstep(0.0, 0.7, r0));
		vec2 i = floor(g), f = fract(g); float a = 9.0, b = 9.0; vec2 id = vec2(0.0);
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y)); vec2 p = o + h2(i + o) - f; float d = dot(p, p);
			if (d < a) { b = a; a = d; id = i + o; } else if (d < b) { b = d; }
		}
		float edge = sqrt(b) - sqrt(a), t = 1.0 - shatter;
		vec2 rnd = h2(id + 3.7) - 0.5;
		float go = smoothstep(0.10, 1.0, t);
		uv += (rnd * 0.075 + normalize(q + 1e-4) * 0.020) * (0.35 + go) * shatter + vec2(0.0, -0.10 * go * go * (0.4 + rnd.x + 0.5) * shatter);
		crack = smoothstep(0.050, 0.012, edge) * shatter;
		glint = step(0.72, h2(id).x) * pow(max(0.0, 1.0 - abs(t * 2.4 - h2(id).y)), 6.0) * shatter;
	}
	vec2 q = uv - 0.5;
	float r = length(q * vec2(1.0, 0.72));
	vec2 off = q * r * (0.020 * hit + 0.012 * speed + 0.030 * shatter);
	vec3 c = vec3(texture(screen, uv + off).r, texture(screen, uv).g, texture(screen, uv - off).b);
	float a = atan(q.y, q.x) * 40.0;
	float id = floor(a);
	float l = step(0.80, hash(id + floor(TIME * 24.0) * 7.0)) * smoothstep(0.5, 0.0, abs(fract(a) - 0.5));
	c += vec3(0.55, 0.70, 1.0) * l * smoothstep(0.30, 0.62, r) * speed * 0.28;
	c = mix(c, c * (1.0 - 0.35 * hit) + hit_color.rgb * 0.18 * hit, smoothstep(0.32, 0.70, r));
	if (noir > 0.001) {
		float m = max(c.r, max(c.g, c.b)), n = min(c.r, min(c.g, c.b)), sat = (m - n) / max(m, 0.001);
		vec3 k = keep.rgb / max(keep.r, max(keep.g, keep.b)), d = c / max(m, 0.001);
		float same = smoothstep(0.62, 0.20, length(d - k)) * smoothstep(0.28, 0.60, sat);
		float y = dot(c, vec3(0.30, 0.56, 0.14));
		y = smoothstep(0.015, 0.78, y); y = mix(y, y * y * (3.0 - 2.0 * y), 0.6);
		float grain = hash(dot(SCREEN_UV, vec2(812.3, 435.1)) + fract(TIME) * 91.7) - 0.5;
		vec3 bw = vec3(y) * vec3(0.96, 0.98, 1.05) + grain * 0.055;
		bw *= 1.0 - 0.72 * smoothstep(0.30, 0.78, r);
		c = mix(c, mix(bw, max(c, k * m * 1.05), same), noir);
	}
	c += vec3(0.95, 0.97, 1.0) * (crack * 0.85 + glint * 0.35);
	COLOR = vec4(c, 1.0);
}
