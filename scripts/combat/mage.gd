class_name Mage
extends CombatKit
## Mago. Tres focos, cada um com tema, combo, iniciador, magia de canalizar (botao secundario) e quatro magias:
## Cajado do Eclipse (lua), Anel da Rosa (sangue) e Manopla da Tempestade (raio). Especial: Missa do Eclipse.
## Aqui ficam alvos, tempo e dano. O desenho de cada magia esta' em MageArt; o som, em Presentation.

const COMBO_RESET := 1.05
const QUEUE_THRESHOLD := 0.12
const AIM_ASSIST := 0.55
const LIFESTEAL := 0.035                  ## o anel devolve esta fracao do dano como vida
const LIFESTEAL_CAP := 9.0                ## no maximo isto por segundo
const MOON_GUARD := 0.35                  ## as luas em orbita seguram esta fracao de cada golpe
const SPECIAL := {"name": "Missa do Eclipse", "icon": "eclipse"}

var combo_step := 0
var combo_reset := 0.0
var queued := false
var channeling := false

var _pending: AttackData = null
var _pending_t := 0.0
var _target_at := Vector3.ZERO            ## onde a magia de area vai cair
var _target: Target
var _tick := 0.0
var _hold_t := 0.0
var _aim_point := Vector3.ZERO
var _aim_w := 0.0
var _live: Array[Dictionary] = []         ## magias em curso: {t, fn}
var _steal := LIFESTEAL_CAP
var _beam: Dictionary = {}
var _glow := 0.0
var _mass: EclipseMass

func id() -> StringName: return &"mago"

func _ready() -> void:
	_mass = EclipseMass.new()
	_mass.kit = self
	add_child(_mass)

func slot_info(slot: StringName) -> Dictionary:
	var a := player.weapon.skills[Combat.SLOTS.find(slot)]
	return {"name": a.display_name, "icon": a.icon, "cooldown": a.cooldown, "ready": true}

func special_info() -> Dictionary: return SPECIAL
func aiming() -> bool: return channeling

func absorb() -> float:
	var g := 0.0
	for l in _live: g = maxf(g, float(l.get("guard", 0.0)))
	return g

func move_factor() -> float: return 0.55 if channeling else 1.0

func halt() -> void:
	_mass.abort()
	_cancel()
	_end_live()

func on_weapon_changed() -> void:
	_cancel()
	draw_weapon(false)

func on_hurt() -> void: _cancel()

func on_dash() -> void:
	queued = false
	_pending = null
	_stop_channel()

func _cancel() -> void:
	_pending = null
	queued = false
	combo_step = 0
	_stop_channel()

func _end_live() -> void:
	var ending := _live.duplicate()
	_live.clear()
	for l in ending: _finish(l)

## Encerra uma magia e solta as funcoes, que guardam o proprio estado.
func _finish(l: Dictionary) -> void:
	if l.has("end"): (l.end as Callable).call()
	l.erase("fn")
	l.erase("end")

func start_special() -> void:
	_cancel()
	_mass.start()

func on_hit(_t: Target, damage: int) -> void:
	if player.weapon.id != &"ring" or special_active: return
	var v := minf(damage * LIFESTEAL, _steal)
	_steal -= v
	player.heal(v)

# --- entrada -----------------------------------------------------------------------
func attack() -> void:
	if player.dash_window > 0.0: _starter()
	elif player.attack_timer > QUEUE_THRESHOLD: queued = true
	else: _combo()

func skill(slot: StringName) -> void:
	var a := player.weapon.skills[Combat.SLOTS.find(slot)]
	if not combat.spend(slot, a.cooldown): return
	player.end_dash()
	_cast(a)

func _combo() -> void:
	var n := player.weapon.combo.size()
	_cast(player.weapon.combo[combo_step % n])
	combo_step = (combo_step + 1) % n
	combo_reset = COMBO_RESET

func _starter() -> void:
	player.dash_window = 0.0
	player.end_dash()
	_cast(player.weapon.starter)
	combo_step = 1
	combo_reset = COMBO_RESET

