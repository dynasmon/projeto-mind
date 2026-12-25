shader_type canvas_item;
// Fundo dos menus: desfoque barato pelos mipmaps da tela, tom de vela, vinheta e uma trama gotica quase apagada.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
float quatrefoil(vec2 p) {
	p = abs(p);
	if (p.x < p.y) p = p.yx;
	return length(p - vec2(0.20, 0.0)) - 0.17;
}
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 6.0 * strength;
	float lod = 3.4 * strength;
	vec3 c = textureLod(screen, SCREEN_UV, lod).rgb * 0.36;
	c += textureLod(screen, SCREEN_UV + px * vec2(1.0, 0.6), lod).rgb * 0.16;
	c += textureLod(screen, SCREEN_UV + px * vec2(-1.0, 0.6), lod).rgb * 0.16;
	c += textureLod(screen, SCREEN_UV + px * vec2(0.6, -1.0), lod).rgb * 0.16;
	c += textureLod(screen, SCREEN_UV + px * vec2(-0.6, -1.0), lod).rgb * 0.16;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(g) * vec3(1.16, 0.90, 0.88), 0.55 * strength);
	vec2 q = UV - 0.5;
	c *= mix(1.0, 0.36 - dot(q, q) * 0.50, strength);
	vec2 u = UV / fwidth(UV) / 108.0 * (fwidth(UV.y) * 1080.0);     // malha de 108 px na base de 1080
	vec2 cell = mod(u + vec2(0.5 * mod(floor(u.y), 2.0), 0.0), 1.0) - 0.5;
	float w = fwidth(u.x) * 1.2;
	float line = 1.0 - smoothstep(0.004, 0.004 + w, abs(quatrefoil(cell)));
	line = max(line, 1.0 - smoothstep(0.003, 0.003 + w, abs(abs(cell.x) + abs(cell.y) - 0.5)));
	c += vec3(0.60, 0.40, 0.28) * line * 0.030 * strength * (1.0 - dot(q, q) * 1.6);
	COLOR = vec4(max(c, 0.0), COLOR.a);
}
