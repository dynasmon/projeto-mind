class_name Hud
extends Control
## Interface de combate: mira, vida, habilidades, especial, contador de HITS, estilo, arma, hordas, treino e avisos.

const NAME_AIM := 22.0

var player: Player
var camera: CameraRig
var dummies: Array[Dummy] = []
var horde: Horde

var _fx: ColorRect
var _fx_mat: ShaderMaterial
var _hit := 0.0
var _speed := 0.0
var overlay: WorldOverlay
var _skills: Array[SkillSlot] = []
var _special: SpecialSlot
var _deck: Control                        ## paineis; recolhem-se durante os especiais
var aimed: Target                         ## inimigo sob a mira

func _init(p: Player, c: CameraRig, d: Array[Dummy], h: Horde) -> void:
	player = p
	camera = c
	dummies = d
	horde = h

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
	_deck = Control.new()
	UiKit.full(_deck)
	_deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_deck)
	_deck.add_child(Crosshair.new(self))
	var bar := UiKit.hbox(8)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_bottom = -22
	_deck.add_child(bar)
	for s: Array in [[&"s1", &"skill_1"], [&"s2", &"skill_2"], [&"s3", &"skill_3"], [&"sq", &"skill_q"], [&"dash", &"dash"]]:
		var slot := SkillSlot.new(self, s[0], s[1])
		_skills.append(slot)
		bar.add_child(slot)
	_special = SpecialSlot.new(self)
	_deck.add_child(_special)
	_deck.add_child(HurtVeil.new(self))
	_deck.add_child(StylePanel.new(self))
	_deck.add_child(WeaponPanel.new(self))
	_deck.add_child(StarterHint.new(self))
	_deck.add_child(Vitals.new(self))
	_deck.add_child(Training.new(self))
	_deck.add_child(HordePanel.new(self))
	_deck.add_child(BossBar.new(self))
	player.combat.hit_landed.connect(_on_hit)
	player.combat.skill_denied.connect(func(id: StringName) -> void:
		if id == &"sp": _special.deny()
		for s in _skills:
			if s.id == id: s.deny())
	player.dashed.connect(func() -> void: _speed = 1.0)

func _on_hit(i: Dictionary) -> void:
	overlay.add_number(i)
	if i.kind in [&"heavy", &"starter"]:
		_hit = 1.0
		_fx_mat.set_shader_parameter("hit_color", Color("7aa2ff") if i.kind == &"starter" else Color("ff2f42"))

