class_name Combat
extends Node
## Regras de combate do prototipo original: combo de 3 golpes com fila, iniciador apos a esquiva,
## pistolas duplas alternadas e quatro habilidades. Apresentacao (som, efeitos, HUD) reage aos sinais.

signal attack_started(a: AttackData)
signal attack_impact(a: AttackData)
signal hit_landed(info: Dictionary)
signal shot_fired(side: int, from: Vector3, to: Vector3, hit_kind: StringName, normal: Vector3)
signal skill_used(id: StringName)
signal skill_denied(id: StringName)
signal combo_changed(hits: int)
signal weapon_drawn(out: bool)

const COMBO_RESET := 0.95
const QUEUE_THRESHOLD := 0.08
const PISTOL_COOLDOWN := 0.14
const PISTOL_RANGE := 32.0
const PISTOL_DAMAGE := 12
const PISTOL_ASSIST := 0.38
const COMBO_WINDOW := 3.2
const SHEATHE_AFTER := 2.5
const SKILLS := {&"s1": 3.2, &"s2": 4.5, &"s3": 5.5, &"sq": 5.0}
const SKILL_NAMES := {&"s1": "Ascensão", &"s2": "Ciclone", &"s3": "Rajada", &"sq": "Onda Carmesim"}

var player: Player
var cooldowns := {&"s1": 0.0, &"s2": 0.0, &"s3": 0.0, &"sq": 0.0}
var combo_step := 0
var combo_reset := 0.0
var combo_hits := 0
var combo_timer := 0.0
var best_combo := 0
var queued := false
var gun_pose := 0.0
var gun_side := 0
var pistol_cooldown := 0.0
var barrage_left := 0
var barrage_timer := 0.0
var sword_out := false
var last_attack: StringName = &""

var _pending: AttackData = null
var _pending_t := 0.0
var _sheathe := 0.0
var _aim_point := Vector3.ZERO
var _recoil := [0.0, 0.0]
var _dissolve_hand := 1.0
var _dissolve_back := 0.0
var _charge := 0.1
var _trail: BladeTrail
var _trail_on := false

func _ready() -> void:
	_trail = BladeTrail.new()
	_trail.name = "Rastro"
	add_child(_trail)
	player.visual.skeleton.skeleton_updated.connect(_sample_trail)

func aiming() -> bool:
	return gun_pose > 0.0 and player.pistols_equipped

func busy() -> bool:
	return player.attack_timer > 0.0

func air_gravity_scale() -> float:
	if player.velocity.y > 0.0: return 1.0
	if busy(): return 0.30                    # golpes no ar sustentam o personagem
	return 0.55 if aiming() else 1.0

func on_weapon_changed() -> void:
	_pending = null
	queued = false
	combo_step = 0

# --- entrada -----------------------------------------------------------------------
func _unhandled_input(e: InputEvent) -> void:
	if not player.control_enabled: return
	if e.is_action_pressed(&"attack"): sword_input()
	elif e.is_action_pressed(&"skill_1"): skill_launcher()
	elif e.is_action_pressed(&"skill_2"): skill_spin()
	elif e.is_action_pressed(&"skill_3"): skill_barrage()
	elif e.is_action_pressed(&"skill_q"): skill_wave()

func sword_input() -> void:
	if player.state == Player.State.LATCH: return
	if player.dash_window > 0.0:              # prioridade maxima: iniciador durante ou logo apos a esquiva
		_starter()
	elif player.attack_timer > QUEUE_THRESHOLD: queued = true
	else: _combo_slash()

func on_dash() -> void:
	_flush()
	queued = false
	barrage_left = 0
	gun_pose = 0.0

