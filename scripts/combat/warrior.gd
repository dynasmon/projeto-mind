class_name Warrior
extends CombatKit
## Guerreiro. Regras do prototipo original: combo de 3 golpes com fila, iniciador apos a esquiva,
## pistolas duplas alternadas e quatro habilidades. Especial: Requiem Carmesim.

const COMBO_RESET := 0.95
const QUEUE_THRESHOLD := 0.08
const PISTOL_COOLDOWN := 0.14
const PISTOL_RANGE := 32.0
const PISTOL_DAMAGE := 12
const PISTOL_ASSIST := 0.38
const SKILLS := {&"s1": 3.2, &"s2": 4.5, &"s3": 5.5, &"sq": 5.0}
const NAMES := {&"s1": "Ascensão", &"s2": "Ciclone", &"s3": "Rajada", &"sq": "Onda Carmesim"}
const SPECIAL := {"name": "Réquiem Carmesim", "icon": "requiem"}

var combo_step := 0
var combo_reset := 0.0
var queued := false
var gun_pose := 0.0
var gun_side := 0
var pistol_cooldown := 0.0
var barrage_left := 0
var barrage_timer := 0.0

var _pending: AttackData = null
var _pending_t := 0.0
var _aim_point := Vector3.ZERO
var _recoil := [0.0, 0.0]
var _trail: BladeTrail
var _trail_on := false
var _requiem: Requiem

func id() -> StringName: return &"guerreiro"

func _ready() -> void:
	_trail = BladeTrail.new()
	_trail.name = "Rastro"
	add_child(_trail)
	player.visual.skeleton.skeleton_updated.connect(_sample_trail)
	_requiem = Requiem.new()
	_requiem.kit = self
	add_child(_requiem)

func slot_info(slot: StringName) -> Dictionary:
	return {"name": NAMES[slot], "icon": String(slot), "cooldown": SKILLS[slot], "ready": slot != &"s3" or player.pistols_equipped}

func special_info() -> Dictionary: return SPECIAL

func aiming() -> bool: return gun_pose > 0.0 and player.pistols_equipped

func halt() -> void:
	_requiem.abort()
	_pending = null
	_cancel()

func on_weapon_changed() -> void:
	_pending = null
	queued = false
	combo_step = 0

func on_hurt() -> void:
	_pending = null
	_cancel()

func _cancel() -> void:
	queued = false
	barrage_left = 0
	gun_pose = 0.0
	combo_step = 0

# --- entrada -----------------------------------------------------------------------
func attack() -> void:
	if player.dash_window > 0.0:              # prioridade maxima: iniciador durante ou logo apos a esquiva
		_starter()
	elif player.attack_timer > QUEUE_THRESHOLD: queued = true
	else: _combo_slash()

func skill(slot: StringName) -> void:
	match slot:
		&"s1": skill_launcher()
		&"s2": skill_spin()
		&"s3": skill_barrage()
		&"sq": skill_wave()

func on_dash() -> void:
	_flush()
	queued = false
	barrage_left = 0
	gun_pose = 0.0

func start_special() -> void: _requiem.start()

# --- simulacao ---------------------------------------------------------------------
func tick(delta: float) -> void:
	if special_active: return
	pistol_cooldown = maxf(0.0, pistol_cooldown - delta)
	gun_pose = maxf(0.0, gun_pose - delta)
	if combo_reset > 0.0:
		combo_reset -= delta
		if combo_reset <= 0.0: combo_step = 0
	if _pending:
		_pending_t -= delta
		if _pending_t <= 0.0: _flush()
	if queued and player.attack_timer <= 0.0:
		queued = false
		if player.dash_window > 0.0: _starter()
		else: _combo_slash()
	if player.control_enabled and not player.stunned() and Input.is_action_pressed(&"shoot") and pistol_cooldown <= 0.0: fire()
	if barrage_left > 0:
		barrage_timer -= delta
		if barrage_timer <= 0.0:
			pistol_cooldown = 0.0
			fire()
			barrage_left -= 1
			barrage_timer = 0.085
	_tick_sheathe(delta)

# --- golpes ------------------------------------------------------------------------
func _begin(a: AttackData, turn := true) -> void:
	_flush()
	gun_pose = 0.0
	barrage_left = 0
	draw_weapon(true)
	if turn: player.face(combat.assisted_yaw(player.weapon.attack_range + a.range_bonus + 1.6) if a.arc_cos > -0.9 else (player.camera.yaw if player.camera else player.yaw))
	if a.lunge > 0.0: player.lunge(player.forward(), _lunge_distance(a))
	var dur := a.duration * player.weapon.speed_mult
	player.attack_timer = dur
	_pending = a
	_pending_t = dur * a.hit_fraction
	combat.last_attack = a.id
	if not player.is_on_floor() and player.velocity.y < 2.0: player.velocity.y = 2.0
	player.animator.attack(a, _pending_t)
	_trail.begin(a, player.weapon, player.visual.blade_reach())
	combat.attack_started.emit(a)

