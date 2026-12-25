class_name UiKit
extends RefCounted
## Identidade visual da interface: cores, fontes, tema e pecas reutilizaveis.

const INK := Color("07080d")
const PANEL := Color(0.030, 0.035, 0.058, 0.88)
const LINE := Color(0.75, 0.80, 0.94, 0.16)
const IVORY := Color("f3efe6")
const TEXT := Color("d6dcec")
const MUTED := Color("8a94ad")
const CRIMSON := Color("d8324f")
const CRIMSON_HOT := Color("ff5d70")
const MOON := Color("9ec5ff")
const GOLD := Color("d9b36a")

static var _theme: Theme
static var _fonts := {}

static func font(id: String) -> Font:
	if _fonts.is_empty():
		var cinzel: FontFile = load("res://assets/fonts/Cinzel.ttf")
		for w: int in [500, 700, 900]:
			var v := FontVariation.new()
			v.base_font = cinzel
			v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
			v.spacing_glyph = 1
			_fonts["title%d" % w] = v
		_fonts["logo"] = load("res://assets/fonts/CinzelDecorative-Bold.ttf")
		_fonts["body"] = load("res://assets/fonts/BarlowCondensed-Medium.ttf")
		_fonts["bold"] = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
		_fonts["impact"] = load("res://assets/fonts/BarlowCondensed-BoldItalic.ttf")
		var spaced := FontVariation.new()
		spaced.base_font = _fonts["bold"]
		spaced.spacing_glyph = 3
		_fonts["caps"] = spaced
	return _fonts[id]

static func icon(id: String) -> Texture2D:
	return load("res://assets/ui/icons/%s.svg" % id)

