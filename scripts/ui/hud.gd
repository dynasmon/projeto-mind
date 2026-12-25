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
	var bar := UiKit.hbox(8)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_bottom = -22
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
		_fx_mat.set_shader_parameter("hit_color", Color("7aa2ff") if i.kind == &"starter" else Color("ff2f42"))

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
	## Lamina fina: larga perto do meio, em ponta nas duas extremidades.
	func _blade(d: Vector2, from: float, to: float, w: float) -> PackedVector2Array:
		var n := d.orthogonal() * w
		return PackedVector2Array([d * from, d * lerpf(from, to, 0.32) + n, d * to, d * lerpf(from, to, 0.32) - n])
	func _draw() -> void:
		var aim := hud.player.combat.aiming()
		var c := Color(UiKit.IVORY, 0.96 if aim else 0.70).lerp(UiKit.CRIMSON_HOT, hit)
		for s in 2:
			var col := Color(0, 0, 0, 0.5) if s == 0 else c
			var e := 1.4 if s == 0 else 0.0
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: draw_colored_polygon(_blade(d, gap - e, gap + (15.0 if d == Vector2.DOWN else 11.0) + e, 1.9 + e), col)
			draw_colored_polygon(UiKit.lozenge(Vector2.ZERO, 1.9 + e, 2.6 + e), col)
		var m := maxf(hit, kill)
		if m > 0.0:
			var r := lerpf(12.0, 21.0, 1.0 - m) + 5.0 * kill
			var mc := Color(UiKit.CRIMSON_HOT if kill > 0.0 else Color("fff6e4"), m)
			for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: draw_colored_polygon(_blade(d.normalized(), r * 0.8, r * 1.55, 2.4), mc)

# =====================================================================================
## Janela ogival: o vidro se enche de sangue enquanto a habilidade recarrega.
class SkillSlot extends Control:
	const HALF := 36.0                         ## meia largura do vidro
	const SILL := 48.0                         ## da origem do desenho ate' o peitoril
	const TOP := 14.0                          ## onde o arco comeca, acima da origem
	const MID := 108.0                         ## origem do desenho dentro do controle
	const RADIUS := 0.92 * HALF * 2.0
	static var _shape := PackedVector2Array()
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
		custom_minimum_size = Vector2(104, 194)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _shape.is_empty(): _shape = lancet()
	## Arco ogival em volta da origem: base embaixo, ponta no alto.
	static func lancet() -> PackedVector2Array:
		var h := HALF
		var top := TOP
		var radius := RADIUS
		var c := radius - h
		var th := acos(c / radius)
		var o := PackedVector2Array([Vector2(h, SILL)])
		for i in 13: o.append(Vector2(-c + radius * cos(th * i / 12.0), -top - radius * sin(th * i / 12.0)))
		for i in 12: o.append(Vector2(c - radius * cos(th * (11 - i) / 12.0), -top - radius * sin(th * (11 - i) / 12.0)))
		o.append(Vector2(-h, SILL))
		return o
	## Parte da janela abaixo da linha y.
	static func below(p: PackedVector2Array, y: float) -> PackedVector2Array:
		var o := PackedVector2Array()
		for i in p.size():
			var a := p[i]
			var b := p[(i + 1) % p.size()]
			if a.y >= y: o.append(a)
			if (a.y >= y) != (b.y >= y): o.append(a.lerp(b, (y - a.y) / (b.y - a.y)))
		return o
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
		flash = maxf(0.0, flash - d * 2.2)
		denied = maxf(0.0, denied - d * 4.0)
		queue_redraw()
	func _glass(p: PackedVector2Array, up: Color, low: Color) -> void:
		if p.size() < 3: return
		var c := PackedColorArray()
		for v in p: c.append(up.lerp(low, clampf((v.y + 82.0) / 130.0, 0.0, 1.0)))
		draw_polygon(p, c)
	func _draw() -> void:
		var o := Vector2(52.0 + sin(denied * 30.0) * 4.0 * denied, MID)
		draw_set_transform(o)
		var off: bool = id == &"s3" and not hud.player.pistols_equipped
		var r := remaining()
		var hot: bool = id == &"dash" and hud.player.dash_window > 0.0
		var ready := r <= 0.0 and not off
		_glass(_shape, Color(0.030, 0.020, 0.026, 0.90), Color(0.060, 0.022, 0.032, 0.90))
		var full := 0.0 if off else 1.0 - clampf(r / total(), 0.0, 1.0)
		var blood := UiKit.MOON.darkened(0.35) if hot else UiKit.CRIMSON
		if full > 0.0:
			var y := lerpf(SILL, -80.0, full)
			_glass(below(_shape, y), Color(blood, 0.16 if ready else 0.42), Color(blood, 0.78 if ready else 0.62))
			if not ready and y > -70.0:
				var w := HALF if y > -TOP else sqrt(maxf(0.0, RADIUS * RADIUS - pow(-TOP - y, 2.0))) - (RADIUS - HALF)
				draw_line(Vector2(-w, y), Vector2(w, y), Color(UiKit.CRIMSON_HOT, 0.9), 1.6)
		var ic := UiKit.IVORY if ready else Color(UiKit.MUTED, 0.30 if off else 0.50)
		if hot: ic = UiKit.MOON.lightened(0.3)
		draw_texture_rect(tex, Rect2(-27, -39, 54, 54), false, ic)
		if flash > 0.0: _glass(_shape, Color(1.0, 0.85, 0.75, 0.35 * flash), Color(1.0, 0.45, 0.40, 0.60 * flash))
		if r > 0.0 and id != &"dash":
			var t := ("%.1f" % r) if r < 10.0 else str(int(r))
			draw_string_outline(UiKit.font("impact"), Vector2(-HALF, 1), t, HORIZONTAL_ALIGNMENT_CENTER, HALF * 2.0, 36, 7, Color(0, 0, 0, 0.6))
			draw_string(UiKit.font("impact"), Vector2(-HALF, 1), t, HORIZONTAL_ALIGNMENT_CENTER, HALF * 2.0, 36, UiKit.IVORY)
		var iron := Color.WHITE if ready else Color(0.72, 0.70, 0.72, 0.62 if off else 1.0)
		if hot: iron = Color(0.85, 0.95, 1.25)
		if denied > 0.0: iron = iron.lerp(Color(1.6, 0.45, 0.45), denied)
		draw_texture_rect(UiKit.art("slot"), Rect2(-52, -MID, 104, 172), false, iron)
		var key := Settings.key_label(action)
		var w := UiKit.key_width(key, 19, 28.0)
		UiKit.draw_key(self, Rect2(-w * 0.5, SILL + 10.0, w, 27), key, 19, 1.0 if ready else 0.75)

