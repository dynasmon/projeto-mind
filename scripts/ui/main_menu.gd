class_name MainMenu
extends Control
## Menu principal: uma janela ogival da catedral aberta sobre a praca ao vivo.

signal start
signal training
signal options
signal credits
signal quit

var _first: Button
var _title: Control
var _window: Lancet

func _ready() -> void:
	UiKit.full(self)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := UiKit.gradient(Color(0.015, 0.008, 0.012, 0.90), Color(0.015, 0.008, 0.012, 0.0))
	g.anchor_bottom = 1.0
	g.anchor_right = 0.60
	add_child(g)
	var low := UiKit.gradient(Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.65), false)
	low.anchor_top = 0.72
	low.anchor_right = 1.0
	low.anchor_bottom = 1.0
	add_child(low)
	_window = Lancet.new()
	add_child(_window)
	var v := UiKit.vbox(4)
	v.position = Vector2(Lancet.LEFT + 330.0 - 215.0, 0)
	v.custom_minimum_size.x = 430
	add_child(v)
	var place := func() -> void: v.position.y = _window.lift() + 386.0
	_window.resized.connect(place)
	place.call()
	_title = Logo.new()
	v.add_child(_title)
	var rule := UiKit.Rule.new(64, true)
	v.add_child(rule)
	for it: Array in [["Jogar", start], ["Treino", training], ["Opções", options], ["Créditos", credits], ["Sair", quit]]:
		var b := UiKit.Item.new(it[0])
		b.pressed.connect((it[1] as Signal).emit)
		v.add_child(b)
		if _first == null: _first = b
		if it[0] == "Sair": UiKit.wrap_focus(_first, b)
	var ver := UiKit.label("Versão %s  ·  Godot %s" % [ProjectSettings.get_setting("application/config/version"), Engine.get_version_info().string.get_slice("-", 0)], 21, Color(UiKit.MUTED, 0.75))
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.offset_right = -44
	ver.offset_bottom = -30
	add_child(ver)
	UiKit.fade_in(self, 0.9)
	focus()

func focus() -> void:
	_take_focus.call_deferred()

func _take_focus() -> void:
	if is_inside_tree() and _first.focus_mode != Control.FOCUS_NONE: _first.grab_focus()

## Sai de cena sem corte: a camera assume enquanto o menu some.
func leave() -> void:
	set_process_unhandled_input(false)
	for b in find_children("*", "Button", true, false):
		(b as Button).disabled = true
		(b as Button).focus_mode = Control.FOCUS_NONE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.45)
	t.tween_callback(queue_free)

func _unhandled_input(e: InputEvent) -> void:
	# setas/controle retomam a navegacao se o foco se perdeu
	if get_viewport().gui_get_focus_owner() == null and (e.is_action_pressed(&"ui_down") or e.is_action_pressed(&"ui_up")): focus()

## Arco ogival de ferro com a rosacea acesa; os pilares descem ate' o fim da tela em qualquer proporcao.
class Lancet extends Control:
	const LEFT := 70.0
	const ART := Vector2(660, 1140)
	const ROSE := Vector2(330, 258)            ## centro da rosacea na imagem
	var _pane: ColorRect
	var _rose: UiKit.Rosace
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		UiKit.full(self)
		_pane = ColorRect.new()
		_pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pane.show_behind_parent = true
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/arcade.gdshader")
		_pane.material = m
		add_child(_pane)
		_rose = UiKit.Rosace.new(202.0, false)
		_rose.show_behind_parent = true
		_rose.put(&"inner", 0.32)
		_rose.put(&"power", 0.0)
		add_child(_rose)
		create_tween().tween_method(func(x: float) -> void: _rose.put(&"power", x), 0.0, 1.0, 2.4).set_delay(0.3).set_trans(Tween.TRANS_SINE)
		resized.connect(_place)
		_place()
	func lift() -> float: return maxf(0.0, (size.y - 1080.0) * 0.30) - 14.0
	func _place() -> void:
		var y := lift()
		var apex := y + 100.0
		_pane.position = Vector2(LEFT + 60.0, apex)
		_pane.size = Vector2(540, maxf(100.0, size.y - apex))
		var m := _pane.material as ShaderMaterial
		m.set_shader_parameter("size", _pane.size)
		m.set_shader_parameter("spring", 414.8)
		m.set_shader_parameter("rose", Vector2(270, ROSE.y - 100.0))
		_rose.position = Vector2(LEFT, y) + ROSE - Vector2(101, 101)
		queue_redraw()
	func _draw() -> void:
		var t := UiKit.art("arch")
		var y := lift()
		var h := minf(ART.y, size.y - y)
		draw_texture_rect_region(t, Rect2(LEFT, y, ART.x, h), Rect2(0, 0, t.get_width(), t.get_height() * h / ART.y))
		if h < size.y - y: draw_texture_rect_region(t, Rect2(LEFT, y + h, ART.x, size.y - y - h), Rect2(0, t.get_height() - 5, t.get_width(), 2))

## Titulo em textura, com brasa pulsando por tras das letras.
class Logo extends Control:
	var t := 0.0
	func _init() -> void:
		custom_minimum_size = Vector2(430, 184)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		t += d
		queue_redraw()
	func _draw() -> void:
		var f := UiKit.font("logo")
		var top := UiKit.font("title700")
		var w := top.get_string_size("Projeto", HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		var c := size.x * 0.5
		draw_string(top, Vector2(c - w * 0.5, 26), "Projeto", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UiKit.GOLD)
		for s: float in [-1.0, 1.0]: UiKit.draw_fade(self, Vector2(c + (w * 0.5 + 14.0) * s, 16), Vector2(c + (w * 0.5 + 120.0) * s, 16), Color(UiKit.GOLD, 0.7), 1.4)
		var z := 178
		var lw := f.get_string_size("Mind", HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
		var at := Vector2(c - lw * 0.5, 170)
		var ember := 0.5 + 0.5 * sin(t * 1.3)
		draw_string_outline(f, at, "Mind", HORIZONTAL_ALIGNMENT_LEFT, -1, z, 30, Color(UiKit.CRIMSON, 0.10 + 0.07 * ember))
		draw_string_outline(f, at, "Mind", HORIZONTAL_ALIGNMENT_LEFT, -1, z, 14, Color(UiKit.CRIMSON, 0.20 + 0.12 * ember))
		draw_string(f, at + Vector2(0, 5), "Mind", HORIZONTAL_ALIGNMENT_LEFT, -1, z, Color(0, 0, 0, 0.7))
		draw_string(f, at, "Mind", HORIZONTAL_ALIGNMENT_LEFT, -1, z, UiKit.IVORY)
