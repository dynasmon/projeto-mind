class_name Enemy
extends Target
## Inimigo das hordas. Persegue, cerca, avisa e ataca; sente cada golpe, voa, cai, levanta e morre em sombra.
## Os numeros vem de EnemyData; quem libera a vez de atacar e' a horda (Horde), para ninguem ser massacrado de uma vez.

signal attack_warned(e: Enemy, a: EnemyAttack)
signal attack_swung(e: Enemy, a: EnemyAttack)                                  ## a arma comeca a cair
signal attack_struck(e: Enemy, a: EnemyAttack, at: Vector3, landed: bool)
signal emerged(e: Enemy)
signal enraged(e: Enemy)
signal vanished(e: Enemy)
signal cheered(e: Enemy)

enum State { OFF, EMERGE, HUNT, ATTACK, STAGGER, AIR, DOWN, RISE, DEAD }

const LIFT_GRAVITY := 19.5
const LAYER := 4                          ## mesma camada dos bonecos: o jogador esbarra neles
const DISSOLVE := 1.25
const TOKEN_PATIENCE := 1.8               ## segundos com a vez de atacar sem alcancar o jogador
const ABYSS := -5.0                       ## abaixo disto saiu do mapa: volta pelo portal
const THREAT := [Color("d8d2c4"), Color("e8c25a"), Color("ff8a3c"), Color("ff3347")]

var data: EnemyData
var horde: Horde
var player: Player
var state := State.OFF
var speed_mult := 1.0
var damage_mult := 1.0
var angry := false
var attack: EnemyAttack
var yaw := 0.0

var _vis: Node3D
var _mesh: MeshInstance3D
var _anim: AnimationPlayer
var _flex: Flex
var _shape: CollisionShape3D
var _clock := 0.0                         ## tempo no estado atual
var _strike := 0                          ## impactos ja' resolvidos do ataque
var _cool := {}                           ## ataque -> recarga
var _pause := 0.0
var _poise := 0.0
var _poise_t := 0.0
var _knock := Vector3.ZERO
var _bound := 0.0
var _token := &""
var _token_t := 0.0                       ## ha' quanto tempo segura a vez sem atacar
var _orbit := 1.0
var _think := 0.0
var _path := PackedVector3Array()
var _path_i := 0
var _direct := true
var _aim := Vector3.ZERO                  ## onde a pancada vai cair
var _flash := 0.0
var _dissolve := 1.0
var _eyes := 0.6
var _aura := Color(0, 0, 0, 0)
var _aura_to := Color(0, 0, 0, 0)
var _sent := {}
var _clip: StringName = &""
var _anim_acc := 0.0
var _exit := Vector3.ZERO                 ## passo de saida do portal
var _step_acc := 0.0
var _evade_cd := 0.0
var _party := 0.0                         ## o jogador caiu: tempo ate' comemorar
var _swing := 0                           ## cortes ja' anunciados do ataque
var _cut_until := 0.0                     ## o rastro da arma fica aberto ate' aqui (relogio do ataque)
var _trails: Array[BladeTrail] = []
var _tips: Array = []                     ## [osso, ponta] de cada arma
static var _materials := {}

func setup(d: EnemyData, h: Horde, p: Player) -> void:
	data = d
	horde = h
	player = p
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)
	radius = d.radius
	center_y = d.tall * 0.58
	top_y = d.tall * 1.06
	skin = d.girth
	heavy = d.weight < 0.5
	_shape = CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = d.radius * 0.85
	c.height = maxf(d.tall, c.radius * 2.0 + 0.05)
	_shape.shape = c
	_shape.position.y = c.height * 0.5
	add_child(_shape)
	_vis = (load("res://assets/monsters/%s.glb" % d.model) as PackedScene).instantiate()
	_vis.name = "Visual"
	_vis.scale = Vector3.ONE * d.scale
	_vis.rotation.y = PI                       # o modelo olha para +Z; o jogo usa -Z como frente
	add_child(_vis)
	_mesh = _vis.find_children("*", "MeshInstance3D", true, false)[0]
	_mesh.layers = HeroVisual.DYNAMIC_LAYER
	_mesh.extra_cull_margin = 1.5
	_apply_materials()
	var src: Node = (load("res://assets/monsters/%s.glb" % d.anims) as PackedScene).instantiate()
	_anim = AnimationPlayer.new()
	_anim.name = "Animacao"
	_anim.add_animation_library(&"", (src.get_node("AnimationPlayer") as AnimationPlayer).get_animation_library(&""))
	_vis.add_child(_anim)
	_anim.root_node = _anim.get_path_to(_vis)
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	src.free()
	var sk := _mesh.get_parent() as Skeleton3D
	for t: Array in [[&"weapon_r", d.tip_r], [&"weapon_l", d.tip_l]]:
		if (t[1] as Vector3).length() > 0.1: _tips.append([sk.find_bone(t[0]), t[1]])
	for t in _tips:
		var trail := BladeTrail.new()
		trail.name = "Rastro"
		add_child(trail)
		_trails.append(trail)
	sk.skeleton_updated.connect(_sample_trails)
	_flex = Flex.new()
	_flex.name = "Mola"
	_flex.stiffness = 150.0 if d.weight > 0.5 else 190.0
	sk.add_child(_flex)
	if sk.find_bone("capa_0_0") >= 0: _setup_cape(sk)
	visible = false
	set_physics_process(false)
	set_process(false)

