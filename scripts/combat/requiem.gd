class_name Requiem
extends Node3D
## Especial do Guerreiro. O mundo fica preto e branco, so' o sangue tem cor: o heroi some, corta a praca inteira
## em riscos de luz, reaparece ajoelhado e guarda a espada. No estalo da bainha, todos os cortes se abrem.

const REACH := 16.0
const SLASHES := 18
const SLASH_DAMAGE := 13
const FINAL_DAMAGE := 120
const VANISH := 0.42
const CUTS_END := 1.85
const CLICK := 2.62
const END := 3.30
const RED := Color("ff1530")

var kit: Warrior
var _t := 0.0
var _n := 0
var _home := Vector3.ZERO
var _lines: Array[FxHandle] = []
var _marked: Array[Target] = []
var _clicked := false
var _back := false
var _sheathed := false

func _ready() -> void: set_physics_process(false)

func start() -> void:
	var p := kit.player
	kit.special_active = true
	kit._cancel()
	kit.draw_weapon(true)
	p.ghost = true
	p.velocity = Vector3.ZERO
	p.attack_timer = 0.0
	p.face(p.camera.yaw)
	p.rotation.y = p.yaw
	p.animator.one_shot(&"sword_dash_rm", 0.08, 0.35, 0.02, 0.17, 10.0)
	_home = p.global_position
	_t = 0.0
	_n = 0
	_clicked = false
	_back = false
	_sheathed = false
	_lines.clear()
	_marked.clear()
	set_physics_process(true)
	kit.combat.special_started.emit(&"requiem")
	SpellFx.put(SpellFx.shock(p.chest(), 5.0, 0.5, RED, 2.0, false), &"pure", 1.0)
	SpellFx.put(SpellFx.sigil(_home, 3.2, RED, 1, 3.2, 0.35, 0.7), &"pure", 1.0)

func _physics_process(delta: float) -> void:
	var p := kit.player
	_t += delta
	Game.noir = minf(_t / 0.16, 1.0) if _t < CLICK else maxf(0.0, 1.0 - (_t - CLICK) / 0.55)
	Game.enemy_time = maxf(0.0, 1.0 - _t / 0.12) if _t < CLICK else 1.0
	p.camera.cine = smoothstep(0.1, 0.8, _t) * (1.0 - smoothstep(CLICK, END, _t))
	if _t >= VANISH and p.visual.visible and not _back:
		p.visual.visible = false
		Fx.phantom(p, p.visual.global_transform, RED, 0.5)
		SpellFx.burst("feather", p.chest(), Vector3.UP, Color(0.02, 0.01, 0.015), 1.0, 0.5)
		Sfx.play(&"requiem_vanish", p.chest())
	# os cortes aceleram
	while _n < SLASHES and _t >= VANISH + (CUTS_END - VANISH) * (1.0 - pow(1.0 - float(_n) / SLASHES, 1.6)): _slash()
	if not _back and _t >= CUTS_END:
		_back = true
		p.global_position = _home
		p.visual.visible = true
		p.animator.one_shot(&"land_three_point", 0.02, 0.62, 0.62, 1.10, 10.0)
		Fx.phantom(p, p.visual.global_transform, RED, 0.4)
	if _back and not _clicked and _t >= CLICK - 0.16: kit.draw_weapon(false)
	if not _sheathed and _t >= CLICK - 0.17:
		_sheathed = true
		Sfx.play(&"requiem_end")
	if not _clicked and _t >= CLICK: _click()
	if _t >= END: _finish()

