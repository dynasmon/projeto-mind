extends Node3D
## Autoload "SpellFx": magias, mortes em sombra, avisos de perigo e especiais.
## Tudo sai de reservas: um efeito pega um no' livre, anima por `fn(handle, k)` e devolve no fim.

const LAYER := 4
const MOON := Color("a9c8ff")
const BLOOD := Color("ff1c34")
const STORM := Color("a865ff")
const HEX := Color("5fe63c")
const SHADE := Color("5468ff")
const SHAPES := "res://assets/magic/shapes.glb"
const SKULL := 1.35                       ## escala da caveira lancada pelo xama
## Particulas: quantidade, vida, malha/material e movimento. Cores e forca vem de quem chama.
const EMIT := {
	"mote": {"n": 34, "life": 1.3, "size": Vector2(0.045, 0.045), "mat": "fx_particle", "shape": 0.6, "dir": Vector3.UP, "spread": 40.0, "v": Vector2(0.4, 2.2), "g": Vector3(0, 0.8, 0), "turb": 1.2, "burst": 0.8},
	"flame": {"n": 14, "life": 0.85, "size": Vector2(1.0, 1.0), "mat": "wisp_fire", "shape": 0.35, "dir": Vector3.UP, "spread": 55.0, "v": Vector2(0.6, 2.4), "g": Vector3(0, 1.8, 0), "scale": [0.55, 1.5], "spin": 90.0, "burst": 0.85},
	"shade": {"n": 14, "life": 1.25, "size": Vector2(1.1, 1.1), "mat": "wisp_shade", "shape": 0.4, "dir": Vector3.UP, "spread": 60.0, "v": Vector2(0.4, 1.8), "g": Vector3(0, 1.3, 0), "scale": [0.6, 1.7], "spin": 70.0, "burst": 0.7},
	"wake": {"n": 26, "life": 0.60, "size": Vector2(0.42, 0.42), "mat": "wisp_shade", "shape": 0.10, "dir": Vector3.UP, "spread": 80.0, "v": Vector2(0.1, 0.7), "g": Vector3(0, 0.7, 0), "scale": [0.75, 1.15], "spin": 120.0, "burst": 0.0},
	"lick": {"n": 22, "life": 0.42, "size": Vector2(0.40, 0.40), "mat": "wisp_fire", "shape": 0.12, "dir": Vector3.UP, "spread": 50.0, "v": Vector2(0.2, 1.1), "g": Vector3(0, 1.4, 0), "scale": [0.95, 0.45], "spin": 160.0, "burst": 0.2},
	"miasma": {"n": 24, "life": 1.15, "size": Vector2(0.85, 0.85), "mat": "wisp_shade", "shape": 0.5, "dir": Vector3.UP, "spread": 42.0, "v": Vector2(0.5, 2.8), "g": Vector3(0, 1.1, 0), "scale": [0.55, 1.5], "spin": 80.0, "burst": 0.75},
	"blood": {"n": 26, "life": 0.75, "size": Vector2(0.050, 0.12), "mat": "blood", "shape": 0.06, "dir": Vector3.FORWARD, "spread": 38.0, "v": Vector2(2.2, 7.5), "g": Vector3(0, -13, 0), "align": true, "shrink": true, "burst": 1.0},
	"petal": {"n": 26, "life": 1.9, "size": Vector2(0.085, 0.11), "mat": "petal", "shape": 0.5, "dir": Vector3.UP, "spread": 85.0, "v": Vector2(1.2, 4.2), "g": Vector3(0, -1.6, 0), "turb": 2.2, "spin": 260.0, "tumble": true, "damp": 2.2, "burst": 0.95},
	"feather": {"n": 14, "life": 2.4, "mesh": "pena", "mat": "raven_flat", "shape": 0.6, "dir": Vector3.UP, "spread": 90.0, "v": Vector2(0.8, 3.0), "g": Vector3(0, -1.1, 0), "turb": 1.6, "spin": 160.0, "tumble": true, "damp": 2.0, "scale": [1.0, 1.0], "burst": 0.95},
	"raven": {"n": 12, "life": 1.15, "mesh": "corvo", "mat": "raven", "shape": 0.45, "dir": Vector3(0, 0.55, -1), "spread": 60.0, "v": Vector2(6.0, 12.0), "g": Vector3(0, 2.0, 0), "face": true, "scale": [0.75, 0.6], "burst": 0.85},
	"glass": {"n": 20, "life": 1.2, "mesh": "caco_b", "mat": "glass", "shape": 0.35, "dir": Vector3.UP, "spread": 75.0, "v": Vector2(2.0, 7.0), "g": Vector3(0, -9, 0), "spin": 420.0, "tumble": true, "scale": [0.34, 0.2], "burst": 1.0},
	"debris": {"n": 16, "life": 1.1, "mesh": "pedra", "mat": "rubble", "shape": 0.5, "dir": Vector3.UP, "spread": 48.0, "v": Vector2(2.5, 8.0), "g": Vector3(0, -15, 0), "spin": 500.0, "tumble": true, "scale": [1.0, 0.7], "burst": 1.0},
	"suck": {"n": 46, "life": 0.85, "size": Vector2(0.030, 0.26), "mat": "fx_particle", "ring": 1.0, "dir": Vector3.ZERO, "spread": 180.0, "v": Vector2(0.0, 0.1), "g": Vector3.ZERO, "radial": -7.0, "align": true, "burst": 0.0},
	"bolt_spark": {"n": 22, "life": 0.38, "size": Vector2(0.018, 0.22), "mat": "fx_particle", "shape": 0.08, "dir": Vector3.UP, "spread": 110.0, "v": Vector2(3.0, 10.0), "g": Vector3(0, -9, 0), "align": true, "shrink": true, "burst": 1.0},
}

