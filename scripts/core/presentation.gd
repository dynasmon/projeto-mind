class_name Presentation
extends Node
## Liga os sinais do jogo a som, efeitos, tremor de camera e hit-stop.
## Regras (Combat/Player) nao conhecem apresentacao; este e' o unico ponto de ligacao.

var player: Player
var camera: CameraRig

func setup(p: Player, c: CameraRig) -> void:
	player = p
	camera = c
	p.jumped.connect(_on_jumped)
	p.landed.connect(_on_landed)
	p.dashed.connect(_on_dashed)
	p.latched.connect(_on_latched)
	p.visual.rig.foot_contact.connect(_on_step)
	var k := p.combat
	k.attack_started.connect(_on_attack_started)
	k.attack_impact.connect(_on_attack_impact)
	k.hit_landed.connect(_on_hit)
	k.shot_fired.connect(_on_shot)
	k.skill_used.connect(_on_skill)
	k.skill_denied.connect(func(_id: StringName) -> void: Sfx.play(&"denied"))
	k.weapon_drawn.connect(_on_drawn)
	k.spell_cast.connect(_on_spell)
	k.special_ready.connect(_on_special_ready)
	k.special_started.connect(_on_special_started)
	p.hurt.connect(_on_hurt)
	p.evaded.connect(_on_evaded)
	p.died.connect(_on_player_died)
	p.healed.connect(func(v: float) -> void:
		if v >= 8.0: SpellFx.burst("mote", player.chest(), Vector3.UP, Color(1.0, 0.25, 0.3), 0.7, 0.4))

func watch(d: Dummy) -> void:
	d.died.connect(func(t: Target) -> void:
		Sfx.play(&"dummy_die", t.center())
		Fx.death_burst(t.center()))
	d.respawned.connect(func(t: Target) -> void: Sfx.play(&"dummy_back", t.center()))

# --- hordas ---------------------------------------------------------------------------
func watch_horde(h: Horde) -> void:
	h.wave_started.connect(func(_n: int, _t: int) -> void: Sfx.play(&"wave_start"))
	h.wave_cleared.connect(func(n: int, total: int) -> void:
		if n < total: Sfx.play(&"wave_clear"))
	h.boss_arrived.connect(func(e: Enemy) -> void:
		Sfx.play(&"ork_roar", e.center(), 4.0, 0.72)
		camera.add_trauma(0.5))

func watch_enemy(e: Enemy) -> void:
	e.died.connect(_on_enemy_died)
	e.attack_warned.connect(_on_enemy_warned)
	e.attack_swung.connect(func(x: Enemy, _a: EnemyAttack) -> void: Sfx.play(&"club_swing" if x.data.tall > 1.8 else &"blade_swing", x.center()))
	e.attack_struck.connect(_on_enemy_struck)
	e.enraged.connect(func(x: Enemy) -> void:
		Sfx.play(&"ork_roar", x.center(), 1.0)
		SpellFx.shock(x.center(), 2.6, 0.4, Color(1.0, 0.2, 0.1), 1.6, false))
	e.cheered.connect(func(x: Enemy) -> void: Sfx.play(StringName("%s_spot" % x.data.voice) if x.data.tall < 1.8 else &"ork_roar", x.top()))
	e.emerged.connect(func(x: Enemy) -> void:
		if randf() < 0.5: Sfx.play(StringName("%s_spot" % x.data.voice), x.top()))

func enemy_step(e: Enemy) -> void:
	Sfx.play(e.data.step, e.global_position)
	if e.data.tall < 2.0: return
	Fx.splash(e.global_position, 0.5)
	var d := e.global_position.distance_to(player.global_position)
	if d < 9.0: camera.add_trauma(0.05 * (1.0 - d / 9.0) * e.data.tall)

func _on_enemy_warned(e: Enemy, a: EnemyAttack) -> void:
	Sfx.play(StringName("%s_atk" % e.data.voice), e.top(), 0.0, 0.8 if e.data.threat >= 3 else 1.0)
	# brilho na arma: o aviso que se le de longe
	var at := e.bone_position(&"weapon_r")
	SpellFx.flare(at, Color(1.0, 0.35, 0.15) if a.kind == &"heavy" or a.area > 0.0 else Color(1.0, 0.85, 0.6), 0.9 + 0.5 * e.data.tall, 0.22)

