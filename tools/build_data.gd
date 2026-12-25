extends SceneTree
## Gera res://data/weapons/*.tres: espadas com os valores do prototipo original e os tres focos do mago.
## Os tempos dos clipes foram medidos no pico de velocidade das maos.
## Uso: godot --headless --path . -s res://tools/build_data.gd

func attack(id: String, p: Dictionary) -> AttackData:
	var a := AttackData.new()
	a.id = id
	for k: String in p: a.set(k, p[k])
	return a

# clipe: [t_from, t_hit, t_to] - t_hit e' o pico de velocidade da ponta da lamina passando pela frente
const CLIPS := {
	"sword_regular_a": [.11, .245, .42], "sword_regular_b": [.10, .262, .44], "sword_regular_c": [.46, .68, 1.10], "sword_attack": [.40, .555, .98],
	"sword_dash_rm": [.20, .315, .62], "two_handed_horizontal_swing": [.38, .605, 1.02], "two_handed_overhead_slam": [.46, .735, 1.12]}

func clip(n: String, extra := {}) -> Dictionary:
	var d := {"clip": StringName(n), "t_from": CLIPS[n][0], "t_hit": CLIPS[n][1], "t_to": CLIPS[n][2]}
	d.merge(extra, true)
	return d

func _init() -> void:
	var specs := {
		"sword_1m": {"display_name": "Espada 1M", "mesh_name": "sword_1m", "length": 1.18, "attack_range": 2.85, "dash_range": 3.55, "damage_mult": .85, "speed_mult": .8, "arc_radius": 2.15, "hitstop": .016, "shake": .06, "left_grip": 0.0, "blade_from": .20,
			"description": "Lâmina reta de uma mão. Golpes rápidos e recuperação curta: ideal para manter o contador de acertos vivo.", "swing_sfx": &"swing_light", "hit_sfx": &"hit_blade", "idle_clip": &"idle_sword"},
		"sword_2m": {"display_name": "Espada 2M", "mesh_name": "sword_2m", "length": 1.9, "attack_range": 3.5, "dash_range": 4.15, "damage_mult": 1.25, "speed_mult": 1.12, "arc_radius": 2.85, "hitstop": .028, "shake": .13, "two_handed": true, "left_grip": -.17, "blade_from": .30,
			"description": "Montante de duas mãos com runas carmesim. Equilíbrio entre alcance, peso e velocidade.", "swing_sfx": &"swing_mid", "hit_sfx": &"hit_blade", "idle_clip": &"idle_two_hand"},
		"sword_heavy": {"display_name": "Espada Pesada", "mesh_name": "sword_heavy", "length": 2.55, "attack_range": 4.25, "dash_range": 4.8, "damage_mult": 1.75, "speed_mult": 1.52, "arc_radius": 3.45, "hitstop": .052, "shake": .24, "two_handed": true, "heavy": true, "combo_grace": .35, "left_grip": -.24, "blade_from": .40, "guard_hand": Vector3(-.24, .10, .24), "guard_blade": Vector3(-.10, .50, -.86), "guard_edge": Vector3(0, .8, .6), "guard_twist": -.2, "guard_two_hands": false,
			"description": "Colosso de aço negro acorrentado. Lento, mas todo golpe é pesado e lança os alvos mais alto.", "swing_sfx": &"swing_heavy", "hit_sfx": &"hit_heavy", "idle_clip": &"idle_sword"}}
	for id: String in specs:
		var w := WeaponData.new()
		w.id = id
		for k: String in specs[id]: w.set(k, specs[id][k])
		var h := w.heavy
		var one := id == "sword_1m"
		var k := &"heavy" if h else &""
		var c1 := clip("sword_attack") if one else (clip("two_handed_horizontal_swing", {"recover": .5}) if h else clip("sword_regular_a"))
		var c3 := clip("sword_regular_c", {"recover": .55}) if one else clip("two_handed_overhead_slam", {"recover": .6 if h else .5})
		var base1 := {"duration": .24, "damage": 22, "arc_cos": .08, "kind": k, "lunge": .55 if h else .42, "color": Color("dce6ff")}
		var base2 := {"duration": .24, "damage": 26, "arc_cos": .02, "kind": k, "lunge": .55 if h else .42, "color": Color("c3d6ff")}
		var base3 := {"duration": .34, "damage": 44, "range_bonus": .45, "arc_cos": -.1, "kind": &"heavy", "lift": 3.8 if h else 2.4, "lunge": .55 if h else .42, "color": Color("ff5a6f"), "trail_width": 1.25, "crescent": h, "crescent_tilt": 90.0}
		base1.merge(c1)
		base2.merge(clip("sword_regular_b"))
		base3.merge(c3)
		w.combo = [attack("slash1", base1), attack("slash2", base2), attack("slash3", base3)]
		w.starter = attack("starter", clip("sword_dash_rm", {"duration": .24, "damage": 30, "use_dash_range": true, "arc_cos": .2, "kind": &"starter", "lift": 4.8 if h else 3.4, "lunge": 1.55 if h else 1.35, "color": Color("7acbff"), "trail_width": 1.2, "crescent": true, "crescent_tilt": 188.0, "crescent_scale": 1.1, "recover": .45}))
		w.launcher = attack("launcher", clip("sword_regular_a", {"duration": .34, "damage": 36, "range_bonus": .45, "arc_cos": 0.0, "kind": &"heavy", "lift": 10.2 if h else 8.8, "lunge": 0.0, "color": Color("ff6b7d"), "trail_width": 1.3, "crescent": true, "crescent_tilt": -72.0, "crescent_scale": 1.05, "recover": .5}))
		w.spin = attack("spin", clip("sword_regular_b", {"t_from": .17, "t_hit": .27, "t_to": .34, "duration": .42, "damage": 44, "range_bonus": .65, "arc_cos": -1.0, "kind": &"heavy", "lift": 1.8, "lunge": 0.0, "color": Color("9ec5ff"), "trail_width": 1.3, "body_spin": -1.0, "crescent": true, "crescent_scale": 1.0, "recover": .45, "hit_fraction": .3}))
		var cq := clip("sword_attack") if one else (clip("two_handed_horizontal_swing", {"recover": .5}) if h else clip("sword_regular_a"))
		cq.merge({"duration": .32, "damage": 42, "kind": &"heavy", "lift": 2.5, "lunge": 0.0, "color": Color("ff4f68"), "trail_width": 1.4})
		w.wave = attack("wave", cq)
		w.kind_label = "Pesada" if h else ("Uma mão" if one else "Duas mãos")
		var err := ResourceSaver.save(w, "res://data/weapons/%s.tres" % id)
		print(id, " ", "ok" if err == OK else "ERRO %d" % err, " dps=%.0f" % w.dps())
	_mage()
	quit()

