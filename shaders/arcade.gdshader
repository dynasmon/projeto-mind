shader_type canvas_item;
// Fundo do arco do menu: janela ogival de vidro escuro em losangos, com a luz da rosacea caindo sobre ela.
uniform vec2 size = vec2(540.0, 1000.0);        // em pixels da interface
uniform float spring = 415.0;                   // altura onde o arco comeca a curvar, medida do alto
uniform float ratio = 0.84;                     // raio do arco / largura
uniform vec2 rose = vec2(270.0, 158.0);         // centro da rosacea
uniform float veil = 0.90;
void fragment() {
	vec2 p = UV * size;
	float h = size.x * 0.5;
	float R = ratio * size.x;
	float x = abs(p.x - h);
	float up = max(0.0, spring - p.y);
	float edge = R - length(vec2(x + R - h, up));          // distancia ate' a pedra
	float mask = smoothstep(0.0, 1.5, edge);
	vec2 d = vec2(p.x + p.y * 0.62, p.x - p.y * 0.62) / 46.0;
	vec2 g = abs(fract(d) - 0.5);
	float lead = smoothstep(0.462, 0.492, max(g.x, g.y));
	vec2 cell = floor(d);
	float tone = fract(sin(dot(cell, vec2(12.9, 78.2))) * 43758.5);
	vec3 c = mix(vec3(0.020, 0.013, 0.018), vec3(0.038, 0.014, 0.022), tone);
	c = mix(c, vec3(0.004), lead * 0.55);
	// luz colorida escorrendo da rosacea
	vec2 v = p - rose;
	float fall = max(0.0, v.y);
	float beam = exp(-pow(abs(v.x + fall * 0.10 * sin(TIME * 0.13)) / (70.0 + fall * 0.34), 2.0)) * exp(-fall / 420.0);
	float bands = 0.6 + 0.4 * sin(v.x / (24.0 + fall * 0.12) + TIME * 0.21);
	vec3 hue = mix(vec3(0.55, 0.05, 0.07), vec3(0.09, 0.08, 0.42), 0.5 + 0.5 * sin(v.x / (60.0 + fall * 0.3) - 0.7));
	c += hue * beam * bands * 0.17 + vec3(0.42, 0.10, 0.07) * exp(-length(v) / 130.0) * 0.30;
	c *= 0.55 + 0.45 * smoothstep(0.0, 70.0, edge);
	COLOR = vec4(c, mask * veil * mix(1.0, 0.82, smoothstep(size.y * 0.72, size.y, p.y)) * COLOR.a);
}
