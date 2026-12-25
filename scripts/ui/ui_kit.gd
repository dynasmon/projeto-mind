class_name UiKit
extends RefCounted
## Identidade visual gotica: ferro forjado, ouro velho, vitral e sangue. Cores, fontes, molduras e pecas reutilizaveis.

const PANEL := Color(0.036, 0.025, 0.031, 0.90)
const IVORY := Color("f1e6cf")
const TEXT := Color("dacfbb")
const MUTED := Color("9c8f80")
const CRIMSON := Color("b01c34")
const CRIMSON_HOT := Color("ee4459")
const MOON := Color("a9c4ff")
const GOLD := Color("d3a75d")
const MOSS := Color("8fd6a4")

static var _theme: Theme
static var _fonts := {}
static var _art := {}
static var _icons := {}
static var _shade: GradientTexture2D

## title*: gotica legivel dos menus. body, bold, caps: texto. logo: textura (blackletter) dos titulos. impact: numeros.
static func font(id: String) -> Font:
	if _fonts.is_empty():
		var ts := TextServerManager.get_primary_interface()
		for f: Array in [["title500", "GrenzeGotisch", 500, 0], ["title700", "GrenzeGotisch", 650, 0], ["title900", "GrenzeGotisch", 850, 0], ["body", "Grenze", 500, 0], ["bold", "Grenze", 700, 0], ["caps", "Grenze", 700, 2]]:
			var v := FontVariation.new()
			v.base_font = load("res://assets/fonts/%s.ttf" % f[1])
			v.variation_opentype = {ts.name_to_tag("wght"): f[2]}
			v.opentype_features = {ts.name_to_tag("lnum"): 1}      # algarismos da altura das maiusculas
			v.spacing_glyph = f[3]
			_fonts[f[0]] = v
		_fonts["logo"] = load("res://assets/fonts/UnifrakturCook.ttf")
		_fonts["impact"] = load("res://assets/fonts/NewRocker.ttf")
	return _fonts[id]

## Pecas de metal modeladas em Blender (o dobro do tamanho em que aparecem a 1080p). Ficam guardadas:
## um _draw so' anota a textura, e ela precisa continuar viva depois que a funcao termina.
static func art(id: String) -> Texture2D:
	if not _art.has(id): _art[id] = load("res://assets/ui/gothic/%s.png" % id)
	return _art[id]

static func icon(id: String) -> Texture2D:
	if not _icons.has(id): _icons[id] = load("res://assets/ui/icons/%s.svg" % id)
	return _icons[id]

## Vidro das janelas de habilidade: carmesim para o guerreiro, a cor do foco para o mago.
static func glass_of(p: Player) -> Color:
	if p.class_id != &"mago": return CRIMSON
	return {&"staff": Color("4a78d8"), &"ring": Color("b3122c"), &"glove": Color("7434d6")}.get(p.weapon.id, CRIMSON)

static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = 27
	t.set_color("font_color", "Label", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font("bold_font", "RichTextLabel", font("bold"))
	for s: String in ["normal_font_size", "bold_font_size"]: t.set_font_size(s, "RichTextLabel", 25)
	# barra de rolagem fina
	for n: String in ["VScrollBar"]:
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(GOLD, 0.10)
		bg.content_margin_left = 3
		bg.content_margin_right = 3
		var g := StyleBoxFlat.new()
		g.bg_color = Color(GOLD, 0.65)
		t.set_stylebox("scroll", n, bg)
		t.set_stylebox("scroll_focus", n, bg)
		for st: String in ["grabber", "grabber_highlight", "grabber_pressed"]: t.set_stylebox(st, n, g)
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	_theme = t
	return t

static func panel_box(alpha := 0.90, margin := 40, crest := false) -> Frame:
	var f := Frame.new("panel", 88.0, 8.0, 26.0)
	f.fill = Color(PANEL, alpha)
	f.fill_low = Color(0.075, 0.018, 0.030, alpha)
	f.crest = crest
	f.set_content_margin_all(margin)
	return f

static func card_box() -> Frame:
	return Frame.new("card", 26.0, 6.0, 11.0)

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
## As fontes goticas nao tem setas: o direcional do controle tambem e' desenhado, com o braco certo aceso.
const PAD := {"←": Vector2.LEFT, "→": Vector2.RIGHT, "↑": Vector2.UP, "↓": Vector2.DOWN}

static var _key: Frame

static func key_width(text: String, size: int, least := 26.0, margin := 16.0) -> float:
	if MOUSE.has(text) or PAD.has(text.left(1)): return least
	return maxf(least, font("bold").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + margin)

static func draw_key(ci: CanvasItem, r: Rect2, text: String, size: int, alpha := 1.0) -> void:
	if MOUSE.has(text):
		draw_mouse(ci, r.get_center(), r.size.y * 0.92, text, Color(IVORY, alpha))
		return
	if PAD.has(text.left(1)):
		draw_pad(ci, r.get_center(), r.size.y * 0.92, text, Color(IVORY, alpha))
		return
	if _key == null:
		_key = Frame.new("key", 14.0, 4.0, 0.0)
		_key.scale = 0.72
		_key.fill = Color(0.075, 0.055, 0.060, 0.92)
		_key.fill_low = Color(0.030, 0.022, 0.026, 0.92)
	_key.tint = Color(1, 1, 1, alpha)
	ci.draw_style_box(_key, r)
	ci.draw_string(font("bold"), Vector2(r.position.x, r.get_center().y + size * 0.33), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size, Color(IVORY, alpha))

static func lozenge(c: Vector2, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -h), c + Vector2(w, 0), c + Vector2(0, h), c + Vector2(-w, 0)])

