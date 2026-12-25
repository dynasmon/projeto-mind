class_name WorldOverlay
extends Control
## Camada projetada do mundo: barras de vida, numeros de dano e esqueleto (tecla K).

const MAX_NUMBERS := 40
const STYLE := {&"": [34, "f3efe6"], &"heavy": [50, "ff5d70"], &"starter": [46, "8fd3ff"], &"gun": [27, "ffd98a"]}

var hud: Hud
var show_skeleton := false
var _nums: Array[Dictionary] = []
var _bars := {}

func _init(h: Hud) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.full(self)

func _ready() -> void:
	for d in hud.dummies:
		_bars[d] = {"chip": float(d.max_hp), "hold": 0.0, "a": 0.0, "hit": 0.0}
		d.hit.connect(func(_d: Dummy, _n: int, _k: StringName) -> void:
			_bars[d].hold = 5.0
			_bars[d].hit = 1.0)
		d.respawned.connect(func(_d: Dummy) -> void: _bars[d].chip = float(d.max_hp))

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"debug_skeleton"): show_skeleton = not show_skeleton

func add_number(i: Dictionary) -> void:
	if not Settings.get_value("game/damage_numbers"): return
	if _nums.size() >= MAX_NUMBERS: _nums.pop_front()
	var t: Dummy = i.target
	_nums.append({"p": t.center() + Vector3(randf_range(-0.25, 0.25), 0.42, randf_range(-0.2, 0.2)), "v": Vector2(randf_range(-34, 34), -150.0), "o": Vector2.ZERO, "t": 0.0, "n": str(i.damage), "k": i.kind})

func _process(d: float) -> void:
	for i in range(_nums.size() - 1, -1, -1):
		var n := _nums[i]
		n.t += d
		n.v *= exp(-4.2 * d)
		n.o += n.v * d
		if n.t > 0.75: _nums.remove_at(i)
	for t: Dummy in _bars:
		var b: Dictionary = _bars[t]
		b.hold = maxf(0.0, b.hold - d)
		b.hit = maxf(0.0, b.hit - d * 5.0)
		b.chip = maxf(float(t.hp), lerpf(b.chip, float(t.hp), 1.0 - exp(-5.0 * d)))
		b.a = move_toward(b.a, 1.0 if b.hold > 0.0 and t.alive else 0.0, d * 5.0)
	queue_redraw()

func _draw() -> void:
	var cam := hud.camera.cam
	for t: Dummy in _bars:
		var b: Dictionary = _bars[t]
		if b.a <= 0.0: continue
		var p3 := t.top()
		if cam.is_position_behind(p3): continue
		var dist := cam.global_position.distance_to(p3)
		var s := clampf(9.0 / dist, 0.55, 1.15)
		var p := cam.unproject_position(p3)
		var w := (150.0 if t.max_hp > 300 else 116.0) * s
		var h := 7.0 * s
		var r := Rect2(p.x - w * 0.5, p.y - h, w, h)
		draw_rect(r.grow(2.0), Color(0.02, 0.024, 0.04, 0.72 * b.a))
		draw_rect(Rect2(r.position, Vector2(w * float(b.chip) / t.max_hp, h)), Color(1.0, 0.86, 0.72, 0.85 * b.a))
		draw_rect(Rect2(r.position, Vector2(w * float(t.hp) / t.max_hp, h)), Color(UiKit.CRIMSON.lerp(Color.WHITE, float(b.hit) * 0.7), b.a))
		draw_rect(r.grow(2.0), Color(1, 1, 1, 0.22 * b.a), false, 1.0)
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
