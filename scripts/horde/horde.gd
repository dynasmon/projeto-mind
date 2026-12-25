class_name Horde
extends Node3D
## Dirige as hordas: monta cada onda conforme a dificuldade, abre os portais nos cantos da praca,
## reveza quem pode atacar e decide vitoria e derrota.

signal wave_started(n: int, total: int)
signal wave_cleared(n: int, total: int)
signal breath(seconds: float)              ## intervalo entre ondas
signal victory
signal defeat
signal count_changed(left: int)
signal boss_arrived(e: Enemy)

enum Phase { OFF, BREATH, FIGHT, OVER }

## Os quatro portoes. hp, dano e ritmo multiplicam os inimigos; vagas limita quantos lutam ao mesmo tempo;
## fila = quantos podem atacar juntos (corpo a corpo, distancia); par = segundos de uma partida em bom ritmo (vale nota).
const RANKS: Array[Dictionary] = [
	{"id": "vigilia", "rank": "E", "name": "Vigília", "waves": 5, "par": 90.0, "count": 0.70, "alive": 6, "queue": Vector2i(1, 1), "hp": 0.80, "damage": 0.60, "speed": 0.90, "heal": 0.45, "essence": 1.4, "color": Color("6aa8ff"),
		"text": "Poucos goblins, golpes leves e tempo para respirar. O lugar certo para aprender uma classe nova."},
	{"id": "penitencia", "rank": "C", "name": "Penitência", "waves": 6, "par": 125.0, "count": 1.0, "alive": 9, "queue": Vector2i(2, 1), "hp": 1.0, "damage": 1.0, "speed": 1.0, "heal": 0.35, "essence": 1.0, "color": Color("9a6bff"),
		"text": "O desafio padrão: hordas mistas, orks a partir da segunda e um chefe no fim."},
	{"id": "martirio", "rank": "A", "name": "Martírio", "waves": 7, "par": 170.0, "count": 1.45, "alive": 13, "queue": Vector2i(3, 2), "hp": 1.18, "damage": 1.35, "speed": 1.08, "heal": 0.25, "essence": 0.8, "color": Color("e04fd0"),
		"text": "Hordas grandes e agressivas. Três atacam de cada vez e pouca vida volta entre uma e outra."},
	{"id": "apocalipse", "rank": "S", "name": "Apocalipse", "waves": 8, "par": 235.0, "count": 2.0, "alive": 18, "queue": Vector2i(4, 2), "hp": 1.35, "damage": 1.70, "speed": 1.15, "heal": 0.15, "essence": 0.6, "color": Color("ff2f3f"),
		"text": "Portões vermelhos: o dobro de monstros, golpes que derrubam em poucos erros e guarda de honra para o chefe."},
]
## Cantos da praca: [posicao, direcao de saida]
const GATES := [[Vector3(-10.4, 0, -14.4), Vector3(0.62, 0, 0.78)], [Vector3(10.4, 0, -14.4), Vector3(-0.62, 0, 0.78)], [Vector3(10.4, 0, 16.6), Vector3(-0.62, 0, -0.78)], [Vector3(-7.4, 0, 17.0), Vector3(0.45, 0, -0.89)]]
const CLASSES: Array[StringName] = [&"goblin_ladino", &"goblin_lanceiro", &"goblin_xama", &"ork_bruto", &"ork_berserker", &"ork_chefe"]
const FIRST_BREATH := 3.2
const BREATH := 7.0

var player: Player
var hexes: Hexes
var gates: Array[Portal] = []
var living: Array[Enemy] = []              ## em cena, inclusive saindo do portal
var level := 1
var rank: Dictionary = RANKS[1]
var wave := 0
var phase := Phase.OFF
var boss: Enemy
var kills := 0

var _data: Dictionary[StringName, EnemyData] = {}
var _pool := {}                            ## classe -> inimigos prontos para voltar
var _queue: Array[StringName] = []         ## quem ainda vai nascer nesta onda
var _spawn_t := 0.0
var _wait := 0.0
var _gate_i := 0
var _tokens := {false: 0, true: 0}         ## ataques em curso: corpo a corpo, distancia
var _rng := RandomNumberGenerator.new()
var _nav: NavigationRegion3D

