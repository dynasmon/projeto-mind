class_name OptionsMenu
extends Control
## Opcoes: video, som, controles e jogo. Tudo se aplica na hora.

signal closed

var _pages: Array[ScrollContainer] = []
var _hint: Label
var _info: Label
var _tabs: UiKit.Tabs

func _ready() -> void:
	UiKit.full(self)
	theme = UiKit.theme()
	add_child(UiKit.backdrop())
	var m := MarginContainer.new()
	UiKit.full(m)
	for s: String in ["left", "right"]: m.add_theme_constant_override("margin_" + s, 150)
	m.add_theme_constant_override("margin_top", 44)
	m.add_theme_constant_override("margin_bottom", 36)
	add_child(m)
	var v := UiKit.vbox(10)
	m.add_child(v)
	v.add_child(UiKit.label("Opções", 88, UiKit.IVORY, "logo"))
	v.add_child(UiKit.Rule.new(40))
	_tabs = UiKit.Tabs.new(["Vídeo", "Som", "Controles", "Jogo"])
	_tabs.changed.connect(_show)
	v.add_child(_tabs)
	var panel := PanelContainer.new()
	var iron := UiKit.panel_box(0.74, 40)
	iron.content_margin_left = 66
	iron.content_margin_right = 60
	panel.add_theme_stylebox_override("panel", iron)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(panel)
	var stack := Control.new()
	panel.add_child(stack)
	for rows: Array in [_video(), _audio(), _controls(), _game()]:
		var sc := ScrollContainer.new()
		UiKit.full(sc)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.follow_focus = true
		var box := UiKit.vbox(2)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(box)
		for r: Control in rows:
			box.add_child(r)
			if r is SettingRow: r.focus_entered.connect(func() -> void: _hint.text = (r as SettingRow).hint)
		stack.add_child(sc)
		_pages.append(sc)
	var foot := UiKit.hbox(24)
	v.add_child(foot)
	_hint = UiKit.label("", 25, UiKit.GOLD)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_hint)
	_info = UiKit.label("", 22, Color(UiKit.MUTED, 0.9), "body", HORIZONTAL_ALIGNMENT_RIGHT)
	foot.add_child(_info)
	var b := UiKit.hbox(10)
	v.add_child(b)
	var back := UiKit.Item.new("Voltar", false)
	back.pressed.connect(_close)
	b.add_child(back)
	var res := UiKit.Item.new("Restaurar padrão", false)
	res.pressed.connect(Settings.reset)
	b.add_child(res)
	_show(0)
	UiKit.fade_in(self, 0.18)

func _process(_d: float) -> void:
	var s := get_viewport().scaling_3d_scale
	var win := get_window().size
	_info.text = "%s  ·  %d×%d (3D %d%%)  ·  %d FPS" % [Settings.adapter, win.x, win.y, roundi(s * 100.0), Engine.get_frames_per_second()]

func _pct(v: float) -> String: return "%d%%" % roundi(v * 100.0)

func _video() -> Array:
	var auto := "Automática (%s)" % Settings.QUALITY_NAMES[Settings.detected_quality()]
	return [
		SettingRow.choice("video/quality", "Qualidade gráfica", [[-1, auto], [0, "Baixa"], [1, "Média"], [2, "Alta"], [3, "Ultra"]], "Sombras, reflexos, névoa volumétrica e chuva. Automática escolhe pela placa de vídeo."),
		SettingRow.slider("video/render_scale", "Resolução 3D", 0.5, 1.0, 0.05, _pct, "Abaixo de 100% a imagem é ampliada com FSR; a interface continua nítida."),
		SettingRow.toggle("video/dynamic_resolution", "Resolução dinâmica", "Reduz a resolução 3D sozinha para manter 60 FPS nos momentos pesados."),
		SettingRow.toggle("video/fullscreen", "Tela cheia", "Atalho: F11."),
		SettingRow.toggle("video/vsync", "Sincronização vertical", "Evita cortes na imagem."),
		SettingRow.choice("video/fps_limit", "Limite de FPS", [[0, "Sem limite"], [30, "30"], [60, "60"], [120, "120"], [144, "144"], [240, "240"]], "Limitar economiza energia em notebooks."),
		SettingRow.slider("video/fov", "Campo de visão", 50.0, 90.0, 1.0, func(v: float) -> String: return "%d°" % int(v), "Padrão: 62°."),
		SettingRow.slider("video/brightness", "Brilho", 0.7, 1.5, 0.05, _pct, "Ajuste até enxergar os detalhes da catedral sem lavar a noite."),
		SettingRow.toggle("video/show_fps", "Mostrar desempenho", "FPS e tempo de quadro no canto da tela. Atalho: F3."),
	]

func _audio() -> Array:
	return [
		SettingRow.slider("audio/master", "Volume geral", 0.0, 1.0, 0.05, _pct),
		SettingRow.slider("audio/music", "Música", 0.0, 1.0, 0.05, _pct, "Começa lenta e vira rock cada vez mais pesado conforme o combo e o estilo sobem."),
		SettingRow.slider("audio/sfx", "Efeitos", 0.0, 1.0, 0.05, _pct),
		SettingRow.slider("audio/ambience", "Ambiente", 0.0, 1.0, 0.05, _pct, "Chuva, fogo e trovões."),
	]

func _controls() -> Array:
	var a: Array = [
		SettingRow.slider("input/sensitivity", "Sensibilidade", 0.2, 3.0, 0.05, _pct, "Vale para mouse e controle."),
		SettingRow.toggle("input/invert_y", "Inverter eixo vertical"),
		SettingRow.toggle("input/vibration", "Vibração do controle"),
	]
	for id: StringName in Settings.REBINDABLE: a.append(SettingRow.bind(id, Settings.REBINDABLE[id]))
	return a

func _game() -> Array:
	return [
		SettingRow.toggle("game/training", "Lista de treino", "Mostra as lições no canto da tela."),
		SettingRow.toggle("game/aim_assist", "Ajuda de mira nos golpes", "Vira o personagem até 40° para o alvo mais próximo da câmera."),
		SettingRow.toggle("game/damage_numbers", "Números de dano"),
		SettingRow.toggle("game/blood", "Sangue", "Desligado, os golpes soltam sombra em vez de sangue."),
		SettingRow.toggle("game/hitstop", "Pausa de impacto", "Congela a ação por alguns centésimos em golpes fortes."),
		SettingRow.slider("game/shake", "Tremor de câmera", 0.0, 1.5, 0.1, _pct, "Zero desliga por completo."),
		SettingRow.toggle("game/screen_fx", "Efeitos de tela", "Aberração cromática, linhas de velocidade e a tela que se estilhaça nos especiais."),
		SettingRow.toggle("game/flashes", "Relâmpagos fortes", "Desligue se tiver sensibilidade à luz."),
	]

func _show(i: int) -> void:
	for n in _pages.size(): _pages[n].visible = n == i
	_hint.text = ""
	var first := _pages[i].get_child(0).get_child(0) as Control
	if first and is_inside_tree(): first.grab_focus.call_deferred()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_cancel") or e.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	Settings.save()
	Sfx.play(&"ui_back")
	closed.emit()
	queue_free()
