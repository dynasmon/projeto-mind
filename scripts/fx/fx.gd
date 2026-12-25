extends Node3D
## Autoload "Fx": efeitos visuais do combate. Tudo sai de conjuntos reutilizaveis criados uma vez;
## nenhum no' nasce ou morre durante a luta, entao nao ha' engasgo nem lixo de memoria.

const COLORS := {&"": Color("dde5ff"), &"heavy": Color("ff5a6f"), &"starter": Color("8fd3ff"), &"gun": Color("ffdd94")}
const LAYER := 4

var _items: Array[Dictionary] = []        ## efeitos vivos: {node, t, dur, fn}
var _pools := {}
var _ring_i := {}
var _quad := QuadMesh.new()
var _crescent_mesh: ArrayMesh
var _waves: Array[Dictionary] = []
var _casings: Array[Dictionary] = []
var _ghosts: Array[Dictionary] = []
var _ghost_i := 0
var _built := false

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 20

## Cria os conjuntos. Chamado durante a tela de carregamento.
func build() -> void:
	if _built: return
	_built = true
	_crescent_mesh = _make_crescent()
	for id: String in ["fx_flare", "fx_impact", "fx_ring", "fx_glow"]: _pool(id, 10, _new_sprite.bind(id))
	_pool("beam", 12, _new_beam)
	_pool("crescent", 8, _new_crescent)
	_pool("light", 5, _new_light)
	_pool("sparks", 9, _new_particles.bind("sparks"))
	_pool("straw", 6, _new_particles.bind("straw"))
	_pool("smoke", 6, _new_particles.bind("smoke"))
	_pool("drops", 6, _new_particles.bind("drops"))
	_pool("embers", 4, _new_particles.bind("embers"))
	var casing: Mesh = null
	var w: Node = HeroVisual.WEAPONS.instantiate()
	casing = (w.find_child("casing", true, false) as MeshInstance3D).mesh
	w.free()
	for i in 14:
		var m := _add_mesh(casing, null)
		_casings.append({"node": m, "v": Vector3.ZERO, "w": Vector3.ZERO, "life": 0.0, "hits": 0})

# --- infraestrutura ------------------------------------------------------------------
func _pool(id: String, n: int, make: Callable) -> void:
	var a: Array[Node3D] = []
	for i in n:
		var o: Node3D = make.call()
		o.visible = false
		a.append(o)
	_pools[id] = a
	_ring_i[id] = 0

func _next(id: String) -> Node3D:
	if not _built: build()
	var a: Array[Node3D] = _pools[id]
	_ring_i[id] = (_ring_i[id] + 1) % a.size()
	var n := a[_ring_i[id]]
	for i in range(_items.size() - 1, -1, -1):
		if _items[i].node == n: _items.remove_at(i)
	n.visible = true
	return n

func _animate(n: Node3D, dur: float, fn: Callable) -> void:
	_items.append({"node": n, "t": 0.0, "dur": dur, "fn": fn})
	fn.call(0.0)

func _add_mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.layers = LAYER
	m.visible = false
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func _new_sprite(id: String) -> Node3D:
	var m := _add_mesh(_quad, load("res://materials/%s.tres" % id))
	m.extra_cull_margin = 2.0
	return m

func _new_beam() -> Node3D:
	var m := _add_mesh(_quad, load("res://materials/beam.tres"))
	m.custom_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
	return m

func _new_crescent() -> Node3D:
	return _add_mesh(_crescent_mesh, load("res://materials/crescent.tres"))

func _new_light() -> Node3D:
	var l := OmniLight3D.new()
	l.omni_range = 6.0
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.light_specular = 0.6
	add_child(l)
	return l

func _make_crescent() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	var half := deg_to_rad(82)
	for i in n + 1:
		var u := float(i) / n
		var a := lerpf(-half, half, u)
		var d := Vector3(sin(a), 0, -cos(a))
		for j in 2:
			st.set_uv(Vector2(u, j))
			st.add_vertex(d * (1.0 if j == 0 else lerpf(0.80, 0.52, sin(u * PI))))
	for i in n:
		var b := i * 2
		for k: int in [b, b + 1, b + 2, b + 2, b + 1, b + 3]: st.add_index(k)
	return st.commit()