func _process(delta: float) -> void:
	_deck.modulate.a = 1.0 - 0.92 * camera.cine
	aimed = player.combat.aim_ray(NAME_AIM, 0.6).target
	_hit = maxf(0.0, _hit - delta * 4.5)
	_speed = maxf(0.0, _speed - delta * 3.6)
	var light: bool = Settings.get_value("game/screen_fx")
	var on: bool = Game.noir > 0.0 or Game.shatter > 0.0 or ((_hit > 0.0 or _speed > 0.0) and light)
	_fx.visible = on
	if on:
		_fx_mat.set_shader_parameter("hit", _hit * _hit if light else 0.0)
		_fx_mat.set_shader_parameter("speed", _speed if light else 0.0)
		_fx_mat.set_shader_parameter("noir", Game.noir)
		_fx_mat.set_shader_parameter("shatter", Game.shatter if light else 0.0)
		_fx_mat.set_shader_parameter("keep", player.weapon.color if player.class_id == &"mago" else Color("ff1530"))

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
	var info := {}
	var flash := 0.0
	var denied := 0.0
	var was := 0.0
	func _init(h: Hud, i: StringName, a: StringName) -> void:
		hud = h
		id = i
		action = a
		refresh()
		h.player.equipment_changed.connect(refresh)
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
	## Icone, nome e recarga vem da classe e da arma em uso.
	func refresh() -> void:
		info = {"icon": "dash", "cooldown": hud.player.dash_cooldown_time, "ready": true} if id == &"dash" else hud.player.combat.kit.slot_info(id)
		tex = UiKit.icon(info.icon)
	func remaining() -> float:
		return hud.player.dash_cooldown if id == &"dash" else float(hud.player.combat.cooldowns[id])
	func total() -> float: return float(info.cooldown)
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
		var off: bool = not info.ready
		var r := remaining()
		var hot: bool = id == &"dash" and hud.player.dash_window > 0.0
		var ready := r <= 0.0 and not off
		_glass(_shape, Color(0.030, 0.020, 0.026, 0.90), Color(0.060, 0.022, 0.032, 0.90))
		var full := 0.0 if off else 1.0 - clampf(r / total(), 0.0, 1.0)
		var blood := UiKit.MOON.darkened(0.35) if hot else UiKit.glass_of(hud.player)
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
		for o: Array in [["title700", 104, 31, w.display_name, UiKit.IVORY], ["caps", 130, 19, "%s  ·  %s" % [String(Player.CLASSES[hud.player.class_id].name).to_upper(), hud.player.state_label()], UiKit.GOLD]]:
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
	const KEYS := {&"move": [&"move_forward"], &"combo": [&"attack"], &"dash": [&"dash"], &"starter": [&"dash", &"attack"], &"shoot": [&"shoot"], &"launch": [&"skill_1"], &"juggle": [&"attack", &"shoot"], &"wave": [&"skill_q"], &"double": [&"jump", &"jump"], &"wall": [&"jump"], &"kill": [], &"rank": [], &"special": [&"special"],
		&"m_combo": [&"attack"], &"m_starter": [&"dash", &"attack"], &"m_shoot": [&"shoot"], &"m_area": [], &"m_focus": [&"weapon_next"]}
	const SHOW := 4
	var rows: Array[Dictionary] = []          ## {id, text, k (0..1 concluida), y}
	var hud: Hud
	var _class := &""
	func _init(h: Hud) -> void:
		hud = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		position = Vector2(48, 40)
		Game.task_done.connect(_on_done)
		Game.state_changed.connect(func(s: int) -> void:
			if s == Game.State.PLAYING and Game.done.is_empty(): _fill(true))
		hud.player.equipment_changed.connect(func() -> void:        # cada classe tem as suas licoes
			if hud.player.class_id != _class: _fill(true))
		_fill(true)
	func _fill(reset := false) -> void:
		if reset: rows.clear()
		_class = hud.player.class_id
		for t: Array in Game.tasks():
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
		visible = Settings.get_value("game/training") and Game.mode == Game.Mode.TRAINING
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
		var n := Game.tasks_done()
		var total := Game.tasks().size()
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