## Linha forte em a, que some ao chegar em b.
static func draw_fade(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, width := 1.5) -> void:
	ci.draw_polyline_colors(PackedVector2Array([a, b]), PackedColorArray([col, Color(col, 0.0)]), width, true)

## Sombra sem borda atras do texto solto na tela: sem ela as janelas acesas do cenario engolem as letras.
static func draw_shade(ci: CanvasItem, r: Rect2, alpha := 1.0) -> void:
	if _shade == null:
		var g := Gradient.new()
		var c := Color(0.018, 0.009, 0.013)
		g.offsets = PackedFloat32Array([0.0, 0.45, 0.75, 1.0])
		g.colors = PackedColorArray([Color(c, 0.74), Color(c, 0.64), Color(c, 0.24), Color(c, 0.0)])
		_shade = GradientTexture2D.new()
		_shade.gradient = g
		_shade.width = 128
		_shade.height = 128
		_shade.fill = GradientTexture2D.FILL_RADIAL
		_shade.fill_from = Vector2(0.5, 0.5)
		_shade.fill_to = Vector2(1.0, 0.5)
	ci.draw_texture_rect(_shade, r, false, Color(1, 1, 1, alpha))

static func draw_mouse(ci: CanvasItem, c: Vector2, h: float, text: String, col: Color) -> void:
	var r := h * 0.33
	var top := c.y - h * 0.5
	var mid := top + h * 0.44
	var up := Vector2(c.x, top + r)
	var down := Vector2(c.x, c.y + h * 0.5 - r)
	var body := PackedVector2Array()
	for i in 13: body.append(up + Vector2.from_angle(PI + PI * i / 12.0) * r)
	for i in 13: body.append(down + Vector2.from_angle(PI * i / 12.0) * r)
	ci.draw_colored_polygon(body, Color(0.055, 0.040, 0.045, 0.85 * col.a))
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

static func draw_pad(ci: CanvasItem, c: Vector2, h: float, text: String, col: Color) -> void:
	var a := h * 0.16
	var b := h * 0.50
	var cross := PackedVector2Array()
	for d: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		var n := d.orthogonal()
		cross.append_array([c + d * a + n * a, c + d * b + n * a, c + d * b - n * a, c + d * a - n * a])
	var lines := cross.duplicate()
	lines.append(cross[0])
	ci.draw_rect(Rect2(c.x - a, c.y - b, a * 2.0, b * 2.0), Color(0.055, 0.040, 0.045, 0.85 * col.a))
	ci.draw_rect(Rect2(c.x - b, c.y - a, b * 2.0, a * 2.0), Color(0.055, 0.040, 0.045, 0.85 * col.a))
	for ch in text:
		if not PAD.has(ch): continue
		var d: Vector2 = PAD[ch]
		var n := d.orthogonal() * a
		ci.draw_colored_polygon(PackedVector2Array([c + d * a * 0.9 + n, c + d * b + n, c + d * b - n, c + d * a * 0.9 - n]), Color(CRIMSON_HOT, col.a))
	ci.draw_polyline(lines, Color(col, col.a * 0.9), 1.5, true)

