class_name Portal
extends Node3D
## Portao de onde saem as hordas: um arco ogival de pedra negra, vertebras e correntes que brota do chao
## e se rasga num vortice. A cor diz a classificacao do portao. A frente e' -Z.

const RISE := 1.0                         ## segundos ate' o arco ficar de pe'
const TEAR := 0.75                        ## segundos ate' o vortice se abrir
const DEPTH := 6.6                        ## quanto o arco afunda quando fechado
const HALF := 1.55                        ## medidas do vao, iguais as da malha
const SPRING := 2.25

var color := Color("6aa8ff")
var _k := 0.0                             ## 0 enterrado .. 1 aberto
var _want := false
var _surge := 0.0
var _arch: MeshInstance3D
var _void: MeshInstance3D
var _mat: ShaderMaterial
var _lamp: OmniLight3D
var _wisps: Array[FxHandle] = []
var _arc_t := 0.0
var _hum: AudioStreamPlayer3D
static var _mesh: ArrayMesh

func _ready() -> void:
	var src: Node = (load("res://assets/magic/portal.glb") as PackedScene).instantiate()
	_arch = MeshInstance3D.new()
	_arch.mesh = (src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	src.free()
	_arch.material_override = load("res://materials/portal_stone.tres")
	_arch.layers = HeroVisual.DYNAMIC_LAYER
	_arch.rotation.y = PI                    # o cranio da malha olha para +Z
	add_child(_arch)
	if _mesh == null: _mesh = _make_void()
	_void = MeshInstance3D.new()
	_void.mesh = _mesh
	_mat = (load("res://materials/gate.tres") as ShaderMaterial).duplicate()
	_void.material_override = _mat
	_void.layers = HeroVisual.DYNAMIC_LAYER
	_void.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_void)
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0, 2.0, -1.4)
	_lamp.omni_range = 11.0
	_lamp.omni_attenuation = 1.1
	add_child(_lamp)
	_hum = AudioStreamPlayer3D.new()
	_hum.bus = &"Ambiente"
	_hum.unit_size = 5.0
	_hum.max_distance = 34.0
	_hum.position.y = 2.0
	if ResourceLoader.exists("res://assets/audio/ambience/portal.ogg"):
		_hum.stream = load("res://assets/audio/ambience/portal.ogg")
		(_hum.stream as AudioStreamOggVorbis).loop = true
	add_child(_hum)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_apply()
	visible = false
	set_process(false)

## Vao do arco como malha: UV2 guarda a posicao em metros e a cor de vertice, a distancia ate' o aro.
static func _make_void() -> ArrayMesh:
	var rr := HALF * 1.45
	var cx := rr - HALF
	var rim := PackedVector2Array()
	for i in 6: rim.append(Vector2(-HALF, SPRING * i / 5.0))
	var th := acos(cx / rr)
	for i in range(1, 11): rim.append(Vector2(cx - rr * cos(th * i / 10.0), SPRING + rr * sin(th * i / 10.0)))
	for i in range(rim.size() - 2, -1, -1): rim.append(Vector2(-rim[i].x, rim[i].y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector2(0, 1.95)
	var rings := 7
	for j in rings + 1:
		for p in rim:
			var q := p.lerp(mid, float(j) / rings)
			st.set_color(Color(float(j) / rings, 0, 0))
			st.set_uv2(q)
			st.set_normal(Vector3(0, 0, -1))
			st.add_vertex(Vector3(q.x, q.y, 0.0))
	var n := rim.size()
	for j in rings:
		for i in n - 1:
			var a := j * n + i
			for k: int in [a, a + 1, a + n, a + n, a + 1, a + n + 1]: st.add_index(k)
	return st.commit()

func set_color(c: Color) -> void:
	color = c
	_mat.set_shader_parameter(&"tint", c)
	_lamp.light_color = c

func is_open() -> bool: return _want
func ready_to_spawn() -> bool: return _want and _k >= 1.0

func open() -> void:
	if _want: return
	_want = true
	visible = true
	set_process(true)
	_surge = 1.0
	SpellFx.sigil(global_position, 3.4, color, 3, 4.0, 0.9, 0.5)
	SpellFx.mark(global_position, 3.0, color, 0, 5.0)
	SpellFx.burst("debris", global_position, Vector3.UP, Color(0.12, 0.11, 0.13), 1.0, 1.6)
	SpellFx.burst("shade", global_position + Vector3(0, 0.6, 0), Vector3.UP, color, 1.0, 1.3)
	Sfx.play(&"portal_open", global_position + Vector3(0, 2, 0))
	if _hum.stream: _hum.play(randf() * 2.0)

func close(now := false) -> void:
	_want = false
	if now:
		_k = 0.0
		_apply()
		visible = false
		set_process(false)
		_hum.stop()
		_drop_wisps()
	elif _k > 0.0: Sfx.play(&"portal_close", global_position + Vector3(0, 2, 0))

## Alguem atravessou: o vortice pulsa e solta fumaca.
func burst(tall: float) -> void:
	_surge = 1.0
	var at := global_position + Vector3(0, tall * 0.5, 0) - global_basis.z * 0.3
	SpellFx.burst("shade", at, Vector3.UP, color, 0.8, tall * 0.3)
	SpellFx.burst("mote", at, Vector3.UP, color, 0.6, tall * 0.4)
	Sfx.play(&"portal_step", at)

func _drop_wisps() -> void:
	for h in _wisps: SpellFx.release(h)
	_wisps.clear()

func _process(delta: float) -> void:
	_k = move_toward(_k, 1.0 if _want else 0.0, delta / (RISE + TEAR))
	_surge = maxf(0.0, _surge - delta * 1.7)
	_apply()
	if _want and _k >= 1.0:
		if _wisps.is_empty(): _wisps = [SpellFx.stream("shade", global_position + Vector3(0, 0.4, 0) - global_basis.z * 0.4, color, 0.5, 1.1), SpellFx.stream("mote", global_position + Vector3(0, 1.8, 0), color, 0.6, 1.4)]
		_arc_t -= delta
		if _arc_t <= 0.0:                     # descargas que correm pelo aro
			_arc_t = randf_range(0.10, 0.45)
			var s := 1.0 if randf() < 0.5 else -1.0
			var y := randf_range(0.2, 3.2)
			SpellFx.bolt(to_global(Vector3(s * HALF, y, -0.3)), to_global(Vector3(s * (HALF + randf_range(-0.9, 0.9)), y + randf_range(-1.2, 1.2), -0.5 - randf() * 0.6)), color, 0.035, 0.14, 0.24)
	elif not _want and not _wisps.is_empty(): _drop_wisps()
	if _k <= 0.0 and not _want:
		visible = false
		set_process(false)
		_hum.stop()

func _apply() -> void:
	var span := RISE + TEAR
	var up := clampf(_k * span / RISE, 0.0, 1.0)
	var tear := clampf((_k * span - RISE) / TEAR, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - up, 3.0)
	_arch.position.y = -DEPTH * (1.0 - e)
	if up < 1.0: _arch.position.x = 0.03 * sin(_k * 260.0) * (1.0 - up)      # treme enquanto rompe o chao
	_void.visible = tear > 0.0
	_mat.set_shader_parameter(&"open", tear)
	_mat.set_shader_parameter(&"surge", _surge * _surge)
	_lamp.light_energy = (3.4 * tear + 1.4 * up * (1.0 - tear)) * (1.0 + 0.9 * _surge)
