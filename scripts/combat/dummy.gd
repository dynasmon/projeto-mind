class_name Dummy
extends Node3D
## Boneco de treino: vida, balanco com mola, lancamento ao ar, queda e reaparicao.
## Numeros do original: raio 0.62, gravidade de lancamento 19.5, volta apos 2.6 s.

signal died(d: Dummy)
signal respawned(d: Dummy)
signal hit(d: Dummy, damage: int, kind: StringName)

const RADIUS := 0.62
const LIFT_GRAVITY := 19.5
const RESPAWN := 2.6
const MESHES := preload("res://assets/env/dummies.glb")
const SOCKET_HEIGHT := 0.20              ## o poste encaixa na base de pedra

@export var max_hp := 250
@export var model := "dummy"

var hp := 250
var alive := true
var radius := RADIUS
var height := 0.0                        ## altura acima do solo (juggle)
var lift_vel := 0.0

var _pivot: AnimatableBody3D
var _mesh: MeshInstance3D
var _base: MeshInstance3D
var _angle := Vector3.ZERO               ## inclinacao (x, z) e torcao (y)
var _vel := Vector3.ZERO
var _flash := 0.0
var _respawn := 0.0
var _dissolve := 0.0
var _fall_axis := Vector3.RIGHT
var _fall := 0.0
var _fall_v := 0.0
var _eyes := 0.35
var _was_airborne := false
var _shape: CollisionShape3D
var _sent: Array[float] = [-1.0, -1.0, -1.0]

func _ready() -> void:
	add_to_group("alvos")
	hp = max_hp
	var src := MESHES.instantiate()
	_base = _take(src, "dummy_base")
	add_child(_base)
	_pivot = AnimatableBody3D.new()
	_pivot.name = "Corpo"
	_pivot.sync_to_physics = false
	_pivot.collision_layer = 4
	_pivot.collision_mask = 0
	_pivot.position.y = SOCKET_HEIGHT
	add_child(_pivot)
	_shape = CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = 0.34
	c.height = 1.9
	_shape.shape = c
	_shape.position.y = 0.95
	_pivot.add_child(_shape)
	_mesh = _take(src, model)
	_pivot.add_child(_mesh)
	_mesh.set_instance_shader_parameter(&"flash_color", Color(1.0, 0.42, 0.45))
	src.free()

func _take(src: Node, id: String) -> MeshInstance3D:
	var o: MeshInstance3D = src.find_child(id, true, false)
	var m := MeshInstance3D.new()
	m.mesh = o.mesh
	m.layers = HeroVisual.DYNAMIC_LAYER
	m.name = id
	return m

func center() -> Vector3:
	return global_position + Vector3(0, 1.2 + height, 0)

func top() -> Vector3:
	return global_position + Vector3(0, 2.42 + height, 0)

## Ponto de impacto visivel, na superficie voltada para quem bate.
func hit_point(from: Vector3) -> Vector3:
	var c := center()
	var d := from - c
	d.y = clampf(d.y, -0.35, 0.35)
	return c + d.normalized() * 0.26

func surface_point(origin: Vector3, dir: Vector3) -> Vector3:
	var c := center()
	var p := origin + dir * (c - origin).dot(dir)
	var off := (p - c).limit_length(0.24)
	return c + off - dir * 0.20

func take_hit(damage: int, kind: StringName, lift: float, _point: Vector3, dir: Vector3) -> void:
	hp = maxi(0, hp - damage)
	_flash = 0.09
	_eyes = 1.0
	if lift > 0.0: lift_vel = maxf(lift_vel, lift)
	var power: float = {&"heavy": 5.2, &"starter": 4.4, &"gun": 1.5}.get(kind, 3.2)
	var local := global_basis.inverse() * dir
	_vel += Vector3(local.z, 0.0, -local.x) * power
	_vel.y += randf_range(-1.0, 1.0) * power * 0.7
	hit.emit(self, damage, kind)
	if hp <= 0:
		alive = false
		_respawn = RESPAWN
		_fall_axis = Vector3(local.z, 0.0, -local.x).normalized()
		_fall_v = 1.2
		_shape.set_deferred(&"disabled", true)
		died.emit(self)

