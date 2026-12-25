class_name Hud
extends Control
## Interface de combate: mira, habilidades, contador de HITS, estilo, arma, treino e avisos.

var player: Player
var camera: CameraRig
var dummies: Array[Dummy] = []

var _fx: ColorRect
var _fx_mat: ShaderMaterial
var _hit := 0.0
var _speed := 0.0
var overlay: WorldOverlay
var _skills: Array[SkillSlot] = []

func _init(p: Player, c: CameraRig, d: Array[Dummy]) -> void:
	player = p
	camera = c
	dummies = d

func _ready() -> void:
	UiKit.full(self)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx = ColorRect.new()
	UiKit.full(_fx)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_mat = ShaderMaterial.new()
	_fx_mat.shader = load("res://shaders/screen_fx.gdshader")
	_fx.material = _fx_mat
	_fx.visible = false
	add_child(_fx)
	overlay = WorldOverlay.new(self)
	add_child(overlay)
	add_child(Crosshair.new(self))
	var bar := UiKit.hbox(16)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_bottom = -40
	add_child(bar)
	for s: Array in [[&"s1", &"skill_1", "s1"], [&"s2", &"skill_2", "s2"], [&"s3", &"skill_3", "s3"], [&"sq", &"skill_q", "sq"], [&"dash", &"dash", "dash"]]:
		var slot := SkillSlot.new(self, s[0], s[1], s[2])
		_skills.append(slot)
		bar.add_child(slot)
	add_child(StylePanel.new(self))
	add_child(WeaponPanel.new(self))
	add_child(StarterHint.new(self))
	add_child(Training.new())
	player.combat.hit_landed.connect(_on_hit)
	player.combat.skill_denied.connect(func(id: StringName) -> void:
		for s in _skills:
			if s.id == id: s.deny())
	player.dashed.connect(func() -> void: _speed = 1.0)

func _on_hit(i: Dictionary) -> void:
	overlay.add_number(i)
	if i.kind in [&"heavy", &"starter"]:
		_hit = 1.0
		_fx_mat.set_shader_parameter("hit_color", Color("7acbff") if i.kind == &"starter" else Color("ff4058"))

func _process(delta: float) -> void:
	_hit = maxf(0.0, _hit - delta * 4.5)
	_speed = maxf(0.0, _speed - delta * 3.6)
	var on: bool = (_hit > 0.0 or _speed > 0.0) and Settings.get_value("game/screen_fx")
	_fx.visible = on
	if on:
		_fx_mat.set_shader_parameter("hit", _hit * _hit)
		_fx_mat.set_shader_parameter("speed", _speed)

# =====================================================================================
class Crosshair extends Control:
	var hud: Hud
	var hit := 0.0
	var kill := 0.0
	var gap := 6.0
	func _init(h: Hud) -> void:
		hud = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		hud.player.combat.hit_landed.connect(func(i: Dictionary) -> void:
			hit = 1.0
			if i.killed: kill = 1.0)
		hud.player.combat.shot_fired.connect(func(_a: int, _b: Vector3, _c: Vector3, _d: StringName, _e: Vector3) -> void: gap = 13.0)
	func _process(d: float) -> void:
		hit = maxf(0.0, hit - d * 7.0)
		kill = maxf(0.0, kill - d * 3.0)
		gap = lerpf(gap, 4.5 if hud.player.combat.aiming() else 7.0, 1.0 - exp(-14.0 * d))
		queue_redraw()
	func _draw() -> void:
		var aim := hud.player.combat.aiming()
		var c := Color(0.93, 0.95, 1.0, 0.95 if aim else 0.62).lerp(Color("ff5e6c"), hit)
		for s in 2:
			var col := Color(0, 0, 0, 0.45) if s == 0 else c
			var w := 4.0 if s == 0 else 2.0
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: draw_line(d * gap, d * (gap + 8.0), col, w)
			draw_circle(Vector2.ZERO, 2.4 if s == 0 else 1.4, col)
		var m := maxf(hit, kill)
		if m > 0.0:
			var r := lerpf(11.0, 19.0, 1.0 - m) + 5.0 * kill
			var mc := Color(Color("ff5e6c") if kill > 0.0 else Color.WHITE, m)
			for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: draw_line(d * r * 0.62, d * r, mc, 2.5, true)

