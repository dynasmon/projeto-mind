shader_type canvas_item;
// Desfoque barato: amostra os mipmaps da tela e escurece com vinheta.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 6.0 * strength;
	float lod = 3.4 * strength;
	vec3 c = textureLod(screen, SCREEN_UV, lod).rgb * 0.36;
	c += textureLod(screen, SCREEN_UV + px * vec2(1.0, 0.6), lod).rgb * 0.16;
	c += textureLod(screen, SCREEN_UV + px * vec2(-1.0, 0.6), lod).rgb * 0.16;
	c += textureLod(screen, SCREEN_UV + px * vec2(0.6, -1.0), lod).rgb * 0.16;
	c += textureLod(screen, SCREEN_UV + px * vec2(-0.6, -1.0), lod).rgb * 0.16;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(g) * vec3(0.92, 0.96, 1.12), 0.35 * strength);
	vec2 q = UV - 0.5;
	c *= mix(1.0, 0.42 - dot(q, q) * 0.45, strength);
	COLOR = vec4(c, COLOR.a);
}
