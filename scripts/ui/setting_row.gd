class_name SettingRow
extends Control
## Linha de opcao navegavel por mouse, teclado e controle: chave, lista ou controle deslizante.

enum Kind { TOGGLE, CHOICE, SLIDER, BIND }

signal value_changed(v: Variant)

var kind := Kind.TOGGLE
var title := ""
var hint := ""
var options: Array = []                    ## CHOICE: [[valor, texto], ...]
var min_v := 0.0
var max_v := 1.0
var step := 0.05
var format := Callable()                   ## SLIDER: valor -> texto
var value: Variant
var action: StringName                     ## BIND
var _k := 0.0
var _drag := false
var _listening := false
var _repeat := 0.0

const TRACK := 260.0

func _init(k: Kind, t: String, h := "") -> void:
	kind = k
	title = t
	hint = h
	custom_minimum_size = Vector2(760, 54)
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

static func toggle(key: String, t: String, h := "") -> SettingRow:
	return SettingRow.new(Kind.TOGGLE, t, h)._bind_setting(key)

static func choice(key: String, t: String, opts: Array, h := "") -> SettingRow:
	var r := SettingRow.new(Kind.CHOICE, t, h)
	r.options = opts
	return r._bind_setting(key)

static func slider(key: String, t: String, a: float, b: float, s: float, f: Callable, h := "") -> SettingRow:
	var r := SettingRow.new(Kind.SLIDER, t, h)
	r.min_v = a
	r.max_v = b
	r.step = s
	r.format = f
	return r._bind_setting(key)

static func bind(a: StringName, t: String) -> SettingRow:
	var r := SettingRow.new(Kind.BIND, t, "Enter ou clique para trocar. Esc cancela.")
	r.action = a
	return r

func _bind_setting(key: String) -> SettingRow:
	value = Settings.get_value(key)
	value_changed.connect(func(v: Variant) -> void: Settings.set_value(key, v))
	Settings.changed.connect(func(k: StringName) -> void:
		if String(k) == key and value != Settings.get_value(key):
			value = Settings.get_value(key)
			queue_redraw())
	return self

func _ready() -> void:
	UiKit.hover_focus(self)
	focus_entered.connect(func() -> void: Sfx.play(&"ui_move"))
	if kind == Kind.BIND: Settings.changed.connect(func(_k: StringName) -> void: queue_redraw())

func _process(delta: float) -> void:
	var want := 1.0 if has_focus() else 0.0
	if not is_equal_approx(_k, want):
		_k = move_toward(_k, want, delta * 8.0)
		queue_redraw()
	if _listening: queue_redraw()
	if has_focus() and kind == Kind.SLIDER:
		var d := Input.get_axis(&"ui_left", &"ui_right")
		if absf(d) > 0.5:
			_repeat += delta
			if _repeat > 0.35:
				_repeat -= 0.045
				_nudge(signf(d))
		else: _repeat = 0.0

func _assign(v: Variant) -> void:
	if value == v: return
	value = v
	value_changed.emit(v)
	queue_redraw()

func _nudge(d: float) -> void:
	match kind:
		Kind.TOGGLE:
			_assign(not value)
			Sfx.play(&"ui_accept")
		Kind.CHOICE:
			var i := 0
			for n in options.size():
				if options[n][0] == value: i = n
			_assign(options[posmod(i + int(d), options.size())][0])
			Sfx.play(&"ui_accept")
		Kind.SLIDER:
			var v := clampf(snappedf(float(value) + step * d, step), min_v, max_v)
			if v != value: Sfx.play(&"ui_move")
			_assign(v)

func _gui_input(e: InputEvent) -> void:
	if _listening: return
	if e.is_action_pressed(&"ui_left"):
		if kind != Kind.BIND: _nudge(-1.0)
		accept_event()
	elif e.is_action_pressed(&"ui_right"):
		if kind != Kind.BIND: _nudge(1.0)
		accept_event()
	elif e.is_action_pressed(&"ui_accept"):
		if kind == Kind.BIND: _listen()
		elif kind != Kind.SLIDER: _nudge(1.0)
		accept_event()
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var b := e as InputEventMouseButton
		if kind == Kind.SLIDER:
			_drag = b.pressed
			if b.pressed: _from_mouse(b.position.x)
		elif b.pressed:
			if kind == Kind.BIND: _listen()
			else: _nudge(-1.0 if kind == Kind.CHOICE and b.position.x < size.x - TRACK * 0.5 - 22.0 and b.position.x > size.x - TRACK - 40.0 else 1.0)
		accept_event()
	elif e is InputEventMouseMotion and _drag: _from_mouse((e as InputEventMouseMotion).position.x)

func _from_mouse(x: float) -> void:
	var t := clampf((x - (size.x - TRACK - 108.0)) / TRACK, 0.0, 1.0)
	_assign(clampf(snappedf(lerpf(min_v, max_v, t), step), min_v, max_v))

# --- remapear ----------------------------------------------------------------------
func _listen() -> void:
	_listening = true
	Sfx.play(&"ui_accept")
	queue_redraw()

