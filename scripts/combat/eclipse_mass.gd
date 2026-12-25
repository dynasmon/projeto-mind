class_name EclipseMass
extends Node3D
## Especial do Mago. Ele levita, um selo de catedral cobre a praca e o sol se apaga: pinaculos rasgam o chao em tres aneis,
## o sol negro arrasta todos para o centro e desaba numa coluna de luz. A cor segue o foco em uso.

const REACH := 13.0
const RINGS := [[4.4, 8, 0.85], [7.8, 12, 1.20], [11.2, 16, 1.55]]      ## raio, pinaculos, instante
const RING_DAMAGE := 60
const PULL_FROM := 1.95
const PULL_TICK := 8
const FALL := 3.45
const FINAL_DAMAGE := 165
const END := 4.35
const HEIGHT := 2.3

var kit: Mage
var _t := 0.0
var _home := Vector3.ZERO
var _ring := 0
var _hit := {}
var _tick := 0.0
var _fell := false
var _sun: FxHandle
var _seal: FxHandle
var _spires: FxHandle
var _suck: FxHandle
var _bells := 0
var _color := Color.WHITE

func _ready() -> void: set_physics_process(false)

func start() -> void:
	var p := kit.player
	kit.special_active = true
	kit.draw_weapon(true)
	p.ghost = true
	p.velocity = Vector3.ZERO
	p.attack_timer = 0.0
	_home = kit._ground(p.global_position)
	_color = p.weapon.color
	_t = 0.0
	_ring = 0
	_hit.clear()
	_tick = 0.0
	_fell = false
	_bells = 0
	p.animator.one_shot(&"levitate_in", 0.12, 1.5, 0.0, 1.9)
	kit.combat.special_started.emit(&"eclipse")
	_seal = SpellFx._play("sigil", 1.0, func(h: FxHandle, k: float) -> void:
		h.node.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * REACH), _home)
		SpellFx.put(h, &"tint", Color(_color, 0.34))
		SpellFx.put(h, &"style", 3.0)
		SpellFx.put(h, &"open", clampf(_t / 0.8, 0.02, 1.0))
		SpellFx.put(h, &"turn", _t * 0.35)
		SpellFx.put(h, &"life", SpellFx._fade(h, k)), true)
	_sun = SpellFx._play("eclipse", 1.0, Callable(), true)
	SpellFx.put(_sun, &"tint", Color(_color, 0.30))
	SpellFx.put(_sun, &"hole", 0.30)
	_sun.parts = [SpellFx.lamp(_home + Vector3(0, 8, 0), _color, 0.0, 26.0)]
	_spires = SpellFx._play("spire", 1.0, Callable(), true)
	_spires.node.global_transform = Transform3D(Basis.IDENTITY, _home)
	MageArt._all(_spires, &"tint", _color)
	MageArt._all(_spires, &"grow", 0.0)
	MageArt._all(_spires, &"life", 1.0)
	_place_spires()
	SpellFx.shock(_home, 7.0, 0.6, _color, 1.4)
	SpellFx.burst("feather", p.chest(), Vector3.UP, Color(0.02, 0.02, 0.03), 1.0, 0.8)
	set_physics_process(true)

## Os aneis brotam em sequencia: o atraso de cada pinaculo vai no proprio dado da copia.
func _place_spires() -> void:
	var mats := []
	var custom := []
	for i in RINGS.size():
		var r: Array = RINGS[i]
		for j in int(r[1]):
			var a := TAU * (j + 0.5 * (i % 2)) / int(r[1])
			var out := Vector3(cos(a), 0, sin(a))
			var up := (Vector3.UP + out * 0.10 * (i - 0.4)).normalized()
			var x := up.cross(out).normalized()
			mats.append(Transform3D(Basis(x, up, x.cross(up)).scaled_local(Vector3.ONE * randf_range(0.62, 0.80) * (1.0 + 0.12 * i)), out * float(r[0])))
			custom.append(Color((float(r[2]) - 0.80) / 1.6 + randf() * 0.03, randf(), 0, 0))
	MageArt._patch(_spires, mats, custom)

func _physics_process(delta: float) -> void:
	var p := kit.player
	_t += delta
	var out := smoothstep(FALL + 0.15, END, _t)
	Game.noir = minf(_t / 0.35, 1.0) * 0.85 * (1.0 - out)
	Game.enemy_time = lerpf(1.0, 0.30, minf(_t / 0.3, 1.0)) if _t < FALL else 1.0
	Game.main.world.eclipse = minf(_t / 0.7, 1.0) * (1.0 - out)
	p.camera.cine = smoothstep(0.0, 0.7, _t) * (1.0 - out)
	var up := HEIGHT * (1.0 - pow(1.0 - minf(_t / 0.7, 1.0), 3.0)) * (1.0 - smoothstep(FALL + 0.1, END - 0.1, _t))
	p.global_position = _home + Vector3(0, up + 0.08 * sin(_t * 2.6), 0)
	if _t > 1.2 and p.animator.current != &"levitate" and _t < FALL: p.animator.one_shot(&"levitate", 0.3, 1.0, 0.0, 1.9, 10.0)
	while _bells < 3 and _t > 0.25 + _bells * 0.95:
		_bells += 1
		Sfx.play(&"bell")
	# o sol negro nasce no alto e cresce
	var g := 1.0 - pow(1.0 - minf(_t / 1.1, 1.0), 3.0)
	var sun := _home + Vector3(0, lerpf(6.0, 10.5, g), 0)
	if not _fell:
		var s := 8.5 * g * (1.0 + 0.02 * sin(_t * 17.0)) * (1.0 - 0.55 * smoothstep(FALL - 0.35, FALL, _t))
		_sun.node.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * maxf(s, 0.05)), sun)
		SpellFx.put(_sun, &"life", g)
		SpellFx.put(_sun, &"bend_", 1.0)
		_sun.parts[0].node.global_position = sun - Vector3(0, 1.5, 0)
		(_sun.parts[0].node as OmniLight3D).light_energy = 1.7 * g
	MageArt._all(_spires, &"grow", clampf((_t - 0.80) / 1.6, 0.0, 1.0))
	while _ring < RINGS.size() and _t >= float(RINGS[_ring][2]):
		_erupt(RINGS[_ring])
		_ring += 1
	if _t >= PULL_FROM and _t < FALL: _drag(delta)
	if not _fell and _t >= FALL: _collapse()
	if _t >= END: _finish()

