class_name ResultMenu
extends Control
## Fim de uma partida de hordas: vitoria ou queda, a nota e os numeros.

signal again
signal change
signal to_menu

var main: Node
var _first: Button
var _rose: UiKit.Rosace
var _t := 0.0

func _init(m: Node) -> void: main = m

static func clock(s: float) -> String: return "%d:%02d" % [int(s) / 60, int(s) % 60]

func _ready() -> void:
	UiKit.full(self)
	theme = UiKit.theme()
	add_child(UiKit.backdrop(0.92))
	var won := Game.victory
	var h: Horde = main.horde
	var grade := Game.grade()
	var v := UiKit.vbox(6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	UiKit.full(v)
	add_child(v)
	var c := UiKit.CRIMSON_HOT if not won else (h.rank.color as Color).lerp(Color.WHITE, 0.4)
	v.add_child(UiKit.label("Portões selados" if won else "Você caiu", 118, UiKit.IVORY.lerp(c, 0.25), "logo", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.label("%s  ·  Portão %s  ·  %s" % [h.rank.name, h.rank.rank, Player.CLASSES[main.player.class_id].name], 32, UiKit.GOLD, "title500", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.Rule.new(44, true))
	v.add_child(UiKit.space(34))
	var mid := UiKit.hbox(90)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(mid)
	var medal := Control.new()
	medal.custom_minimum_size = Vector2(330, 330)
	mid.add_child(medal)
	_rose = UiKit.Rosace.new(330.0)
	_rose.put(&"heart", 0.0)
	_rose.put(&"progress", 0.0)
	_rose.put(&"tinted", 0.75)
	_rose.put(&"tint", Game.RANK_COLORS[grade])
	medal.add_child(_rose)
	medal.add_child(Letter.new(Game.RANKS[grade], [128, 104, 80][maxi(0, grade - 5)], (Game.RANK_COLORS[grade] as Color).lerp(Color.WHITE, 0.25)))
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiKit.panel_box(0.80, 58, true))
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_child(box)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 70)
	grid.add_theme_constant_override("v_separation", 3)
	box.add_child(grid)
	var waves := h.wave if won else h.wave - 1
	for it: Array in [["Hordas vencidas", "%d de %d" % [maxi(waves, 0), h.rank.waves]], ["Tempo", clock(Game.play_time)], ["Inimigos abatidos", str(Game.kills)], ["Dano causado", str(Game.damage_total)], ["Maior combo", str(main.player.combat.best_combo)], ["Melhor estilo", Game.RANKS[Game.best_rank] if Game.best_rank > 0 else "—"], ["Esquivas no último instante", str(Game.evades)], ["Dano sofrido", str(Game.hurt_taken)]]:
		grid.add_child(UiKit.label(it[0], 28))
		if it[0] == "Melhor estilo" and Game.best_rank > 0:        # na fonte dos numeros o S parece um 5
			grid.add_child(UiKit.label(it[1], 32, Game.RANK_COLORS[Game.best_rank], "title900", HORIZONTAL_ALIGNMENT_RIGHT))
			continue
		grid.add_child(UiKit.label(it[1], 30, UiKit.IVORY, "impact", HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(UiKit.space(14))
	var b := UiKit.vbox(2)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)
	for it: Array in [["Lutar de novo", again], ["Mudar de portão", change], ["Menu principal", to_menu]]:
		var i := UiKit.Item.new(it[0])
		i.pressed.connect((it[1] as Signal).emit)
		b.add_child(i)
		if _first == null: _first = i
		if it[0] == "Menu principal": UiKit.wrap_focus(_first, i)
	UiKit.fade_in(self, 0.5)
	focus()

func focus() -> void: _take.call_deferred()

func _take() -> void:
	if is_inside_tree() and _first.focus_mode != Control.FOCUS_NONE: _first.grab_focus()

func _process(d: float) -> void:
	_t += d
	_rose.put(&"progress", smoothstep(0.3, 1.8, _t))
	_rose.put(&"power", 1.0 + 0.6 * exp(-3.0 * maxf(_t - 1.8, 0.0)) * float(_t > 1.8))

## A nota no coracao da rosacea. Desenhada a mao: a caixa de linha da fonte gotica nao fica centrada na letra.
class Letter extends Control:
	var text := ""
	var size_ := 128
	var tint := Color.WHITE
	func _init(t: String, s: int, c: Color) -> void:
		text = t
		size_ = s
		tint = c
		custom_minimum_size = Vector2(330, 330)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var f := UiKit.font("title900")
		var at := Vector2(165.0 - f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x * 0.5, 165.0 + size_ * 0.33)
		draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, 16, Color(0, 0, 0, 0.65))
		draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, tint)
