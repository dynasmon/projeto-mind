class_name MainMenu
extends Control
## Menu principal sobre a praca ao vivo.

signal start
signal options
signal credits
signal quit

var _first: Button
var _title: Control

func _ready() -> void:
	UiKit.full(self)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := UiKit.gradient(Color(0.01, 0.012, 0.022, 0.88), Color(0.01, 0.012, 0.022, 0.0))
	g.anchor_bottom = 1.0
	g.anchor_right = 0.62
	add_child(g)
	var low := UiKit.gradient(Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.65), false)
	low.anchor_top = 0.72
	low.anchor_right = 1.0
	low.anchor_bottom = 1.0
	add_child(low)
	var v := UiKit.vbox(6)
	v.anchor_left = 0.0
	v.anchor_top = 0.5
	v.anchor_bottom = 0.5
	v.offset_left = 120
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(v)
	_title = Logo.new()
	v.add_child(_title)
	v.add_child(UiKit.space(46))
	for it: Array in [["Jogar", start], ["Opções", options], ["Créditos", credits], ["Sair", quit]]:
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

## Titulo com o corte carmesim que atravessa as letras.
class Logo extends Control:
	var t := 0.0
	func _init() -> void:
		custom_minimum_size = Vector2(760, 214)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		t += d
		if t < 3.0 or fmod(t, 7.0) < 1.0: queue_redraw()
	func _draw() -> void:
		var f := UiKit.font("logo")
		var caps := UiKit.font("caps")
		draw_string(caps, Vector2(6, 34), "P R O J E T O", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, UiKit.MUTED)
		var s := 176
		var base := Vector2(-6, 176)
		draw_string(f, base + Vector2(0, 5), "MIND", HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(0, 0, 0, 0.55))
		draw_string(f, base, "MIND", HORIZONTAL_ALIGNMENT_LEFT, -1, s, UiKit.IVORY)
		var w := f.get_string_size("MIND", HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		var k := clampf((t - 0.5) / 0.45, 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)
		var a := Vector2(-30, 170)
		var b := Vector2(w + 34, 66)
		var e := a.lerp(b, k)
		var n := (b - a).orthogonal().normalized()
		var m := a.lerp(e, 0.55)
		# lamina: um corte fino que se abre no meio
		draw_colored_polygon(PackedVector2Array([a, m + n * 5.0, e, m - n * 5.0]), Color(UiKit.CRIMSON_HOT, 0.95) if k > 0.02 else Color.TRANSPARENT)
		var sh := fmod(t, 7.0)
		if t > 7.0 and sh < 0.7:
			var p := a.lerp(b, sh / 0.7)
			draw_circle(p, 26.0, Color(1, 0.7, 0.75, 0.10))
			draw_circle(p, 6.0, Color(1, 0.95, 0.95, 0.9))
