class_name MageArt
extends RefCounted
## O desenho das magias do mago. So' compoe pecas do SpellFx; alvos, tempo e dano ficam em Mage.

const UP := Vector3.UP

static func _patch(h: FxHandle, mats: Array, custom: Array) -> void:
	# distribui as copias entre as malhas do conjunto (tres tipos de espinho, por exemplo)
	var kids: Array = (h.node as Node3D).get_children()
	for c in kids: ((c as MultiMeshInstance3D).multimesh).visible_instance_count = 0
	for i in mats.size():
		var mm := (kids[i % kids.size()] as MultiMeshInstance3D).multimesh
		var n := mm.visible_instance_count
		if n >= mm.instance_count: continue
		mm.set_instance_transform(n, mats[i])
		mm.set_instance_custom_data(n, custom[i])
		mm.visible_instance_count = n + 1

static func _all(h: FxHandle, id: StringName, v: Variant) -> void:
	for c in (h.node as Node3D).get_children(): (c as GeometryInstance3D).set_instance_shader_parameter(id, v)

## Preparo do gesto: brilho no foco e um selo que se abre sob os pes nas magias maiores.
static func windup(p: Player, a: AttackData, t: float) -> void:
	var c := p.weapon.color
	var style: int = {&"staff": 0, &"ring": 1, &"glove": 2}[p.weapon.id]
	if a.cooldown > 0.0: SpellFx.sigil(p.global_position, 1.35, c, style, t + 0.55, maxf(t, 0.12), 1.4)
	var at := p.visual.focus_point(p.weapon.id)
	SpellFx.flare(at, c, 0.7 if a.cooldown <= 0.0 else 1.1, maxf(t, 0.12))
	SpellFx.light(at, c, 2.4, 4.5, t + 0.15)

# ================================================================ Cajado do Eclipse
static func moon_blade(at: Vector3, dir: Vector3, tilt: float) -> FxHandle:
	var h := SpellFx._play("moon", 1.0, func(x: FxHandle, k: float) -> void:
		SpellFx.put(x, &"life", SpellFx._fade(x, k)), true)
	h.data.basis = Basis(UP, atan2(-dir.x, -dir.z)) * Basis(Vector3.BACK, deg_to_rad(tilt)) * Basis(Vector3.RIGHT, -PI * 0.5)
	SpellFx.put(h, &"tint", SpellFx.MOON)
	var r1 := SpellFx.ribbon(SpellFx.MOON, 0.16, 9)
	var r2 := SpellFx.ribbon(SpellFx.MOON, 0.16, 9)
	h.parts = [r1, r2, SpellFx.lamp(at, SpellFx.MOON, 2.6, 6.0)]
	move_blade(h, at, 0.0)
	return h

static func move_blade(h: FxHandle, at: Vector3, t: float) -> void:
	var s := 0.95 * (0.45 + 0.55 * minf(t / 0.10, 1.0))
	var b: Basis = h.data.basis
	h.node.global_transform = Transform3D(b.scaled_local(Vector3(s, s, s)), at)
	(h.parts[0].node as Ribbon).push(at + b.x * 0.92 * s)
	(h.parts[1].node as Ribbon).push(at - b.x * 0.92 * s)
	h.parts[2].node.global_position = at
	if fposmod(t, 0.05) < 0.017: SpellFx.burst("mote", at, UP, SpellFx.MOON, 0.16, 0.5)

static func moon_pillar(at: Vector3, r: float, k := 1.0) -> void:
	var c := SpellFx.MOON
	SpellFx.sigil(at, r * 1.12, c, 0, 1.1, 0.12, 1.1)
	SpellFx.pillar(at, r * 0.60, 15.0, c, 0.62 * k, 0.75, -1.4, 0.07)
	SpellFx.pillar(at, r * 0.98, 7.0, c, 0.85 * k, 0.05, -0.7, 0.10)
	SpellFx.shock(at, r * 1.7, 0.42, c, 1.1)
	SpellFx.mark(at, r * 1.05, c, 0, 1.8)
	SpellFx.burst("mote", at + UP * 0.3, UP, c, 1.0, r * 0.7)
	SpellFx.burst("debris", at, UP, Color(0.13, 0.13, 0.15), 0.6, r * 0.4)
	SpellFx.light(at + UP * 1.4, c, 9.0 * k, r * 4.0, 0.45)
	SpellFx.flare(at + UP * 0.6, c, 2.8, 0.18)

