extends SceneTree
## Gera res://data/weapons/*.tres com os valores do prototipo original e os tempos medidos nas animacoes.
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
		var err := ResourceSaver.save(w, "res://data/weapons/%s.tres" % id)
		print(id, " ", "ok" if err == OK else "ERRO %d" % err, " dps=%.0f" % w.dps())
	quit()
