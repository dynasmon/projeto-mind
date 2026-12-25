class_name WorldOverlay
extends Control
## Camada projetada do mundo: nome, classe e vida dos inimigos, setas de perigo fora da tela, numeros de dano e esqueleto (tecla K).

const MAX_NUMBERS := 40
const STYLE := {&"": [38, "f1e6cf"], &"heavy": [56, "ff4a5c"], &"starter": [50, "9db9ff"], &"gun": [29, "f0c070"], &"tick": [24, "e6d2ff"]}
const NAME_RANGE := 17.0                  ## metros ate' onde o nome aparece

var hud: Hud
var show_skeleton := false
var _nums: Array[Dictionary] = []
var _wounds: Array[Dictionary] = []       ## de onde vieram os ultimos golpes
var _bars := {}
var _frame: UiKit.Frame

func _init(h: Hud) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.full(self)

func _ready() -> void:
	_frame = UiKit.Frame.new("bar", 34.0, 0.0, 0.0)
	_frame.fill = Color(0, 0, 0, 0)
	_frame.fill_low = _frame.fill
	for d in hud.dummies:
		_watch(d)
		d.respawned.connect(func(_d: Target) -> void: _bars[d].chip = float(d.max_hp))
	hud.player.hurt.connect(func(i: Dictionary) -> void: _wounds.append({"from": i.from, "t": 0.0}))

func _watch(t: Target) -> void:
	_bars[t] = {"chip": float(t.max_hp), "hold": 0.0, "a": 0.0, "hit": 0.0, "name": 0.0, "seen": 0.0}
	t.hit.connect(func(_d: Target, _n: int, _k: StringName) -> void:
		_bars[t].hold = 5.0
		_bars[t].hit = 1.0)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"debug_skeleton"): show_skeleton = not show_skeleton

func add_number(i: Dictionary) -> void:
	if not Settings.get_value("game/damage_numbers"): return
	if _nums.size() >= MAX_NUMBERS: _nums.pop_front()
	var t: Target = i.target
	_nums.append({"p": t.center() + Vector3(randf_range(-0.25, 0.25), 0.42, randf_range(-0.2, 0.2)), "v": Vector2(randf_range(-34, 34), -150.0), "o": Vector2.ZERO, "t": 0.0, "n": str(i.damage), "k": i.kind})

func _process(d: float) -> void:
	for i in range(_nums.size() - 1, -1, -1):
		var n := _nums[i]
		n.t += d
		n.v *= exp(-4.2 * d)
		n.o += n.v * d
		if n.t > 0.75: _nums.remove_at(i)
	for i in range(_wounds.size() - 1, -1, -1):
		_wounds[i].t += d
		if _wounds[i].t > 1.0: _wounds.remove_at(i)
	for e in hud.horde.living:
		if not _bars.has(e): _watch(e)
	var from := hud.camera.cam.global_position
	for t: Target in _bars:
		var b: Dictionary = _bars[t]
		if t is Enemy:
			b.seen = minf(float(b.seen) + d, 9.0) if t.visible else 0.0
			# na multidao so' se apresentam os grandes, quem acabou de chegar e quem esta' sob a mira
			var near := t.alive and t.visible and from.distance_to(t.global_position) < NAME_RANGE and (t as Enemy) != hud.horde.boss and (t.heavy or t == hud.aimed or float(b.seen) < 2.5) and hud.camera.cine < 0.5
			b.name = move_toward(b.name, 1.0 if near else 0.0, d * 4.0)
			if not t.visible: b.chip = float(t.max_hp)
		b.hold = maxf(0.0, b.hold - d)
		b.hit = maxf(0.0, b.hit - d * 5.0)
		b.chip = maxf(float(t.hp), lerpf(minf(b.chip, t.max_hp), float(t.hp), 1.0 - exp(-5.0 * d)))
		b.a = move_toward(b.a, 1.0 if b.hold > 0.0 and t.alive else 0.0, d * 5.0)
	queue_redraw()

