class_name CameraRig
extends Node3D
## Camera de terceira pessoa sobre o ombro. Distancias e limites do prototipo original,
## com colisao por esfera, tremor por trauma e modos de vitrine (inventario) e menu.

enum Mode { FOLLOW, SHOWCASE, MENU }

@export var distance := 5.2
@export var distance_crouch := 4.1
@export var distance_aim := 4.3
@export var shoulder := 0.55
@export var height_stand := 1.72
@export var height_crouch := 1.15
@export var pitch_min := -0.45
@export var pitch_max := 0.95
@export var follow_response := 16.0
@export var shake_decay := 1.4

const MOUSE_SENS := 0.0024
const STICK_SPEED := Vector2(3.1, 2.1)
const CAMERA_LAYER := 8
const RADIUS := 0.22

var yaw := 0.0
var pitch := 0.12
var mode := Mode.FOLLOW
var target: Player
var cam: Camera3D

var cine := 0.0                           ## 0..1: afasta, sobe e gira devagar nos especiais

var _pivot := Vector3.ZERO
var _dist := 5.2
var _height := 1.72
var _trauma := 0.0
var _shake_t := 0.0
var _noise := FastNoiseLite.new()
var _fov_kick := 0.0
var _fov := 62.0
var _dip := 0.0
var _dip_v := 0.0
var _showcase_yaw := 0.0
var _blend := 1.0                         ## transicao suave entre modos
var _blend_time := 0.55
var _from := Transform3D.IDENTITY
var _time := 0.0
var _sphere := SphereShape3D.new()
var _key: SpotLight3D                     ## luz principal e contraluz da vitrine
var _rim: SpotLight3D
var _fill: DirectionalLight3D             ## em jogo: preenchimento e contraluz de todos os personagens
var _back: DirectionalLight3D

func _ready() -> void:
	top_level = true
	process_priority = 10                  # depois do jogador
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.near = 0.06
	cam.far = 260.0
	add_child(cam)
	cam.current = true
	_key = _studio_light(Color(1.0, 0.90, 0.80))
	_rim = _studio_light(Color(0.50, 0.68, 1.0))
	_fill = _stage_light(Color(1.0, 0.93, 0.86))
	_back = _stage_light(Color(0.46, 0.62, 1.0))
	_noise.frequency = 1.0
	_noise.seed = 9
	_sphere.radius = RADIUS

func _studio_light(c: Color) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = c
	l.light_energy = 0.0
	l.visible = false
	l.spot_range = 9.0
	l.spot_angle = 26.0
	l.spot_attenuation = 0.7
	l.spot_angle_attenuation = 0.8
	l.light_cull_mask = 5                  # so' personagem e chao; nao clareia os predios
	l.light_specular = 0.3                 # recorta a silhueta sem estourar o cabelo molhado
	add_child(l)
	return l

## Luz de palco: so' toca os personagens, sem sombra, sem nevoa e sem aparecer no ceu.
func _stage_light(c: Color) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.light_color = c
	l.light_energy = 0.0
	l.light_cull_mask = 4
	l.light_volumetric_fog_energy = 0.0
	l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(l)
	return l

## Luz de apoio do personagem: vitrine no inventario, contorno no menu e, em jogo,
## um recorte discreto que so' toca os dinamicos e mantem a silhueta legivel na noite.
func _update_studio(real: float) -> void:
	var play := mode == Mode.FOLLOW
	var level: Vector2 = {Mode.SHOWCASE: Vector2(3.4, 9.0), Mode.MENU: Vector2(1.5, 4.0), Mode.FOLLOW: Vector2(0.5, 3.0)}[mode]
	var k := 1.0 - exp(-4.0 * real)
	_key.light_energy = lerpf(_key.light_energy, level.x, k)
	_rim.light_energy = lerpf(_rim.light_energy, level.y, k)
	_fill.light_energy = lerpf(_fill.light_energy, 0.50 if play else 0.0, k)
	_back.light_energy = lerpf(_back.light_energy, 1.60 if play else 0.0, k)
	_key.visible = true
	_rim.visible = true
	_key.light_cull_mask = 4 if play else 5
	_rim.light_cull_mask = _key.light_cull_mask
	var o := target.get_global_transform_interpolated().origin + Vector3(0, 1.1, 0)
	var y := yaw if play else (_showcase_yaw if mode == Mode.SHOWCASE else 0.55)
	var b := Vector3(sin(y), 0, cos(y))
	var r := Vector3(cos(y), 0, -sin(y))
	_fill.basis = Basis.looking_at((-b * 0.8 + r * 0.45 - Vector3(0, 0.55, 0)).normalized())
	_back.basis = Basis.looking_at((b * 0.85 - r * 0.5 - Vector3(0, 0.75, 0)).normalized())
	_key.look_at_from_position(o + b * 3.6 - r * 2.3 + Vector3(0, 2.0, 0), o)
	_rim.look_at_from_position(o - b * 3.0 + r * 2.4 + Vector3(0, 2.4, 0), o)