func _slash() -> void:
	var p := kit.player
	_n += 1
	var alive := kit.combat.targets().filter(func(t: Target) -> bool: return t.global_position.distance_to(_home) < REACH)
	var c := _home + Vector3(randf_range(-7, 7), randf_range(0.8, 2.0), randf_range(-7, 7))
	if not alive.is_empty():
		var t: Target = alive[(_n - 1) % alive.size()]
		c = t.center() + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
	var a := randf() * TAU
	var d := Vector3(cos(a), randf_range(-0.42, 0.42), sin(a)).normalized()
	var l := randf_range(4.5, 7.5)
	var from := c - d * l
	var to := c + d * l
	from.y = maxf(from.y, 0.1)
	to.y = maxf(to.y, 0.1)
	var h := SpellFx._play("bolt", 1.0, Callable(), true)
	SpellFx.put(h, &"p0", from)
	SpellFx.put(h, &"p1", to)
	SpellFx.put(h, &"tint", RED)
	SpellFx.put(h, &"jag", 0.0)
	SpellFx.put(h, &"pure", 1.0)
	SpellFx.put(h, &"seed", randf() * 9.0)
	h.fn = func(x: FxHandle, _k: float) -> void:
		var born := clampf(x.t / 0.10, 0.0, 1.0)
		var blaze := 1.0 if _clicked else 0.0
		SpellFx.put(x, &"width", lerpf(0.09, 0.016, born) + 0.035 * blaze)
		SpellFx.put(x, &"life", (lerpf(1.0, 0.55, born)) if not x.data.has("fading") else 1.0 - x.t / x.dur)
	_lines.append(h)
	# o vulto do heroi atravessa junto com o corte
	var yaw := atan2(d.x, d.z)
	Fx.phantom(p, Transform3D(Basis(Vector3.UP, yaw), Vector3(to.x, 0, to.z)), Color(1, 1, 1), 0.22)
	Sfx.play(&"requiem_cut", c, 0.0, randf_range(0.9, 1.15))
	p.camera.add_trauma(0.10)
	for t: Target in alive:
		if Geometry3D.get_closest_point_to_segment(t.center(), from, to).distance_to(t.center()) > t.radius + 0.55: continue
		if not t in _marked: _marked.append(t)
		kit.combat.last_attack = &"requiem"
		kit.combat.apply_hit(t, SLASH_DAMAGE, &"tick", 0.0, t.center(), d)

func _click() -> void:
	_clicked = true
	var p := kit.player
	Game.shatter = 1.0
	Game.enemy_time = 1.0
	p.camera.add_trauma(0.8)
	Settings.vibrate(0.9, 1.0, 0.5)
	for h in _lines: SpellFx.release(h, 0.42)
	SpellFx.put(SpellFx.shock(_home + Vector3(0, 1.2, 0), REACH * 0.7, 0.7, RED, 2.2, false), &"pure", 1.0)
	SpellFx.put(SpellFx.shock(_home, REACH, 0.8, RED, 1.2), &"pure", 1.0)
	kit.combat.last_attack = &"requiem_final"
	var n := 0
	for t in kit.combat.targets():
		if t.global_position.distance_to(_home) > REACH: continue
		var c := t.center()
		kit.combat.apply_hit(t, FINAL_DAMAGE, &"heavy", 5.0, c, (t.global_position - _home).normalized())
		n += 1
		if n > 10: continue
		SpellFx.burst("blood", c, Vector3(randf_range(-1, 1), 0.8, randf_range(-1, 1)), Color(0.20, 0.004, 0.012), 1.0)
		if n <= 5:
			SpellFx.burst("petal", c, Vector3.UP, Color(0.6, 0.01, 0.03), 0.8, 0.4)
			SpellFx.flare(c, RED, 2.0, 0.16)
			SpellFx.light(c, RED, 2.4, 6.0, 0.35)

func _finish() -> void:
	set_physics_process(false)
	Game.noir = 0.0
	Game.enemy_time = 1.0
	var p := kit.player
	p.camera.cine = 0.0
	p.visual.visible = true
	p.ghost = false
	p.invulnerable = 0.6
	p.animator.cancel()
	kit.special_active = false
	kit.combat.special_ended.emit(&"requiem")

## Interrompe sem espetaculo (reinicio da partida, volta ao menu).
func abort() -> void:
	if not kit.special_active: return
	for h in _lines: SpellFx.release(h)
	_lines.clear()
	_finish()
