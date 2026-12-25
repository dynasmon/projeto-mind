class_name Combat
extends Node
## Centro das regras de combate: contador de golpes, pontos de combo, recargas, alvos e dano.
## Cada classe (Guerreiro, Mago) e' um CombatKit filho deste no'. Som, efeitos e HUD reagem aos sinais.

signal attack_started(a: AttackData)
signal attack_impact(a: AttackData)
signal hit_landed(info: Dictionary)
signal shot_fired(side: int, from: Vector3, to: Vector3, hit_kind: StringName, normal: Vector3)
signal spell_cast(id: StringName, info: Dictionary)      ## magias: a apresentacao desenha e toca o som
signal skill_used(id: StringName)
signal skill_denied(id: StringName)
signal combo_changed(hits: int)
signal weapon_drawn(out: bool)
signal special_changed(points: float)
signal special_ready
signal special_started(id: StringName)
signal special_ended(id: StringName)

const COMBO_WINDOW := 3.2
const SLOTS: Array[StringName] = [&"s1", &"s2", &"s3", &"sq"]
const SPECIAL_COST := 100.0              ## pontos de combo que a habilidade especial consome
const POINTS_PER_DAMAGE := 0.052         ## cada ponto de dano rende isto, vezes o bonus de estilo

var player: Player
var kits: Dictionary[StringName, CombatKit] = {}
var kit: CombatKit
var warrior: Warrior
var mage: Mage
var cooldowns := {&"s1": 0.0, &"s2": 0.0, &"s3": 0.0, &"sq": 0.0}
var combo_hits := 0
var combo_timer := 0.0
var best_combo := 0
var special := 0.0                       ## 0..SPECIAL_COST
var last_attack: StringName = &""

var sword_out: bool:
	get: return kit.weapon_out

func _ready() -> void:
	warrior = Warrior.new()
	mage = Mage.new()
	for k: CombatKit in [warrior, mage]:
		k.combat = self
		k.player = player
		k.name = String(k.id()).capitalize()
		kits[k.id()] = k
		add_child(k)
	kit = warrior

## Troca de classe: a anterior solta tudo o que estava fazendo.
func set_class(id: StringName) -> void:
	if kit == kits[id]: return
	kit.leave()
	kit = kits[id]
	for k: StringName in cooldowns: cooldowns[k] = 0.0
	kit.enter()

# --- consultas ---------------------------------------------------------------------
func aiming() -> bool: return kit.aiming()
func busy() -> bool: return player.attack_timer > 0.0
func in_special() -> bool: return kit.special_active
func special_full() -> bool: return special >= SPECIAL_COST

func air_gravity_scale() -> float:
	if player.velocity.y > 0.0: return 1.0
	if busy(): return 0.30                    # golpes no ar sustentam o personagem
	return 0.55 if aiming() else 1.0

func on_weapon_changed() -> void: kit.on_weapon_changed()
func on_dash() -> void: kit.on_dash()
func draw_sword(out: bool) -> void: kit.draw_weapon(out)

func targets() -> Array[Target]:
	var out: Array[Target] = []
	for n in get_tree().get_nodes_in_group("alvos"):
		if (n as Target).alive: out.append(n)
	return out

# --- entrada -----------------------------------------------------------------------
func _unhandled_input(e: InputEvent) -> void:
	if not player.control_enabled or not player.alive: return
	if e.is_action_pressed(&"attack"): attack_input()
	elif e.is_action_pressed(&"skill_1"): use_skill(&"s1")
	elif e.is_action_pressed(&"skill_2"): use_skill(&"s2")
	elif e.is_action_pressed(&"skill_3"): use_skill(&"s3")
	elif e.is_action_pressed(&"skill_q"): use_skill(&"sq")
	elif e.is_action_pressed(&"special"): use_special()

func attack_input() -> void:
	if player.state == Player.State.LATCH or player.stunned() or in_special(): return
	kit.attack()

func use_skill(slot: StringName) -> void:
	if player.stunned() or in_special(): return
	kit.skill(slot)

## Gasta a recarga de uma habilidade; falso (com aviso) se ela ainda nao pode ser usada.
func spend(slot: StringName, seconds: float) -> bool:
	if cooldowns[slot] > 0.0 or player.state == Player.State.LATCH:
		skill_denied.emit(slot)
		return false
	cooldowns[slot] = seconds
	skill_used.emit(slot)
	return true

func use_special() -> void:
	if in_special() or player.stunned(): return
	if not special_full() or player.state == Player.State.LATCH:
		skill_denied.emit(&"sp")
		return
	special = 0.0
	special_changed.emit(0.0)
	player.end_dash()
	kit.start_special()

func add_points(v: float) -> void:
	if in_special() or special >= SPECIAL_COST: return     # o proprio especial nao se recarrega
	special = minf(SPECIAL_COST, special + v)
	special_changed.emit(special)
	if special >= SPECIAL_COST: special_ready.emit()

# --- simulacao ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	for k: StringName in cooldowns: cooldowns[k] = maxf(0.0, cooldowns[k] - delta)
	if combo_timer > 0.0 and not in_special():
		combo_timer -= delta
		if combo_timer <= 0.0: clear_combo()
	kit.tick(delta)

