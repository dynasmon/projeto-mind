class_name WeaponData
extends Resource
## Arma corpo a corpo. Os numeros sao os do prototipo original (js/config.js).

@export var id: StringName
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
@export var combo_grace := 0.0            ## tolerancia extra para continuar o combo
@export_group("Empunhadura")
@export var left_grip := -0.17            ## posicao da mao esquerda no cabo (m, eixo da lamina)
@export var blade_from := 0.22            ## inicio do rastro na lamina (m)
@export var idle_clip: StringName = &"idle_sword"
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
@export_group("Som")
@export var swing_sfx: StringName = &"swing_mid"
@export var hit_sfx: StringName = &"hit_blade"

func all_attacks() -> Array[AttackData]:
	var out: Array[AttackData] = combo.duplicate()
	out.append_array([starter, launcher, spin, wave])
	return out

## Dano por segundo do combo completo, usado nas barras do inventario.
func dps() -> float:
	var d := 0.0
	var t := 0.0
	for a in combo:
		d += roundf(a.damage * damage_mult)
		t += a.duration * speed_mult
	return d / maxf(t, 0.01)
