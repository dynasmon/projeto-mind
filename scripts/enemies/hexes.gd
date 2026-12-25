class_name Hexes
extends Node
## O que os inimigos lancam e avisam: orbes e pragas do xama, ondas de choque dos orks e circulos de perigo no chao.
## Aqui ficam posicao, tempo e dano; o desenho e' do SpellFx.

const ORB_SPEED := 9.5
const ORB_LIFE := 3.4
const PLAGUE_DELAY := 1.15

var player: Player
var _orbs: Array[Dictionary] = []
var _plagues: Array[Dictionary] = []
var _waves: Array[Dictionary] = []
var _warns: Array[Dictionary] = []

func throw_hex(e: Enemy, a: EnemyAttack, damage: float) -> void:
	if a.projectile == &"praga":
		var at := player.global_position + Vector3(player.velocity.x, 0, player.velocity.z) * 0.35
		at.y = 0.0
		_plagues.append({"at": at, "t": PLAGUE_DELAY, "r": a.area, "damage": damage, "from": e, "fx": SpellFx.danger(at, a.area, PLAGUE_DELAY, Color(0.45, 1.0, 0.25))})
		Sfx.play(&"hex_cast", e.center())
		return
	var from := e.global_position + Vector3(0, e.data.tall * 1.02, 0) + Vector3(-sin(e.yaw), 0, -cos(e.yaw)) * 0.7
	var v := (player.chest() - from).normalized() * ORB_SPEED
	_orbs.append({"p": from, "v": v, "t": ORB_LIFE, "damage": damage, "push": a.push, "from": e, "fx": SpellFx.hex_orb(from)})
	Sfx.play(&"hex_cast", from)

## Anel rasteiro: quem estiver no chao quando ele passa, apanha. Pular escapa.
func shockwave(at: Vector3, damage: float, e: Enemy) -> void:
	_waves.append({"at": at, "r": 1.0, "damage": damage, "hit": false, "from": e})
	SpellFx.shockwave(at, 9.0, 0.62, Color(1.0, 0.42, 0.16))

## Circulo de perigo das pancadas no chao; enche ate' a hora do impacto.
func warn(e: Enemy, a: EnemyAttack) -> void:
	if a.area <= 0.0 or a.projectile != &"": return
	_warns.append({"e": e, "fx": SpellFx.danger(e.predicted_impact(), a.area, e.windup(), Color(1.0, 0.16, 0.08))})

func cancel_warning(e: Enemy) -> void:
	for i in range(_warns.size() - 1, -1, -1):
		if _warns[i].e == e:
			SpellFx.release(_warns[i].fx)
			_warns.remove_at(i)

func clear() -> void:
	for l: Array in [_orbs, _plagues, _warns]:
		for o: Dictionary in l: SpellFx.release(o.fx)
		l.clear()
	_waves.clear()

## Golpes do jogador desfazem orbes no caminho. Devolve quantos caiu.
func cut(center: Vector3, reach: float) -> int:
	var n := 0
	for i in range(_orbs.size() - 1, -1, -1):
		if (_orbs[i].p as Vector3).distance_to(center) < reach:
			_burst(i, false)
			n += 1
	return n

func _burst(i: int, landed: bool) -> void:
	var o := _orbs[i]
	SpellFx.release(o.fx)
	SpellFx.hex_burst(o.p)
	Sfx.play(&"hex_hit", o.p, 0.0 if landed else -5.0)
	_orbs.remove_at(i)

func _physics_process(delta: float) -> void:
	delta *= Game.enemy_time
	if delta <= 0.0 or player == null: return
	for i in range(_warns.size() - 1, -1, -1):
		var w := _warns[i]
		var e: Enemy = w.e
		if e.attack == null or e.windup_progress() >= 1.0:
			SpellFx.release(w.fx)
			_warns.remove_at(i)
		else: SpellFx.move_danger(w.fx, e.predicted_impact(), e.windup_progress())
	var space := player.get_world_3d().direct_space_state
	for i in range(_orbs.size() - 1, -1, -1):
		var o := _orbs[i]
		o.t -= delta
		var to := player.chest() - (o.p as Vector3)
		# persegue de leve no comeco; depois segue reto
		if o.t > ORB_LIFE - 1.1: o.v = (o.v as Vector3).lerp(to.normalized() * ORB_SPEED, 1.0 - exp(-1.9 * delta)).normalized() * ORB_SPEED
		var next: Vector3 = o.p + o.v * delta
		if to.length() < 0.75:
			var hit := player.take_damage(o.damage, &"", o.p - o.v * 0.1, o.push, o.from)
			if hit or not player.dodging(): _burst(i, hit)
			else: o.p = next
			continue
		var q := PhysicsRayQueryParameters3D.create(o.p, next, 1)
		if o.t <= 0.0 or not space.intersect_ray(q).is_empty():
			_burst(i, false)
			continue
		o.p = next
		SpellFx.move_orb(o.fx, next)
	for i in range(_plagues.size() - 1, -1, -1):
		var g := _plagues[i]
		g.t -= delta
		SpellFx.move_danger(g.fx, g.at, 1.0 - g.t / PLAGUE_DELAY)
		if g.t > 0.0: continue
		SpellFx.release(g.fx)
		SpellFx.plague(g.at, g.r)
		Sfx.play(&"hex_plague", g.at)
		var d := player.global_position - (g.at as Vector3)
		if Vector2(d.x, d.z).length() < g.r + 0.2 and d.y < 2.2: player.take_damage(g.damage, &"heavy", g.at, 4.0, g.from)
		_plagues.remove_at(i)
	for i in range(_waves.size() - 1, -1, -1):
		var w := _waves[i]
		var before: float = w.r
		w.r += 13.0 * delta
		var d := player.global_position - (w.at as Vector3)
		var l := Vector2(d.x, d.z).length()
		if not w.hit and l > before - 0.5 and l < w.r + 0.3 and d.y < 0.45:
			w.hit = true
			player.take_damage(w.damage, &"", w.at, 4.5, w.from)
		if w.r > 9.0: _waves.remove_at(i)