func setup(p: Player) -> void:
	player = p
	hexes = Hexes.new()
	hexes.name = "Maldicoes"
	hexes.player = p
	add_child(hexes)
	for id in CLASSES: _data[id] = load("res://data/enemies/%s.tres" % id)
	_nav = NavigationRegion3D.new()
	_nav.navigation_mesh = load("res://scenes/nav_plaza.res")
	add_child(_nav)
	for g: Array in GATES:
		var gate := Portal.new()
		gate.position = g[0]
		gate.rotation.y = atan2(-(g[1] as Vector3).x, -(g[1] as Vector3).z)
		add_child(gate)
		gates.append(gate)
	p.died.connect(_on_player_died)

func data_of(id: StringName) -> EnemyData: return _data[id]

func active() -> bool: return phase in [Phase.BREATH, Phase.FIGHT]

func left() -> int: return _queue.size() + living.size()

# --- partida ---------------------------------------------------------------------------
func start(difficulty: int) -> void:
	stop()
	level = clampi(difficulty, 0, RANKS.size() - 1)
	rank = RANKS[level]
	wave = 0
	kills = 0
	_rng.randomize()
	for g in gates: g.set_color(rank.color)
	phase = Phase.BREATH
	_wait = FIRST_BREATH
	breath.emit(_wait)

func stop() -> void:
	phase = Phase.OFF
	_queue.clear()
	for e in living.duplicate(): _retire(e)
	living.clear()
	hexes.clear()
	_tokens = {false: 0, true: 0}
	boss = null
	for g in gates: g.close(true)

func _on_player_died() -> void:
	if not active(): return
	phase = Phase.OVER
	_queue.clear()
	for g in gates: g.close()
	defeat.emit()

func _physics_process(delta: float) -> void:
	match phase:
		Phase.BREATH:
			_wait -= delta
			if _wait <= 0.0: _begin_wave()
		Phase.FIGHT:
			_spawn_t -= delta * Game.enemy_time
			if _spawn_t <= 0.0 and not _queue.is_empty() and living.size() < int(rank.alive): _spawn_next()
			if _queue.is_empty() and living.is_empty(): _finish_wave()

func _begin_wave() -> void:
	wave += 1
	phase = Phase.FIGHT
	_queue = compose(wave, level, _rng)
	_spawn_t = 0.9
	_gate_i = _rng.randi() % gates.size()
	_open_gates()
	wave_started.emit(wave, int(rank.waves))
	count_changed.emit(left())

func _finish_wave() -> void:
	for g in gates: g.close()
	wave_cleared.emit(wave, int(rank.waves))
	player.heal(player.max_hp * float(rank.heal))
	if wave >= int(rank.waves):
		phase = Phase.OVER
		victory.emit()
		return
	phase = Phase.BREATH
	_wait = BREATH
	breath.emit(_wait)

## Quantos portoes abrem cresce com a onda: a pressao vem de mais lados.
func _open_gates() -> void:
	var n := clampi(1 + wave / 2 + (1 if level >= 2 else 0), 1, gates.size())
	for i in n: gates[(_gate_i + i * (2 if n == 2 else 1)) % gates.size()].open()

# --- composicao ---------------------------------------------------------------------------
## Lista de classes de uma onda, na ordem em que saem. Orcamento cresce por onda e pela dificuldade.
static func compose(n: int, difficulty: int, rng: RandomNumberGenerator) -> Array[StringName]:
	var r := RANKS[difficulty]
	var last := n >= int(r.waves)
	var budget := (5.5 + 3.6 * (n - 1)) * float(r.count)
	var out: Array[StringName] = []
	if last:
		budget *= 0.62
		if difficulty >= 3: out.append_array([&"ork_berserker", &"ork_berserker"])
	# [classe, custo, a partir da onda, peso]
	var menu := [[&"goblin_ladino", 1.0, 1, 3.0], [&"goblin_lanceiro", 1.5, 1 if difficulty >= 2 else 2, 2.2], [&"ork_bruto", 4.0, 2 if difficulty >= 1 else 3, 1.5], [&"goblin_xama", 2.0, 2 if difficulty >= 2 else 3, 1.3], [&"ork_berserker", 4.0, 3 if difficulty >= 2 else 4, 1.2]]
	# garante a estreia de cada classe nova na onda em que ela aparece
	for m: Array in menu:
		if int(m[2]) == n and budget >= float(m[1]):
			out.append(m[0])
			budget -= float(m[1])
	while budget >= 1.0:
		var total := 0.0
		var pick: Array = menu[0]
		for m: Array in menu:
			if int(m[2]) > n or float(m[1]) > budget: continue
			total += float(m[3])
			if rng.randf() * total <= float(m[3]): pick = m
		out.append(pick[0])
		budget -= float(pick[1])
	# embaralha para os pesados nao sairem todos juntos
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := out[i]
		out[i] = out[j]
		out[j] = t
	if last: out.insert(mini(2, out.size()), &"ork_chefe")
	return out