## Um jogo de materiais por classe: cor da pele, pintura de guerra e brasa dos olhos.
func _apply_materials() -> void:
	if not _materials.has(data.id):
		var a: Array[Material] = []
		for i in _mesh.mesh.get_surface_count():
			var m := (_mesh.mesh.surface_get_material(i) as ShaderMaterial).duplicate() as ShaderMaterial
			m.set_shader_parameter(&"glow_color", data.eye_color)
			if m.resource_name in ["mon_orc", "mon_goblin"]:
				var base: Color = m.get_shader_parameter(&"tint")
				m.set_shader_parameter(&"tint", base * data.tint)
				m.set_shader_parameter(&"paint", data.paint)
				m.set_shader_parameter(&"paint_color", data.paint_color)
			a.append(m)
		_materials[data.id] = a
	var set: Array = _materials[data.id]
	for i in set.size(): _mesh.set_surface_override_material(i, set[i])

func _setup_cape(sk: Skeleton3D) -> void:
	var s := SpringBoneSimulator3D.new()
	s.name = "Capa"
	sk.add_child(s)
	s.setting_count = 3
	for i in 3:
		s.set_root_bone_name(i, "capa_%d_0" % i)
		s.set_end_bone_name(i, "capa_%d_3" % i)
		s.set_extend_end_bone(i, true)
		s.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
		s.set_end_bone_length(i, 0.2)
		s.set_radius(i, 0.05)
		s.set_stiffness(i, 0.9)
		s.set_drag(i, 0.45)
		s.set_gravity(i, 1.0)
		s.set_gravity_direction(i, Vector3.DOWN)
		s.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_WORLD_ORIGIN)
		s.set_enable_all_child_collisions(i, true)
	for b: Array in [["pelvis", 0.20, 0.5], ["thigh_l", 0.13, 0.6], ["thigh_r", 0.13, 0.6], ["spine_02", 0.22, 0.5]]:
		var c := SpringBoneCollisionCapsule3D.new()
		c.bone_name = b[0]
		c.radius = b[1]
		c.height = b[2]
		c.position_offset = Vector3(0, 0.12, 0)
		s.add_child(c)

# --- vida e morte ----------------------------------------------------------------------
## Sai do portal em `at`, andando na direcao `dir`.
func spawn(at: Vector3, dir: Vector3, hp_mult: float, dmg_mult: float, spd_mult: float) -> void:
	max_hp = maxi(1, roundi(data.max_hp * hp_mult))
	hp = max_hp
	damage_mult = dmg_mult
	speed_mult = spd_mult
	alive = true
	angry = false
	height = 0.0
	lift_vel = 0.0
	velocity = Vector3.ZERO
	_knock = Vector3.ZERO
	_bound = 0.0
	_poise = 0.0
	_cool.clear()
	_pause = randf_range(0.2, 0.9)
	_orbit = 1.0 if randf() < 0.5 else -1.0
	_evade_cd = randf_range(1.0, 3.0)
	_party = randf_range(0.5, 2.2)
	_exit = dir.normalized()
	global_position = at
	yaw = atan2(-_exit.x, -_exit.z)
	rotation.y = yaw
	_place()
	reset_physics_interpolation()
	_flash = 0.0
	_dissolve = 0.72
	_eyes = 1.0
	_aura = Color(0, 0, 0, 0)
	_aura_to = _aura
	_sent.clear()
	_flex.calm()
	for t in _trails: t.wipe()
	_shape.set_deferred(&"disabled", false)      # adiado como em dismiss(): quem volta no mesmo quadro nao fica sem colisao
	collision_layer = LAYER
	visible = true
	add_to_group("alvos")
	set_physics_process(true)
	set_process(true)
	_clip = &""
	_go(State.EMERGE)