func _on_enemy_struck(e: Enemy, a: EnemyAttack, at: Vector3, _landed: bool) -> void:
	if a.summon > 0:
		Sfx.play(&"ork_roar", e.center(), 4.0, 0.72)
		SpellFx.shock(e.center(), 7.0, 0.7, Color(1.0, 0.3, 0.15), 2.4, false)
		camera.add_trauma(0.45)
		return
	if a.projectile != &"": return
	if a.area > 0.0:
		var far := at.distance_to(player.global_position)
		SpellFx.shockwave(at, a.area * 1.9, 0.5, Color(1.0, 0.42, 0.16))
		SpellFx.burst("debris", at, Vector3.UP, Color(0.12, 0.11, 0.12), 1.0, a.area * 0.4)
		Sfx.play(&"club_slam", at, 2.0 if e.data.threat >= 3 else 0.0)
		camera.add_trauma(clampf(0.62 - far * 0.05, 0.08, 0.6))

func _on_enemy_died(t: Target) -> void:
	var e := t as Enemy
	Sfx.play(StringName("%s_die" % e.data.voice), e.center())
	# a sombra se solta quando o corpo ja' caiu
	get_tree().create_timer(0.85, false).timeout.connect(func() -> void:
		if not is_instance_valid(e) or not e.visible: return
		SpellFx.fade_to_shade(e.global_position, e.data.tall)
		Sfx.play(&"shade", e.global_position))

# --- jogador apanha ---------------------------------------------------------------------
func _on_hurt(i: Dictionary) -> void:
	var strong: bool = i.kind == &"heavy"
	Game.break_style(i.damage)
	Sfx.play(&"player_hit_heavy" if strong else &"player_hit", player.chest())
	Sfx.play(&"hero_pain", player.chest())
	camera.add_trauma(0.62 if strong else 0.30)
	Settings.vibrate(0.8 if strong else 0.4, 1.0 if strong else 0.3, 0.28 if strong else 0.14)
	if strong: Game.hitstop(0.07)
	SpellFx.wound(player.chest(), i.away, player.global_position, false, 0.7)
	SpellFx.flare(player.chest(), Color(1.0, 0.25, 0.2), 1.6 if strong else 1.0, 0.12)
	if i.absorbed > 0.0: SpellFx.shock(player.chest(), 1.3, 0.24, player.weapon.color, 1.3, false)      # a manopla ou as luas seguraram parte

func _on_evaded(_from: Vector3) -> void:
	Game.reward_evade()
	Sfx.play(&"evade")
	camera.kick_fov(4.0)
	SpellFx.shock(player.chest(), 1.6, 0.3, player.weapon.color, 1.6, false)

func _on_player_died() -> void:
	Sfx.play(&"hero_death", player.chest())
	Sfx.play(&"player_hit_heavy", player.chest())
	camera.add_trauma(0.8)
	SpellFx.mark(player.global_position, 1.6, Color(0.30, 0.01, 0.02), 1, 14.0, 1.6)

# --- especiais ----------------------------------------------------------------------------
func _on_special_ready() -> void:
	Sfx.play(&"special_ready")
	SpellFx.burst("mote", player.chest(), Vector3.UP, player.weapon.color if player.class_id == &"mago" else Color("ff2a40"), 1.0, 0.6)

func _on_special_started(id: StringName) -> void:
	Sfx.play(&"requiem_start" if id == &"requiem" else &"eclipse_start")
	Game.complete(&"special")
	camera.kick_fov(8.0)
	Settings.vibrate(0.6, 0.6, 0.4)

func _on_drawn(out: bool) -> void:
	if player.class_id == &"mago": Sfx.play(&"focus_draw" if out else &"focus_rest", player.chest())
	else: Sfx.play(&"draw" if out else &"sheathe", player.chest())

## Som de cada magia no instante em que ela sai; tambem o tremor das maiores.
const SPELL_SFX := {&"lua": &"moon_cast", &"plenilunio": &"moon_pillar", &"minguante": &"moon_nova", &"colunas": &"moon_pillar", &"orbita": &"moon_orbit", &"vitrais": &"glass_open", &"eclipse": &"eclipse_cast",
	&"agulhas": &"needle", &"chicote": &"blood_whip", &"espinhal": &"thorns", &"rosa": &"blood_burst", &"empalar": &"thorns", &"valsa": &"blood_waltz", &"correntes": &"chains", &"lanca": &"blood_lance",
	&"garra": &"claw", &"palma": &"thunder_clap", &"trovao": &"thunder_near", &"investida": &"thunder_clap", &"raio": &"thunder_near", &"passo": &"blink", &"gaiola": &"cage", &"abismo": &"abyss_rise"}