func _cast(a: AttackData) -> void:
	_stop_channel()
	draw_weapon(true)
	_pick_target(a)
	var to := _target_at - player.global_position
	if a.arc_cos > -0.9:
		if a.reach > 0.0 and Vector2(to.x, to.z).length() > 0.6: player.face(atan2(-to.x, -to.z))
		else: player.face(combat.assisted_yaw(maxf(a.radius, 3.0) + 1.6))
	if a.lunge > 0.0: player.lunge(player.forward(), a.lunge)
	player.attack_timer = a.duration
	_pending = a
	_pending_t = a.duration * a.hit_fraction
	combat.last_attack = a.id
	if not player.is_on_floor() and player.velocity.y < 2.0: player.velocity.y = 2.0
	player.animator.attack(a, _pending_t)
	combat.attack_started.emit(a)
	MageArt.windup(player, a, _pending_t)

## Alvo das magias: quem estiver sob a mira; senao, o chao para onde a camera aponta, ate' o alcance da magia.
func _pick_target(a: AttackData) -> void:
	var far := maxf(a.reach, 6.0)
	var r := combat.aim_ray(far + 5.0, AIM_ASSIST)
	_target = r.target
	var at: Vector3 = r.point
	if _target == null:
		var best := 0.86
		for t in combat.targets():            # nada na mira: o mais alinhado com a camera
			var to := t.global_position - player.global_position
			to.y = 0.0
			if to.length() > far + t.radius: continue
			var c := to.normalized().dot(player.camera.flat_forward()) if player.camera else 0.0
			if c > best:
				best = c
				_target = t
	if _target: at = _target.global_position
	elif r.kind == &"": at = player.global_position + player.camera.flat_forward() * minf(far, 7.0)
	var d := at - player.global_position
	d.y = 0.0
	d = d.limit_length(far)
	_target_at = _ground(player.global_position + d)

func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.5, 0), p + Vector3(0, -3.0, 0), 1)
	var r := player.get_world_3d().direct_space_state.intersect_ray(q)
	return r.position if r else Vector3(p.x, 0.0, p.z)

# --- simulacao ---------------------------------------------------------------------
func tick(delta: float) -> void:
	_steal = minf(LIFESTEAL_CAP, _steal + LIFESTEAL_CAP * delta)
	if special_active: return
	if combo_reset > 0.0:
		combo_reset -= delta
		if combo_reset <= 0.0: combo_step = 0
	if _pending:
		_pending_t -= delta
		if _pending_t <= 0.0:
			var a := _pending
			_pending = null
			combat.attack_impact.emit(a)
			_release(a)
	if queued and player.attack_timer <= 0.0:
		queued = false
		if player.dash_window > 0.0: _starter()
		else: _combo()
	var hold := player.control_enabled and not player.stunned() and Input.is_action_pressed(&"shoot") and not combat.busy() and player.state in [Player.State.GROUND, Player.State.CROUCH, Player.State.AIR]
	if hold: _channel(delta)
	elif channeling: _stop_channel()
	for i in range(_live.size() - 1, -1, -1):
		if i < _live.size(): _step_live(i, delta)
	_tick_sheathe(delta)

func _step_live(i: int, delta: float) -> void:
	var l := _live[i]
	l.t += delta
	if (l.fn as Callable).call(l, delta):
		_drop_live(l)
		_finish(l)

## Pela identidade: dois estados com os mesmos valores contam como iguais em Array.erase().
func _drop_live(l: Dictionary) -> void:
	for i in _live.size():
		if is_same(_live[i], l):
			_live.remove_at(i)
			return

## Registra uma magia que dura: fn(estado, delta) devolve verdadeiro quando acabou.
func _run(state: Dictionary, fn: Callable, end := Callable()) -> void:
	state.t = 0.0
	state.fn = fn
	if end.is_valid(): state.end = end
	_live.append(state)

func _dmg(a: AttackData) -> int: return roundi(a.damage * player.weapon.damage_mult)

# --- magias --------------------------------------------------------------------------
func _release(a: AttackData) -> void:
	var from := player.visual.focus_point(player.weapon.id)
	combat.last_attack = a.id                # outra magia em curso pode ter acertado alguem durante o gesto
	combat.spell_cast.emit(a.spell, {"at": _target_at, "from": from, "a": a})
	match a.spell:
		# cajado: lua
		&"lua": _moon_blade(a)
		&"plenilunio": _pillar(a, _target_at)
		&"minguante": _nova(a)
		&"colunas": _columns(a)
		&"orbita": _orbit(a)
		&"vitrais": _glass_rain(a, _target_at)
		&"eclipse": _eclipse(a, from)
		# anel: sangue
		&"agulhas": _needles(a, from)
		&"chicote": _whip(a)
		&"espinhal": _thorn_line(a)
		&"rosa": _nova(a)
		&"empalar": _impale(a, _target_at)
		&"valsa": _waltz(a)
		&"correntes": _chains(a, _target_at)
		&"lanca": _lance(a, from)
		# manopla: tempestade
		&"garra": _claw(a)
		&"palma": _palm(a)
		&"trovao": _nova(a)
		&"investida": _palm(a)
		&"raio": _sky_bolt(a, _target_at)
		&"passo": _thunder_step(a)
		&"gaiola": _cage(a)
		&"abismo": _abyss(a, _target_at)

