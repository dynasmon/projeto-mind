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
var _rose: UiKit.Rosace

func _ready() -> void:
	UiKit.full(self)
	theme = UiKit.theme()
	var bg := ColorRect.new()
	UiKit.full(bg)
	bg.color = Color("080406")
	add_child(bg)
	var art := "res://assets/ui/loading.jpg"
	if ResourceLoader.exists(art):
		var t := TextureRect.new()
		UiKit.full(t)
		t.texture = load(art)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.modulate = Color(0.34, 0.28, 0.30)
		add_child(t)
	var g := UiKit.gradient(Color(0.02, 0.0, 0.005, 0.0), Color(0.02, 0.0, 0.005, 0.94), false)
	g.anchor_top = 0.35
	g.anchor_right = 1.0
	g.anchor_bottom = 1.0
	add_child(g)
	var v := UiKit.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	UiKit.full(v)
	v.offset_bottom = -40
	add_child(v)
	_rose = UiKit.Rosace.new(430.0)
	_rose.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_rose.put(&"progress", 0.0)
	_rose.put(&"power", 1.25)
	v.add_child(_rose)
	v.add_child(UiKit.label("Mind", 150, UiKit.IVORY, "logo", HORIZONTAL_ALIGNMENT_CENTER))
	var rule := UiKit.Rule.new(64, true)
	rule.custom_minimum_size.x = 760
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(rule)
	v.add_child(UiKit.space(14))
	_tip = UiKit.label(TIPS[randi() % TIPS.size()], 30, UiKit.TEXT, "body", HORIZONTAL_ALIGNMENT_CENTER)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.custom_minimum_size = Vector2(1100, 84)
	_tip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(_tip)

## As doze petalas da rosacea acendem conforme o carregamento avanca.
func set_progress(v: float) -> void:
	_bar = v

func _process(d: float) -> void:
	_shown = lerpf(_shown, _bar, 1.0 - exp(-9.0 * d))
	_rose.put(&"progress", _shown)
