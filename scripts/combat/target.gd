class_name Target
extends CharacterBody3D
## Tudo que o jogador pode acertar: bonecos de treino e inimigos. As regras de combate so' conhecem esta classe.
## `height` e' a altura acima do solo (lancamento); a posicao do no' fica sempre no chao.

signal died(t: Target)
signal respawned(t: Target)
signal hit(t: Target, damage: int, kind: StringName)

@export var max_hp := 250

var hp := 250
var alive := true
var radius := 0.62
var height := 0.0
var lift_vel := 0.0
var center_y := 1.2                      ## do chao ao meio do corpo
var top_y := 2.42                        ## do chao ao alto da cabeca
var skin := 0.24                         ## da linha do centro a' superficie do corpo
var heavy := false                       ## nao e' puxado nem arremessado por inteiro

func center() -> Vector3:
	return global_position + Vector3(0, center_y + height, 0)

func top() -> Vector3:
	return global_position + Vector3(0, top_y + height, 0)

## Ponto de impacto visivel, na superficie voltada para quem bate.
func hit_point(from: Vector3) -> Vector3:
	var c := center()
	var d := from - c
	d.y = clampf(d.y, -0.35, 0.35)
	return c + d.normalized() * (skin + 0.02)

func surface_point(origin: Vector3, dir: Vector3) -> Vector3:
	var c := center()
	var p := origin + dir * (c - origin).dot(dir)
	return c + (p - c).limit_length(skin) - dir * (skin - 0.04)

func take_hit(_damage: int, _kind: StringName, _lift: float, _point: Vector3, _dir: Vector3) -> void: pass

## Puxao continuo de magias (singularidade, correntes). Alvos pesados sentem menos.
func pull(_to: Vector3, _force: float, _delta: float) -> void: pass

## Prende no lugar por alguns segundos.
func bind(_seconds: float) -> void: pass

func restore() -> void: pass
