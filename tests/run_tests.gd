extends SceneTree
## Testes automaticos de jogabilidade, sem janela:
##   godot --headless --path . -s res://tests/run_tests.gd [-- --so=combo,hordas]
## Usa acoes de entrada reais e a fisica real; termina com codigo 1 se algo falhar.

var main: Node
var p: Node
var c: Node
var k: Node                                ## kit do Guerreiro
var h: Node                                ## hordas
var failures := 0
var checks := 0
var _hits: Array[Dictionary] = []
var _watch := Watch.new()

## Guarda os erros que o motor registra. Um erro repetido a cada quadro nao aparece na tela, mas e' bug.
class Watch extends Logger:
	var _errors: Array[String] = []
	var _lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_WARNING: return
		_lock.lock()
		_errors.append("%s em %s (%s:%d)" % [rationale if rationale != "" else code, function, file, line])
		_lock.unlock()

	func take() -> Array[String]:
		_lock.lock()
		var e := _errors.duplicate()
		_errors.clear()
		_lock.unlock()
		return e

func _initialize() -> void:
	_run()

func ok(cond: bool, what: String, detail: Variant = "") -> void:
	checks += 1
	if not cond: failures += 1
	print("  %s %s%s" % ["ok  " if cond else "FALHA", what, "" if cond and str(detail) == "" else "  (%s)" % str(detail)])

func near(a: float, b: float, tol: float, what: String) -> void:
	ok(absf(a - b) <= tol, what, "%.3f, esperado %.3f" % [a, b])

func ticks(n: int) -> void:
	for i in n: await physics_frame

func secs(t: float) -> void:
	await ticks(ceili(t * 60.0))

func tap(a: StringName) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = true
	Input.parse_input_event(e)
	await physics_frame
	var r := InputEventAction.new()
	r.action = a
	r.pressed = false
	Input.parse_input_event(r)

func hold(a: StringName) -> void: Input.action_press(a)
func release(a: StringName) -> void: Input.action_release(a)

func reset(pos := Vector3(0, 0, 4), yaw := 0.0) -> void:
	for a: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"crouch", &"shoot"]: release(a)
	p.teleport(pos, yaw)
	p.camera.yaw = yaw
	p.camera.pitch = 0.12
	p.camera.snap()
	p._crouch_toggle = false
	p.dash_cooldown = 0.0
	p.dash_window = 0.0
	p.attack_timer = 0.0
	p.air_jumps = 1
	k.combo_step = 0
	k.combo_reset = 0.0
	c.combo_hits = 0
	c.combo_timer = 0.0
	k.queued = false
	k._pending = null
	k.gun_pose = 0.0
	k.barrage_left = 0
	k.pistol_cooldown = 0.0
	for id: StringName in c.cooldowns: c.cooldowns[id] = 0.0
	for d: Node in main.dummies:
		if not d.alive: d._revive()
		d.hp = d.max_hp
		d.height = 0.0
		d.lift_vel = 0.0
	_hits.clear()
	await ticks(6)

func _run() -> void:
	OS.add_logger(_watch)
	await process_frame
	var settings: Node = root.get_node("Settings")
	settings._values["game/hitstop"] = false       # tempo previsivel nos testes
	settings._values["game/aim_assist"] = false
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await main.loaded
	p = main.player
	c = p.combat
	k = c.warrior
	p.set_class(&"guerreiro")
	h = main.horde
	c.hit_landed.connect(func(i: Dictionary) -> void: _hits.append(i))
	main.start_game(true)
	await secs(0.3)
	var only := PackedStringArray()                # --so=combo,mira roda so' esses grupos
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="): only = a.substr(5).split(",")
	for t: String in ["movimento", "pes", "pulo", "parede", "esquiva", "combo", "rastro", "mira", "armas", "pistolas", "habilidades", "bonecos", "estados", "opcoes", "gamepad", "som", "musica", "resolucao", "treino", "composicao", "inimigos", "vez", "vida", "classes", "mago", "especiais", "hordas", "resultado"]:
		if not only.is_empty() and not t in only: continue
		print("[", t, "]")
		await call("test_" + t)
		var errors := _watch.take()
		ok(errors.is_empty(), "nenhum erro do motor", "" if errors.is_empty() else "%d, o primeiro: %s" % [errors.size(), errors[0]])
	print("%d verificacoes, %d falhas" % [checks, failures])
	root.get_node("Sfx").shutdown()
	await secs(0.2)
	quit(1 if failures > 0 else 0)

# --- movimento ---------------------------------------------------------------------
func test_movimento() -> void:
	await reset(Vector3(0, 0, 18))
	hold(&"move_forward")
	await secs(0.6)
	near(Vector2(p.velocity.x, p.velocity.z).length(), 5.4, 0.1, "anda a 5.4 m/s")
	ok(p.velocity.z < -5.0, "para frente e' -Z com a camera em 0")
	hold(&"run")
	await secs(0.6)
	near(Vector2(p.velocity.x, p.velocity.z).length(), 9.8, 0.15, "corre a 9.8 m/s")
	hold(&"crouch")
	await secs(0.7)
	near(Vector2(p.velocity.x, p.velocity.z).length(), 2.9, 0.15, "agachar tem prioridade: 2.9 m/s")
	ok(p._shape.height < 1.3, "capsula encolhe ao agachar", p._shape.height)
	release(&"crouch")
	release(&"run")
	release(&"move_forward")
	await secs(0.35)
	near(p.velocity.length(), 0.0, 0.05, "para em menos de 0.35 s")
	await reset(Vector3(0, 0, 4), PI * 0.5)
	hold(&"move_forward")
	await secs(0.5)
	ok(p.velocity.x < -5.0, "movimento relativo a camera", p.velocity)
	release(&"move_forward")

## Parado depois de pisar num declive: a normal dos pes volta ao chao e para ali, sem erro a cada quadro.
func test_pes() -> void:
	await reset()
	var rig: Node = p.visual.rig
	rig._foot_n = [Vector3(0.3, 1, 0).normalized(), Vector3(0, 1, -0.2).normalized()]
	await secs(4.0)
	ok(rig.foot_weight > 0.9 and (rig._foot_n[0] as Vector3).is_equal_approx(Vector3.UP) and (rig._foot_n[1] as Vector3).is_equal_approx(Vector3.UP), "pes voltam a ficar planos", rig._foot_n)

func test_pulo() -> void:
	await reset()
	await tap(&"jump")
	var top := 0.0
	var air := 0
	for i in 90:
		await physics_frame
		top = maxf(top, p.global_position.y)
		if not p.is_on_floor(): air += 1
		elif air > 5: break
	near(top, 9.6 * 9.6 / 50.0, 0.12, "altura do pulo")
	near(air / 60.0, 2.0 * 9.6 / 25.0, 0.06, "tempo no ar")
	await reset()
	await tap(&"jump")
	await secs(0.32)
	await tap(&"jump")
	await ticks(2)
	ok(p.velocity.y > 9.0, "pulo duplo", p.velocity.y)
	await tap(&"jump")
	await ticks(2)
	ok(p.velocity.y < 9.9, "sem terceiro pulo", p.velocity.y)
	await secs(1.4)
	ok(p.is_on_floor(), "volta ao chao")
	# buffer: apertar pouco antes de tocar o chao
	await tap(&"jump")
	await secs(0.72)
	p.air_jumps = 0
	await tap(&"jump")
	await ticks(8)
	ok(p.velocity.y > 3.0, "pulo guardado antes de tocar o chao", p.velocity.y)
	await secs(1.0)

func test_parede() -> void:
	await reset(Vector3(17.6, 0, 2), -PI * 0.5)
	hold(&"move_forward")
	await tap(&"jump")
	var got := false
	for i in 60:
		await physics_frame
		if p.state == 4:
			got = true
			break
	ok(got, "agarra a parede", "pos %s estado %d" % [p.global_position, p.state])
	if got:
		release(&"move_forward")
		var y0: float = p.global_position.y
		await secs(0.6)
		near(y0 - p.global_position.y, 0.35 * 0.6, 0.06, "desliza a 0.35 m/s")
		ok(p.state == 4, "segura a parede")
		await tap(&"jump")
		await ticks(2)
		ok(p.velocity.x < -8.0 and p.velocity.y > 9.0, "salto de parede", p.velocity)
	await secs(1.5)
	# chegar no meio do mortal do pulo duplo nao pode deixar o corpo de cabeca para baixo
	for c: Array in [["pulo simples", 18.0, 0], ["mortal no comeco", 16.2, 10], ["mortal no meio", 15.2, 14], ["mortal no fim", 14.2, 18]]:
		await reset(Vector3(c[1], 0, 2), -PI * 0.5)
		hold(&"move_forward")
		await tap(&"jump")
		if c[2] > 0:
			await ticks(c[2])
			await tap(&"jump")
		await latch_upright("na parede em pe': %s" % c[0])
		await secs(0.4)
	# salta da parede e agarra de novo, ainda girando
	await reset(Vector3(18.0, 0, 2), -PI * 0.5)
	hold(&"move_forward")
	await tap(&"jump")
	for i in 60:
		if p.state == 4: break
		await physics_frame
	await tap(&"jump")
	p._latch_lock = 0.0
	p.velocity = Vector3(6.0, 4.0, 0.0)
	await ticks(6)
	await latch_upright("na parede em pe': agarrar logo depois do salto")
	release(&"move_forward")
	await secs(1.2)

