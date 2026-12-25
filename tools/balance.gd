extends SceneTree
## Robo que joga as hordas em tempo acelerado, para comparar classes, armas e dificuldades com numeros.
## Uso: godot --headless --fixed-fps 60 --path . -s res://tools/balance.gd -- [arma,arma...] [dificuldades] [partidas] [reflexo 0..1]
## Exemplo: ... -- sword_2m,staff,ring,glove 0,1 2 0.6

const LIMIT := 60 * 60 * 9                 ## desiste depois de 9 minutos de jogo

var main: Node
var p: Node                                ## sem tipos do jogo: este script compila antes dos autoloads
var c: Node
var h: Node
var game: Node
var reflex := 0.6
var _plan := 0
var _held := {}

func _initialize() -> void: _run()

func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var weapons: PackedStringArray = (a[0] if a.size() > 0 else "sword_1m,sword_2m,sword_heavy,staff,ring,glove").split(",")
	var levels: PackedStringArray = (a[1] if a.size() > 1 else "1").split(",")
	var runs := int(a[2]) if a.size() > 2 else 1
	reflex = float(a[3]) if a.size() > 3 else 0.6
	root.get_node("Settings")._values["game/hitstop"] = false
	game = root.get_node("Game")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await main.loaded
	p = main.player
	c = p.combat
	h = main.horde
	for l in levels:
		for w in weapons:
			for r in runs: await _play(StringName(w), int(l), r)
	quit()

func _key(id: StringName, on: bool) -> void:
	if _held.get(id, false) == on: return
	_held[id] = on
	if on: Input.action_press(id)
	else: Input.action_release(id)

func _tap(id: StringName) -> void:
	var e := InputEventAction.new()
	e.action = id
	e.pressed = true
	Input.parse_input_event(e)
	var o := InputEventAction.new()
	o.action = id
	o.pressed = false
	Input.parse_input_event.call_deferred(o)

func _play(w: StringName, level: int, r: int) -> void:
	seed(1000 + r * 77)
	main.start_horde(level, true)
	p.equip(w)
	var specials := [0]
	var on_special := func(_id: StringName) -> void: specials[0] += 1
	c.special_started.connect(on_special)
	var t := 0
	var clock := [0]
	var waves := []
	var on_wave := func(n: int, _x: int) -> void: waves.append("%d:%.0fs" % [n, clock[0] / 60.0])
	h.wave_cleared.connect(on_wave)
	while t < LIMIT and h.active():
		if t % 3 == 0: _think()
		await physics_frame
		t += 1
		clock[0] = t
	for k: StringName in _held.keys(): _key(k, false)
	var dmg: int = game.damage_total
	print("%-12s %-11s %s  onda %d/%d  %4.0fs  vida %3d/%d  abates %3d  dano %5d (%3.0f/s)  sofrido %4d  combo %3d  especiais %d  nota %s  %s" % [w, h.rank.name, "VENCEU" if h.phase == 3 and p.alive else ("caiu  " if not p.alive else "tempo "), h.wave, h.rank.waves, t / 60.0, p.hp, p.max_hp, game.kills, dmg, dmg / maxf(t / 60.0, 1.0), game.hurt_taken, c.best_combo, specials[0], game.RANKS[game.grade()], " ".join(waves)])
	c.special_started.disconnect(on_special)
	h.wave_cleared.disconnect(on_wave)

func _nearest() -> Node3D:
	var best: Node3D = null
	var bd := INF
	for e in h.living:
		if not e.alive: continue
		var d: float = e.global_position.distance_to(p.global_position)
		if d < bd:
			bd = d
			best = e
	return best

func _think() -> void:
	for k: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"run"]: _key(k, false)
	var e := _nearest()
	if e == null or not p.alive:
		_key(&"shoot", false)
		return
	var to: Vector3 = e.global_position - p.global_position
	to.y = 0.0
	var dist := to.length()
	p.camera.yaw = atan2(-to.x, -to.z)
	p.camera.pitch = 0.10
	# perigo: alguem perto terminando o golpe
	for x in h.living:
		if x.attack == null or x.attack.projectile != &"" or x.attack.summon > 0: continue
		var k: float = x.windup_progress()
		var near: bool = x.global_position.distance_to(p.global_position) < maxf(x.attack.reach, x.attack.area + x.attack.area_at) + x.attack.lunge * 0.6 + 0.6
		if near and k > 0.80 and k < 0.97 and randf() < reflex * 0.5:
			_key(&"move_left" if randf() < 0.5 else &"move_right", true)
			_tap(&"dash")
			return
	if c.special_full() and h.living.size() >= 3 and dist < 9.0 or c.special_full() and h.boss != null: _tap(&"special")
	var id: StringName = p.weapon.id
	var ranged := id in [&"staff", &"ring"]
	var want: float = 7.0 if ranged else (2.6 if id == &"glove" else p.weapon.attack_range * 0.7)
	if dist > want + (5.0 if ranged else 0.4):
		_key(&"move_forward", true)
		if dist > want + 6.0: _key(&"run", true)
	elif ranged and dist < 4.0: _key(&"move_back", true)
	var reach: float = 15.0 if ranged else (3.4 if id == &"glove" else p.weapon.attack_range + e.radius)
	var crowd := 0
	for x in h.living:
		if x.alive and x.global_position.distance_to(e.global_position) < 5.0: crowd += 1
	if dist < reach + 2.0 and p.attack_timer <= 0.05:
		for s in 4:
			var slot: StringName = [&"s1", &"s2", &"s3", &"sq"][s]
			if c.cooldowns[slot] <= 0.0 and randf() < 0.35 and (crowd >= 2 or e.heavy or randf() < 0.3):
				_tap([&"skill_1", &"skill_2", &"skill_3", &"skill_q"][s])
				return
	if dist < reach:
		_key(&"shoot", false)
		_tap(&"attack")
	else: _key(&"shoot", dist < 16.0 and p.attack_timer <= 0.0)
