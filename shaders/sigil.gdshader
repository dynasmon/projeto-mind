shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// Selo magico gotico projetado sobre o chao (calcadas e degraus inclusos): caixa de 2 m de lado, raio 1, escalada pelo no'.
// style: 0 lua, 1 rosa de sangue, 2 tempestade, 3 catedral (especial do mago), 4 perigo (ataques inimigos).
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D runes_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float energy = 3.0;
instance uniform vec4 tint : source_color, instance_index(0) = vec4(0.7, 0.8, 1.0, 1.0);
instance uniform float open : hint_range(0.0, 1.0), instance_index(1) = 1.0;    // desenha-se do centro para fora
instance uniform float life : hint_range(0.0, 1.0), instance_index(2) = 1.0;    // some corroido
instance uniform float style : instance_index(3) = 0.0;
instance uniform float turn : instance_index(4) = 0.0;
instance uniform float pure : hint_range(0.0, 1.0), instance_index(5) = 0.0;    // 1: so' a cor, sem miolo branco (noir)
varying vec3 center;
varying float rad;
void vertex() { center = MODEL_MATRIX[3].xyz; rad = length(MODEL_MATRIX[0].xyz); }
float line(float d, float w, float px) { return smoothstep(w + px, max(w - px, 0.0), abs(d)); }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(vec2(c, s), vec2(-s, c)); }
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, d = b - a; return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0)); }
// poligono estrelado {n/k}: distancia ate' a linha mais proxima
float star(vec2 p, float n, float k, float r) {
	float d = 9.0;
	for (float i = 0.0; i < n; i += 1.0) {
		float a = TAU * i / n, b = TAU * (i + k) / n;
		d = min(d, seg(p, r * vec2(sin(a), cos(a)), r * vec2(sin(b), cos(b))));
	}
	return d;
}
// petala ogival de rosacea repetida n vezes entre r0 e r1
float petals(vec2 p, float n, float r0, float r1, float px, float w) {
	float r = length(p), a = atan(p.x, p.y);
	float s = TAU / n, rel = (fract(a / s) - 0.5) * s;
	vec2 q = r * vec2(cos(rel), abs(sin(rel)));
	float lobe = r1 * sin(s * 0.5) * 0.86;
	float cx = r1 - lobe;
	float o = line(length(q - vec2(cx, 0.0)) - lobe, w, px) * step(cx - lobe * 0.35, q.x);
	o = max(o, line(q.y - tan(s * 0.5) * q.x * 0.82, w * 0.8, px) * step(r0, r) * step(q.x, cx + lobe * 0.2));
	o = max(o, line(length(q - vec2(cx, 0.0)) - lobe * 0.46, w * 0.7, px));
	return o;
}
void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
#else
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
#endif
	vec3 w = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	vec3 face = normalize(cross(dFdx(w), dFdy(w)));       // so' pinta o que esta' deitado: pernas e paredes ficam de fora
	vec2 p = (w.xz - center.xz) / rad;
	float r = length(p);
	if (r > 1.0) { discard; }
	float up = (1.0 - smoothstep(0.20, 0.36, abs(w.y - center.y - 0.05))) * smoothstep(0.35, 0.65, abs(face.y));
	float px = clamp(length(v.xyz / v.w) * 0.0016 / rad, 0.0015, 0.03);
	float thin = 0.0045 + 0.010 / max(rad, 1.0);
	float g = 0.0, soft = 0.0;
	vec2 a1 = rot(turn) * p, a2 = rot(-turn * 1.7) * p;
	float ang = atan(a1.x, a1.y) / TAU + 0.5;
	bool danger = style > 3.5;
	if (danger) {
		// perigo: aro de espinhos e um disco que se enche ate' a hora do golpe
		float teeth = abs(fract(ang * 24.0) - 0.5) * 2.0;
		g = line(r - 0.965, thin * 1.4, px) + line(r - (0.90 - 0.05 * teeth), thin, px) * 0.8;
		float fill = smoothstep(open + px * 2.0, open - 0.02, r) * (0.10 + 0.32 * smoothstep(open - 0.30, open, r));
		float cr = texture(noise_tex, w.xz * 0.21).r;
		soft = fill * mix(0.55, 1.15, cr) + line(r - open, thin * 1.6, px * 1.5) * 0.9;
	} else {
		float n8 = style < 0.5 ? 8.0 : (style < 1.5 ? 5.0 : (style < 2.5 ? 6.0 : 16.0));
		g = line(r - 0.975, thin * 1.5, px) + line(r - 0.925, thin * 0.7, px);
		float band = step(0.80, r) * step(r, 0.915);
		vec4 ru = texture(runes_tex, vec2(ang * (style > 2.5 ? 3.0 : 2.0), 1.0 - (r - 0.80) / 0.115));
		g += ru.r * band; soft += ru.g * band * 0.35;
		g += line(r - 0.795, thin, px);
		g += petals(a2, n8, 0.40, 0.78, px, thin * 0.9) * step(r, 0.795) * step(0.36, r) * 0.9;
		g += line(r - 0.385, thin, px);
		if (style < 0.5) {              // fases da lua em volta do eclipse
			float k = floor((atan(a1.x, a1.y) / TAU + 0.5) * 8.0); float c = (k + 0.5) / 8.0 * TAU - PI;
			vec2 m = a1 - 0.60 * vec2(sin(c), cos(c)); float ph = (k - 3.5) / 4.0;
			soft += smoothstep(0.062, 0.050, length(m)) * smoothstep(0.045, 0.060, length(m - vec2(ph * 0.09, 0.0))) * 0.9;
			g += star(a1, 8.0, 3.0, 0.375) < thin ? 0.8 : 0.0;
			g += line(r - 0.17, thin * 1.6, px); soft += exp(-abs(r - 0.17) * 26.0) * 0.6;
		} else if (style < 1.5) {       // rosa: cinco petalas dentro de cinco, com espinhos
			float s1 = 0.24 + 0.055 * cos(atan(a1.x, a1.y) * 5.0), s2 = 0.13 + 0.035 * cos(atan(a2.x, a2.y) * 5.0 + 0.6);
			g += line(r - s1, thin, px) + line(r - s2, thin, px) + star(a1, 5.0, 2.0, 0.375) * 0.0;
			g += (star(a1, 5.0, 2.0, 0.38) < thin ? 0.85 : 0.0) * step(0.24, r);
			float th = abs(fract(ang * 30.0) - 0.5) * 2.0; g += line(r - (0.93 + 0.055 * pow(th, 3.0)), thin * 0.7, px) * 0.6;
			soft += exp(-r * 9.0) * 0.5;
		} else if (style < 2.5) {       // tempestade: triangulos dentados girando em sentidos opostos
			float z = 0.012 * sin(atan(p.x, p.y) * 34.0 + TIME * 9.0);
			g += (star(a1 * (1.0 + z), 3.0, 1.0, 0.38) < thin ? 1.0 : 0.0) + (star(-a1 * (1.0 - z), 3.0, 1.0, 0.38) < thin ? 1.0 : 0.0);
			g += (star(a2, 6.0, 2.0, 0.79) < thin * 0.9 ? 0.55 : 0.0) * step(0.385, r);
			g += line(r - 0.12 - z, thin * 1.2, px); soft += exp(-r * 11.0) * 0.8;
		} else {                        // catedral: rosacea dupla com cruz no centro
			g += petals(a1, 8.0, 0.12, 0.38, px, thin * 0.9);
			g += (star(a1, 16.0, 7.0, 0.925) < thin * 0.6 ? 0.45 : 0.0) * step(0.795, r);
			g += line(r - 0.10, thin, px); soft += exp(-abs(r - 0.385) * 18.0) * 0.30 + exp(-r * 7.0) * 0.4;
		}
		soft += exp(-abs(r - 0.95) * 30.0) * 0.40 + 0.030;
		// nasce do centro para fora, com uma frente de luz
		float front = open * 1.15;
		float vis = smoothstep(front, front - 0.06, r);
		g *= vis; soft = soft * vis + exp(-abs(r - front) * 24.0) * (1.0 - open) * 1.2;
	}
	float nz = texture(noise_tex, w.xz * 0.35 + 0.13).r * 0.6 + texture(noise_tex, w.xz * 0.9).a * 0.4;
	float ero = smoothstep(0.0, 0.25, life * 1.25 - (1.0 - nz) * (1.0 - life));
	float flick = 0.90 + 0.10 * sin(TIME * 17.0 + r * 12.0);
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(g, 0.0, 1.0) * 0.40 * (1.0 - pure)) * energy * mix(1.0, 0.36, pure) * flick;
	ALPHA = clamp(g + soft, 0.0, 1.0) * up * ero * life * tint.a;
}