func take_hit(damage: int, kind: StringName, lift: float, _point: Vector3, dir: Vector3) -> void:
	if not alive: return
	hp = maxi(0, hp - damage)
	_flash = 1.0
	_eyes = 1.0
	var local := global_basis.inverse() * dir
	var power: float = {&"heavy": 9.0, &"starter": 7.5, &"gun": 2.2, &"tick": 1.6}.get(kind, 5.0)
	_flex.kick(Vector3(-local.z, randf_range(-0.6, 0.6), local.x) * power * (1.0 if data.weight > 0.5 else 0.55))
	hit.emit(self, damage, kind)
	if hp <= 0:
		_die(kind, lift, dir)
		return
	# resistencia: golpes somam e, passando do limite, interrompem o ataque
	_poise += damage * (1.6 if kind in [&"heavy", &"starter"] else (0.45 if kind in [&"gun", &"tick"] else 1.0))
	_poise_t = 1.8
	var push: float = {&"heavy": 5.5, &"starter": 4.5, &"gun": 0.7, &"tick": 0.0}.get(kind, 2.2)
	var guarded := attack != null and attack.armor and state == State.ATTACK
	if state != State.AIR: _knock = dir * push * data.weight * (0.35 if guarded else 1.0)
	var up := lift * data.weight
	_knock.y = 0.0                                          # magia que vem do ceu nao empurra para baixo do chao
	if up > 2.6 and not guarded and state != State.EMERGE:
		lift_vel = maxf(lift_vel, up)
		_knock = Vector3(dir.x, 0.0, dir.z) * push * 0.45 * data.weight
		_drop_attack()
		if state != State.AIR: _go(State.AIR)
	elif state == State.AIR:
		if lift > 0.0: lift_vel = maxf(lift_vel, lift * 0.8)
		else: lift_vel = maxf(lift_vel, 1.6)              # cada acerto segura o alvo no ar
	elif _poise >= data.poise and not guarded and state in [State.HUNT, State.ATTACK, State.STAGGER, State.EMERGE]:
		_poise = 0.0
		_drop_attack()
		_go(State.STAGGER)
	if not angry and data.enrage_at > 0.0 and hp <= max_hp * data.enrage_at: _enrage()

func _enrage() -> void:
	angry = true
	_aura_to = Color(1.0, 0.10, 0.05, 0.9)
	enraged.emit(self)

func _die(kind: StringName, lift: float, dir: Vector3) -> void:
	alive = false
	_drop_attack()
	remove_from_group("alvos")
	collision_layer = 0
	_knock = Vector3(dir.x, 0.0, dir.z) * (7.0 if kind in [&"heavy", &"starter"] else 3.5) * clampf(data.weight + 0.25, 0.3, 1.0)
	if (lift > 1.5 or height > 0.2) and data.weight > 0.3: lift_vel = maxf(lift_vel, clampf(lift, 3.0, 6.0) * data.weight)
	_aura_to = Color(0, 0, 0, 0)
	_go(State.DEAD)
	died.emit(self)

func pull(to: Vector3, force: float, delta: float) -> void:
	if not alive or state == State.EMERGE: return
	var d := to - global_position
	d.y = 0.0
	var k := 1.0 if data.weight > 0.5 else 0.38
	_knock = _knock.lerp(d.limit_length(1.0) * force * k, 1.0 - exp(-10.0 * delta))
	if state == State.ATTACK and data.weight > 0.5:
		_drop_attack()
		_go(State.STAGGER)

func bind(seconds: float) -> void:
	if not alive: return
	_bound = maxf(_bound, seconds * (1.0 if data.weight > 0.3 else 0.45))
	if data.weight > 0.3:
		_drop_attack()
		if state in [State.HUNT, State.ATTACK]: _go(State.STAGGER)

func set_aura(c: Color) -> void: _aura_to = c if not angry else Color(1.0, 0.10, 0.05, 0.9)

## Some na hora (fim da horda, volta ao menu).
func dismiss() -> void:
	_drop_attack()
	remove_from_group("alvos")
	alive = false
	state = State.OFF
	visible = false
	collision_layer = 0
	_shape.set_deferred(&"disabled", true)
	set_physics_process(false)
	set_process(false)