# --- focos do mago ------------------------------------------------------------------
## [clipe, inicio, impacto, fim]
const CAST := {
	"golpe_a": ["staff_combo", .10, .43, .66], "golpe_b": ["staff_combo", .70, 1.00, 1.50], "baque": ["staff_slam", .40, .72, 1.15], "estocada": ["spear_thrust", .20, .42, .95], "erguer": ["staff_raise", 1.08, 1.50, 1.62], "lancar": ["staff_throw", .36, .62, 1.10], "arremesso": ["power_burst", 1.70, 2.22, 3.00],
	"soco": ["ring_thrust", .05, .20, .55], "leque": ["ring_sweep", .10, .23, .44], "volta": ["ring_back", .10, .25, .50], "chao": ["ground_pound", .20, .60, 1.00], "abrir": ["arms_wide", .08, .30, .60], "estalo": ["cast_snap", .12, .52, .66], "elevar": ["cast_raise", .15, .50, .66], "dardo": ["ring_hurl", 1.70, 2.22, 2.90],
	"garra": ["claw_hook", .06, .23, .46], "rasgo": ["claw_down", .36, .60, 1.05], "palma": ["palm", .06, .26, .66], "talho": ["claw_slam", .16, .38, .80], "ceu": ["call_sky", .55, .96, 1.50], "sumir": ["palm", .02, .12, .45], "agarrar": ["grasp", .12, .40, .66]}

func spell(id: String, cast: String, dur: float, dmg: int, p: Dictionary) -> AttackData:
	var c: Array = CAST[cast]
	var d := {"spell": StringName(id), "clip": StringName(c[0]), "t_from": c[1], "t_hit": c[2], "t_to": c[3], "duration": dur, "damage": dmg, "lunge": 0.0, "hit_fraction": .45, "recover": .42}
	d.merge(p, true)
	return attack(p.get("id", id), d)