# =====================================================================================
## Vida do jogador: frasco de ferro no alto, a' esquerda. O rastro claro mostra o que acabou de ser perdido.
class Vitals extends Control:
	const W := 420.0
	var hud: Hud
	var chip := 1.0
	var hit := 0.0
	var glow := 0.0
	var _rail: UiKit.Frame
	func _init(h: Hud) -> void:
		hud = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		position = Vector2(48, 40)
		_rail = UiKit.Frame.new("bar", 34.0, 0.0, 0.0)
		_rail.fill = Color(0, 0, 0, 0)
		_rail.fill_low = _rail.fill
		hud.player.hurt.connect(func(_i: Dictionary) -> void: hit = 1.0)
		hud.player.healed.connect(func(_v: float) -> void: glow = 1.0)
	func _process(d: float) -> void:
		visible = Game.mode == Game.Mode.HORDE
		if not visible: return
		var k := hud.player.hp / hud.player.max_hp
		chip = maxf(k, lerpf(chip, k, 1.0 - exp(-3.2 * d))) if hit < 0.7 else maxf(chip, k)
		hit = maxf(0.0, hit - d * 2.4)
		glow = maxf(0.0, glow - d * 2.0)
		queue_redraw()
	func _draw() -> void:
		var p := hud.player
		var k := clampf(p.hp / p.max_hp, 0.0, 1.0)
		var low := k < 0.30 and p.alive
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.009)
		UiKit.draw_shade(self, Rect2(-170, -120, 760, 300))
		var shake := Vector2(sin(hit * 40.0) * 5.0 * hit, 0)
		draw_set_transform(shake)
		var c: Dictionary = Player.CLASSES[p.class_id]
		draw_texture_rect(UiKit.art("medal"), Rect2(-22, -30, 116, 116), false)
		draw_circle(Vector2(36, 28), 34.0, Color(0.05, 0.018, 0.026, 0.95))
		draw_texture_rect(UiKit.icon("classe_" + String(p.class_id)), Rect2(9, 1, 54, 54), false, UiKit.IVORY.lerp(UiKit.CRIMSON_HOT, hit))
		var r := Rect2(104, 32, W, 20)
		var f := UiKit.font("title700")
		draw_string_outline(f, Vector2(106, 22), c.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 31, 7, Color(0, 0, 0, 0.5))
		draw_string(f, Vector2(106, 22), c.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 31, UiKit.IVORY)
		draw_rect(r.grow(2.0), Color(0.03, 0.012, 0.018, 0.88))
		draw_rect(Rect2(r.position, Vector2(W * chip, r.size.y)), Color(1.0, 0.80, 0.55, 0.85))
		var live := Rect2(r.position, Vector2(W * k, r.size.y))
		var up := UiKit.CRIMSON_HOT.lerp(Color.WHITE, maxf(hit * 0.7, glow * 0.35)).lerp(Color("ff6a5a"), beat * 0.5 if low else 0.0)
		var down := UiKit.CRIMSON.darkened(0.30).lerp(Color.WHITE, hit * 0.5)
		if k > 0.0: draw_polygon(PackedVector2Array([live.position, Vector2(live.end.x, live.position.y), live.end, Vector2(live.position.x, live.end.y)]), PackedColorArray([up, up, down, down]))
		draw_rect(Rect2(live.position + Vector2(0, 3), Vector2(live.size.x, 2.5)), Color(1, 1, 1, 0.22))
		_rail.scale = 1.45
		draw_style_box(_rail, r.grow_individual(35.0, 11.5, 35.0, 11.5))
		var t := "%d / %d" % [ceili(p.hp), p.max_hp]
		var im := UiKit.font("impact")
		draw_string_outline(im, Vector2(104 + W + 44, 50), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, Color(0, 0, 0, 0.6))
		draw_string(im, Vector2(104 + W + 44, 50), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiKit.CRIMSON_HOT if low else UiKit.IVORY)
		draw_set_transform(Vector2.ZERO)

