shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
// Arco de energia (malha em anel): UV.x ao longo do arco, UV.y 0 fora -> 1 dentro.
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float energy = 3.2;
instance uniform vec4 tint : source_color = vec4(1.0, 0.35, 0.44, 1.0);
instance uniform float life = 1.0;     // 1 nasce -> 0 some
instance uniform float sweep = 0.0;    // 0..1 revela o arco no sentido do golpe
void fragment() {
	float ends = smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
	float thick = mix(0.35, 1.0, sin(UV.x * PI));
	float y = clamp(UV.y / thick, 0.0, 1.2);
	vec4 s = texture(tex, vec2(UV.x * 0.8 - life * 0.25, clamp(y, 0.0, 1.0)));
	float n = texture(noise_tex, vec2(UV.x * 0.7 + TIME * 0.35, y * 0.35)).r;
	float rev = smoothstep(sweep - 0.22, sweep, 1.0 - UV.x) ;
	rev = mix(1.0, 1.0 - rev, step(0.001, sweep) * step(sweep, 0.999));
	float diss = smoothstep(0.0, 0.35, life - (1.0 - n) * 0.55 * (1.0 - life) - 0.02);
	float edge = exp(-y * 13.0);
	float a = (s.r * (1.0 - y) * 0.9 + edge) * ends * diss * rev * step(y, 1.0);
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(edge * 0.9, 0.0, 1.0) * 0.85) * energy;
	ALPHA = clamp(a, 0.0, 1.0) * smoothstep(0.0, 0.25, life);
}