func _gradient(c: Array, o: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.colors = PackedColorArray(c)
	g.offsets = PackedFloat32Array(o)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

func _curve(p: Array) -> CurveTexture:
	var c := Curve.new()
	c.max_value = 4.0
	for q: Vector2 in p: c.add_point(q)
	var t := CurveTexture.new()
	t.curve = c
	return t

func _new_particles(kind: String) -> Node3D:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	var q := QuadMesh.new()
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 1.0
	p.layers = LAYER
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 8, 8))
	m.direction = Vector3(0, 0, -1)
	m.particle_flag_align_y = kind in ["sparks", "drops"]
	m.scale_curve = _curve([Vector2(0, 1), Vector2(0.6, 0.8), Vector2(1, 0)])
	match kind:
		"sparks":
			p.amount = 22
			p.lifetime = 0.42
			q.size = Vector2(0.020, 0.20)
			m.spread = 48.0
			m.initial_velocity_min = 3.0
			m.initial_velocity_max = 11.0
			m.gravity = Vector3(0, -14, 0)
			m.damping_min = 2.0
			m.damping_max = 5.0
			m.scale_min = 0.5
			m.scale_max = 1.2
			m.color_ramp = _gradient([Color(1, 1, 1, 1), Color(1, 0.8, 0.6, 1), Color(1, 0.3, 0.1, 0)], [0.0, 0.5, 1.0])
			q.material = load("res://materials/fx_particle.tres")
		"embers":
			p.amount = 40
			p.lifetime = 1.1
			p.explosiveness = 0.55
			q.size = Vector2(0.024, 0.024)
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			m.emission_box_extents = Vector3(0.55, 0.85, 0.22)
			m.direction = Vector3.UP
			m.spread = 35.0
			m.initial_velocity_min = 0.4
			m.initial_velocity_max = 1.6
			m.gravity = Vector3(0, 0.9, 0)
			m.turbulence_enabled = true
			m.turbulence_noise_strength = 1.4
			m.turbulence_noise_scale = 3.0
			m.color_ramp = _gradient([Color(1, 0.55, 0.2, 1), Color(1, 0.2, 0.05, 1), Color(0.6, 0.05, 0.02, 0)], [0.0, 0.5, 1.0])
			q.material = load("res://materials/fx_particle.tres")
		"straw":
			p.amount = 18
			p.lifetime = 1.0
			q.size = Vector2(0.010, 0.095)
			m.spread = 60.0
			m.initial_velocity_min = 1.2
			m.initial_velocity_max = 5.0
			m.gravity = Vector3(0, -7.5, 0)
			m.damping_min = 0.8
			m.damping_max = 2.2
			m.angle_min = -180.0
			m.angle_max = 180.0
			m.angular_velocity_min = -420.0
			m.angular_velocity_max = 420.0
			m.particle_flag_rotate_y = true
			m.scale_min = 0.6
			m.scale_max = 1.3
			m.color = Color(0.62, 0.47, 0.22)
			m.color_ramp = _gradient([Color(1, 1, 1), Color(0.7, 0.7, 0.7)], [0.0, 1.0])
			m.scale_curve = _curve([Vector2(0, 1), Vector2(0.8, 1), Vector2(1, 0)])
			q.material = load("res://materials/fx_straw.tres")
		"smoke":
			p.amount = 8
			p.lifetime = 0.75
			q.size = Vector2(0.75, 0.75)
			m.spread = 80.0
			m.initial_velocity_min = 0.4
			m.initial_velocity_max = 1.8
			m.gravity = Vector3(0, 0.5, 0)
			m.damping_min = 2.0
			m.damping_max = 3.0
			m.angle_min = -180.0
			m.angle_max = 180.0
			m.scale_min = 0.5
			m.scale_max = 1.1
			m.scale_curve = _curve([Vector2(0, 0.45), Vector2(1, 1.5)])
			m.color_ramp = _gradient([Color(0.55, 0.50, 0.45, 0.0), Color(0.50, 0.46, 0.42, 0.34), Color(0.4, 0.4, 0.42, 0.0)], [0.0, 0.15, 1.0])
			q.material = load("res://materials/fx_smoke.tres")
		"drops":
			p.amount = 20
			p.lifetime = 0.5
			q.size = Vector2(0.013, 0.085)
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			m.emission_ring_axis = Vector3.UP
			m.emission_ring_radius = 0.22
			m.emission_ring_inner_radius = 0.08
			m.emission_ring_height = 0.02
			m.direction = Vector3.UP
			m.spread = 52.0
			m.initial_velocity_min = 1.0
			m.initial_velocity_max = 3.4
			m.gravity = Vector3(0, -11, 0)
			m.scale_min = 0.4
			m.color_ramp = _gradient([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)], [0.0, 1.0])
			q.material = load("res://materials/fx_drop.tres")
	p.process_material = m
	p.draw_pass_1 = q
	add_child(p)
	return p

