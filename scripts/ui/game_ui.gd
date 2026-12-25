class_name GameUI
extends CanvasLayer
## Raiz da interface: decide qual tela aparece em cada estado do jogo.

var main: Node
var hud: Hud
var _loading: LoadingScreen
var _menu: MainMenu
var _pause: PauseMenu
var _inventory: InventoryMenu
var _result: ResultMenu
var _sub: Control                            ## opcoes ou creditos por cima de outra tela
var _fade: ColorRect
var _toast: Label
var _toast_tween: Tween
var _perf: Label

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade = ColorRect.new()
	UiKit.full(_fade)
	_fade.color = Color.BLACK
	_fade.modulate.a = 0.0
	_fade.z_index = 50
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_toast = UiKit.label("", 36, UiKit.IVORY, "title700", HORIZONTAL_ALIGNMENT_CENTER)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = -286
	_toast.offset_bottom = -240
	_toast.modulate.a = 0.0
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	add_child(_toast)
	_perf = UiKit.label("", 22, UiKit.GOLD, "bold")
	_perf.position = Vector2(12, 6)
	_perf.z_index = 60
	_perf.add_theme_constant_override("outline_size", 6)
	_perf.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	add_child(_perf)
	Game.state_changed.connect(_on_state)

# --- carregamento ------------------------------------------------------------------
func show_loading() -> void:
	_loading = LoadingScreen.new()
	add_child(_loading)

func set_loading(v: float) -> void:
	if _loading: _loading.set_progress(v)

func bind(m: Node) -> void:
	main = m
	hud = Hud.new(m.player, m.camera, m.dummies, m.horde)
	hud.visible = false
	add_child(hud)
	move_child(hud, 0)

func _on_state(s: Game.State) -> void:
	if s != Game.State.LOADING and _loading: _end_loading()
	if hud:
		hud.visible = s == Game.State.PLAYING
		hud.process_mode = Node.PROCESS_MODE_INHERIT if s == Game.State.PLAYING else Node.PROCESS_MODE_DISABLED
	if s != Game.State.PAUSED and _pause:
		_pause.queue_free()
		_pause = null
	if s != Game.State.INVENTORY and _inventory:
		_inventory.queue_free()
		_inventory = null
	if s != Game.State.RESULT and _result:
		_result.queue_free()
		_result = null
	if s != Game.State.MENU and _menu:
		_menu.leave()
		_menu = null
		if hud: UiKit.fade_in(hud, 0.8, 0.7)
	match s:
		Game.State.MENU: _open_menu()
		Game.State.PAUSED: _open_pause()
		Game.State.INVENTORY: _open_inventory()
		Game.State.RESULT: _open_result()

func _end_loading() -> void:
	var l := _loading
	_loading = null
	l.propagate_call(&"set_mouse_filter", [Control.MOUSE_FILTER_IGNORE])      # o menu ja' responde enquanto ela some
	var t := create_tween()
	t.tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.15)
	t.tween_callback(l.queue_free)

## Escurece a tela, executa a troca e volta.
func transition(action: Callable) -> void:
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", 1.0, 0.32)
	t.tween_callback(action)
	t.tween_interval(0.12)
	t.tween_property(_fade, "modulate:a", 0.0, 0.5)
	t.tween_callback(func() -> void: _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE)

# --- telas -------------------------------------------------------------------------
func _open_menu() -> void:
	_menu = MainMenu.new()
	_menu.start.connect(_open_sub.bind("portoes"))
	_menu.training.connect(func() -> void:
		Sfx.play(&"ui_start")
		main.start_training())
	_menu.options.connect(_open_sub.bind("opcoes"))
	_menu.credits.connect(_open_sub.bind("creditos"))
	_menu.quit.connect(func() -> void: transition(main.quit))
	add_child(_menu)
	move_child(_menu, 1)

func _open_pause() -> void:
	_pause = PauseMenu.new()
	_pause.resume.connect(main.resume)
	_pause.options.connect(_open_sub.bind("opcoes"))
	_pause.restart.connect(func() -> void: transition(func() -> void:
		main.resume()
		main.restart()))
	_pause.to_menu.connect(func() -> void: transition(main.show_menu))
	_pause.quit.connect(func() -> void: transition(main.quit))
	add_child(_pause)
	move_child(_pause, 1)

func _open_result() -> void:
	_result = ResultMenu.new(main)
	_result.again.connect(func() -> void: transition(func() -> void: main.start_horde(Game.difficulty, true)))
	_result.change.connect(_open_sub.bind("portoes"))
	_result.to_menu.connect(func() -> void: transition(main.show_menu))
	add_child(_result)
	move_child(_result, 1)

func _open_inventory() -> void:
	_inventory = InventoryMenu.new(main.player, main.camera)
	_inventory.closed.connect(main.close_inventory)
	add_child(_inventory)
	move_child(_inventory, 1)

func _open_sub(id: String) -> void:
	if _sub: return
	var under: Control = _menu if _menu else (_result if _result else _pause)
	match id:
		"opcoes": _sub = OptionsMenu.new()
		"creditos": _sub = CreditsScreen.new()
		"portoes":
			_sub = GateMenu.new(main.player)
			(_sub as GateMenu).chosen.connect(func(level: int) -> void:
				var from_result := Game.state == Game.State.RESULT
				_sub.queue_free()
				_sub = null
				Sfx.play(&"ui_start")
				if from_result: transition(func() -> void: main.start_horde(level, true))
				else: main.start_horde(level))
	under.visible = false
	under.process_mode = Node.PROCESS_MODE_DISABLED
	_sub.connect("closed", func() -> void:
		_sub = null
		if is_instance_valid(under):
			under.visible = true
			under.process_mode = Node.PROCESS_MODE_INHERIT
			under.call("focus"))
	add_child(_sub)
	move_child(_sub, get_child_count() - 1)

# --- avisos ------------------------------------------------------------------------
func toast(t: String) -> void:
	_toast.text = t
	if _toast_tween: _toast_tween.kill()
	_toast_tween = create_tween()
	_toast.modulate.a = 1.0
	_toast_tween.tween_interval(1.1)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"toggle_fps"): Settings.set_value("video/show_fps", not Settings.get_value("video/show_fps"))
	elif e.is_action_pressed(&"toggle_fullscreen"): Settings.set_value("video/fullscreen", not Settings.get_value("video/fullscreen"))
	elif e.is_action_pressed(&"toggle_hud") and Game.playing(): hud.visible = not hud.visible

func _process(_d: float) -> void:
	_perf.visible = Settings.get_value("video/show_fps")
	if not _perf.visible or Engine.get_process_frames() % 10 != 0: return
	var fps := maxf(Engine.get_frames_per_second(), 1.0)
	_perf.text = "%d FPS  ·  %.1f ms  ·  %d objetos  ·  %.2f M tri  ·  3D %d%%" % [fps, 1000.0 / fps, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, roundi(get_viewport().scaling_3d_scale * 100.0)]