func _aim_dir(from: Vector3) -> Vector3:
	var to := (_target.center() if _target and _target.alive else _target_at + Vector3(0, 1.1, 0)) - from
	if to.length() < 1.2: return player.forward()
	return to.normalized()

## Crescente de luar: atravessa os alvos, um acerto em cada.
func _moon_blade(a: AttackData) -> void:
	var dir := _aim_dir(player.chest())
	dir.y *= 0.4
	dir = dir.normalized()
	var st := {"p": player.chest() + dir * 0.9, "hit": [], "fx": MageArt.moon_blade(player.chest() + dir * 0.9, dir, a.crescent_tilt)}
	_run(st, func(s: Dictionary, delta: float) -> bool:
		s.p += dir * 21.0 * delta
		MageArt.move_blade(s.fx, s.p, s.t)
		for t in combat.targets():
			if t in s.hit or (s.p as Vector3).distance_to(t.center()) > a.radius + t.radius: continue
			s.hit.append(t)
			combat.last_attack = a.id
			combat.apply_hit(t, _dmg(a), a.kind, a.lift, t.hit_point(s.p), dir)
		return s.t * 21.0 > a.reach or _blocked(s.p, dir), func() -> void: SpellFx.release(st.fx, 0.12))

func _blocked(p: Vector3, dir: Vector3) -> bool:
	return not player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p - dir * 0.3, p + dir * 0.35, 1)).is_empty()

func _pillar(a: AttackData, at: Vector3) -> void:
	MageArt.moon_pillar(at, a.radius)
	combat.blast(at, a.radius, _dmg(a), a.kind, a.lift)

## Explosao em volta do mago (iniciadores e o trovao da manopla).
func _nova(a: AttackData) -> void:
	MageArt.nova(player, a)
	combat.blast(player.global_position, a.radius, _dmg(a), a.kind, a.lift)

## Tres colunas em fila, afastando-se.
func _columns(a: AttackData) -> void:
	var dir := player.forward()
	var base := player.global_position
	var first := clampf((_target_at - base).length() - 2.4, 2.2, 6.0)
	var st := {"n": 0, "hit": []}
	_run(st, func(s: Dictionary, _d: float) -> bool:
		while s.n < a.count and s.t >= s.n * 0.13:
			var at := _ground(base + dir * (first + 2.5 * s.n))
			MageArt.moon_pillar(at, a.radius, 0.8)
			s.hit.append_array(combat.blast(at, a.radius, _dmg(a), a.kind, a.lift, s.hit))
			s.n += 1
		return s.n >= a.count)

## Luas que giram em volta do mago: ferem quem chega perto e seguram parte dos golpes.
func _orbit(a: AttackData) -> void:
	var st := {"cd": {}, "fx": MageArt.orbit(player, a.count), "guard": MOON_GUARD}
	_run(st, func(s: Dictionary, delta: float) -> bool:
		var pts: Array = MageArt.move_orbit(s.fx, player, a.radius, s.t)
		for k: Target in (s.cd as Dictionary).keys(): s.cd[k] -= delta
		for t in combat.targets():
			if float(s.cd.get(t, 0.0)) > 0.0: continue
			for p: Vector3 in pts:
				if p.distance_to(t.center()) < 0.75 + t.radius:
					s.cd[t] = 0.42
					combat.last_attack = a.id
					combat.apply_hit(t, _dmg(a), a.kind, a.lift, t.hit_point(p), (t.global_position - player.global_position).normalized())
					break
		return s.t > 5.0, func() -> void: MageArt.end_orbit(st.fx))