static func nova(p: Player, a: AttackData) -> void:
	var at := p.global_position
	var c := p.weapon.color
	match p.weapon.id:
		&"staff":
			SpellFx.sigil(at, a.radius, c, 0, 0.8, 0.14, 2.6)
			for i in 3: Fx.crescent(at + UP * (0.75 + 0.35 * i), p.yaw + TAU * i / 3.0, PI + 0.16 * (i - 1), a.radius * 0.95, c, 0.34)
			SpellFx.shock(at, a.radius * 1.35, 0.4, c, 1.0)
			SpellFx.burst("mote", at + UP * 0.8, UP, c, 0.9, a.radius * 0.6)
		&"ring":
			SpellFx.sigil(at, a.radius, c, 1, 0.8, 0.14, -2.0)
			for i in 2: SpellFx.burst("petal", at + UP * 1.0, UP, Color(0.55, 0.01, 0.03), 1.0, 0.7)
			for i in 5: Fx.crescent(at + UP * 1.0, p.yaw + TAU * i / 5.0, PI * 0.5 + 0.35, a.radius * 0.8, c, 0.30)
			SpellFx.shock(at, a.radius * 1.3, 0.38, c, 0.9)
		_:
			SpellFx.sigil(at, a.radius, c, 2, 0.8, 0.10, 3.0)
			SpellFx.mark(at, a.radius * 0.95, c, 2, 2.6)
			for i in 9:
				var d := Vector3(cos(TAU * i / 9.0 + 0.2), 0, sin(TAU * i / 9.0 + 0.2))
				SpellFx.bolt(at + UP * 0.5, at + d * a.radius + UP * randf_range(0.0, 1.0), c, 0.06, randf_range(0.14, 0.26), 0.22)
			for i in 3: SpellFx.bolt(at + Vector3(randf_range(-2, 2), 13.0, randf_range(-2, 2)), at + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), c, 0.13, 0.22, 0.13)
			SpellFx.shock(at, a.radius * 1.5, 0.42, c, 1.6)
			SpellFx.burst("bolt_spark", at + UP * 0.2, UP, c, 1.0)
			SpellFx.burst("debris", at, UP, Color(0.12, 0.11, 0.14), 1.0, 0.8)
	SpellFx.light(at + UP, c, 6.5, a.radius * 2.4, 0.32)

static func orbit(p: Player, n: int) -> Dictionary:
	var out := {"moons": [], "sigil": SpellFx._play("sigil", 5.0, func(h: FxHandle, k: float) -> void:
		h.node.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 2.7), p.global_position)
		SpellFx.put(h, &"tint", SpellFx.MOON)
		SpellFx.put(h, &"style", 0.0)
		SpellFx.put(h, &"open", clampf(h.t / 0.3, 0.02, 1.0))
		SpellFx.put(h, &"turn", h.t * 0.9)
		SpellFx.put(h, &"life", 0.55 * (1.0 - smoothstep(0.88, 1.0, k))))}
	for i in n:
		var h := SpellFx._play("moon", 1.0, func(x: FxHandle, k: float) -> void: SpellFx.put(x, &"life", SpellFx._fade(x, k)), true)
		SpellFx.put(h, &"tint", SpellFx.MOON)
		h.parts = [SpellFx.ribbon(SpellFx.MOON, 0.13, 18)]
		(out.moons as Array).append(h)
	out.lamp = SpellFx.lamp(p.chest(), SpellFx.MOON, 1.7, 6.0)
	return out

static func move_orbit(o: Dictionary, p: Player, r: float, t: float) -> Array:
	var pts := []
	var n: int = o.moons.size()
	var base := p.get_global_transform_interpolated().origin
	var rr := r * (1.0 - pow(1.0 - minf(t / 0.4, 1.0), 3.0))
	for i in n:
		var a := TAU * i / n + t * 4.6
		var at := base + Vector3(cos(a) * rr, 1.05 + 0.28 * sin(t * 3.1 + i * 2.1), sin(a) * rr)
		var h: FxHandle = o.moons[i]
		h.node.global_transform = Transform3D((Basis(UP, -a + PI * 0.5) * Basis(Vector3.BACK, t * 7.0 + i) * Basis(Vector3.RIGHT, -PI * 0.5)).scaled(Vector3.ONE * 0.36), at)
		(h.parts[0].node as Ribbon).push(at)
		pts.append(at)
	o.lamp.node.global_position = base + UP * 1.3
	return pts

static func end_orbit(o: Dictionary) -> void:
	for h: FxHandle in o.moons:
		SpellFx.burst("mote", h.node.global_position, UP, SpellFx.MOON, 0.4, 0.2)
		SpellFx.release(h, 0.2)
	SpellFx.release(o.lamp)
	SpellFx.release(o.sigil)

static func rain_mark(at: Vector3, r: float) -> void:
	SpellFx.sigil(at, r, SpellFx.MOON, 0, 2.6, 0.25, 0.5)
	# a rosacea abre no alto: e' dela que os cacos se soltam
	var h := SpellFx.shock(at + UP * 9.0, r * 1.1, 0.6, SpellFx.MOON, 1.0)
	h.node.global_position = at + UP * 9.0
	SpellFx.light(at + UP * 6.0, SpellFx.MOON, 3.0, 12.0, 2.0)

static func shard_fall() -> FxHandle:
	var h := SpellFx.ribbon([Color(1.0, 0.25, 0.3), Color(0.35, 0.5, 1.0), Color(1.0, 0.7, 0.3), Color(0.7, 0.35, 1.0)][randi() % 4], 0.10, 8)
	h.data.slant = Vector3(randf_range(-1.6, 1.6), 9.0, randf_range(-1.6, 1.6))
	return h

static func move_shard(h: FxHandle, at: Vector3, k: float) -> void: (h.node as Ribbon).push(at + (h.data.slant as Vector3) * maxf(k, 0.0))

