class_name Presentation
extends Node
## Liga os sinais do jogo a som, efeitos, tremor de camera e hit-stop.
## Regras (Combat/Player) nao conhecem apresentacao; este e' o unico ponto de ligacao.

var player: Player
var camera: CameraRig

var _step_side := 0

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
	k.weapon_drawn.connect(func(out: bool) -> void: Sfx.play(&"draw" if out else &"sheathe", player.chest()))

func watch(d: Dummy) -> void:
	d.died.connect(func(t: Dummy) -> void:
		Sfx.play(&"dummy_die", t.center())
		Fx.death_burst(t.center()))
	d.respawned.connect(func(t: Dummy) -> void: Sfx.play(&"dummy_back", t.center()))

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
	var t: Dummy = i.target
	var kind: StringName = i.kind
	Fx.impact(i.point, i.dir, kind)
	Game.hitstop(i.hitstop)
	camera.add_trauma(clampf(float(i.shake) * 2.1, 0.04, 0.5))
	Game.add_hit(i)
	match kind:
		&"gun": Sfx.play(&"hit_gun", i.point)
		&"heavy", &"starter":
			Sfx.play(&"hit_heavy", i.point)
			Sfx.play(&"straw", i.point)
			Settings.vibrate(0.4, 0.8, 0.16)
		_:
			Sfx.play(player.weapon.hit_sfx, i.point)
			Sfx.play(&"straw", i.point, -3.0)
			Settings.vibrate(0.3, 0.35, 0.09)
	if i.attack == &"launcher": Game.complete(&"launch")
	elif i.attack == &"wave": Game.complete(&"wave")
	if not t.alive: camera.kick_fov(-3.0)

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
