shader_type canvas_item;
// Vitral em rosacea: doze petalas em volta de um aro. O ferro vem numa imagem por cima; aqui so' o vidro.
uniform float inner = 0.48;                     // raio do aro do meio (1 = aro externo)
uniform float progress : hint_range(0.0, 1.0) = 1.0;   // petalas acesas em sentido horario, a partir do alto
uniform float power = 1.0;
uniform float ghost = 0.12;                     // brilho do vidro apagado
uniform float heart = 1.0;                      // vidro no centro (0 = fundo escuro para a letra)
uniform vec4 tint : source_color = vec4(1.0);
uniform float tinted : hint_range(0.0, 1.0) = 0.0;     // 1 = todas as petalas na cor 'tint'

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float px = max(fwidth(r), 0.0005);
	float turn = fract(atan(p.x, -p.y) / TAU);
	float idx = floor(turn * 12.0);
	float rel = (fract(turn * 12.0) - 0.5) * TAU / 12.0;
	vec2 q = r * vec2(cos(rel), abs(sin(rel)));
	const vec3 RUBY = vec3(0.78, 0.030, 0.055);
	const vec3 SAPPHIRE = vec3(0.045, 0.11, 0.62);
	const vec3 AMBER = vec3(0.95, 0.46, 0.07);
	const vec3 VIOLET = vec3(0.32, 0.05, 0.50);
	float lobe = length(q - vec2(0.77, 0.0)) - 0.199;
	bool petal = r > inner && (q.x < 0.755 || lobe < 0.0);
	bool odd = mod(idx, 2.0) > 0.5;
	// vidros da petala: pe', corpo e lobulo, com chumbo entre eles
	float cut = mix(inner, 0.95, 0.30);
	vec3 c = q.x < cut ? AMBER : (length(q - vec2(0.80, 0.0)) < 0.085 ? (odd ? RUBY : AMBER) : (odd ? SAPPHIRE : RUBY));
	float lead = smoothstep(0.0, 0.010 + px, abs(q.x - cut)) * smoothstep(0.0, 0.009 + px, abs(length(q - vec2(0.80, 0.0)) - 0.085));
	float lit = 1.0;
	if (petal) lit = smoothstep(-0.02, 0.04, clamp(progress * 12.0 - idx, 0.0, 1.0) * 1.06 - (r - inner) / (0.97 - inner));
	else if (r > inner) {
		c = VIOLET * 0.8;
		lit = 0.55 * step(idx + 0.5, progress * 12.0);
		lead = 1.0;
	} else {
		float a6 = abs(fract(turn * 6.0) - 0.5) * TAU / 6.0;
		vec2 h = r / inner * vec2(cos(a6), sin(a6));
		float bud = length(h - vec2(0.52, 0.0)) - 0.25;
		c = r < inner * 0.27 ? AMBER : (bud < 0.0 ? RUBY : SAPPHIRE * 0.8);
		lead = smoothstep(0.0, 0.04, abs(bud)) * smoothstep(0.0, 0.03, abs(r / inner - 0.27));
		lit = progress * heart;
	}
	c = mix(c, tint.rgb * (0.72 + 0.28 * float(odd)), tinted);
	float grain = 0.72 + 0.56 * noise(p * 13.0 + idx * 7.0) * (0.75 + 0.5 * noise(p * 41.0));
	float shimmer = 0.86 + 0.14 * sin(TIME * 0.9 + idx * 1.9 + p.y * 2.5);
	float body = 1.0 - 0.45 * smoothstep(0.0, 1.0, abs(q.x - 0.72) * 2.4);
	vec3 col = c * grain * (ghost + lit * power * 1.55 * shimmer * body) * mix(0.10, 1.0, lead);
	col += c * c * lit * power * 0.35;
	float inside = 1.0 - smoothstep(1.0 - px, 1.0 + px, r);
	float dark = r < inner ? mix(0.80, 0.94, heart) : 0.93;
	COLOR = vec4(col, inside * dark * COLOR.a);
}