static func shard_hit(h: FxHandle, at: Vector3) -> void:
	var c: Color = h.node.get_instance_shader_parameter(&"tint")
	SpellFx.release(h)
	SpellFx.burst("glass", at + UP * 0.15, UP, c, 0.75, 0.2)
	SpellFx.shock(at, 1.7, 0.28, c, 0.8)
	SpellFx.flare(at + UP * 0.3, c.lerp(Color.WHITE, 0.3), 1.8, 0.14)
	SpellFx.light(at + UP * 0.5, c, 3.4, 4.5, 0.2)

static func eclipse_open(at: Vector3) -> FxHandle:
	var h := SpellFx._play("eclipse", 1.0, Callable(), true)
	SpellFx.put(h, &"tint", SpellFx.MOON)
	SpellFx.put(h, &"hole", 0.24)
	h.parts = [SpellFx.lamp(at, SpellFx.MOON, 3.0, 9.0)]
	move_eclipse(h, at, 0.35, 0.0)
	return h

static func eclipse_hold(h: FxHandle, ground: Vector3, r: float) -> void:
	SpellFx.sigil(ground, r, SpellFx.MOON, 0, 1.75, 0.22, 2.2)
	h.parts.append(SpellFx.stream("suck", h.node.global_position, SpellFx.MOON, 1.0, r * 0.75))
	h.parts.append(SpellFx.stream("shade", h.node.global_position, SpellFx.MOON, 0.7, 0.6))

static func move_eclipse(h: FxHandle, at: Vector3, size: float, t: float) -> void:
	var s := 3.4 * size * (minf(t / 0.16, 1.0) if size > 0.5 else 1.0) * (1.0 + 0.035 * sin(t * 31.0))
	h.node.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * maxf(s, 1.1)), at)
	SpellFx.put(h, &"life", 1.0)
	SpellFx.put(h, &"bend_", 1.0 if size > 0.5 else 0.5)
	h.parts[0].node.global_position = at

static func eclipse_burst(at: Vector3, ground: Vector3, r: float) -> void:
	var c := SpellFx.MOON
	SpellFx.shock(at, r * 0.85, 0.5, c, 2.6, false)
	SpellFx.shock(ground, r * 1.5, 0.55, c, 2.0)
	SpellFx.pillar(ground, r * 0.42, 18.0, c, 0.7, 0.9, -2.0, 0.05)
	SpellFx.mark(ground, r * 0.85, c, 0, 2.8)
	for i in 2: SpellFx.burst("mote", at, UP, c, 1.0, 0.8)
	SpellFx.burst("feather", at, UP, Color(0.03, 0.03, 0.05), 1.0, 0.8)
	SpellFx.burst("debris", ground, UP, Color(0.13, 0.13, 0.15), 1.0, 1.2)
	SpellFx.flare(at, Color.WHITE, 6.0, 0.22)
	SpellFx.light(at, c, 13.0, r * 3.0, 0.55)

# ================================================================ Anel da Rosa
static func needle(at: Vector3, dir: Vector3) -> FxHandle:
	var h := SpellFx._play("lance", 1.0, func(x: FxHandle, k: float) -> void: SpellFx.put(x, &"life", SpellFx._fade(x, k)), true)
	SpellFx.put(h, &"tint", SpellFx.BLOOD)
	h.parts = [SpellFx.ribbon(SpellFx.BLOOD, 0.055, 9)]
	move_needle(h, at, dir)
	Fx._sprite("fx_flare", at, SpellFx.BLOOD, 0.2, 0.55, 0.08)
	return h

static func move_needle(h: FxHandle, at: Vector3, v: Vector3) -> void:
	var d := v.normalized()
	h.node.global_transform = Transform3D((Fx._basis_to(d) * Basis(Vector3.RIGHT, -PI * 0.5)).scaled(Vector3.ONE * 0.20), at)
	(h.parts[0].node as Ribbon).push(at)

static func whip(p: Player, a: AttackData) -> void:
	var at := p.global_position + UP * 1.05 + p.forward() * 0.3
	Fx.crescent(at, p.yaw, deg_to_rad(a.crescent_tilt), a.radius * 0.98, SpellFx.BLOOD, 0.34)
	Fx.crescent(at + UP * 0.12, p.yaw, deg_to_rad(a.crescent_tilt + 9.0), a.radius * 0.80, Color(1.0, 0.45, 0.5), 0.26)
	for i in 4:
		var d := p.forward().rotated(UP, lerpf(-0.9, 0.9, i / 3.0))
		SpellFx.burst("blood", at + d * a.radius * 0.7, d, Color(0.16, 0.004, 0.012), 0.5)
	SpellFx.burst("petal", at + p.forward() * 1.6, UP, Color(0.5, 0.01, 0.03), 0.6, 0.9)
	SpellFx.light(at + p.forward() * 1.5, SpellFx.BLOOD, 4.0, 6.5, 0.22)

