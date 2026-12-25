class_name AttackData
extends Resource
## Um golpe: numeros de combate + como a animacao e' tocada.

@export var id: StringName
@export_group("Combate")
@export var duration := 0.24              ## trava o proximo golpe por este tempo (x speed_mult da arma)
@export var damage := 22                  ## x damage_mult da arma, arredondado
@export var range_bonus := 0.0
@export var use_dash_range := false
@export_range(-1.0, 1.0) var arc_cos := 0.08   ## cosseno do meio-angulo do golpe; -1 = 360 graus
@export var kind: StringName = &""        ## "", "heavy" ou "starter"
@export var lift := 0.0                   ## velocidade vertical dada ao alvo
@export var lunge := 0.42                 ## avanco em metros
@export_group("Animacao")
@export var clip: StringName
@export var t_from := 0.0
@export var t_hit := 0.2
@export var t_to := 0.4
@export_range(0.05, 0.9) var hit_fraction := 0.34   ## fracao de duration em que a lamina acerta
@export var recover := 0.42               ## tempo da finalizacao apos o impacto
@export var body_spin := 0.0              ## voltas completas do corpo; no mesmo sentido do corte do clipe (negativo: horario, visto de cima)
@export_group("Visual")
@export var color := Color("dce6ff")
@export var trail_width := 1.0
@export var crescent := false             ## arco extra de energia
@export var crescent_tilt := 0.0          ## graus; o arco corre da direita para a esquerda, somar 180 o inverte
@export var crescent_scale := 1.0
@export_group("Magia")
@export var spell: StringName              ## regra e efeito da magia (scripts/combat/mage.gd)
@export var display_name := ""
@export var icon := ""
@export var cooldown := 0.0
@export var radius := 0.0                  ## alcance da area (m)
@export var reach := 0.0                   ## ate' onde a magia vai (m)
@export var count := 1                     ## projeteis, pilares, luas...