var _free := {}
var _live: Array[FxHandle] = []
var _built := false
var _mesh := {}
var _mats := {}
var _tubes: CylinderMesh
var _strip: ArrayMesh
var _box: BoxMesh
var _quad: QuadMesh
var _plane: PlaneMesh
var _ball: SphereMesh
var _orbs: Array[Dictionary] = []         ## essencias voando para o jogador
var quality := 1.0                        ## fracao das particulas (nivel grafico)

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 21

# --- montagem --------------------------------------------------------------------------
func build() -> void:
	if _built: return
	_built = true
	var src: Node = (load(SHAPES) as PackedScene).instantiate()
	for m: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false): _mesh[String(m.name)] = m.mesh
	src.free()
	_mesh["pedra"] = _stone(0.075)
	_tubes = CylinderMesh.new()
	_tubes.top_radius = 1.0
	_tubes.bottom_radius = 1.0
	_tubes.height = 1.0
	_tubes.radial_segments = 28
	_tubes.rings = 1
	_tubes.cap_top = false
	_tubes.cap_bottom = false
	_quad = QuadMesh.new()
	_plane = PlaneMesh.new()
	_plane.size = Vector2(2, 2)
	_box = BoxMesh.new()
	_box.size = Vector3(2, 1.4, 2)
	_ball = SphereMesh.new()
	_ball.radius = 1.0
	_ball.height = 2.0
	_ball.radial_segments = 28
	_ball.rings = 14
	_strip = _make_strip(40)
	for k: Array in [["sigil", 5], ["mark", 10], ["pillar", 6], ["bolt", 26], ["orb", 6], ["skull", 5], ["ghost", 2], ["eclipse", 2], ["shock", 5], ["shock_flat", 6], ["light", 8], ["moon", 6], ["lance", 7], ["spire", 1], ["thorns", 4], ["chain", 6], ["ribbon", 10], ["hand", 1], ["beam", 3]]:
		for i in int(k[1]): _give(k[0], _make(k[0]))
	for id: String in EMIT:
		for i in (5 if id in ["blood", "shade"] else 3): _give("p:" + id, _make("p:" + id))

func _mat(id: String) -> Material:
	if not _mats.has(id): _mats[id] = load("res://materials/%s.tres" % id)
	return _mats[id]