func _burst(id: String, pos: Vector3, dir := Vector3.UP, color := Color.WHITE, ratio := 1.0) -> void:
	var p := _next(id) as GPUParticles3D
	p.global_transform = Transform3D(_basis_to(dir), pos)
	(p.process_material as ParticleProcessMaterial).color = color
	p.amount_ratio = ratio
	p.restart()
	p.emitting = true

static func _basis_to(dir: Vector3) -> Basis:
	var d := dir.normalized() if dir.length_squared() > 1e-6 else Vector3.FORWARD
	return Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT)

func _sprite(id: String, pos: Vector3, color: Color, from: float, to: float, dur: float, power := 1.0, flat := false, spin := -1.0) -> void:
	var m := _next(id) as MeshInstance3D
	m.global_position = pos
	m.set_instance_shader_parameter(&"tint", color)
	m.set_instance_shader_parameter(&"spin", randf() * TAU if spin < 0.0 else spin)
	m.set_instance_shader_parameter(&"flat_on_ground", 1.0 if flat else 0.0)
	_animate(m, dur, func(k: float) -> void:
		var e := 1.0 - pow(1.0 - k, 3.0)
		m.scale = Vector3.ONE * maxf(0.001, lerpf(from, to, e))
		m.set_instance_shader_parameter(&"life", pow(1.0 - k, power)))

func light(pos: Vector3, color: Color, energy: float, reach: float, dur: float) -> void:
	var l := _next("light") as OmniLight3D
	l.global_position = pos
	l.light_color = color
	l.omni_range = reach
	_animate(l, dur, func(k: float) -> void: l.light_energy = energy * (1.0 - k) * (1.0 - k))

func _process(delta: float) -> void:
	for i in range(_items.size() - 1, -1, -1):
		var it := _items[i]
		it.t += delta
		var k: float = it.t / it.dur
		if k >= 1.0:
			(it.node as Node3D).visible = false
			_items.remove_at(i)
		else: (it.fn as Callable).call(k)
	_tick_casings(delta)

func _physics_process(delta: float) -> void:
	_tick_waves(delta)

# --- golpes --------------------------------------------------------------------------
func crescent(pos: Vector3, yaw: float, tilt: float, radius: float, color: Color, dur: float, reveal := true) -> void:
	var m := _next("crescent") as MeshInstance3D
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt)
	m.set_instance_shader_parameter(&"tint", color)
	_animate(m, dur, func(k: float) -> void:
		m.global_transform = Transform3D(b.scaled_local(Vector3.ONE * radius * (0.88 + 0.22 * (1.0 - pow(1.0 - k, 2.0)))), pos)
		m.set_instance_shader_parameter(&"life", 1.0 - k)
		m.set_instance_shader_parameter(&"sweep", clampf(k * 5.0, 0.001, 1.0) if reveal else 0.0))

func impact(point: Vector3, dir: Vector3, kind: StringName, straw := true, tint := Color.TRANSPARENT) -> void:
	var c: Color = tint if tint.a > 0.0 else COLORS.get(kind, COLORS[&""])
	var heavy := kind in [&"heavy", &"starter"]
	_sprite("fx_impact", point, c, 0.35, 1.9 if heavy else (0.75 if kind == &"gun" else 1.25), 0.16 if heavy else 0.12)
	_sprite("fx_flare", point, c, 0.9 if heavy else 0.5, 2.4 if heavy else (0.8 if kind == &"gun" else 1.5), 0.14)
	if kind != &"gun": _sprite("fx_ring", point, c, 0.2, 2.1 if heavy else 1.3, 0.24, 1.4)
	_burst("sparks", point, (dir + Vector3(0, 0.45, 0)), c, 1.0 if heavy else (0.35 if kind == &"gun" else 0.6))
	if straw: _burst("straw", point, dir + Vector3(0, 0.7, 0), Color(0.62, 0.47, 0.22), 1.0 if heavy else (0.3 if kind == &"gun" else 0.55))
	if heavy and straw: _burst("smoke", point, dir, Color(0.75, 0.68, 0.58), 0.7)
	light(point - dir * 0.3, c, 5.0 if heavy else 2.5, 6.0 if heavy else 4.0, 0.16)