## Espera agarrar e confere, 0.25 s depois, se o tronco aponta para cima e a cabeca esta' acima dos pes.
func latch_upright(what: String) -> void:
	for i in 90:
		if p.state == 4: break
		await physics_frame
	var got: bool = p.state == 4
	await secs(0.25)
	var hip: Vector3 = p.visual.bone_position(&"pelvis")
	var neck: Vector3 = p.visual.bone_position(&"neck_01")
	var foot: Vector3 = p.visual.bone_position(&"foot_l")
	var up := (neck - hip).normalized().y
	ok(got and up > 0.85 and neck.y - foot.y > 0.6, what, "agarrou %s, tronco %.2f" % [got, up])
	release(&"move_forward")

func test_esquiva() -> void:
	await reset(Vector3(0, 0, 14))
	var z0: float = p.global_position.z
	await tap(&"dash")
	ok(p.state == 3, "esquiva comeca", p.state)
	await secs(0.16)
	near(Vector2(p.velocity.x, p.velocity.z).length(), 22.0, 0.3, "velocidade da esquiva")
	await secs(0.12)
	near(z0 - p.global_position.z, 22.0 * 0.22, 0.6, "distancia da esquiva")
	ok(p.state != 3, "esquiva termina")
	p.dash_cooldown = 0.2
	await tap(&"dash")
	ok(p.state != 3, "respeita a recarga")
	await secs(0.4)

func test_combo() -> void:
	await reset(Vector3(0, 0, -4.2))
	var d: Node = main.dummies[0]
	p.equip(&"sword_2m")
	await tap(&"attack")
	await secs(0.12)
	ok(_hits.size() == 1, "primeiro golpe acerta", _hits.size())
	if _hits.size() > 0: ok(_hits[0].damage == roundi(22 * p.weapon.damage_mult), "dano do golpe 1", _hits[0].damage)
	await tap(&"attack")
	await secs(0.35)
	await tap(&"attack")
	await secs(0.5)
	ok(_hits.size() == 3, "combo de tres golpes", _hits.size())
	if _hits.size() == 3:
		ok(_hits[2].kind == &"heavy", "terceiro golpe e' pesado", _hits[2].kind)
		ok(_hits[2].damage == roundi(44 * p.weapon.damage_mult), "dano do golpe 3", _hits[2].damage)
	ok(c.combo_hits == 3, "contador de HITS", c.combo_hits)
	ok(d.hp < d.max_hp, "boneco perdeu vida", d.hp)
	await secs(1.2)
	ok(k.combo_step == 0, "combo reinicia apos a pausa", k.combo_step)
	# iniciador: esquiva + golpe
	await reset(Vector3(0, 0, 0.5))
	await tap(&"dash")
	await secs(0.2)
	await tap(&"attack")
	await secs(0.2)
	ok(_hits.size() >= 1 and _hits[0].kind == &"starter", "iniciador apos a esquiva", _hits.map(func(h): return h.kind))
	ok(d.height > 0.05 or d.lift_vel != 0.0, "iniciador lanca o alvo", d.height)
	await secs(1.0)

## Ajuda de mira: entre dois alvos na frente escolhe o melhor; sem alvo, golpeia para onde a camera olha.
## Faz o golpe andando de lado e entrega a `each` cada amostra nova do rastro, no fim do quadro.
func _each_sample(action: StringName, each: Callable) -> void:
	var trail: Node = k._trail
	var was := {"drawn": false}
	var look := func() -> void:
		var before: bool = was.drawn
		was.drawn = p.visual.hand_sword.is_visible_in_tree()
		# no quadro em que a espada surge o motor ainda nao a interpola
		if before and not trail._pts.is_empty() and trail._pts[-1].t >= trail._clock: each.call(trail._pts[-1])
	await reset()
	hold(&"move_right")
	await tap(action)
	# adiado de dentro de um tween, roda depois que o motor posicionou tudo o que vai ser desenhado
	var frames := create_tween()
	frames.tween_method(func(_v: float) -> void: look.call_deferred(), 0.0, 1.0, 1.0)
	await frames.finished
	release(&"move_right")

## O rastro sai da ponta da lamina que esta' na tela, com o corpo em movimento; o Ciclone varre a volta inteira.
func test_rastro() -> void:
	var sword: MeshInstance3D = p.visual.hand_sword
	for id: StringName in [&"sword_1m", &"sword_heavy", &"sword_2m"]:
		p.equip(id)
		var tip := Vector3(0, sword.mesh.get_aabb().end.y, 0)
		var seen := {"frames": 0, "worst": 0.0}
		await _each_sample(&"attack", func(s: Object) -> void:
			seen.frames += 1
			seen.worst = maxf(seen.worst, (s.tip as Vector3).distance_to(sword.get_global_transform_interpolated() * tip)))
		ok(seen.frames > 1 and seen.worst < 0.01, "rastro colado na lamina: %s" % id, "%.4f m em %d quadros" % [seen.worst, seen.frames])
		var turn := {"swept": 0.0, "back": 0.0, "last": Vector3.ZERO}
		await _each_sample(&"skill_2", func(s: Object) -> void:
			var o: Vector3 = s.tip - s.c
			var key := "back" if (turn.last as Vector3).cross(o).y > 0.0 else "swept"
			turn[key] += rad_to_deg((turn.last as Vector3).angle_to(o))
			turn.last = o)
		ok(turn.swept > 320.0 and turn.back < 10.0, "Ciclone da' a volta num sentido so': %s" % id, "%.0f graus, %.0f de volta" % [turn.swept, turn.back])

func test_mira() -> void:
	var set: Node = root.get_node("Settings")
	p.equip(&"sword_heavy")
	set._values["game/aim_assist"] = true
	var picked: Array[Node] = []
	for aim: float in [-0.15, -0.05]:                 # os dois bonecos cabem no cone; muda qual e' o melhor
		await reset(Vector3(-2.1, 0, -4.0), 0.0)
		p.camera.yaw = aim
		var best: Node = null
		var score := -INF
		for d: Node in main.dummies:
			var to: Vector3 = d.global_position - p.global_position
			to.y = 0.0
			if to.length() > p.weapon.attack_range + 1.6 + d.radius: continue
			var k: float = cos(wrapf(atan2(-to.x, -to.z) - aim, -PI, PI))
			if k >= 0.77 and k - to.length() * 0.03 > score:
				score = k - to.length() * 0.03
				best = d
		picked.append(best)
		await tap(&"attack")
		await ticks(1)
		var want := aim
		if best:
			var t: Vector3 = best.global_position - p.global_position
			want = atan2(-t.x, -t.z)
		near(wrapf(p.yaw - want, -PI, PI), 0.0, 0.12, "mira ajustada com a camera em %.2f (%s)" % [aim, best.name if best else "sem alvo"])
		await secs(0.6)
	ok(picked[0] != null and picked[1] != null and picked[0] != picked[1], "a mira distingue dois alvos no cone")
	await reset(Vector3(0, 0, 14), 0.4)
	await tap(&"attack")
	await ticks(1)
	near(wrapf(p.yaw - 0.4, -PI, PI), 0.0, 0.02, "sem alvo perto, segue a camera")
	await secs(0.5)
	set._values["game/aim_assist"] = false
	await reset(Vector3(-2.1, 0, -5.2), 0.0)
	await tap(&"attack")
	await ticks(1)
	near(wrapf(p.yaw, -PI, PI), 0.0, 0.02, "ajuda desligada nao gira o golpe")
	p.equip(&"sword_2m")

func test_armas() -> void:
	for id: StringName in [&"sword_1m", &"sword_2m", &"sword_heavy"]:
		await reset(Vector3(0, 0, -4.0))
		p.equip(id)
		await ticks(2)
		var w: Resource = p.weapon
		await tap(&"attack")
		await secs(0.4)
		ok(_hits.size() >= 1 and _hits[0].damage == roundi(22 * w.damage_mult), "%s: dano %d" % [id, roundi(22 * w.damage_mult)], _hits.map(func(h): return h.damage))
		ok(p.visual.hand_sword.mesh != null, "%s: malha carregada" % id)
	p.equip(&"sword_2m")

func test_pistolas() -> void:
	await reset(Vector3(0, 0, 2))
	p.camera.pitch = 0.06
	hold(&"shoot")
	await secs(1.0)
	release(&"shoot")
	var n := _hits.size()
	ok(n >= 6 and n <= 9, "cadencia de 0.14 s", n)
	if n > 0: ok(_hits[0].damage == 12 and _hits[0].kind == &"gun", "dano da pistola", _hits[0].damage)
	ok(k.gun_side >= n, "alterna as maos", k.gun_side)
	p.set_pistols(false)
	_hits.clear()
	hold(&"shoot")
	await secs(0.3)
	release(&"shoot")
	ok(_hits.is_empty(), "sem coldre nao atira")
	p.set_pistols(true)
	await secs(0.7)

