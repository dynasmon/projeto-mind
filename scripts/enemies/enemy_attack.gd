class_name EnemyAttack
extends Resource
## Um ataque de inimigo: quando escolhe, como avisa, quando acerta e o que causa.

@export var id: StringName
@export_group("Animacao")
@export var clip: StringName
@export var t_from := 0.0                 ## comeca aqui no clipe
@export var t_peak := 0.0                 ## arma no alto (ou agachado, nos saltos): a preparacao desacelera ate' parar aqui
@export var t_hit := 0.3                  ## a arma acerta
@export var t_to := 0.8
@export var windup := 0.6                 ## segundos de aviso ate' o impacto
@export var recover := 0.7                ## segundos parado depois do impacto: a brecha do jogador
@export_group("Escolha")
@export var min_range := 0.0
@export var max_range := 2.0              ## do centro do inimigo ao jogador
@export var cooldown := 2.0
@export var weight := 1.0                 ## chance relativa entre os ataques disponiveis
@export var ranged := false               ## usa a cota de ataques a distancia
@export_group("Impacto")
@export var damage := 8
@export var kind: StringName = &""        ## "heavy" derruba o jogador
@export var reach := 2.0
@export var arc := 60.0                   ## meio angulo em graus; 180 = em volta toda
@export var push := 3.0
@export var lunge := 0.0                  ## avanco em metros ate' o impacto
@export var lunge_from := 0.0             ## saltos: segundo do clipe em que os pes deixam o chao (0 = passo durante a queda da arma)
@export var lunge_to := 0.0               ## saltos: segundo do clipe em que os pes tocam o chao
@export var aim_up := 0.0                 ## graus que o tronco sobe para a ponta da arma achar o peito do jogador
@export var area := 0.0                   ## raio da pancada no chao (0 = golpe em arco)
@export var area_at := 0.0                ## distancia do centro da pancada, a' frente
@export var extra_hits := PackedFloat32Array()   ## outros impactos no mesmo clipe (segundos do clipe)
@export var projectile: StringName = &""  ## "orbe" ou "praga"
@export var summon := 0                   ## goblins chamados pelo rugido
@export var armor := false                ## nao e' interrompido por golpes
@export var shockwave := false            ## anel rasteiro que da' para pular