func _spawn_next() -> void:
	var id: StringName = _queue.pop_front()
	var open: Array[Portal] = gates.filter(func(g: Portal) -> bool: return g.ready_to_spawn())
	if open.is_empty():
		_queue.push_front(id)
		_spawn_t = 0.2
		return
	_gate_i += 1
	var g := open[_gate_i % open.size()]
	spawn_at(id, g)
	_spawn_t = (0.55 if _data[id].cost <= 2 else 1.15) / clampf(float(rank.count), 0.8, 1.8)

func spawn_at(id: StringName, g: Portal) -> Enemy:
	var e := _take(id)
	var side := g.global_basis.x * _rng.randf_range(-0.55, 0.55)
	living.append(e)
	e.spawn(g.global_position + side - g.global_basis.z * 0.1, -g.global_basis.z, float(rank.hp), float(rank.damage), float(rank.speed))
	g.burst(e.data.tall)
	if id == &"ork_chefe":
		boss = e
		boss_arrived.emit(e)
	count_changed.emit(left())
	return e

func _take(id: StringName) -> Enemy:
	var free: Array = _pool.get_or_add(id, [])
	if not free.is_empty(): return free.pop_back()
	var e := Enemy.new()
	add_child(e)
	e.setup(_data[id], self, player)
	e.died.connect(_on_died)
	e.vanished.connect(_on_vanished)
	e.attack_warned.connect(hexes.warn)
	Game.main.presentation.watch_enemy(e)
	return e

## Deixa alguns de cada classe prontos: nenhum engasgo na primeira onda.
func warm_up() -> void:
	for id in CLASSES:
		for i in (1 if id == &"ork_chefe" else 2): _pool.get_or_add(id, []).append(_take_new(id))

## Atras da tela de carregamento: um de cada classe e um portal diante da camera, para compilar os shaders.
func show_all(cam: Camera3D) -> void:
	for i in CLASSES.size():
		var e := _take(CLASSES[i])
		living.append(e)
		e.spawn(cam.global_position - cam.global_basis.z * (6.0 + i) + cam.global_basis.x * (i - 2.5) - Vector3(0, 1.6, 0), Vector3.BACK, 1.0, 1.0, 1.0)
	gates[0].open()

func _take_new(id: StringName) -> Enemy:
	_pool.get_or_add(id, [])
	var keep: Array = _pool[id]
	_pool[id] = []
	var e := _take(id)
	_pool[id] = keep
	return e

## Quem escapar do mapa por qualquer motivo volta por um portal: a onda nunca fica presa a um inimigo perdido.
func rescue(e: Enemy) -> void:
	var g := gates[_rng.randi() % gates.size()]
	e.global_position = g.global_position - g.global_basis.z * 1.5
	e.velocity = Vector3.ZERO
	e.reset_physics_interpolation()

func _on_died(t: Target) -> void:
	var e := t as Enemy
	living.erase(e)
	kills += 1
	if e == boss: boss = null
	SpellFx.essence(e.center(), e.data.essence * float(rank.essence), player)
	count_changed.emit(left())

func _on_vanished(e: Enemy) -> void: (_pool[e.data.id] as Array).append(e)

func _retire(e: Enemy) -> void:
	e.dismiss()
	(_pool[e.data.id] as Array).append(e)

# --- quem ataca agora --------------------------------------------------------------------------
func take_token(_e: Enemy, ranged: bool) -> bool:
	var q: Vector2i = rank.queue
	if int(_tokens[ranged]) >= (q.y if ranged else q.x) + (1 if wave >= 4 and not ranged else 0): return false
	_tokens[ranged] += 1
	return true

func give_token(_e: Enemy, ranged: bool) -> void: _tokens[ranged] = maxi(0, int(_tokens[ranged]) - 1)

## O rugido do chefe chama goblins pelos portoes abertos.
func summon(_e: Enemy, n: int) -> void:
	for i in n:
		if left() >= int(rank.alive) + 4: return
		_queue.push_front([&"goblin_ladino", &"goblin_lanceiro"][_rng.randi() % 2])
	count_changed.emit(left())

func on_step(e: Enemy) -> void: Game.main.presentation.enemy_step(e)