func _input(e: InputEvent) -> void:
	if not _listening: return
	if e is InputEventKey and e.pressed and not e.echo:
		if (e as InputEventKey).physical_keycode != KEY_ESCAPE:
			var n := InputEventKey.new()
			n.physical_keycode = (e as InputEventKey).physical_keycode
			_finish(n)
		else: _finish(null)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed:
		var n := InputEventMouseButton.new()
		n.button_index = (e as InputEventMouseButton).button_index
		_finish(n)
		get_viewport().set_input_as_handled()

func _finish(e: InputEvent) -> void:
	_listening = false
	if e:
		# a mesma tecla nao pode ficar em duas acoes: troca com a anterior
		var old: InputEvent = null
		for o in InputMap.action_get_events(action):
			if o is InputEventKey or o is InputEventMouseButton:
				old = o
				break
		for other: StringName in Settings.REBINDABLE:
			if other != action and InputMap.action_has_event(other, e) and old: Settings.rebind(other, old)
		Settings.rebind(action, e)
		Sfx.play(&"ui_equip")
	else: Sfx.play(&"ui_back")
	queue_redraw()

# --- desenho -----------------------------------------------------------------------
func _draw() -> void:
	var h := size.y
	var f := UiKit.font("body")
	var fb := UiKit.font("bold")
	var mid := h * 0.5 + 9.0
	if _k > 0.0:
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, h), Vector2(0, h)]),
			PackedColorArray([Color(UiKit.CRIMSON, 0.26 * _k), Color(UiKit.CRIMSON, 0.04 * _k), Color(UiKit.CRIMSON, 0.04 * _k), Color(UiKit.CRIMSON, 0.26 * _k)]))
		draw_rect(Rect2(0, h * (0.5 - 0.5 * _k), 3, h * _k), UiKit.CRIMSON_HOT)
	draw_line(Vector2(0, h), Vector2(size.x, h), Color(1, 1, 1, 0.05), 1.0)
	draw_string(f, Vector2(20, mid), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UiKit.TEXT.lerp(Color.WHITE, _k))
	var x1 := size.x - 18.0
	match kind:
		Kind.TOGGLE:
			var on: bool = value
			var r := Rect2(x1 - 58, h * 0.5 - 13, 58, 26)
			draw_rect(r, Color(UiKit.CRIMSON, 0.85) if on else Color(1, 1, 1, 0.08))
			draw_rect(r, Color(1, 1, 1, 0.25), false, 1.0)
			draw_rect(Rect2(r.position + Vector2(33 if on else 4, 4), Vector2(21, 18)), UiKit.IVORY if on else UiKit.MUTED)
			draw_string(fb, Vector2(r.position.x - 124, mid - 1), "Ligado" if on else "Desligado", HORIZONTAL_ALIGNMENT_RIGHT, 110, 23, UiKit.IVORY if on else UiKit.MUTED)
		Kind.CHOICE:
			var text := str(value)
			for o: Array in options:
				if o[0] == value: text = o[1]
			var w := TRACK + 20.0
			draw_string(fb, Vector2(x1 - w + 20, mid - 1), text, HORIZONTAL_ALIGNMENT_CENTER, w - 40, 25, UiKit.IVORY)
			for s: float in [-1.0, 1.0]:
				var c := Vector2(x1 - w + 8 if s < 0 else x1 - 8, h * 0.5)
				draw_colored_polygon(PackedVector2Array([c + Vector2(6 * s, 0), c + Vector2(-4 * s, -8), c + Vector2(-4 * s, 8)]), UiKit.MUTED.lerp(UiKit.CRIMSON_HOT, _k))
		Kind.SLIDER:
			var x0 := size.x - TRACK - 108.0
			var t := inverse_lerp(min_v, max_v, float(value))
			draw_rect(Rect2(x0, h * 0.5 - 2, TRACK, 4), Color(1, 1, 1, 0.13))
			draw_rect(Rect2(x0, h * 0.5 - 2, TRACK * t, 4), UiKit.CRIMSON.lerp(UiKit.CRIMSON_HOT, _k))
			var c := Vector2(x0 + TRACK * t, h * 0.5)
			var s := 8.0 + 2.0 * _k
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0)]), UiKit.IVORY)
			draw_string(fb, Vector2(x1 - 86, mid - 1), format.call(value) if format.is_valid() else str(value), HORIZONTAL_ALIGNMENT_RIGHT, 86, 24, UiKit.IVORY)
		Kind.BIND:
			var key := Settings.key_label(action, false)
			var mouse := not _listening and UiKit.MOUSE.has(key)
			var text: String = "Pressione uma tecla…" if _listening else (UiKit.MOUSE[key][1] if mouse else key)
			var left := 26.0 if mouse else 0.0
			var w := maxf(74.0, fb.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 34.0 + left)
			var r := Rect2(x1 - w, h * 0.5 - 18, w, 36)
			var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
			draw_rect(r, Color(UiKit.CRIMSON, 0.25 + 0.3 * pulse) if _listening else Color(1, 1, 1, 0.07))
			draw_rect(r, UiKit.CRIMSON_HOT if _listening else Color(1, 1, 1, 0.28), false, 1.0)
			draw_string(fb, Vector2(r.position.x + left, mid - 2), text, HORIZONTAL_ALIGNMENT_CENTER, w - left, 23, UiKit.IVORY)
			if mouse: UiKit.draw_mouse(self, Vector2(r.position.x + 24, h * 0.5), 26, key, UiKit.IVORY)
