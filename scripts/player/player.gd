class_name Player
extends CharacterBody3D
## Protagonista: movimento, esquiva, pulos e escolha de equipamento.
## Os numeros de resposta sao os do prototipo original (js/config.js), inclusive os
## planejados la' e nunca implementados: pulo duplo e agarrar/saltar de paredes.

signal jumped(kind: StringName)
signal landed(impact: float)
signal dashed
signal latched(normal: Vector3)
signal equipment_changed

enum State { GROUND, CROUCH, AIR, DASH, LATCH }

@export_group("Movimento")
@export var walk_speed := 5.4
@export var run_speed := 9.8
@export var crouch_speed := 2.9
@export var accel_response := 16.0
@export var brake_response := 22.0
@export var air_control := 0.45                 ## fracao da resposta no ar
@export var turn_rate := 14.0
@export var attack_move_factor := 0.32
@export_group("Pulo")
@export var gravity := 25.0
@export var jump_force := 9.6
@export var double_jump_force := 10.6
@export var double_jump_boost := 7.8
@export var coyote_time := 0.10
@export var jump_buffer := 0.12
@export_group("Parede")
@export var latch_duration := 2.6
@export var latch_slide := 0.35
@export var wall_jump_up := 10.4
@export var wall_jump_push := 9.2
@export_group("Esquiva")
@export var dash_speed := 22.0
@export var dash_duration := 0.22
@export var dash_cooldown_time := 0.425
@export var dash_attack_window_time := 0.42

const HEIGHT_STAND := 1.8
const HEIGHT_CROUCH := 1.15
const LATCH_LAYER := 16

var state := State.GROUND
var yaw := 0.0                                   ## frente = (-sin, 0, -cos), como no original
var camera: CameraRig
var visual: HeroVisual
var animator: HeroAnimator
var combat: Combat

var weapon: WeaponData
var weapons: Dictionary[StringName, WeaponData] = {}
var pistols_equipped := true

var control_enabled := true
var showcase := false                            ## inventario/menu: pose de exibicao
var showcase_armed := false                      ## exibir com a espada em punho
var wants_to_move := false
var running := false
var attack_timer := 0.0
var dash_cooldown := 0.0
var dash_window := 0.0
var air_jumps := 1
var foot_ik := true

var _dash_timer := 0.0
var _dash_dir := Vector3.FORWARD
var _ghost_tick := 0.0
var _coyote := 0.0
var _jump_buf := 0.0
var _latch_timer := 0.0
var _latch_lock := 0.0
var _latch_normal := Vector3.ZERO
var _fall_speed := 0.0
var _lunge := Vector3.ZERO                       ## deslocamento restante do avanco do golpe
var _lunge_speed := 0.0
var _crouch_toggle := false
var _lean := Vector2.ZERO
var _prev_vel := Vector3.ZERO
var _shape: CapsuleShape3D
var _col: CollisionShape3D

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.35
	_shape = CapsuleShape3D.new()
	_shape.radius = 0.36
	_shape.height = HEIGHT_STAND
	_col = CollisionShape3D.new()
	_col.shape = _shape
	_col.position.y = HEIGHT_STAND * 0.5
	add_child(_col)
	for id: StringName in [&"sword_1m", &"sword_2m", &"sword_heavy"]: weapons[id] = load("res://data/weapons/%s.tres" % id)
	visual = HeroVisual.new()
	visual.name = "Visual"
	visual.rotation.y = PI
	visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # animado em _process
	add_child(visual)
	visual.rig.exclude = [get_rid()]
	animator = HeroAnimator.new()
	animator.name = "Animador"
	add_child(animator)
	animator.setup(self, visual)
	combat = Combat.new()
	combat.name = "Combate"
	combat.player = self
	add_child(combat)
	var saved := StringName(str(Settings.get_value("player/weapon")))
	equip(saved if weapons.has(saved) else &"sword_2m")
	var l := {"holster": Settings.get_value("player/holster")}
	for k: String in ["hair", "chest", "legs", "boots", "gloves"]:
		# valor desconhecido no arquivo de opcoes volta ao visual padrao
		var v: Variant = Settings.get_value("player/" + k)
		l[k] = v if HeroVisual.CATALOG[k].any(func(o: Array) -> bool: return o[0] == v) else HeroVisual.DEFAULT_LOOK[k]
	visual.dress(l)
	pistols_equipped = l.holster
	reset_physics_interpolation()

