class_name WeaponData
extends Resource
## Arma de uma classe. As espadas usam os numeros do prototipo original (js/config.js); os focos do mago sao novos.

@export var id: StringName
@export var class_id: StringName = &"guerreiro"
@export var kind_label := ""              ## linha de apoio no arsenal
@export var theme_name := ""              ## tema das magias (focos)
@export var color := Color("6ea8ff")      ## cor das magias, das pos-imagens e do brilho
@export var bars := PackedFloat32Array()  ## dano, alcance, velocidade e impacto de 0 a 1; vazio = calcula pelos numeros
@export var display_name := ""
@export_multiline var description := ""
@export var mesh_name := ""
@export var length := 1.2
@export_group("Combate")
@export var attack_range := 3.0
@export var dash_range := 3.6
@export var damage_mult := 1.0
@export var speed_mult := 1.0
@export var arc_radius := 2.2
@export var hitstop := 0.02
@export var shake := 0.1
@export var two_handed := false
@export var heavy := false
@export_range(0.0, 0.9) var guard := 0.0  ## parte do dano recebido que a arma absorve enquanto esta' equipada
@export var combo_grace := 0.0            ## tolerancia extra para continuar o combo
@export_group("Empunhadura")
@export var left_grip := -0.17            ## posicao da mao esquerda no cabo (m, eixo da lamina)
@export var blade_from := 0.22            ## inicio do rastro na lamina (m)
@export var idle_clip: StringName = &"idle_sword"
@export var aim_clip: StringName = &"pistol_aim_neutral"
@export_subgroup("Guarda parada")
@export var guard_hand := Vector3.ZERO    ## mao direita em relacao ao peito (m); zero = so' a animacao
@export var guard_blade := Vector3.UP     ## direcao da lamina (+Z = frente do personagem)
@export var guard_edge := Vector3.BACK    ## direcao do fio
@export var guard_twist := 0.0            ## giro do tronco (rad)
@export var guard_two_hands := true       ## a mao esquerda segura o cabo na guarda
@export_group("Golpes")
@export var combo: Array[AttackData] = []
@export var starter: AttackData
@export var launcher: AttackData
@export var spin: AttackData
@export var wave: AttackData
@export var skills: Array[AttackData] = []     ## focos do mago: as quatro magias, na ordem 1, 2, 3, Q
@export var channel: AttackData                ## focos do mago: magia do botao secundario (segurar)
@export_group("Som")
@export var swing_sfx: StringName = &"swing_mid"
@export var hit_sfx: StringName = &"hit_blade"

func all_attacks() -> Array[AttackData]:
	var out: Array[AttackData] = combo.duplicate()
	for a: AttackData in [starter, launcher, spin, wave, channel] + skills:
		if a: out.append(a)
	return out

## Dano por segundo do combo completo, usado nas barras do inventario.
func dps() -> float:
	var d := 0.0
	var t := 0.0
	for a in combo:
		d += roundf(a.damage * damage_mult)
		t += a.duration * speed_mult
	return d / maxf(t, 0.01)
