extends SceneTree
## Gera todos os materiais do projeto (res://materials/*.tres).
## Uso: godot --headless --path . -s res://tools/build_materials.gd
## Os nomes batem com os materiais dos .glb; quem faz a troca e' o tools/post_import.gd.

const H := "res://assets/hero/tex/"
const E := "res://assets/env/tex/"
const P := "res://assets/env/props/tex/"
const NOISE := "res://assets/fx/noise.png"
var total := 0

func shader_mat(shader: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	for k: String in params: m.set_shader_parameter(k, params[k])
	return m

func save(m: Material, id: String) -> void:
	m.resource_name = id
	var err := ResourceSaver.save(m, "res://materials/%s.tres" % id)
	if err: push_error("falha ao salvar %s (%d)" % [id, err])
	total += 1

func hero_tex(id: String, extra := {}) -> Dictionary:
	var d := {"albedo_tex": load(H + id + "_albedo.png"), "normal_tex": load(H + id + "_normal.png"), "orm_tex": load(H + id + "_orm.png")}
	d.merge(extra)
	return d

func env(id: String, tex: String, extra := {}, dir := E) -> void:
	var d := {"albedo_tex": load(dir + tex + "_diff.jpg"), "normal_tex": load(dir + tex + "_nor.jpg"), "arm_tex": load(dir + tex + "_arm.jpg"), "noise_tex": load(NOISE)}
	d.merge(extra, true)
	save(shader_mat("env_pbr", d), id)

func _init() -> void:
	_hero()
	_weapons_and_dummies()
	_environment()
	_props()
	_effects()
	_monsters()
	_magic()
	print("materiais gerados: ", total)
	quit()

func _hero() -> void:
	save(shader_mat("hero_skin", hero_tex("skin")), "skin")
	save(shader_mat("hero_cloth", hero_tex("casual", {"absorb": .22, "wet_rough": .5, "backlight_amount": .12, "rim_amount": .12, "specular": .35})), "casual")
	save(shader_mat("hero_cloth", hero_tex("suit", {"absorb": .3, "wet_rough": .5, "rim_amount": .25, "specular": .35})), "suit")
	save(shader_mat("hero_cloth", hero_tex("coat", {"absorb": .15, "wet_rough": .30, "use_lining": true, "rim_amount": .2, "normal_strength": 1.1})), "coat")
	save(shader_mat("hero_cloth", hero_tex("boots", {"absorb": .2, "wet_rough": .28})), "boots")
	save(shader_mat("hero_cloth", hero_tex("gloves", {"absorb": .2, "wet_rough": .3})), "gloves")
	save(shader_mat("hero_cloth", {"albedo_tex": load(H + "leather_albedo.jpg"), "normal_tex": load(H + "leather_normal.jpg"), "orm_tex": load(H + "leather_orm.jpg"), "uv_scale": 1.6, "tint": Color(.62, .46, .40), "absorb": .3, "wet_rough": .34}), "leather_brown")
	save(shader_mat("hero_cloth", {"tint": Color(.03, .03, .035), "roughness_mul": .75, "absorb": .1}), "briefs")
	for h: Array in [["hair_long", 2048, .38], ["hair_mid", 1024, .40], ["hair_short", 1024, .42]]:
		save(shader_mat("hero_hair", {"albedo_tex": load(H + h[0] + "_albedo.png"), "normal_tex": load(H + h[0] + "_normal.png"), "tex_size": Vector2(h[1], h[1]), "scissor": h[2]}), h[0])
	var eye := StandardMaterial3D.new()
	eye.albedo_texture = load(H + "eye_albedo.png")
	eye.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	eye.alpha_scissor_threshold = .5
	eye.roughness = .06
	eye.metallic_specular = .8
	save(eye, "eye")
	for n: String in ["brow", "lash"]:
		var b := StandardMaterial3D.new()
		b.albedo_texture = load(H + n + "_albedo.png")
		b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		b.alpha_scissor_threshold = .35
		b.cull_mode = BaseMaterial3D.CULL_DISABLED
		b.roughness = .7
		save(b, n)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(.42, .40, .37)
	metal.metallic = 1.0
	metal.roughness = .34
	save(metal, "metal_dark")

func _weapons_and_dummies() -> void:
	# paleta: aco, fio, escuro, ouro, couro, gema, runas, madeira, marfim, cromo, preto, corda, pano, palha, ferro, vermelho
	var colors := PackedColorArray([Color(.50, .51, .54), Color(.80, .81, .84), Color(.075, .075, .085), Color(.52, .36, .17), Color(.055, .030, .022), Color(.45, .01, .03), Color(.05, .012, .016), Color(.17, .075, .035), Color(.74, .68, .56), Color(.80, .81, .83), Color(.028, .028, .032), Color(.36, .27, .16), Color(.42, .36, .26), Color(.55, .43, .20), Color(.12, .115, .11), Color(.35, .03, .04)])
	var props := PackedVector4Array([Vector4(1, .30, .5, 0), Vector4(1, .16, .25, 0), Vector4(1, .40, .6, 0), Vector4(1, .32, .4, 0), Vector4(0, .62, .9, 0), Vector4(0, .08, 0, 1), Vector4(1, .34, .2, 1), Vector4(0, .42, .5, 0), Vector4(0, .38, .2, 0), Vector4(1, .13, .2, 0), Vector4(1, .32, .3, 0), Vector4(0, .9, 1, 0), Vector4(0, .92, 1, 0), Vector4(0, .85, .6, 0), Vector4(1, .55, 1, 0), Vector4(0, .7, .6, 0)])
	var dn: Texture2D = load("res://assets/weapons/metal_normal.png")
	var da: Texture2D = load("res://assets/weapons/metal_orm.png")
	save(shader_mat("weapon", {"pal_color": colors, "pal_mr": props, "runes_tex": load("res://assets/weapons/runes.png"), "detail_normal": dn, "detail_orm": da}), "weapon")
	var dpal := colors.duplicate()
	dpal[4] = Color(.10, .055, .035); dpal[11] = Color(.40, .30, .18); dpal[13] = Color(.60, .46, .20); dpal[14] = Color(.20, .19, .185); dpal[15] = Color(.42, .035, .045)
	save(shader_mat("dummy", {"use_palette": true, "pal_color": dpal, "pal_mr": props, "normal_tex": dn, "arm_tex": da, "noise_tex": load(NOISE)}), "dm_pal")
	for t: Array in [["dm_burlap", "hessian", Color(.80, .72, .62), Vector2(2.2, 2.2), .45], ["dm_wood", "wood", Color(.80, .66, .55), Vector2(1.1, 1.1), .4], ["dm_stone", "stone_trim", Color(.42, .41, .42), Vector2(.8, .8), .35]]:
		save(shader_mat("dummy", {"albedo_tex": load(E + t[1] + "_diff.jpg"), "normal_tex": load(E + t[1] + "_nor.jpg"), "arm_tex": load(E + t[1] + "_arm.jpg"), "noise_tex": load(NOISE), "tint": t[2], "uv_scale": t[3], "absorb": t[4]}), t[0])

## Magias, portal e especiais (scripts/fx/spell_fx.gd busca estes nomes).
func _magic() -> void:
	var noise: Texture2D = load(NOISE)
	var runes: Texture2D = load("res://assets/weapons/runes.png")
	save(shader_mat("sigil", {"noise_tex": noise, "runes_tex": runes}), "sigil")
	for id: String in ["ground_mark", "pillar", "bolt", "orb", "eclipse", "shock", "ribbon", "glass", "abyss"]: save(shader_mat(id, {"noise_tex": noise}), id)
	# corpos das magias: sangue coagulado, aco lunar e pedra negra
	save(shader_mat("fx_mesh", {"noise_tex": noise, "body": Color(.050, .004, .008), "gloss": .95, "veins": .55, "span": 2.4}), "fx_thorn")
	save(shader_mat("fx_mesh", {"noise_tex": noise, "body": Color(.060, .004, .010), "gloss": 1.0, "veins": 1.0, "span": 3.0, "rises": false}), "fx_lance")
	save(shader_mat("fx_mesh", {"noise_tex": noise, "body": Color(.040, .004, .008), "gloss": .8, "veins": .8, "span": 1.0, "rises": false}), "fx_chain")
	save(shader_mat("fx_mesh", {"noise_tex": noise, "body": Color(.10, .12, .16), "gloss": .9, "veins": 1.2, "span": 1.0, "rises": false}), "fx_moon")
	save(shader_mat("fx_mesh", {"noise_tex": noise, "body": Color(.018, .018, .024), "gloss": .55, "veins": .55, "glow": .34, "span": 5.6}), "fx_spire")
	save(shader_mat("wisp", {"noise_tex": noise, "energy": 2.6, "dark": 0.0}), "wisp_fire")
	save(shader_mat("wisp", {"noise_tex": noise, "energy": 1.5, "dark": 1.0, "soft": .7}), "wisp_shade")
	save(shader_mat("blood", {}), "blood")
	save(shader_mat("raven", {}), "raven")
	save(shader_mat("gate", {"noise_tex": noise}), "gate")
	for m: Array in [["petal", .55, Color(1, 1, 1)], ["raven_flat", .7, Color(.02, .02, .03)], ["rubble", .9, Color(1, 1, 1)]]:
		var s := StandardMaterial3D.new()
		s.vertex_color_use_as_albedo = m[0] != "raven_flat"
		s.albedo_color = m[2]
		s.roughness = m[1]
		s.cull_mode = BaseMaterial3D.CULL_DISABLED
		s.disable_receive_shadows = true
		save(s, m[0])
	# pedra do portal: a mesma paleta do equipamento dos monstros, mais escura e molhada
	var stone := load("res://materials/mon_gear.tres").duplicate() as ShaderMaterial
	var pal: PackedColorArray = stone.get_shader_parameter("pal_color")
	pal[2] = Color(.050, .050, .058)
	stone.set_shader_parameter("pal_color", pal)
	stone.set_shader_parameter("height", 6.5)
	save(stone, "portal_stone")

func _monsters() -> void:
	const T := "res://assets/monsters/tex/"
	for k: String in ["orc", "goblin"]:
		save(shader_mat("monster", {"albedo_tex": load(T + k + "_albedo.png"), "normal_tex": load(T + k + "_normal.png"), "orm_tex": load(T + k + "_orm.png"), "noise_tex": load(NOISE), "height": 1.94 if k == "orc" else 1.33, "desaturate": 0.24, "tint": Color(.58, .65, .55) if k == "orc" else Color(.64, .69, .52)}), "mon_" + k)
	save(shader_mat("monster_eye", {"tex": load(T + "eye.png")}), "mon_eye")
	# paleta: aco, fio, escuro, ouro, couro, gema, runas, madeira, marfim, cromo, preto, corda, pano, palha, ferro, vermelho
	var colors := PackedColorArray([Color(.40, .40, .42), Color(.72, .72, .74), Color(.050, .050, .060), Color(.42, .29, .13), Color(.105, .058, .036), Color(.45, .04, .02), Color(.05, .012, .016), Color(.150, .085, .048), Color(.62, .54, .39), Color(.70, .71, .73), Color(.020, .018, .021), Color(.26, .19, .11), Color(.150, .125, .100), Color(.42, .33, .17), Color(.105, .100, .098), Color(.155, .012, .020)])
	var props := PackedVector4Array([Vector4(1, .36, .6, 0), Vector4(1, .20, .3, 0), Vector4(1, .44, .7, 0), Vector4(1, .36, .5, 0), Vector4(0, .62, 1, 0), Vector4(0, .08, 0, 1), Vector4(1, .34, .2, 1), Vector4(0, .74, 1, 0), Vector4(0, .42, .5, 0), Vector4(1, .16, .2, 0), Vector4(0, .72, .8, 0), Vector4(0, .9, 1, 0), Vector4(0, .92, 1, 0), Vector4(0, .85, .8, 0), Vector4(1, .55, 1, 0), Vector4(0, .82, .9, 0)])
	save(shader_mat("monster", {"use_palette": true, "pal_color": colors, "pal_mr": props, "normal_tex": load("res://assets/weapons/metal_normal.png"), "orm_tex": load("res://assets/weapons/metal_orm.png"), "noise_tex": load(NOISE)}), "mon_gear")

func _environment() -> void:
	var noise: Texture2D = load(NOISE)
	# predios escaneados: reboco laranja do original levado para um cinza frio e sujo
	env("fac_plaster", "fac_plaster", {"tint": Color(.62, .58, .60), "desaturate": .72, "grime": .85, "wet_rough": .30})
	env("fac_trim1", "fac_trim_01", {"tint": Color(.66, .64, .64), "desaturate": .45, "grime": .7})
	env("fac_trim2", "fac_trim_02", {"tint": Color(.66, .64, .64), "desaturate": .45, "grime": .7})
	env("fac_objects", "fac_objects", {"tint": Color(.62, .60, .60), "desaturate": .35, "grime": .4})
	save(shader_mat("window", {}), "fac_glass")
	# catedral
	env("cath_wall", "stone_wall", {"tint": Color(.50, .51, .56), "desaturate": .62, "uv_scale": Vector2(.26, .26), "vertex_ao": 1.0, "edge_wear": .35, "grime": .85, "normal_strength": 1.35})
	env("cath_trim", "stone_trim", {"tint": Color(.44, .44, .48), "desaturate": .6, "uv_scale": Vector2(.42, .42), "vertex_ao": 1.0, "edge_wear": .55, "grime": .7, "normal_strength": 1.2})
	env("cath_roof", "slate", {"tint": Color(.50, .54, .62), "uv_scale": Vector2(.45, .45), "vertex_ao": 1.0, "grime": .4})
	env("cath_iron", "rust", {"tint": Color(.10, .10, .11), "desaturate": .8, "vertex_ao": 1.0, "metal_mul": .6, "grime": .2})
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(.004, .004, .006)
	dark.roughness = 1.0
	dark.metallic_specular = 0.0
	save(dark, "cath_dark")
	save(shader_mat("stained_glass", {"tex": load(E + "rose_glass.png"), "noise_tex": noise, "energy": 5.0}), "cath_rose")
	save(shader_mat("stained_glass", {"tex": load(E + "lancet_glass.png"), "noise_tex": noise, "energy": 1.5}), "cath_lancet")
	# praca e calcadas
	save(shader_mat("ground", {"albedo_tex": load(E + "cobble_diff.jpg"), "normal_tex": load(E + "cobble_nor.jpg"), "arm_tex": load(E + "cobble_arm.jpg"), "height_tex": load(E + "cobble_disp.jpg"), "noise_tex": noise, "ripple_tex": load("res://assets/fx/ripples.png")}), "ground")
	env("st_granite", "granite", {"tint": Color(.74, .74, .78), "desaturate": .5, "uv_scale": Vector2(1, 1), "vertex_ao": 1.0, "grime": .1, "wet_rough": .12, "porosity": .5})
	env("st_curb", "stone_trim", {"tint": Color(.42, .42, .45), "desaturate": .6, "vertex_ao": 1.0, "edge_wear": .4, "grime": .3, "wet_rough": .16})
	env("st_brick", "brick", {"tint": Color(.72, .66, .68), "desaturate": .25, "vertex_ao": 1.0, "grime": .6, "normal_strength": 1.3})
	env("st_coping", "stone_trim", {"tint": Color(.46, .45, .48), "desaturate": .6, "vertex_ao": 1.0, "edge_wear": .5, "grime": .5})
	env("st_iron", "rust", {"tint": Color(.10, .10, .11), "desaturate": .8, "metal_mul": .6})
	var cable := StandardMaterial3D.new()
	cable.albedo_color = Color(.012, .012, .014)
	cable.roughness = .45
	save(cable, "st_cable")
	save(shader_mat("skyline", {}), "st_skyline")
	save(shader_mat("coals", {"noise_tex": noise}), "st_coals")
	save(shader_mat("flame", {"noise_tex": noise}), "flame")
	save(shader_mat("light_cone", {"noise_tex": noise}), "light_cone")
	save(shader_mat("rain", {"tex": load("res://assets/fx/raindrop.png")}), "rain")
	save(shader_mat("splash", {}), "splash")

func _props() -> void:
	for f in DirAccess.get_files_at(P):
		if not f.ends_with(".json"): continue
		var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(P + f))
		for id: String in man:
			var m: Dictionary = man[id]
			if id.ends_with("_glass") or id.ends_with("_bulb"):
				save(shader_mat("lamp_glass", {"is_bulb": id.ends_with("_bulb"), "energy": 9.0 if id.ends_with("_bulb") else 3.4}), id)
				continue
			if m.diff == null or not ResourceLoader.exists(P + String(m.diff)): continue
			if m.alpha != "OPAQUE":
				var s := StandardMaterial3D.new()
				s.albedo_texture = load(P + String(m.diff))
				s.normal_enabled = true
				s.normal_texture = load(P + String(m.nor))
				s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				s.cull_mode = BaseMaterial3D.CULL_DISABLED
				s.metallic = .6
				s.roughness = .55
				save(s, id)
				continue
			var extra := {"grime": .25, "porosity": .35, "wet_rough": .18, "tint": Color(.82, .82, .86)}
			if id.contains("statue"): extra = {"grime": .75, "porosity": .45, "wet_rough": .24, "tint": Color(.50, .51, .56), "desaturate": .5}
			elif id.contains("castle_door"): extra = {"grime": .3, "porosity": .4, "tint": Color(.80, .66, .58), "wet_rough": .3}
			elif id.contains("covered_car"): extra = {"grime": .35, "porosity": .45, "tint": Color(.52, .52, .56), "wet_rough": .3, "desaturate": .4}
			elif id.contains("fire_escape"): extra = {"grime": .2, "porosity": .2, "tint": Color(.45, .45, .5), "wet_rough": .25}
			env(id, id, extra, P)