# --- maquina de estados ------------------------------------------------------------------
func _go(s: State) -> void:
	state = s
	_clock = 0.0
	match s:
		State.EMERGE:
			if data.tall > 1.8: _loop(data.walk_clip, 0.0, _exit_speed() / data.walk_speed)
			else: _loop(data.run_clip, 0.0, maxf(_exit_speed() / data.run_speed, 0.6))
		State.HUNT:
			_think = 0.0
			_clip = &""
		State.STAGGER: _once([&"hit_chest", &"hit_head"][randi() % 2] if _bound <= 0.0 else &"dizzy", 0.05, 0.42 / data.stagger_time if _bound <= 0.0 else 1.0)
		State.AIR:
			_once(&"knockdown", 0.06, 1.0, 0.07, 0.27)
		State.DOWN: _once(&"knockdown", 0.08, 1.0, 0.27, 0.62)
		State.RISE: _once(&"getup", 0.12, 1.75, 0.12, 1.5)
		State.DEAD:
			var clip: StringName = &"death_c" if height > 0.2 or lift_vel > 0.0 else [&"death_c", &"death_b", &"death_d"][randi() % 3]
			_once(clip, 0.08, 1.25, 0.10 if clip == &"death_c" else 0.0)

func _physics_process(delta: float) -> void:
	delta *= Game.enemy_time
	if delta <= 0.0: return
	_clock += delta
	for k: EnemyAttack in _cool: _cool[k] = maxf(0.0, _cool[k] - delta)
	_pause = maxf(0.0, _pause - delta)
	_evade_cd = maxf(0.0, _evade_cd - delta)
	_bound = maxf(0.0, _bound - delta)
	if _poise_t > 0.0:
		_poise_t -= delta
		if _poise_t <= 0.0: _poise = 0.0
	var move := Vector3.ZERO
	match state:
		State.EMERGE:
			move = _exit * _exit_speed()
			if _clock > (1.05 if data.tall < 1.8 else 1.35):
				emerged.emit(self)
				_go(State.HUNT)
		State.HUNT: move = _hunt(delta)
		State.ATTACK: move = _tick_attack(delta)
		State.STAGGER:
			if _clock >= data.stagger_time and _bound <= 0.0: _go(State.HUNT)
		State.AIR: _tick_air(delta)
		State.DOWN:
			if _clock > 0.55: _go(State.RISE)
		State.RISE:
			if _clock > 0.78:
				_pause = maxf(_pause, 0.35)
				_go(State.HUNT)
		State.DEAD:
			_tick_air(delta)
			if _clock > 0.85 + DISSOLVE:
				vanished.emit(self)
				dismiss()
				return
	# salto interrompido por golpe, prisao ou puxao: o corpo termina de cair em vez de ficar suspenso
	if height > 0.0 and not state in [State.AIR, State.DEAD] and not (state == State.ATTACK and attack.lunge_from > 0.0):
		lift_vel -= LIFT_GRAVITY * delta
		height = maxf(0.0, height + lift_vel * delta)
		if height <= 0.0: lift_vel = 0.0
	_knock = _knock.lerp(Vector3.ZERO, 1.0 - exp(-(3.2 if height > 0.05 else 7.5) * delta))
	var h := Vector3(velocity.x, 0, velocity.z).lerp(move, 1.0 - exp(-data.accel * delta))
	if state in [State.STAGGER, State.DOWN, State.RISE, State.DEAD, State.AIR] or _bound > 0.0: h = Vector3.ZERO
	var fall := velocity.y
	velocity = (h + _knock) * Game.enemy_time
	if height > 0.0: floor_snap_length = 0.0       # no ar quem manda e' `height`; a busca de chao anularia o salto
	else:
		floor_snap_length = 0.4
		velocity.y = -2.0 if is_on_floor() else maxf(fall - 25.0 * delta, -20.0)
	move_and_slide()
	if global_position.y < ABYSS and alive: horde.rescue(self)
	velocity = Vector3(h.x, velocity.y, h.z)
	rotation.y = yaw
	_place()

## Os pesados saem do portao andando; os goblins, correndo.
func _exit_speed() -> float: return 1.7 if data.tall > 1.8 else 2.6

## O corpo sobe e desce por `height`; o no' continua no chao.
func _place() -> void:
	_vis.position.y = height + data.sole * data.scale
	_shape.position.y = (_shape.shape as CapsuleShape3D).height * 0.5 + height

