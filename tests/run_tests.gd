extends SceneTree
## Testes automaticos de jogabilidade, sem janela:
##   godot --headless --path . -s res://tests/run_tests.gd
## Usa acoes de entrada reais e a fisica real; termina com codigo 1 se algo falhar.

var main: Node
var p: Node
var c: Node
var failures := 0
var checks := 0
var _hits: Array[Dictionary] = []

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
	c.combo_step = 0
	c.combo_reset = 0.0
	c.combo_hits = 0
	c.combo_timer = 0.0
	c.queued = false
	c._pending = null
	c.gun_pose = 0.0
	c.barrage_left = 0
	c.pistol_cooldown = 0.0
	for k: StringName in c.cooldowns: c.cooldowns[k] = 0.0
	for d: Node in main.dummies:
		if not d.alive: d._revive()
		d.hp = d.max_hp
		d.height = 0.0
		d.lift_vel = 0.0
	_hits.clear()
	await ticks(6)

func _run() -> void:
	await process_frame
	var settings: Node = root.get_node("Settings")
	settings._values["game/hitstop"] = false       # tempo previsivel nos testes
	settings._values["game/aim_assist"] = false
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await main.loaded
	p = main.player
	c = p.combat
	c.hit_landed.connect(func(i: Dictionary) -> void: _hits.append(i))
	main.start_game(true)
	await secs(0.3)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="): only = a.substr(5)
	for t: String in ["movimento", "pulo", "parede", "esquiva", "combo", "mira", "armas", "pistolas", "habilidades", "bonecos", "estados", "opcoes", "gamepad", "som", "resolucao", "treino"]:
		if only != "" and only != t: continue
		print("[", t, "]")
		await call("test_" + t)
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
	ok(c.combo_step == 0, "combo reinicia apos a pausa", c.combo_step)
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
	ok(c.gun_side >= n, "alterna as maos", c.gun_side)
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

## Joga as 12 licoes do treino, so' com comandos de jogador.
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
	for r in 9:
		for a: StringName in [&"skill_1", &"attack", &"skill_2", &"attack", &"attack", &"skill_q", &"attack"]:
			await tap(a)
			await secs(0.24)
		hold(&"shoot")
		await secs(0.45)
		release(&"shoot")
		if game.done.size() == game.TASKS.size(): break
		p.teleport(Vector3(0, 0, -4.2), 0.0)
	var missing: Array = []
	for t: Array in game.TASKS:
		if not game.done.has(t[0]): missing.append(t[0])
	ok(missing.is_empty(), "as 12 licoes podem ser concluidas", "faltou %s" % [missing] if missing else "%d de %d" % [game.done.size(), game.TASKS.size()])