func _make(kind: String) -> Node3D:
	if kind.begins_with("p:"): return _make_particles(EMIT[kind.substr(2)])
	match kind:
		"sigil": return _shape(_box, "sigil")
		"mark": return _shape(_box, "ground_mark")
		"pillar": return _shape(_tubes, "pillar")
		"bolt": return _wide(_shape(_strip, "bolt"))
		"beam": return _wide(_shape(_quad, "beam"))
		"orb": return _shape(_ball, "orb")
		"skull": return _shape(_mesh["caveira"], "fx_skull")
		"ghost": return _shape(_mesh["caveira"], "ghost")
		"eclipse": return _wide(_shape(_quad, "eclipse"))
		"shock": return _shape(_quad, "shock")
		"shock_flat": return _shape(_plane, "shock")
		"moon": return _shape(_mesh["lua"], "fx_moon")
		"lance": return _shape(_mesh["lanca"], "fx_lance")
		"spire": return _multi([_mesh["pinaculo"]], "fx_spire", 46)
		"thorns": return _multi([_mesh["espinho_a"], _mesh["espinho_b"], _mesh["espinho_c"]], "fx_thorn", 14)
		"chain": return _multi([_mesh["elo"]], "fx_chain", 34)
		"ribbon": return Ribbon.new_in(self, _mat("ribbon"))
		"hand": return _make_hand()
		"light":
			var l := OmniLight3D.new()
			l.omni_attenuation = 1.2
			l.shadow_enabled = false
			l.light_specular = 0.6
			l.visible = false
			add_child(l)
			return l
	return null

## Lasca de calcamento: esfera grosseira aparada por planos sorteados, com as faces chapadas.
func _stone(size: float) -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 9
	ball.rings = 5
	var a := ball.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var cuts: Array[Plane] = []
	for i in 10: cuts.append(Plane(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf_range(0.42, 0.78)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i: int in a[Mesh.ARRAY_INDEX] as PackedInt32Array:
		var p := v[i]
		for c in cuts: p -= c.normal * maxf(0.0, c.distance_to(p))
		st.add_vertex(p * Vector3(1.15, 0.72, 0.9) * size)
	st.generate_normals()
	return st.commit()

func _shape(mesh: Mesh, mat: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _mat(mat)
	m.layers = LAYER
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	add_child(m)
	return m

## Malhas que o shader estica pelo mundo: o motor nao sabe o tamanho real delas.
func _wide(m: MeshInstance3D) -> MeshInstance3D:
	m.custom_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
	return m

func _multi(meshes: Array, mat: String, n: int) -> Node3D:
	var root := Node3D.new()
	root.visible = false
	add_child(root)
	for mesh: Mesh in meshes:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = n
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mat(mat)
		mi.layers = LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-16, -3, -16), Vector3(32, 14, 32))
		root.add_child(mi)
	return root

func _make_strip(n: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n + 1:
		for j in 2:
			st.set_uv(Vector2(j, float(i) / n))
			st.add_vertex(Vector3(j - 0.5, float(i) / n, 0))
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

func _make_particles(d: Dictionary) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	p.amount = d.n
	p.lifetime = d.life
	p.one_shot = true
	p.emitting = false
	p.explosiveness = d.burst
	p.layers = LAYER
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-9, -4, -9), Vector3(18, 13, 18))
	if d.has("ring"):
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
		m.emission_sphere_radius = d.ring
	else:
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = d.shape
	m.direction = d.dir if d.dir != Vector3.ZERO else Vector3.UP
	m.spread = d.spread
	m.initial_velocity_min = d.v.x
	m.initial_velocity_max = d.v.y
	m.gravity = d.g
	if d.has("radial"):
		m.radial_accel_min = d.radial * 1.2
		m.radial_accel_max = d.radial * 0.7
	if d.has("damp"):
		m.damping_min = d.damp * 0.7
		m.damping_max = d.damp * 1.3
	if d.has("spin"):
		m.angle_min = -180.0
		m.angle_max = 180.0
		m.angular_velocity_min = -d.spin
		m.angular_velocity_max = d.spin
	if d.has("tumble"):
		m.particle_flag_rotate_y = true
		m.use_rotation_3d = true
		m.rotation_3d_min = Vector3(-180, -180, -180)
		m.rotation_3d_max = Vector3(180, 180, 180)
		m.use_rotation_velocity_3d = true
		m.rotation_velocity_3d_min = Vector3(-1, -1, -1) * d.spin
		m.rotation_velocity_3d_max = Vector3(1, 1, 1) * d.spin
	m.particle_flag_align_y = d.has("align")
	if d.has("face"): p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	if d.has("turb"):
		m.turbulence_enabled = true
		m.turbulence_noise_strength = d.turb
		m.turbulence_noise_scale = 3.2
	var sc: Array = d.get("scale", [1.0, 1.0])
	m.scale_min = 0.6
	m.scale_max = 1.3
	m.scale_curve = _curve([Vector2(0, sc[0]), Vector2(0.7, lerpf(sc[0], sc[1], 0.7)), Vector2(1, 0.0 if d.has("shrink") else sc[1])])
	m.color_ramp = _gradient([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.0)], [0.0, 0.55, 1.0])
	p.process_material = m
	if d.has("mesh"):
		var ms: Mesh = _mesh[d.mesh]
		p.draw_pass_1 = ms
		p.material_override = _mat(d.mat)
	else:
		var q := QuadMesh.new()
		q.size = d.size
		q.material = _mat(d.mat)
		p.draw_pass_1 = q
	p.visible = false
	add_child(p)
	return p

