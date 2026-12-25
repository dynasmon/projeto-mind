class_name InventoryMenu
extends Control
## Arsenal e aparencia, com o personagem ao vivo ao lado (arraste para girar).

signal closed

var player: Player
var camera: CameraRig

var _tabs: UiKit.Tabs
var _pages: Array[Control] = []
var _cards: Array[Card] = []
var _name: Label
var _desc: Label
var _stats: Stats
var _drag := false
var _spin := 0.0
var _spin_v := 0.0

func _init(p: Player, c: CameraRig) -> void:
	player = p
	camera = c

func _ready() -> void:
	UiKit.full(self)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_spin = wrapf(camera.showcase_yaw() - player.yaw, -PI, PI)      # de frente para a camera
	var g := UiKit.gradient(Color(0.018, 0.009, 0.013, 0.0), Color(0.018, 0.009, 0.013, 0.95))
	((g.texture as GradientTexture2D).gradient as Gradient).add_point(0.24, Color(0.018, 0.009, 0.013, 0.84))
	g.anchor_left = 0.38
	g.anchor_right = 1.0
	g.anchor_bottom = 1.0
	add_child(g)
	var m := MarginContainer.new()
	m.anchor_left = 0.52
	m.anchor_right = 1.0
	m.anchor_bottom = 1.0
	m.add_theme_constant_override("margin_top", 40)
	m.add_theme_constant_override("margin_bottom", 30)
	m.add_theme_constant_override("margin_right", 100)
	add_child(m)
	var v := UiKit.vbox(10)
	m.add_child(v)
	v.add_child(UiKit.label("Inventário", 84, UiKit.IVORY, "logo"))
	v.add_child(UiKit.Rule.new(36))
	_tabs = UiKit.Tabs.new(["Arsenal", "Aparência"])
	_tabs.changed.connect(_show)
	v.add_child(_tabs)
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(stack)
	_pages = [_arsenal(), _look()]
	for p in _pages:
		UiKit.full(p)
		stack.add_child(p)
	var foot := UiKit.hbox(12)
	v.add_child(foot)
	var back := UiKit.Item.new("Voltar", false)
	back.pressed.connect(closed.emit)
	foot.add_child(back)
	var tip := UiKit.label("Arraste para girar", 25, Color(UiKit.GOLD, 0.85), "title500")
	tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	tip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tip.offset_left = 110
	tip.offset_bottom = -52
	tip.add_theme_constant_override("outline_size", 8)
	tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	add_child(tip)
	UiKit.fade_in(self, 0.22, 0.08)
	_show(0)

# --- arsenal -----------------------------------------------------------------------
func _arsenal() -> Control:
	var v := UiKit.vbox(8)
	for id: StringName in [&"sword_heavy", &"sword_2m", &"sword_1m"]:
		var w := player.weapons[id]
		var c := Card.new(w.display_name, "Pesada" if w.heavy else ("Duas mãos" if w.two_handed else "Uma mão"), "res://assets/ui/weapons/%s.png" % w.mesh_name)
		c.selected = player.weapon == w
		c.pressed.connect(func() -> void:
			if player.weapon != w: Sfx.play(&"ui_equip")
			player.equip(id)
			Settings.set_value("player/weapon", String(id))
			for o in _cards: o.select(o == c or (o.get_meta("pistola", false) and player.pistols_equipped)))
		c.focus_entered.connect(_describe.bind(w))
		_cards.append(c)
		v.add_child(c)
	var p := Card.new("Pistolas Gêmeas", "Coldres nas coxas", "res://assets/ui/weapons/pistols.png")
	p.set_meta("pistola", true)
	p.selected = player.pistols_equipped
	p.pressed.connect(func() -> void:
		Sfx.play(&"ui_equip")
		player.set_pistols(not player.pistols_equipped)
		Settings.set_value("player/holster", player.pistols_equipped)
		p.select(player.pistols_equipped))
	p.focus_entered.connect(_describe_guns)
	_cards.append(p)
	v.add_child(p)
	v.add_child(UiKit.space(4))
	_name = UiKit.label("", 38, UiKit.IVORY, "title700")
	v.add_child(_name)
	_desc = UiKit.label("", 25, UiKit.TEXT)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(600, 66)
	v.add_child(_desc)
	_stats = Stats.new()
	v.add_child(_stats)
	return v

func _describe(w: WeaponData) -> void:
	_name.text = w.display_name
	_desc.text = w.description
	var eq := player.weapon
	var f := func(x: WeaponData) -> Array: return [
		inverse_lerp(0.6, 1.9, x.damage_mult), inverse_lerp(1.8, 4.2, x.attack_range), inverse_lerp(1.55, 0.65, x.speed_mult), inverse_lerp(0.0, 0.075, x.hitstop)]
	_stats.show_values(["Dano", "Alcance", "Velocidade", "Impacto"], f.call(w), f.call(eq))

func _describe_guns() -> void:
	_name.text = "Pistolas Gêmeas"
	_desc.text = "Uma preta, uma cromada. Disparam alternadas enquanto o botão estiver pressionado e mantêm alvos no ar."
	_stats.show_values(["Dano", "Alcance", "Velocidade", "Impacto"], [0.14, 1.0, 1.0, 0.08], [0.14, 1.0, 1.0, 0.08])

