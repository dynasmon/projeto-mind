shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Praca de paralelepipedos: pocas formadas pela altura das pedras + ondulacoes de chuva.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D height_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(0.62, 0.64, 0.70, 1.0);
uniform float tile_m = 2.4;
uniform float puddle_level : hint_range(0.0, 1.0) = 0.5;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.15;
uniform vec3 medallion = vec3(0.0, -8.5, 6.2); // x, z, raio do mosaico central
global uniform float g_wetness;
global uniform float g_rain;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

vec2 ripple(vec2 uv, float t, float w) {
	vec4 r = texture(ripple_tex, uv);
	vec2 d = r.yz * 2.0 - 1.0;
	float drop = fract(r.w + t);
	float k = drop - 1.0 + r.x;
	float f = clamp(0.2 + w * 0.8 - drop, 0.0, 1.0);
	return d * f * r.x * sin(clamp(k * 9.0, 0.0, 3.0) * PI);
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 uv = p / tile_m;
	// mosaico radial no centro da praca
	vec2 q = p - medallion.xy;
	float rad = length(q);
	float inside = smoothstep(medallion.z + 0.03, medallion.z - 0.03, rad);
	float ang = atan(q.y, q.x);
	float ringw = 0.62;
	float ri = floor(rad / ringw);
	vec2 uvr = vec2(ang * max(ri + 0.5, 0.5) * ringw / tile_m + ri * 0.37, rad / tile_m);
	float joint = smoothstep(0.0, 0.035, abs(fract(rad / ringw) - 0.5) * -1.0 * ringw + 0.5 * ringw);
	vec2 dx = dFdx(uv); vec2 dy = dFdy(uv);
	vec2 uvm = mix(uv, uvr, step(0.5, inside));
	vec3 a = textureGrad(albedo_tex, uvm, dx, dy).rgb;
	vec3 arm = textureGrad(arm_tex, uvm, dx, dy).rgb;
	float h = textureGrad(height_tex, uvm, dx, dy).r;
	vec3 n = textureGrad(normal_tex, uvm, dx, dy).rgb * 2.0 - 1.0;
	float band = step(0.5, inside) * step(0.5, fract(ri * 0.5));
	a = mix(a, a * vec3(0.52, 0.42, 0.44), band * 0.85);
	float rim = smoothstep(0.16, 0.10, abs(rad - medallion.z));
	a = mix(a, vec3(0.16, 0.15, 0.15), rim * 0.85);
	float jm = mix(1.0, mix(0.45, 1.0, joint), step(0.5, inside));
	a *= tint.rgb * jm;

	vec4 m1 = texture(noise_tex, p * 0.021);
	vec4 m2 = texture(noise_tex, p * 0.083 + 0.37);
	a *= mix(0.62, 1.25, m1.g) * mix(0.85, 1.1, m2.r);
	float basin = m1.r * 0.72 + m2.g * 0.28;
	float water = smoothstep(0.0, 0.16, (basin - (0.72 - puddle_level * 0.34)) * 2.6 - (h - 0.5) * 0.55 - (1.0 - g_wetness) * 1.5);
	float wet = g_wetness * mix(0.72, 1.0, smoothstep(0.3, 0.7, basin));

	vec2 rp = vec2(0.0);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float rfade = g_rain * smoothstep(26.0, 6.0, dist);
	if (rfade > 0.01) {
		rp += ripple(p * 0.42, TIME * 0.95, g_rain);
		rp += ripple(p * 0.55 + vec2(0.55, 0.3), TIME * 1.12 + 0.3, g_rain);
		rp += ripple(p * 0.36 + vec2(0.23, 0.71), TIME * 0.83 + 0.6, g_rain * 0.8);
		rp *= rfade;
	}
	vec2 wave = (texture(noise_tex, p * 0.16 + TIME * 0.012).rg - 0.5) * 0.018;
	vec3 stone = normalize(vec3(n.x * normal_strength, max(n.z, 0.05), -n.y * normal_strength));
	vec3 pool = normalize(vec3(rp.x * 0.38 + wave.x, 1.0, rp.y * 0.38 + wave.y));
	vec3 wn = normalize(mix(stone + vec3(rp.x, 0.0, rp.y) * 0.18 * wet, pool, water));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	ALBEDO = a * mix(1.0, 0.52, wet) * mix(1.0, 0.42, water);
	float r = mix(arm.g, 0.20 + arm.g * 0.24, wet);
	ROUGHNESS = mix(r, 0.035, water);
	SPECULAR = mix(0.5, 0.62, water);
	METALLIC = 0.0;
	AO = mix(arm.r, 1.0, water) * mix(0.7, 1.0, clamp(h * 1.6, 0.0, 1.0));
	AO_LIGHT_AFFECT = 0.3;
}
