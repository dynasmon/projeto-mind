shader_type sky;
// Noite chuvosa: lua velada, nuvens em duas camadas com contraluz, brilho carmesim no horizonte e relampagos.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 moon_dir = vec3(-0.35, 0.42, -0.82);
uniform vec4 moon_color : source_color = vec4(0.78, 0.86, 1.0, 1.0);
uniform vec4 zenith : source_color = vec4(0.012, 0.018, 0.040, 1.0);
uniform vec4 horizon : source_color = vec4(0.055, 0.045, 0.075, 1.0);
uniform vec4 city : source_color = vec4(0.42, 0.10, 0.09, 1.0);
uniform float cover : hint_range(0.0, 1.0) = 0.62;
uniform float energy = 1.0;
global uniform float g_flash;
global uniform float g_sky_time;   // relogio proprio: com TIME o motor refaria o mapa de reflexo a cada quadro
void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 md = normalize(moon_dir);
	float up = max(d.y, 0.0);
	vec3 c = mix(horizon.rgb, zenith.rgb, pow(up, 0.45));
	c += city.rgb * exp(-up * 9.0) * 0.20;
	float mu = dot(d, md);
	float disc = smoothstep(0.99930, 0.99952, mu);
	vec2 mp = vec2(dot(d, normalize(cross(md, vec3(0.0, 1.0, 0.0)))), d.y - md.y) * 9.0;
	float crater = texture(noise_tex, mp * 0.9 + 0.2).r;
	vec3 moon = moon_color.rgb * disc * mix(1.6, 4.2, crater);
	float halo = pow(max(mu, 0.0), 420.0) * 0.75 + pow(max(mu, 0.0), 38.0) * 0.16 + pow(max(mu, 0.0), 7.0) * 0.035;
	vec2 star = d.xz / (d.y + 0.35) * 9.0;
	float st = pow(texture(noise_tex, star * 0.8).a, 22.0) * 5.0 * smoothstep(0.15, 0.5, d.y);
	c += vec3(st) * 0.35;
	float cl = 0.0, edge = 0.0;
	if (d.y > -0.02) {
		vec2 uv = d.xz / (d.y + 0.16);
		float n1 = texture(noise_tex, uv * 0.055 + g_sky_time * vec2(0.0016, 0.0007)).r;
		float n2 = texture(noise_tex, uv * 0.13 + g_sky_time * vec2(0.0030, 0.0012) + 0.3).g;
		float n3 = texture(noise_tex, uv * 0.34 + g_sky_time * vec2(0.0042, 0.0020) + 0.7).a;
		float n = n1 * 0.58 + n2 * 0.28 + n3 * 0.14;
		cl = smoothstep(1.0 - cover - 0.12, 1.0 - cover + 0.26, n) * smoothstep(-0.02, 0.10, d.y);
		edge = smoothstep(0.0, 0.5, cl) * (1.0 - smoothstep(0.45, 1.0, cl));
		vec3 cc = mix(vec3(0.030, 0.034, 0.055), vec3(0.008, 0.010, 0.018), cl);
		cc += city.rgb * 0.055 * exp(-up * 3.5);
		cc += moon_color.rgb * (halo * 0.55 + edge * pow(max(mu, 0.0), 10.0) * 0.55);
		cc += vec3(0.62, 0.72, 1.0) * g_flash * (0.25 + 0.9 * n2 * n2);
		c = mix(c + moon + moon_color.rgb * halo * 0.6, cc + moon * 0.10, cl);
	} else { c += moon; }
	COLOR = c * energy;
}