func _draw() -> void:
	var cam := hud.camera.cam
	_draw_threats(cam)
	for t: Target in _bars:
		var b: Dictionary = _bars[t]
		if not t.visible or (t is Enemy and (t as Enemy) == hud.horde.boss): continue
		if b.name > 0.0: _draw_name(cam, t as Enemy, b)
		if b.a <= 0.0: continue
		var p3 := t.top()
		if cam.is_position_behind(p3): continue
		var dist := cam.global_position.distance_to(p3)
		var s := clampf(9.0 / dist, 0.55, 1.15)
		var p := cam.unproject_position(p3)
		if not size.is_zero_approx() and not Rect2(Vector2.ZERO, size).grow(260.0).has_point(p): continue      # rente a' camera a projecao dispara para longe
		var w := ((158.0 if t.max_hp > 300 else 124.0) if t is Dummy else (150.0 if t.heavy else 92.0)) * s
		var h := 9.0 * s
		var r := Rect2(p.x - w * 0.5, p.y - h, w, h)
		draw_rect(r.grow(1.0), Color(0.03, 0.015, 0.02, 0.82 * b.a))
		draw_rect(Rect2(r.position, Vector2(w * float(b.chip) / t.max_hp, h)), Color(1.0, 0.80, 0.55, 0.85 * b.a))
		var live := Rect2(r.position, Vector2(w * float(t.hp) / t.max_hp, h))
		var red := UiKit.CRIMSON.lerp(Color.WHITE, float(b.hit) * 0.7)
		var bright := UiKit.CRIMSON_HOT.lerp(Color.WHITE, float(b.hit) * 0.7)
		if live.size.x > 0.5: draw_polygon(PackedVector2Array([live.position, Vector2(live.end.x, live.position.y), live.end, Vector2(live.position.x, live.end.y)]), PackedColorArray([Color(bright, b.a), Color(bright, b.a), Color(red, b.a), Color(red, b.a)]))
		# a moldura tem 30 de altura e o vao interno 14: o ferro abraca a barra
		_frame.scale = h / 12.0
		_frame.tint = Color(1, 1, 1, b.a)
		draw_style_box(_frame, r.grow_individual(24.0 * _frame.scale, 9.0 * _frame.scale, 24.0 * _frame.scale, 9.0 * _frame.scale))
	var f := UiKit.font("impact")
	for n in _nums:
		if cam.is_position_behind(n.p): continue
		var st: Array = STYLE.get(n.k, STYLE[&""])
		var k: float = n.t / 0.75
		var pop := 1.0 + 0.75 * pow(maxf(0.0, 1.0 - n.t / 0.13), 2.0)
		var a := 1.0 - smoothstep(0.55, 1.0, k)
		var p := cam.unproject_position(n.p) + (n.o as Vector2)
		var sz: int = st[0]
		var w := f.get_string_size(n.n, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		draw_set_transform(p, 0.0, Vector2(pop, pop))
		draw_string_outline(f, Vector2(-w * 0.5, 0), n.n, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 7, Color(0.03, 0.01, 0.02, 0.75 * a))
		draw_string(f, Vector2(-w * 0.5, 0), n.n, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(Color(st[1] as String).lerp(Color.WHITE, clampf(1.0 - n.t / 0.10, 0.0, 1.0)), a))
	draw_set_transform(Vector2.ZERO)
	if show_skeleton: _draw_skeleton(cam)

func _draw_skeleton(cam: Camera3D) -> void:
	var sk := hud.player.visual.skeleton
	for b in sk.get_bone_count():
		var par := sk.get_bone_parent(b)
		if par < 0: continue
		var n := sk.get_bone_name(b)
		var a := sk.global_transform * sk.get_bone_global_pose(par).origin
		var c := sk.global_transform * sk.get_bone_global_pose(b).origin
		if cam.is_position_behind(a) or cam.is_position_behind(c): continue
		var col := Color("7dffc0")
		if n.begins_with("hair") or n.begins_with("coat") or n.begins_with("tail"): col = Color("ffb347")
		elif n.begins_with("weapon") or n.begins_with("holster") or n.begins_with("back"): col = Color("ff5d70")
		draw_line(cam.unproject_position(a), cam.unproject_position(c), Color(col, 0.9), 2.0, true)
		draw_circle(cam.unproject_position(c), 3.0, col)

## Nome e classe sobre a cabeca, na cor da ameaca: branco, amarelo, laranja e vermelho.
func _draw_name(cam: Camera3D, e: Enemy, b: Dictionary) -> void:
	var p3 := e.top() + Vector3(0, 0.12, 0)
	if cam.is_position_behind(p3): return
	var dist := cam.global_position.distance_to(p3)
	var p := cam.unproject_position(p3)
	var sz := int(clampf(230.0 / dist, 15.0, 25.0))
	var a: float = b.name * (1.0 - smoothstep(NAME_RANGE - 4.0, NAME_RANGE, dist))
	var f := UiKit.font("bold")
	var c: Color = Enemy.THREAT[e.data.threat]
	var t := e.data.title()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var at := p + Vector2(-w * 0.5, -16.0 if b.a > 0.0 else -4.0)
	draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 5, Color(0.02, 0.01, 0.015, 0.75 * a))
	draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(c if not e.angry else Color("ff5a48"), a))

## Quem prepara um golpe fora da vista ganha uma adaga na borda da tela; golpes recebidos marcam a direcao em volta da mira.
func _draw_threats(cam: Camera3D) -> void:
	var c := size * 0.5
	var o := hud.player.global_position
	var fwd := hud.camera.flat_forward()
	var side := fwd.cross(Vector3.UP)
	for e in hud.horde.living:
		if e.attack == null or not e.alive: continue
		var p := cam.unproject_position(e.center())
		if not cam.is_position_behind(e.center()) and Rect2(Vector2.ZERO, size).grow(-30.0).has_point(p): continue
		var d := e.global_position - o
		var dir := Vector2(d.dot(side), -d.dot(fwd)).normalized()
		var at := c + dir * Vector2(size.x * 0.40, size.y * 0.38)
		var k := e.windup_progress()
		var n := dir.orthogonal()
		var col := Color("ff3a2a") if e.attack.kind == &"heavy" or e.attack.area > 0.0 else Color("ffc25a")
		draw_colored_polygon(PackedVector2Array([at + dir * (26.0 + 8.0 * k), at + n * 12.0, at - dir * 10.0, at - n * 12.0]), Color(0.03, 0.01, 0.015, 0.7))
		draw_colored_polygon(PackedVector2Array([at + dir * (20.0 + 8.0 * k), at + n * 8.0, at - dir * 6.0, at - n * 8.0]), Color(col, 0.45 + 0.55 * k))
	for w in _wounds:
		var d := (w.from as Vector3) - o
		var dir := Vector2(d.dot(side), -d.dot(fwd))
		if dir.length_squared() < 0.01: continue
		var a0 := dir.angle()
		var pts := PackedVector2Array()
		for i in 13: pts.append(c + Vector2.from_angle(a0 + lerpf(-0.36, 0.36, i / 12.0)) * 150.0)
		draw_polyline(pts, Color(1.0, 0.16, 0.12, 0.8 * (1.0 - float(w.t))), 7.0 * (1.0 - float(w.t) * 0.6), true)