func ground_slam(pos: Vector3, color: Color, power := 1.0) -> void:
	_sprite("fx_ring", pos + Vector3(0, 0.05, 0), color, 0.6, 5.0 * power, 0.42, 1.6, true)
	_burst("smoke", pos + Vector3(0, 0.15, 0), Vector3.UP, Color(0.6, 0.62, 0.68), 1.0)
	_burst("drops", pos + Vector3(0, 0.03, 0), Vector3.UP, Color(1, 1, 1), 1.0)
	_burst("sparks", pos + Vector3(0, 0.1, 0), Vector3.UP, color, 0.8)
	light(pos + Vector3(0, 0.6, 0), color, 4.0 * power, 7.0, 0.22)

# --- pistolas ------------------------------------------------------------------------
func shot(from: Vector3, to: Vector3, kind: StringName, normal: Vector3) -> void:
	var c := Color("ffe2a0")
	var b := _next("beam") as MeshInstance3D
	b.set_instance_shader_parameter(&"tint", c)
	b.set_instance_shader_parameter(&"width", 0.018)
	var d := to - from
	_animate(b, 0.085, func(k: float) -> void:
		b.set_instance_shader_parameter(&"p0", from + d * minf(k * 0.9, 0.85))
		b.set_instance_shader_parameter(&"p1", to)
		b.set_instance_shader_parameter(&"life", 1.0 - k))
	_sprite("fx_flare", from, Color("ffc46a"), 0.35, 0.85, 0.055)
	_sprite("fx_impact", from, Color("ffb050"), 0.18, 0.50, 0.050)
	light(from, Color("ffb765"), 3.2, 5.5, 0.07)
	if kind == &"world":
		_sprite("fx_flare", to, c, 0.2, 0.55, 0.09)
		_burst("sparks", to, normal + Vector3(0, 0.2, 0), Color("ffcf80"), 0.4)

func casing(pos: Vector3, vel: Vector3) -> void:
	if not _built: build()
	var best := _casings[0]
	for c in _casings:
		if c.life < best.life: best = c
	var n: MeshInstance3D = best.node
	n.visible = true
	n.global_position = pos
	n.scale = Vector3.ONE * 1.25
	best.v = vel
	best.w = Vector3(randf_range(-22, 22), randf_range(-22, 22), randf_range(-22, 22))
	best.life = 2.4
	best.hits = 0

func _tick_casings(delta: float) -> void:
	for c in _casings:
		if c.life <= 0.0: continue
		c.life -= delta
		var n: MeshInstance3D = c.node
		if c.life <= 0.0:
			n.visible = false
			continue
		if c.hits >= 3: continue
		c.v.y -= 11.0 * delta
		n.global_position += c.v * delta
		n.global_basis = Basis.from_euler(c.w * delta) * n.global_basis
		var floor_y := 0.172 if absf(n.global_position.x) > 13.1 else 0.012
		if n.global_position.y < floor_y and c.v.y < 0.0:
			n.global_position.y = floor_y
			c.hits += 1
			c.v = Vector3(c.v.x * 0.5, -c.v.y * 0.38, c.v.z * 0.5)
			c.w *= 0.5
			if c.hits == 1: Sfx.play(&"casing", n.global_position)