func _tick_air(delta: float) -> void:
	if height <= 0.0 and lift_vel <= 0.0: return
	height += lift_vel * delta
	lift_vel -= LIFT_GRAVITY * delta
	if height > 0.0: return
	var impact := -lift_vel
	height = 0.0
	lift_vel = 0.0
	Fx.body_fell(global_position, clampf(impact / 9.0, 0.2, 1.0), data.weight < 0.5)
	if state == State.AIR: _go(State.DOWN)

func _turn(to_yaw: float, delta: float, rate := 1.0) -> void:
	yaw = wrapf(yaw + clampf(wrapf(to_yaw - yaw, -PI, PI), -data.turn_rate * rate * delta, data.turn_rate * rate * delta), -PI, PI)

func _to_player() -> Vector3:
	var d := player.global_position - global_position
	d.y = 0.0
	return d

# --- perseguicao -------------------------------------------------------------------------
func _hunt(delta: float) -> Vector3:
	var to := _to_player()
	var dist := to.length()
	var dir := to / maxf(dist, 0.001)
	if not player.alive:                       # o jogador caiu: param e comemoram
		_drop_attack()
		_turn(atan2(-dir.x, -dir.z), delta)
		_party -= delta
		if _party <= 0.0:
			_party = _anim.get_animation(data.cheer_clip).length + randf_range(1.0, 3.5)
			_once(data.cheer_clip, 0.2)
			cheered.emit(self)
		elif _clip != data.cheer_clip or not _anim.is_playing(): _locomote(Vector3.ZERO)
		return Vector3.ZERO
	if _token != &"":                          # ganhou a vez e o jogador fugiu: passa para outro
		_token_t += delta
		if _token_t > TOKEN_PATIENCE:
			_drop_attack()
			_pause = 0.5
	_think -= delta
	if _think <= 0.0:
		_think = randf_range(0.16, 0.26)
		_decide(dist)
		if state != State.HUNT: return Vector3.ZERO
	var fast := data.speed * speed_mult * (1.25 if angry else 1.0)
	var want := Vector3.ZERO
	var near := dist < data.wait_radius + 1.2 and _direct
	if near and _token == &"" and dist < data.wait_radius + 0.6:
		# sem vez de atacar: ronda o jogador em circulo, sem amontoar
		var side := Vector3(-dir.z, 0, dir.x) * _orbit
		want = side * fast * 0.42 + dir * clampf(dist - data.wait_radius, -1.0, 1.0) * fast * 0.7
	elif near and dist < data.keep_min: want = -dir * fast * 0.75
	elif near and dist < data.keep_max: want = Vector3(-dir.z, 0, dir.x) * _orbit * fast * (0.30 if data.keep_min > 2.0 else 0.0)
	else: want = _steer(dir) * fast
	want += _spread() * 2.4
	want = want.limit_length(fast)
	if _bound > 0.0: want = Vector3.ZERO
	# as pernas acompanham o passo, ate' 70 graus para o lado; a cabeca e' que nao larga o jogador
	var ahead := atan2(-dir.x, -dir.z)
	if want.length_squared() > 0.5:
		var off := wrapf(atan2(-want.x, -want.z) - ahead, -PI, PI)
		if not near: ahead += off
		elif absf(off) < 2.2: ahead += clampf(off, -1.2, 1.2)
	_turn(ahead, delta)
	_locomote(want)
	return want

## Caminho livre: vai reto. Com obstaculo no meio: segue a malha de navegacao.
func _steer(dir: Vector3) -> Vector3:
	if _direct or _path.is_empty(): return dir
	while _path_i < _path.size() - 1 and Vector2(_path[_path_i].x - global_position.x, _path[_path_i].z - global_position.z).length() < 0.5: _path_i += 1
	var d := _path[_path_i] - global_position
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.01 else dir

## Afasta dos companheiros proximos.
func _spread() -> Vector3:
	var push := Vector3.ZERO
	for e in horde.living:
		if e == self or not e.alive: continue
		var d := global_position - e.global_position
		d.y = 0.0
		var need := radius + e.radius + 0.35
		var l := d.length()
		if l < need and l > 0.001: push += d / l * (1.0 - l / need)
	return push

