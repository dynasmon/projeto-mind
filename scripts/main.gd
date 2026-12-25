extends Node
## Raiz do jogo: carrega a praca em segundo plano, monta jogador, camera e interface,
## compila os efeitos atras da tela de carregamento e troca entre menu e partida.

const WORLD := "res://scenes/world.tscn"
const PLAYER := "res://scenes/player.tscn"
const DUMMY := "res://scenes/dummy.tscn"

var world: World
var player: Player
var camera: CameraRig
var presentation: Presentation
var ui: GameUI
var dummies: Array[Dummy] = []
var horde: Horde

signal loaded

func _ready() -> void:
	Game.main = self
	get_tree().auto_accept_quit = false
	Game.set_state(Game.State.LOADING)
	ui = GameUI.new()
	ui.name = "Interface"
	add_child(ui)
	ui.show_loading()
	_load.call_deferred()

func _load() -> void:
	for p: String in [WORLD, PLAYER, DUMMY]: ResourceLoader.load_threaded_request(p)
	for i in 3:
		var path: String = [WORLD, PLAYER, DUMMY][i]
		var st: Array = [0.0]
		while ResourceLoader.load_threaded_get_status(path, st) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ui.set_loading((i + float(st[0])) / 3.0 * 0.7)
			await get_tree().process_frame
	await _build()
	await _warm_up()
	if "--jogar" in OS.get_cmdline_user_args(): start_training(true)
	elif "--hordas" in OS.get_cmdline_user_args(): start_horde(Game.difficulty, true)
	else: show_menu(true)
	loaded.emit()

func _build() -> void:
	world = (ResourceLoader.load_threaded_get(WORLD) as PackedScene).instantiate()
	add_child(world)
	move_child(world, 0)
	ui.set_loading(0.76)
	await get_tree().process_frame
	var spawn: Marker3D = world.get_node("Marcadores/InicioJogador")
	player = (ResourceLoader.load_threaded_get(PLAYER) as PackedScene).instantiate()
	player.position = spawn.position
	add_child(player)
	camera = CameraRig.new()
	camera.name = "Camera"
	add_child(camera)
	camera.follow(player)
	player.control_enabled = false
	ui.set_loading(0.82)
	await get_tree().process_frame
	presentation = Presentation.new()
	presentation.name = "Apresentacao"
	add_child(presentation)
	presentation.setup(player, camera)
	var ds := ResourceLoader.load_threaded_get(DUMMY) as PackedScene
	for m: Node3D in get_tree().get_nodes_in_group("boneco_spawn"):
		var d: Dummy = ds.instantiate()
		d.max_hp = m.get_meta("hp", 250)
		d.model = m.get_meta("modelo", "dummy")
		d.transform = m.transform
		add_child(d)
		dummies.append(d)
		presentation.watch(d)
	horde = Horde.new()
	horde.name = "Hordas"
	add_child(horde)
	horde.setup(player)
	horde.victory.connect(_on_over.bind(true))
	horde.defeat.connect(_on_over.bind(false))
	presentation.watch_horde(horde)
	Settings.attach_world(world)
	Sfx.preload_bank()
	ui.bind(self)
	ui.set_loading(0.88)
	await get_tree().process_frame

## Desenha um pouco de cada efeito com a tela coberta: nenhum engasgo no primeiro golpe.
func _warm_up() -> void:
	Fx.build()
	Fx.build_ghosts(player)
	SpellFx.build()
	horde.warm_up()
	var steps := 5
	for i in steps:
		if i == 0:
			Fx.warm_up(camera.cam, player)
			horde.show_all(camera.cam)
			SpellFx.warm_up(camera.cam)
		camera.yaw = TAU * i / steps
		camera.snap()
		await get_tree().process_frame
		ui.set_loading(0.88 + 0.12 * (i + 1) / steps)
	for i in 3: await get_tree().process_frame
	Fx.clear()
	SpellFx.clear()
	horde.stop()
	await Settings.autotune()
	camera.yaw = player.yaw
	camera.snap()
	Sfx.start_ambience(world)

# --- estados -------------------------------------------------------------------------
func show_menu(first := false) -> void:
	horde.stop()
	_reset_player()
	_show_dummies(false)
	player.control_enabled = false
	player.showcase = true
	camera.set_mode(CameraRig.Mode.MENU)
	if first: camera.snap()
	Game.set_state(Game.State.MENU)
	Sfx.muffle(false)
	Sfx.music(&"menu", 2.5)

## Hordas: os inimigos saem dos portais. `level` e' o indice em Horde.RANKS.
func start_horde(level: int, instant := false) -> void:
	Game.mode = Game.Mode.HORDE
	Game.difficulty = level
	_begin(instant)
	horde.start(level)

## Treino: os quatro bonecos e a lista de licoes.
func start_training(instant := false) -> void:
	Game.mode = Game.Mode.TRAINING
	_begin(instant)

func start_game(instant := false) -> void: start_training(instant)

func _begin(instant: bool) -> void:
	horde.stop()
	_reset_player()
	Game.reset_run()
	_show_dummies(Game.mode == Game.Mode.TRAINING)
	player.showcase = false
	camera.yaw = player.yaw
	camera.pitch = 0.12
	camera.set_mode(CameraRig.Mode.FOLLOW, 1.5)      # a camera do menu desliza ate' as costas do personagem
	if instant: camera.snap()
	Game.set_state(Game.State.PLAYING)
	player.control_enabled = true
	Sfx.muffle(false)
	Sfx.music(&"combo", 2.0)

