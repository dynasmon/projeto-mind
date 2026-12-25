class_name BladeTrail
extends MeshInstance3D
## Rastro da lamina: fita gerada a partir das posicoes reais do fio durante o golpe.
## Entre dois quadros o arco e' reconstruido por interpolacao esferica em torno do tronco,
## entao a curva fica lisa mesmo com poucos quadros por golpe.

const LIFE := 0.20
const MAX_SAMPLES := 48
const COLUMNS := [0.0, 0.05, 0.16, 0.45, 1.0]

var _pts: Array[Dictionary] = []          ## {tip, base, c, t}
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

func begin(a: AttackData, w: WeaponData) -> void:
	if _pts.size() > 0: _pts.clear()
	_color = a.color
	_width = a.trail_width
	_from = w.blade_from
	_to = w.length * 0.99
	# so' o corte deixa rastro: a armada do golpe fica de fora
	var windup := a.duration * w.speed_mult * a.hit_fraction
	_emit_from = _clock + windup * 0.42
	_emit_until = _clock + windup + 0.13
	set_instance_shader_parameter(&"tint", _color)

func sample(blade: Transform3D, player: Player, active: bool) -> void:
	_clock += get_process_delta_time()
	if active and _clock >= _emit_from and _clock < _emit_until:
		var y := blade.basis.y.normalized()
		var c := player.get_global_transform_interpolated().origin + Vector3(0, 1.2, 0)
		_push({"tip": blade.origin + y * _to, "base": blade.origin + y * _from, "c": c, "t": _clock})
	while _pts.size() > 0 and _clock - float(_pts[0].t) > LIFE: _pts.pop_front()
	_rebuild()

func _push(s: Dictionary) -> void:
	if _pts.size() > 0:
		var p: Dictionary = _pts[-1]
		var a: Vector3 = p.tip - p.c
		var b: Vector3 = s.tip - s.c
		var steps := clampi(int(a.angle_to(b) / 0.13), 1, 14)
		for i in range(1, steps):
			var k := float(i) / steps
			var c: Vector3 = (p.c as Vector3).lerp(s.c, k)
			_pts.append({"tip": c + _arc(a, b, k), "base": c + _arc(p.base - p.c, s.base - s.c, k), "c": c, "t": lerpf(p.t, s.t, k)})
	_pts.append(s)
	while _pts.size() > MAX_SAMPLES * 2: _pts.pop_front()

static func _arc(a: Vector3, b: Vector3, k: float) -> Vector3:
	var la := a.length()
	var lb := b.length()
	if la < 0.01 or lb < 0.01: return a.lerp(b, k)
	return (a / la).slerp(b / lb, k) * lerpf(la, lb, k)

## Quatro colunas na largura: o fio fica fino e liso mesmo quando a fita abre em leque.
func _rebuild() -> void:
	_mesh.clear_surfaces()
	var n := _pts.size()
	if n < 3: return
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
	for i in n:
		var s: Dictionary = _pts[i]
		var age := clampf((_clock - float(s.t)) / LIFE, 0.0, 1.0)
		var u := float(i) / (n - 1)
		var tip: Vector3 = s.tip + (s.tip - s.c).normalized() * 0.05 * _width
		var base: Vector3 = tip.lerp(s.base, lerpf(0.30, 1.0, u))
		for j in w:
			var v: float = COLUMNS[j]
			verts[i * w + j] = tip.lerp(base, v)
			uvs[i * w + j] = Vector2(u, v)
			cols[i * w + j] = Color(age, u, 0.0, 1.0)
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