static func _thorns(mats: Array, custom: Array, at: Vector3, grow: float, stay: float) -> FxHandle:
	var h := SpellFx._play("thorns", grow + stay + 0.55, func(x: FxHandle, _k: float) -> void:
		_all(x, &"grow", clampf(x.t / grow, 0.0, 1.0))
		_all(x, &"life", 1.0 - smoothstep(grow + stay, grow + stay + 0.55, x.t)))
	h.node.global_transform = Transform3D(Basis.IDENTITY, at)
	_all(h, &"tint", SpellFx.BLOOD)
	_patch(h, mats, custom)
	return h

static func _thorn(at: Vector3, lean: Vector3, s: float) -> Transform3D:
	var up := (UP + lean).normalized()
	var x := up.cross(Vector3.FORWARD.rotated(UP, randf() * TAU)).normalized()
	return Transform3D(Basis(x, up, x.cross(up)).scaled_local(Vector3.ONE * s), at)

static func thorn_line(from: Vector3, dir: Vector3, reach: float) -> void:
	var mats := []
	var custom := []
	var side := dir.cross(UP)
	var n := 34
	for i in n:
		var f := (i + randf() * 0.6) / n
		var w := lerpf(0.35, 1.15, sin(f * PI * 0.8 + 0.3))
		mats.append(_thorn(dir * f * reach + side * randf_range(-w, w), dir * randf_range(0.1, 0.5) + side * randf_range(-0.35, 0.35), randf_range(0.55, 1.05) * lerpf(0.8, 1.15, f)))
		custom.append(Color(f * 0.62, randf(), 0, 0))
	_thorns(mats, custom, from, 0.48, 0.55)
	for i in 4:
		var at := from + dir * reach * (i + 0.5) / 4.0
		SpellFx.mark(at, 1.5, SpellFx.BLOOD, 0, 2.2)
		SpellFx.burst("blood", at + UP * 0.3, UP, Color(0.15, 0.004, 0.010), 0.7)
	SpellFx.burst("petal", from + dir * reach * 0.5 + UP, UP, Color(0.5, 0.01, 0.03), 1.0, 1.8)
	SpellFx.light(from + dir * reach * 0.4 + UP, SpellFx.BLOOD, 5.0, reach * 1.1, 0.5)

static func impale(at: Vector3, r: float) -> void:
	var mats := [_thorn(Vector3.ZERO, Vector3.ZERO, 1.55)]
	var custom := [Color(0.0, randf(), 0, 0)]
	for ring: Array in [[7, 0.45, 1.15, 0.10], [12, 0.85, 0.85, 0.24]]:
		for i in int(ring[0]):
			var d := Vector3(cos(TAU * i / ring[0] + ring[1]), 0, sin(TAU * i / ring[0] + ring[1]))
			mats.append(_thorn(d * r * float(ring[1]), -d * 0.45 if i % 3 else d * 0.35, float(ring[2]) * randf_range(0.85, 1.15)))
			custom.append(Color(float(ring[3]) + randf() * 0.1, randf(), 0, 0))
	_thorns(mats, custom, at, 0.34, 0.75)
	SpellFx.sigil(at, r * 1.2, SpellFx.BLOOD, 1, 1.35, 0.10, 0.8)
	SpellFx.mark(at, r * 1.2, SpellFx.BLOOD, 0, 2.4)
	SpellFx.mark(at, r * 0.9, Color(0.35, 0.01, 0.02), 1, 5.0, 0.3)
	SpellFx.shock(at, r * 1.6, 0.4, SpellFx.BLOOD, 1.1)
	for i in 3: SpellFx.burst("blood", at + UP * 0.6, UP, Color(0.16, 0.004, 0.010), 1.0)
	SpellFx.burst("petal", at + UP * 1.4, UP, Color(0.5, 0.01, 0.03), 1.0, r * 0.6)
	SpellFx.burst("debris", at, UP, Color(0.11, 0.10, 0.11), 0.8, r * 0.5)
	SpellFx.light(at + UP * 1.2, SpellFx.BLOOD, 8.0, r * 3.6, 0.45)

static func waltz(p: Player) -> Array:
	var out := []
	for i in 6:
		var h := SpellFx._play("moon", 1.0, func(x: FxHandle, k: float) -> void: SpellFx.put(x, &"life", SpellFx._fade(x, k)), true)
		SpellFx.put(h, &"tint", SpellFx.BLOOD)
		h.parts = [SpellFx.ribbon(SpellFx.BLOOD, 0.20, 12)]
		out.append(h)
	SpellFx.sigil(p.global_position, 4.9, SpellFx.BLOOD, 1, 1.0, 0.32, -2.4)
	SpellFx.burst("petal", p.chest(), UP, Color(0.5, 0.01, 0.03), 1.0, 1.0)
	SpellFx.light(p.chest(), SpellFx.BLOOD, 5.5, 9.0, 0.8)
	return out

