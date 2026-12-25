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
	["#", "Inimigos"],
	["", "Corpos-base: MakeHuman e MPFB2 (CC0), esculpidos para o jogo  ·  Animações: Mesh2Motion (CC0), readaptadas"],
	["", "Presas, armas, armaduras, texturas e portais: modelagem e pintura próprias"],
	["#", "Cenário"],
	["", "Texturas e objetos digitalizados: Poly Haven (CC0)"],
	["", "Catedral, prédios, armas, focos do Mago, bonecos e ornamentos da interface: modelagem própria em Blender"],
	["#", "Música"],
	["", "Réquiem em Dó Menor: composição própria, em oito intensidades que acompanham o combo"],
	["", "Bateria: MuldjordKit, por Lars Muldjord / DrumGizmo (CC BY 4.0, mixada)"],
	["", "Guitarras: Guitar-TECHS, por Pedroza, Abreu, Corey e Roman (CC BY 4.0, reafinadas e amplificadas)"],
	["", "Baixo e voz: Karoryfer Samples (CC0)  ·  Piano: Splendid Grand Piano, por AKAI (domínio público)"],
	["", "Órgão, cordas, cravo, harpa, sinos e tímpanos: VCSL e VSCO 2 CE, por Versilian Studios (CC0)"],
	["", "Menu: Cathedral, por Umplix (CC0)"],
	["#", "Sons"],
	["", "Free Firearm Sound Library: Still North Media  ·  Swishes: artisticdude"],
	["", "Fantasy Weapons and Apparel: Vehicle  ·  Espadas: StarNinjas"],
	["", "Bibliotecas de metal, madeira, RPG, quebra e água: rubberduck"],
	["", "35 wooden cracks: Independent.nu  ·  Different steps: TinyWorlds  ·  Chuva: Kresiek The Furry"],
	["", "Golpes, trovões, vidro, sinos, vozes e animais: 105 gravações de 75 autores do Freesound, pela coleção FSD50K"],
	["", "Todos em CC0, obtidos em OpenGameArt.org e Freesound.org; a lista completa está em CREDITOS.md"],
	["#", "Fontes"],
	["", "UnifrakturCook: j. 'mach' wust e Peter Wiegel  ·  New Rocker: Pablo Impallari, Brenda Gallo e Rodrigo Fuenzalida"],
	["", "Grenze e Grenze Gotisch: Omnibus-Type (todas em SIL OFL 1.1)"],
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
	m.add_theme_constant_override("margin_top", 44)
	m.add_theme_constant_override("margin_bottom", 36)
	add_child(m)
	var v := UiKit.vbox(10)
	m.add_child(v)
	v.add_child(UiKit.label("Créditos", 88, UiKit.IVORY, "logo"))
	v.add_child(UiKit.Rule.new(40))
	var panel := PanelContainer.new()
	var iron := UiKit.panel_box(0.74, 46)
	iron.content_margin_left = 76
	iron.content_margin_right = 60
	panel.add_theme_stylebox_override("panel", iron)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(panel)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.focus_mode = Control.FOCUS_NONE
	sc.name = "Rolagem"
	panel.add_child(sc)
	var box := UiKit.vbox(5)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	for l: Array in TEXT:
		if l[0] == "#":
			box.add_child(UiKit.space(14))
			box.add_child(UiKit.label(l[1], 36, UiKit.GOLD, "title700"))
		else:
			var t := UiKit.label(l[1], 26)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(t)
	box.add_child(UiKit.space(44))
	# o texto some aos poucos na borda de baixo em vez de ser cortado
	var veil := UiKit.gradient(Color(0.055, 0.017, 0.027, 0.0), Color(0.055, 0.017, 0.027, 1.0), false)
	veil.custom_minimum_size.y = 60
	veil.size_flags_vertical = Control.SIZE_SHRINK_END
	panel.add_child(veil)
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