# --- aparencia ---------------------------------------------------------------------
func _look() -> Control:
	var v := UiKit.vbox(2)
	for it: Array in [["hair", "Cabelo"], ["chest", "Peito"], ["legs", "Pernas"], ["boots", "Pés"], ["gloves", "Mãos"]]:
		var key: String = it[0]
		var r := SettingRow.new(SettingRow.Kind.CHOICE, it[1])
		r.custom_minimum_size.x = 600
		r.options = HeroVisual.CATALOG[key]
		r.value = player.visual.look[key]
		r.value_changed.connect(func(val: Variant) -> void:
			var l := player.visual.look.duplicate()
			l[key] = val
			player.visual.dress(l)
			Settings.set_value("player/" + key, val))
		v.add_child(r)
	return v

func _show(i: int) -> void:
	for n in _pages.size(): _pages[n].visible = n == i
	player.showcase_armed = i == 0
	var f: Control = _pages[i].get_child(0)
	if i == 0:
		for c in _cards:
			if c.selected and not c.get_meta("pistola", false): f = c
	f.grab_focus.call_deferred()

# --- girar o personagem --------------------------------------------------------------
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT: _drag = (e as InputEventMouseButton).pressed
	elif e is InputEventMouseMotion and _drag: _spin_v = (e as InputEventMouseMotion).relative.x * 0.55

func _process(delta: float) -> void:
	_spin_v += Input.get_axis(&"look_left", &"look_right") * delta * 22.0
	_spin += _spin_v * delta
	_spin_v *= exp(-7.0 * delta)
	player.visual.rotation.y = _spin

## _input e nao _unhandled_input: Tab fecha o inventario em vez de so' mudar o foco.
func _input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_cancel") or e.is_action_pressed(&"inventory") or e.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		closed.emit()

## Cartao de arma com imagem renderizada do modelo real.
class Card extends Button:
	var sub := ""
	var tex: Texture2D
	var selected := false
	var title := ""
	var k := 0.0
	var _box: UiKit.Frame
	func _init(t: String, s: String, path: String) -> void:
		title = t
		sub = s
		if ResourceLoader.exists(path): tex = load(path)
		custom_minimum_size = Vector2(620, 100)
		flat = true
		for st: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]: add_theme_stylebox_override(st, StyleBoxEmpty.new())
		UiKit.hover_focus(self)
		focus_entered.connect(func() -> void: Sfx.play(&"ui_move"))
	func select(on: bool) -> void:
		selected = on
		queue_redraw()
	func _process(d: float) -> void:
		var want := 1.0 if has_focus() else 0.0
		if not is_equal_approx(k, want):
			k = move_toward(k, want, d * 8.0)
			queue_redraw()
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if _box == null: _box = UiKit.card_box()
		_box.fill = Color(0.045, 0.030, 0.036, 0.88).lerp(Color(0.10, 0.045, 0.055, 0.92), k)
		_box.fill_low = Color(UiKit.CRIMSON.darkened(0.45), 0.85) if selected else _box.fill
		_box.tint = Color(0.78, 0.76, 0.78).lerp(Color(1.35, 1.2, 1.05), k)
		draw_style_box(_box, r)
		if k > 0.01: draw_texture_rect(UiKit.art("dagger"), Rect2(-78.0 + 12.0 * k, size.y * 0.5 - 17.5, 80, 35), false, Color(1, 1, 1, k))
		if tex:
			var h := size.y - 26.0
			var w := h * tex.get_width() / tex.get_height()
			draw_texture_rect(tex, Rect2(size.x - w - 26, 13, w, h), false)
		draw_texture_rect(UiKit.art("gem_on" if selected else "gem_off"), Rect2(12, size.y * 0.5 - 20, 40, 40), false)
		draw_string(UiKit.font("title700"), Vector2(62, 47), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 33, UiKit.IVORY)
		draw_string(UiKit.font("body"), Vector2(62, 76), ("Equipada  ·  " if selected else "") + sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiKit.GOLD if selected else UiKit.MUTED)

class Stats extends Control:
	var names: Array = []
	var vals: Array = []
	var refs: Array = []
	var cur: Array[float] = [0, 0, 0, 0]
	static var _rail: UiKit.Frame
	func _init() -> void: custom_minimum_size = Vector2(620, 140)
	func show_values(n: Array, v: Array, r: Array) -> void:
		names = n
		vals = v
		refs = r
	func _process(d: float) -> void:
		for i in vals.size(): cur[i] = lerpf(cur[i], vals[i], 1.0 - exp(-12.0 * d))
		queue_redraw()
	func _draw() -> void:
		for i in names.size():
			var y := 16.0 + i * 34.0
			draw_string(UiKit.font("body"), Vector2(0, y + 8), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UiKit.TEXT)
			var x := 150.0
			var w := size.x - x - 22.0
			if _rail == null:
				_rail = UiKit.Frame.new("bar", 34.0, 0.0, 0.0)
				_rail.scale = 0.66
				_rail.fill = Color(0, 0, 0, 0)
				_rail.fill_low = _rail.fill
			draw_rect(Rect2(x, y - 4, w, 8), Color(0.02, 0.012, 0.016, 0.85))
			var v := clampf(cur[i], 0.0, 1.0)
			var ref := clampf(refs[i], 0.0, 1.0)
			draw_rect(Rect2(x, y - 3, w * v, 6), UiKit.IVORY)
			if v > ref + 0.01: draw_rect(Rect2(x + w * ref, y - 3, w * (v - ref), 6), UiKit.MOSS)
			elif v < ref - 0.01: draw_rect(Rect2(x + w * v, y - 3, w * (ref - v), 6), UiKit.CRIMSON)
			draw_style_box(_rail, Rect2(x - 16, y - 9.9, w + 32, 19.8))