# =====================================================================================
## Especial: a janela maior, a' esquerda das habilidades, enche com os pontos de combo.
class SpecialSlot extends Control:
	const K := 1.34                            ## tamanho em relacao a's outras janelas
	var hud: Hud
	var shown := 0.0
	var ready_k := 0.0
	var denied := 0.0
	var pop := 0.0
	var tex: Texture2D
	func _init(h: Hud) -> void:
		hud = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		offset_left = -272 - 150
		offset_right = -272
		offset_top = -286
		offset_bottom = -22
		if SkillSlot._shape.is_empty(): SkillSlot._shape = SkillSlot.lancet()
		hud.player.equipment_changed.connect(refresh)
		hud.player.combat.special_ready.connect(func() -> void: pop = 1.0)
		refresh()
	func refresh() -> void: tex = UiKit.icon(hud.player.combat.kit.special_info().icon)
	func deny() -> void: denied = 1.0
	func _process(d: float) -> void:
		var k := hud.player.combat
		shown = lerpf(shown, k.special / Combat.SPECIAL_COST, 1.0 - exp(-10.0 * d))
		ready_k = move_toward(ready_k, 1.0 if k.special_full() else 0.0, d * 4.0)
		denied = maxf(0.0, denied - d * 4.0)
		pop = maxf(0.0, pop - d * 1.6)
		queue_redraw()
	func _draw() -> void:
		var o := Vector2(75.0 + sin(denied * 30.0) * 5.0 * denied, 150.0)
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0065)
		var c := UiKit.glass_of(hud.player).lerp(Color.WHITE, 0.12)
		if ready_k > 0.0:                      # halo quando esta' cheio
			for i in 3: draw_circle(o + Vector2(0, -12), (74.0 + 16.0 * i + 8.0 * beat) * (1.0 + 0.5 * pop), Color(c, (0.10 - 0.028 * i) * ready_k))
		draw_set_transform(o, 0.0, Vector2.ONE * K * (1.0 + 0.10 * pop + 0.02 * beat * ready_k))
		var sh := SkillSlot._shape
		_glass(sh, Color(0.030, 0.020, 0.026, 0.92), Color(0.060, 0.022, 0.032, 0.92))
		if shown > 0.005:
			var y := lerpf(SkillSlot.SILL, -80.0, shown) + (1.0 - ready_k) * sin(Time.get_ticks_msec() * 0.004) * 1.2
			_glass(SkillSlot.below(sh, y), Color(c, lerpf(0.50, 0.75 + 0.25 * beat, ready_k)), Color(c.darkened(0.35), 0.90))
			if ready_k < 1.0 and y > -70.0:
				var w := SkillSlot.HALF if y > -SkillSlot.TOP else sqrt(maxf(0.0, SkillSlot.RADIUS * SkillSlot.RADIUS - pow(-SkillSlot.TOP - y, 2.0))) - (SkillSlot.RADIUS - SkillSlot.HALF)
				draw_line(Vector2(-w, y), Vector2(w, y), Color(c.lerp(Color.WHITE, 0.4), 0.9), 1.6)
		draw_texture_rect(tex, Rect2(-28, -44, 56, 56), false, Color(UiKit.MUTED, 0.55).lerp(Color("fff4e2"), maxf(ready_k, shown * 0.45)))
		var iron := Color(0.78, 0.76, 0.78).lerp(Color(1.35, 1.2, 1.05), ready_k * (0.6 + 0.4 * beat)).lerp(Color(1.6, 0.45, 0.45), denied)
		draw_texture_rect(UiKit.art("slot"), Rect2(-52, -SkillSlot.MID, 104, 172), false, iron)
		var f := UiKit.font("impact")
		var t := str(int(hud.player.combat.special))
		if ready_k < 0.5:
			draw_string_outline(f, Vector2(-36, 38), t, HORIZONTAL_ALIGNMENT_CENTER, 72, 23, 6, Color(0, 0, 0, 0.65))
			draw_string(f, Vector2(-36, 38), t, HORIZONTAL_ALIGNMENT_CENTER, 72, 23, UiKit.IVORY)
		draw_set_transform(o)
		var key := Settings.key_label(&"special")
		var w2 := UiKit.key_width(key, 21, 32.0)
		UiKit.draw_key(self, Rect2(-w2 * 0.5, SkillSlot.SILL * K + 14.0, w2, 31), key, 21, 0.75 + 0.25 * ready_k)
	func _glass(p: PackedVector2Array, up: Color, low: Color) -> void:
		if p.size() < 3: return
		var c := PackedColorArray()
		for v in p: c.append(up.lerp(low, clampf((v.y + 82.0) / 130.0, 0.0, 1.0)))
		draw_polygon(p, c)