func _mage() -> void:
	var foci := {
		"staff": {"display_name": "Cajado do Eclipse", "theme_name": "Lua", "kind_label": "Lua  ·  longo alcance e área", "color": Color("a9c8ff"), "mesh_name": "cajado", "damage_mult": 1.03, "two_handed": true, "left_grip": -.34, "idle_clip": &"polearm_idle", "hitstop": .018, "shake": .10, "attack_range": 14.0, "bars": PackedFloat32Array([.62, 1.0, .42, .60]),
			"guard_hand": Vector3(-.30, -.06, .20), "guard_blade": Vector3(-.05, 1.0, .10), "guard_edge": Vector3(1, 0, 0), "guard_two_hands": false,
			"description": "A lua obedece. Crescentes que atravessam a fila, luas que aparam golpes e um sol negro que arrasta todos para o mesmo ponto.",
			"combo": [spell("lua", "golpe_a", .44, 26, {"id": "lua1", "radius": .85, "reach": 17.0, "crescent_tilt": 24.0}), spell("lua", "golpe_b", .44, 26, {"id": "lua2", "radius": .85, "reach": 17.0, "crescent_tilt": -28.0}), spell("plenilunio", "baque", .62, 52, {"radius": 2.7, "reach": 14.0, "kind": &"heavy", "lift": 3.4, "recover": .5})],
			"starter": spell("minguante", "golpe_a", .36, 34, {"radius": 3.5, "arc_cos": -1.0, "kind": &"starter", "lift": 3.4, "body_spin": 1.0}),
			"channel": spell("luar", "estocada", .12, 9, {"radius": .35, "reach": 17.0, "kind": &"gun", "display_name": "Raio de Luar"}),
			"skills": [
				spell("colunas", "estocada", .50, 42, {"display_name": "Colunas de Luar", "icon": "m1", "cooldown": 4.0, "radius": 1.9, "reach": 12.0, "count": 3, "kind": &"heavy", "lift": 8.8}),
				spell("orbita", "erguer", .45, 14, {"display_name": "Órbita Lunar", "icon": "m2", "cooldown": 9.0, "radius": 2.5, "arc_cos": -1.0, "count": 3}),
				spell("vitrais", "erguer", .50, 15, {"display_name": "Chuva de Vitrais", "icon": "m3", "cooldown": 8.0, "radius": 4.2, "reach": 15.0, "count": 14}),
				spell("eclipse", "arremesso", .60, 62, {"display_name": "Sol Negro", "icon": "m4", "cooldown": 11.0, "radius": 6.0, "reach": 15.0, "kind": &"heavy", "lift": 6.0, "recover": .6})]},
		"ring": {"display_name": "Anel da Rosa", "theme_name": "Sangue", "kind_label": "Sangue  ·  rápido, devolve vida", "color": Color("ff1c34"), "mesh_name": "anel", "damage_mult": 1.07, "idle_clip": &"idle_a", "aim_clip": &"cast_hold", "hitstop": .016, "shake": .09, "attack_range": 11.0, "bars": PackedFloat32Array([.58, .78, .78, .48]),
			"description": "Uma rosa de ferro que bebe quem fere. Agulhas que perseguem, espinhos que brotam do chão e correntes que não soltam.",
			"combo": [spell("agulhas", "soco", .32, 9, {"id": "agulhas1", "count": 3, "reach": 15.0}), spell("agulhas", "leque", .34, 9, {"id": "agulhas2", "count": 4, "reach": 15.0}), spell("chicote", "volta", .42, 32, {"radius": 4.7, "arc_cos": .25, "crescent_tilt": 8.0, "lift": 1.2}), spell("espinhal", "chao", .60, 46, {"radius": .9, "reach": 8.0, "kind": &"heavy", "lift": 5.0, "recover": .5})],
			"starter": spell("rosa", "abrir", .34, 34, {"radius": 3.3, "arc_cos": -1.0, "kind": &"starter", "lift": 3.2}),
			"channel": spell("agulha", "soco", .13, 10, {"reach": 18.0, "kind": &"gun", "display_name": "Agulhas"}),
			"skills": [
				spell("empalar", "estalo", .46, 48, {"display_name": "Empalar", "icon": "b1", "cooldown": 4.2, "radius": 2.8, "reach": 13.0, "kind": &"heavy", "lift": 9.2}),
				spell("valsa", "abrir", .50, 27, {"display_name": "Valsa Carmesim", "icon": "b2", "cooldown": 5.5, "radius": 4.8, "arc_cos": -1.0, "body_spin": 1.0, "lift": 1.5}),
				spell("correntes", "elevar", .48, 9, {"display_name": "Correntes do Penitente", "icon": "b3", "cooldown": 10.0, "radius": 5.0, "reach": 14.0, "count": 6, "kind": &"tick"}),
				spell("lanca", "dardo", .56, 92, {"display_name": "Lança Escarlate", "icon": "b4", "cooldown": 8.0, "radius": 3.0, "reach": 24.0, "kind": &"heavy", "lift": 3.0, "recover": .6})]},
		"glove": {"display_name": "Manopla da Tempestade", "theme_name": "Tempestade", "kind_label": "Tempestade  ·  curta distância, absorve dano", "color": Color("a865ff"), "mesh_name": "luva", "damage_mult": 1.05, "guard": 0.18, "idle_clip": &"claw_idle", "aim_clip": &"grasp_hold", "hitstop": .026, "shake": .15, "attack_range": 3.4, "bars": PackedFloat32Array([.80, .46, .70, .82]),
			"description": "Garras de ferro e trovão que absorvem parte dos golpes. A descarga salta entre inimigos e a Mão do Abismo fecha o que sobrar.",
			"combo": [spell("garra", "garra", .30, 28, {"id": "garra1", "radius": 3.3, "arc_cos": .20, "crescent_tilt": 14.0, "lunge": .9}), spell("garra", "rasgo", .32, 30, {"id": "garra2", "radius": 3.3, "arc_cos": .20, "crescent_tilt": 104.0, "lunge": .7}), spell("palma", "palma", .38, 36, {"radius": 5.4, "arc_cos": .62, "kind": &"heavy", "lift": 1.6, "lunge": .4}), spell("trovao", "chao", .60, 54, {"radius": 3.8, "arc_cos": -1.0, "kind": &"heavy", "lift": 4.4, "recover": .5})],
			"starter": spell("investida", "talho", .32, 36, {"radius": 4.6, "arc_cos": .45, "kind": &"starter", "lift": 3.4, "lunge": 2.6}),
			"channel": spell("arco", "palma", .12, 8, {"reach": 11.0, "count": 3, "kind": &"gun", "display_name": "Arco Voltaico"}),
			"skills": [
				spell("raio", "ceu", .46, 56, {"display_name": "Queda do Raio", "icon": "t1", "cooldown": 4.0, "radius": 2.5, "reach": 14.0, "kind": &"heavy", "lift": 8.8}),
				spell("passo", "sumir", .26, 42, {"display_name": "Passo do Trovão", "icon": "t2", "cooldown": 5.0, "radius": 1.3, "reach": 8.0, "arc_cos": -1.0, "hit_fraction": .3}),
				spell("gaiola", "chao", .55, 13, {"display_name": "Gaiola de Raios", "icon": "t3", "cooldown": 10.0, "radius": 4.6, "arc_cos": -1.0, "kind": &"tick"}),
				spell("abismo", "agarrar", .55, 90, {"display_name": "Mão do Abismo", "icon": "t4", "cooldown": 9.0, "radius": 3.3, "reach": 12.0, "kind": &"heavy", "lift": 5.0})]}}
	for id: String in foci:
		var w := WeaponData.new()
		w.id = id
		w.class_id = &"mago"
		for k: String in foci[id]:
			if k in ["combo", "skills"]:
				var list: Array[AttackData] = []
				list.assign(foci[id][k])
				w.set(k, list)
			else: w.set(k, foci[id][k])
		for a in w.all_attacks(): a.color = w.color
		var err := ResourceSaver.save(w, "res://data/weapons/%s.tres" % id)
		print(id, " ", "ok" if err == OK else "ERRO %d" % err, " dps=%.0f" % w.dps())