const SPELL_SHAKE := {&"plenilunio": 0.24, &"colunas": 0.26, &"minguante": 0.20, &"espinhal": 0.26, &"empalar": 0.28, &"rosa": 0.20, &"trovao": 0.30, &"raio": 0.36, &"palma": 0.18, &"passo": 0.22, &"abismo": 0.26, &"lanca": 0.22, &"gaiola": 0.20}

func _on_spell(id: StringName, i: Dictionary) -> void:
	var at: Vector3 = i.at if id in [&"plenilunio", &"colunas", &"vitrais", &"empalar", &"raio", &"abismo", &"correntes"] else player.chest()
	if SPELL_SFX.has(id): Sfx.play(SPELL_SFX[id], at)
	if SPELL_SHAKE.has(id): camera.add_trauma(SPELL_SHAKE[id])

# --- movimento ---------------------------------------------------------------------
func _on_step(_side: int, pos: Vector3) -> void:
	if not player.is_on_floor() or player.state == Player.State.DASH or player.showcase: return
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if speed < 0.6: return
	var k := clampf(speed / 9.8, 0.0, 1.0)
	var quiet := -9.0 if player.state == Player.State.CROUCH else 0.0
	Sfx.play(&"step", pos, lerpf(-7.0, 0.0, k) + quiet)
	if pos.y < 0.12: Sfx.play(&"step_wet", pos, lerpf(-8.0, 0.0, k) + quiet)
	if speed > 4.0 and pos.y < 0.12: Fx.splash(Vector3(pos.x, player.global_position.y, pos.z), 0.10 + 0.28 * k)
	if speed > 7.0:
		Sfx.play(&"cloth", pos)
		camera.land_dip(0.10)
	Game.complete(&"move")

func _on_jumped(kind: StringName) -> void:
	match kind:
		&"ground":
			Sfx.play(&"jump", player.global_position)
			Fx.splash(player.global_position, 0.45)
		&"double":
			Sfx.play(&"double_jump", player.global_position)
			Fx.air_ring(player.global_position + Vector3(0, 0.1, 0))
			Game.complete(&"double")
		&"wall":
			Sfx.play(&"double_jump", player.global_position, -2.0)
			Fx.air_ring(player.global_position + Vector3(0, 0.6, 0))
			Game.complete(&"wall")

func _on_landed(impact: float) -> void:
	if impact < 2.0: return
	var k := clampf(impact / 18.0, 0.0, 1.0)
	Sfx.play(&"land_heavy" if impact > 13.0 else &"land", player.global_position, lerpf(-8.0, 0.0, k))
	Fx.splash(player.global_position, 0.25 + 0.75 * k)
	camera.land_dip(0.8 + 2.6 * k)
	if impact > 13.0:
		camera.add_trauma(0.22)
		Fx.dummy_landed(player.global_position, 0.6)

func _on_dashed() -> void:
	Sfx.play(&"dash", player.chest())
	Fx.splash(player.global_position, 0.8)
	camera.kick_fov(5.0)
	Settings.vibrate(0.25, 0.0, 0.10)
	Game.complete(&"dash")

func _on_latched(_n: Vector3) -> void:
	Sfx.play(&"latch", player.chest())
	camera.land_dip(0.8)

# --- golpes ------------------------------------------------------------------------
func _on_attack_started(a: AttackData) -> void:
	var w := player.weapon
	if player.class_id == &"mago":
		Sfx.play(&"cast", player.chest(), -4.0 if a.cooldown <= 0.0 else 0.0)
		Game.new_cast(w.id)
		if a.id == w.starter.id:
			camera.kick_fov(3.0)
			Game.complete(&"m_starter")
		elif a.id == w.combo[w.combo.size() - 1].id: Game.complete(&"m_combo")
		return
	var pitch := 0.92 if a.kind == &"heavy" else 1.0
	Sfx.play(w.swing_sfx, player.chest(), 0.0, pitch)
	match a.id:
		&"starter":
			Sfx.play(&"starter", player.chest())
			camera.kick_fov(3.0)
			Game.complete(&"starter")
		&"spin": Sfx.play(&"spin", player.chest())
		&"launcher": Sfx.play(&"launcher", player.chest())
	if a.id == &"slash3": Game.complete(&"combo")