# --- simulacao ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	for k: StringName in cooldowns: cooldowns[k] = maxf(0.0, cooldowns[k] - delta)
	pistol_cooldown = maxf(0.0, pistol_cooldown - delta)
	gun_pose = maxf(0.0, gun_pose - delta)
	if combo_reset > 0.0:
		combo_reset -= delta
		if combo_reset <= 0.0: combo_step = 0
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0: clear_combo()
	if _pending:
		_pending_t -= delta
		if _pending_t <= 0.0: _flush()
	if queued and player.attack_timer <= 0.0:
		queued = false
		if player.dash_window > 0.0: _starter()
		else: _combo_slash()
	if player.control_enabled and Input.is_action_pressed(&"shoot") and pistol_cooldown <= 0.0: fire()
	if barrage_left > 0:
		barrage_timer -= delta
		if barrage_timer <= 0.0:
			pistol_cooldown = 0.0
			fire()
			barrage_left -= 1
			barrage_timer = 0.085
	if sword_out and not busy() and not player.animator.attacking():
		_sheathe -= delta
		if _sheathe <= 0.0: draw_sword(false)

func draw_sword(out: bool) -> void:
	if out: _sheathe = SHEATHE_AFTER
	if out == sword_out: return
	sword_out = out
	weapon_drawn.emit(out)

# --- golpes ------------------------------------------------------------------------
func _face_camera(a: AttackData) -> void:
	var aim := player.camera.yaw if player.camera else player.yaw
	var y := aim
	if Settings.get_value("game/aim_assist") and a.arc_cos > -0.9:
		# ajuda leve: entre os alvos a ate 40 graus da mira, gira para o mais alinhado e proximo
		var reach := player.weapon.attack_range + a.range_bonus + 1.6
		var best := -INF
		for t: Dummy in get_tree().get_nodes_in_group("alvos"):
			if not t.alive: continue
			var to := t.global_position - player.global_position
			to.y = 0.0
			var dist := to.length()
			if dist > reach + t.radius or dist < 0.05: continue
			var ty := atan2(-to.x, -to.z)
			var c := cos(wrapf(ty - aim, -PI, PI))
			if c < 0.77: continue
			var score := c - dist * 0.03
			if score > best:
				best = score
				y = ty
	player.face(y)

func _begin(a: AttackData, turn := true) -> void:
	_flush()
	gun_pose = 0.0
	barrage_left = 0
	draw_sword(true)
	if turn: _face_camera(a)
	if a.lunge > 0.0: player.lunge(player.forward(), _lunge_distance(a))
	var dur := a.duration * player.weapon.speed_mult
	player.attack_timer = dur
	_pending = a
	_pending_t = dur * a.hit_fraction
	last_attack = a.id
	if not player.is_on_floor() and player.velocity.y < 2.0: player.velocity.y = 2.0
	player.animator.attack(a, _pending_t)
	_trail.begin(a, player.weapon, player.visual.blade_reach())
	attack_started.emit(a)

## Avanco encurtado para nao atravessar o alvo.
func _lunge_distance(a: AttackData) -> float:
	var d := a.lunge
	for t: Dummy in get_tree().get_nodes_in_group("alvos"):
		if not t.alive or t.height > 1.0: continue
		var to := t.global_position - player.global_position
		to.y = 0.0
		if to.normalized().dot(player.forward()) > 0.8: d = minf(d, maxf(0.0, to.length() - t.radius - 0.75))
	return d

func _combo_slash() -> void:
	var a := player.weapon.combo[combo_step % 3]
	_begin(a)
	combo_step = (combo_step + 1) % 3
	combo_reset = COMBO_RESET + player.weapon.combo_grace

func _starter() -> void:
	player.dash_window = 0.0
	player.end_dash()
	_begin(player.weapon.starter)
	combo_step = 1
	combo_reset = COMBO_RESET
	Fx.afterimage(player)

func _use(id: StringName) -> bool:
	if cooldowns[id] > 0.0 or player.state == Player.State.LATCH:
		skill_denied.emit(id)
		return false
	cooldowns[id] = SKILLS[id]
	skill_used.emit(id)
	return true

func skill_launcher() -> void:
	if not _use(&"s1"): return
	player.end_dash()
	_begin(player.weapon.launcher)

func skill_spin() -> void:
	if not _use(&"s2"): return
	player.end_dash()
	_begin(player.weapon.spin, false)