func _physics_process(delta: float) -> void:
	# altura (juggle)
	if height > 0.0 or lift_vel > 0.0:
		height += lift_vel * delta
		lift_vel -= LIFT_GRAVITY * delta
		_was_airborne = _was_airborne or height > 0.3
		if height <= 0.0:
			height = 0.0
			if _was_airborne:
				_vel += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * clampf(-lift_vel, 0.0, 8.0) * 0.35
				Fx.dummy_landed(global_position, clampf(-lift_vel / 9.0, 0.2, 1.0))
			_was_airborne = false
			lift_vel = 0.0
	if alive: _wobble(delta)
	else: _topple(delta)

func _wobble(delta: float) -> void:
	# mola amortecida: no chao o poste segura; no ar o corpo gira solto
	var stiff := 95.0 if height <= 0.0 else 22.0
	var damp := 5.4 if height <= 0.0 else 1.6
	_vel += (-_angle * stiff - _vel * damp) * delta
	_angle += _vel * delta
	_angle.x = clampf(_angle.x, -0.75, 0.75)
	_angle.z = clampf(_angle.z, -0.75, 0.75)
	_pivot.position.y = SOCKET_HEIGHT + height
	_pivot.basis = Basis.from_euler(_angle)

func _topple(delta: float) -> void:
	_respawn -= delta
	if height <= 0.0 and _fall < 1.0:
		_fall_v += 9.5 * maxf(sin(_fall * PI * 0.5), 0.12) * delta
		_fall += _fall_v * delta
		if _fall >= 1.0:
			_fall = 1.0
			if _fall_v > 1.4:            # quica uma vez
				Fx.dummy_landed(global_position + _pivot.basis.y * 1.2, 0.8)
				_fall = 0.999
				_fall_v = -_fall_v * 0.22
	_pivot.position.y = SOCKET_HEIGHT * (1.0 - _fall * 0.55) + height
	_pivot.basis = Basis(_fall_axis, _fall * PI * 0.485) * Basis.from_euler(_angle * (1.0 - _fall))
	if _respawn <= 0.0: _revive()

## Volta ao estado inicial sem espetaculo (reinicio do treino).
func restore() -> void:
	if not alive: _revive()
	hp = max_hp
	height = 0.0
	lift_vel = 0.0
	_angle = Vector3.ZERO
	_vel = Vector3.ZERO

func _revive() -> void:
	alive = true
	hp = max_hp
	height = 0.0
	lift_vel = 0.0
	_fall = 0.0
	_fall_v = 0.0
	_angle = Vector3.ZERO
	_vel = Vector3.ZERO
	_pivot.basis = Basis.IDENTITY
	_pivot.position.y = SOCKET_HEIGHT
	_pivot.reset_physics_interpolation()
	_shape.set_deferred(&"disabled", false)
	Fx.embers(global_position + Vector3(0, 0.9, 0))
	respawned.emit(self)

func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	_eyes = lerpf(_eyes, 0.35 if alive else 0.0, 1.0 - exp(-3.0 * delta))
	# desintegra antes de reaparecer; recompoe ao voltar
	if alive: _dissolve = maxf(0.0, _dissolve - delta / 0.45)
	else: _dissolve = clampf((1.05 - _respawn) / 0.95, 0.0, 1.0)
	_send(0, &"flash", _flash / 0.09 * 0.62)
	_send(1, &"dissolve", _dissolve)
	_send(2, &"eyes", _eyes)

## So' envia ao servidor de renderizacao o que realmente mudou.
func _send(i: int, id: StringName, v: float) -> void:
	if absf(_sent[i] - v) < 0.004: return
	_sent[i] = v
	_mesh.set_instance_shader_parameter(id, v)