func _decide(dist: float) -> void:
	var from := global_position + Vector3(0, 0.45, 0)
	var q := PhysicsRayQueryParameters3D.create(from, player.global_position + Vector3(0, 0.45, 0), 1)
	_direct = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if not _direct:
		_path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, player.global_position, true)
		_path_i = 0
	if randf() < 0.05: _orbit = -_orbit
	if _direct and _evade_cd <= 0.0 and data.evade > 0.0 and dist < 3.0 and player.combat.busy() and randf() < data.evade:
		_evade_cd = randf_range(3.5, 6.0)
		var away := -_to_player().normalized()
		var side := randi() % 3
		_knock = (away if side == 0 else (away * 0.5 + away.cross(Vector3.UP) * (1.0 if side == 1 else -1.0)).normalized()) * 9.0
		_once([&"dodge_back", &"dodge_left", &"dodge_right"][side], 0.06, 1.7, 0.05, 0.75)
		state = State.STAGGER
		_clock = data.stagger_time - 0.38
		return
	if _pause > 0.0 or _bound > 0.0 or not _direct: return
	var pick: EnemyAttack = null
	var total := 0.0
	for a in data.attacks:
		# do circulo onde ronda ja' pode pedir a vez: so' entao avanca ate' o alcance do golpe
		var far := a.max_range + 0.9 if a.ranged else maxf(a.max_range + 0.9, data.wait_radius + 1.0)
		if _cool.get(a, 0.0) > 0.0 or dist < a.min_range or dist > far: continue
		total += a.weight
		if randf() * total <= a.weight: pick = a
	if pick == null: return
	if _token == &"":
		if not horde.take_token(self, pick.ranged): return
		_token = &"r" if pick.ranged else &"m"
		_token_t = 0.0
	if dist <= pick.max_range: _start_attack(pick)

# --- ataque --------------------------------------------------------------------------------
func _start_attack(a: EnemyAttack) -> void:
	attack = a
	_strike = 0
	_swing = 0
	_cool[a] = a.cooldown * randf_range(0.85, 1.25)
	state = State.ATTACK
	_clock = 0.0
	_aim = player.global_position
	_clip = a.clip
	_anim.speed_scale = 1.0
	_anim.play_section(a.clip, a.t_from, a.t_to, 0.12)
	_anim.seek(a.t_from, false)
	_eyes = 1.0
	attack_warned.emit(self, a)

func windup() -> float: return attack.windup / (1.18 if angry else 1.0)

func _peak() -> float: return attack.t_peak if attack.t_peak > attack.t_from else lerpf(attack.t_from, attack.t_hit, 0.55)

## Quanto dura a queda da arma: a velocidade natural do clipe, um pouco mais rapida. O resto do aviso e' preparacao.
func _fall() -> float: return minf((attack.t_hit - _peak()) / 1.15, windup() * (0.72 if attack.lunge_from > 0.0 else 0.5))

## Segundo do clipe em que o corpo deve estar `at` segundos depois do aviso: arma sobe e para no alto, cai de uma vez, recolhe.
func clip_time(at: float) -> float:
	var a := attack
	var w := windup()
	var fall := _fall()
	if at < w - fall:
		var x := maxf(0.0, at) / (w - fall)
		return lerpf(a.t_from, _peak(), x * (2.0 - x))
	if at < w: return lerpf(_peak(), a.t_hit, (at - w + fall) / fall)
	return lerpf(a.t_hit, a.t_to, minf((at - w) / a.recover, 1.0))

func _tick_attack(delta: float) -> Vector3:
	var a := attack
	var w := windup()
	var fall := _fall()
	var to := _to_player()
	var move := Vector3.ZERO
	var leap := a.lunge_from > 0.0
	if _swing == 0 and _clock >= w - (fall if not leap else fall * 0.4): _cut()
	if _clock < w:
		# mira ate' 72% da preparacao; depois trava: e' quando a esquiva para o lado funciona
		if _clock < w * (0.60 if leap else 0.72):
			_turn(atan2(-to.x, -to.z), delta, 0.9)
			_aim = player.global_position
		var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
		if a.lunge > 0.0:
			# o passo acompanha a queda da arma; o salto so' anda enquanto os pes estao no ar
			var t0 := w - fall - 0.10
			var t1 := w - 0.02
			if leap:
				var peak := _peak()
				t0 = w - fall + fall * (a.lunge_from - peak) / (a.t_hit - peak)
				t1 = w - fall + fall * (a.lunge_to - peak) / (a.t_hit - peak)
			var gap := maxf(0.0, (_aim - global_position).dot(fwd) - (a.area_at if a.area > 0.0 else a.reach * 0.62))
			if _clock > t0 and _clock < t1: move = fwd * minf(a.lunge, gap) / maxf(t1 - _clock, 0.05)
			move = move.limit_length(maxf(12.0, a.lunge / (t1 - t0)))
			if leap: height = sin(clampf((_clock - t0) / (t1 - t0), 0.0, 1.0) * PI) * 0.12 * a.lunge
	elif _strike == 0:
		height = 0.0
		_strike = 1
		_impact(a)
	elif _strike - 1 < a.extra_hits.size():
		var now := clip_time(_clock)
		if _swing == _strike and now >= a.extra_hits[_strike - 1] - 0.14: _cut()
		if now >= a.extra_hits[_strike - 1]:
			_strike += 1
			_impact(a)
	if state != State.ATTACK: return Vector3.ZERO
	if _clock >= w + a.recover: _end_attack()
	return move