## Os bonecos so' existem no treino: nas hordas somem, sem colisao e fora da lista de alvos.
func _show_dummies(on: bool) -> void:
	for d in dummies: d.set_present(on)

## Fim de uma partida de hordas. A cena continua por um instante antes do resultado.
func _on_over(won: bool) -> void:
	Game.victory = won
	player.control_enabled = false if not won else player.control_enabled
	Settings.record_run(Game.difficulty, horde.wave if won else horde.wave - 1, won, Game.play_time, player.combat.best_combo)
	await get_tree().create_timer(2.6 if won else 2.2, false).timeout
	if Game.state != Game.State.PLAYING or horde.phase != Horde.Phase.OVER: return
	player.control_enabled = false
	Game.set_state(Game.State.RESULT)
	Sfx.muffle(true)
	Sfx.play(&"victory" if won else &"defeat")

func pause() -> void:
	if Game.state != Game.State.PLAYING: return
	player.control_enabled = false
	Game.set_state(Game.State.PAUSED)
	Sfx.muffle(true)
	Sfx.play(&"ui_open")

func resume() -> void:
	if Game.state != Game.State.PAUSED: return
	Game.set_state(Game.State.PLAYING)
	Sfx.muffle(false)
	_give_control()

func open_inventory() -> void:
	if Game.state != Game.State.PLAYING or not player.is_on_floor() or not player.alive or player.ghost: return
	player.control_enabled = false
	player.showcase = true
	player.velocity = Vector3.ZERO
	player.combat.draw_sword(false)
	# o personagem continua animado enquanto o mundo espera
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.set_physics_process(false)
	player.combat.set_physics_process(false)
	camera.process_mode = Node.PROCESS_MODE_ALWAYS
	camera.set_mode(CameraRig.Mode.SHOWCASE)
	Game.set_state(Game.State.INVENTORY)
	Sfx.muffle(true)
	Sfx.play(&"ui_open")

func close_inventory() -> void:
	if Game.state != Game.State.INVENTORY: return
	player.visual.rotation.y = PI
	player.showcase = false
	player.set_physics_process(true)
	player.combat.set_physics_process(true)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	camera.process_mode = Node.PROCESS_MODE_INHERIT
	camera.set_mode(CameraRig.Mode.FOLLOW)
	Game.set_state(Game.State.PLAYING)
	Sfx.muffle(false)
	Sfx.play(&"ui_back")
	_give_control()

## Devolve o controle no quadro seguinte: o clique que fechou o menu nao vira golpe.
func _give_control() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if Game.state == Game.State.PLAYING: player.control_enabled = true

func _reset_player() -> void:
	var spawn: Marker3D = world.get_node("Marcadores/InicioJogador")
	player.process_mode = Node.PROCESS_MODE_INHERIT
	for k: CombatKit in player.combat.kits.values(): k.halt()
	player.teleport(spawn.global_position, 0.0)
	player.revive()
	player.combat.draw_sword(false)
	Fx.clear()
	SpellFx.clear()

func restart() -> void:
	if Game.mode == Game.Mode.HORDE:
		start_horde(Game.difficulty, true)
		Sfx.relax()
		Game.state_changed.emit(Game.state)
		return
	Game.reset_run()
	_reset_player()
	camera.yaw = player.yaw
	camera.snap()
	for d in dummies: d.restore()
	Sfx.relax()
	Game.state_changed.emit(Game.state)

func quit() -> void:
	Settings.save()
	Sfx.shutdown()
	for i in 6: await get_tree().process_frame
	get_tree().quit()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"pause"):
		match Game.state:
			Game.State.PLAYING: pause()
			Game.State.INVENTORY: close_inventory()
	elif e.is_action_pressed(&"inventory"):
		match Game.state:
			Game.State.PLAYING: open_inventory()
			Game.State.INVENTORY: close_inventory()
	elif Game.playing():
		if e.is_action_pressed(&"foot_ik"):
			player.foot_ik = not player.foot_ik
			ui.toast("Apoio dos pés: %s" % ("ligado" if player.foot_ik else "desligado"))
		elif e.is_action_pressed(&"weapon_next"): _cycle_weapon(1)
		elif e.is_action_pressed(&"weapon_prev"): _cycle_weapon(-1)

## A roda percorre so' as armas da classe atual; a classe se troca no arsenal.
func _cycle_weapon(step: int) -> void:
	if player.ghost or not player.alive: return
	var list := player.arsenal()
	player.equip(list[posmod(list.find(player.weapon) + step, list.size())].id)
	Settings.set_value(Player.CLASSES[player.class_id].setting, String(player.weapon.id))
	Sfx.play(&"ui_equip")
	ui.toast(player.weapon.display_name)

func _notification(what: int) -> void:
	# perder o foco pausa a partida (mouse capturado nao fica preso)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and Game.state == Game.State.PLAYING and not OS.has_feature("movie") and not "--livre" in OS.get_cmdline_user_args(): pause()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST: quit()