func follow(p: Player) -> void:
	target = p
	p.camera = self
	yaw = p.yaw
	snap()

func snap() -> void:
	if target == null: return
	_pivot = target.global_position
	_dist = distance
	_blend = 1.0

func set_mode(m: Mode, time := 0.55) -> void:
	if m == mode: return
	_from = cam.global_transform
	_blend = 0.0
	_blend_time = time
	mode = m
	if m == Mode.SHOWCASE: _showcase_yaw = _free_showcase_yaw()

func flat_forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))

func look_focus() -> Vector3:
	return cam.global_position - cam.global_basis.z * 14.0

func add_trauma(amount: float) -> void:
	_trauma = minf(1.0, maxf(_trauma, amount) if amount < 0.1 else _trauma * 0.5 + amount)

func kick_fov(amount: float) -> void:
	_fov_kick = clampf(_fov_kick + amount, -8.0, 12.0)

func land_dip(amount: float) -> void:
	_dip_v -= amount

func _unhandled_input(e: InputEvent) -> void:
	if mode != Mode.FOLLOW or target == null or not target.control_enabled: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s: float = MOUSE_SENS * Settings.get_value("input/sensitivity")
		var m := (e as InputEventMouseMotion).screen_relative
		_turn(-m.x * s, m.y * s * (-1.0 if Settings.get_value("input/invert_y") else 1.0))

func _turn(dy: float, dp: float) -> void:
	yaw = wrapf(yaw + dy, -PI, PI)
	pitch = clampf(pitch + dp, pitch_min, pitch_max)

func _process(delta: float) -> void:
	if target == null: return
	_time += delta
	# o tremor usa tempo real para nao congelar junto com o hit-stop
	var real := delta / maxf(Engine.time_scale, 0.001)
	real = minf(real, 0.05)
	if cine > 0.0: yaw = wrapf(yaw + 0.22 * cine * real, -PI, PI)
	if mode == Mode.FOLLOW and target.control_enabled:
		var st := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		if st.length_squared() > 0.0001:
			st *= st.length()
			var k: float = Settings.get_value("input/sensitivity")
			_turn(-st.x * STICK_SPEED.x * k * real, st.y * STICK_SPEED.y * k * real * (-1.0 if Settings.get_value("input/invert_y") else 1.0))
	var tf: Transform3D
	match mode:
		Mode.FOLLOW: tf = _follow_transform(delta)
		Mode.SHOWCASE: tf = _showcase_transform()
		_: tf = _menu_transform()
	if _blend < 1.0:
		_blend = minf(1.0, _blend + real / _blend_time)
		tf = _from.interpolate_with(tf, ease(_blend, -2.2))
	cam.global_transform = tf
	_apply_shake(real)
	_update_studio(real)
	var base: float = Settings.get_value("video/fov")
	var spd := Vector2(target.velocity.x, target.velocity.z).length()
	var want := base
	if mode == Mode.FOLLOW: want += clampf((spd - 6.0) * 0.9, 0.0, 5.0) - (4.0 if target.combat.aiming() else 0.0)
	elif mode == Mode.SHOWCASE: want = 46.0
	else: want = 52.0
	_fov = lerpf(_fov, want, 1.0 - exp(-6.0 * real))
	_fov_kick = lerpf(_fov_kick, 0.0, 1.0 - exp(-7.0 * real))
	cam.fov = clampf(_fov + _fov_kick, 30.0, 110.0)