## Chuva de cacos de vitral sobre uma area.
func _glass_rain(a: AttackData, at: Vector3) -> void:
	MageArt.rain_mark(at, a.radius)
	var st := {"n": 0, "fall": []}
	_run(st, func(s: Dictionary, delta: float) -> bool:
		while s.n < a.count and s.t >= 0.18 + s.n * 0.105:
			var q := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * a.radius * 0.85
			var g := _ground(at + Vector3(q.x, 0, q.y))
			for t in combat.targets():        # metade dos cacos procura alguem dentro da area
				if s.n % 2 == 0 and t.global_position.distance_to(at) < a.radius + 0.6 and randf() < 0.55:
					g = t.global_position
					break
			s.fall.append({"at": g, "t": 0.26, "fx": MageArt.shard_fall()})
			s.n += 1
		for i in range((s.fall as Array).size() - 1, -1, -1):
			var f: Dictionary = s.fall[i]
			f.t -= delta
			MageArt.move_shard(f.fx, f.at, f.t / 0.26)
			if f.t > 0.0: continue
			MageArt.shard_hit(f.fx, f.at)
			Sfx.play(&"glass_hit", f.at)
			combat.last_attack = a.id
			combat.blast(f.at, 1.45, _dmg(a), a.kind, a.lift)
			s.fall.remove_at(i)
		return s.n >= a.count and (s.fall as Array).is_empty())

## Sol negro: voa ate' o alvo, puxa tudo para dentro e desaba.
func _eclipse(a: AttackData, from: Vector3) -> void:
	var at := _target_at                     # copia: o proximo feitico muda a mira, mas nao este sol
	var goal := at + Vector3(0, 1.6, 0)
	var st := {"p": from, "tick": 0.0, "phase": 0, "fx": MageArt.eclipse_open(from)}
	_run(st, func(s: Dictionary, delta: float) -> bool:
		if s.phase == 0:
			s.p = (s.p as Vector3).move_toward(goal, 17.0 * delta)
			MageArt.move_eclipse(s.fx, s.p, 0.35, s.t)
			if (s.p as Vector3).distance_to(goal) < 0.05:
				s.phase = 1
				s.t = 0.0
				MageArt.eclipse_hold(s.fx, at, a.radius)
				Sfx.play(&"eclipse_pull", goal)
			return s.t > 2.0
		MageArt.move_eclipse(s.fx, goal, 1.0, s.t)
		s.tick -= delta
		for t in combat.targets():
			if Vector2(t.global_position.x - goal.x, t.global_position.z - goal.z).length() < a.radius + t.radius: t.pull(at, 9.0, delta)
		if s.tick <= 0.0:
			s.tick = 0.26
			combat.last_attack = a.id
			combat.blast(at, a.radius * 0.72, roundi(_dmg(a) * 0.13), &"tick", 0.0, [], false)
		if s.t < 1.5: return false
		MageArt.eclipse_burst(goal, at, a.radius)
		Sfx.play(&"eclipse_burst", goal)
		combat.last_attack = a.id
		combat.blast(at, a.radius * 0.80, _dmg(a), a.kind, a.lift)
		return true, func() -> void: SpellFx.release(st.fx))

## Leque de agulhas que perseguem de leve.
func _needles(a: AttackData, from: Vector3) -> void:
	var dir := _aim_dir(from)
	for i in a.count:
		var spread := (i - (a.count - 1) * 0.5) * 0.13
		_needle(a, from, dir.rotated(Vector3.UP, spread) + Vector3(0, 0.05 * absf(spread), 0), _dmg(a))

func _needle(a: AttackData, from: Vector3, dir: Vector3, damage: int) -> void:
	var goal := _target
	var st := {"p": from, "v": dir.normalized() * 27.0, "fx": MageArt.needle(from, dir)}
	_run(st, func(s: Dictionary, delta: float) -> bool:
		if goal and goal.alive: s.v = (s.v as Vector3).lerp((goal.center() - (s.p as Vector3)).normalized() * 27.0, 1.0 - exp(-7.0 * delta)).normalized() * 27.0
		var was: Vector3 = s.p
		s.p += s.v * delta
		MageArt.move_needle(s.fx, s.p, s.v)
		for t in combat.targets():
			var c := t.center()
			if Geometry3D.get_closest_point_to_segment(c, was, s.p).distance_to(c) > t.radius + 0.22: continue
			combat.last_attack = a.id
			combat.apply_hit(t, damage, a.kind, 2.2 if t.height > 0.2 else a.lift, t.hit_point(was), (s.v as Vector3).normalized())
			return true
		return s.t * 27.0 > a.reach + 3.0 or _blocked(s.p, (s.v as Vector3).normalized()), func() -> void: SpellFx.release(st.fx, 0.08))