# --- reservas --------------------------------------------------------------------------
func _give(kind: String, n: Node3D) -> void:
	n.visible = false
	(_free.get_or_add(kind, []) as Array).append(n)

func _take(kind: String) -> Node3D:
	if not _built: build()
	var a: Array = _free.get_or_add(kind, [])
	return a.pop_back() if not a.is_empty() else _make(kind)

const PURE: Array[String] = ["bolt", "sigil", "shock", "shock_flat"]

func _play(kind: String, dur: float, fn := Callable(), hold := false) -> FxHandle:
	var h := FxHandle.new()
	h.kind = kind
	h.node = _take(kind)
	if kind in PURE: put(h, &"pure", 0.0)      # o uso anterior pode ter pedido a cor pura
	h.node.visible = true
	h.dur = maxf(dur, 0.01)
	h.fn = fn
	h.hold = hold
	_live.append(h)
	if fn.is_valid(): fn.call(h, 0.0)
	return h

## Encerra um efeito preso (circulo de aviso, orbe, corrente...). Pode ser chamado mais de uma vez.
func release(h: Variant, fade := 0.0) -> void:
	if h == null or not (h as FxHandle).alive: return
	var x := h as FxHandle
	for p: FxHandle in x.parts: release(p, fade)
	if fade > 0.0 and x.fn.is_valid():
		x.hold = false
		x.t = 0.0
		x.dur = fade
		x.data.fading = true
		return
	_drop(x)

func _drop(h: FxHandle) -> void:
	if not h.alive: return
	h.alive = false
	h.fn = Callable()                       # a funcao costuma guardar o proprio efeito: solta o ciclo
	_live.erase(h)
	if h.node is GPUParticles3D: (h.node as GPUParticles3D).emitting = false
	if h.node is Ribbon: (h.node as Ribbon).wipe()
	if h.node is MeshInstance3D and h.kind in ["shock", "moon", "lance"]: h.node.basis = Basis.IDENTITY
	_give(h.kind, h.node)

func _process(delta: float) -> void:
	for i in range(_live.size() - 1, -1, -1):
		if i >= _live.size(): continue
		var h := _live[i]
		h.t += delta
		var k := h.t / h.dur
		if not h.hold and k >= 1.0:
			_drop(h)
			continue
		if h.fn.is_valid(): h.fn.call(h, k)
	_tick_essence(delta)

func clear() -> void:
	for h in _live.duplicate(): _drop(h)
	for o in _orbs: release(o.fx)
	_orbs.clear()

func put(h: FxHandle, id: StringName, v: Variant) -> void: (h.node as GeometryInstance3D).set_instance_shader_parameter(id, v)

static func _fade(h: FxHandle, k: float) -> float: return 1.0 - k if h.data.has("fading") else 1.0

# --- pecas -----------------------------------------------------------------------------
func burst(id: String, at: Vector3, dir := Vector3.UP, color := Color.WHITE, ratio := 1.0, reach := -1.0) -> FxHandle:
	var d: Dictionary = EMIT[id]
	var h := _play("p:" + id, float(d.life) * 1.15)
	var p := h.node as GPUParticles3D
	p.global_transform = Transform3D(Fx._basis_to(dir if absf(dir.normalized().y) < 0.99 else Vector3(0.02, 1, 0)) if d.dir.z != 0.0 else Basis.IDENTITY, at)
	var m := p.process_material as ParticleProcessMaterial
	m.color = color
	if reach > 0.0:
		if d.has("ring"): m.emission_sphere_radius = reach
		else: m.emission_sphere_radius = reach
	else:
		m.emission_sphere_radius = d.get("ring", d.get("shape", 0.3))
	p.one_shot = true
	p.explosiveness = d.burst
	p.amount_ratio = clampf(ratio * quality, 0.05, 1.0)
	p.restart()
	p.emitting = true
	return h