func skill_barrage() -> void:
	if not player.pistols_equipped:
		skill_denied.emit(&"s3")
		return
	if not _use(&"s3"): return
	_flush()
	barrage_left = 6
	barrage_timer = 0.0
	gun_pose = 0.85
	last_attack = &"barrage"

func skill_wave() -> void:
	if not _use(&"sq"): return
	player.end_dash()
	_begin(player.weapon.wave)

# --- impacto -----------------------------------------------------------------------
func _flush() -> void:
	if _pending == null: return
	var a := _pending
	_pending = null
	attack_impact.emit(a)
	if a.id == &"wave":
		Fx.launch_wave(self, player.global_position + Vector3(0, 1.15, 0), player.forward(), a)
		return
	var w := player.weapon
	melee((w.dash_range if a.use_dash_range else w.attack_range) + a.range_bonus, a.arc_cos, roundi(a.damage * w.damage_mult), a.kind, a.lift)

func melee(reach: float, arc_cos: float, damage: int, kind: StringName, lift: float) -> int:
	var fwd := player.forward()
	var n := 0
	for t: Dummy in get_tree().get_nodes_in_group("alvos"):
		if not t.alive: continue
		var to := t.global_position - player.global_position
		to.y = 0.0
		var d := to.length()
		if d > reach + t.radius or absf(t.global_position.y + t.height - player.global_position.y) > 3.4: continue
		if arc_cos <= -0.99 or d < 0.8 or to.normalized().dot(fwd) >= arc_cos:
			apply_hit(t, damage, kind, lift, t.hit_point(player.chest()), to.normalized())
			n += 1
	return n

func clear_combo() -> void:
	combo_timer = 0.0
	if combo_hits == 0: return
	combo_hits = 0
	combo_changed.emit(0)

func apply_hit(t: Dummy, damage: int, kind: StringName, lift: float, point: Vector3, dir: Vector3) -> void:
	if not t.alive: return
	t.take_hit(damage, kind, lift, point, dir)
	combo_hits += 1
	best_combo = maxi(best_combo, combo_hits)
	combo_timer = COMBO_WINDOW
	combo_changed.emit(combo_hits)
	var w := player.weapon
	var stop := 0.0
	var shake := 0.04
	if kind in [&"heavy", &"starter"]:
		stop = maxf(w.hitstop, 0.036)
		shake = maxf(w.shake, 0.18)
	elif kind != &"gun":
		stop = w.hitstop
		shake = w.shake
	hit_landed.emit({"target": t, "damage": damage, "kind": kind, "point": point, "dir": dir, "hitstop": stop, "shake": shake, "attack": last_attack, "killed": not t.alive, "air": t.height > 0.2})

# --- pistolas ----------------------------------------------------------------------
func fire() -> void:
	if not player.pistols_equipped or pistol_cooldown > 0.0 or player.state == Player.State.LATCH: return
	pistol_cooldown = PISTOL_COOLDOWN
	gun_pose = maxf(gun_pose, 0.55)
	if barrage_left <= 0: last_attack = &"pistol"
	var cam := player.camera.cam
	if player.state != Player.State.DASH: player.face(player.camera.yaw)
	var origin := cam.global_position
	var dir := -cam.global_basis.z
	var side := gun_side % 2                  # 0 esquerda, 1 direita, como no original
	gun_side += 1
	# alvo mais proximo da linha da mira, com a mesma tolerancia do original
	var best: Dummy = null
	var best_d := PISTOL_RANGE
	for t: Dummy in get_tree().get_nodes_in_group("alvos"):
		if not t.alive: continue
		var to := t.center() - origin
		var proj := to.dot(dir)
		if proj < 0.0 or proj > best_d: continue
		var r := t.radius + PISTOL_ASSIST
		if to.length_squared() - proj * proj <= r * r:
			best_d = proj
			best = t
	var space := player.get_world_3d().direct_space_state
	var end := origin + dir * PISTOL_RANGE
	if best: end = best.surface_point(origin, dir)
	var q := PhysicsRayQueryParameters3D.create(origin, end, 1, [player.get_rid()])
	var wall := space.intersect_ray(q)
	var normal := -dir
	var kind := &""
	if wall:
		end = wall.position
		normal = wall.normal
		kind = &"world"
	elif best: kind = &"target"
	_aim_point = end if origin.distance_to(end) > 3.0 else origin + dir * 6.0
	_recoil[side] = 1.0
	shot_fired.emit(side, _muzzle(side), end, kind, normal)
	if kind == &"target": apply_hit(best, PISTOL_DAMAGE, &"gun", 2.5 if best.height > 0.2 else 0.0, end, dir)