## Chicote de sangue: varre um arco largo.
func _whip(a: AttackData) -> void:
	MageArt.whip(player, a)
	combat.melee(a.radius, a.arc_cos, _dmg(a), a.kind, a.lift)

## Uma fileira de espinhos rasga o chao a' frente.
func _thorn_line(a: AttackData) -> void:
	var dir := player.forward()
	var base := player.global_position
	MageArt.thorn_line(base + dir * 1.2, dir, a.reach)
	var st := {"hit": []}
	_run(st, func(s: Dictionary, _d: float) -> bool:
		var front := minf(s.t / 0.30, 1.0) * a.reach
		for t in combat.targets():
			if t in s.hit: continue
			var to := t.global_position - base
			to.y = 0.0
			var along := to.dot(dir)
			if along < 0.4 or along > front + 1.2 + t.radius or absf(to.dot(dir.cross(Vector3.UP))) > a.radius + t.radius: continue
			s.hit.append(t)
			combat.last_attack = a.id
			combat.apply_hit(t, _dmg(a), a.kind, a.lift, t.hit_point(t.global_position), Vector3.UP * 0.6 + dir * 0.6)
		return s.t > 0.42)

func _impale(a: AttackData, at: Vector3) -> void:
	MageArt.impale(at, a.radius)
	var st := {"done": false}
	_run(st, func(s: Dictionary, _d: float) -> bool:
		if s.t < 0.10: return false
		combat.last_attack = a.id
		combat.blast(at, a.radius, _dmg(a), a.kind, a.lift)
		return true)

## Roda de laminas de sangue: abre e volta, dois acertos por alvo.
func _waltz(a: AttackData) -> void:
	var st := {"a": [], "b": [], "fx": MageArt.waltz(player)}
	_run(st, func(s: Dictionary, _d: float) -> bool:
		var out: bool = s.t < 0.34
		var r := a.radius * (sin(minf(s.t / 0.34, 1.0) * PI * 0.5) if out else cos((s.t - 0.34) / 0.40 * PI * 0.5))
		MageArt.move_waltz(s.fx, player, maxf(r, 0.6), s.t)
		var seen: Array = s.a if out else s.b
		for t in combat.targets():
			if t in seen: continue
			var to := t.global_position - player.global_position
			if absf(Vector2(to.x, to.z).length() - r) > 0.8 + t.radius: continue
			seen.append(t)
			combat.last_attack = a.id
			combat.apply_hit(t, _dmg(a), a.kind, a.lift, t.hit_point(player.chest()), to.normalized() * (1.0 if out else -0.6))
			player.heal(2.0)
		return s.t > 0.74, func() -> void: MageArt.end_waltz(st.fx))

## Correntes brotam do chao, prendem e drenam.
func _chains(a: AttackData, at: Vector3) -> void:
	var held: Array = []
	for t in combat.targets():
		if held.size() >= a.count: break
		if t.global_position.distance_to(at) <= a.radius + t.radius:
			held.append({"t": t, "fx": MageArt.chain(t)})
			t.bind(2.4)
	MageArt.chain_field(at, a.radius)
	var st := {"tick": 0.1}
	_run(st, func(s: Dictionary, delta: float) -> bool:
		s.tick -= delta
		for i in range(held.size() - 1, -1, -1):
			var h: Dictionary = held[i]
			if (h.t as Target).alive: MageArt.move_chain(h.fx, h.t, s.t)
			else:                                  # morreu preso: a corrente se solta
				MageArt.end_chain(h.fx)
				held.remove_at(i)
		if s.tick <= 0.0:
			s.tick = 0.4
			combat.last_attack = a.id
			for h: Dictionary in held:
				if (h.t as Target).alive: combat.apply_hit(h.t, _dmg(a), a.kind, 0.0, (h.t as Target).center(), Vector3.UP * 0.2)
		return s.t > 2.45, func() -> void:
			for h: Dictionary in held: MageArt.end_chain(h.fx))