# =====================================================================================
## Rosacea do estilo: cada petala acesa e' um doze avos da classificacao. Embaixo, o contador de HITS.
class StylePanel extends Control:
	const C := Vector2(160, 142)
	## O som de cada classificacao sobe sem sair do tom da musica: acordes de sol, do e fa menor.
	const TUNE := [1.0, 0.7492, 0.7492, 1.0, 1.0, 1.3348, 1.4983, 1.4983]
	var hud: Hud
	var punch := 0.0
	var rank_punch := 0.0
	var alpha := 0.0
	var shown_hits := 0
	var last_rank := 0
	var _rose: UiKit.Rosace
	var _lit := 0.0
	func _init(h: Hud) -> void:
		hud = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		offset_left = -346
		offset_right = -26
		offset_top = 10
		offset_bottom = 460
		_rose = UiKit.Rosace.new(250.0)
		_rose.position = C - Vector2(125, 125)
		_rose.pivot_offset = Vector2(125, 125)
		_rose.show_behind_parent = true
		_rose.put(&"heart", 0.0)
		_rose.put(&"ghost", 0.07)
		_rose.put(&"tinted", 0.72)
		add_child(_rose)
		modulate.a = 0.0
		hud.player.combat.combo_changed.connect(func(n: int) -> void:
			if n > 0:
				shown_hits = n
				punch = 1.0)
		Game.rank_up.connect(func(r: int) -> void:
			rank_punch = 1.0
			last_rank = r
			Sfx.play(&"rank", null, 0.0, TUNE[r]))
	func _process(d: float) -> void:
		var real := d / maxf(Engine.time_scale, 0.01)
		punch = maxf(0.0, punch - real * 6.5)
		rank_punch = maxf(0.0, rank_punch - real * 2.4)
		var on := hud.player.combat.combo_hits > 0 or Game.style > 0.05
		alpha = move_toward(alpha, 1.0 if on else 0.0, real * (9.0 if on else 2.2))
		modulate.a = alpha
		visible = alpha > 0.0
		if not visible: return
		var r := int(Game.style)
		var q := 1.0 if r >= 7 else fposmod(Game.style, 1.0)
		_lit = lerpf(0.0 if q < _lit - 0.5 else _lit, q, 1.0 - exp(-12.0 * real))
		var p := rank_punch * rank_punch
		_rose.put(&"progress", _lit)
		_rose.put(&"tint", Game.RANK_COLORS[mini(r + 1, 7)])
		_rose.put(&"power", 1.0 + 1.6 * p + 0.45 * Sfx.pulse())
		_rose.scale = Vector2.ONE * (1.0 + 0.10 * p)
		queue_redraw()
	func _text(f: Font, at: Vector2, t: String, s: int, c: Color, k := 1.0, tilt := 0.0) -> void:
		draw_set_transform(at, tilt, Vector2(k, k))
		draw_string_outline(f, Vector2.ZERO, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, maxi(6, s / 9), Color(0.02, 0.008, 0.012, 0.72))
		draw_string(f, Vector2.ZERO, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)
		draw_set_transform(Vector2.ZERO)
	func _draw() -> void:
		var k := hud.player.combat
		var im := UiKit.font("impact")
		var r := int(Game.style)
		UiKit.draw_shade(self, Rect2(-80, 212, 480, 270))
		if r > 0:
			var c: Color = Game.RANK_COLORS[r]
			var p := rank_punch * rank_punch
			var black := UiKit.font("title900")
			var s: int = [126, 86, 64][maxi(0, r - 5)]
			var w := black.get_string_size(Game.RANKS[r], HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
			var z := 1.0 + 0.75 * p
			_text(black, C + Vector2(-w * 0.5, s * 0.325) * z, Game.RANKS[r], s, c.lerp(Color.WHITE, 0.15 + 0.85 * p), z)
			var word := UiKit.font("title700")
			var ww := word.get_string_size(Game.RANK_WORDS[r], HORIZONTAL_ALIGNMENT_LEFT, -1, 33).x
			_text(word, Vector2(C.x - ww * 0.5, 300), Game.RANK_WORDS[r], 33, c.lerp(UiKit.IVORY, 0.45))
		if k.combo_hits <= 0: return
		var t := str(shown_hits)
		var tw := im.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 98).x
		var hw := im.get_string_size("HITS", HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		var x := C.x - (tw + 12.0 + hw) * 0.5
		var sc := 1.0 + 0.30 * punch * punch
		_text(im, Vector2(x + tw * (1.0 - sc) * 0.5, 392.0 + 34.0 * (sc - 1.0)), t, 98, UiKit.IVORY.lerp(Color.WHITE, punch), sc, -0.03)
		_text(im, Vector2(x + tw + 12.0, 390), "HITS", 40, UiKit.CRIMSON_HOT)
		var f := clampf(k.combo_timer / Combat.COMBO_WINDOW, 0.0, 1.0)
		var m := Vector2(C.x, 420)
		for s: float in [-1.0, 1.0]:
			UiKit.draw_fade(self, m + Vector2(14.0 * s, 0), m + Vector2(140.0 * s, 0), Color(UiKit.GOLD, 0.45), 1.4)
			if f > 0.01: draw_colored_polygon(PackedVector2Array([m + Vector2(12.0 * s, -3.2), m + Vector2((12.0 + 118.0 * f) * s, 0), m + Vector2(12.0 * s, 3.2)]), UiKit.CRIMSON_HOT)
		draw_texture_rect(UiKit.art("gem_on"), Rect2(m - Vector2(20, 20), Vector2(40, 40)), false)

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
		offset_left = 30
		offset_right = 470
		offset_top = -178
		offset_bottom = -28
		for w: WeaponData in hud.player.weapons.values():
			var p := "res://assets/ui/weapons/%s.png" % w.mesh_name
			if ResourceLoader.exists(p): tex[w.id] = load(p)
		hud.player.equipment_changed.connect(func() -> void: pop = 1.0)
	func _process(d: float) -> void:
		pop = maxf(0.0, pop - d * 2.5)
		queue_redraw()
	func _draw() -> void:
		var w := hud.player.weapon
		draw_texture_rect(UiKit.art("plaque"), Rect2(0, 0, 110, 150), false)
		if tex.has(w.id):
			var t: Texture2D = tex[w.id]
			var h := 60.0
			draw_texture_rect(t, Rect2(86 - 24.0 * pop, 8, h * t.get_width() / t.get_height(), h), false, Color(1, 1, 1, 0.94))
		for o: Array in [["title700", 104, 31, w.display_name, UiKit.IVORY], ["caps", 130, 19, hud.player.state_label(), UiKit.GOLD]]:
			draw_string_outline(UiKit.font(o[0]), Vector2(90, o[1]), o[3], HORIZONTAL_ALIGNMENT_LEFT, -1, o[2], 6, Color(0, 0, 0, 0.5))
			draw_string(UiKit.font(o[0]), Vector2(90, o[1]), o[3], HORIZONTAL_ALIGNMENT_LEFT, -1, o[2], o[4])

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
		for s: float in [-1.0, 1.0]:
			UiKit.draw_fade(self, Vector2(0, 14), Vector2(74.0 * s, 14), Color(UiKit.GOLD, 0.5 * a), 1.3)
			draw_colored_polygon(PackedVector2Array([Vector2(0, 11.5), Vector2(66.0 * k * s + 0.1 * s, 14), Vector2(0, 16.5)]), Color(UiKit.MOON, a))

# =====================================================================================
class Training extends Control:
	const KEYS := {&"move": [&"move_forward"], &"combo": [&"attack"], &"dash": [&"dash"], &"starter": [&"dash", &"attack"], &"shoot": [&"shoot"], &"launch": [&"skill_1"], &"juggle": [&"attack", &"shoot"], &"wave": [&"skill_q"], &"double": [&"jump", &"jump"], &"wall": [&"jump"], &"kill": [], &"rank": []}
	const SHOW := 4
	var rows: Array[Dictionary] = []          ## {id, text, k (0..1 concluida), y}
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		position = Vector2(48, 40)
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
		var f := UiKit.font("body")
		if rows.is_empty(): return
		UiKit.draw_shade(self, Rect2(-210, -150, 820, 470))
		var head := UiKit.font("title700")
		draw_string_outline(head, Vector2(0, 26), "Treino", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 7, Color(0, 0, 0, 0.5))
		draw_string(head, Vector2(0, 26), "Treino", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, UiKit.IVORY)
		var hx := head.get_string_size("Treino", HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x + 16.0
		draw_string_outline(UiKit.font("impact"), Vector2(hx, 26), "%d/%d" % [n, total], HORIZONTAL_ALIGNMENT_LEFT, -1, 25, 6, Color(0, 0, 0, 0.5))
		draw_string(UiKit.font("impact"), Vector2(hx, 26), "%d/%d" % [n, total], HORIZONTAL_ALIGNMENT_LEFT, -1, 25, UiKit.GOLD)
		UiKit.draw_fade(self, Vector2(0, 42), Vector2(330, 42), Color(UiKit.GOLD, 0.55), 1.4)
		var px := 300.0 * n / total
		if n > 0: draw_colored_polygon(PackedVector2Array([Vector2(0, 40), Vector2(px, 41), Vector2(px, 43), Vector2(0, 44)]), UiKit.CRIMSON_HOT)
		draw_texture_rect(UiKit.art("gem_on"), Rect2(px - 13.0, 29, 26, 26), false)
		for r in rows:
			var y := 78.0 + float(r.y) * 36.0
			var done: bool = r.k > 0.0
			var c := Color(UiKit.MOSS if done else UiKit.TEXT, r.a)
			draw_texture_rect(UiKit.art("gem_on" if done else "gem_off"), Rect2(-3, y - 21, 26, 26), false, Color(1, 1, 1, r.a))
			draw_string_outline(f, Vector2(30, y), r.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(0, 0, 0, 0.5 * r.a))
			draw_string(f, Vector2(30, y), r.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, c)
			var x := 30.0 + f.get_string_size(r.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 12.0
			for a: StringName in KEYS[r.id]:
				var t := Settings.key_label(a)
				var w := UiKit.key_width(t, 19)
				UiKit.draw_key(self, Rect2(x, y - 21, w, 27), t, 19, r.a)
				x += w + 6.0
			if done:
				var k := clampf(r.k / 0.25, 0.0, 1.0)
				draw_line(Vector2(26, y - 8), Vector2(26 + (x - 34) * k, y - 8), Color(c, 0.8 * r.a), 1.6)