# --- equipamento -------------------------------------------------------------------
func equip(id: StringName) -> void:
	if not weapons.has(id) or (weapon and weapon.id == id): return
	weapon = weapons[id]
	visual.set_sword(weapon.mesh_name)
	combat.on_weapon_changed()
	equipment_changed.emit()

func set_pistols(on: bool) -> void:
	pistols_equipped = on
	var l := visual.look.duplicate()
	l.holster = on
	visual.dress(l)
	combat.on_weapon_changed()
	equipment_changed.emit()

# --- consultas ---------------------------------------------------------------------
func forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))

func chest() -> Vector3:
	return global_position + Vector3(0, 0.85 if state == State.CROUCH else 1.25, 0)

func input_direction() -> Vector3:
	if not control_enabled or camera == null: return Vector3.ZERO
	var v := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var b := Basis(Vector3.UP, camera.yaw)
	var d := b * Vector3(v.x, 0.0, v.y)
	return d.limit_length(1.0)

func idle_clip() -> StringName:
	if combat.aiming(): return &"pistol_aim_neutral"
	return weapon.idle_clip if combat.sword_out else &"idle_a"

func showcase_clip() -> StringName:
	return weapon.idle_clip if showcase_armed else &"idle_a"

func state_label() -> String:
	if dash_window > 0.0 and state != State.DASH: return "INICIADOR"
	match state:
		State.DASH: return "ESQUIVA"
		State.LATCH: return "PAREDE"
		State.AIR: return "NO AR"
	if attack_timer > 0.0: return "COMBO"
	if state == State.CROUCH: return "AGACHADO"
	if velocity.length() > 0.3: return "CORRENDO" if running else "ANDANDO"
	return "PARADO"

# --- entrada -----------------------------------------------------------------------
func _unhandled_input(e: InputEvent) -> void:
	if not control_enabled: return
	if e.is_action_pressed(&"jump"): _jump_buf = jump_buffer
	elif e.is_action_pressed(&"dash"): start_dash()
	elif e.is_action_pressed(&"crouch_toggle"): _crouch_toggle = not _crouch_toggle

func face(new_yaw: float) -> void:
	yaw = wrapf(new_yaw, -PI, PI)

func lunge(dir: Vector3, distance: float, time := 0.07) -> void:
	_lunge = dir * distance
	_lunge_speed = distance / time

# --- simulacao ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	dash_cooldown = maxf(0.0, dash_cooldown - delta)
	dash_window = maxf(0.0, dash_window - delta)
	attack_timer = maxf(0.0, attack_timer - delta)
	_jump_buf = maxf(0.0, _jump_buf - delta)
	_latch_lock = maxf(0.0, _latch_lock - delta)
	var dir := input_direction()
	wants_to_move = dir.length_squared() > 0.01
	match state:
		State.DASH: _tick_dash(delta)
		State.LATCH: _tick_latch(delta, dir)
		_: _tick_move(delta, dir)
	rotation.y = yaw
	_update_stance()