# --- onda carmesim ---------------------------------------------------------------------
func launch_wave(combat: Combat, pos: Vector3, dir: Vector3, a: AttackData) -> void:
	var m := _next("crescent") as MeshInstance3D
	var yaw := atan2(-dir.x, -dir.z)
	m.set_instance_shader_parameter(&"tint", a.color)
	m.set_instance_shader_parameter(&"sweep", 0.0)
	m.set_instance_shader_parameter(&"life", 1.0)
	var l := _next("light") as OmniLight3D
	l.light_color = a.color
	l.omni_range = 7.0
	l.light_energy = 5.0
	_waves.append({"node": m, "light": l, "pos": pos, "v": dir * 22.0, "life": 0.85, "basis": Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, 0.42), "scale": 1.15, "hit": [], "combat": combat, "a": a, "tick": 0.0})
	Sfx.play(&"wave", pos)

func _tick_waves(delta: float) -> void:
	for i in range(_waves.size() - 1, -1, -1):
		var w := _waves[i]
		w.life -= delta
		w.pos += w.v * delta
		w.scale += 1.2 * delta
		var m: MeshInstance3D = w.node
		m.visible = true
		m.global_transform = Transform3D((w.basis as Basis).scaled_local(Vector3.ONE * float(w.scale)), w.pos)
		m.set_instance_shader_parameter(&"life", clampf(w.life / 0.3, 0.0, 1.0))
		var l: OmniLight3D = w.light
		l.visible = true
		l.global_position = w.pos + Vector3(0, -0.2, 0)
		l.light_energy = 5.0 * clampf(w.life / 0.3, 0.0, 1.0)
		w.tick -= delta
		if w.tick <= 0.0:
			w.tick = 0.05
			_burst("sparks", Vector3(w.pos.x, 0.05, w.pos.z), Vector3.UP - (w.v as Vector3) * 0.03, w.a.color, 0.5)
		var c: Combat = w.combat
		for t in c.targets():
			if t in w.hit: continue
			if (w.pos as Vector3).distance_to(t.global_position + Vector3(0, 1.15 + t.height, 0)) <= 1.7 + t.radius:
				w.hit.append(t)
				# dano fixo no original: a onda nao escala com a arma
				c.apply_hit(t, w.a.damage, w.a.kind, w.a.lift, t.hit_point(w.pos), (w.v as Vector3).normalized())
		if w.life <= 0.0:
			m.visible = false
			l.visible = false
			_waves.remove_at(i)

# --- movimento ---------------------------------------------------------------------------
func splash(pos: Vector3, strength: float) -> void:
	_sprite("fx_ring", pos + Vector3(0, 0.02, 0), Color(0.45, 0.55, 0.75, 0.35 + 0.4 * strength), 0.15, 0.5 + 1.4 * strength, 0.35, 1.3, true)
	_burst("drops", pos + Vector3(0, 0.03, 0), Vector3.UP, Color.WHITE, clampf(strength, 0.15, 1.0))

func air_ring(pos: Vector3) -> void:
	_sprite("fx_ring", pos, Color(0.55, 0.75, 1.0, 0.8), 0.3, 1.9, 0.28, 1.2, true)
	light(pos, Color(0.5, 0.7, 1.0), 1.6, 4.0, 0.2)

func dummy_landed(pos: Vector3, strength: float) -> void:
	_burst("smoke", Vector3(pos.x, 0.1, pos.z), Vector3.UP, Color(0.6, 0.6, 0.64), strength * 0.7)
	_burst("drops", Vector3(pos.x, 0.03, pos.z), Vector3.UP, Color.WHITE, strength)
	_burst("straw", pos + Vector3(0, 0.4, 0), Vector3.UP, Color(0.62, 0.47, 0.22), strength * 0.5)
	Sfx.play(&"dummy_land", pos, linear_to_db(0.4 + 0.6 * strength))

## Corpo de inimigo batendo no chao depois de voar.
func body_fell(pos: Vector3, strength: float, big: bool) -> void:
	_burst("smoke", Vector3(pos.x, pos.y + 0.1, pos.z), Vector3.UP, Color(0.5, 0.5, 0.54), strength * (1.0 if big else 0.6))
	_burst("drops", Vector3(pos.x, pos.y + 0.03, pos.z), Vector3.UP, Color.WHITE, strength)
	_sprite("fx_ring", pos + Vector3(0, 0.03, 0), Color(0.5, 0.6, 0.8, 0.5), 0.3, 2.4 if big else 1.5, 0.35, 1.3, true)
	Sfx.play(&"body_fall_big" if big else &"body_fall", pos, linear_to_db(0.4 + 0.6 * strength))

