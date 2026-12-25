class_name World
extends Node3D
## Praca gotica: clima, relampagos, chamas e nivel de detalhe conforme a qualidade grafica.

signal lightning_struck(delay: float)

const RAIN_MAX := 5200
const SPLASH_MAX := 1400

@export_range(0.0, 1.0) var rain := 0.8:
	set(v):
		rain = v
		RenderingServer.global_shader_parameter_set(&"g_rain", v)
@export_range(0.0, 1.0) var wetness := 0.88:
	set(v):
		wetness = v
		RenderingServer.global_shader_parameter_set(&"g_wetness", v)

## Especial do mago: 0 noite normal, 1 a lua se apaga e so' o eclipse ilumina.
var eclipse := 0.0:
	set(v):
		if is_equal_approx(v, eclipse): return
		eclipse = v
		_apply_flash(_bolt)

var env: Environment
var flash_scale := 1.0           ## reduzido pela opcao de acessibilidade
var _bolt := 0.0                 ## energia atual do relampago
var _next_bolt := 9.0
var _time := 0.0
var _moon_energy := 1.0
var _ambient := 0.62
var _flames: Array[Node] = []
var _flame_base: Array[float] = []

@onready var moon: DirectionalLight3D = $Lua

func _ready() -> void:
	env = ($Ambiente as WorldEnvironment).environment
	_moon_energy = moon.light_energy
	_ambient = env.ambient_light_energy
	rain = rain
	wetness = wetness
	_fill($Chuva, RAIN_MAX, 11)
	_fill($Respingos, SPLASH_MAX, 23)
	_flames = get_tree().get_nodes_in_group("chama")
	for f: OmniLight3D in _flames: _flame_base.append(f.light_energy)

func _process(delta: float) -> void:
	_time += delta
	RenderingServer.global_shader_parameter_set(&"g_sky_time", _time)
	for i in _flames.size():
		var t := _time * 9.0 + i * 13.7
		var k := 0.82 + 0.10 * sin(t) + 0.07 * sin(t * 2.31 + 1.3) + 0.05 * sin(t * 4.7)
		(_flames[i] as OmniLight3D).light_energy = _flame_base[i] * k
	_next_bolt -= delta
	if _next_bolt <= 0.0:
		_next_bolt = randf_range(16.0, 34.0)
		strike()
	if _bolt > 0.001:
		_bolt = maxf(0.0, _bolt - delta * (2.6 + _bolt * 2.0))
		# um unico pulso com cauda: sem estroboscopio (seguranca para fotossensiveis)
		_apply_flash(_bolt)
	elif _bolt != 0.0:
		_bolt = 0.0
		_apply_flash(0.0)

func strike() -> void:
	_bolt = randf_range(0.65, 1.0) * flash_scale
	lightning_struck.emit(randf_range(0.5, 1.8))

func _apply_flash(v: float) -> void:
	RenderingServer.global_shader_parameter_set(&"g_flash", v)
	moon.light_energy = _moon_energy * (1.0 + v * 2.2) * (1.0 - 0.80 * eclipse)
	env.ambient_light_energy = _ambient * (1.0 + v * 1.7) * (1.0 - 0.55 * eclipse)      # clareia tambem os reflexos do chao molhado

## Preenche um MultiMesh com numeros aleatorios; todo o movimento acontece no shader.
func _fill(node: MultiMeshInstance3D, count: int, seed_value: int) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var buf := PackedFloat32Array()
	buf.resize(count * 16)
	for i in count:
		var o := i * 16
		buf[o] = 1.0
		buf[o + 5] = 1.0
		buf[o + 10] = 1.0
		for k in 4: buf[o + 12 + k] = rng.randf()
	mm.buffer = buf
	mm.custom_aabb = AABB(Vector3(-70, -5, -70), Vector3(140, 60, 140))
	node.multimesh = mm

func set_brightness(v: float) -> void:
	env.adjustment_enabled = true
	env.adjustment_brightness = v

## Aplica o nivel de qualidade (0 baixo .. 3 ultra). Chamado pelo autoload Settings.
func apply_quality(level: int, compat: bool) -> void:
	($Chuva as MultiMeshInstance3D).multimesh.visible_instance_count = [1500, 2800, 4200, RAIN_MAX][level]
	($Respingos as MultiMeshInstance3D).multimesh.visible_instance_count = [350, 700, 1100, SPLASH_MAX][level]
	var volumetric := level >= 2 and not compat
	env.volumetric_fog_enabled = volumetric
	env.ssao_enabled = level >= 1
	env.ssil_enabled = level >= 3 and not compat
	env.ssr_enabled = level >= 1 and not compat
	env.ssr_max_steps = [0, 24, 48, 72][level]
	for n: Node in get_tree().get_nodes_in_group("feixe_falso"): (n as Node3D).visible = not volumetric
	for n: Node in get_tree().get_nodes_in_group("luz_sombra"): (n as Light3D).shadow_enabled = level >= 2
	for n: Node in get_tree().get_nodes_in_group("luz_detalhe"): (n as Light3D).visible = level >= 1
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if level == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = [20.0, 26.0, 32.0, 40.0][level]
	var rose := get_tree().get_first_node_in_group("rosacea") as SpotLight3D
	if rose and compat:
		rose.light_projector = null
		rose.light_energy = 7.0
		rose.light_color = Color(1.0, 0.35, 0.30)