func _follow_transform(delta: float) -> Transform3D:
	var crouch := target.state == Player.State.CROUCH
	var aim := target.combat.aiming()
	var base := target.get_global_transform_interpolated().origin
	var k := 1.0 - exp(-follow_response * delta)
	_pivot = Vector3(lerpf(_pivot.x, base.x, k), lerpf(_pivot.y, base.y, 1.0 - exp(-11.0 * delta)), lerpf(_pivot.z, base.z, k))
	_height = lerpf(_height, height_crouch if crouch else height_stand, 1.0 - exp(-10.0 * delta))
	# amortecimento da aterrissagem (mola critica)
	_dip_v += (-_dip * 180.0 - _dip_v * 20.0) * delta
	_dip = clampf(_dip + _dip_v * delta, -0.35, 0.2)
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var head := _pivot + Vector3(0, _height + _dip, 0)
	var pivot := _clear(head, head + right * (shoulder + (0.12 if aim else 0.0)))
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var want := (distance_crouch if crouch else (distance_aim if aim else distance)) + 4.6 * cine
	var tilt := lerpf(pitch, maxf(pitch, 0.42), cine)
	var dir := (back * cos(tilt) + Vector3.UP * sin(tilt)).normalized()
	var free := _sweep(pivot, dir * want) * want
	# entra rapido (parede), volta devagar
	_dist = minf(free, lerpf(_dist, want, 1.0 - exp(-5.0 * delta))) if free < _dist else lerpf(_dist, minf(want, free), 1.0 - exp(-5.0 * delta))
	var pos := pivot + dir * maxf(_dist, 0.5)
	pos.y = maxf(pos.y, 0.32)
	var look := pivot + flat_forward() * 4.0 - Vector3(0, pitch * 1.6, 0) + Vector3(0, 0.9 * cine, 0)
	return Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos)

func _sweep(from: Vector3, motion: Vector3) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _sphere
	q.transform.origin = from
	q.motion = motion
	q.collision_mask = CAMERA_LAYER
	var r := get_world_3d().direct_space_state.cast_motion(q)
	return r[0] if r.size() > 0 else 1.0

func _clear(from: Vector3, to: Vector3) -> Vector3:
	return from + (to - from) * _sweep(from, to - from)

## Angulo livre de obstaculos para enquadrar o personagem de frente.
func _free_showcase_yaw() -> float:
	var best := target.yaw + PI
	var best_d := -1.0
	for i in 12:
		var a := target.yaw + PI + (((i + 1) >> 1) * (1 if i % 2 else -1)) * TAU / 12.0
		var d := _sweep(target.global_position + Vector3(0, 1.3, 0), Vector3(sin(a), 0, cos(a)) * 4.2)
		if _dummy_in_view(a): d -= 1.0
		if d > 0.98: return a
		if d > best_d:
			best_d = d
			best = a
	return best

## Um boneco ou inimigo entre a camera de vitrine e o personagem taparia a roupa que se quer ver.
func _dummy_in_view(a: float) -> bool:
	var dir := Vector3(sin(a), 0, cos(a))
	for b: Target in get_tree().get_nodes_in_group("alvos"):
		var v := b.global_position - target.global_position
		v.y = 0.0
		if v.distance_to(dir * clampf(v.dot(dir), 0.0, 4.6)) < 1.25: return true
	return false

func showcase_yaw() -> float:
	return _showcase_yaw

func _showcase_transform() -> Transform3D:
	var o := target.get_global_transform_interpolated().origin
	var b := Vector3(sin(_showcase_yaw), 0, cos(_showcase_yaw))
	var side := Vector3(cos(_showcase_yaw), 0, -sin(_showcase_yaw))
	var pos := o + b * 3.75 + Vector3(0, 1.32, 0)
	# o personagem fica a esquerda do centro: o painel ocupa a direita
	var look := o + Vector3(0, 0.98, 0) + side * 0.82
	return Transform3D(Basis.looking_at(look - pos - side * 0.0, Vector3.UP), pos + side * 0.30)

func _menu_transform() -> Transform3D:
	var o := target.get_global_transform_interpolated().origin
	var t := _time * 0.055
	# o arco do menu ocupa a esquerda: o personagem fica no meio e a catedral, a direita
	var pos := o + Vector3(1.35 + 0.42 * sin(t), 0.78 + 0.16 * sin(t * 1.7), 3.35 + 0.30 * cos(t * 1.3))
	var look := o + Vector3(-3.05 + 0.25 * sin(t * 0.8), 2.55 + 0.12 * sin(t * 1.1), -7.0)
	return Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos)

func _apply_shake(real: float) -> void:
	_trauma = maxf(0.0, _trauma - shake_decay * real)
	var s: float = _trauma * _trauma * float(Settings.get_value("game/shake"))
	_shake_t += real * 26.0
	var n := func(o: float) -> float: return _noise.get_noise_2d(_shake_t, o)
	# respiracao sutil da camera na mao + tremor
	var sway := Vector2(sin(_time * 0.62), sin(_time * 0.47 + 1.0)) * 0.0011
	cam.rotate_object_local(Vector3.RIGHT, n.call(3.0) * 0.075 * s + sway.y)
	cam.rotate_object_local(Vector3.UP, n.call(31.0) * 0.060 * s + sway.x)
	cam.rotate_object_local(Vector3.BACK, n.call(67.0) * 0.095 * s)
	if s > 0.0001: cam.global_position += cam.global_basis * Vector3(n.call(101.0), n.call(151.0), 0.0) * 0.20 * s