func _tick_move(delta: float, dir: Vector3) -> void:
	var grounded := is_on_floor()
	var crouch := control_enabled and (Input.is_action_pressed(&"crouch") or _crouch_toggle) and grounded
	running = control_enabled and Input.is_action_pressed(&"run") and not crouch
	if running: _crouch_toggle = false
	# resposta exponencial identica a do original: 16/s acelerando, 22/s freando
	var target_speed := crouch_speed if crouch else (run_speed if running else walk_speed)
	var factor := attack_move_factor if attack_timer > 0.0 else 1.0
	var want := dir * target_speed * factor
	var h := Vector3(velocity.x, 0, velocity.z)
	var response := accel_response if want.length_squared() > 0.0 else brake_response
	if not grounded: response *= air_control if want.length_squared() > 0.0 else 0.12
	h = h.lerp(want, 1.0 - exp(-response * delta))
	if h.length_squared() < 0.0025: h = Vector3.ZERO
	if h.length() > 0.25 and attack_timer <= 0.0 and not combat.aiming() and wants_to_move:
		var diff := wrapf(atan2(-h.x, -h.z) - yaw, -PI, PI)
		face(yaw + diff * (1.0 - exp(-turn_rate * delta)))
	# vertical
	var vy := velocity.y
	if grounded:
		_coyote = coyote_time
		air_jumps = 1
		vy = minf(vy, 0.0)
	else:
		_coyote -= delta
		vy -= gravity * delta * combat.air_gravity_scale()
		vy = maxf(vy, -32.0)
	if _jump_buf > 0.0 and control_enabled:
		if _coyote > 0.0: vy = _jump(dir)
		elif air_jumps > 0:
			vy = double_jump_force
			air_jumps -= 1
			_jump_buf = 0.0
			if wants_to_move: h = dir.normalized() * maxf(h.length(), double_jump_boost)
			animator.on_double_jump(wants_to_move)
			jumped.emit(&"double")
	var push := _consume_lunge(delta)
	velocity = Vector3(h.x, vy, h.z) + push
	_fall_speed = maxf(0.0, -velocity.y) if not grounded else _fall_speed
	var was_grounded := grounded
	move_and_slide()
	if push != Vector3.ZERO:      # o avanco do golpe nao vira inercia
		velocity.x = h.x
		velocity.z = h.z
	if is_on_floor():
		if not was_grounded:
			landed.emit(_fall_speed)
			animator.on_land(_fall_speed)
			_fall_speed = 0.0
		state = State.CROUCH if crouch else State.GROUND
	else:
		state = State.AIR
		_try_latch(dir)

func _jump(_dir: Vector3) -> float:
	_jump_buf = 0.0
	_coyote = 0.0
	_crouch_toggle = false
	floor_snap_length = 0.0
	get_tree().create_timer(0.12, false, true).timeout.connect(func() -> void: floor_snap_length = 0.35)
	if not animator.attacking(): animator.on_jump()
	jumped.emit(&"ground")
	return jump_force

func _consume_lunge(delta: float) -> Vector3:
	if _lunge.length_squared() < 1e-6: return Vector3.ZERO
	var step := _lunge.limit_length(_lunge_speed * delta)
	_lunge -= step
	return step / delta

# --- esquiva -----------------------------------------------------------------------
func start_dash() -> void:
	if dash_cooldown > 0.0 or state == State.DASH: return
	var dir := input_direction()
	if dir.length_squared() < 0.01: dir = camera.flat_forward() if camera else forward()
	_dash_dir = dir.normalized()
	face(atan2(-_dash_dir.x, -_dash_dir.z))
	state = State.DASH
	_dash_timer = dash_duration
	dash_cooldown = dash_cooldown_time
	dash_window = dash_attack_window_time       # janela do golpe iniciador
	attack_timer = 0.0
	_ghost_tick = 0.0
	_lunge = Vector3.ZERO
	animator.cancel()
	combat.on_dash()
	dashed.emit()

func end_dash() -> void:
	if state != State.DASH: return
	_dash_timer = 0.0
	velocity = _dash_dir * (run_speed if wants_to_move else 0.0)
	state = State.GROUND if is_on_floor() else State.AIR

func _tick_dash(delta: float) -> void:
	_dash_timer -= delta
	_ghost_tick -= delta
	if _ghost_tick <= 0.0:
		_ghost_tick = 0.055
		Fx.afterimage(self)
	velocity = _dash_dir * dash_speed
	if is_on_floor(): velocity.y = -2.0
	move_and_slide()
	if _dash_timer <= 0.0: end_dash()

