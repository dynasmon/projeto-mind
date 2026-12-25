class_name LoadingScreen
extends Control

const TIPS := [
	"Esquiva seguida de golpe dispara o Iniciador, que lança o alvo e já conta como primeiro passo do combo.",
	"Alternar golpes, pistolas e habilidades sobe o estilo mais rápido do que repetir o mesmo ataque.",
	"Alvos no ar rendem 30% mais estilo. Ascensão, tiros e Onda Carmesim mantêm o boneco flutuando.",
	"Corra na direção de uma fachada e pule: dá para agarrar a parede e saltar de volta.",
	"Golpes no ar seguram a queda por um instante.",
	"A Onda Carmesim atravessa todos os bonecos da linha.",
]
var _bar := 0.0
var _shown := 0.0
var _tip: Label

func _ready() -> void:
	UiKit.full(self)
	theme = UiKit.theme()
	var bg := ColorRect.new()
	UiKit.full(bg)
	bg.color = Color("05060a")
	add_child(bg)
	var art := "res://assets/ui/loading.jpg"
	if ResourceLoader.exists(art):
		var t := TextureRect.new()
		UiKit.full(t)
		t.texture = load(art)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.modulate = Color(0.42, 0.42, 0.46)
		add_child(t)
	var g := UiKit.gradient(Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.9), false)
	g.anchor_top = 0.55
	g.anchor_right = 1.0
	g.anchor_bottom = 1.0
	add_child(g)
	_tip = UiKit.label(TIPS[randi() % TIPS.size()], 28, UiKit.TEXT)
	_tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_tip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tip.offset_left = 120
	_tip.offset_bottom = -110
	_tip.offset_right = 1300
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.custom_minimum_size.x = 1100
	add_child(_tip)

func set_progress(v: float) -> void:
	_bar = v

func _process(d: float) -> void:
	_shown = lerpf(_shown, _bar, 1.0 - exp(-9.0 * d))
	queue_redraw()
	(get_child(-1) as Control).queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_READY:
		var c := Control.new()
		UiKit.full(c)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.draw.connect(func() -> void:
			var y := c.size.y - 72.0
			var w := c.size.x - 240.0
			c.draw_string(UiKit.font("logo"), Vector2(116, y - 116), "Mind", HORIZONTAL_ALIGNMENT_LEFT, -1, 74, UiKit.IVORY)
			c.draw_rect(Rect2(120, y, w, 2), Color(1, 1, 1, 0.14))
			c.draw_rect(Rect2(120, y - 1, w * _shown, 4), UiKit.CRIMSON_HOT)
			var p := Vector2(120 + w * _shown, y + 1)
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(7, 0), p + Vector2(0, 7), p + Vector2(-7, 0)]), UiKit.IVORY)
			c.draw_string(UiKit.font("bold"), Vector2(120, y + 34), "Carregando", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UiKit.MUTED))
		add_child.call_deferred(c)