static func move_waltz(o: Array, p: Player, r: float, t: float) -> void:
	var base := p.get_global_transform_interpolated().origin + UP * 1.0
	for i in o.size():
		var a := TAU * i / o.size() - t * 9.5
		var h: FxHandle = o[i]
		var at := base + Vector3(cos(a) * r, 0.12 * sin(a * 2.0), sin(a) * r)
		h.node.global_transform = Transform3D((Basis(UP, -a) * Basis(Vector3.RIGHT, 0.12) * Basis(UP, -t * 22.0)).scaled(Vector3.ONE * 0.62), at)
		(h.parts[0].node as Ribbon).push(at)
	if fposmod(t, 0.09) < 0.017: SpellFx.burst("petal", base, UP, Color(0.5, 0.01, 0.03), 0.3, r * 0.8)

static func end_waltz(o: Array) -> void:
	for h: FxHandle in o:
		SpellFx.burst("blood", h.node.global_position, UP, Color(0.15, 0.004, 0.010), 0.35)
		SpellFx.release(h, 0.12)

static func chain_field(at: Vector3, r: float) -> void:
	SpellFx.sigil(at, r, SpellFx.BLOOD, 1, 2.7, 0.22, 0.35)
	SpellFx.shock(at, r, 0.45, SpellFx.BLOOD, 0.9)
	SpellFx.light(at + UP * 1.5, SpellFx.BLOOD, 4.0, r * 1.6, 1.0)

## Quatro correntes brotam em volta do alvo e se cravam nele.
static func chain(t: Target) -> FxHandle:
	var h := SpellFx._play("chain", 1.0, func(x: FxHandle, k: float) -> void: _all(x, &"life", SpellFx._fade(x, k)), true)
	_all(h, &"tint", SpellFx.BLOOD)
	_all(h, &"grow", 1.0)
	h.data.a0 = randf() * TAU
	SpellFx.mark(t.global_position, 1.3, SpellFx.BLOOD, 0, 2.6)
	SpellFx.burst("blood", t.center(), UP, Color(0.15, 0.004, 0.010), 0.7)
	if t is Enemy: (t as Enemy).set_aura(Color(1.0, 0.06, 0.12, 0.75))
	move_chain(h, t, 0.0)
	return h

static func move_chain(h: FxHandle, t: Target, time: float) -> void:
	if h == null or not h.alive: return
	var c := t.center()
	h.node.global_transform = Transform3D(Basis.IDENTITY, t.global_position)
	var reach := 1.0 - pow(1.0 - minf(time / 0.16, 1.0), 2.0)
	var tense := 0.03 * sin(time * 47.0)
	var mm := (h.node.get_child(0) as MultiMeshInstance3D).multimesh
	var per := 8
	mm.visible_instance_count = 4 * per
	for k in 4:
		var a: float = h.data.a0 + TAU * k / 4.0
		var from := Vector3(cos(a), 0, sin(a)) * (t.radius + 1.15)
		var to := c - t.global_position + Vector3(cos(a), 0.25 * (k % 2), sin(a)) * t.skin
		var d := to - from
		for i in per:
			var f := (i + 0.5) / per * reach
			var at := from + d * f + Vector3(0, -0.20 * sin(f * PI) + tense * sin(i * 1.7), 0)
			var y := d.normalized()
			var x := y.cross(UP).normalized().rotated(y, PI * 0.5 * (i % 2))
			mm.set_instance_transform(k * per + i, Transform3D(Basis(x, y, x.cross(y)).scaled_local(Vector3.ONE * d.length() / per / 0.150 * 0.92), at))
			mm.set_instance_custom_data(k * per + i, Color(0, f, 0, 0))

static func end_chain(h: FxHandle) -> void: SpellFx.release(h, 0.25)

static func lance(at: Vector3, dir: Vector3) -> FxHandle:
	var h := SpellFx._play("lance", 1.0, Callable(), true)
	SpellFx.put(h, &"tint", SpellFx.BLOOD)
	SpellFx.put(h, &"life", 1.0)
	h.parts = [SpellFx.ribbon(SpellFx.BLOOD, 0.34, 16), SpellFx.ribbon(Color(1.0, 0.5, 0.55), 0.09, 20), SpellFx.lamp(at, SpellFx.BLOOD, 4.5, 8.0)]
	SpellFx.shock(at, 1.5, 0.3, SpellFx.BLOOD, 1.6, false)
	SpellFx.burst("blood", at, dir, Color(0.16, 0.004, 0.012), 1.0)
	move_lance(h, at, dir, 0.0)
	return h

static func move_lance(h: FxHandle, at: Vector3, dir: Vector3, t: float) -> void:
	var s := 0.7 + 0.65 * minf(t / 0.12, 1.0)
	h.node.global_transform = Transform3D((Fx._basis_to(dir) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis(UP, t * 16.0)).scaled(Vector3.ONE * s), at)
	(h.parts[0].node as Ribbon).push(at)
	(h.parts[1].node as Ribbon).push(at + Vector3(0, 0.3, 0).rotated(dir, t * 24.0))
	h.parts[2].node.global_position = at
	if fposmod(t, 0.04) < 0.017: SpellFx.burst("blood", at, -dir, Color(0.14, 0.004, 0.010), 0.28)

