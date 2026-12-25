class_name HeroAnimator
extends Node
## Escolhe e mistura as animacoes do corpo a partir do estado do Player.
## Golpes usam velocidade variavel: a preparacao cabe no tempo de resposta do combate
## e a finalizacao toca em ritmo natural, podendo ser cancelada pelo proximo golpe.

# clipe -> velocidade natural (m/s), medida no contato do pe com o chao
const GAIT := {&"walk_relaxed": 0.95, &"jog": 5.2, &"sprint": 7.5, &"crouch_walk": 0.9}

var visual: HeroVisual
var player: Player

var current: StringName = &""
var _attack: AttackData = null
var _phase := 0                          ## 0 livre, 1 preparacao, 2 finalizacao
var _rate := [1.0, 1.0]
var _attack_clock := 0.0
var _busy := 0.0                         ## tempo restante de um clipe "solto" (pouso, pulo duplo)
var _idle_time := 0.0
var _react := false                      ## tocando reacao a um golpe
var _spin := 0.0
var _spin_time := 0.0
var _spin_len := 0.0

func setup(p: Player, v: HeroVisual) -> void:
	player = p
	visual = v

func play(clip: StringName, blend := 0.15, speed := 1.0, from := -1.0, to := -1.0) -> void:
	current = clip
	visual.anim.speed_scale = 1.0
	if from >= 0.0 or to >= 0.0: visual.anim.play_section(clip, from, to, blend, speed)
	else: visual.anim.play(clip, blend, speed)

func one_shot(clip: StringName, blend: float, speed: float, from: float, to: float, hold := -1.0) -> void:
	_phase = 0
	_react = false
	play(clip, blend, speed, from, to)
	visual.anim.seek(from, false)
	_busy = hold if hold >= 0.0 else (to - from) / speed

func attack(a: AttackData, hit_delay: float) -> void:
	_attack = a
	_react = false
	_phase = 1
	_attack_clock = 0.0
	_busy = 0.0
	current = a.clip
	_rate = [(a.t_hit - a.t_from) / maxf(hit_delay, 0.02), (a.t_to - a.t_hit) / maxf(a.recover, 0.05)]
	visual.anim.speed_scale = 1.0
	visual.anim.play_section(a.clip, a.t_from, a.t_to, 0.05, _rate[0])
	visual.anim.seek(a.t_from, false)
	if a.body_spin != 0.0:
		_spin = a.body_spin * TAU
		_spin_len = a.duration * player.weapon.speed_mult
		_spin_time = 0.0

func attacking() -> bool:
	return _phase != 0

func reacting() -> bool:
	return _react and _busy > 0.0

func cancel() -> void:
	_phase = 0
	_react = false
	_busy = 0.0
	_spin_len = 0.0
	visual.rotation.y = PI

func update(delta: float) -> void:
	_update_spin(delta)
	if _phase == 1 and visual.anim.current_animation_position >= _attack.t_hit - 0.004:
		_phase = 2
		visual.anim.speed_scale = _rate[1] / _rate[0]
	if _phase == 2:
		_attack_clock += delta
		# desacelera no fim da finalizacao para dar peso
		var k := clampf(_attack_clock / _attack.recover, 0.0, 1.0)
		visual.anim.speed_scale = _rate[1] / _rate[0] * lerpf(1.45, 0.45, k)
		var moving := player.wants_to_move and player.attack_timer <= 0.0
		if k >= 1.0 or (moving and k > 0.35) or not visual.anim.is_playing(): _phase = 0
	if _phase != 0: return
	if _busy > 0.0:
		_busy -= delta
		if current in [&"idle_shakeoff", &"idle_foldarms", &"idle_subtle"] and (player.wants_to_move or player.state != Player.State.GROUND or player.combat.aiming()): _busy = 0.0
		if player.wants_to_move and player.is_on_floor() and _busy > 0.0 and current in [&"jump_land", &"land_three_point", &"hit_chest", &"hit_head"]: _busy = 0.0
		if _busy > 0.0: return
	_locomotion()

func _update_spin(delta: float) -> void:
	if _spin_len <= 0.0: return
	_spin_time += delta
	var k := clampf(_spin_time / _spin_len, 0.0, 1.0)
	visual.rotation.y = PI + _spin * (1.0 - pow(1.0 - k, 2.2))
	if k >= 1.0:
		_spin_len = 0.0
		visual.rotation.y = PI