static func fade_in(c: CanvasItem, time := 0.25, delay := 0.0) -> void:
	c.modulate.a = 0.0
	var t := c.create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if delay > 0.0: t.tween_interval(delay)
	t.tween_property(c, "modulate:a", 1.0, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

## Moldura de ferro em nove partes, com o fundo recortado no mesmo desenho. Escala livre: os cantos nunca deformam.
class Frame extends StyleBox:
	var fill := Color(UiKit.PANEL)
	var fill_low := Color(UiKit.PANEL)
	var tint := Color.WHITE
	var scale := 1.0
	var crest := false                        ## remate com florao no alto
	var _tex: Texture2D
	var _corner := 0.0                        ## canto da imagem, em unidades da interface
	var _inset := 0.0                         ## da borda da imagem ate' o eixo do ferro
	var _notch := 0.0                         ## raio do canto concavo
	func _init(id := "panel", corner := 88.0, inset := 8.0, notch := 26.0) -> void:
		_tex = UiKit.art(id)
		_corner = corner
		_inset = inset
		_notch = notch
	func _outline(r: Rect2) -> PackedVector2Array:
		var o := PackedVector2Array()
		var a := r.grow(-_inset * scale)
		var n := _notch * scale
		if n <= 0.0:
			var c := 5.0 * scale
			return PackedVector2Array([a.position + Vector2(c, 0), Vector2(a.end.x - c, a.position.y), Vector2(a.end.x, a.position.y + c), a.end - Vector2(0, c), a.end - Vector2(c, 0), Vector2(a.position.x + c, a.end.y), Vector2(a.position.x, a.end.y - c), a.position + Vector2(0, c)])
		var corners := [a.position, Vector2(a.end.x, a.position.y), a.end, Vector2(a.position.x, a.end.y)]
		for i in 4:
			for k in 9: o.append((corners[i] as Vector2) + Vector2.from_angle(PI * 0.5 * (1.0 + i) - PI * 0.5 * k / 8.0) * n)
		return o
	func _draw(ci: RID, r: Rect2) -> void:
		var p := _outline(r)
		var c := PackedColorArray()
		for v in p: c.append(fill.lerp(fill_low, clampf((v.y - r.position.y) / maxf(r.size.y, 1.0), 0.0, 1.0)) * tint)
		RenderingServer.canvas_item_add_polygon(ci, p, c)
		var t := _tex.get_size()
		var s := _corner * 2.0                # as imagens tem o dobro da resolucao
		var d := minf(_corner * scale, minf(r.size.x, r.size.y) * 0.5)
		var sx := [0.0, s, t.x - s, t.x]
		var sy := [0.0, s, t.y - s, t.y]
		var dx := [r.position.x, r.position.x + d, r.end.x - d, r.end.x]
		var dy := [r.position.y, r.position.y + d, r.end.y - d, r.end.y]
		for y in 3:
			for x in 3:
				if x == 1 and y == 1: continue
				var to := Rect2(dx[x], dy[y], dx[x + 1] - dx[x], dy[y + 1] - dy[y])
				if to.size.x > 0.01 and to.size.y > 0.01: RenderingServer.canvas_item_add_texture_rect_region(ci, to, _tex.get_rid(), Rect2(sx[x], sy[y], sx[x + 1] - sx[x], sy[y + 1] - sy[y]), tint, false, true)
		if crest:
			var k := UiKit.art("crest")
			RenderingServer.canvas_item_add_texture_rect(ci, Rect2(r.get_center().x - 150.0, r.position.y + _inset * scale - 82.0, 300, 100), k.get_rid(), false, tint)

## Rosacea de vitral com a armacao de ferro. progress acende as petalas; tinted troca o vitral por uma cor so'.
class Rosace extends Control:
	var glass: ShaderMaterial
	var _ring: TextureRect
	func _init(px := 260.0, with_ring := true) -> void:
		custom_minimum_size = Vector2(px, px)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var g := ColorRect.new()
		glass = ShaderMaterial.new()
		glass.shader = load("res://shaders/rosace.gdshader")
		g.material = glass
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var k := 97.0 / 130.0 if with_ring else 1.0       # aro de ouro dentro da imagem de 260
		g.anchor_left = 0.5 - 0.5 * k
		g.anchor_top = g.anchor_left
		g.anchor_right = 0.5 + 0.5 * k
		g.anchor_bottom = g.anchor_right
		g.show_behind_parent = true
		add_child(g)
		if with_ring:
			_ring = TextureRect.new()
			UiKit.full(_ring)
			_ring.texture = UiKit.art("medal")
			_ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_ring.show_behind_parent = true
			add_child(_ring)
	func put(param: StringName, v: Variant) -> void: glass.set_shader_parameter(param, v)

## Filigrana com rubi: ornamento de separacao. No centro ou no comeco da linha.
class Rule extends Control:
	var center := false
	func _init(h := 44.0, centered := false) -> void:
		custom_minimum_size.y = h
		center = centered
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var y := size.y * 0.5
		var w := 150.0
		var x := size.x * 0.5 if center else w * 0.5
		var c := Color(UiKit.GOLD, 0.55)
		UiKit.draw_fade(self, Vector2(x + w * 0.5 - 6.0, y), Vector2(size.x if not center else size.x * 0.94, y), c)
		if center: UiKit.draw_fade(self, Vector2(x - w * 0.5 + 6.0, y), Vector2(size.x * 0.06, y), c)
		draw_texture_rect(UiKit.art("rule"), Rect2(x - w * 0.5, y - 32.0, w, 64.0), false)

## Item de menu: a adaga aponta para o escolhido e uma faixa de sangue cresce por tras do texto.
class Item extends Button:
	var k := 0.0
	var big := true
	var _back := Control.new()                ## desenha por tras do texto do botao
	func _init(t: String, large := true) -> void:
		text = t
		big = large
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		flat = true
		focus_mode = Control.FOCUS_ALL
		custom_minimum_size = Vector2(430 if large else 320, 66 if large else 52)
		add_theme_font_override("font", UiKit.font("title700"))
		add_theme_font_size_override("font_size", 41 if large else 31)
		var e := StyleBoxEmpty.new()
		e.content_margin_left = 40
		e.content_margin_right = 20
		for s: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]: add_theme_stylebox_override(s, e)
		for c: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: add_theme_color_override(c, UiKit.TEXT)
		add_theme_color_override("font_disabled_color", Color(UiKit.MUTED, 0.5))
		_back.show_behind_parent = true
		_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_back.draw.connect(_paint)
		add_child(UiKit.full(_back))
		UiKit.hover_focus(self)
		focus_entered.connect(func() -> void: Sfx.play(&"ui_move"))
		pressed.connect(func() -> void: Sfx.play(&"ui_accept"))
	func _process(delta: float) -> void:
		var want := 1.0 if has_focus() else 0.0
		if is_equal_approx(k, want): return
		k = move_toward(lerpf(k, want, 1.0 - exp(-16.0 * delta)), want, 0.004)
		for c: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: add_theme_color_override(c, UiKit.TEXT.lerp(Color("fff6e4"), k))
		(get_theme_stylebox("normal") as StyleBoxEmpty).content_margin_left = 40.0 + (54.0 if big else 40.0) * k
		_back.queue_redraw()
	func _paint() -> void:
		var h := size.y
		var y := h * 0.5
		if k < 0.99: _back.draw_colored_polygon(UiKit.lozenge(Vector2(16, y), 4.0, 6.0), Color(UiKit.GOLD, 0.65 * (1.0 - k)))
		if k < 0.01: return
		var y0 := h * 0.12
		var y1 := h * 0.88
		var w := minf(size.x, 760.0) * (0.25 + 0.75 * k)
		var red := Color(UiKit.CRIMSON, 0.55 * k)
		_back.draw_polygon(PackedVector2Array([Vector2(8, y0), Vector2(w, y0), Vector2(w, y1), Vector2(8, y1), Vector2(-6, y)]), PackedColorArray([red, Color(red, 0.0), Color(red, 0.0), red, red]))
		for e: float in [y0, y1]: UiKit.draw_fade(_back, Vector2(8, e), Vector2(w, e), Color(UiKit.GOLD, 0.75 * k), 1.4)
		var d := Vector2(92, 40) * (1.0 if big else 0.76)
		_back.draw_texture_rect(UiKit.art("dagger"), Rect2(Vector2(-16.0 * (1.0 - k), y - d.y * 0.5), d), false, Color(1, 1, 1, k))

## Faixa de abas com navegacao por mouse, setas e gatilhos.
class Tabs extends HBoxContainer:
	signal changed(index: int)
	var index := 0
	var names: Array
	func _init(n: Array) -> void:
		names = n
		add_theme_constant_override("separation", 46)
	func _ready() -> void:
		for i in names.size():
			var b := Button.new()
			b.text = names[i]
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_override("font", UiKit.font("title700"))
			b.add_theme_font_size_override("font_size", 34)
			b.custom_minimum_size.y = 70
			for s: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]: b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
			b.pressed.connect(select.bind(i))
			b.draw.connect(func() -> void:
				if i != index: return
				var c := Vector2(b.size.x * 0.5, b.size.y - 6.0)
				for s: float in [-1.0, 1.0]: UiKit.draw_fade(b, c + Vector2(12.0 * s, 0), c + Vector2((b.size.x * 0.5 + 14.0) * s, 0), Color(UiKit.GOLD, 0.9), 1.6)
				b.draw_texture_rect(UiKit.art("gem_on"), Rect2(c - Vector2(16, 16), Vector2(32, 32)), false))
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