## Avanco encurtado para nao atravessar o alvo.
func _lunge_distance(a: AttackData) -> float:
	var d := a.lunge
	for t in combat.targets():
		if t.height > 1.0: continue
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

func skill_launcher() -> void:
	if not combat.spend(&"s1", SKILLS[&"s1"]): return
	player.end_dash()
	_begin(player.weapon.launcher)

func skill_spin() -> void:
	if not combat.spend(&"s2", SKILLS[&"s2"]): return
	player.end_dash()
	_begin(player.weapon.spin, false)

func skill_barrage() -> void:
	if not player.pistols_equipped:
		combat.skill_denied.emit(&"s3")
		return
	if not combat.spend(&"s3", SKILLS[&"s3"]): return
	_flush()
	barrage_left = 6
	barrage_timer = 0.0
	gun_pose = 0.85
	combat.last_attack = &"barrage"

func skill_wave() -> void:
	if not combat.spend(&"sq", SKILLS[&"sq"]): return
	player.end_dash()
	_begin(player.weapon.wave)

func _flush() -> void:
	if _pending == null: return
	var a := _pending
	_pending = null
	combat.attack_impact.emit(a)
	if a.id == &"wave":
		Fx.launch_wave(combat, player.global_position + Vector3(0, 1.15, 0), player.forward(), a)
		return
	var w := player.weapon
	combat.melee((w.dash_range if a.use_dash_range else w.attack_range) + a.range_bonus, a.arc_cos, roundi(a.damage * w.damage_mult), a.kind, a.lift)

# --- pistolas ----------------------------------------------------------------------
func fire() -> void:
	if not player.pistols_equipped or pistol_cooldown > 0.0 or player.state == Player.State.LATCH: return
	pistol_cooldown = PISTOL_COOLDOWN
	gun_pose = maxf(gun_pose, 0.55)
	if barrage_left <= 0: combat.last_attack = &"pistol"
	if player.state != Player.State.DASH: player.face(player.camera.yaw)
	var side := gun_side % 2                  # 0 esquerda, 1 direita, como no original
	gun_side += 1
	var r := combat.aim_ray(PISTOL_RANGE, PISTOL_ASSIST)
	var end: Vector3 = r.point
	_aim_point = end if (r.origin as Vector3).distance_to(end) > 3.0 else r.origin + r.dir * 6.0
	_recoil[side] = 1.0
	combat.shot_fired.emit(side, _muzzle(side), end, r.kind, r.normal)
	var t: Target = r.target
	if t: combat.apply_hit(t, PISTOL_DAMAGE, &"gun", 2.5 if t.height > 0.2 else 0.0, end, r.dir)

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
	var in_hand := (weapon_out and not aim) if not player.showcase else player.showcase_armed
	_dissolve_hand = move_toward(_dissolve_hand, 0.0 if in_hand else 1.0, delta / 0.13)
	_dissolve_back = move_toward(_dissolve_back, 1.0 if in_hand else 0.0, delta / 0.20)
	v.hand_sword.visible = _dissolve_hand < 0.99
	v.back_sword.visible = _dissolve_back < 0.99
	v.hand_sword.set_instance_shader_parameter(&"dissolve", _dissolve_hand)
	v.back_sword.set_instance_shader_parameter(&"dissolve", _dissolve_back)
	_charge = lerpf(_charge, 1.0 if player.animator.attacking() or special_active else 0.10, 1.0 - exp(-10.0 * delta))
	v.hand_sword.set_instance_shader_parameter(&"charge", _charge)
	v.back_sword.set_instance_shader_parameter(&"charge", 0.04)
	for i in 2:
		v.hand_guns[i].visible = player.pistols_equipped and rig.aim_weight[i] > 0.12
		v.holster_guns[i].visible = player.pistols_equipped and not v.hand_guns[i].visible
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 1.0
	var wp := player.weapon
	var hitting := player.animator.attacking()
	var on_guard := in_hand and not hitting and not moving and player.is_on_floor() and player.state == Player.State.GROUND and not player.animator.reacting()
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
	if combat.kit == self and not Engine.is_in_physics_frame(): _trail.sample(player.visual.blade_transform(), player, _trail_on)