static func lance_burst(at: Vector3) -> void:
	SpellFx.shock(at, 2.6, 0.4, SpellFx.BLOOD, 2.0, false)
	SpellFx.mark(Vector3(at.x, 0, at.z), 2.4, Color(0.35, 0.01, 0.02), 1, 6.0, 0.2)
	for i in 3: SpellFx.burst("blood", at, Vector3(randf_range(-1, 1), 0.7, randf_range(-1, 1)), Color(0.16, 0.004, 0.012), 1.0)
	SpellFx.burst("petal", at, UP, Color(0.5, 0.01, 0.03), 1.0, 0.8)
	SpellFx.burst("flame", at, UP, SpellFx.BLOOD, 0.8, 0.6)
	SpellFx.flare(at, SpellFx.BLOOD, 4.2, 0.2)
	SpellFx.light(at, SpellFx.BLOOD, 9.0, 10.0, 0.4)

# ================================================================ Manopla da Tempestade
static func claw(p: Player, a: AttackData) -> void:
	var c := SpellFx.STORM
	var f := p.forward()
	var at := p.global_position + UP * 1.12 + f * 0.35
	for i in 4:                               # quatro garras paralelas
		var o := (i - 1.5) * 0.20
		Fx.crescent(at + UP * o * cos(deg_to_rad(a.crescent_tilt)) + p.global_basis.x * o * sin(deg_to_rad(a.crescent_tilt)), p.yaw, deg_to_rad(a.crescent_tilt) + 0.03 * i, a.radius * (0.92 - 0.05 * absf(i - 1.5)), c.lerp(Color.WHITE, 0.15 * (i % 2)), 0.24)
	var side := p.global_basis.x
	for i in 3: SpellFx.bolt(at + side * randf_range(-1.4, 1.4) + UP * randf_range(-0.6, 0.8), at + f * randf_range(1.4, a.radius) + side * randf_range(-1.2, 1.2) + UP * randf_range(-0.7, 0.7), c, 0.045, 0.14, 0.24)
	SpellFx.burst("bolt_spark", at + f * 1.6, f + UP * 0.3, c, 0.7)
	SpellFx.light(at + f * 1.3, c, 4.2, 6.0, 0.18)

static func palm(p: Player, a: AttackData) -> void:
	var c := SpellFx.STORM
	var f := p.forward()
	var at := p.global_position + UP * 1.25 + f * 0.8
	SpellFx.shock(at + f * 0.4, 1.7, 0.32, c, 2.4, false)
	for i in 7:
		var d := f.rotated(UP, randf_range(-0.55, 0.55)) + UP * randf_range(-0.16, 0.22)
		SpellFx.bolt(at, at + d * a.radius * randf_range(0.6, 1.0), c, 0.075, randf_range(0.12, 0.22), 0.20)
	SpellFx.burst("bolt_spark", at + f, f + UP * 0.2, c, 1.0)
	SpellFx.burst("flame", at + f * 0.6, UP, c, 0.5, 0.3)
	SpellFx.mark(p.global_position + f * a.radius * 0.5, a.radius * 0.45, c, 2, 1.8)
	SpellFx.flare(at, c.lerp(Color.WHITE, 0.4), 3.2, 0.16)
	SpellFx.light(at + f, c, 7.0, 8.0, 0.24)

static func sky_bolt(at: Vector3, r: float) -> void:
	var c := SpellFx.STORM
	var top := at + Vector3(randf_range(-3, 3), 24.0, randf_range(-3, 3))
	SpellFx.bolt(top, at, c, 0.34, 0.30, 0.11)
	SpellFx.bolt(top + Vector3(0.6, 0, 0.3), at, Color(0.9, 0.85, 1.0), 0.15, 0.22, 0.13)
	for i in 4:                               # galhos
		var f := randf_range(0.35, 0.8)
		var m := top.lerp(at, f)
		SpellFx.bolt(m, m + Vector3(randf_range(-4, 4), randf_range(-5, -1), randf_range(-4, 4)), c, 0.08, 0.20, 0.22)
	for i in 6:
		var d := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0))
		SpellFx.bolt(at + UP * 0.2, at + d * r * randf_range(0.8, 1.2), c, 0.055, 0.26, 0.24)
	SpellFx.sigil(at, r * 1.15, c, 2, 0.95, 0.08, 2.0)
	SpellFx.mark(at, r * 1.15, c, 2, 3.4)
	SpellFx.pillar(at, r * 0.30, 24.0, c, 0.30, 0.9, -3.0, 0.02)
	SpellFx.shock(at, r * 1.9, 0.42, c, 1.8)
	SpellFx.burst("bolt_spark", at + UP * 0.2, UP, c, 1.0)
	SpellFx.burst("debris", at, UP, Color(0.12, 0.11, 0.14), 1.0, 0.7)
	SpellFx.burst("shade", at + UP * 0.4, UP, c, 0.6, 0.6)
	SpellFx.flare(at + UP * 0.5, Color.WHITE, 5.0, 0.18)
	SpellFx.light(at + UP * 2.0, c.lerp(Color.WHITE, 0.3), 15.0, 16.0, 0.32)