func _loop(clip: StringName, blend: float, speed := 1.0) -> void:
	if current != clip or not visual.anim.is_playing():
		# troca de marcha preserva a fase da passada
		var phase := 0.0
		if GAIT.has(clip) and GAIT.has(current) and visual.anim.current_animation == String(current):
			phase = fposmod(visual.anim.current_animation_position / visual.anim.current_animation_length, 1.0)
		play(clip, blend, 1.0)
		if phase > 0.0: visual.anim.seek(phase * visual.anim.get_animation(clip).length, false)
	visual.anim.speed_scale = speed

## Pose parada de um clipe. O zero vai na velocidade do proprio clipe, nunca em speed_scale:
## speed_scale = 0 congela tambem a transicao, e o corpo ficava preso na pose anterior
## (de cabeca para baixo, quando agarrava a parede no meio do mortal).
func _hold(clip: StringName, at: float, blend: float) -> void:
	if current == clip and visual.anim.is_playing(): return
	play(clip, blend, 0.0)
	visual.anim.seek(at, false)

func _locomotion() -> void:
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if speed > 0.25 or player.state != Player.State.GROUND: _idle_time = 0.0
	match player.state:
		Player.State.LATCH:
			_hold(&"climb_wall", 0.0, 0.14)
		Player.State.DASH:
			_loop(&"wall_run", 0.05, 0.35)
		Player.State.AIR:
			if player.velocity.y < -9.0: _loop(&"freefall", 0.35)
			else: _loop(&"jump_air", 0.22)
		Player.State.CROUCH:
			if speed < 0.25: _loop(&"crouch_idle", 0.22)
			else: _loop(&"crouch_walk", 0.18, clampf(speed / GAIT[&"crouch_walk"], 0.6, 3.1))
		_:
			if player.showcase: _loop(player.showcase_clip(), 0.35)
			elif speed < 0.25:
				_loop(player.idle_clip(), 0.24)
				_fidget()
			elif speed < 2.8: _loop(&"walk_relaxed", 0.2, clampf(speed / GAIT[&"walk_relaxed"], 0.7, 2.3))
			elif speed < 7.0: _loop(&"jog", 0.2, clampf(speed / GAIT[&"jog"], 0.7, 1.35))
			else: _loop(&"sprint", 0.22, clampf(speed / GAIT[&"sprint"], 0.9, 1.4))

## Parado por um tempo, o personagem se solta: pequenos gestos quebram a repeticao.
func _fidget() -> void:
	_idle_time += get_process_delta_time()
	if player.combat.sword_out or player.combat.aiming(): _idle_time = 0.0
	if _idle_time < 9.0: return
	_idle_time = randf_range(-6.0, 0.0)
	var clip: StringName = [&"idle_shakeoff", &"idle_foldarms", &"idle_subtle"][randi() % 3]
	var len := minf(visual.anim.get_animation(clip).length, 6.0)
	one_shot(clip, 0.45, 1.0, 0.0, len, len - 0.5)

# --- eventos de movimento -----------------------------------------------------------
func on_jump() -> void:
	one_shot(&"jump_start", 0.06, 1.7, 0.16, 0.62)

func on_double_jump(directional: bool) -> void:
	if directional: one_shot(&"backflip", 0.05, 2.5, 0.72, 1.62)
	else: one_shot(&"ninjajump_start", 0.06, 1.6, 0.10, 0.80)

func on_wall_jump() -> void:
	one_shot(&"backflip", 0.05, 2.4, 0.72, 1.62)

func on_land(impact: float) -> void:
	if _phase != 0 or _react or not player.alive: return
	if impact > 15.5: one_shot(&"land_three_point", 0.06, 1.25, 0.50, 1.40)
	elif impact > 4.0: one_shot(&"jump_land", 0.05, 1.5, 0.14, 0.95)

# --- golpes recebidos -----------------------------------------------------------------
## Um golpe forte derruba e levanta; um leve so' aparece se o corpo nao estiver ocupado atacando.
func on_hurt(strong: bool) -> void:
	if strong:
		cancel()
		one_shot(&"hit_knockback", 0.05, 1.12, 0.0, 0.82)
		_react = true
	elif _phase == 0 and not reacting():
		one_shot([&"hit_chest", &"hit_head"][randi() % 2], 0.05, 1.25, 0.0, 0.34)
		_react = true

func on_death() -> void:
	cancel()
	one_shot(&"death_b", 0.08, 1.05, 0.15, 2.45, 1e6)
	_react = true
