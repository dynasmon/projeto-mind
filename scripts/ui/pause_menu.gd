class_name PauseMenu
extends Control

signal resume
signal options
signal restart
signal to_menu
signal quit

var _first: Button

func _ready() -> void:
	UiKit.full(self)
	theme = UiKit.theme()
	add_child(UiKit.backdrop(0.9))
	var m := MarginContainer.new()
	UiKit.full(m)
	m.add_theme_constant_override("margin_left", 130)
	m.add_theme_constant_override("margin_right", 130)
	add_child(m)
	var h := UiKit.hbox(120)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	m.add_child(h)
	var v := UiKit.vbox(4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UiKit.label("Pausa", 64, UiKit.IVORY, "title700"))
	v.add_child(UiKit.Rule.new(34))
	for it: Array in [["Continuar", resume], ["Opções", options], ["Reiniciar treino", restart], ["Menu principal", to_menu], ["Sair do jogo", quit]]:
		var b := UiKit.Item.new(it[0])
		b.pressed.connect((it[1] as Signal).emit)
		v.add_child(b)
		if _first == null: _first = b
		if it[0] == "Sair do jogo": UiKit.wrap_focus(_first, b)
	v.add_child(UiKit.space(26))
	var k: Combat = Game.main.player.combat
	var st := UiKit.hbox(38)
	for it: Array in [["TEMPO", "%d:%02d" % [int(Game.play_time) / 60, int(Game.play_time) % 60]], ["DANO", str(Game.damage_total)], ["MAIOR COMBO", str(k.best_combo)], ["ESTILO", Game.RANKS[Game.best_rank] if Game.best_rank > 0 else "—"], ["BONECOS", str(Game.kills)]]:
		var col := UiKit.vbox(0)
		col.add_child(UiKit.label(it[0], 18, UiKit.MUTED, "caps"))
		col.add_child(UiKit.label(it[1], 32, UiKit.IVORY, "impact"))
		st.add_child(col)
	v.add_child(st)
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", UiKit.panel_box(0.72, 38))
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(c)
	c.add_child(ControlSheet.new())
	UiKit.fade_in(self, 0.16)
	focus()

func focus() -> void:
	_take_focus.call_deferred()

func _take_focus() -> void:
	if is_inside_tree() and _first.focus_mode != Control.FOCUS_NONE: _first.grab_focus()

func _unhandled_input(e: InputEvent) -> void:
	if not visible: return
	if e.is_action_pressed(&"pause") or e.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		resume.emit()

## Folha de controles, conforme o dispositivo em uso.
class ControlSheet extends VBoxContainer:
	const ROWS := [
		["Mover", [&"move_forward", &"move_left", &"move_back", &"move_right"], "L"], ["Correr", [&"run"], ""], ["Pular / pulo duplo / parede", [&"jump"], ""],
		["Agachar", [&"crouch"], "R3"], ["Esquiva", [&"dash"], ""], ["Combo de espada", [&"attack"], ""], ["Iniciador", [&"dash", &"attack"], ""], ["Pistolas (segurar)", [&"shoot"], ""],
		["Ascensão", [&"skill_1"], ""], ["Ciclone", [&"skill_2"], ""], ["Rajada", [&"skill_3"], ""], ["Onda Carmesim", [&"skill_q"], ""],
		["Trocar de arma", [], "roda"], ["Inventário", [&"inventory"], ""],
	]
	func _init() -> void:
		add_theme_constant_override("separation", 5)
	func _ready() -> void:
		_build()
		Settings.changed.connect(func(k: StringName) -> void:
			if k in [&"dispositivo", &"controles"]: _build())
	func _build() -> void:
		for c in get_children(): c.queue_free()
		add_child(UiKit.label("CONTROLES", 23, UiKit.CRIMSON_HOT, "caps"))
		add_child(UiKit.space(6))
		var pad := Settings.last_input_pad
		for r: Array in ROWS:
			var h := UiKit.hbox(8)
			h.custom_minimum_size = Vector2(560, 34)
			var l := UiKit.label(r[0], 25)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			if r[2] == "roda": h.add_child(KeyCap.new("← →" if pad else "RODA"))
			elif pad and r[2] != "": h.add_child(KeyCap.new(r[2]))
			else:
				for a: StringName in r[1]: h.add_child(KeyCap.new(Settings.key_label(a)))
			add_child(h)

class KeyCap extends Control:
	var text := ""
	func _init(t: String) -> void:
		text = t
		custom_minimum_size = Vector2(UiKit.key_width(t, 21, 34.0, 20.0), 32)
	func _draw() -> void: UiKit.draw_key(self, Rect2(Vector2.ZERO, size), text, 21)
