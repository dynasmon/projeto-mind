class_name BladeTrail
extends MeshInstance3D
## Rastro da lamina: fita gerada a partir das posicoes reais do fio durante o golpe.
## Em um quadro a espada varre dezenas de graus; entre as amostras a curva e' Catmull-Rom no tempo,
## entao o arco sai liso, sem quinas, mesmo com poucos quadros por golpe.

const LIFE := 0.20
const MIN_STEP := 0.04                    ## amostras mais proximas que isto (m) viram uma so': pausa de impacto e fps alto
const COLUMNS := [0.0, 0.05, 0.16, 0.45, 1.0]

class Sample:
	var tip: Vector3
	var base: Vector3
	var c: Vector3                        ## tronco: centro do arco
	var t: float

var _pts: Array[Sample] = []
var _mesh := ArrayMesh.new()
var _clock := 0.0
var _emit_from := 0.0
var _emit_until := 0.0
var _from := 0.3
var _to := 1.8
var _width := 1.0
var _color := Color.WHITE

func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mesh = _mesh
	layers = HeroVisual.DYNAMIC_LAYER
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 4.0
	material_override = load("res://materials/blade_trail.tres")

## `reach`: do punho a ponta da lamina. O comprimento da arma inclui o cabo e jogaria o rastro para fora da espada.
func begin(a: AttackData, w: WeaponData, reach: float) -> void:
	open(a.color, a.trail_width)
	_from = w.blade_from
	_to = reach
	# so' o corte deixa rastro: a armada do golpe fica de fora
	var windup := a.duration * w.speed_mult * a.hit_fraction
	_emit_from = _clock + windup * 0.42
	_emit_until = _clock + windup + 0.13

## Comeca um rastro agora, sem hora para acabar; `close` o solta.
func open(color: Color, width: float) -> void:
	_pts.clear()
	_color = color
	_width = width
	_emit_from = _clock
	_emit_until = INF
	set_instance_shader_parameter(&"tint", _color)

func close() -> void: _emit_until = minf(_emit_until, _clock)

func wipe() -> void:
	_pts.clear()
	_mesh.clear_surfaces()

func idle() -> bool: return _pts.is_empty() and _mesh.get_surface_count() == 0

func sample(blade: Transform3D, player: Player, active: bool) -> void:
	var y := blade.basis.y.normalized()
	sample_line(blade.origin + y * _from, blade.origin + y * _to, player.get_global_transform_interpolated().origin + Vector3(0, 1.2, 0), active)

## `c`: tronco de quem golpeia, o centro do arco.
func sample_line(base: Vector3, tip: Vector3, c: Vector3, active: bool) -> void:
	_clock += get_process_delta_time()
	if active and _clock >= _emit_from and _clock < _emit_until:
		var s := Sample.new()
		s.tip = tip
		s.base = base
		s.c = c
		s.t = _clock
		if _pts.size() > 1 and _pts[-2].tip.distance_squared_to(s.tip) < MIN_STEP * MIN_STEP: _pts[-1] = s
		else: _pts.append(s)
	while _pts.size() > 0 and _clock - _pts[0].t > LIFE: _pts.pop_front()
	_rebuild()

## Curva pelas amostras. A ponta e' interpolada em direcao e distancia ao tronco: assim o arco nao achata a 30 fps.
func _rebuild() -> void:
	_mesh.clear_surfaces()
	var last := _pts.size() - 1
	if last < 2: return
	var tips := PackedVector3Array()
	var bases := PackedVector3Array()
	var ages := PackedFloat32Array()
	for i in last:
		var a := _pts[i]
		var b := _pts[i + 1]
		var p := _pts[maxi(i - 1, 0)]
		var q := _pts[mini(i + 2, last)]
		var tb := b.t - a.t
		var tp := p.t - a.t
		var tq := q.t - a.t
		var va := a.tip - a.c
		var vb := b.tip - b.c
		var vp := p.tip - p.c
		var vq := q.tip - q.c
		var steps := clampi(ceili(va.angle_to(vb) / 0.13), 1, 14)
		for j in steps:
			var k := float(j) / steps
			var dir := va.normalized().cubic_interpolate_in_time(vb.normalized(), vp.normalized(), vq.normalized(), k, tb, tp, tq).normalized()
			var far := cubic_interpolate_in_time(va.length(), vb.length(), vp.length(), vq.length(), k, tb, tp, tq)
			tips.append(a.c.lerp(b.c, k) + dir * (far + 0.05 * _width))
			bases.append(a.base.cubic_interpolate_in_time(b.base, p.base, q.base, k, tb, tp, tq))
			ages.append(_clock - lerpf(a.t, b.t, k))
	var head := _pts[last]
	tips.append(head.tip + (head.tip - head.c).normalized() * 0.05 * _width)
	bases.append(head.base)
	ages.append(_clock - head.t)
	_build(tips, bases, ages)

## Cinco colunas na largura: o fio fica fino e liso mesmo quando a fita abre em leque.
func _build(tips: PackedVector3Array, bases: PackedVector3Array, ages: PackedFloat32Array) -> void:
	var n := tips.size()
	var w := COLUMNS.size()
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	verts.resize(n * w)
	uvs.resize(n * w)
	cols.resize(n * w)
	idx.resize((n - 1) * (w - 1) * 6)
	var k := 0
	var loose := clampf((_clock - _emit_until) / 0.05 + 0.4, 0.0, 1.0)
	for i in n:
		var age := clampf(ages[i] / LIFE, 0.0, 1.0)
		var u := float(i) / (n - 1)
		var tip := tips[i]
		var base := tip.lerp(bases[i], lerpf(0.30, 1.0, u))
		for j in w:
			var v: float = COLUMNS[j]
			verts[i * w + j] = tip.lerp(base, v)
			uvs[i * w + j] = Vector2(u, v)
			cols[i * w + j] = Color(age, u, loose, 1.0)
			if i < n - 1 and j < w - 1:
				var a := i * w + j
				idx[k] = a
				idx[k + 1] = a + 1
				idx[k + 2] = a + w
				idx[k + 3] = a + w
				idx[k + 4] = a + 1
				idx[k + 5] = a + w + 1
				k += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
