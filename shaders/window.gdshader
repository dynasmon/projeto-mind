shader_type spatial;
render_mode specular_schlick_ggx;
// Vidro com "interior mapping": cada modulo de 3 m vira um comodo com profundidade, sem geometria extra.
uniform vec3 room = vec3(3.0, 3.0, 2.6);
uniform float lit_chance : hint_range(0.0, 1.0) = 0.42;
uniform float energy = 2.4;
uniform float seed = 0.0;
uniform vec4 warm_a : source_color = vec4(1.0, 0.62, 0.28, 1.0);
uniform vec4 warm_b : source_color = vec4(1.0, 0.80, 0.55, 1.0);
uniform vec4 cold : source_color = vec4(0.45, 0.62, 1.0, 1.0);
varying vec3 opos;
varying vec3 onrm;
varying vec3 oview;
float h1(float n) { return fract(sin(n * 127.1 + seed * 3.7) * 43758.5453); }
void vertex() {
	opos = VERTEX; onrm = NORMAL;
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	oview = VERTEX - cam;
}
void fragment() {
	bool side = abs(onrm.x) > 0.5;
	vec3 p = side ? vec3(-opos.z * sign(onrm.x), opos.y, 0.0) : vec3(opos.x, opos.y, 0.0);
	vec3 d = side ? vec3(-oview.z * sign(onrm.x), oview.y, abs(oview.x)) : vec3(oview.x, oview.y, abs(oview.z));
	d = normalize(d);
	vec2 cellp = floor((p.xy + vec2(room.x * 50.0, 0.0)) / room.xy);
	float id = cellp.x + cellp.y * 57.0 + (side ? 431.0 : 0.0);
	vec2 lp = p.xy + vec2(room.x * 50.0, 0.0) - cellp * room.xy;
	// raio contra as paredes do comodo
	vec3 inv = 1.0 / max(abs(d), vec3(1e-4));
	float tx = (d.x > 0.0 ? room.x - lp.x : lp.x) * inv.x;
	float ty = (d.y > 0.0 ? room.y - lp.y : lp.y) * inv.y;
	float tz = room.z * inv.z;
	float t = min(min(tx, ty), tz);
	vec3 hit = vec3(lp, 0.0) + d * t;
	float rnd = h1(id), rnd2 = h1(id + 17.3), rnd3 = h1(id + 91.7);
	float on = step(1.0 - lit_chance, rnd);
	vec3 wallc = mix(vec3(0.55, 0.42, 0.32), vec3(0.42, 0.45, 0.50), rnd2);
	vec3 c = wallc;
	if (t == tz) {
		c *= 0.82;
		vec2 f = abs(hit.xy - vec2(room.x * (0.35 + 0.3 * rnd3), 1.55));
		c = mix(c, vec3(0.12, 0.07, 0.05), step(f.x, 0.42) * step(f.y, 0.30));
		c = mix(c, vec3(0.16, 0.10, 0.07), step(hit.y, 0.95) * step(abs(hit.x - room.x * (0.5 + 0.25 * (rnd2 - 0.5))), 0.7));
	} else if (t == ty) { c = d.y > 0.0 ? wallc * 1.25 : vec3(0.20, 0.12, 0.08); }
	vec3 lampp = vec3(room.x * 0.5, room.y - 0.55, room.z * 0.5);
	float att = 1.0 / (0.55 + pow(distance(hit, lampp), 2.0) * 0.55);
	vec3 lc = mix(mix(warm_a.rgb, warm_b.rgb, rnd2), cold.rgb, step(0.86, rnd3));
	vec3 col = c * lc * att * 1.5;
	vec3 lampv = vec3(lp, 0.0) + d * clamp(dot(lampp - vec3(lp, 0.0), d), 0.0, 9.0);
	col += lc * smoothstep(0.20, 0.10, distance(lampv, lampp)) * 2.0;
	// cortinas
	float open = mix(0.12, 0.52, rnd3);
	float cx = abs(fract(lp.x / room.x) - 0.5) * 2.0;
	float fold = 0.72 + 0.28 * sin(lp.x * 42.0 + sin(lp.y * 2.0));
	float cur = step(open, cx) * step(0.25, rnd2);
	col = mix(col, lc * mix(vec3(0.55, 0.16, 0.12), vec3(0.62, 0.52, 0.40), step(0.6, rnd3)) * fold * 0.42, cur);
	vec3 off = vec3(0.012, 0.015, 0.022);
	ALBEDO = vec3(0.015, 0.018, 0.022);
	ROUGHNESS = 0.07;
	SPECULAR = 0.7;
	METALLIC = 0.0;
	EMISSION = mix(off * 0.4, col * energy, on);
}