## Lanca escarlate: fura a fila inteira e explode no fim.
func _lance(a: AttackData, from: Vector3) -> void:
	var dir := _aim_dir(from)
	dir.y *= 0.5
	dir = dir.normalized()
	var st := {"p": from + dir * 0.8, "hit": [], "fx": MageArt.lance(from + dir * 0.8, dir)}
	_run(st, func(s: Dictionary, delta: float) -> bool:
		s.p += dir * 32.0 * delta
		MageArt.move_lance(s.fx, s.p, dir, s.t)
		for t in combat.targets():
			if t in s.hit: continue
			var to := t.center() - (s.p as Vector3)
			if absf(to.dot(dir)) > 1.4 + t.radius or (to - dir * to.dot(dir)).length() > 0.75 + t.radius: continue
			s.hit.append(t)
			combat.last_attack = a.id
			combat.apply_hit(t, _dmg(a), a.kind, a.lift, t.hit_point(s.p), dir)
		if s.t * 32.0 < a.reach and not _blocked(s.p, dir) and (s.p as Vector3).y > 0.1: return false
		MageArt.lance_burst(s.p)
		Sfx.play(&"blood_burst", s.p)
		combat.last_attack = a.id
		combat.blast(_ground(s.p), a.radius, roundi(_dmg(a) * 0.5), &"heavy", 4.0)
		return true, func() -> void: SpellFx.release(st.fx))

## Garras de raio de perto; a descarga salta para mais um.
func _claw(a: AttackData) -> void:
	MageArt.claw(player, a)
	var got: Array[Target] = []
	var fwd := player.forward()
	for t in combat.targets():
		var to := t.global_position - player.global_position
		to.y = 0.0
		if to.length() > a.radius + t.radius or (to.length() > 0.8 and to.normalized().dot(fwd) < a.arc_cos): continue
		combat.apply_hit(t, _dmg(a), a.kind, a.lift, t.hit_point(player.chest()), to.normalized())
		got.append(t)
	if not got.is_empty(): _leap(got[-1], got, 1, roundi(_dmg(a) * 0.5), 5.0)

## A descarga salta de alvo em alvo, cada salto mais fraco.
func _leap(from: Target, skip: Array, jumps: int, damage: int, reach: float) -> void:
	var last := from
	for i in jumps:
		var best: Target = null
		var bd := reach
		for t in combat.targets():
			if t in skip: continue
			var d := t.global_position.distance_to(last.global_position) - t.radius
			if d < bd:
				bd = d
				best = t
		if best == null: return
		SpellFx.bolt(last.center(), best.center(), SpellFx.STORM, 0.07, 0.16)
		combat.apply_hit(best, damage, &"tick", 0.0, best.hit_point(last.center()), (best.global_position - last.global_position).normalized())
		skip.append(best)
		last = best

func _palm(a: AttackData) -> void:
	MageArt.palm(player, a)
	combat.melee(a.radius, a.arc_cos, _dmg(a), a.kind, a.lift)

func _sky_bolt(a: AttackData, at: Vector3) -> void:
	MageArt.sky_bolt(at, a.radius)
	combat.blast(at, a.radius, _dmg(a), a.kind, a.lift)

## Passo do Trovao: some e reaparece adiante; o caminho estoura logo depois.
func _thunder_step(a: AttackData) -> void:
	var dir := player.input_direction()
	if dir.length_squared() < 0.01: dir = player.camera.flat_forward()
	dir = dir.normalized()
	var from := player.global_position
	var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, 0.7, 0), from + Vector3(0, 0.7, 0) + dir * (a.reach + 0.5), 1)
	var r := player.get_world_3d().direct_space_state.intersect_ray(q)
	var far := a.reach if r.is_empty() else maxf(0.0, from.distance_to(Vector3(r.position.x, from.y, r.position.z)) - 0.6)
	var to := _ground(from + dir * far)
	Fx.afterimage(player, SpellFx.STORM, 0.5)
	player.invulnerable = maxf(player.invulnerable, 0.45)
	player.global_position = to + Vector3(0, 0.02, 0)
	player.reset_physics_interpolation()
	player.face(atan2(-dir.x, -dir.z))
	Fx.afterimage(player, SpellFx.STORM, 0.35)
	MageArt.thunder_step(from, to)
	for t in combat.targets():
		var c := Geometry3D.get_closest_point_to_segment(t.global_position, from, to)
		if Vector2(c.x - t.global_position.x, c.z - t.global_position.z).length() < a.radius + t.radius: combat.apply_hit(t, _dmg(a), a.kind, a.lift, t.hit_point(from), dir)
	_run({}, func(s: Dictionary, _d: float) -> bool:
		if s.t < 0.42: return false
		combat.last_attack = a.id
		var hit: Array = []
		for i in 3:
			var p := from.lerp(to, (i + 0.5) / 3.0)
			MageArt.static_burst(p)
			hit.append_array(combat.blast(p, 1.7, roundi(_dmg(a) * 0.65), &"heavy", 3.2, hit))
		Sfx.play(&"thunder_near", from.lerp(to, 0.5), -3.0)
		return true)