# =====================================================================================
## Veu de sangue nas bordas: pisca ao apanhar e pulsa com pouca vida.
class HurtVeil extends TextureRect:
	var hud: Hud
	var hit := 0.0
	func _init(h: Hud) -> void:
		hud = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.52, 0.80, 1.0])
		g.colors = PackedColorArray([Color(0.5, 0, 0.02, 0.0), Color(0.5, 0, 0.02, 0.0), Color(0.45, 0.0, 0.02, 0.45), Color(0.22, 0.0, 0.01, 0.92)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 256
		t.height = 256
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.08, 1.08)
		texture = t
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_SCALE
	func _ready() -> void:
		UiKit.full(self)
		modulate.a = 0.0
		hud.player.hurt.connect(func(i: Dictionary) -> void: hit = 1.0 if i.kind == &"heavy" else maxf(hit, 0.62))
	func _process(d: float) -> void:
		hit = maxf(0.0, hit - d * 1.9)
		var k := hud.player.hp / hud.player.max_hp
		var low := smoothstep(0.35, 0.10, k) * (0.42 + 0.16 * sin(Time.get_ticks_msec() * 0.0075)) if Game.mode == Game.Mode.HORDE else 0.0
		modulate.a = maxf(hit * hit * 0.85, low) if hud.player.alive else 0.85
		visible = modulate.a > 0.004

# =====================================================================================
## Hordas: numero da onda, quantos faltam e os anuncios no alto da tela.
class HordePanel extends Control:
	const ROMAN := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
	var hud: Hud
	var wait := 0.0
	var title := ""
	var sub := ""
	var show_t := 0.0
	var life := 3.0
	var pop := 0.0
	var _said := -1
	func _init(h: Hud) -> void:
		hud = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		UiKit.full(self)
		var h := hud.horde
		h.breath.connect(func(s: float) -> void:
			wait = s
			if h.wave == 0: show_t = 0.0)          # partida nova: o anuncio da anterior nao fica
		h.wave_started.connect(func(n: int, total: int) -> void:
			wait = 0.0
			_say("Última horda" if n == total else "Horda %s" % ROMAN[n], "O senhor da guerra atravessa o portão" if n == total else "Os portões se abrem"))
		h.wave_cleared.connect(func(n: int, total: int) -> void:
			if n < total: _say("Horda vencida", "Respire: a próxima vem aí"))
		h.victory.connect(func() -> void: _say("Portões selados", "A praça é sua", 4.0))
		h.defeat.connect(func() -> void: _say("Você caiu", "", 4.0))
		h.count_changed.connect(func(_n: int) -> void: pop = 1.0)
	func _say(t: String, s: String, time := 2.8) -> void:
		title = t
		sub = s
		life = time
		show_t = 0.001
	func _process(d: float) -> void:
		visible = Game.mode == Game.Mode.HORDE
		if not visible: return
		wait = maxf(0.0, wait - d)
		pop = maxf(0.0, pop - d * 5.0)
		if show_t > 0.0:
			show_t += d
			if show_t > life: show_t = 0.0
		var n := ceili(wait)
		if hud.horde.phase == Horde.Phase.BREATH and n <= 3 and n > 0 and n != _said:
			_said = n
			Sfx.play(&"count")
		if n == 0: _said = -1
		queue_redraw()
	func _draw() -> void:
		var h := hud.horde
		var f := UiKit.font("title700")
		var im := UiKit.font("impact")
		var y := 150.0
		var col: Color = h.rank.color
		# linha fixa sob a vida: onda e inimigos restantes
		var a := "Horda %d de %d" % [maxi(h.wave, 1), int(h.rank.waves)]
		draw_string_outline(f, Vector2(152, y), a, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 7, Color(0, 0, 0, 0.5))
		draw_string(f, Vector2(152, y), a, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UiKit.IVORY)
		var x := 152.0 + f.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 18.0
		if h.phase == Horde.Phase.FIGHT:
			var n := h.left()
			var t := "%d %s" % [n, "inimigo" if n == 1 else "inimigos"]
			draw_colored_polygon(UiKit.lozenge(Vector2(x, y - 9), 5.0 + 2.0 * pop, 8.0 + 3.0 * pop), UiKit.CRIMSON_HOT)
			draw_string_outline(UiKit.font("bold"), Vector2(x + 16, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, 6, Color(0, 0, 0, 0.5))
			draw_string(UiKit.font("bold"), Vector2(x + 16, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, UiKit.GOLD)
		elif h.phase == Horde.Phase.BREATH:
			var t := "próxima em %d" % ceili(wait)
			draw_string_outline(UiKit.font("bold"), Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, 6, Color(0, 0, 0, 0.5))
			draw_string(UiKit.font("bold"), Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, UiKit.GOLD)
		if h.phase == Horde.Phase.BREATH and wait > 0.0 and wait <= 3.0:
			var s := str(ceili(wait))
			var k := 1.0 - fposmod(wait, 1.0)
			var z := 1.0 + 0.6 * pow(1.0 - minf(k * 3.0, 1.0), 2.0)
			var al := 1.0 - smoothstep(0.7, 1.0, k)
			var w := im.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 150).x
			draw_set_transform(Vector2(size.x * 0.5, size.y * 0.36), 0.0, Vector2(z, z))
			draw_string_outline(im, Vector2(-w * 0.5, 50), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 150, 16, Color(0.03, 0.01, 0.02, 0.7 * al))
			draw_string(im, Vector2(-w * 0.5, 50), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 150, Color(UiKit.IVORY, al))
			draw_set_transform(Vector2.ZERO)
		if show_t <= 0.0: return
		var al := minf(show_t / 0.25, 1.0) * (1.0 - smoothstep(life - 0.6, life, show_t))
		var logo := UiKit.font("logo")
		var z := 1.0 + 0.18 * pow(1.0 - minf(show_t / 0.35, 1.0), 3.0)
		var c := Vector2(size.x * 0.5, 232)
		UiKit.draw_shade(self, Rect2(c.x - 620, c.y - 190, 1240, 340), al)
		var w := logo.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 112).x
		draw_set_transform(c, 0.0, Vector2(z, z))
		draw_string_outline(logo, Vector2(-w * 0.5, 0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 112, 26, Color(col, 0.16 * al))
		draw_string_outline(logo, Vector2(-w * 0.5, 0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 112, 10, Color(0.02, 0.008, 0.012, 0.85 * al))
		draw_string(logo, Vector2(-w * 0.5, 0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 112, Color(UiKit.IVORY, al))
		draw_set_transform(Vector2.ZERO)
		var grow := minf(show_t / 0.5, 1.0)
		for s: float in [-1.0, 1.0]: UiKit.draw_fade(self, c + Vector2(26 * s, 34), c + Vector2(380.0 * grow * s, 34), Color(UiKit.GOLD, 0.8 * al), 1.8)
		draw_texture_rect(UiKit.art("gem_on"), Rect2(c + Vector2(-20, 14), Vector2(40, 40)), false, Color(1, 1, 1, al))
		if sub == "": return
		var sw := UiKit.font("title500").get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		draw_string_outline(UiKit.font("title500"), c + Vector2(-sw * 0.5, 84), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 7, Color(0, 0, 0, 0.6 * al))
		draw_string(UiKit.font("title500"), c + Vector2(-sw * 0.5, 84), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(UiKit.GOLD, al))

# =====================================================================================
class BossBar extends Control:
	const W := 760.0
	var hud: Hud
	var chip := 1.0
	var a := 0.0
	var boss: Enemy
	var _rail: UiKit.Frame
	func _init(h: Hud) -> void:
		hud = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		offset_top = 28
		_rail = UiKit.Frame.new("bar", 34.0, 0.0, 0.0)
		_rail.fill = Color(0, 0, 0, 0)
		_rail.fill_low = _rail.fill
		_rail.scale = 1.35
		hud.horde.boss_arrived.connect(func(e: Enemy) -> void:
			boss = e
			chip = 1.0)
	func _process(d: float) -> void:
		var on := boss != null and is_instance_valid(boss) and boss.visible and Game.mode == Game.Mode.HORDE
		a = move_toward(a, 1.0 if on else 0.0, d * 1.6)
		visible = a > 0.0
		if on: chip = maxf(float(boss.hp) / boss.max_hp, lerpf(chip, float(boss.hp) / boss.max_hp, 1.0 - exp(-2.6 * d)))
		if visible: queue_redraw()
	func _draw() -> void:
		if boss == null: return
		var k := clampf(float(boss.hp) / boss.max_hp, 0.0, 1.0)
		var f := UiKit.font("title900")
		var t := boss.data.title()
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
		var x0 := maxf(-w * 0.5, 740.0 - get_viewport_rect().size.x * 0.5)     # em tela estreita, foge dos numeros da vida
		UiKit.draw_shade(self, Rect2(x0 - w * 0.45, 0, w * 1.9, 104), a)        # o vitral vermelho fica bem atras do nome
		draw_string_outline(f, Vector2(x0, 63), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, 9, Color(0.02, 0.0, 0.01, 0.75 * a))
		draw_string(f, Vector2(x0, 63), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(Enemy.THREAT[3], a))
		var r := Rect2(-W * 0.5, 6, W, 17)
		draw_rect(r.grow(2.0), Color(0.03, 0.012, 0.018, 0.9 * a))
		draw_rect(Rect2(r.position, Vector2(W * chip, r.size.y)), Color(1.0, 0.8, 0.55, 0.85 * a))
		var up := Color("ff4a3a") if boss.angry else UiKit.CRIMSON_HOT
		if k > 0.0: draw_polygon(PackedVector2Array([r.position, r.position + Vector2(W * k, 0), r.position + Vector2(W * k, r.size.y), r.position + Vector2(0, r.size.y)]), PackedColorArray([Color(up, a), Color(up, a), Color(UiKit.CRIMSON.darkened(0.4), a), Color(UiKit.CRIMSON.darkened(0.4), a)]))
		var x := r.position.x + W * boss.data.enrage_at        # onde ele entra em furia
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(UiKit.GOLD, 0.8 * a), 2.0)
		_rail.tint = Color(1, 1, 1, a)
		draw_style_box(_rail, r.grow_individual(32.0, 10.5, 32.0, 10.5))