func test_habilidades() -> void:
	await reset(Vector3(0, 0, -4.4))
	var d: Node = main.dummies[0]
	await tap(&"skill_1")
	await secs(0.3)
	ok(d.height > 0.4, "Ascensao lanca o boneco", d.height)
	near(c.cooldowns[&"s1"], 3.2 - 0.3, 0.1, "recarga da Ascensao")
	await reset(Vector3(0, 0, -7.9))
	await tap(&"skill_2")
	await secs(0.4)
	ok(_hits.size() >= 3, "Ciclone acerta todos em volta", _hits.size())
	await reset(Vector3(0, 0, 1))
	p.camera.pitch = 0.06
	await tap(&"skill_3")
	await secs(0.9)
	ok(_hits.size() == 6, "Rajada dispara 6 tiros", _hits.size())
	await reset(Vector3(0, 0, 4))
	await tap(&"skill_q")
	await secs(0.9)
	ok(_hits.size() >= 1 and _hits[0].damage == 42, "Onda Carmesim: 42 de dano fixo", _hits.map(func(h): return h.damage))
	var before: int = _hits.size()
	await tap(&"skill_q")
	await secs(0.5)
	ok(_hits.size() == before, "habilidade em recarga nao dispara", _hits.size())

func test_bonecos() -> void:
	await reset(Vector3(0, 0, -4.4))
	var d: Node = main.dummies[0]
	ok(main.dummies.size() == 4, "quatro bonecos", main.dummies.size())
	ok(main.dummies[3].max_hp == 400, "boneco pesado com 400 de vida", main.dummies[3].max_hp)
	d.hp = 10
	await tap(&"attack")
	await secs(0.3)
	ok(not d.alive, "boneco cai sem vida", d.hp)
	await secs(2.7)
	ok(d.alive and d.hp == d.max_hp, "reaparece com vida cheia", "%s %d" % [d.alive, d.hp])
	# magia que cai reta do ceu nao empurra para lado nenhum: ainda assim o boneco tomba
	d.hp = 10
	c.apply_hit(d, 50, &"heavy", 0.0, d.center(), Vector3.DOWN)
	await secs(0.6)
	var b: Basis = d._pivot.basis
	ok(not d.alive and absf(b.determinant() - 1.0) < 0.01 and b.y.y < 0.9, "boneco morto por golpe vertical tomba para um lado", b)
	await secs(2.6)

func test_estados() -> void:
	await reset()
	main.pause()
	ok(paused, "pausa congela a arvore")
	main.resume()
	await ticks(4)
	ok(not paused and p.control_enabled, "continuar devolve o controle")
	main.open_inventory()
	await ticks(4)
	ok(paused and p.showcase, "inventario abre")
	p.set_physics_process(false)
	var look: Dictionary = p.visual.look.duplicate()
	for chest: String in ["nenhum", "camisa", "terno", "sobretudo"]:
		look.chest = chest
		p.visual.dress(look)
		await process_frame
	ok(p.visual.visible_meshes.size() > 6, "roupas trocam", p.visual.visible_meshes.size())
	p.visual.dress(p.visual.DEFAULT_LOOK)
	await tap(&"inventory")
	await ticks(4)
	ok(not paused and p.control_enabled, "inventario fecha com a propria tecla")
	await tap(&"pause")
	await ticks(3)
	ok(paused, "Esc pausa")
	await tap(&"pause")
	await ticks(4)
	ok(not paused and p.control_enabled, "Esc volta ao jogo")
	await tap(&"inventory")
	await ticks(4)
	ok(paused and p.showcase, "I abre o inventario")
	await tap(&"pause")
	await ticks(4)
	ok(not paused, "Esc fecha o inventario")
	# de frente para cada boneco, a vitrine precisa achar um angulo livre
	var blocked := 0
	for d: Node3D in main.dummies:
		for y: float in [0.0, 1.6, 3.1, 4.7]:
			await reset(d.global_position + Vector3(sin(y), 0, cos(y)) * 1.7, y)
			p.camera.set_mode(1)
			if p.camera._dummy_in_view(p.camera.showcase_yaw()): blocked += 1
			p.camera.set_mode(0)
	ok(blocked == 0, "inventario nunca abre com um boneco na frente", "%d de %d" % [blocked, main.dummies.size() * 4])
	main.show_menu()
	await ticks(4)
	main.start_game(true)
	await ticks(4)
	ok(p.control_enabled and not paused, "menu -> jogo")