# --- parede ------------------------------------------------------------------------
func _try_latch(dir: Vector3) -> void:
	if _latch_lock > 0.0 or not wants_to_move or velocity.y > 5.5 or not control_enabled or attack_timer > 0.0: return
	var from := global_position + Vector3(0, 1.35, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * 0.72, LATCH_LAYER, [get_rid()])
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty(): return
	var n: Vector3 = r.normal
	if absf(n.y) > 0.25 or dir.dot(-n) < 0.45: return
	if global_position.y < 0.9: return
	_latch_normal = Vector3(n.x, 0, n.z).normalized()
	_latch_timer = latch_duration
	state = State.LATCH
	air_jumps = 1
	velocity = Vector3.ZERO
	face(atan2(_latch_normal.x, _latch_normal.z))
	global_position += _latch_normal * (0.40 - (from - (r.position as Vector3)).dot(_latch_normal))
	animator.cancel()
	latched.emit(_latch_normal)

func _tick_latch(delta: float, dir: Vector3) -> void:
	_latch_timer -= delta
	velocity = Vector3(0, -latch_slide, 0) - _latch_normal * 0.4
	if _jump_buf > 0.0:
		_jump_buf = 0.0
		_latch_lock = 0.18
		state = State.AIR
		velocity = _latch_normal * wall_jump_push + Vector3.UP * wall_jump_up
		if wants_to_move: velocity += dir * 2.0
		face(atan2(-_latch_normal.x, -_latch_normal.z))
		animator.on_wall_jump()
		jumped.emit(&"wall")
		move_and_slide()
		return
	move_and_slide()
	var release := _latch_timer <= 0.0 or (control_enabled and Input.is_action_pressed(&"crouch")) or (wants_to_move and dir.dot(_latch_normal) > 0.6)
	if release or is_on_floor():
		_latch_lock = 0.35
		state = State.GROUND if is_on_floor() else State.AIR

# --- postura -----------------------------------------------------------------------
func _update_stance() -> void:
	var h := HEIGHT_CROUCH if state == State.CROUCH else HEIGHT_STAND
	if not is_equal_approx(_shape.height, h):
		_shape.height = h
		_col.position.y = h * 0.5

func teleport(p: Vector3, new_yaw: float) -> void:
	global_position = p
	velocity = Vector3.ZERO
	state = State.GROUND
	face(new_yaw)
	rotation.y = yaw
	reset_physics_interpolation()

func _process(delta: float) -> void:
	animator.update(delta)
	combat.update_visual(delta)
	# inclinacao do corpo conforme a aceleracao
	var inv := Basis(Vector3.UP, -yaw)
	var acc := inv * ((velocity - _prev_vel) / maxf(delta, 0.001))
	_prev_vel = velocity
	var spd := Vector2(velocity.x, velocity.z).length()
	var tgt := Vector2.ZERO
	if state == State.DASH: tgt = Vector2(0.30, 0.0)
	elif is_on_floor() and attack_timer <= 0.0: tgt = Vector2(clampf(-acc.z * 0.0035, -0.10, 0.10) + spd * 0.004, clampf(-acc.x * 0.004, -0.13, 0.13))
	_lean = _lean.lerp(tgt, 1.0 - exp(-9.0 * delta))
	visual.rotation.x = _lean.x            # o visual olha para +Z local: inclinar para a frente e' +X
	visual.rotation.z = -_lean.y
	var rig := visual.rig
	rig.foot_ik = foot_ik
	rig.foot_weight = move_toward(rig.foot_weight, 1.0 if is_on_floor() and state != State.DASH else 0.0, delta * 7.0)
	if camera:
		rig.look_point = camera.look_focus()
		var lw := 0.0 if state in [State.DASH, State.LATCH] or attack_timer > 0.0 or showcase else 0.8
		rig.look_weight = move_toward(rig.look_weight, lw, delta * 4.0)