func _muzzle(side: int) -> Vector3:
	if player.visual.rig.aim_weight[side] > 0.75: return player.visual.muzzle(side)
	var right := Vector3(cos(player.yaw), 0, -sin(player.yaw))
	return player.global_position + Vector3(0, 1.32, 0) + right * (-0.32 if side == 0 else 0.32) + player.forward() * 0.55

# --- apresentacao ligada a pose -----------------------------------------------------
func update_visual(delta: float) -> void:
	var v := player.visual
	var rig := v.rig
	var aim := aiming()
	if aim and barrage_left <= 0 and player.camera and gun_pose > 0.1:
		var c := player.camera.cam
		_aim_point = _aim_point.lerp(c.global_position - c.global_basis.z * 14.0, 1.0 - exp(-10.0 * delta))
	rig.aim_point = _aim_point
	for i in 2:
		rig.aim_weight[i] = move_toward(rig.aim_weight[i], 1.0 if aim else 0.0, delta * (16.0 if aim else 6.0))
		_recoil[i] = lerpf(_recoil[i], 0.0, 1.0 - exp(-20.0 * delta))
		rig.recoil[i] = _recoil[i]
	# espada: some das costas e surge na mao em brasas
	var in_hand := (sword_out and not aim) if not player.showcase else player.showcase_armed
	_dissolve_hand = move_toward(_dissolve_hand, 0.0 if in_hand else 1.0, delta / 0.13)
	_dissolve_back = move_toward(_dissolve_back, 1.0 if in_hand else 0.0, delta / 0.20)
	v.hand_sword.visible = _dissolve_hand < 0.99
	v.back_sword.visible = _dissolve_back < 0.99
	v.hand_sword.set_instance_shader_parameter(&"dissolve", _dissolve_hand)
	v.back_sword.set_instance_shader_parameter(&"dissolve", _dissolve_back)
	_charge = lerpf(_charge, 1.0 if player.animator.attacking() else 0.10, 1.0 - exp(-10.0 * delta))
	v.hand_sword.set_instance_shader_parameter(&"charge", _charge)
	v.back_sword.set_instance_shader_parameter(&"charge", 0.04)
	for i in 2:
		v.hand_guns[i].visible = player.pistols_equipped and rig.aim_weight[i] > 0.12
		v.holster_guns[i].visible = player.pistols_equipped and not v.hand_guns[i].visible
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 1.0
	var wp := player.weapon
	var hitting := player.animator.attacking()
	var on_guard := in_hand and not hitting and not moving and player.is_on_floor() and player.state == Player.State.GROUND
	if wp.guard_hand != Vector3.ZERO:
		rig.guard_hand = wp.guard_hand
		rig.guard_blade = wp.guard_blade
		rig.guard_edge = wp.guard_edge
		rig.guard_twist = wp.guard_twist
	rig.guard_weight = move_toward(rig.guard_weight, 1.0 if on_guard and wp.guard_hand != Vector3.ZERO else 0.0, delta * (4.0 if on_guard else 14.0))
	var two := wp.two_handed and in_hand and (hitting or (on_guard and wp.guard_two_hands))
	rig.grip_offset = wp.left_grip
	rig.grip_weight = move_toward(rig.grip_weight, 1.0 if two else 0.0, delta * (14.0 if two else 7.0))
	_trail_on = player.animator.attacking() and in_hand

## O rastro le a lamina so' depois da animacao e da IK do quadro; em _process ele ficaria um quadro atras da espada.
func _sample_trail() -> void:
	if not Engine.is_in_physics_frame(): _trail.sample(player.visual.blade_transform(), player, _trail_on)