static func thunder_step(a: Vector3, b: Vector3) -> void:
	var c := SpellFx.STORM
	for i in 3: SpellFx.bolt(a + UP * (0.5 + 0.5 * i), b + UP * (0.5 + 0.5 * i), c, 0.12 - 0.02 * i, 0.30, 0.10)
	for p: Vector3 in [a, b]:
		SpellFx.shock(p + UP, 1.4, 0.3, c, 2.0, false)
		SpellFx.burst("raven", p + UP * 1.0, (b - a).normalized(), c, 0.7, 0.4)
		SpellFx.burst("bolt_spark", p + UP, UP, c, 0.8)
		SpellFx.light(p + UP, c, 6.0, 7.0, 0.3)
	for i in 3: SpellFx.sigil(a.lerp(b, (i + 0.5) / 3.0), 1.5, c, 2, 0.55, 0.30, 3.0)

static func static_burst(at: Vector3) -> void:
	var c := SpellFx.STORM
	for i in 5: SpellFx.bolt(at, at + Vector3(randf_range(-1.7, 1.7), randf_range(0.6, 3.4), randf_range(-1.7, 1.7)), c, 0.065, 0.2, 0.22)
	SpellFx.mark(at, 1.7, c, 2, 2.6)
	SpellFx.shock(at, 2.3, 0.32, c, 1.2)
	SpellFx.burst("bolt_spark", at + UP * 0.3, UP, c, 0.9)
	SpellFx.light(at + UP * 0.8, c, 6.0, 6.0, 0.22)

static func cage(at: Vector3, r: float) -> Dictionary:
	var c := SpellFx.STORM
	var o := {"bars": [], "sigil": SpellFx.sigil(at, r * 1.05, c, 2, 3.5, 0.22, 0.8), "lamp": SpellFx.lamp(at + UP * 2.0, c, 3.2, r * 2.4)}
	for i in 10:
		var h := SpellFx._play("bolt", 1.0, func(x: FxHandle, k: float) -> void: SpellFx.put(x, &"life", SpellFx._fade(x, k)), true)
		SpellFx.put(h, &"tint", c)
		SpellFx.put(h, &"width", 0.060)
		SpellFx.put(h, &"jag", 0.17)
		SpellFx.put(h, &"seed", i * 3.7)
		(o.bars as Array).append(h)
	SpellFx.shock(at, r * 1.25, 0.45, c, 1.4)
	SpellFx.mark(at, r, c, 2, 4.2)
	SpellFx.light(at + UP, c, 8.0, r * 2.0, 0.35)
	return o

static func move_cage(o: Dictionary, at: Vector3, r: float, t: float) -> void:
	var k := 1.0 - pow(1.0 - minf(t / 0.25, 1.0), 3.0)
	var apex := at + UP * r * 1.02 * k
	for i in 10:
		var h: FxHandle = o.bars[i]
		var a := TAU * i / 10.0 + t * 0.7
		var foot := at + Vector3(cos(a), 0, sin(a)) * r * k
		# meia barra sobe do chao, meia fecha no alto: juntas desenham a cupula
		var mid := at + Vector3(cos(a) * 0.80, 0.70, sin(a) * 0.80) * r * k
		SpellFx.put(h, &"p0", foot if i % 2 == 0 else mid)
		SpellFx.put(h, &"p1", mid if i % 2 == 0 else apex)
	(o.lamp.node as OmniLight3D).light_energy = 2.2 + 1.8 * absf(sin(t * 23.0))
	if fposmod(t, 0.10) < 0.017:
		var a := randf() * TAU
		SpellFx.bolt(at + Vector3(cos(a) * 0.8, 0.70, sin(a) * 0.8) * r, at + Vector3(cos(a + 0.6) * r, 0, sin(a + 0.6) * r), SpellFx.STORM, 0.05, 0.14, 0.2)

static func cage_strike(at: Vector3, r: float, to: Vector3) -> void: SpellFx.bolt(at + UP * r, to, SpellFx.STORM, 0.10, 0.18, 0.14)

static func end_cage(o: Dictionary) -> void:
	for h: FxHandle in o.bars: SpellFx.release(h, 0.2)
	SpellFx.release(o.lamp)

static func abyss(at: Vector3, r: float, yaw: float) -> FxHandle:
	var c := SpellFx.STORM
	SpellFx.sigil(at, r * 1.25, c, 2, 1.6, 0.18, 1.6)
	SpellFx.mark(at, r * 1.1, c, 0, 2.6)
	for i in 2: SpellFx.burst("shade", at + UP * 0.4, UP, c, 1.0, r * 0.6)
	SpellFx.burst("debris", at, UP, Color(0.11, 0.10, 0.13), 1.0, 1.0)
	var h := SpellFx._play("hand", 1.0, Callable(), true)
	h.data.yaw = yaw
	h.parts = [SpellFx.lamp(at + UP * 2.4, c, 4.0, r * 3.2), SpellFx.stream("shade", at + UP * 0.6, c, 0.8, 0.9)]
	SpellFx.pose_hand(h, at, yaw, 0.0, 0.0, 1.0)
	return h