## Gaiola: uma cupula de raios em volta do ponto onde foi armada.
func _cage(a: AttackData) -> void:
	var at := _ground(player.global_position)
	var st := {"tick": 0.05, "fx": MageArt.cage(at, a.radius)}
	_run(st, func(s: Dictionary, delta: float) -> bool:
		s.tick -= delta
		MageArt.move_cage(s.fx, at, a.radius, s.t)
		if s.tick <= 0.0:
			s.tick = 0.38
			combat.last_attack = a.id
			for t in combat.blast(at, a.radius, _dmg(a), a.kind, a.lift, [], false): MageArt.cage_strike(at, a.radius, t.center())
			Sfx.play(&"arc", at + Vector3(0, 1, 0))
		return s.t > 3.2, func() -> void: MageArt.end_cage(st.fx))

## Mao do Abismo: brota sob o alvo, junta os inimigos e se fecha.
func _abyss(a: AttackData, at: Vector3) -> void:
	var st := {"fx": MageArt.abyss(at, a.radius, player.yaw), "crushed": false}
	_run(st, func(s: Dictionary, delta: float) -> bool:
		MageArt.move_abyss(s.fx, at, s.t)
		if s.t < 0.62:
			for t in combat.targets():
				if Vector2(t.global_position.x - at.x, t.global_position.z - at.z).length() < a.radius + t.radius + 0.6: t.pull(at, 8.0, delta)
			return false
		if not s.crushed:
			s.crushed = true
			MageArt.abyss_crush(at, a.radius)
			Sfx.play(&"abyss_crush", at)
			combat.last_attack = a.id
			combat.blast(at, a.radius, _dmg(a), a.kind, a.lift)
		return s.t > 1.35, func() -> void: SpellFx.release(st.fx))

# --- canalizar (botao secundario) ------------------------------------------------------
func _channel(delta: float) -> void:
	var a := player.weapon.channel
	if not channeling:
		channeling = true
		_tick = 0.10
		_hold_t = 0.0
		draw_weapon(true)
		_beam = MageArt.channel_start(a)
		combat.spell_cast.emit(a.spell, {"at": player.chest(), "from": player.chest(), "a": a})
	_sheathe = 2.5
	_hold_t += delta
	player.face(player.camera.yaw)
	var r := combat.aim_ray(a.reach + 5.0, AIM_ASSIST)
	_target = r.target
	_aim_point = r.point if (r.origin as Vector3).distance_to(r.point) > 3.0 else r.origin + r.dir * 6.0
	_tick -= delta
	if _tick > 0.0: return
	_tick = a.duration
	combat.last_attack = a.id
	match a.spell:
		&"luar": _moon_ray(a)
		&"agulha": _needle(a, player.visual.focus_point(&"ring"), _aim_point - player.visual.focus_point(&"ring"), _dmg(a))
		&"arco":
			var t := _arc_target(a)
			if t:
				combat.apply_hit(t, _dmg(a), a.kind, 1.4 if t.height > 0.2 else 0.0, t.hit_point(player.chest()), player.forward())
				_leap(t, [t], a.count, roundi(_dmg(a) * 0.6), 5.0)
	Sfx.play({&"luar": &"moon_ray", &"agulha": &"needle", &"arco": &"arc"}[a.spell], player.chest())

func _stop_channel() -> void:
	if not channeling: return
	channeling = false
	MageArt.channel_stop(_beam)
	_beam = {}