## Emissor continuo que acompanha quem chamou; termine com release().
func stream(id: String, at: Vector3, color := Color.WHITE, ratio := 1.0, reach := -1.0) -> FxHandle:
	var h := burst(id, at, Vector3.UP, color, ratio, reach)
	h.hold = true
	var p := h.node as GPUParticles3D
	p.one_shot = false
	p.explosiveness = 0.0
	p.restart()
	p.emitting = true
	return h

func light(at: Vector3, color: Color, energy: float, reach: float, dur: float) -> FxHandle:
	return _play("light", dur, func(h: FxHandle, k: float) -> void:
		var l := h.node as OmniLight3D
		if h.t == 0.0:
			l.global_position = at
			l.light_color = color
			l.omni_range = reach
		l.light_energy = energy * (1.0 - k) * (1.0 - k))

func lamp(at: Vector3, color: Color, energy: float, reach: float) -> FxHandle:
	var h := _play("light", 1.0, Callable(), true)
	var l := h.node as OmniLight3D
	l.global_position = at
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	return h

## Selo no chao. style: 0 lua, 1 sangue, 2 tempestade, 3 catedral. Abre em `open`, fica e se desfaz.
func sigil(at: Vector3, r: float, color: Color, style: int, dur: float, open := 0.25, spin := 0.6) -> FxHandle:
	return _play("sigil", dur, func(h: FxHandle, k: float) -> void:
		if h.t == 0.0:
			h.node.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * r), at)
			put(h, &"tint", color)
			put(h, &"style", float(style))
		put(h, &"open", clampf(h.t / open, 0.02, 1.0) if not h.data.has("fading") else 1.0)
		put(h, &"turn", h.t * spin)
		put(h, &"life", 1.0 - smoothstep(0.62, 1.0, k)))

func mark(at: Vector3, r: float, color: Color, mode: int, dur: float, open := 0.12) -> FxHandle:
	var seed_ := randf() * 40.0
	return _play("mark", dur, func(h: FxHandle, k: float) -> void:
		if h.t == 0.0:
			h.node.global_transform = Transform3D(Basis.from_scale(Vector3(r, 1.0, r)), Vector3(at.x, at.y, at.z))
			put(h, &"tint", color)
			put(h, &"mode", float(mode))
			put(h, &"seed", seed_)
		put(h, &"open", clampf(h.t / open, 0.05, 1.0))
		put(h, &"life", 1.0 - k))

func pillar(at: Vector3, r: float, h_: float, color: Color, dur: float, hard := 0.6, flow := 1.6, drop := 0.10) -> FxHandle:
	return _play("pillar", dur, func(h: FxHandle, k: float) -> void:
		var e := 1.0 - pow(1.0 - minf(k * 3.0, 1.0), 3.0)
		var w := r * (1.25 - 0.25 * e) * (1.0 - 0.75 * smoothstep(0.55, 1.0, k))
		h.node.global_transform = Transform3D(Basis.from_scale(Vector3(w, h_, w)), at + Vector3(0, h_ * 0.5, 0))
		if h.t == 0.0:
			put(h, &"tint", color)
			put(h, &"flow", flow)
			put(h, &"hard", hard)
		put(h, &"fall", clampf(h.t / maxf(drop, 0.001), 0.02, 1.0))
		put(h, &"life", 1.0 - smoothstep(0.35, 1.0, k)))

func bolt(a: Vector3, b: Vector3, color: Color, width := 0.09, dur := 0.18, jag := 0.16) -> FxHandle:
	return _play("bolt", dur, func(h: FxHandle, k: float) -> void:
		if h.t == 0.0:
			put(h, &"p0", a)
			put(h, &"p1", b)
			put(h, &"tint", color)
			put(h, &"width", width)
			put(h, &"jag", jag)
			put(h, &"seed", randf() * 60.0)
		put(h, &"life", 1.0 - k * k))

func shock(at: Vector3, r: float, dur: float, color: Color, force := 1.0, flat := true) -> FxHandle:
	return _play("shock_flat" if flat else "shock", dur, func(h: FxHandle, k: float) -> void:
		if flat: h.node.global_transform = Transform3D(Basis.from_scale(Vector3(r, 1, r)), at + Vector3(0, 0.10, 0))
		else:
			var cam := get_viewport().get_camera_3d()
			if cam: h.node.global_transform = Transform3D(cam.global_basis.orthonormalized().scaled(Vector3.ONE * r * 2.0), at)
		if h.t == 0.0:
			put(h, &"tint", color)
			put(h, &"force", force)
		put(h, &"k", 1.0 - pow(1.0 - k, 2.2)))

