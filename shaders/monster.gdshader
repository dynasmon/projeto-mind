shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Goblins e orks: pele pintada ou equipamento por paleta, clarao de golpe, contorno espectral e morte em sombra.
uniform bool use_palette = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;   // pele: oclusao, rugosidade, pintura
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 pal_color[16] : source_color;
uniform vec4 pal_mr[16];
uniform vec4 tint : source_color = vec4(1.0);
uniform float desaturate : hint_range(0.0, 1.0) = 0.25;
uniform vec4 paint_color : source_color = vec4(0.42, 0.02, 0.03, 1.0);
uniform float paint : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0, 0.25, 0.06, 1.0);     // gemas e brilho dos olhos
uniform vec4 shadow_color : source_color = vec4(0.30, 0.36, 1.0, 1.0);   // borda da dissolucao em sombra
uniform float height = 2.0;                 // altura do modelo em metros, para a sombra subir pelo corpo
global uniform float g_wetness;
instance uniform float flash : hint_range(0.0, 1.0), instance_index(0) = 0.0;
instance uniform vec4 flash_color : source_color, instance_index(1) = vec4(1.0);
instance uniform float dissolve : hint_range(0.0, 1.0), instance_index(2) = 0.0;
instance uniform vec4 aura : source_color, instance_index(3) = vec4(0.0, 0.0, 0.0, 0.0);    // contorno: chefe, furia, prisao de sangue...
varying flat int vid;
varying vec3 op;
void vertex() { vid = int(UV2.x * 16.0); op = VERTEX; }
void fragment() {
	vec3 glow = vec3(0.0);
	float shade = 0.0;
	if (dissolve > 0.001) {
		float n = texture(noise_tex, op.xy * 0.62 + op.z * 0.31).r * 0.65 + texture(noise_tex, op.zy * 2.1 + op.x).a * 0.35;
		n = clamp((n - 0.22) / 0.56, 0.0, 1.0);
		float up = clamp(op.y / height, 0.0, 1.0);
		shade = smoothstep(0.0, 0.42, dissolve * 1.6 - up * 0.35 - (1.0 - n) * 0.25);       // primeiro o corpo escurece...
		float th = (dissolve - 0.35) / 0.65 * 1.35 - 0.10;                                    // ...depois se desfaz de baixo para cima
		float k = n * 0.55 + up * 0.62;
		if (k < th) { discard; }
		glow += shadow_color.rgb * smoothstep(0.10, 0.0, k - th) * 7.0 * step(0.0, th) + shadow_color.rgb * smoothstep(0.30, 0.0, k - th) * 0.5 * step(0.0, th);
	}
	vec3 a; float ao; float rough; float metal = 0.0; float det = 1.0;
	if (use_palette) {
		vec3 d = texture(orm_tex, UV * 5.0).rgb;
		vec4 mr = pal_mr[vid];
		float blot = texture(noise_tex, op.xy * 1.7 + op.z).r;
		a = pal_color[vid].rgb * mix(0.62, 1.22, d.g * 0.55 + blot * 0.45);
		float wear = clamp(COLOR.r * 1.3 - 0.12 + (blot - 0.5) * 0.3, 0.0, 1.0);
		a = mix(a, mix(a * 1.8, vec3(0.55, 0.52, 0.50), mr.x), wear * mix(0.35, 0.75, mr.x));
		a = mix(a, vec3(0.13, 0.055, 0.025), mr.x * smoothstep(0.52, 0.80, blot) * 0.65);     // ferrugem
		rough = clamp(mr.y + (d.g - 0.5) * 0.3 + mr.x * smoothstep(0.52, 0.80, blot) * 0.3, 0.06, 1.0);
		metal = mr.x * (1.0 - smoothstep(0.52, 0.80, blot) * 0.6);
		ao = d.r;
		NORMAL_MAP = texture(normal_tex, UV * 5.0).rgb; det = mr.z;
		if (vid == 5) { glow += glow_color.rgb * (2.2 + 1.2 * sin(TIME * 3.1)); }
	} else {
		a = texture(albedo_tex, UV).rgb;
		vec3 orm = texture(orm_tex, UV).rgb;
		a = mix(a, vec3(dot(a, vec3(0.299, 0.587, 0.114))), desaturate) * tint.rgb;
		a = mix(a, paint_color.rgb, orm.b * paint);
		ao = orm.r; rough = mix(orm.g, 0.82, orm.b * paint * 0.6);
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		RIM = 0.16; RIM_TINT = 0.6;
	}
	float up_n = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5, 0.0, 1.0);
	float wet = g_wetness * mix(0.45, 1.0, up_n);
	ALBEDO = mix(a * mix(1.0, 0.72, wet) * mix(0.42, 1.0, COLOR.g), vec3(0.004, 0.004, 0.010), shade);
	AO = ao * COLOR.g; AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = mix(rough, rough * 0.60, wet);
	METALLIC = metal * (1.0 - shade);
	SPECULAR = mix(0.45, 0.15, shade);
	NORMAL_MAP_DEPTH = det;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION = glow * (1.0 - shade * 0.4) + shadow_color.rgb * edge * shade * 1.6 + flash_color.rgb * flash * (0.30 + 2.1 * edge) + aura.rgb * aura.a * (edge * 2.4 + 0.05);
}
