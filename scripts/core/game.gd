extends Node
## Autoload "Game": estado da partida, dono unico do tempo (hit-stop) e medidor de estilo.

signal state_changed(state: State)
signal style_changed(rank: int, progress: float)
signal rank_up(rank: int)
signal task_done(id: StringName)

enum State { LOADING, MENU, PLAYING, PAUSED, INVENTORY, RESULT }
enum Mode { HORDE, TRAINING }

const RANKS := ["", "D", "C", "B", "A", "S", "SS", "SSS"]
const RANK_WORDS := ["", "Desperto", "Cortante", "Brutal", "Avassalador", "Sanguinário", "Sublime", "Supremo"]
const RANK_COLORS := [Color("8f8578"), Color("c9bda6"), Color("7fa8ff"), Color("5fd693"), Color("ffc25a"), Color("ff8440"), Color("ff3f55"), Color("e05cff")]
const STOP_SCALE := 0.04                     ## tempo quase parado durante o impacto
const STOP_MAX := 0.15

## Listas de treino, uma por classe: cada licao e' concluida pela propria acao. As de mesmo nome valem para as duas.
const TASKS := {
	&"guerreiro": [
		[&"move", "Explore a praça"],
		[&"combo", "Encadeie os 3 golpes do combo"],
		[&"dash", "Esquive"],
		[&"starter", "Esquiva + golpe: Iniciador"],
		[&"shoot", "Acerte um tiro de pistola"],
		[&"launch", "Lance um boneco com Ascensão"],
		[&"juggle", "Acerte um alvo no ar 3 vezes"],
		[&"wave", "Corte com a Onda Carmesim"],
		[&"double", "Pulo duplo"],
		[&"wall", "Agarre uma parede e salte"],
		[&"kill", "Destrua um boneco"],
		[&"rank", "Alcance o estilo S"],
		[&"special", "Encha a barra e solte o Réquiem"],
	],
	&"mago": [
		[&"move", "Explore a praça"],
		[&"m_combo", "Encadeie as 4 magias do combo"],
		[&"dash", "Esquive"],
		[&"m_starter", "Esquiva + magia: Iniciador"],
		[&"m_shoot", "Acerte com o disparo contínuo"],
		[&"m_area", "Atinja 2 bonecos com uma só magia"],
		[&"m_focus", "Use os 3 focos: cajado, anel e manopla"],
		[&"double", "Pulo duplo"],
		[&"wall", "Agarre uma parede e salte"],
		[&"kill", "Destrua um boneco"],
		[&"rank", "Alcance o estilo S"],
		[&"special", "Encha a barra e solte a Missa do Eclipse"],
	],
}

var state := State.LOADING
var mode := Mode.HORDE
var difficulty := 1                          ## indice em Horde.RANKS
var victory := false                         ## como terminou a ultima partida de hordas
var enemy_time := 1.0                        ## 0 congela inimigos e projeteis deles (especiais)
var noir := 0.0                              ## 0..1: tela em preto e branco, so' o sangue tem cor
var shatter := 0.0                           ## 0..1: a tela trinca e cai em cacos
var hurt_taken := 0
var evades := 0
var style := 0.0                             ## 0..7 (parte inteira = classificacao)
var best_rank := 0
var kills := 0
var damage_total := 0
var play_time := 0.0
var done := {}
var main: Node                               ## scripts/main.gd

var _stop_until := 0
var _recent: Array[StringName] = []          ## variedade de golpes
var _style_hold := 0.0
var _air_hits := 0
var _cast_id := &""                         ## magia em curso e quem ela ja' atingiu (licao de area)
var _cast_hits := {}
var _foci := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func set_state(s: State) -> void:
	if s == state: return
	state = s
	get_tree().paused = s in [State.PAUSED, State.INVENTORY]
	var captured := s == State.PLAYING
	if DisplayServer.get_name() != "headless" and not "--livre" in OS.get_cmdline_user_args():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
	state_changed.emit(s)

func playing() -> bool:
	return state == State.PLAYING

# --- hit-stop: prazo em tempo real, um unico dono -------------------------------------
func hitstop(seconds: float) -> void:
	if seconds <= 0.0 or not Settings.get_value("game/hitstop"): return
	var now := Time.get_ticks_msec()
	_stop_until = maxi(_stop_until, now + int(minf(seconds, STOP_MAX) * 1000.0))
	Engine.time_scale = STOP_SCALE

func _process(delta: float) -> void:
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() >= _stop_until: Engine.time_scale = 1.0
	if state != State.PLAYING: return
	play_time += delta
	shatter = maxf(0.0, shatter - delta / maxf(Engine.time_scale, 0.01) * 1.35)
	# o estilo cai aos poucos; quanto maior a classificacao, mais rapido
	if _style_hold > 0.0: _style_hold -= delta
	elif style > 0.0:
		var before := int(style)
		style = maxf(0.0, style - delta * (0.16 + 0.055 * style))
		style_changed.emit(int(style), fposmod(style, 1.0))
		if int(style) < before: _recent.clear()