## A arma desce: assobio e rastro comecam aqui, antes do impacto.
func _cut() -> void:
	_swing += 1
	_cut_until = INF
	if attack.projectile != &"" or attack.summon > 0: return
	var c := Color(0.95, 0.16, 0.10) if attack.kind == &"heavy" or attack.area > 0.0 else (Color(0.80, 0.30, 0.20) if data.tall > 1.8 else Color(0.62, 0.60, 0.52))
	for t in _trails: t.open(c, 1.0)
	attack_swung.emit(self, attack)

func _sample_trails() -> void:
	if not visible: return
	var on := state == State.ATTACK and attack != null and _swing > 0 and _clock < _cut_until
	var sk := _mesh.get_parent() as Skeleton3D
	var xf := sk.get_global_transform_interpolated()
	for i in _trails.size():
		var t := _trails[i]
		if not on: t.close()
		if not on and t.idle(): continue
		var bone := xf * sk.get_bone_global_pose(_tips[i][0])
		var tip: Vector3 = bone * (_tips[i][1] as Vector3)
		t.sample_line(bone.origin.lerp(tip, 0.45), tip, xf.origin + Vector3(0, data.tall * 0.55, 0), on)

## Onde a pancada em curso vai cair: o circulo de aviso acompanha este ponto ate' a mira travar.
func predicted_impact() -> Vector3:
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var go := 0.0
	if attack.lunge > 0.0 and _strike == 0: go = clampf((_aim - global_position).dot(fwd) - attack.area_at, 0.0, attack.lunge)
	return global_position + fwd * (go + attack.area_at)

func windup_progress() -> float: return clampf(_clock / windup(), 0.0, 1.0) if attack else 1.0

func _impact(a: EnemyAttack) -> void:
	_cut_until = _clock + 0.08
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var at := global_position + fwd * (a.area_at if a.area > 0.0 else a.reach * 0.6)
	var landed := false
	var dmg := a.damage * damage_mult * (1.15 if angry else 1.0)
	if a.projectile != &"": horde.hexes.throw_hex(self, a, dmg)
	elif a.summon > 0: horde.summon(self, a.summon)
	elif a.damage > 0:
		var to := player.global_position - (at if a.area > 0.0 else global_position)
		var flat := Vector3(to.x, 0, to.z)
		var close := false
		if a.area > 0.0: close = flat.length() < a.area + 0.3 and to.y < 1.1
		else: close = flat.length() < a.reach + 0.3 and absf(to.y) < data.tall and (flat.length() < 0.7 or absf(wrapf(atan2(-flat.x, -flat.z) - yaw, -PI, PI)) < deg_to_rad(a.arc))
		if close: landed = player.take_damage(dmg, a.kind, global_position, a.push, self)
		if a.shockwave: horde.hexes.shockwave(at, dmg * 0.6, self)
	attack_struck.emit(self, a, at, landed)

func _end_attack() -> void:
	_drop_attack()
	_pause = randf_range(data.patience.x, data.patience.y) * (0.6 if angry else 1.0)
	_go(State.HUNT)

func _drop_attack() -> void:
	if attack:
		horde.hexes.cancel_warning(self)
		attack = null
		if state == State.ATTACK: height = maxf(height, 0.0)
	if _token != &"":
		horde.give_token(self, _token == &"r")
		_token = &""

# --- animacao ------------------------------------------------------------------------------
func _loop(clip: StringName, blend: float, speed := 1.0) -> void:
	if _clip != clip:
		_clip = clip
		_anim.play(clip, blend, 1.0)
		if blend <= 0.0 or clip in [data.run_clip, data.walk_clip]: _anim.seek(randf() * _anim.get_animation(clip).length, false)
	_anim.speed_scale = speed

