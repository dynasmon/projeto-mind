extends SceneTree
## Gera res://data/enemies/*.tres, uma classe de inimigo por arquivo.
## Uso: godot --headless --path . -s res://tools/build_enemies.gd
## A altura da sola e a ponta das armas sao medidas nos proprios modelos.

func hit(id: String, clip: String, times: Array, p: Dictionary) -> EnemyAttack:
	var a := EnemyAttack.new()
	a.id = id
	a.clip = clip
	a.t_from = times[0]
	a.t_peak = times[1]
	a.t_hit = times[2]
	a.t_to = times[3]
	for k: String in p: a.set(k, p[k])
	return a

## Vertice mais baixo dos pes e vertice mais distante do punho em cada arma, na pose de repouso.
func measure(d: EnemyData) -> void:
	var n: Node = (load("res://assets/monsters/%s.glb" % d.model) as PackedScene).instantiate()
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	var names := {}
	for i in mi.skin.get_bind_count(): names[i] = String(mi.skin.get_bind_name(i))
	var low := 9.0
	var tips := {"weapon_r": Vector3.ZERO, "weapon_l": Vector3.ZERO}
	for s in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var k := b.size() / v.size()
		for i in v.size():
			for j in k:
				if w[i * k + j] < 0.9: continue
				var bone: String = names[b[i * k + j]]
				if bone.begins_with("foot") or bone.begins_with("ball"): low = minf(low, v[i].y)
				elif tips.has(bone):
					var q := mi.skin.get_bind_pose(b[i * k + j]) * v[i]
					if q.length() > (tips[bone] as Vector3).length(): tips[bone] = q
	n.free()
	d.sole = snappedf(maxf(0.0, -low - 0.002), 0.001)
	d.tip_r = (tips.weapon_r as Vector3).snappedf(0.001)
	d.tip_l = (tips.weapon_l as Vector3).snappedf(0.001)

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/enemies"))
	var goblin := {"display_name": "Goblin", "anims": "goblin_anims", "voice": &"goblin", "idle_clip": &"idle", "walk_clip": &"sneak", "walk_speed": .66, "run_clip": &"run", "run_speed": 5.2, "weight": 1.0, "cheer_clip": &"cheer"}
	var ork := {"display_name": "Ork", "anims": "orc_anims", "voice": &"ork", "step": &"ork_step", "idle_clip": &"idle", "walk_clip": &"walk", "walk_speed": .9, "run_clip": &"polearm_run", "run_speed": 4.6, "cheer_clip": &"roar"}
	var list := {
		"goblin_ladino": [goblin, {"role": "Ladino", "threat": 0, "model": "goblin_ladino", "scale": .95, "max_hp": 64, "radius": .40, "tall": 1.24, "girth": .20, "poise": 1.0, "speed": 6.2, "accel": 11.0, "turn_rate": 11.0, "keep_max": 1.3, "wait_radius": 3.6, "patience": Vector2(.35, 1.0), "evade": .22, "cost": 1, "essence": 3.0, "eye_color": Color("ffb020"), "paint": 0.0},
			[hit("estocada", "stab", [.02, .11, .29, .75], {"windup": .46, "recover": .50, "max_range": 1.8, "reach": 1.45, "arc": 48.0, "damage": 7, "push": 2.0, "lunge": 1.0, "cooldown": 1.0, "weight": 2.0}),
			hit("talhos", "slash", [.06, .29, .41, 1.40], {"windup": .48, "recover": .95, "max_range": 1.8, "reach": 1.4, "arc": 62.0, "damage": 5, "push": 1.6, "lunge": .9, "cooldown": 2.4, "extra_hits": PackedFloat32Array([1.05])}),
			hit("bote", "leap", [.18, .46, 1.24, 1.75], {"windup": .86, "recover": .60, "min_range": 2.6, "max_range": 5.2, "reach": 1.35, "arc": 70.0, "damage": 10, "push": 4.0, "lunge": 4.6, "lunge_from": .56, "lunge_to": 1.12, "cooldown": 5.0, "weight": 1.4})]],
		"goblin_lanceiro": [goblin, {"role": "Lanceiro", "threat": 0, "model": "goblin_lanceiro", "scale": 1.0, "max_hp": 92, "radius": .42, "tall": 1.42, "girth": .22, "poise": 24.0, "speed": 4.4, "keep_max": 2.0, "wait_radius": 4.0, "walk_clip": &"spear_run", "walk_speed": 2.5, "run_clip": &"spear_run", "run_speed": 2.5, "idle_clip": &"spear_idle", "patience": Vector2(.7, 1.6), "cost": 2, "essence": 4.0, "tint": Color(.92, .96, .88), "eye_color": Color("ff8a1c")},
			[hit("lancada", "thrust", [.06, .22, .42, 1.00], {"windup": .62, "recover": .62, "max_range": 2.8, "reach": 2.2, "arc": 26.0, "damage": 11, "push": 4.0, "lunge": 1.3, "aim_up": 28.0, "cooldown": 1.3, "weight": 2.0}),
			hit("varrida", "sweep", [.12, .38, .59, 1.30], {"windup": .66, "recover": .65, "max_range": 2.2, "reach": 2.0, "arc": 95.0, "damage": 9, "push": 3.5, "lunge": .7, "cooldown": 3.2})]],
		"goblin_xama": [goblin, {"role": "Xamã", "threat": 1, "model": "goblin_xama", "scale": .98, "max_hp": 78, "radius": .42, "tall": 1.40, "girth": .22, "poise": 1.0, "speed": 3.4, "keep_min": 6.5, "keep_max": 11.0, "wait_radius": 9.5, "walk_clip": &"spear_run", "walk_speed": 2.5, "run_clip": &"spear_run", "run_speed": 2.5, "idle_clip": &"spear_idle", "patience": Vector2(.8, 1.8), "evade": .35, "cost": 2, "essence": 5.0, "tint": Color(.78, .92, .95), "paint": .85, "paint_color": Color(.72, .70, .62), "eye_color": Color("7dff4a")},
			[hit("orbe", "raise", [.10, .36, .50, .66], {"windup": .85, "recover": .55, "min_range": 2.5, "max_range": 13.0, "damage": 11, "push": 3.0, "cooldown": 2.2, "projectile": &"orbe", "ranged": true, "weight": 2.0}),
			hit("praga", "hurl", [.10, .28, .40, 1.00], {"windup": .80, "recover": .70, "min_range": 3.0, "max_range": 12.0, "damage": 15, "area": 1.9, "cooldown": 7.5, "projectile": &"praga", "ranged": true})]],
		"ork_bruto": [ork, {"role": "Bruto", "threat": 2, "model": "ork_bruto", "scale": 1.22, "max_hp": 330, "radius": .78, "tall": 2.32, "girth": .42, "weight": .55, "poise": 95.0, "stagger_time": .60, "speed": 3.1, "accel": 5.5, "turn_rate": 4.2, "keep_max": 1.9, "wait_radius": 4.2, "patience": Vector2(.6, 1.5), "cost": 4, "essence": 11.0, "paint": .35, "eye_color": Color("ff5a1c")},
			[hit("esmagar", "slam", [.12, .50, .785, 1.50], {"windup": 1.05, "recover": 1.00, "max_range": 3.3, "damage": 26, "kind": &"heavy", "area": 1.9, "area_at": 2.3, "push": 8.0, "lunge": .7, "cooldown": 2.6, "weight": 1.6, "armor": true}),
			hit("varrer", "sweep", [.12, .38, .59, 1.30], {"windup": .82, "recover": .75, "max_range": 2.9, "reach": 2.75, "arc": 88.0, "damage": 17, "push": 6.5, "lunge": .7, "cooldown": 2.2}),
			hit("fender", "cleave", [.26, .41, .545, 1.45], {"windup": .92, "recover": .90, "max_range": 3.2, "reach": 2.95, "arc": 64.0, "damage": 22, "kind": &"heavy", "push": 7.0, "lunge": .9, "cooldown": 4.0})]],
		"ork_berserker": [ork, {"role": "Berserker", "threat": 2, "model": "ork_berserker", "scale": 1.12, "max_hp": 240, "radius": .70, "tall": 2.14, "girth": .38, "weight": .60, "poise": 58.0, "stagger_time": .50, "speed": 5.6, "accel": 8.0, "turn_rate": 6.5, "keep_max": 1.7, "wait_radius": 4.6, "run_clip": &"charge", "run_speed": 5.9, "patience": Vector2(.3, .9), "enrage_at": .45, "cost": 4, "essence": 9.0, "tint": Color(.96, .82, .74), "paint": 1.0, "paint_color": Color(.38, .012, .02), "eye_color": Color("ff2a1c")},
			[hit("cruz", "cross", [.10, .33, .475, 1.05], {"windup": .58, "recover": .60, "max_range": 2.6, "reach": 2.3, "arc": 70.0, "damage": 15, "push": 4.5, "lunge": 1.1, "cooldown": 1.4, "weight": 1.5}),
			hit("furia", "dual", [.02, .21, .36, 1.62], {"windup": .46, "recover": 1.12, "max_range": 2.4, "reach": 2.2, "arc": 72.0, "damage": 10, "push": 2.0, "lunge": .9, "cooldown": 3.4, "extra_hits": PackedFloat32Array([.68, 1.25])}),
			hit("salto", "leap", [.16, .48, 1.28, 1.95], {"windup": 1.02, "recover": .80, "min_range": 4.0, "max_range": 8.5, "damage": 20, "kind": &"heavy", "area": 1.9, "area_at": 1.6, "push": 7.0, "lunge": 6.9, "lunge_from": .57, "lunge_to": 1.12, "aim_up": -8.0, "cooldown": 5.5, "weight": 1.6, "armor": true})]],
		"ork_chefe": [ork, {"role": "Senhor da Guerra", "threat": 3, "model": "ork_chefe", "scale": 1.55, "max_hp": 1900, "radius": 1.05, "tall": 3.0, "girth": .58, "weight": .10, "poise": 320.0, "stagger_time": 1.10, "speed": 3.6, "accel": 5.0, "turn_rate": 3.4, "keep_max": 2.6, "wait_radius": 5.0, "patience": Vector2(.4, 1.1), "enrage_at": .5, "cost": 12, "essence": 45.0, "tint": Color(.70, .74, .78), "paint": .6, "eye_color": Color("ff1c1c"), "walk_speed": 1.1, "run_speed": 5.8},
			[hit("terremoto", "slam", [.12, .50, .785, 1.50], {"windup": 1.20, "recover": 1.05, "max_range": 4.8, "damage": 30, "kind": &"heavy", "area": 3.0, "area_at": 3.3, "push": 9.0, "lunge": 1.2, "cooldown": 4.5, "weight": 1.6, "armor": true, "shockwave": true}),
			hit("varrer", "sweep", [.12, .38, .59, 1.30], {"windup": .92, "recover": .75, "max_range": 4.2, "reach": 3.8, "arc": 105.0, "damage": 22, "push": 7.5, "lunge": 1.0, "cooldown": 2.6, "weight": 1.4, "armor": true}),
			hit("fender", "cleave", [.26, .41, .545, 1.45], {"windup": 1.00, "recover": .90, "max_range": 4.4, "reach": 4.1, "arc": 68.0, "damage": 26, "kind": &"heavy", "push": 8.0, "lunge": 1.0, "cooldown": 3.6, "weight": 1.2, "armor": true}),
			hit("salto", "leap", [.16, .50, 1.30, 1.95], {"windup": 1.28, "recover": .95, "min_range": 5.0, "max_range": 12.0, "damage": 28, "kind": &"heavy", "area": 3.2, "area_at": 2.6, "push": 9.0, "lunge": 9.4, "lunge_from": .57, "lunge_to": 1.12, "aim_up": -18.0, "cooldown": 7.0, "weight": 1.8, "armor": true, "shockwave": true}),
			hit("rugido", "roar", [.30, 1.05, 1.60, 3.30], {"windup": 1.10, "recover": .90, "max_range": 16.0, "damage": 0, "cooldown": 20.0, "weight": .9, "summon": 3, "armor": true})]],
	}
	for id: String in list:
		var d := EnemyData.new()
		d.id = id
		for src: Dictionary in [list[id][0], list[id][1]]:
			for k: String in src: d.set(k, src[k])
		d.attacks.assign(list[id][2])
		measure(d)
		var err := ResourceSaver.save(d, "res://data/enemies/%s.tres" % id)
		print(id, " ", "ok" if err == OK else "ERRO %d" % err, "  sola ", d.sole, "  pontas ", d.tip_r, " ", d.tip_l)
	quit()