func update_visual(delta: float) -> void: kit.update_visual(delta)

# --- impacto -----------------------------------------------------------------------
## Golpe em arco a' frente do jogador. Devolve quantos alvos foram atingidos.
func melee(reach: float, arc_cos: float, damage: int, kind: StringName, lift: float) -> int:
	var fwd := player.forward()
	var n := 0
	_cut_hexes(player.chest() + fwd * reach * 0.5, reach * 0.65)
	for t in targets():
		var to := t.global_position - player.global_position
		to.y = 0.0
		var d := to.length()
		if d > reach + t.radius or absf(t.global_position.y + t.height - player.global_position.y) > 3.4: continue
		if arc_cos <= -0.99 or d < 0.8 or to.normalized().dot(fwd) >= arc_cos:
			apply_hit(t, damage, kind, lift, t.hit_point(player.chest()), to.normalized())
			n += 1
	return n

## Dano em area: tudo que estiver a ate' `r` do ponto. Devolve quem foi atingido.
func blast(at: Vector3, r: float, damage: int, kind: StringName, lift: float, skip: Array = [], outward := true) -> Array[Target]:
	var out: Array[Target] = []
	_cut_hexes(at + Vector3(0, 1.0, 0), r)
	for t in targets():
		if t in skip: continue
		var to := t.global_position - at
		to.y = 0.0
		if to.length() > r + t.radius * 0.75 or absf(t.global_position.y + t.height - at.y) > 3.6: continue
		var dir := to.normalized() if to.length() > 0.15 and outward else player.forward()
		apply_hit(t, damage, kind, lift, t.hit_point(at + Vector3(0, 1.0, 0)), dir)
		out.append(t)
	return out

## Golpes e magias em area desfazem os orbes do xama que estiverem no caminho.
func _cut_hexes(at: Vector3, r: float) -> void:
	if Game.main and Game.main.horde and Game.main.horde.active(): add_points(2.0 * Game.main.horde.hexes.cut(at, r))

func clear_combo() -> void:
	combo_timer = 0.0
	if combo_hits == 0: return
	combo_hits = 0
	combo_changed.emit(0)

func apply_hit(t: Target, damage: int, kind: StringName, lift: float, point: Vector3, dir: Vector3) -> void:
	if not t.alive: return
	t.take_hit(damage, kind, lift, point, dir)
	combo_hits += 1
	best_combo = maxi(best_combo, combo_hits)
	combo_timer = COMBO_WINDOW
	combo_changed.emit(combo_hits)
	add_points(damage * POINTS_PER_DAMAGE * (1.0 + 0.10 * int(Game.style)))
	var w := player.weapon
	var stop := 0.0
	var shake := 0.04
	if kind in [&"heavy", &"starter"]:
		stop = maxf(w.hitstop, 0.036)
		shake = maxf(w.shake, 0.18)
	elif not kind in [&"gun", &"tick"]:
		stop = w.hitstop
		shake = w.shake
	kit.on_hit(t, damage)
	hit_landed.emit({"target": t, "damage": damage, "kind": kind, "point": point, "dir": dir, "hitstop": stop, "shake": shake, "attack": last_attack, "killed": not t.alive, "air": t.height > 0.2})

# --- mira ----------------------------------------------------------------------------
## Ajuda leve: entre os alvos a ate 40 graus da camera, devolve o giro para o mais alinhado e proximo.
func assisted_yaw(reach: float) -> float:
	var aim := player.camera.yaw if player.camera else player.yaw
	if not Settings.get_value("game/aim_assist"): return aim
	var best := -INF
	var y := aim
	for t in targets():
		var to := t.global_position - player.global_position
		to.y = 0.0
		var dist := to.length()
		if dist > reach + t.radius or dist < 0.05: continue
		var ty := atan2(-to.x, -to.z)
		var c := cos(wrapf(ty - aim, -PI, PI))
		if c < 0.77: continue
		var score := c - dist * 0.03
		if score > best:
			best = score
			y = ty
	return y

## Alvo sob a mira da camera, com tolerancia. Vazio: {}. Senao {target, point, normal, kind}.
func aim_ray(far: float, assist: float) -> Dictionary:
	var cam := player.camera.cam
	var origin := cam.global_position
	var dir := -cam.global_basis.z
	var best: Target = null
	var best_d := far
	for t in targets():
		var to := t.center() - origin
		var proj := to.dot(dir)
		if proj < 0.0 or proj > best_d: continue
		var r := t.radius + assist
		if to.length_squared() - proj * proj <= r * r:
			best_d = proj
			best = t
	var end := origin + dir * far
	if best: end = best.surface_point(origin, dir)
	var q := PhysicsRayQueryParameters3D.create(origin, end, 1, [player.get_rid()])
	var wall := player.get_world_3d().direct_space_state.intersect_ray(q)
	if wall: return {"target": null, "point": wall.position, "normal": wall.normal, "kind": &"world", "origin": origin, "dir": dir}
	return {"target": best, "point": end, "normal": -dir, "kind": &"target" if best else &"", "origin": origin, "dir": dir}