func _once(clip: StringName, blend: float, speed := 1.0, from := 0.0, to := -1.0) -> void:
	_clip = clip
	_anim.speed_scale = 1.0
	if to > 0.0: _anim.play_section(clip, from, to, blend, speed)
	else: _anim.play_section(clip, from, _anim.get_animation(clip).length, blend, speed)
	_anim.seek(from, false)

func _locomote(v: Vector3) -> void:
	var s := Vector2(velocity.x, velocity.z).length()
	# recuando de frente para o jogador, o passo toca ao contrario
	var way := -1.0 if v.x * -sin(yaw) + v.z * -cos(yaw) < -0.35 * v.length() - 0.01 else 1.0
	if s < 0.35 and v.length() < 0.5: _loop(data.idle_clip, 0.22)
	elif s < data.walk_speed * 2.6 and data.walk_clip != data.run_clip: _loop(data.walk_clip, 0.18, way * clampf(s / data.walk_speed, 0.7, 2.6))
	else: _loop(data.run_clip, 0.16, way * clampf(s / data.run_speed, 0.55, 1.9))
	# passos audiveis dos pesados
	if data.step != &"" and s > 0.8:
		_step_acc += s * get_physics_process_delta_time()
		if _step_acc > data.tall * 0.62:
			_step_acc = 0.0
			horde.on_step(self)

func _process(delta: float) -> void:
	var dt := delta * Game.enemy_time
	# longe da camera a animacao roda a 20 quadros por segundo
	_anim_acc += dt
	var cam := get_viewport().get_camera_3d()
	var far := cam != null and cam.global_position.distance_squared_to(global_position) > 260.0
	if not far or _anim_acc > 0.05:
		if state == State.ATTACK and attack:
			# o clipe segue o relogio do ataque: a arma toca o alvo exatamente quando o dano acontece
			var shown := _clock - (1.0 - Engine.get_physics_interpolation_fraction()) * get_physics_process_delta_time() * Game.enemy_time
			_anim.advance(maxf(0.0, clip_time(shown) - _anim.current_animation_position))
		else: _anim.advance(_anim_acc)
		_anim_acc = 0.0
	_flash = maxf(0.0, _flash - delta * 8.5)
	_flex.look_to = _gaze()
	_flex.lean_to = deg_to_rad(attack.aim_up) if state == State.ATTACK and attack and _clock < windup() + 0.12 else 0.0
	_eyes = lerpf(_eyes, (1.0 if state == State.ATTACK or angry else 0.55) if alive else 0.0, 1.0 - exp(-4.0 * dt))
	if alive: _dissolve = maxf(0.0, _dissolve - dt / 0.8)
	else: _dissolve = clampf((_clock - 0.75) / DISSOLVE, 0.0, 1.0)
	_aura = _aura.lerp(_aura_to, 1.0 - exp(-6.0 * delta))
	_send(&"flash", _flash * _flash * 0.85)
	_send(&"dissolve", _dissolve)
	_send(&"eyes", _eyes)
	var a: Variant = _sent.get(&"aura")
	if a == null or not (a as Color).is_equal_approx(_aura):
		_sent[&"aura"] = _aura
		_mesh.set_instance_shader_parameter(&"aura", _aura)

## Para onde a cabeca vira em relacao ao corpo: segue o rosto do jogador, com menos forca no meio de um golpe.
func _gaze() -> Vector2:
	if not alive or not state in [State.HUNT, State.ATTACK]: return Vector2.ZERO
	var to := player.global_position + Vector3(0, 1.55, 0) - (global_position + Vector3(0, data.tall * 0.86, 0))
	var side := wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI)
	var far := Vector2(to.x, to.z).length()
	if absf(side) > 2.3 or far > 16.0: return Vector2.ZERO
	return Vector2(clampf(side, -0.95, 0.95), clampf(atan2(to.y, maxf(far, 0.9)), -0.45, 0.5)) * (0.4 if state == State.ATTACK else 1.0)

## So' envia ao servidor de renderizacao o que realmente mudou.
func _send(id: StringName, v: float) -> void:
	if absf(float(_sent.get(id, -1.0)) - v) < 0.004: return
	_sent[id] = v
	_mesh.set_instance_shader_parameter(id, v)

func bone_position(bone: StringName) -> Vector3:
	var sk := _mesh.get_parent() as Skeleton3D
	var b := sk.find_bone(bone)
	return sk.global_transform * sk.get_bone_global_pose(b).origin if b >= 0 else center()