func embers(pos: Vector3) -> void:
	_burst("embers", pos, Vector3.FORWARD, Color(1, 0.6, 0.3))
	light(pos, Color(1.0, 0.4, 0.15), 2.4, 4.5, 0.5)

func death_burst(pos: Vector3) -> void:
	_burst("straw", pos, Vector3.UP, Color(0.62, 0.47, 0.22), 1.0)
	_burst("straw", pos + Vector3(0, 0.4, 0), Vector3.UP, Color(0.55, 0.42, 0.2), 1.0)
	_burst("smoke", pos, Vector3.UP, Color(0.75, 0.68, 0.58), 1.0)

# --- pos-imagens ---------------------------------------------------------------------------
## Copias leves do heroi (compartilham as malhas); so' a pose e' copiada a cada uso.
func build_ghosts(p: Player) -> void:
	for g in _ghosts: (g.root as Node).queue_free()
	_ghosts.clear()
	var mat: Material = load("res://materials/ghost.tres")
	for i in 7:
		var r := Node3D.new()
		r.name = "Fantasma%d" % i
		r.visible = false
		add_child(r)
		var h := HeroVisual.HERO.instantiate()
		r.add_child(h)
		var sk: Skeleton3D = h.get_node("HeroRig/Skeleton3D")
		var ms := {}
		for m: MeshInstance3D in sk.find_children("*", "MeshInstance3D", false):
			m.material_override = mat
			m.layers = LAYER
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.lod_bias = 0.35
			ms[String(m.name)] = m
		_ghosts.append({"root": r, "sk": sk, "meshes": ms})
	if p == null: return

func afterimage(p: Player, color := Color("6ea8ff"), dur := 0.26) -> void: phantom(p, p.visual.global_transform, color, dur)

## Pos-imagem em qualquer lugar da praca, com a pose atual do heroi.
func phantom(p: Player, at: Transform3D, color: Color, dur: float) -> void:
	if _ghosts.is_empty(): build_ghosts(p)
	_ghost_i = (_ghost_i + 1) % _ghosts.size()
	var g := _ghosts[_ghost_i]
	var r: Node3D = g.root
	var sk: Skeleton3D = g.sk
	var src := p.visual.skeleton
	r.global_transform = at
	for b in src.get_bone_count():
		sk.set_bone_pose_position(b, src.get_bone_pose_position(b))
		sk.set_bone_pose_rotation(b, src.get_bone_pose_rotation(b))
	var show := {}
	for m in p.visual.visible_meshes: show[String(m.name)] = true
	for n: String in g.meshes:
		var m: MeshInstance3D = g.meshes[n]
		m.visible = show.has(n) and not (n.begins_with("eyes") or n.begins_with("lash") or n.begins_with("brow"))
		if m.visible: m.set_instance_shader_parameter(&"tint", color)
	r.visible = true
	for i in range(_items.size() - 1, -1, -1):
		if _items[i].node == r: _items.remove_at(i)
	_animate(r, dur, func(k: float) -> void:
		for m: MeshInstance3D in g.meshes.values():
			if m.visible: m.set_instance_shader_parameter(&"life", 1.0 - k))

## Mostra um de cada efeito diante da camera para compilar os shaders antes do jogo comecar.
func warm_up(cam: Camera3D, p: Player) -> void:
	build()
	var o := cam.global_position - cam.global_basis.z * 5.0
	impact(o, Vector3.FORWARD, &"heavy")
	shot(o, o + Vector3(1, 0, 0), &"world", Vector3.UP)
	crescent(o, 0.0, 0.3, 1.0, COLORS[&"heavy"], 0.2)
	splash(o, 1.0)
	embers(o)
	casing(o, Vector3.ZERO)
	afterimage(p)

## Apaga tudo na hora, inclusive particulas ja emitidas e capsulas no chao.
func clear() -> void:
	for it in _items: (it.node as Node3D).visible = false
	_items.clear()
	for id: String in _pools:
		for n: Node3D in _pools[id]: n.visible = false
	for c in _casings:
		c.life = 0.0
		(c.node as Node3D).visible = false
	for w in _waves:
		(w.node as Node3D).visible = false
		(w.light as Node3D).visible = false
	_waves.clear()
