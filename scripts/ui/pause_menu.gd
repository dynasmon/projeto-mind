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
	v.add_child(UiKit.label("Pausa", 104, UiKit.IVORY, "logo"))
	v.add_child(UiKit.Rule.new(56))
	for it: Array in [["Continuar", resume], ["Opções", options], ["Recomeçar" if Game.mode == Game.Mode.HORDE else "Reiniciar treino", restart], ["Menu principal", to_menu], ["Sair do jogo", quit]]:
		var b := UiKit.Item.new(it[0])
		b.pressed.connect((it[1] as Signal).emit)
		v.add_child(b)
		if _first == null: _first = b
		if it[0] == "Sair do jogo": UiKit.wrap_focus(_first, b)
	v.add_child(UiKit.space(26))
	var k: Combat = Game.main.player.combat
	var st := UiKit.hbox(38)
	for it: Array in [["Tempo", "%d:%02d" % [int(Game.play_time) / 60, int(Game.play_time) % 60]], ["Dano", str(Game.damage_total)], ["Maior combo", str(k.best_combo)], ["Estilo", Game.RANKS[Game.best_rank] if Game.best_rank > 0 else "—"], ["Abates", str(Game.kills)]]:
		var col := UiKit.vbox(0)
		col.add_child(UiKit.label(it[0], 24, UiKit.GOLD, "title500"))
		col.add_child(UiKit.label(it[1], 35, UiKit.IVORY, "title900" if it[0] == "Estilo" else "impact"))
		st.add_child(col)
	v.add_child(st)
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", UiKit.panel_box(0.80, 54, true))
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
	## [texto, acoes, rotulo no controle]. As habilidades mudam com a classe e a arma.
	static func rows() -> Array:
		var p: Player = Game.main.player
		var kit := p.combat.kit
		var mage := p.class_id == &"mago"
		var out: Array = [
			["Mover", [&"move_forward", &"move_left", &"move_back", &"move_right"], "L"], ["Correr", [&"run"], ""], ["Pular / pulo duplo / parede", [&"jump"], ""],
			["Agachar", [&"crouch"], "R3"], ["Esquiva", [&"dash"], ""], ["Combo de magias" if mage else "Combo de espada", [&"attack"], ""], ["Iniciador", [&"dash", &"attack"], ""],
			["%s (segurar)" % (p.weapon.channel.display_name if mage else "Pistolas"), [&"shoot"], ""]]
		for i in 4: out.append([kit.slot_info(Combat.SLOTS[i]).name, [[&"skill_1", &"skill_2", &"skill_3", &"skill_q"][i]], ""])
		out.append(["Especial: %s" % kit.special_info().name, [&"special"], ""])
		out.append_array([["Trocar de arma", [], "roda"], ["Arsenal e classe", [&"inventory"], ""]])
		return out
	func _init() -> void:
		add_theme_constant_override("separation", 5)
	func _ready() -> void:
		_build()
		Settings.changed.connect(func(k: StringName) -> void:
			if k in [&"dispositivo", &"controles"]: _build())
	func _build() -> void:
		for c in get_children(): c.queue_free()
		add_child(UiKit.label("Controles", 40, UiKit.IVORY, "title700", HORIZONTAL_ALIGNMENT_CENTER))
		add_child(UiKit.space(4))
		var pad := Settings.last_input_pad
		for r: Array in rows():
			var h := UiKit.hbox(8)
			h.custom_minimum_size = Vector2(560, 34)
			var l := UiKit.label(r[0], 26)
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
		custom_minimum_size = Vector2(UiKit.key_width(t, 21, 34.0, 22.0), 33)
	func _draw() -> void: UiKit.draw_key(self, Rect2(Vector2.ZERO, size), text, 21)