## O raio de luar atravessa todos na linha; cada alvo seguinte recebe menos.
func _moon_ray(a: AttackData) -> void:
	var from := player.chest()
	var dir := (_aim_point - from).normalized()
	var far := minf(from.distance_to(_aim_point) + 0.6, a.reach) if _target == null else a.reach
	var line: Array = []
	for t in combat.targets():
		var c := t.center()
		var along := (c - from).dot(dir)
		if along < 0.0 or along > far or (c - from - dir * along).length() > a.radius + t.radius: continue
		line.append([along, t])
	line.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var k := 1.0
	for l: Array in line:
		var t: Target = l[1]
		combat.apply_hit(t, maxi(1, roundi(_dmg(a) * k)), a.kind, 1.2 if t.height > 0.2 else 0.0, t.surface_point(from, dir), dir)
		k *= 0.75
		if k < 0.35: break

func _arc_target(a: AttackData) -> Target:
	if _target and _target.global_position.distance_to(player.global_position) < a.reach: return _target
	var best: Target = null
	var score := -INF
	for t in combat.targets():
		var to := t.global_position - player.global_position
		to.y = 0.0
		if to.length() > a.reach + t.radius: continue
		var c := to.normalized().dot(player.forward())
		if c < 0.72: continue
		if c - to.length() * 0.05 > score:
			score = c - to.length() * 0.05
			best = t
	return best

# --- pose e brilho -----------------------------------------------------------------------
func update_visual(delta: float) -> void:
	var v := player.visual
	var rig := v.rig
	var w := player.weapon
	_aim_w = move_toward(_aim_w, 1.0 if channeling else 0.0, delta * (11.0 if channeling else 6.0))
	rig.aim_point = _aim_point
	rig.aim_weight[0] = _aim_w if w.id == &"ring" else 0.0
	rig.aim_weight[1] = _aim_w if w.id == &"glove" else 0.0
	var beat := absf(sin(_hold_t * 26.0)) if channeling else 0.0
	rig.recoil[0] = beat * 0.30 if w.id == &"ring" else 0.0
	rig.recoil[1] = 0.0
	var staff := w.id == &"staff"
	var in_hand := staff and ((weapon_out or special_active) if not player.showcase else player.showcase_armed)
	_dissolve_hand = move_toward(_dissolve_hand, 0.0 if in_hand else 1.0, delta / 0.13)
	_dissolve_back = move_toward(_dissolve_back, 1.0 if in_hand else 0.0, delta / 0.20)
	v.hand_staff.visible = _dissolve_hand < 0.99
	v.back_staff.visible = _dissolve_back < 0.99
	v.hand_staff.set_instance_shader_parameter(&"dissolve", _dissolve_hand)
	v.back_staff.set_instance_shader_parameter(&"dissolve", _dissolve_back)
	_glow = lerpf(_glow, 1.0 if player.animator.attacking() or channeling or special_active else (0.35 if weapon_out or player.showcase_armed else 0.10), 1.0 - exp(-9.0 * delta))
	v.hand_staff.set_instance_shader_parameter(&"charge", _glow)
	v.back_staff.set_instance_shader_parameter(&"charge", 0.06)
	v.ring.set_instance_shader_parameter(&"charge", _glow if w.id == &"ring" else 0.05)
	v.glove.set_instance_shader_parameter(&"charge", _glow if w.id == &"glove" else 0.05)
	# cajado: canalizando, aponta para a frente com as duas maos; parado, fica em guarda
	var hitting := player.animator.attacking()
	var still := Vector2(player.velocity.x, player.velocity.z).length() < 1.0 and player.is_on_floor()
	var point := staff and channeling
	var guard := in_hand and not hitting and not player.animator.reacting() and not special_active and (point or (still and player.state == Player.State.GROUND))
	if point:
		rig.guard_hand = Vector3(-0.20, 0.02, 0.30)
		rig.guard_blade = Vector3(0.05, 0.30, 1.0)
		rig.guard_twist = 0.35
	else:
		rig.guard_hand = w.guard_hand
		rig.guard_blade = w.guard_blade
		rig.guard_twist = w.guard_twist
	rig.guard_edge = Vector3.RIGHT if point else w.guard_edge
	rig.guard_weight = move_toward(rig.guard_weight, 1.0 if guard and staff else 0.0, delta * (7.0 if guard else 14.0))
	rig.grip_offset = -0.42 if point else w.left_grip
	rig.grip_weight = move_toward(rig.grip_weight, 1.0 if in_hand and (point or (hitting and w.two_handed)) else 0.0, delta * 10.0)
	if channeling: MageArt.channel_move(_beam, player, _aim_point, _target, _hold_t)
