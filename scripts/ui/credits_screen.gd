class_name CreditsScreen
extends Control
## Creditos e licencas. O texto completo tambem acompanha o jogo em CREDITOS.md.

signal closed

const TEXT := [
	["#", "Projeto Mind"],
	["", "Demo de ação em terceira pessoa, reconstruída em Godot a partir do protótipo original em Three.js."],
	["#", "Personagem"],
	["", "Corpo, rosto e parte das roupas: MakeHuman e MPFB2 (recursos CC0)"],
	["", "Terno e luvas: MRT (CC0)"],
	["", "Cabelo longo: o4saken_long01, por 04saken (CC BY 4.0, modificado)"],
	["", "Cabelos médio e curto: elvs_that_80s_babe_hair e elvs_maxwell_hair, por Elvaerwyn (CC BY, modificados)"],
	["", "Sobretudo e botas: Mindfront (Sweden) (CC BY 4.0, modificados)"],
	["", "Animações: Mesh2Motion (CC0), readaptadas ao esqueleto do jogo"],
	["#", "Cenário"],
	["", "Texturas e objetos digitalizados: Poly Haven (CC0)"],
	["", "Catedral, prédios, armas e bonecos: modelagem procedural própria em Blender"],
	["#", "Música"],
	["", "Boss Battle #9: nene  ·  Cathedral: Umplix  ·  Cold Silence: Eponasoft (CC0)"],
	["#", "Sons"],
	["", "Free Firearm Sound Library: Still North Media  ·  Swishes: artisticdude"],
	["", "Fantasy Weapons and Apparel: Vehicle  ·  Espadas: StarNinjas"],
	["", "Bibliotecas de metal, madeira, RPG, quebra e água: rubberduck"],
	["", "35 wooden cracks: Independent.nu  ·  Different steps: TinyWorlds  ·  Chuva: Kresiek The Furry"],
	["", "Todos em CC0, obtidos em OpenGameArt.org"],
	["#", "Fontes"],
	["", "Cinzel e Cinzel Decorative: Natanael Gama  ·  Barlow Condensed: Jeremy Tribby (SIL OFL 1.1)"],
	["#", "Tecnologia"],
	["", "Godot Engine (MIT)  ·  Blender (GPL, usado só como ferramenta)"],
]

func _ready() -> void:
	UiKit.full(self)
	theme = UiKit.theme()
	add_child(UiKit.backdrop())
	var m := MarginContainer.new()
	UiKit.full(m)
	for s: String in ["left", "right"]: m.add_theme_constant_override("margin_" + s, 150)
	m.add_theme_constant_override("margin_top", 86)
	m.add_theme_constant_override("margin_bottom", 60)
	add_child(m)
	var v := UiKit.vbox(14)
	m.add_child(v)
	v.add_child(UiKit.label("Créditos", 54, UiKit.IVORY, "title700"))
	v.add_child(UiKit.Rule.new())
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.focus_mode = Control.FOCUS_NONE
	sc.name = "Rolagem"
	v.add_child(sc)
	var box := UiKit.vbox(5)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	for l: Array in TEXT:
		if l[0] == "#":
			box.add_child(UiKit.space(14))
			box.add_child(UiKit.label(String(l[1]).to_upper(), 23, UiKit.CRIMSON_HOT, "caps"))
		else:
			var t := UiKit.label(l[1], 26)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(t)
	var b := UiKit.Item.new("Voltar", false)
	b.pressed.connect(_close)
	v.add_child(b)
	b.grab_focus.call_deferred()
	UiKit.fade_in(self, 0.18)

func _process(d: float) -> void:
	var sc := find_child("Rolagem", true, false) as ScrollContainer
	var a := Input.get_axis(&"ui_up", &"ui_down")
	if sc and absf(a) > 0.1: sc.scroll_vertical += int(a * 900.0 * d)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_cancel") or e.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	Sfx.play(&"ui_back")
	closed.emit()
	queue_free()
