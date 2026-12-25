class_name GateMenu
extends Control
## Escolha da dificuldade: quatro portoes, da Vigilia (E) ao Apocalipse (S), e a classe que vai lutar.

signal chosen(level: int)
signal closed

const STATS := [["Hordas", 0.0, 8.0], ["Inimigos", 0.5, 2.1], ["Força", 0.4, 1.8], ["Resistência", 0.6, 1.45]]

var player: Player
var _gates: Array[Gate] = []
var _name: Label
var _text: Label
var _record: Label
var _bars: Bars
var _class_row: SettingRow
var _level := 1

func _init(p: Player) -> void: player = p

func _ready() -> void:
	UiKit.full(self)
	theme = UiKit.theme()
	add_child(UiKit.backdrop())
	var m := MarginContainer.new()
	UiKit.full(m)
	for s: String in ["left", "right"]: m.add_theme_constant_override("margin_" + s, 90)
	m.add_theme_constant_override("margin_top", 26)
	m.add_theme_constant_override("margin_bottom", 20)
	add_child(m)
	var v := UiKit.vbox(4)
	m.add_child(v)
	v.add_child(UiKit.label("Escolha o portão", 80, UiKit.IVORY, "logo", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.Rule.new(30, true))
	var row := UiKit.hbox(26)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	_level = clampi(int(Settings.get_value("horde/difficulty")), 0, Horde.RANKS.size() - 1)
	for i in Horde.RANKS.size():
		var g := Gate.new(i)
		g.focus_entered.connect(_describe.bind(i))
		g.pressed.connect(_choose.bind(i))
		row.add_child(g)
		_gates.append(g)
	var low := UiKit.hbox(60)
	low.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(low)
	var left := UiKit.vbox(2)
	left.custom_minimum_size.x = 760
	low.add_child(left)
	_name = UiKit.label("", 44, UiKit.IVORY, "title700")
	left.add_child(_name)
	_text = UiKit.label("", 27, UiKit.TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(760, 74)
	left.add_child(_text)
	_record = UiKit.label("", 25, UiKit.GOLD, "bold")
	left.add_child(_record)
	_bars = Bars.new()
	low.add_child(_bars)
	var foot := UiKit.hbox(40)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(foot)
	var back := UiKit.Item.new("Voltar", false)
	back.pressed.connect(_close)
	back.custom_minimum_size.x = 220
	foot.add_child(back)
	_class_row = SettingRow.new(SettingRow.Kind.CHOICE, "Classe")
	_class_row.custom_minimum_size.x = 560
	_class_row.options = Player.CLASSES.keys().map(func(c: StringName) -> Array: return [c, Player.CLASSES[c].name])
	_class_row.value = player.class_id
	_class_row.value_changed.connect(func(c: Variant) -> void:
		player.set_class(c)
		Settings.set_value("player/class", String(c))
		_describe(_level))
	foot.add_child(_class_row)
	var tip := UiKit.label("Armas e magias: arsenal (%s) durante a luta" % Settings.key_label(&"inventory"), 24, Color(UiKit.MUTED, 0.95))
	tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(tip)
	UiKit.fade_in(self, 0.22)
	focus()

func focus() -> void: _take.call_deferred()

func _take() -> void:
	if is_inside_tree(): _gates[_level].grab_focus()

func _describe(i: int) -> void:
	_level = i
	var r := Horde.RANKS[i]
	_name.text = r.name
	_name.add_theme_color_override("font_color", (r.color as Color).lerp(Color.WHITE, 0.45))
	_text.text = r.text
	var b := Settings.record(i)
	if b.is_empty(): _record.text = "Ainda não desafiado"
	elif b.won: _record.text = "Selado em %s  ·  maior combo %d" % [ResultMenu.clock(b.time), b.combo]
	else: _record.text = "Melhor: %d de %d hordas  ·  maior combo %d" % [b.waves, r.waves, b.combo]
	_bars.show_rank(r)
	for g in _gates: g.on = g.level == i

func _choose(i: int) -> void:
	Settings.set_value("horde/difficulty", i)
	Settings.save()
	chosen.emit(i)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_cancel") or e.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	Settings.save()
	Sfx.play(&"ui_back")
	closed.emit()
	queue_free()

## Um portao: arco de ferro, vortice na cor da classificacao e a letra acesa no meio.
class Gate extends Button:
	const W := 372.0
	const H := 560.0
	const K := W / 660.0                       ## escala da arte do arco, feita para 660 de largura
	var level := 0
	var on := false
	var k := 0.0
	var _pane := ColorRect.new()
	var _mat := ShaderMaterial.new()
	func _init(i: int) -> void:
		level = i
		custom_minimum_size = Vector2(W, H)
		flat = true
		for st: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]: add_theme_stylebox_override(st, StyleBoxEmpty.new())
		_mat.shader = load("res://shaders/gate_ui.gdshader")
		_mat.set_shader_parameter("noise_tex", load("res://assets/fx/noise.png"))
		_mat.set_shader_parameter("tint", Horde.RANKS[i].color)
		_pane.material = _mat
		_pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pane.show_behind_parent = true
		_pane.position = Vector2(60.0, 100.0) * K
		_pane.size = Vector2(540.0 * K, H - 100.0 * K - 34.0)
		_mat.set_shader_parameter("size", _pane.size)
		_mat.set_shader_parameter("spring", 414.8 * K)
		add_child(_pane)
		UiKit.hover_focus(self)
		focus_entered.connect(func() -> void: Sfx.play(&"ui_move"))
	func _process(d: float) -> void:
		k = lerpf(k, 1.0 if on else 0.0, 1.0 - exp(-9.0 * d))
		_mat.set_shader_parameter("focus", k)
		queue_redraw()
	func _draw() -> void:
		var r := Horde.RANKS[level]
		var c: Color = r.color
		var t := UiKit.art("arch")
		var iron := Color(0.62, 0.60, 0.63).lerp(Color(1.25, 1.15, 1.05), k)
		var h := H - 34.0
		draw_texture_rect_region(t, Rect2(0, 0, W, h), Rect2(0, 0, t.get_width(), t.get_height() * h / (1140.0 * K)), iron)
		draw_texture_rect(UiKit.art("rule"), Rect2(W * 0.5 - 120, h - 40, 240, 80), false, iron)
		var f := UiKit.font("title900")
		var s := 172
		var w := f.get_string_size(r.rank, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.003 + level)
		draw_set_transform(Vector2(W * 0.5, H * 0.60), 0.0, Vector2.ONE * (1.0 + 0.06 * k))
		for g: Array in [[34, 0.10], [18, 0.20]]: draw_string_outline(f, Vector2(-w * 0.5, s * 0.33), r.rank, HORIZONTAL_ALIGNMENT_LEFT, -1, s, g[0], Color(c, float(g[1]) * k * (0.7 + 0.3 * beat)))
		draw_string_outline(f, Vector2(-w * 0.5, s * 0.33), r.rank, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 12, Color(0.02, 0.008, 0.014, 0.75))
		draw_string(f, Vector2(-w * 0.5, s * 0.33), r.rank, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(UiKit.MUTED).lerp(c.lerp(Color.WHITE, 0.55), 0.25 + 0.75 * k))
		draw_set_transform(Vector2.ZERO)
		var n := UiKit.font("title700")
		var nw := n.get_string_size(r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		draw_string_outline(n, Vector2((W - nw) * 0.5, H * 0.86), r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 8, Color(0, 0, 0, 0.6))
		draw_string(n, Vector2((W - nw) * 0.5, H * 0.86), r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, UiKit.TEXT.lerp(Color.WHITE, k))

class Bars extends Control:
	var vals: Array[float] = [0, 0, 0, 0]
	var cur: Array[float] = [0, 0, 0, 0]
	var c := Color.WHITE
	func _init() -> void: custom_minimum_size = Vector2(620, 150)
	func show_rank(r: Dictionary) -> void:
		c = r.color
		var v := [float(r.waves), float(r.count), float(r.damage), float(r.hp)]
		for i in 4: vals[i] = clampf(inverse_lerp(GateMenu.STATS[i][1], GateMenu.STATS[i][2], v[i]), 0.06, 1.0)
	func _process(d: float) -> void:
		for i in 4: cur[i] = lerpf(cur[i], vals[i], 1.0 - exp(-10.0 * d))
		queue_redraw()
	func _draw() -> void:
		for i in 4:
			var y := 24.0 + i * 36.0
			draw_string(UiKit.font("body"), Vector2(0, y + 8), GateMenu.STATS[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 27, UiKit.TEXT)
			for j in 10:                       # dez pedras: acendem conforme o valor
				var lit := clampf(cur[i] * 10.0 - j, 0.0, 1.0)
				draw_colored_polygon(UiKit.lozenge(Vector2(180 + j * 42.0, y), 12.0, 14.0), Color(0.05, 0.03, 0.04, 0.9))
				if lit > 0.0: draw_colored_polygon(UiKit.lozenge(Vector2(180 + j * 42.0, y), 9.5 * lit, 11.5 * lit), c.lerp(Color.WHITE, 0.15))
				draw_polyline(PackedVector2Array(Array(UiKit.lozenge(Vector2(180 + j * 42.0, y), 12.0, 14.0)) + [Vector2(180 + j * 42.0, y - 14.0)]), Color(UiKit.GOLD, 0.45), 1.2, true)