func _effects() -> void:
	var fx := "res://assets/fx/"
	var noise: Texture2D = load(NOISE)
	save(shader_mat("blade_trail", {"tex": load(fx + "slash.png")}), "blade_trail")
	save(shader_mat("crescent", {"tex": load(fx + "slash.png"), "noise_tex": noise}), "crescent")
	save(shader_mat("ghost", {}), "ghost")
	save(shader_mat("beam", {}), "beam")
	save(shader_mat("fx_particle", {}), "fx_particle")
	for t: Array in [["flare", 4.0], ["impact", 3.2], ["ring", 2.2], ["glow", 2.0]]:
		save(shader_mat("fx_sprite", {"tex": load(fx + t[0] + ".png"), "energy": t[1]}), "fx_" + String(t[0]))
	var straw := StandardMaterial3D.new()
	straw.vertex_color_use_as_albedo = true
	straw.cull_mode = BaseMaterial3D.CULL_DISABLED
	straw.roughness = 0.9
	save(straw, "fx_straw")
	var smoke := StandardMaterial3D.new()
	smoke.albedo_texture = load(fx + "smoke.png")
	smoke.vertex_color_use_as_albedo = true
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	smoke.roughness = 1.0
	smoke.disable_receive_shadows = true
	smoke.proximity_fade_enabled = true
	smoke.proximity_fade_distance = 0.4
	save(smoke, "fx_smoke")
	var drop := StandardMaterial3D.new()
	drop.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.vertex_color_use_as_albedo = true
	drop.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop.albedo_color = Color(0.55, 0.66, 0.88, 0.55)
	drop.cull_mode = BaseMaterial3D.CULL_DISABLED
	save(drop, "fx_drop")