# =====================================================================================
class SkillSlot extends Control:
	const H := 39.0
	const CH := 13.0
	var hud: Hud
	var id: StringName
	var action: StringName
	var tex: Texture2D
	var flash := 0.0
	var denied := 0.0
	var was := 0.0
	func _init(h: Hud, i: StringName, a: StringName, ic: String) -> void:
		hud = h
		id = i
		action = a
		tex = UiKit.icon(ic)
		custom_minimum_size = Vector2(H * 2.0, H * 2.0 + 30.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func deny() -> void: denied = 1.0
	func remaining() -> float:
		return hud.player.dash_cooldown if id == &"dash" else float(hud.player.combat.cooldowns[id])
	func total() -> float:
		return hud.player.dash_cooldown_time if id == &"dash" else float(Combat.SKILLS[id])
	func _process(d: float) -> void:
		var r := remaining()
		if was > 0.0 and r <= 0.0 and id != &"dash":
			flash = 1.0
			Sfx.play(&"ready")
		was = r
		flash = maxf(0.0, flash - d * 2.6)
		denied = maxf(0.0, denied - d * 4.0)
		queue_redraw()
	func _octagon(h: float) -> PackedVector2Array:
		var c := CH * h / H
		return PackedVector2Array([Vector2(-h + c, -h), Vector2(h - c, -h), Vector2(h, -h + c), Vector2(h, h - c), Vector2(h - c, h), Vector2(-h + c, h), Vector2(-h, h - c), Vector2(-h, -h + c)])
	func _edge(a: float) -> Vector2:
		var d := Vector2(sin(a), -cos(a))
		var t := minf(H / maxf(absf(d.x), 1e-4), H / maxf(absf(d.y), 1e-4))
		return d * minf(t, (2.0 * H - CH) / maxf(absf(d.x) + absf(d.y), 1e-4))
	func _draw() -> void:
		var shake := sin(denied * 30.0) * 4.0 * denied
		draw_set_transform(Vector2(H + shake, H))
		var off: bool = id == &"s3" and not hud.player.pistols_equipped
		var r := remaining()
		var hot: bool = id == &"dash" and hud.player.dash_window > 0.0
		draw_colored_polygon(_octagon(H), Color(0.035, 0.04, 0.066, 0.80))
		var ready := r <= 0.0 and not off
		var ic := UiKit.IVORY if ready else Color(UiKit.MUTED, 0.30 if off else 0.55)
		if hot: ic = UiKit.MOON
		draw_texture_rect(tex, Rect2(-25, -25, 50, 50), false, ic)
		if r > 0.0:
			var f := clampf(r / total(), 0.0, 1.0)
			var pts := PackedVector2Array([Vector2.ZERO])
			var n := maxi(3, int(40.0 * f))
			for i in n + 1: pts.append(_edge(TAU * (1.0 - f) + TAU * f * i / n))
			if f > 0.004: draw_colored_polygon(pts, Color(0.01, 0.012, 0.022, 0.72))
			if id != &"dash": draw_string(UiKit.font("bold"), Vector2(-H, 11), ("%.1f" % r) if r < 10.0 else str(int(r)), HORIZONTAL_ALIGNMENT_CENTER, H * 2.0, 32, UiKit.IVORY)
		var b := _octagon(H)
		b.append(b[0])
		var bc := Color(UiKit.CRIMSON, 0.85) if ready else Color(0.75, 0.8, 0.94, 0.22)
		if hot: bc = UiKit.MOON
		if denied > 0.0: bc = bc.lerp(UiKit.CRIMSON_HOT, denied)
		draw_polyline(b, bc, 1.6, true)
		if flash > 0.0:
			var g := _octagon(H + 14.0 * (1.0 - flash))
			g.append(g[0])
			draw_polyline(g, Color(UiKit.CRIMSON_HOT, flash), 2.5, true)
			draw_colored_polygon(_octagon(H), Color(1, 1, 1, 0.28 * flash))
		var key := Settings.key_label(action)
		if UiKit.MOUSE.has(key): UiKit.draw_mouse(self, Vector2(0, H + 18), 24, key, UiKit.TEXT if ready else UiKit.MUTED)
		else: draw_string(UiKit.font("bold"), Vector2(-H, H + 24), key, HORIZONTAL_ALIGNMENT_CENTER, H * 2.0, 21, UiKit.TEXT if ready else UiKit.MUTED)

# =====================================================================================
class StylePanel extends Control:
	var hud: Hud
	var punch := 0.0
	var rank_punch := 0.0
	var alpha := 0.0
	var shown_hits := 0
	var last_rank := 0
	func _init(h: Hud) -> void:
		hud = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		offset_left = -440
		offset_right = -58
		offset_top = 44
		offset_bottom = 380
		hud.player.combat.combo_changed.connect(func(n: int) -> void:
			if n > 0:
				shown_hits = n
				punch = 1.0)
		Game.rank_up.connect(func(r: int) -> void:
			rank_punch = 1.0
			last_rank = r
			Sfx.play(&"rank", null, 0.0, 0.86 + 0.07 * r))
	func _process(d: float) -> void:
		var real := d / maxf(Engine.time_scale, 0.01)
		punch = maxf(0.0, punch - real * 6.5)
		rank_punch = maxf(0.0, rank_punch - real * 2.4)
		var on := hud.player.combat.combo_hits > 0 or Game.style > 0.05
		alpha = move_toward(alpha, 1.0 if on else 0.0, real * (9.0 if on else 2.2))
		queue_redraw()
	func _right(f: Font, y: float, t: String, s: int, c: Color, k := 1.0) -> float:
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		draw_set_transform(Vector2(size.x, y), 0.0, Vector2(k, k))
		draw_string_outline(f, Vector2(-w, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 8, Color(0, 0, 0, 0.45 * c.a))
		draw_string(f, Vector2(-w, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)
		draw_set_transform(Vector2.ZERO)
		return w * k
	func _draw() -> void:
		if alpha <= 0.0: return
		var k := hud.player.combat
		var im := UiKit.font("impact")
		if k.combo_hits > 0:
			var sc := 1.0 + 0.32 * punch * punch
			var w := _right(im, 92, "HITS", 40, Color(UiKit.CRIMSON_HOT, alpha))
			draw_set_transform(Vector2(size.x - w - 14.0, 92), -0.03, Vector2(sc, sc))
			var t := str(shown_hits)
			var tw := im.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 112).x
			draw_string_outline(im, Vector2(-tw, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 112, 10, Color(0, 0, 0, 0.45 * alpha))
			draw_string(im, Vector2(-tw, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 112, Color(UiKit.IVORY.lerp(Color.WHITE, punch), alpha))
			draw_set_transform(Vector2.ZERO)
			var f := clampf(k.combo_timer / Combat.COMBO_WINDOW, 0.0, 1.0)
			draw_rect(Rect2(size.x - 230, 112, 230, 4), Color(1, 1, 1, 0.14 * alpha))
			draw_rect(Rect2(size.x - 230 * f, 112, 230 * f, 4), Color(UiKit.CRIMSON_HOT, alpha))
		var r := int(Game.style)
		if r <= 0: return
		var c := Color(Game.RANK_COLORS[r], alpha)
		var p := rank_punch * rank_punch
		var w2 := _right(UiKit.font("title900"), 222, Game.RANKS[r], 100, c.lerp(Color(1, 1, 1, alpha), p), 1.0 + 0.7 * p)
		_right(UiKit.font("caps"), 256, String(Game.RANK_WORDS[r]).to_upper(), 23, Color(UiKit.TEXT, alpha))
		var q := 1.0 if r >= 7 else fposmod(Game.style, 1.0)
		draw_rect(Rect2(size.x - 170, 268, 170, 3), Color(1, 1, 1, 0.14 * alpha))
		draw_rect(Rect2(size.x - 170 * q, 268, 170 * q, 3), c)
		if p > 0.02: draw_line(Vector2(size.x - w2 - 120.0 * p, 188), Vector2(size.x + 40.0, 176), Color(c, p), 3.0 * p, true)

# =====================================================================================
class WeaponPanel extends Control:
	var hud: Hud
	var tex := {}
	var pop := 0.0
	func _init(h: Hud) -> void:
		hud = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		offset_left = 58
		offset_right = 460
		offset_top = -172
		offset_bottom = -44
		for w: WeaponData in hud.player.weapons.values():
			var p := "res://assets/ui/weapons/%s.png" % w.mesh_name
			if ResourceLoader.exists(p): tex[w.id] = load(p)
		hud.player.equipment_changed.connect(func() -> void: pop = 1.0)
	func _process(d: float) -> void:
		pop = maxf(0.0, pop - d * 2.5)
		queue_redraw()
	func _draw() -> void:
		var w := hud.player.weapon
		if tex.has(w.id):
			var t: Texture2D = tex[w.id]
			var h := 62.0
			draw_texture_rect(t, Rect2(-8 - 24.0 * pop, 0, h * t.get_width() / t.get_height(), h), false, Color(1, 1, 1, 0.92))
		draw_string(UiKit.font("title700"), Vector2(0, 88), w.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, UiKit.IVORY)
		draw_line(Vector2(0, 97), Vector2(170, 97), Color(UiKit.CRIMSON, 0.8), 1.5)
		draw_string(UiKit.font("caps"), Vector2(0, 118), hud.player.state_label(), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiKit.MUTED)

# =====================================================================================
## Janela do golpe iniciador depois da esquiva.
class StarterHint extends Control:
	var hud: Hud
	var a := 0.0
	func _init(h: Hud) -> void:
		hud = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		offset_top = 96
	func _process(d: float) -> void:
		a = move_toward(a, 1.0 if hud.player.dash_window > 0.0 else 0.0, d * 12.0)
		queue_redraw()
	func _draw() -> void:
		if a <= 0.0: return
		var from := Settings.key_label(&"dash")
		var to := Settings.key_label(&"attack")
		var wf := UiKit.key_width(from, 23, 32.0)
		var wt := UiKit.key_width(to, 23, 32.0)
		UiKit.draw_key(self, Rect2(-20.0 - wf, -26, wf, 32), from, 23, a)
		UiKit.draw_key(self, Rect2(20.0, -26, wt, 32), to, 23, a)
		draw_polyline(PackedVector2Array([Vector2(2, -16), Vector2(9, -10), Vector2(2, -4)]), Color(UiKit.MOON, a), 2.2, true)
		draw_line(Vector2(-9, -10), Vector2(8, -10), Color(UiKit.MOON, a), 2.2, true)
		var k := hud.player.dash_window / hud.player.dash_attack_window_time
		draw_rect(Rect2(-60, 12, 120, 3), Color(1, 1, 1, 0.14 * a))
		draw_rect(Rect2(-60 * k, 12, 120 * k, 3), Color(UiKit.MOON, a))

# =====================================================================================
class Training extends Control:
	const KEYS := {&"move": [&"move_forward"], &"combo": [&"attack"], &"dash": [&"dash"], &"starter": [&"dash", &"attack"], &"shoot": [&"shoot"], &"launch": [&"skill_1"], &"juggle": [&"attack", &"shoot"], &"wave": [&"skill_q"], &"double": [&"jump", &"jump"], &"wall": [&"jump"], &"kill": [], &"rank": []}
	const SHOW := 4
	var rows: Array[Dictionary] = []          ## {id, text, k (0..1 concluida), y}
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		position = Vector2(58, 48)
		Game.task_done.connect(_on_done)
		Game.state_changed.connect(func(s: int) -> void:
			if s == Game.State.PLAYING and Game.done.is_empty(): _fill(true))
		_fill(true)
	func _fill(reset := false) -> void:
		if reset: rows.clear()
		for t: Array in Game.TASKS:
			if rows.size() >= SHOW: break
			if Game.done.has(t[0]) or rows.any(func(r: Dictionary) -> bool: return r.id == t[0]): continue
			rows.append({"id": t[0], "text": t[1], "k": 0.0, "y": float(rows.size()) + 0.6, "a": 0.0})
	func _on_done(id: StringName) -> void:
		for r in rows:
			if r.id == id:
				r.k = 0.001
				Sfx.play(&"task")
				return
	func _process(d: float) -> void:
		visible = Settings.get_value("game/training")
		if not visible: return
		var i := 0
		while i < rows.size():
			var r := rows[i]
			if r.k > 0.0: r.k += d
			r.y = lerpf(r.y, i, 1.0 - exp(-10.0 * d))
			r.a = move_toward(r.a, 1.0 if r.k < 1.3 else 0.0, d * 4.0)
			if r.k > 1.3 and r.a <= 0.0:
				rows.remove_at(i)
				_fill()
				continue
			i += 1
		queue_redraw()
	func _draw() -> void:
		var n := Game.done.size()
		var total := Game.TASKS.size()
		var caps := UiKit.font("caps")
		var f := UiKit.font("body")
		var b := UiKit.font("bold")
		if rows.is_empty(): return
		draw_string_outline(caps, Vector2(0, 20), "TREINO", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 6, Color(0, 0, 0, 0.4))
		draw_string(caps, Vector2(0, 20), "TREINO", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UiKit.CRIMSON_HOT)
		draw_string(b, Vector2(104, 20), "%d/%d" % [n, total], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UiKit.MUTED)
		draw_line(Vector2(0, 31), Vector2(250, 31), Color(1, 1, 1, 0.14), 1.0)
		draw_line(Vector2(0, 31), Vector2(250.0 * n / total, 31), UiKit.CRIMSON, 2.0)
		for r in rows:
			var y := 62.0 + float(r.y) * 34.0
			var done: bool = r.k > 0.0
			var c := Color(Color("7dffc0") if done else UiKit.TEXT, r.a)
			var p := Vector2(8, y - 8)
			var dm := PackedVector2Array([p + Vector2(0, -6), p + Vector2(6, 0), p + Vector2(0, 6), p + Vector2(-6, 0), p + Vector2(0, -6)])
			if done: draw_colored_polygon(dm.slice(0, 4), c)
			else: draw_polyline(dm, Color(UiKit.MUTED, r.a), 1.4, true)
			draw_string_outline(f, Vector2(26, y), r.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, 6, Color(0, 0, 0, 0.45 * r.a))
			draw_string(f, Vector2(26, y), r.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, c)
			var x := 26.0 + f.get_string_size(r.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 12.0
			for a: StringName in KEYS[r.id]:
				var t := Settings.key_label(a)
				var w := UiKit.key_width(t, 19)
				UiKit.draw_key(self, Rect2(x, y - 21, w, 26), t, 19, r.a)
				x += w + 6.0
			if done:
				var k := clampf(r.k / 0.25, 0.0, 1.0)
				draw_line(Vector2(22, y - 8), Vector2(22 + (x - 30) * k, y - 8), Color(c, 0.8 * r.a), 1.6)
