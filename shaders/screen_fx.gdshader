shader_type canvas_item;
// Pos-efeito leve: aberracao no impacto, linhas de velocidade na esquiva e vinheta.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float hit = 0.0;        // 0..1 impacto pesado
uniform float speed = 0.0;      // 0..1 esquiva
uniform vec4 hit_color : source_color = vec4(1.0, 0.25, 0.35, 1.0);
float hash(float n) { return fract(sin(n) * 43758.5453); }
void fragment() {
	vec2 q = SCREEN_UV - 0.5;
	float r = length(q * vec2(1.0, 0.72));
	vec2 off = q * r * (0.020 * hit + 0.012 * speed);
	vec3 c = vec3(texture(screen, SCREEN_UV + off).r, texture(screen, SCREEN_UV).g, texture(screen, SCREEN_UV - off).b);
	float a = atan(q.y, q.x) * 40.0;
	float id = floor(a);
	float l = step(0.80, hash(id + floor(TIME * 24.0) * 7.0)) * smoothstep(0.5, 0.0, abs(fract(a) - 0.5));
	c += vec3(0.55, 0.70, 1.0) * l * smoothstep(0.30, 0.62, r) * speed * 0.28;
	c = mix(c, c * (1.0 - 0.35 * hit) + hit_color.rgb * 0.18 * hit, smoothstep(0.32, 0.70, r));
	COLOR = vec4(c, 1.0);
}