func _erupt(r: Array) -> void:
	var p := kit.player
	Sfx.play(&"spires", _home, 0.0, 1.08 - 0.08 * _ring)
	p.camera.add_trauma(0.32)
	SpellFx.shock(_home, float(r[0]) * 1.25, 0.45, _color, 1.3)
	for j in 4:
		var a := TAU * (j + randf()) / 4.0
		var at := _home + Vector3(cos(a), 0, sin(a)) * float(r[0])
		SpellFx.burst("debris", at, Vector3.UP, Color(0.12, 0.12, 0.14), 0.9, 1.0)
		if j < 2: SpellFx.mark(at, 2.2, _color, 0, 3.0)
	kit.combat.last_attack = &"missa"
	for t in kit.combat.targets():
		if _hit.has(t): continue
		var d := Vector2(t.global_position.x - _home.x, t.global_position.z - _home.z).length()
		if d > float(r[0]) + 2.0: continue
		_hit[t] = true
		kit.combat.apply_hit(t, RING_DAMAGE, &"heavy", 5.0, t.center(), Vector3.UP * 0.5 + (t.global_position - _home).normalized() * 0.4)

func _drag(delta: float) -> void:
	if _suck == null:
		_suck = SpellFx.stream("suck", _home + Vector3(0, 6.5, 0), _color, 1.0, 5.0)
		Sfx.play(&"eclipse_pull", _home + Vector3(0, 4, 0), 3.0)
	_tick -= delta
	for t in kit.combat.targets():
		if t.global_position.distance_to(_home) < REACH + 2.0: t.pull(_home, 13.0, delta)
	if _tick > 0.0: return
	_tick = 0.21
	kit.combat.last_attack = &"missa"
	for t in kit.combat.targets():
		if t.global_position.distance_to(_home) < REACH: kit.combat.apply_hit(t, PULL_TICK, &"tick", 1.4, t.center(), Vector3.UP)

func _collapse() -> void:
	_fell = true
	var p := kit.player
	Sfx.play(&"eclipse_final")
	Game.shatter = 0.8
	p.camera.add_trauma(1.0)
	Settings.vibrate(1.0, 1.0, 0.6)
	SpellFx.release(_sun)
	SpellFx.release(_suck)
	_suck = null
	SpellFx.pillar(_home, 4.6, 26.0, Color(_color, 0.75), 0.85, 0.9, -2.6, 0.05)
	SpellFx.shock(_home, REACH * 1.5, 0.8, _color, 2.6)
	SpellFx.shock(_home + Vector3(0, 3, 0), REACH * 0.8, 0.6, _color, 1.6, false)
	SpellFx.mark(_home, REACH * 0.7, _color, 0, 4.0)
	SpellFx.flare(_home + Vector3(0, 3, 0), Color.WHITE, 8.0, 0.18)
	SpellFx.light(_home + Vector3(0, 5, 0), _color.lerp(Color.WHITE, 0.4), 8.0, 30.0, 0.6)
	for i in 4:
		var a := TAU * i / 4.0
		var at := _home + Vector3(cos(a) * 4.0, 2.5, sin(a) * 4.0)
		SpellFx.burst("glass", at, Vector3.UP, _color, 1.0, 1.2)
		SpellFx.burst("mote", at, Vector3.UP, _color, 1.0, 2.0)
	SpellFx.burst("raven", _home + Vector3(0, 3, 0), Vector3.UP, _color, 1.0, 1.5)
	SpellFx.burst("feather", _home + Vector3(0, 4, 0), Vector3.UP, Color(0.02, 0.02, 0.03), 1.0, 2.0)
	kit.combat.last_attack = &"missa_final"
	for t in kit.combat.targets():
		if t.global_position.distance_to(_home) < REACH + 1.0: kit.combat.apply_hit(t, FINAL_DAMAGE, &"heavy", 6.5, t.center(), (t.global_position - _home).normalized())
	SpellFx.release(_seal, 0.8)
	var sp := _spires
	sp.fn = func(h: FxHandle, k: float) -> void: MageArt._all(h, &"life", 1.0 - k)
	SpellFx.release(sp, 0.75)

func _finish() -> void:
	set_physics_process(false)
	Game.noir = 0.0
	Game.enemy_time = 1.0
	Game.main.world.eclipse = 0.0
	var p := kit.player
	p.camera.cine = 0.0
	p.global_position = _home + Vector3(0, 0.02, 0)
	p.velocity = Vector3.ZERO
	p.ghost = false
	p.invulnerable = 0.6
	p.animator.cancel()
	kit.special_active = false
	kit.combat.special_ended.emit(&"eclipse")

func abort() -> void:
	if not kit.special_active: return
	for h: FxHandle in [_sun, _seal, _spires, _suck]: SpellFx.release(h)
	_suck = null
	_finish()