func _on_attack_impact(a: AttackData) -> void:
	if player.class_id == &"mago": return
	var w := player.weapon
	var pos := player.global_position + Vector3(0, 1.12, 0)
	var r := w.arc_radius * a.crescent_scale
	match a.id:
		&"spin":
			# meia volta na inclinacao: os arcos correm no sentido da lamina
			Fx.crescent(pos, player.yaw, PI + 0.10, r, Color("9ec5ff"), 0.30)
			Fx.crescent(pos, player.yaw + PI, PI - 0.10, r * 1.08, Color("ff5a6f"), 0.34)
			Fx.ground_slam(player.global_position, Color("7aa6ff"), 0.8)
			camera.add_trauma(0.16)
		&"wave": camera.add_trauma(0.14)
		&"launcher":
			Fx.crescent(pos + player.forward() * 0.3, player.yaw, deg_to_rad(a.crescent_tilt), r, a.color, 0.28)
			Fx.splash(player.global_position + player.forward() * 1.2, 1.0)
		_:
			if a.crescent: Fx.crescent(pos + player.forward() * 0.25, player.yaw, deg_to_rad(a.crescent_tilt), r, a.color, 0.26)
	if a.id == &"slash3" and player.is_on_floor():
		Fx.ground_slam(player.global_position + player.forward() * minf(w.attack_range * 0.62, 2.2), Color(0.75, 0.80, 1.0, 0.5), 0.45)

func _on_hit(i: Dictionary) -> void:
	var t: Target = i.target
	var kind: StringName = i.kind
	var flesh := t is Enemy
	var magic := player.class_id == &"mago"
	var quiet := kind == &"tick"
	if not quiet: Fx.impact(i.point, i.dir, kind, not flesh, player.weapon.color if magic else Color.TRANSPARENT)
	elif randf() < 0.5: Fx._sprite("fx_flare", i.point, player.weapon.color if magic else Color("ff5a6f"), 0.3, 0.9, 0.09)
	if flesh: SpellFx.wound(i.point, i.dir, t.global_position, kind in [&"heavy", &"starter"], 0.35 if quiet or kind == &"gun" else 1.0)
	Game.hitstop(i.hitstop)
	camera.add_trauma(clampf(float(i.shake) * 2.1, 0.04, 0.5))
	Game.add_hit(i)
	match kind:
		&"gun": Sfx.play(&"flesh_gun" if flesh else &"hit_gun", i.point)
		&"tick":
			if flesh: Sfx.play(&"flesh_light", i.point, -5.0)
		&"heavy", &"starter":
			Sfx.play((&"flesh_magic" if magic else &"flesh_heavy") if flesh else &"hit_heavy", i.point)
			if not flesh: Sfx.play(&"straw", i.point)
			Settings.vibrate(0.4, 0.8, 0.16)
		_:
			Sfx.play((&"flesh_magic" if magic else (&"flesh_heavy" if player.weapon.heavy else &"flesh_blade")) if flesh else player.weapon.hit_sfx, i.point)
			if not flesh: Sfx.play(&"straw", i.point, -3.0)
			Settings.vibrate(0.3, 0.35, 0.09)
	if flesh and t.alive and not quiet and randf() < 0.55: Sfx.play(StringName("%s_hurt" % (t as Enemy).data.voice), t.top())
	if i.attack == &"launcher": Game.complete(&"launch")
	elif i.attack == &"wave": Game.complete(&"wave")
	if not t.alive:
		camera.kick_fov(-3.0)
		if flesh and (t as Enemy).data.threat >= 3: Game.hitstop(0.15)

func _on_shot(side: int, from: Vector3, to: Vector3, kind: StringName, normal: Vector3) -> void:
	Fx.shot(from, to, kind, normal)
	Sfx.play(&"shot", from, 0.0, 1.0 if side == 0 else 1.06)
	if kind == &"world": Sfx.play(&"ricochet", to)
	var right := Vector3(cos(player.yaw), 0, -sin(player.yaw)) * (-1.0 if side == 0 else 1.0)
	Fx.casing(from - player.forward() * 0.18, right * randf_range(1.2, 2.2) + Vector3.UP * randf_range(1.8, 2.8) + player.velocity * 0.5)
	camera.add_trauma(0.055)
	Settings.vibrate(0.0, 0.22, 0.05)

func _on_skill(id: StringName) -> void:
	if id == &"s3": camera.kick_fov(-3.0)