static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = 26
	t.set_color("font_color", "Label", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font("bold_font", "RichTextLabel", font("bold"))
	for s: String in ["normal_font_size", "bold_font_size"]: t.set_font_size(s, "RichTextLabel", 25)
	# barra de rolagem fina
	for n: String in ["VScrollBar"]:
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(1, 1, 1, 0.05)
		bg.content_margin_left = 3
		bg.content_margin_right = 3
		var g := StyleBoxFlat.new()
		g.bg_color = Color(CRIMSON, 0.75)
		t.set_stylebox("scroll", n, bg)
		t.set_stylebox("scroll_focus", n, bg)
		for st: String in ["grabber", "grabber_highlight", "grabber_pressed"]: t.set_stylebox(st, n, g)
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	_theme = t
	return t

static func panel_box(alpha := 0.88, margin := 28) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(PANEL, alpha)
	b.border_color = LINE
	b.set_border_width_all(1)
	b.set_content_margin_all(margin)
	b.shadow_color = Color(0, 0, 0, 0.35)
	b.shadow_size = 24
	return b

static func label(text: String, size := 26, color := TEXT, face := "body", align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(face))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

static func space(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

## Fundo desfocado e escurecido por tras dos menus.
static func backdrop(strength := 1.0) -> ColorRect:
	var r := ColorRect.new()
	full(r)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ui_backdrop.gdshader")
	m.set_shader_parameter("strength", strength)
	r.material = m
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r

static func gradient(from: Color, to: Color, horizontal := true) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray([from, to])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256 if horizontal else 4
	t.height = 4 if horizontal else 256
	t.fill_to = Vector2(1, 0) if horizontal else Vector2(0, 1)
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## O mouse so' assume a selecao quando se move: ao pausar, o cursor reaparece parado no
## centro da tela e nao pode tirar o foco do primeiro item.
static func hover_focus(c: Control) -> void:
	c.gui_input.connect(func(e: InputEvent) -> void:
		if not e is InputEventMouseMotion or (e as InputEventMouseMotion).relative.is_zero_approx(): return
		if c.has_focus() or (c is BaseButton and (c as BaseButton).disabled): return
		c.grab_focus())

## Subir no primeiro item leva ao ultimo, e descer no ultimo volta ao primeiro.
static func wrap_focus(first: Control, last: Control) -> void:
	first.focus_neighbor_top = first.get_path_to(last)
	last.focus_neighbor_bottom = last.get_path_to(first)

## Botoes do mouse aparecem como desenho; o resto, como tecla. [lado aceso, nome por extenso]
const MOUSE := {"LMB": [-1, "Esquerdo"], "RMB": [1, "Direito"], "MMB": [0, "Meio"]}

static func key_width(text: String, size: int, least := 26.0, margin := 14.0) -> float:
	if MOUSE.has(text): return least
	return maxf(least, font("bold").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + margin)

static func draw_key(ci: CanvasItem, r: Rect2, text: String, size: int, alpha := 1.0) -> void:
	if MOUSE.has(text):
		draw_mouse(ci, r.get_center(), r.size.y * 0.92, text, Color(IVORY, alpha))
		return
	ci.draw_rect(r, Color(0.03, 0.035, 0.06, 0.6 * alpha))
	ci.draw_rect(r, Color(1, 1, 1, 0.28 * alpha), false, 1.0)
	ci.draw_string(font("bold"), Vector2(r.position.x, r.get_center().y + size * 0.35), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size, Color(IVORY, alpha))

static func draw_mouse(ci: CanvasItem, c: Vector2, h: float, text: String, col: Color) -> void:
	var r := h * 0.33
	var top := c.y - h * 0.5
	var mid := top + h * 0.44
	var up := Vector2(c.x, top + r)
	var down := Vector2(c.x, c.y + h * 0.5 - r)
	var body := PackedVector2Array()
	for i in 13: body.append(up + Vector2.from_angle(PI + PI * i / 12.0) * r)
	for i in 13: body.append(down + Vector2.from_angle(PI * i / 12.0) * r)
	ci.draw_colored_polygon(body, Color(0.03, 0.035, 0.06, 0.6 * col.a))
	var side: int = MOUSE[text][0]
	var hot := Color(CRIMSON_HOT, col.a)
	if side != 0:
		var b := PackedVector2Array([Vector2(c.x, mid)])
		for i in 7: b.append(up + Vector2(side * sin(PI * i / 12.0), -cos(PI * i / 12.0)) * r)
		b.append(Vector2(c.x + side * r, mid))
		ci.draw_colored_polygon(b, hot)
	body.append(body[0])
	var line := Color(col, col.a * 0.9)
	ci.draw_polyline(body, line, 1.5, true)
	ci.draw_line(Vector2(c.x - r, mid), Vector2(c.x + r, mid), line, 1.2)
	ci.draw_line(Vector2(c.x, top), Vector2(c.x, mid), line, 1.2)
	if side == 0: ci.draw_line(Vector2(c.x, top + h * 0.12), Vector2(c.x, mid - h * 0.08), hot, h * 0.16)

static func fade_in(c: CanvasItem, time := 0.25, delay := 0.0) -> void:
	c.modulate.a = 0.0
	var t := c.create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if delay > 0.0: t.tween_interval(delay)
	t.tween_property(c, "modulate:a", 1.0, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

## Losango + linhas: ornamento de separacao.
class Rule extends Control:
	var color := UiKit.LINE
	func _init(h := 22.0) -> void:
		custom_minimum_size.y = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var y := size.y * 0.5
		var c := Color(UiKit.CRIMSON, 0.9)
		draw_line(Vector2(0, y), Vector2(size.x, y), color, 1.0)
		draw_colored_polygon(PackedVector2Array([Vector2(0, y - 4), Vector2(4, y), Vector2(0, y + 4)]), c)
		draw_line(Vector2(0, y), Vector2(minf(90.0, size.x * 0.4), y), c, 1.5, true)

## Item de menu: texto grande com um corte carmesim que cresce ao receber foco.
class Item extends Button:
	var k := 0.0
	var big := true
	func _init(t: String, large := true) -> void:
		text = t
		big = large
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		flat = true
		focus_mode = Control.FOCUS_ALL
		custom_minimum_size = Vector2(430 if large else 300, 66 if large else 50)
		add_theme_font_override("font", UiKit.font("title700"))
		add_theme_font_size_override("font_size", 34 if large else 25)
		var e := StyleBoxEmpty.new()
		e.content_margin_left = 34
		e.content_margin_right = 20
		for s: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]: add_theme_stylebox_override(s, e)
		for c: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: add_theme_color_override(c, UiKit.TEXT)
		add_theme_color_override("font_disabled_color", Color(UiKit.MUTED, 0.5))
		UiKit.hover_focus(self)
		focus_entered.connect(func() -> void: Sfx.play(&"ui_move"))
		pressed.connect(func() -> void: Sfx.play(&"ui_accept"))
	func _process(delta: float) -> void:
		var want := 1.0 if has_focus() else 0.0
		if is_equal_approx(k, want): return
		k = move_toward(lerpf(k, want, 1.0 - exp(-16.0 * delta)), want, 0.004)
		for c: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: add_theme_color_override(c, UiKit.TEXT.lerp(Color.WHITE, k))
		(get_theme_stylebox("normal") as StyleBoxEmpty).content_margin_left = 34.0 + 16.0 * k
		queue_redraw()
	func _draw() -> void:
		var h := size.y
		draw_colored_polygon(PackedVector2Array([Vector2(10, h * 0.5 - 5), Vector2(15, h * 0.5), Vector2(10, h * 0.5 + 5), Vector2(5, h * 0.5)]), Color(UiKit.CRIMSON, 0.35 + 0.65 * k))
		if k < 0.01: return
		var w := size.x * k
		var y0 := h * 0.14
		var y1 := h * 0.86
		draw_polygon(PackedVector2Array([Vector2(22, y0), Vector2(22 + w, y0), Vector2(6 + w * 0.9, y1), Vector2(6, y1)]),
			PackedColorArray([Color(UiKit.CRIMSON, 0.55 * k), Color(UiKit.CRIMSON, 0.0), Color(UiKit.CRIMSON, 0.0), Color(UiKit.CRIMSON, 0.55 * k)]))
		draw_line(Vector2(22, y0), Vector2(6, y1), UiKit.CRIMSON_HOT, 2.5, true)

## Faixa de abas com navegacao por mouse, setas e gatilhos.
class Tabs extends HBoxContainer:
	signal changed(index: int)
	var index := 0
	var names: Array
	func _init(n: Array) -> void:
		names = n
		add_theme_constant_override("separation", 34)
	func _ready() -> void:
		for i in names.size():
			var b := Button.new()
			b.text = names[i]
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_override("font", UiKit.font("caps"))
			b.add_theme_font_size_override("font_size", 25)
			for s: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]: b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
			b.pressed.connect(select.bind(i))
			b.draw.connect(func() -> void:
				if i == index:
					b.draw_rect(Rect2(0, b.size.y - 1, b.size.x, 2.5), UiKit.CRIMSON_HOT))
			add_child(b)
		_paint()
	func select(i: int) -> void:
		i = posmod(i, names.size())
		if i == index: return
		index = i
		_paint()
		Sfx.play(&"ui_move")
		changed.emit(i)
	func _paint() -> void:
		for i in get_child_count():
			var b := get_child(i) as Button
			for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
				b.add_theme_color_override(c, UiKit.IVORY if i == index else (UiKit.MUTED if c == "font_color" else UiKit.TEXT))
			b.queue_redraw()
	func _unhandled_input(e: InputEvent) -> void:
		if not is_visible_in_tree(): return
		if e is InputEventJoypadButton and e.pressed:
			if e.button_index == JOY_BUTTON_LEFT_SHOULDER: select(index - 1)
			elif e.button_index == JOY_BUTTON_RIGHT_SHOULDER: select(index + 1)
			else: return
			get_viewport().set_input_as_handled()