# --- estilo ----------------------------------------------------------------------------
func add_hit(info: Dictionary) -> void:
	damage_total += int(info.damage)
	var id: StringName = info.attack
	# repetir o mesmo golpe rende menos; alternar rende mais
	var repeats := _recent.count(id)
	var variety: float = [1.35, 0.9, 0.6, 0.4, 0.28][mini(repeats, 4)]
	_recent.append(id)
	if _recent.size() > 7: _recent.pop_front()
	var gain := (0.11 + float(info.damage) * 0.0042) * variety
	if info.air: gain *= 1.3
	if info.kind == &"gun": gain *= 0.55
	elif info.kind == &"tick": gain *= 0.30         # magias continuas acertam muitas vezes por segundo
	var before := int(style)
	style = minf(7.0, style + gain * (1.0 - 0.075 * style))
	_style_hold = 1.6
	var now := int(style)
	if now > before:
		best_rank = maxi(best_rank, now)
		rank_up.emit(now)
		if now >= 5: complete(&"rank")
	style_changed.emit(now, fposmod(style, 1.0) if now < 7 else 1.0)
	if info.air:
		_air_hits += 1
		if _air_hits >= 3: complete(&"juggle")
	else: _air_hits = 0
	if info.killed:
		kills += 1
		complete(&"kill")
	if info.kind == &"gun":
		complete(&"shoot")
		complete(&"m_shoot")
		return
	if info.attack != _cast_id:
		_cast_id = info.attack
		_cast_hits.clear()
	_cast_hits[info.target] = true
	if _cast_hits.size() >= 2: complete(&"m_area")

## Intensidade do combate de 0 a 7, que rege a musica: a classificacao na tela ou a sequencia de golpes, a maior das duas.
const HITS_FOR := [0, 6, 14, 24, 36, 50, 70, 95]
func intensity() -> int:
	var hits: int = main.player.combat.combo_hits if main and main.player else 0
	var by_hits := 0
	while by_hits < 7 and hits >= HITS_FOR[by_hits + 1]: by_hits += 1
	return maxi(int(style), by_hits)

## Apanhar custa caro: a classificacao cai na proporcao do golpe.
func break_style(damage: float) -> void:
	hurt_taken += roundi(damage)
	var before := int(style)
	style = maxf(0.0, style - 0.45 - damage * 0.035)
	if int(style) < before: _recent.clear()
	style_changed.emit(int(style), fposmod(style, 1.0))

## Esquiva no ultimo instante: rende estilo e pontos de combo.
func reward_evade() -> void:
	evades += 1
	style = minf(7.0, style + 0.35)
	_style_hold = maxf(_style_hold, 1.2)
	style_changed.emit(int(style), fposmod(style, 1.0))
	if main and main.player: main.player.combat.add_points(6.0)

## Nota da partida de hordas, de D a SSS: estilo, combo, golpes sofridos, esquivas e, para quem vence, o tempo.
func grade() -> int:
	var p: Player = main.player if main else null
	var best: int = p.combat.best_combo if p else 0
	var life: float = p.max_hp if p else 130.0
	var par: float = main.horde.rank.par if main else 120.0
	var v := 0.4 + best_rank * 0.36 + minf(best / 150.0, 1.0) * 1.3 + minf(evades * 0.04, 0.4)
	v += 1.6 * clampf(1.0 - hurt_taken / (life * 1.2), -1.0, 1.0)
	if victory: v += 1.0 + 0.8 * clampf((1.6 * par - play_time) / (0.6 * par), 0.0, 1.0)
	return clampi(roundi(v), 1, 7)

## As licoes da classe em uso.
func tasks() -> Array:
	var c: StringName = main.player.class_id if main and main.player else &"guerreiro"
	return TASKS[c]

func tasks_done() -> int:
	return tasks().filter(func(t: Array) -> bool: return done.has(t[0])).size()

## O Mago soltou uma magia nova com este foco.
func new_cast(focus: StringName) -> void:
	_cast_id = &""
	_foci[focus] = true
	if _foci.size() >= 3: complete(&"m_focus")

func complete(id: StringName) -> void:
	if mode != Mode.TRAINING or done.has(id) or state != State.PLAYING: return
	if not tasks().any(func(t: Array) -> bool: return t[0] == id): return
	done[id] = true
	task_done.emit(id)

func reset_run() -> void:
	style = 0.0
	best_rank = 0
	kills = 0
	damage_total = 0
	play_time = 0.0
	hurt_taken = 0
	evades = 0
	victory = false
	enemy_time = 1.0
	noir = 0.0
	shatter = 0.0
	if main and main.player:
		main.player.combat.clear_combo()
		main.player.combat.best_combo = 0
		main.player.combat.special = 0.0
		main.player.combat.special_changed.emit(0.0)
	done.clear()
	_foci.clear()
	_cast_hits.clear()
	_cast_id = &""
	_recent.clear()
	style_changed.emit(0, 0.0)