func ribbon(color: Color, width: float, points := 14) -> FxHandle:
	var h := _play("ribbon", 1.0, Callable(), true)
	(h.node as Ribbon).begin(color, width, points)
	return h

func flare(at: Vector3, color: Color, size := 1.6, dur := 0.16) -> void:
	Fx._sprite("fx_flare", at, color, size * 0.3, size, dur)
	Fx._sprite("fx_impact", at, color, size * 0.2, size * 0.75, dur * 0.85)

# --- mao do abismo ----------------------------------------------------------------------
## Antebraco e mao com esqueleto proprio. A pose sai de duas medidas: quanto subiu e quanto fechou.
func _make_hand() -> Node3D:
	var root := Node3D.new()
	root.visible = false
	add_child(root)
	var h: Node3D = (load("res://assets/magic/hand.glb") as PackedScene).instantiate()
	root.add_child(h)
	var sk := h.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for m: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
		m.layers = LAYER
		m.material_override = _mat("abyss")
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 8.0
	# leva o antebraco para a origem, de pe', com a palma virada para -Z
	var a := sk.get_bone_global_rest(sk.find_bone("lowerarm_r")).origin
	var w := sk.get_bone_global_rest(sk.find_bone("hand_r")).origin
	var y := (sk.get_bone_global_rest(sk.find_bone("middle_01_r")).origin - a).normalized()
	var across := (sk.get_bone_global_rest(sk.find_bone("index_01_r")).origin - sk.get_bone_global_rest(sk.find_bone("pinky_01_r")).origin)
	across = (across - y * across.dot(y)).normalized()
	h.transform = Transform3D(Basis(across, y, across.cross(y)), a).affine_inverse()
	root.set_meta("sk", sk)
	root.set_meta("hinge", across)
	root.set_meta("wrist", w.distance_to(a))
	var mat := _mat("abyss") as ShaderMaterial
	mat.set_shader_parameter(&"root_pos", a)
	mat.set_shader_parameter(&"root_dir", (w - a).normalized())
	mat.set_shader_parameter(&"root_len", w.distance_to(a) * 0.8)
	return root

func pose_hand(h: FxHandle, at: Vector3, yaw: float, rise: float, grip: float, life: float) -> void:
	const S := 13.0
	var sk: Skeleton3D = h.node.get_meta("sk")
	var hinge: Vector3 = h.node.get_meta("hinge")
	h.node.global_transform = Transform3D((Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.18 + 0.30 * grip)).scaled(Vector3.ONE * S), at + Vector3(0, -4.4 * (1.0 - rise) - 0.55, 0))
	for g: String in ["index", "middle", "ring", "pinky", "thumb"]:
		for q in 3:
			var b := sk.find_bone("%s_0%d_r" % [g, q + 1])
			if b < 0: continue
			var open_: float = [-0.42, 0.42, 0.30][q] if g != "thumb" else [-0.35, 0.10, 0.10][q]
			var shut: float = [0.95, 1.35, 0.95][q] if g != "thumb" else [0.35, 0.50, 0.60][q]
			var ax := sk.get_bone_global_rest(b).basis.orthonormalized().inverse() * hinge
			sk.set_bone_pose_rotation(b, sk.get_bone_rest(b).basis.get_rotation_quaternion() * Quaternion(ax.normalized(), lerpf(open_, shut, grip) + 0.05 * sin(h.t * 9.0 + q)))
	for m: MeshInstance3D in h.node.find_children("*", "MeshInstance3D", true, false):
		m.set_instance_shader_parameter(&"tint", STORM)
		m.set_instance_shader_parameter(&"life", life)

# --- perigo e inimigos -----------------------------------------------------------------
func danger(at: Vector3, r: float, dur: float, color: Color) -> FxHandle:
	var h := _play("sigil", dur, Callable(), true)
	h.node.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * r), at)
	put(h, &"tint", color)
	put(h, &"style", 4.0)
	put(h, &"open", 0.02)
	put(h, &"life", 1.0)
	put(h, &"turn", 0.0)
	return h

func move_danger(h: FxHandle, at: Vector3, k: float) -> void:
	if h == null or not h.alive: return
	h.node.global_position = at
	put(h, &"open", clampf(k, 0.02, 1.0))
	put(h, &"turn", h.t * 0.8)

