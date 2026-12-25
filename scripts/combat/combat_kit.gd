class_name CombatKit
extends Node
## Base de uma classe jogavel. Cada classe decide o que o botao de ataque, o secundario e as habilidades fazem.

var combat: Combat
var player: Player
var weapon_out := false
var special_active := false

var _sheathe := 0.0
var _dissolve_hand := 1.0
var _dissolve_back := 0.0
var _charge := 0.1

func id() -> StringName: return &""
func enter() -> void: pass
func leave() -> void:
	halt()
	draw_weapon(false)
func attack() -> void: pass
func skill(_slot: StringName) -> void: pass
func start_special() -> void: pass
func on_dash() -> void: pass
func on_hurt() -> void: pass                       ## um golpe forte interrompeu o que estava em curso
func halt() -> void: pass                          ## para tudo na hora, especial e magias soltas (reinicio, troca de classe)
func on_weapon_changed() -> void: pass
func on_hit(_t: Target, _damage: int) -> void: pass
func aiming() -> bool: return false
func absorb() -> float: return 0.0                 ## parte do dano que uma magia em curso segura, alem da arma
func move_factor() -> float: return 1.0            ## freia o passo enquanto canaliza algo
func tick(_delta: float) -> void: pass
func update_visual(_delta: float) -> void: pass

## Nome, icone e recarga do que esta' em cada posicao da barra: {name, icon, cooldown, ready}
func slot_info(_slot: StringName) -> Dictionary: return {}
func special_info() -> Dictionary: return {}

func draw_weapon(out: bool) -> void:
	if out: _sheathe = 2.5
	if out == weapon_out: return
	weapon_out = out
	combat.weapon_drawn.emit(out)

func _tick_sheathe(delta: float) -> void:
	if weapon_out and not combat.busy() and not player.animator.attacking():
		_sheathe -= delta
		if _sheathe <= 0.0: draw_weapon(false)