static func move_abyss(h: FxHandle, at: Vector3, t: float) -> void:
	var rise := 1.0 - pow(1.0 - clampf(t / 0.30, 0.0, 1.0), 3.0)
	var grip := smoothstep(0.44, 0.64, t)
	var sink := smoothstep(1.0, 1.35, t)
	SpellFx.pose_hand(h, at, h.data.yaw, rise * (1.0 - 0.35 * sink) - 0.08 * grip, grip, 1.0 - sink)

static func abyss_crush(at: Vector3, r: float) -> void:
	var c := SpellFx.STORM
	SpellFx.shock(at + UP * 1.6, r * 0.9, 0.42, c, 2.6, false)
	SpellFx.shock(at, r * 1.7, 0.5, c, 2.0)
	for i in 2: SpellFx.burst("shade", at + UP * 1.6, UP, c, 1.0, 1.0)
	SpellFx.burst("raven", at + UP * 2.0, UP, c, 1.0, 0.8)
	SpellFx.burst("feather", at + UP * 2.0, UP, Color(0.03, 0.02, 0.05), 1.0, 1.0)
	SpellFx.burst("bolt_spark", at + UP * 1.6, UP, c, 1.0)
	for i in 5: SpellFx.bolt(at + UP * 1.8, at + Vector3(randf_range(-3, 3), randf_range(0, 4), randf_range(-3, 3)), c, 0.08, 0.24, 0.22)
	SpellFx.flare(at + UP * 1.7, c, 5.0, 0.2)
	SpellFx.light(at + UP * 2.0, c, 12.0, r * 4.0, 0.45)

# ================================================================ canalizar
static func channel_start(a: AttackData) -> Dictionary:
	match a.spell:
		&"luar":
			var core := SpellFx._play("beam", 1.0, Callable(), true)
			var halo := SpellFx._play("beam", 1.0, Callable(), true)
			for h: FxHandle in [core, halo]:
				SpellFx.put(h, &"tint", SpellFx.MOON)
				SpellFx.put(h, &"life", 1.0)
			return {"id": a.spell, "core": core, "halo": halo, "arc": _held_bolt(SpellFx.MOON, 0.05, 0.05), "a": SpellFx.lamp(Vector3.ZERO, SpellFx.MOON, 2.5, 5.0), "b": SpellFx.lamp(Vector3.ZERO, SpellFx.MOON, 4.0, 6.0)}
		&"arco": return {"id": a.spell, "one": _held_bolt(SpellFx.STORM, 0.085, 0.15), "two": _held_bolt(Color(0.85, 0.75, 1.0), 0.045, 0.20), "a": SpellFx.lamp(Vector3.ZERO, SpellFx.STORM, 3.0, 5.5), "b": SpellFx.lamp(Vector3.ZERO, SpellFx.STORM, 4.0, 6.0)}
	return {"id": a.spell, "a": SpellFx.lamp(Vector3.ZERO, SpellFx.BLOOD, 2.2, 4.5)}

static func _held_bolt(c: Color, w: float, jag: float) -> FxHandle:
	var h := SpellFx._play("bolt", 1.0, Callable(), true)
	SpellFx.put(h, &"tint", c)
	SpellFx.put(h, &"width", w)
	SpellFx.put(h, &"jag", jag)
	SpellFx.put(h, &"life", 1.0)
	SpellFx.put(h, &"seed", randf() * 30.0)
	return h

static func channel_move(o: Dictionary, p: Player, aim: Vector3, t: Target, time: float) -> void:
	if o.is_empty(): return
	var from := p.visual.focus_point(p.weapon.id)
	o.a.node.global_position = from
	match o.id:
		&"luar":
			var to := aim if t == null else aim + (aim - from).normalized() * 1.2
			var pulse := 1.0 + 0.18 * sin(time * 38.0)
			for q: Array in [[o.core, 0.045 * pulse], [o.halo, 0.17 * pulse]]:
				SpellFx.put(q[0], &"p0", from)
				SpellFx.put(q[0], &"p1", to)
				SpellFx.put(q[0], &"width", q[1])
			SpellFx.put(o.arc, &"p0", from)
			SpellFx.put(o.arc, &"p1", to)
			o.b.node.global_position = aim - (aim - from).normalized() * 0.3
			if fposmod(time, 0.07) < 0.017:
				SpellFx.burst("mote", aim, (from - aim).normalized(), SpellFx.MOON, 0.25, 0.15)
				Fx._sprite("fx_flare", from, SpellFx.MOON, 0.5, 0.9, 0.09)
		&"arco":
			var to := aim if t == null else t.center()
			if t == null: to = from + (aim - from).limit_length(6.0) + Vector3(randf_range(-0.5, 0.5), randf_range(-0.4, 0.4), randf_range(-0.5, 0.5))
			for h: FxHandle in [o.one, o.two]:
				SpellFx.put(h, &"p0", from)
				SpellFx.put(h, &"p1", to)
			o.b.node.global_position = to
			(o.b.node as OmniLight3D).light_energy = randf_range(2.0, 5.0)
			if fposmod(time, 0.08) < 0.017: SpellFx.burst("bolt_spark", to, (from - to).normalized(), SpellFx.STORM, 0.35)

static func channel_stop(o: Dictionary) -> void:
	for k: String in o:
		if o[k] is FxHandle: SpellFx.release(o[k])