func shockwave(at: Vector3, r: float, dur: float, color: Color) -> void:
	shock(at, r, dur, color, 1.6)
	mark(at, r * 0.42, color, 0, 2.6)
	burst("debris", at + Vector3(0, 0.1, 0), Vector3.UP, Color(0.10, 0.10, 0.11), 1.0, 0.9)
	Fx.ground_slam(at, color, 0.9)

## Caveira em chamas: olha para onde voa e deixa fumaca negra de borda verde.
func hex_orb(from: Vector3) -> FxHandle:
	var h := _play("skull", 1.0, Callable(), true)
	h.node.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * SKULL), from)
	put(h, &"tint", HEX)
	put(h, &"life", 1.0)
	var r := ribbon(HEX, 0.13, 14)
	(r.node as Ribbon).push(from)
	h.parts = [r, lamp(from, HEX, 1.6, 4.5), stream("wake", from, HEX, 1.0), stream("lick", from, HEX, 0.5)]
	return h

func move_orb(h: FxHandle, p: Vector3) -> void:
	if h == null or not h.alive: return
	var dir := p - h.node.global_position
	if dir.length_squared() > 0.00001 and absf(dir.normalized().y) < 0.99:
		var roll := Basis(Vector3.BACK, sin(Time.get_ticks_msec() * 0.011) * 0.22)
		h.node.global_basis = (Basis.looking_at(dir, Vector3.UP, true) * roll).scaled(Vector3.ONE * SKULL)
	h.node.global_position = p
	(h.parts[0].node as Ribbon).push(p)
	h.parts[1].node.global_position = p
	var tail := p - dir.normalized() * 0.26 + Vector3(0, 0.04, 0)      # as chamas nascem na nuca: o rosto fica limpo
	for i in [2, 3]: h.parts[i].node.global_position = tail

func hex_burst(at: Vector3) -> void:
	burst("miasma", at, Vector3.UP, HEX, 0.55, 0.15)
	burst("lick", at, Vector3.UP, HEX, 1.0, 0.25)
	burst("bolt_spark", at, Vector3.UP, HEX, 0.7)
	flare(at, HEX, 1.1)
	light(at, HEX, 3.0, 5.0, 0.25)

## Praga: o chao racha, a coluna sobe e uma assombracao sai de dentro dela.
func plague(at: Vector3, r: float) -> void:
	pillar(at, r * 0.95, 3.0, Color(0.10, 0.42, 0.06), 0.70, 0.35, 2.4, 0.06)
	pillar(at, r * 0.55, 4.0, Color(0.20, 0.72, 0.12), 0.48, 0.40, 3.6, 0.05)
	mark(at, r * 1.15, Color(0.30, 0.95, 0.18), 0, 2.4)
	ghost(at, r * 4.0, HEX, 0.95)
	burst("miasma", at + Vector3(0, 0.25, 0), Vector3.UP, HEX, 1.0, r * 0.7)
	burst("mote", at + Vector3(0, 0.3, 0), Vector3.UP, HEX, 1.0, r * 0.7)
	light(at + Vector3(0, 1, 0), HEX, 5.0, 7.0, 0.4)

## Caveira de fumaca que sobe encarando a camera e se desfaz.
func ghost(at: Vector3, size: float, color: Color, dur: float) -> FxHandle:
	var cam := get_viewport().get_camera_3d()
	var to := cam.global_position - at if cam else Vector3.BACK
	var face := Basis(Vector3.UP, atan2(to.x, to.z)) * Basis(Vector3.RIGHT, -0.12)
	return _play("ghost", dur, func(h: FxHandle, k: float) -> void:
		var e := 1.0 - pow(1.0 - k, 2.6)
		h.node.global_transform = Transform3D(face.scaled(Vector3.ONE * size * (0.62 + 0.55 * e)), at + Vector3(0, 0.2 + 2.1 * e, 0))
		if h.t == 0.0: put(h, &"tint", color)
		put(h, &"life", smoothstep(0.0, 0.10, k) * (1.0 - smoothstep(0.35, 1.0, k))))

## Corte em carne: sangue escuro no sentido do golpe e, nos fortes, uma poca no chao.
func wound(at: Vector3, dir: Vector3, ground: Vector3, strong: bool, ratio := 1.0) -> void:
	if not Settings.get_value("game/blood"):
		burst("shade", at, dir, SHADE, 0.35 * ratio, 0.1)
		return
	burst("blood", at, dir + Vector3(0, 0.45, 0), Color(0.10, 0.004, 0.010), (1.0 if strong else 0.55) * ratio)
	if strong: mark(ground + dir * randf_range(0.4, 1.0), randf_range(0.55, 0.95), Color(0.30, 0.01, 0.02), 1, 7.0, 0.2)

