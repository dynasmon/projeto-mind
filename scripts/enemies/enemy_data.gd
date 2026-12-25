class_name EnemyData
extends Resource
## Uma classe de inimigo: modelo, ritmo, resistencia e ataques. Edite em data/enemies/*.tres.

@export var id: StringName
@export var display_name := ""            ## "Goblin"
@export var role := ""                    ## "Ladino"
@export var threat := 0                   ## 0 fraco .. 3 chefe; cor do nome sobre a cabeca
@export_group("Modelo")
@export var model := ""                   ## arquivo em assets/monsters
@export var anims := ""
@export var scale := 1.0
@export var sole := 0.0                   ## quanto a sola fica abaixo da origem do modelo (m, sem escala)
@export var tip_r := Vector3.ZERO         ## ponta da arma da mao direita, no espaco do osso weapon_r
@export var tip_l := Vector3.ZERO
@export var tint := Color.WHITE           ## multiplica a cor da pele
@export var paint := 0.0
@export var paint_color := Color(0.42, 0.02, 0.03)
@export var eye_color := Color(1.0, 0.35, 0.05)
@export_group("Corpo")
@export var max_hp := 80
@export var radius := 0.42
@export var tall := 1.3                   ## metros
@export var girth := 0.22                 ## da linha do centro a' superficie
@export var weight := 1.0                 ## quanto sente empurroes e lancamentos: 1 leve, 0 imovel
@export var poise := 10.0                 ## dano acumulado que interrompe
@export var stagger_time := 0.42
@export_group("Movimento")
@export var speed := 5.0
@export var accel := 9.0
@export var turn_rate := 9.0              ## rad/s
@export var keep_min := 0.0               ## distancia que tenta manter do jogador
@export var keep_max := 1.4
@export var wait_radius := 4.0            ## onde ronda enquanto espera a vez de atacar
@export var idle_clip: StringName = &"idle"
@export var walk_clip: StringName = &"walk"
@export var walk_speed := 0.9             ## velocidade natural do clipe (m/s, ja' na escala do modelo)
@export var run_clip: StringName = &"run"
@export var run_speed := 5.0
@export var cheer_clip: StringName = &"cheer"  ## quando o jogador cai
@export_group("Combate")
@export var attacks: Array[EnemyAttack] = []
@export var patience := Vector2(0.5, 1.4) ## pausa entre ataques (min, max)
@export var evade := 0.0                  ## chance de saltar para tras quando o jogador ataca perto
@export var enrage_at := 0.0              ## fracao da vida em que entra em furia
@export_group("Hordas")
@export var cost := 1                     ## quanto ocupa do orcamento da horda
@export var essence := 4.0                ## vida que a essencia devolve
@export_group("Som")
@export var voice: StringName = &"goblin" ## prefixo das vozes: <voice>_atk, _hurt, _die, _spot
@export var step: StringName = &""

func title() -> String: return "%s %s" % [display_name, role]
