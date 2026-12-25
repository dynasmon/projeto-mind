extends SceneTree
## Joga ao acaso para caçar o que os testes dirigidos nao pegam: teclas aleatorias, trocas de arma e de classe, pausa,
## arsenal, reinicio, menu e treino no meio de golpes, magias e especiais. A cada quadro confere se o jogo continua sao.
## Uso: godot --headless --fixed-fps 60 --path . -s res://tools/monkey.gd -- [semente] [segundos de jogo]
## A mesma semente repete a mesma partida. Sai com codigo 1 se algo quebrar.

const HOLD: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"crouch", &"shoot"]
const TAP: Array[StringName] = [&"jump", &"dash", &"attack", &"attack", &"attack", &"skill_1", &"skill_2", &"skill_3", &"skill_q", &"special", &"weapon_next", &"weapon_prev", &"crouch_toggle"]
const WEAPONS: Array[StringName] = [&"sword_1m", &"sword_2m", &"sword_heavy", &"staff", &"ring", &"glove"]
const STEP := 1.0 / 60.0
const EDGE := 60.0                             ## a praca inteira cabe com folga dentro disto

var main: Node                                 ## sem tipos do jogo: este script compila antes dos autoloads
var game: Node
var p: Node
var h: Node
var rng := RandomNumberGenerator.new()
var clock := 0.0
var bad := 0
var _last: Array[String] = []
var _held := {}
var _slow := 0.0
var _stuck := 0.0
var _ghost := 0.0

func _initialize() -> void: _run()

func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var id := int(a[0]) if a.size() > 0 else 1
	var limit := float(a[1]) if a.size() > 1 else 120.0
	rng.seed = id
	seed(id)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await main.loaded
	game = root.get_node("Game")
	p = main.player
	h = main.horde
	main.start_horde(rng.randi_range(0, 3), true)
	var next := 4.0
	while clock < limit:
		await physics_frame
		clock += STEP
		_keys()
		next -= STEP
		if next <= 0.0:
			next = rng.randf_range(0.4, 5.0)
			_shake_up()
		_leave_screens()
		_check()
	for k in HOLD: _press(k, false)
	print("semente %d: %.0f s de jogo, %d falhas, %d objetos, %d orfaos" % [id, clock, bad, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	quit(1 if bad else 0)

func _press(a: StringName, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	e.strength = 1.0 if on else 0.0
	Input.parse_input_event(e)

func _note(t: String) -> void:
	_last.append("%.1f %s" % [clock, t])
	if _last.size() > 8: _last.pop_front()

func _fail(t: String) -> void:
	bad += 1
	if bad <= 5: print("FALHA em %.1f s: %s | antes: %s" % [clock, t, ", ".join(_last)])

## Maos no teclado, com sorte de sobra: a barra do especial enche e a vida oscila.
func _keys() -> void:
	if rng.randf() < 0.10:
		var k := HOLD[rng.randi() % HOLD.size()]
		_held[k] = not _held.get(k, false)
		_press(k, _held[k])
	if rng.randf() < 0.22:
		var k := TAP[rng.randi() % TAP.size()]
		_press(k, true)
		_press(k, false)
		_note(k)
	if rng.randf() < 0.10: p.camera.yaw += rng.randf_range(-1.2, 1.2)
	if rng.randf() < 0.04: p.combat.special = 100.0
	if rng.randf() < 0.01: p.hp = p.max_hp
	if rng.randf() < 0.004: p.hp = 1

func _shake_up() -> void:
	var playing: bool = game.state == game.State.PLAYING
	match rng.randi() % 10:
		0:
			if playing: main.pause()
			_note("pausa")
		1, 2:
			if playing: main.open_inventory()
			_note("arsenal")
		3:
			main.restart()
			_note("recomeco")
		4:
			main.show_menu()
			_note("menu")
		5:
			main.start_horde(rng.randi_range(0, 3))
			_note("hordas")
		6:
			main.start_training()
			_note("treino")
		7, 8:
			var w := WEAPONS[rng.randi() % WEAPONS.size()]
			p.equip(w)
			_note(w)
		9:
			h._wait = 0.0
			_note("proxima horda")

func _leave_screens() -> void:
	match game.state:
		game.State.PAUSED:
			if rng.randf() < 0.05: main.resume()
		game.State.INVENTORY:
			if rng.randf() < 0.05: main.close_inventory()
		game.State.MENU, game.State.RESULT:
			if rng.randf() < 0.02: main.start_horde(rng.randi_range(0, 3))

## O que nunca pode acontecer, faca o jogador o que fizer.
func _check() -> void:
	var playing: bool = game.state == game.State.PLAYING
	_slow = _slow + STEP if Engine.time_scale < 0.95 or game.enemy_time < 0.95 else 0.0
	if _slow > 9.0:
		_fail("o tempo ficou lento (%.2f / %.2f)" % [Engine.time_scale, game.enemy_time])
		_slow = 0.0
	_stuck = _stuck + STEP if playing and paused else 0.0
	if _stuck > 2.0:
		_fail("em jogo, mas pausado")
		paused = false
	_ghost = _ghost + STEP if playing and p.ghost and not p.combat.in_special() else 0.0
	if _ghost > 1.0:
		_fail("heroi intocavel sem especial")
		p.ghost = false
	if _lost(p.global_position):
		_fail("heroi fora do mundo em %s" % p.global_position)
		p.teleport(Vector3(0, 0, 3), 0.0)
	for e: Node3D in h.living:
		if not _lost(e.global_position): continue
		_fail("%s fora do mundo em %s" % [e.data.id, e.global_position])
		e.global_position = Vector3.ZERO

func _lost(at: Vector3) -> bool:
	return not at.is_finite() or absf(at.x) > EDGE or absf(at.z) > EDGE or at.y < -1.5 or at.y > 30.0