## O corpo vira sombra e se desfaz: fumaca negra de borda azul, brasas e penas.
func fade_to_shade(at: Vector3, tall: float) -> void:
	if tall > 1.6: burst("shade", at + Vector3(0, tall * 0.25, 0), Vector3.UP, SHADE, 1.0, tall * 0.30)
	else: burst("miasma", at + Vector3(0, tall * 0.25, 0), Vector3.UP, SHADE, 0.6, tall * 0.28)      # pouca: varios goblins caem juntos
	burst("mote", at + Vector3(0, tall * 0.3, 0), Vector3.UP, SHADE, 0.9, tall * 0.35)
	if tall > 1.6: burst("shade", at + Vector3(0, tall * 0.55, 0), Vector3.UP, SHADE, 0.9, tall * 0.28)
	light(at + Vector3(0, tall * 0.5, 0), SHADE, 1.6, tall * 2.6, 1.0)

# --- essencia: a vida que os mortos deixam -------------------------------------------------
func essence(from: Vector3, amount: float, player: Player) -> void:
	var h := _play("orb", 1.0, Callable(), true)
	h.node.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.085), from)
	put(h, &"tint", Color(1.0, 0.16, 0.22))
	put(h, &"dark", 0.25)
	put(h, &"life", 1.0)
	h.parts = [ribbon(Color(1.0, 0.12, 0.18), 0.07, 18)]
	_orbs.append({"p": from, "v": Vector3(randf_range(-2.5, 2.5), randf_range(3.5, 5.5), randf_range(-2.5, 2.5)), "t": 0.0, "amount": amount, "player": player, "fx": h})

func _tick_essence(delta: float) -> void:
	for i in range(_orbs.size() - 1, -1, -1):
		var o := _orbs[i]
		var p: Player = o.player
		o.t += delta
		var to := p.chest() - (o.p as Vector3)
		o.v = (o.v as Vector3).lerp(to.normalized() * (4.0 + 13.0 * float(o.t)), 1.0 - exp(-(1.2 + 4.5 * float(o.t)) * delta))
		o.p += o.v * delta
		var h: FxHandle = o.fx
		h.node.global_position = o.p
		(h.parts[0].node as Ribbon).push(o.p)
		if to.length() < 0.55 or o.t > 4.0:
			release(h)
			_orbs.remove_at(i)
			if p.alive:
				p.heal(o.amount)
				flare(p.chest(), Color(1.0, 0.2, 0.25), 0.7, 0.14)
				Sfx.play(&"essence", p.chest())

# --- aquecimento ---------------------------------------------------------------------------
## Um de cada diante da camera, atras da tela de carregamento: nenhum shader compila no meio da luta.
func warm_up(cam: Camera3D) -> void:
	var o := cam.global_position - cam.global_basis.z * 6.0
	var g := Vector3(o.x, 0, o.z)
	for i in 4: sigil(g, 1.5, MOON, i, 0.6)
	for i in 3: mark(g, 1.5, STORM, i, 0.6)
	pillar(g, 0.6, 5.0, MOON, 0.6)
	bolt(o, o + Vector3(2, 0, 0), STORM, 0.1, 0.6)
	shock(g, 2.0, 0.6, MOON)
	shock(o, 2.0, 0.6, MOON, 1.0, false)
	for id: String in EMIT: burst(id, o, Vector3.UP, MOON, 0.4)
	for kind: String in ["orb", "skull", "ghost", "eclipse", "moon", "lance"]:
		var h := _play(kind, 0.6)
		h.node.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.5), o)
	MageArt.impale(g, 1.5)
	var c := _play("chain", 0.6)
	c.node.global_position = g
	var s := _play("spire", 0.6)
	s.node.global_position = g
	MageArt._patch(s, [Transform3D.IDENTITY], [Color(0, 0, 0, 0)])
	var r := ribbon(MOON, 0.1)
	for i in 4: (r.node as Ribbon).push(o + Vector3(i * 0.3, 0, 0))
	r.hold = false
	r.dur = 0.6
	var hand := _play("hand", 0.6)
	pose_hand(hand, g, 0.0, 1.0, 0.5, 1.0)