func test_opcoes() -> void:
	var s: Node = root.get_node("Settings")
	for q in 4:
		s.set_value("video/quality", q)
		await process_frame
	ok(s.quality() == 3, "troca de qualidade em tempo real")
	s.set_value("video/quality", -1)
	s.set_value("audio/music", 0.5)
	near(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Musica")), 0.25, 0.01, "volume da musica")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_F
	s.rebind(&"dash", e)
	ok(s.key_label(&"dash", false) == "F", "remapear tecla", s.key_label(&"dash", false))
	s.reset_binds()
	ok(s.key_label(&"dash", false) == "E", "restaurar controles", s.key_label(&"dash", false))
	# o cursor reaparece no centro ao pausar: parado, ele nao pode roubar a selecao
	main.pause()
	await secs(0.4)
	var first: Control = main.ui._pause._first
	var other: Control = first.get_parent().get_child(first.get_index() + 2)
	await hover(other, Vector2.ZERO)
	ok(first.has_focus(), "cursor parado nao muda a selecao do menu", root.gui_get_focus_owner())
	await hover(other, Vector2(5, 2))
	ok(other.has_focus(), "mover o mouse seleciona o item", root.gui_get_focus_owner())
	first.grab_focus()
	await tap(&"ui_up")
	var last: Button = root.gui_get_focus_owner()
	await tap(&"ui_down")
	ok(last.text == "Sair do jogo" and first.has_focus(), "o menu da' a volta nas pontas", last.text)
	main.resume()
	await secs(0.2)

func hover(c: Control, moved: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = c.get_global_rect().get_center()
	m.global_position = m.position
	m.relative = moved
	root.push_input(m, true)
	await physics_frame

## Resolucao dinamica: reage a GPU sobrecarregada, mas nao ao processador nem a monitores lentos.
func test_resolucao() -> void:
	var set: Node = root.get_node("Settings")
	var g := 1.0 / 60.0
	near(set.next_scale(0.022, g, 21.0, 1.0, false), 0.9, 0.001, "GPU sobrecarregada: reduz um degrau")
	near(set.next_scale(0.022, g, 6.0, 1.0, false), 1.0, 0.001, "gargalo de CPU: mantem a resolucao")
	near(set.next_scale(0.022, g, 0.0, 0.9, false), 0.8, 0.001, "sem medicao de GPU: reduz pelo tempo de quadro")
	near(set.next_scale(0.0167, g, 8.0, 0.8, false), 0.9, 0.001, "com folga: sobe um degrau")
	near(set.next_scale(0.0167, g, 14.0, 0.8, false), 0.8, 0.001, "sem folga: nao oscila")
	near(set.next_scale(0.0167, g, 0.0, 0.8, false), 0.8, 0.001, "sem medicao: espera antes de subir")
	near(set.next_scale(0.0167, g, 0.0, 0.8, true), 0.9, 0.001, "sem medicao: tenta subir depois da espera")
	near(set.next_scale(0.020, 1.0 / 50.0, 9.0, 1.0, false), 1.0, 0.001, "monitor de 50 Hz nao derruba a imagem")
	near(set.next_scale(0.040, g, 38.0, 0.6, false), 0.55, 0.001, "piso de 55%")

func joy(b: JoyButton) -> void:
	for on: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = on
		e.pressure = 1.0 if on else 0.0
		Input.parse_input_event(e)
		await physics_frame

func stick(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	await physics_frame

## O jogo inteiro responde ao controle, e as dicas na tela trocam de rotulo.
func test_gamepad() -> void:
	var set: Node = root.get_node("Settings")
	await reset(Vector3(0, 0, 18))
	await stick(JOY_AXIS_LEFT_Y, -1.0)
	ok(set.last_input_pad, "detecta o controle")
	ok(set.key_label(&"jump") == "A" and set.key_label(&"shoot") == "RT", "dicas mostram os botoes do controle", "%s %s" % [set.key_label(&"jump"), set.key_label(&"shoot")])
	await secs(0.6)
	near(Vector2(p.velocity.x, p.velocity.z).length(), 5.4, 0.15, "analogico anda")
	await stick(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await secs(0.6)
	near(Vector2(p.velocity.x, p.velocity.z).length(), 9.8, 0.2, "gatilho esquerdo corre")
	await stick(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await stick(JOY_AXIS_LEFT_Y, 0.0)
	await secs(0.4)
	var yaw: float = p.camera.yaw
	await stick(JOY_AXIS_RIGHT_X, 1.0)
	await secs(0.4)
	await stick(JOY_AXIS_RIGHT_X, 0.0)
	ok(absf(wrapf(p.camera.yaw - yaw, -PI, PI)) > 0.3, "analogico direito gira a camera", p.camera.yaw - yaw)
	await joy(JOY_BUTTON_A)
	await secs(0.1)
	ok(p.velocity.y > 3.0, "A pula", p.velocity.y)
	await secs(1.0)
	await joy(JOY_BUTTON_B)
	ok(p.state == 3, "B esquiva", p.state)
	await secs(0.7)
	await joy(JOY_BUTTON_X)
	await ticks(2)
	ok(p.attack_timer > 0.0, "X ataca", p.attack_timer)
	await secs(0.8)
	await joy(JOY_BUTTON_Y)
	await ticks(2)
	ok(c.cooldowns[&"q"] > 0.0 if c.cooldowns.has(&"q") else c.cooldowns.values().max() > 0.0, "Y usa a Onda Carmesim")
	await secs(1.0)
	await joy(JOY_BUTTON_START)
	await ticks(3)
	ok(paused, "Start pausa")
	await joy(JOY_BUTTON_START)
	await ticks(4)
	ok(not paused, "Start volta ao jogo")
	await joy(JOY_BUTTON_START)
	await ticks(6)
	await joy(JOY_BUTTON_A)
	await ticks(4)
	ok(not paused and p.velocity.y < 1.0, "A confirma 'Continuar' sem pular", "pausado %s, vy %.1f" % [paused, p.velocity.y])
	await joy(JOY_BUTTON_START)
	await ticks(6)
	await joy(JOY_BUTTON_B)
	await ticks(4)
	ok(not paused and p.state != 3, "B volta da pausa sem esquivar", "pausado %s, estado %d" % [paused, p.state])
	await joy(JOY_BUTTON_BACK)
	await ticks(4)
	ok(paused and p.showcase, "Back abre o inventario")
	var tab: int = main.ui._inventory._tabs.index
	await joy(JOY_BUTTON_RIGHT_SHOULDER)
	ok(main.ui._inventory._tabs.index != tab, "RB troca de aba")
	await joy(JOY_BUTTON_B)
	await ticks(4)
	ok(not paused and p.state != 3, "B fecha o inventario sem esquivar", "pausado %s, estado %d" % [paused, p.state])
	await tap_key(KEY_W)
	ok(not set.last_input_pad and set.key_label(&"attack") == "LMB", "volta as dicas de teclado e mouse")

func tap_key(k: Key) -> void:
	for on: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = on
		Input.parse_input_event(e)
		await physics_frame

## Sons interrompidos nao podem bloquear os proximos (limite de vozes por som).
func test_som() -> void:
	var sfx: Node = root.get_node("Sfx")
	var id := &"ui_accept"
	var limit: int = sfx.BANK[id][3]
	for round in 4:
		for i in limit + 2:
			sfx.play(id)
			await secs(0.05)
		ok(sfx._active(id) <= limit, "rodada %d: respeita o limite de %d vozes" % [round + 1, limit], sfx._active(id))
		sfx.stop_all()
		await ticks(2)
	sfx.play(id)
	ok(sfx._active(id) == 1, "o som volta a tocar depois de varias interrupcoes", sfx._active(id))
	await secs(1.5)
	ok(sfx._active(id) == 0, "a voz fica livre quando o som termina", sfx._active(id))
	for k: StringName in sfx.BANK:
		if sfx._streams[k].size() != int(sfx.BANK[k][0]): ok(false, "faltam variacoes de %s" % k, sfx._streams[k].size())
	ok(true, "todas as variacoes existem", "%d sons" % sfx.BANK.size())

## Simula o combate para o regente da musica. plano: [[ate' o segundo, intensidade pedida], ...]. Devolve [tempo, nivel] de cada troca.
func _conduct(k: Conductor, plan: Array, step := 1.0 / 60.0) -> Dictionary:
	var out := {"trocas": [], "impactos": [], "soma": 0.0, "agora": 0.0}
	var t := 0.0
	var catch := func(l: int) -> void: out.impactos.append([out.agora, l])
	k.surged.connect(catch)
	for part: Array in plan:
		while t < float(part[0]):
			var before := k.level
			out.agora = t
			k.advance(t, part[1], step)
			if k.level != before: out.trocas.append([t, k.level])
			var sum := 0.0
			for g in k.gains: sum += g
			out.soma = maxf(out.soma, absf(sum - 1.0))
			t += step
	k.surged.disconnect(catch)
	return out

func test_musica() -> void:
	var sfx: Node = root.get_node("Sfx")
	var game: Node = root.get_node("Game")
	var off := func(t: float, unit: float) -> float: return absf(t - roundf(t / unit) * unit)
	# --- os arranjos
	var length: float = sfx._score.get_sync_stream(0).get_length()
	near(length, 64 * Conductor.BAR, 0.0001, "o tema tem 64 compassos exatos")
	var same := true
	for i in Conductor.LEVELS: same = same and is_equal_approx(sfx._score.get_sync_stream(i).get_length(), length) and sfx._score.get_sync_stream(i).loop
	ok(same, "os oito arranjos tem a mesma duracao e repetem")
	# --- subida: vai direto ao nivel pedido e termina em cima da batida
	var k := Conductor.new()
	ok(k.level == 0 and k.volume(0) == 0.0 and k.volume(7) <= -80.0, "comeca pelo arranjo lento")
	var s := _conduct(k, [[1.13, 0], [2.0, 4]])
	ok(k.level == 4 and s.impactos.size() == 1, "sobe direto para a intensidade do combo", s)
	ok(off.call(s.impactos[0][0], Conductor.BEAT) < 0.02, "o impacto cai na batida", s.impactos)
	ok(k.volume(4) == 0.0 and k.volume(0) <= -80.0, "so' o arranjo novo fica soando")
	ok(s.soma < 0.001, "nenhum buraco no volume durante a troca", s.soma)
	# --- estilo oscilando na fronteira nao faz a musica gaguejar
	var plan := []
	for i in 40: plan.append([2.0 + 0.35 * (i + 1), 3 if i % 2 == 0 else 4])
	s = _conduct(k, plan.map(func(a: Array) -> Array: return [float(a[0]) - 2.0, a[1]]))
	ok(k.level == 4 and s.trocas.is_empty(), "oscilar na fronteira nao troca de arranjo", s.trocas)
	# --- descida: um degrau por compasso
	k = Conductor.new()
	s = _conduct(k, [[1.0, 0], [6.0, 7], [30.0, 0]])
	var steps: Array = s.trocas.slice(1)
	ok(steps.map(func(a: Array) -> int: return a[1]) == [6, 5, 4, 3, 2, 1, 0], "esfria um nivel por vez", steps)
	var aligned := true
	for a: Array in steps: aligned = aligned and off.call(a[0], Conductor.BAR) < 0.02
	ok(aligned, "cada descida comeca no compasso", steps)
	ok(steps[0][0] - 6.0 >= Conductor.PATIENCE and steps[-1][0] - 6.0 < 15.0, "espera o combo esfriar e volta ao lento em menos de 15 s", [steps[0][0], steps[-1][0]])
	ok(s.soma < 0.001, "a descida inteira nao abre buraco no volume", s.soma)
	ok(s.impactos.size() == 1, "descer nao toca impacto")
	# --- um combo novo no meio da descida
	k = Conductor.new()
	s = _conduct(k, [[1.0, 0], [6.0, 5], [10.3, 0], [11.5, 6]])
	ok(k.level == 6 and k.volume(6) == 0.0 and s.soma < 0.001, "retomar o combo interrompe a descida", s.trocas)
	# --- maquina lenta: 12 quadros por segundo
	k = Conductor.new()
	s = _conduct(k, [[1.0, 0], [4.0, 3], [12.0, 0]], 1.0 / 12.0)
	ok(k.level == 0 and s.impactos.size() == 1 and off.call(s.impactos[0][0], Conductor.BEAT) < 0.05, "a troca resiste a quadros lentos", s)
	# --- recomecar o treino
	k = Conductor.new()
	_conduct(k, [[3.0, 7]])
	k.relax()
	s = _conduct(k, [[3.0, 0]])
	ok(s.trocas.size() == 1 and k.level == 0, "recomecar volta direto ao lento", s.trocas)
	# --- a classificacao e os golpes seguidos mandam na musica
	game.reset_run()
	ok(game.intensity() == 0, "sem combate, intensidade zero")
	game.style = 3.4
	ok(game.intensity() == 3, "classificacao B pede o nivel 3", game.intensity())
	c.combo_hits = 50
	ok(game.intensity() == 5, "50 golpes seguidos garantem o nivel 5", game.intensity())
	c.combo_hits = 400
	ok(game.intensity() == 7, "o nivel maximo e' 7", game.intensity())
	# --- tocando de verdade
	c.combo_timer = 3.0
	game.style = 4.5
	game._style_hold = 9.0
	c.combo_hits = 12
	sfx._conductor.reset()
	var rose := 0.0
	for i in 90:
		await physics_frame
		rose = maxf(rose, sfx.pulse())
	ok(sfx.intensity() == 4, "no jogo, o estilo A leva a musica ao nivel 4", sfx.intensity())
	ok(sfx._score.get_sync_stream_volume(4) == 0.0 and sfx._score.get_sync_stream_volume(0) <= -80.0, "o volume chega aos arranjos")
	ok(rose > 0.3, "a rosacea pulsa com a batida", rose)
	main.restart()
	ok(c.combo_hits == 0 and game.style == 0.0, "recomecar zera o combo")
	await secs(0.6)
	ok(sfx.intensity() == 0, "recomecar acalma a musica", sfx.intensity())
	main.show_menu()
	await ticks(2)
	ok(sfx.intensity() == 0 and sfx.pulse() == 0.0 and sfx._music[sfx._music_i].stream is AudioStreamOggVorbis, "o menu tem a propria musica")
	main.start_game(true)
	await ticks(4)
	ok(sfx._music[sfx._music_i].stream == sfx._score and sfx._music[sfx._music_i].playing, "o treino comeca com a musica do combo")
	await secs(0.2)

## Joga as licoes do treino das duas classes, so' com comandos de jogador.
func lessons_left() -> Array:
	var game: Node = root.get_node("Game")
	return game.tasks().filter(func(t: Array) -> bool: return not game.done.has(t[0])).map(func(t: Array) -> StringName: return t[0])

func test_treino() -> void:
	var game: Node = root.get_node("Game")
	game.reset_run()
	await reset(Vector3(0, 0, 12))
	p.equip(&"sword_2m")
	hold(&"move_forward")
	hold(&"run")
	await secs(1.2)
	release(&"run")
	release(&"move_forward")
	await secs(0.3)
	await tap(&"jump")
	await secs(0.3)
	await tap(&"jump")
	await secs(1.3)
	await reset(Vector3(0, 0, 0.5))
	await tap(&"dash")
	await secs(0.2)
	await tap(&"attack")
	await secs(0.9)
	await reset(Vector3(0, 0, -4.2))
	for i in 3:
		await tap(&"attack")
		await secs(0.36)
	await secs(0.5)
	await reset(Vector3(0, 0, -4.2))
	await tap(&"skill_1")
	await secs(0.35)
	hold(&"shoot")
	await secs(0.8)
	release(&"shoot")
	await secs(1.2)
	await reset(Vector3(0, 0, 2))
	await tap(&"skill_q")
	await secs(1.0)
	await reset(Vector3(18.3, 0, 2), -PI * 0.5)
	hold(&"move_forward")
	await tap(&"jump")
	await secs(0.5)
	await tap(&"jump")
	release(&"move_forward")
	await secs(1.0)
	# estilo S e boneco destruido: luta variada por alguns segundos
	await reset(Vector3(0, 0, -4.2))
	for r in 14:
		for a: StringName in [&"skill_1", &"attack", &"skill_2", &"attack", &"attack", &"skill_q", &"attack"]:
			await tap(a)
			await secs(0.24)
		hold(&"shoot")
		await secs(0.45)
		release(&"shoot")
		if c.special_full(): await tap(&"special")
		while c.in_special(): await physics_frame
		if lessons_left().is_empty(): break
		p.teleport(Vector3(0, 0, -4.2), 0.0)
	ok(lessons_left().is_empty(), "as %d licoes do Guerreiro podem ser concluidas" % game.tasks().size(), lessons_left())
	# o Mago tem as suas; as comuns ja' feitas continuam valendo
	p.set_class(&"mago")
	await secs(0.2)
	ok(lessons_left() == [&"m_combo", &"m_starter", &"m_shoot", &"m_area", &"m_focus"], "ao trocar de classe sobram as licoes proprias do Mago", lessons_left())
	ok(main.ui.hud.find_children("*", "Control", true, false).any(func(n: Node) -> bool: return "rows" in n and n.rows.size() == 4 and n.rows[0].id == &"m_combo"), "o painel mostra as licoes do Mago")
	p.equip(&"staff")
	await reset(Vector3(0, 0, -2.5))
	for r in 5:
		await tap(&"attack")
		await secs(0.42)
	await secs(0.6)
	await tap(&"dash")
	await secs(0.2)
	await tap(&"attack")
	await secs(0.9)
	await reset(Vector3(0, 0, -2.5))
	hold(&"shoot")
	await secs(0.8)
	release(&"shoot")
	for f: StringName in [&"ring", &"glove", &"staff"]:
		p.equip(f)
		await secs(0.2)
		p.teleport(Vector3(0, 0, -4.0), 0.0)
		for a: StringName in [&"attack", &"skill_1", &"skill_2", &"skill_3", &"skill_q"]:
			await tap(a)
			await secs(0.7)
	await secs(1.5)
	ok(lessons_left().is_empty(), "as %d licoes do Mago podem ser concluidas" % game.tasks().size(), lessons_left())
	p.set_class(&"guerreiro")
	p.equip(&"sword_2m")

# --- hordas ---------------------------------------------------------------------------
const REGULARS: Array[StringName] = [&"goblin_ladino", &"goblin_lanceiro", &"goblin_xama", &"ork_bruto", &"ork_berserker"]

## Praca vazia em modo de hordas: nenhuma onda comeca sozinha e o heroi nao morre por acaso.
func arena(level := 1, at := Vector3(0, 0, 4)) -> void:
	main.start_horde(level, true)
	h._wait = 9999.0
	await reset(at)
	p.hp = p.max_hp
	p.invulnerable = 0.0
	c.special = 0.0

## Um inimigo ja' de pe' e cacando em (x, z).
func foe(id: StringName, x: float, z: float) -> Node:
	var e: Node = h._take(id)
	h.living.append(e)
	e.spawn(Vector3(x, 0, z), Vector3(p.global_position.x - x, 0, p.global_position.z - z), float(h.rank.hp), float(h.rank.damage), float(h.rank.speed))
	e._go(e.State.HUNT)
	return e

func flat(a: Node, b: Node) -> float: return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()

func test_composicao() -> void:
	var rng := RandomNumberGenerator.new()
	var totals: Array[float] = []
	for level in 4:
		var r: Dictionary = h.RANKS[level]
		var seen := {}
		var bodies := 0
		var growing := true
		var last_mean := 0.0
		var only_goblins := true
		var chiefs := true
		for n in range(1, int(r.waves) + 1):
			var sum := 0.0
			for s in 40:
				rng.seed = s * 977 + n
				var w: Array = h.compose(n, level, rng)
				for id: StringName in w:
					sum += {&"goblin_ladino": 1.0, &"goblin_lanceiro": 1.5, &"goblin_xama": 2.0, &"ork_chefe": 9.0}.get(id, 4.0)
					seen[id] = true
				bodies += w.size()
				if n == 1 and w.any(func(id: StringName) -> bool: return String(id).begins_with("ork")): only_goblins = false
				if w.count(&"ork_chefe") != (1 if n == int(r.waves) else 0): chiefs = false
			var mean := sum / 40.0
			if n > 1 and n < int(r.waves) and mean <= last_mean: growing = false
			last_mean = mean
		totals.append(bodies / 40.0)
		ok(only_goblins, "%s: a primeira onda so' tem goblins" % r.name)
		ok(chiefs, "%s: o chefe aparece so' na ultima onda" % r.name)
		ok(growing, "%s: cada onda pesa mais que a anterior" % r.name)
		ok(REGULARS.all(func(id: StringName) -> bool: return seen.has(id)), "%s: as cinco classes comuns aparecem" % r.name, seen.keys())
	ok(totals[0] < totals[1] and totals[1] < totals[2] and totals[2] < totals[3], "cada portao traz mais inimigos que o anterior", totals)
	for f: String in ["waves", "count", "alive", "hp", "damage", "speed"]:
		var v: Array = h.RANKS.map(func(r: Dictionary) -> float: return float(r[f]))
		ok(v[0] < v[1] and v[1] < v[2] and v[2] < v[3], "'%s' sobe com a dificuldade" % f, v)

func test_inimigos() -> void:
	var data := {}
	for id: StringName in h.CLASSES: data[id] = h.data_of(id)
	var pairs := {}
	for id: StringName in data:
		var strongest := 0
		for a: Resource in data[id].attacks:
			strongest = maxi(strongest, a.damage)
			ok(a.windup >= 0.40, "%s: '%s' avisa antes de acertar" % [id, a.id], "%.2f s" % a.windup)
		pairs["%d/%.1f/%d" % [data[id].max_hp, data[id].speed, strongest]] = true
	ok(pairs.size() == 6, "as seis classes diferem em vida, velocidade e dano", pairs.keys())
	ok(data[&"ork_bruto"].speed < data[&"goblin_ladino"].speed and data[&"ork_bruto"].max_hp > data[&"goblin_ladino"].max_hp * 2, "o ork e' lento e duro; o goblin, rapido e fragil")
	# cada classe sai do portal, caca e acerta um heroi parado
	for id: StringName in h.CLASSES:
		await arena(1, Vector3(-4.5, 0, -7.0))
		var g: Node = h.gates[0]
		g.open()
		await secs(2.0)
		ok(g.ready_to_spawn(), "%s: portal aberto em 2 s" % id)
		var struck := {"n": 0, "warned": 0}
		var hurt := func(_i: Dictionary) -> void: struck.n += 1
		p.hurt.connect(hurt)
		var e: Node = h.spawn_at(id, g)
		var warn := func(_e: Node, _a: Resource) -> void: struck.warned += 1
		e.attack_warned.connect(warn)
		for i in 60 * 14:
			await physics_frame
			p.hp = p.max_hp
			if struck.n > 0: break
		ok(struck.warned > 0 and struck.n > 0, "%s: avisa e acerta o heroi parado" % id, "%s, a %.1f m" % [struck, flat(e, p)])
		p.hurt.disconnect(hurt)
		e.attack_warned.disconnect(warn)
	# contorna o obstaculo: o heroi atras do pedestal
	await arena(1, Vector3(0, 0, 4))
	var e := foe(&"goblin_ladino", 9.0, -12.0)
	p.teleport(Vector3(-9.0, 0, 12.0), 0.0)
	for i in 60 * 9:
		await physics_frame
		p.invulnerable = 1.0
		if flat(e, p) < 2.6: break
	ok(flat(e, p) < 2.6, "atravessa a praca ate' o heroi", "%.1f m" % flat(e, p))
	# o salto sobe de verdade e o circulo de aviso fica no chao o tempo todo
	for l: Array in [[&"goblin_ladino", &"bote", 0.2], [&"ork_berserker", &"salto", 0.5], [&"ork_chefe", &"salto", 0.8]]:
		await arena(1, Vector3(0, 0, 4))
		var j := foe(l[0], 0.0, -1.0)
		j._pause = 99.0
		await ticks(6)
		for a: Resource in j.data.attacks:
			if a.id == l[1]: j._start_attack(a)
		var top := 0.0
		var sunk := 0.0
		for i in 150:
			await physics_frame
			p.hp = p.max_hp
			top = maxf(top, j.height)
			sunk = minf(sunk, j.global_position.y)
			for w: Dictionary in h.hexes._warns: sunk = minf(sunk, w.fx.node.global_position.y)
			if j.attack == null: break
		ok(top > l[2] and sunk > -0.1, "%s: o salto sobe e o aviso fica no chao" % l[0], "%.2f m, minimo %.2f" % [top, sunk])
	# salto interrompido no alto: o corpo cai, nao fica suspenso
	for how: String in ["golpe", "prisao", "puxao"]:
		await arena(1, Vector3(0, 0, 4))
		var k := foe(&"goblin_ladino", 0.0, -1.0)
		k.max_hp = 9999
		k.hp = 9999
		k._pause = 99.0
		await ticks(6)
		for a: Resource in k.data.attacks:
			if a.id == &"bote": k._start_attack(a)
		for i in 120:
			await physics_frame
			if k.height > 0.25: break
		var cut: float = k.height
		match how:
			"golpe": k.take_hit(60, &"heavy", 0.0, k.center(), Vector3.FORWARD)
			"prisao": k.bind(0.5)
			"puxao": k.pull(Vector3(0, 0, 4), 8.0, 0.016)
		await secs(0.6)
		ok(cut > 0.25 and k.height == 0.0, "salto interrompido por %s termina no chao" % how, "%.2f -> %.2f m" % [cut, k.height])
	# devolvido e chamado de novo no mesmo quadro: continua com colisao
	await arena()
	var back := foe(&"ork_bruto", 0.0, -3.0)
	back._pause = 99.0
	h.living.erase(back)
	h._retire(back)
	var again := foe(&"ork_bruto", 2.0, -3.0)
	again._pause = 99.0
	await secs(0.8)
	ok(again == back and absf(again.global_position.y) < 0.1, "reaproveitado no mesmo quadro, nao atravessa o chao", "%.2f" % again.global_position.y)
	# reacoes: interrompe, lanca, derruba, levanta
	await arena()
	var b := foe(&"goblin_ladino", 0.0, 2.0)
	b._pause = 99.0
	c.apply_hit(b, 12, &"", 0.0, b.center(), Vector3.FORWARD)
	ok(b.state == b.State.STAGGER, "golpe normal faz o goblin cambalear", b.state)
	await secs(0.7)
	c.apply_hit(b, 5, &"heavy", 9.0, b.center(), Vector3.FORWARD)
	ok(b.state == b.State.AIR, "golpe ascendente lanca o goblin", b.state)
	await secs(0.25)
	ok(b.height > 0.6, "sobe de verdade", "%.2f m" % b.height)
	await secs(2.6)
	ok(b.alive and b.state == b.State.HUNT and b.height == 0.0, "cai, levanta e volta a cacar", b.state)
	var o := foe(&"ork_chefe", 3.0, 0.0)
	o._pause = 99.0
	c.apply_hit(o, 5, &"heavy", 6.0, o.center(), Vector3.FORWARD)
	ok(o.state != o.State.AIR, "o chefe nao voa", o.state)
	# morte: solta essencia, some em sombra e volta para a reserva
	var kills: int = h.kills
	p.hp = 50.0
	c.apply_hit(b, 9999, &"heavy", 0.0, b.center(), Vector3.FORWARD)
	ok(not b.alive and h.kills == kills + 1 and not b in h.living, "o goblin morre e conta")
	await secs(3.2)
	ok(not b.visible and b in h._pool[&"goblin_ladino"], "o corpo some e o inimigo volta para a reserva")
	ok(p.hp > 50.0, "a essencia cura quem matou", p.hp)
	# fugiu do mapa: volta
	o.global_position = Vector3(0, -9, 0)
	await secs(0.3)
	ok(o.global_position.y > -1.0, "quem cai para fora do mapa volta por um portal", o.global_position)
	h.stop()

## A vez de atacar: ninguem e' massacrado de uma vez e ninguem prende a fila.
func test_vez() -> void:
	await arena(0)
	for i in 5: foe(&"goblin_ladino", -3.0 + i * 1.5, 0.0)
	var most := 0
	var hits := {"n": 0}
	var hurt := func(_i: Dictionary) -> void: hits.n += 1
	p.hurt.connect(hurt)
	for i in 60 * 8:
		await physics_frame
		p.hp = p.max_hp
		var n := 0
		for e: Node in h.living: if e.state == e.State.ATTACK: n += 1
		most = maxi(most, n)
	p.hurt.disconnect(hurt)
	ok(most == 1, "na Vigilia so' um ataca de cada vez", most)
	ok(hits.n >= 3, "mas a fila anda: varios ataques em 8 s", hits.n)
	await arena(3)
	for i in 9: foe(&"goblin_ladino", -4.0 + i, 0.0)
	most = 0
	for i in 60 * 6:
		await physics_frame
		p.hp = p.max_hp
		p.invulnerable = 1.0
		var n := 0
		for e: Node in h.living: if e.state == e.State.ATTACK: n += 1
		most = maxi(most, n)
	ok(most >= 3 and most <= 4, "no Apocalipse ate' quatro atacam juntos", most)
	# segurou a vez e o heroi se afastou: solta
	await arena(1)
	var e := foe(&"goblin_lanceiro", 0.0, -12.0)
	e._token = &"m"
	e._token_t = 0.0
	h._tokens[false] = 1
	e._bound = 3.0
	await secs(2.2)
	ok(int(h._tokens[false]) == 0 and e._token == &"", "quem nao alcanca o heroi passa a vez")
	# orbe do xama: cortada por um golpe
	await arena(1)
	var x := foe(&"goblin_xama", 0.0, -6.0)
	x._pause = 99.0
	h.hexes.throw_hex(x, x.data.attacks[0], 10.0)
	ok(h.hexes._orbs.size() == 1, "o xama lanca um orbe")
	c.blast(h.hexes._orbs[0].p, 2.0, 1, &"tick", 0.0)
	ok(h.hexes._orbs.is_empty(), "um golpe do heroi desfaz o orbe")
	h.hexes.throw_hex(x, x.data.attacks[0], 10.0)
	p.hp = p.max_hp
	p.invulnerable = 0.0
	for i in 200:
		await physics_frame
		if p.hp < p.max_hp: break
	ok(p.hp < p.max_hp, "sem defesa, o orbe acerta", p.hp)
	h.stop()

func test_vida() -> void:
	p.set_class(&"guerreiro")
	await arena()
	near(p.max_hp, 130.0, 0.1, "o Guerreiro tem 130 de vida")
	ok(p.take_damage(20.0, &"", Vector3(0, 0, 0), 2.0) and is_equal_approx(p.hp, 110.0), "um golpe tira vida", p.hp)
	ok(not p.take_damage(20.0, &"", Vector3(0, 0, 0), 2.0), "breve protecao depois de apanhar")
	await secs(0.5)
	p.take_damage(20.0, &"heavy", p.global_position + Vector3(0, 0, -1), 6.0)
	ok(p.stunned(), "golpe pesado derruba")
	var z: float = p.global_position.z
	await tap(&"attack")
	ok(p.attack_timer <= 0.0, "caido nao ataca")
	await secs(1.3)
	ok(not p.stunned() and p.global_position.z > z + 0.3, "foi empurrado e levantou", "%.2f m" % (p.global_position.z - z))
	await secs(0.6)
	# esquiva no ultimo instante
	var told := {"n": 0}
	var ev := func(_f: Vector3) -> void: told.n += 1
	p.evaded.connect(ev)
	c.special = 0.0
	hold(&"move_left")
	await tap(&"dash")
	await ticks(3)
	var before: float = p.hp
	ok(not p.take_damage(40.0, &"heavy", p.global_position + Vector3(0, 0, -1), 5.0) and p.hp == before, "a esquiva atravessa o golpe")
	release(&"move_left")
	await ticks(2)
	ok(told.n == 1 and c.special >= 5.9, "esquiva perfeita rende pontos de combo", "%d, %.1f" % [told.n, c.special])
	p.evaded.disconnect(ev)
	p.heal(9999.0)
	near(p.hp, p.max_hp, 0.01, "a cura para no maximo")
	# a manopla e' armadura: so' ela absorve parte do dano
	await secs(1.2)                            # espera a janela da esquiva acabar
	for id: StringName in [&"glove", &"staff", &"ring", &"sword_heavy"]:
		p.equip(id)
		p.heal(9999.0)
		p.invulnerable = 0.0
		var full: float = p.hp
		p.take_damage(50.0, &"", p.global_position + Vector3(0, 0, -1), 0.0)
		near(full - p.hp, 50.0 * (1.0 - p.weapon.guard), 0.01, "%s: dano recebido" % id)
		ok((p.weapon.guard > 0.0) == (id == &"glove"), "%s: absorve %d%%" % [id, roundi(p.weapon.guard * 100.0)])
	# as luas em orbita tambem seguram parte, so' enquanto giram
	p.equip(&"staff")
	c.mage._orbit(p.weapon.skills[1])
	for turning: bool in [true, false]:
		if not turning: c.mage._end_live()
		p.heal(9999.0)
		p.invulnerable = 0.0
		var whole: float = p.hp
		p.take_damage(50.0, &"", p.global_position + Vector3(0, 0, -1), 0.0)
		near(whole - p.hp, 50.0 * (1.0 - (c.mage.MOON_GUARD if turning else 0.0)), 0.01, "Orbita Lunar %s: dano recebido" % ("girando" if turning else "encerrada"))
	p.set_class(&"guerreiro")
	# morte
	await ticks(3)
	p.invulnerable = 0.0
	p.take_damage(9999.0, &"heavy", p.global_position + Vector3(0, 0, -1), 5.0)
	ok(not p.alive and h.phase == h.Phase.OVER, "sem vida: a partida acaba")
	await secs(2.6)
	var game: Node = root.get_node("Game")
	ok(game.state == game.State.RESULT and not game.victory, "a tela de derrota aparece", game.state)
	main.start_horde(1, true)
	await ticks(4)
	ok(p.alive and p.hp == p.max_hp and p.control_enabled and game.state == game.State.PLAYING, "lutar de novo devolve a vida e o controle")
	h.stop()

func test_classes() -> void:
	await arena()
	for id: StringName in [&"mago", &"guerreiro"]:
		p.set_class(id)
		await ticks(3)
		var a: Array = p.arsenal()
		ok(a.size() == 3 and a.all(func(w: Resource) -> bool: return w.class_id == id), "%s: tres armas proprias" % id, a.map(func(w: Resource) -> String: return w.display_name))
		ok(c.kit == c.kits[id] and p.weapon.class_id == id, "%s: o kit e a arma acompanham a classe" % id)
		near(p.max_hp, {&"mago": 115.0, &"guerreiro": 130.0}[id], 0.1, "%s: vida da classe" % id)
		for w: Resource in a:
			p.equip(w.id)
			ok(p.weapon == w and w.combo.size() >= 3 and w.starter != null, "%s: combo proprio (%d golpes) e iniciador" % [w.display_name, w.combo.size()])
			if id == &"mago": ok(w.skills.size() == 4 and w.channel != null, "%s: quatro magias e uma canalizada" % w.display_name)
	# nenhuma magia se repete entre os tres focos
	var names := {}
	var count := 0
	for w: Resource in p.arsenal(&"mago"):
		for x: Resource in w.combo + w.skills + [w.starter, w.channel]:
			names["%s/%s" % [w.id, x.id]] = true
			count += 1
	var ids := {}
	for n: String in names: ids[n.get_slice("/", 1)] = int(ids.get(n.get_slice("/", 1), 0)) + 1
	ok(ids.values().max() == 1, "cada foco tem magias so' suas", "%d magias" % ids.size())
	# trocar de classe no meio de uma acao nao deixa nada preso
	p.set_class(&"mago")
	p.equip(&"staff")
	await tap(&"attack")
	await ticks(2)
	p.set_class(&"guerreiro")
	await secs(0.8)
	ok(not c.mage.channeling and c.mage._live.is_empty() and p.attack_timer <= 0.0, "trocar de classe interrompe a magia")
	h.stop()

## Dano de uma acao contra um grupo parado: [dano total, alvos atingidos].
func _volley(act: Callable, wait: float, spots: Array) -> Array:
	for e: Node in h.living.duplicate(): h._retire(e)
	h.living.clear()
	_hits.clear()
	for q: Vector2 in spots:
		var e := foe(&"ork_bruto", q.x, q.y)
		e.max_hp = 100000
		e.hp = 100000
		e._pause = 999.0
		e.set_physics_process(false)
	await ticks(3)
	act.call()
	await secs(wait)
	var total := 0
	var who := {}
	for i in _hits:
		total += int(i.damage)
		who[i.target] = true
	return [total, who.size()]

func test_mago() -> void:
	p.set_class(&"mago")
	await arena(1, Vector3(0, 0, 4))
	p.invulnerable = 9999.0
	for id: StringName in [&"staff", &"ring", &"glove"]:
		p.equip(id)
		var spots := [Vector2(0, 1.6), Vector2(-1.3, 1.2), Vector2(1.3, 1.2)]
		var m: Node = c.mage
		var kinds := {}
		for step: int in p.weapon.combo.size():
			await reset(Vector3(0, 0, 4))
			p.invulnerable = 9999.0
			m.combo_step = step
			m.combo_reset = 9.0
			var r: Array = await _volley(func() -> void: m._combo(), 1.5, spots)
			kinds[p.weapon.combo[step].id] = true
			ok(r[0] > 0, "%s: combo %d (%s) acerta" % [id, step + 1, p.weapon.combo[step].id], r)
		ok(kinds.size() >= 3, "%s: o combo tem golpes diferentes" % id, kinds.keys())
		await reset(Vector3(0, 0, 4))
		p.invulnerable = 9999.0
		var st: Array = await _volley(func() -> void: m._starter(), 1.6, spots)
		ok(st[0] > 0, "%s: iniciador (%s)" % [id, p.weapon.starter.id], st)
		for i in 4:
			await reset(Vector3(0, 0, 4))
			p.invulnerable = 9999.0
			var a: Resource = p.weapon.skills[i]
			var r: Array = await _volley(func() -> void: c.use_skill(c.SLOTS[i]), 4.2, spots)
			ok(r[0] > 0 and r[1] >= 2, "%s: %s causa dano em area" % [id, a.display_name], r)
			ok(c.cooldowns[c.SLOTS[i]] > 0.0 or a.cooldown < 4.3, "%s: %s entra em recarga" % [id, a.display_name])
		# canalizar com o botao secundario
		await reset(Vector3(0, 0, 4))
		p.invulnerable = 9999.0
		var ch: Array = await _volley(func() -> void: hold(&"shoot"), 1.5, spots)
		ok(m.channeling and ch[0] > 0, "%s: canaliza %s" % [id, p.weapon.channel.display_name], ch)
		release(&"shoot")
		await secs(0.4)
		ok(not m.channeling and m._live.is_empty(), "%s: soltar encerra a magia" % id)
	# o anel devolve vida, com teto
	p.equip(&"ring")
	await reset(Vector3(0, 0, 4))
	p.hp = 40.0
	await _volley(func() -> void: c.use_skill(&"s1"), 2.0, [Vector2(0, -1.0), Vector2(-1.5, -1.8), Vector2(1.5, -1.8)])
	ok(p.hp > 40.0 and p.hp <= 40.0 + c.mage.LIFESTEAL_CAP * 3.2, "o Anel da Rosa cura com moderacao", "%.1f" % p.hp)
	# lancar outra magia durante o puxao nao pode arrastar o sol negro para o novo alvo
	p.equip(&"staff")
	await reset(Vector3(0, 0, 4))
	p.invulnerable = 9999.0
	var empty := func() -> void:
		for e: Node in h.living.duplicate(): h._retire(e)
		h.living.clear()
	empty.call()
	var m2: Node = c.mage
	var a1: Resource = p.weapon.skills[3]
	m2._target_at = Vector3(0, 0, -4)
	m2._target = null
	m2._eclipse(a1, p.chest())
	var pulled := foe(&"ork_bruto", 2.0, -4.0)
	pulled.max_hp = 100000
	pulled.hp = 100000
	pulled._pause = 999.0
	await secs(0.7)                              # o sol chegou e ja' puxa
	m2._target_at = Vector3(9, 0, 9)
	await secs(0.7)
	var gap: float = Vector2(pulled.global_position.x, pulled.global_position.z + 4.0).length()
	ok(gap < 1.6, "o Sol Negro continua puxando para onde caiu", "%.2f m" % gap)
	await secs(1.2)
	ok(m2._live.is_empty() and pulled.hp < 100000 - m2._dmg(a1), "e desaba no mesmo ponto", 100000 - pulled.hp)
	# quem morre acorrentado solta a corrente na hora
	p.equip(&"ring")
	await reset(Vector3(0, 0, 4))
	p.invulnerable = 9999.0
	empty.call()
	var caught := foe(&"goblin_ladino", 0.0, -1.0)
	caught._pause = 999.0
	var chains := func() -> int: return root.get_node("SpellFx")._live.filter(func(x: RefCounted) -> bool: return x.kind == "chain").size()
	var busy: int = chains.call()
	m2._chains(p.weapon.skills[2], Vector3(0, 0, -1))
	await ticks(4)
	ok(caught._bound > 0.0 and chains.call() == busy + 1, "as correntes prendem", chains.call())
	c.apply_hit(caught, 9999, &"heavy", 0.0, caught.center(), Vector3.FORWARD)
	await secs(0.5)
	ok(chains.call() == busy, "e soltam quem morre", chains.call())
	p.set_class(&"guerreiro")
	h.stop()

func test_especiais() -> void:
	var game: Node = root.get_node("Game")
	for id: StringName in [&"guerreiro", &"mago"]:
		p.set_class(id)
		await arena(1, Vector3(0, 0, 2))
		var denied := {"n": 0}
		var no := func(slot: StringName) -> void: denied.n += int(slot == &"sp")
		c.skill_denied.connect(no)
		c.special = 60.0
		await tap(&"special")
		ok(denied.n == 1 and not c.in_special(), "%s: sem pontos o especial nao sai" % id)
		c.skill_denied.disconnect(no)
		# acertar enche a barra
		c.special = 0.0
		var e := foe(&"ork_bruto", 0.0, -1.0)
		e.max_hp = 100000
		e.hp = 100000
		e._pause = 999.0
		var ready := {"n": 0}
		var rd := func() -> void: ready.n += 1
		c.special_ready.connect(rd)
		var swings := 0
		while c.special < c.SPECIAL_COST and swings < 200:
			c.apply_hit(e, 25, &"", 0.0, e.center(), Vector3.FORWARD)
			swings += 1
		ok(ready.n == 1 and swings > 20 and swings < 90, "%s: %d golpes de 25 enchem o especial" % [id, swings])
		c.special_ready.disconnect(rd)
		# usa: atinge todos em volta, protege o heroi e devolve o mundo ao normal
		h._retire(e)
		h.living.erase(e)
		var many: Array[Node] = []
		for i in 6:
			var a := TAU * i / 6.0
			var x := foe(&"ork_bruto", cos(a) * 6.0, 2.0 + sin(a) * 6.0)
			x.max_hp = 100000
			x.hp = 100000
			x._pause = 999.0
			many.append(x)
		await ticks(3)
		_hits.clear()
		await tap(&"special")
		await ticks(4)
		ok(c.in_special() and c.special == 0.0 and p.ghost, "%s: o especial comeca e gasta os pontos" % id)
		ok(not p.take_damage(50.0, &"heavy", Vector3.ZERO, 5.0), "%s: intocavel durante o especial" % id)
		await secs(1.0)
		ok(game.noir > 0.5 and game.enemy_time < 0.6, "%s: o mundo escurece e o tempo prende os inimigos" % id, "%.2f %.2f" % [game.noir, game.enemy_time])
		await secs(4.0)
		var who := {}
		var total := 0
		for i in _hits:
			who[i.target] = int(who.get(i.target, 0)) + int(i.damage)
			total += int(i.damage)
		ok(who.size() == 6, "%s: atinge os seis a' volta" % id, who.size())
		ok(who.values().min() >= 150, "%s: dano minimo por alvo" % id, "%d a %d, total %d" % [who.values().min(), who.values().max(), total])
		ok(not c.in_special() and not p.ghost and p.visual.visible and game.noir < 0.01 and game.enemy_time > 0.99 and p.camera.cine < 0.05, "%s: tudo volta ao normal" % id, [c.in_special(), p.ghost, p.visual.visible, game.noir, game.enemy_time, p.camera.cine])
		ok(c.special < c.SPECIAL_COST * 0.5, "%s: o especial nao se recarrega sozinho" % id, c.special)
		# interrompido no meio (volta ao menu): nada fica preso
		c.special = c.SPECIAL_COST
		c.use_special()
		await secs(0.8)
		main.show_menu()
		await secs(0.3)
		ok(not c.in_special() and p.visual.visible and game.noir < 0.01 and game.enemy_time > 0.99 and not p.ghost, "%s: sair no meio do especial limpa tudo" % id, [c.in_special(), p.visual.visible, game.noir, game.enemy_time, p.ghost])
		# trocar de classe no meio tambem nao deixa nada preso
		await arena(1, Vector3(0, 0, 2))
		c.special = c.SPECIAL_COST
		c.use_special()
		await secs(0.8)
		p.set_class(&"mago" if id == &"guerreiro" else &"guerreiro")
		await ticks(3)
		ok(c.kits.values().all(func(k: Node) -> bool: return not k.special_active) and not p.ghost and p.visual.visible and game.noir < 0.01 and game.enemy_time > 0.99, "%s: trocar de classe encerra o especial" % id, [p.ghost, p.visual.visible, game.noir, game.enemy_time])
	p.set_class(&"guerreiro")
	main.start_game(true)
	await secs(0.3)

## Uma partida inteira, abatendo cada inimigo assim que ele aparece.
func test_hordas() -> void:
	var game: Node = root.get_node("Game")
	for level: int in [0, 3]:
		main.start_horde(level, true)
		await ticks(4)
		p.invulnerable = 9999.0
		var seen := {"waves": [], "cleared": 0, "bosses": 0, "won": 0, "alive": 0, "gates": 0}
		var f1 := func(n: int, _t: int) -> void: seen.waves.append(n)
		var f2 := func(_n: int, _t: int) -> void: seen.cleared += 1
		var f3 := func(_e: Node) -> void: seen.bosses += 1
		var f4 := func() -> void: seen.won += 1
		h.wave_started.connect(f1)
		h.wave_cleared.connect(f2)
		h.boss_arrived.connect(f3)
		h.victory.connect(f4)
		ok(main.dummies.all(func(d: Node) -> bool: return not d.visible), "os bonecos de treino saem de cena")
		for i in 60 * 170:
			await physics_frame
			p.invulnerable = 10.0
			if h.phase == h.Phase.BREATH: h._wait = minf(h._wait, 0.05)
			seen.alive = maxi(seen.alive, h.living.size())
			seen.gates = maxi(seen.gates, h.gates.filter(func(g: Node) -> bool: return g.is_open()).size())
			if i % 24 == 0:
				for e: Node in h.living.duplicate():
					if e.state != e.State.EMERGE: c.apply_hit(e, 99999, &"heavy", 3.0, e.center(), Vector3.FORWARD)
			if seen.won > 0: break
		var total: int = h.RANKS[level].waves
		ok(seen.won == 1 and seen.cleared == total and seen.waves == range(1, total + 1), "%s: as %d ondas chegam ate' a vitoria" % [h.RANKS[level].name, total], seen)
		ok(seen.bosses == 1, "o chefe entra uma vez", seen.bosses)
		ok(seen.alive <= int(h.RANKS[level].alive), "nunca mais inimigos do que a dificuldade permite", seen.alive)
		ok(seen.gates >= (3 if level == 3 else 2), "abrem varios portais nos cantos", seen.gates)
		await secs(3.2)
		ok(game.state == game.State.RESULT and game.victory, "a tela de vitoria aparece", game.state)
		ok(h.gates.all(func(g: Node) -> bool: return not g.is_open()), "os portais se fecham")
		h.wave_started.disconnect(f1)
		h.wave_cleared.disconnect(f2)
		h.boss_arrived.disconnect(f3)
		h.victory.disconnect(f4)
	main.start_game(true)
	await secs(0.3)
	ok(main.dummies.all(func(d: Node) -> bool: return d.visible), "no treino os bonecos voltam")

func test_resultado() -> void:
	var game: Node = root.get_node("Game")
	var settings: Node = root.get_node("Settings")
	settings._values["horde/record_1"] = ""
	settings.record_run(1, 3, false, 80.0, 20)
	settings.record_run(1, 2, false, 50.0, 40)
	var r: Dictionary = settings.record(1)
	ok(r.waves == 3 and not r.won and r.combo == 40, "perder: vale a onda mais longe e o maior combo", r)
	settings.record_run(1, 6, true, 200.0, 10)
	settings.record_run(1, 6, true, 240.0, 10)
	r = settings.record(1)
	ok(r.won and r.waves == 6 and is_equal_approx(r.time, 200.0), "vencer: guarda o melhor tempo", r)
	settings._values["horde/record_1"] = ""
	main.start_horde(1, true)
	await secs(0.3)
	game.best_rank = 7
	c.best_combo = 90
	game.victory = true
	var high: int = game.grade()
	game.best_rank = 0
	c.best_combo = 0
	game.victory = false
	game.hurt_taken = 400
	ok(high == 7 and game.grade() == 1, "a nota vai de D a SSS", "%d e %d" % [high, game.grade()])
	game.best_rank = 5
	c.best_combo = 40
	game.victory = true
	game.hurt_taken = 130
	game.play_time = 190.0
	ok(game.grade() in [3, 4, 5], "vencer apanhando e devagar rende nota mediana", game.grade())
	game.play_time = 0.0
	game.set_state(game.State.RESULT)
	await secs(0.5)
	var ui: Node = main.ui
	ok(ui._result != null and ui._result._first.has_focus(), "o resultado abre com o primeiro botao em foco")
	ui._result.change.emit()
	await secs(0.3)
	ok(ui._sub != null and not ui._result.visible, "'Mudar de portao' abre a escolha")
	ui._sub._close()
	await secs(0.2)
	ok(ui._result.visible, "e voltar mostra o resultado de novo")
	ui._result.again.emit()
	await secs(1.2)
	ok(game.state == game.State.PLAYING and h.active(), "'Lutar de novo' recomeca as hordas", game.state)
	# clicar logo em lutar de novo: o aviso da derrota nao invade a partida nova
	var panel: Node = null
	for n: Node in ui.hud._deck.get_children(): if n.has_method("_say") and "show_t" in n: panel = n
	main.start_horde(1, true)
	await ticks(3)
	p.invulnerable = 0.0
	p.take_damage(9999.0, &"heavy", p.global_position + Vector3(0, 0, -1), 5.0)
	await ticks(6)
	ok(panel.show_t > 0.0 and panel.title == "Você caiu", "a derrota e' anunciada", panel.title)
	main.restart()
	await ticks(3)
	ok(panel.show_t == 0.0, "e o anuncio some ao recomecar", panel.show_t)
	h.stop()
	main.start_game(true)
	await secs(0.3)
