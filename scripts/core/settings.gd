extends Node
## Autoload "Settings": opcoes do jogador, gravadas em user://settings.cfg,
## deteccao automatica de qualidade e resolucao dinamica.

signal changed(key: StringName)

const PATH := "user://settings.cfg"
const QUALITY_NAMES := ["Baixa", "Média", "Alta", "Ultra"]
const DEFAULTS := {
	"video/quality": -1,                  ## -1 = automatica
	"video/auto_level": -1,               ## nivel medido na primeira execucao
	"video/auto_adapter": "",             ## placa em que foi medido (trocou de placa: mede de novo)
	"video/render_scale": 1.0,
	"video/dynamic_resolution": true,
	"video/fullscreen": true,
	"video/vsync": true,
	"video/fps_limit": 0,
	"video/fov": 62.0,
	"video/brightness": 1.0,
	"video/show_fps": false,
	"audio/master": 1.0,
	"audio/music": 0.8,
	"audio/sfx": 0.95,
	"audio/ambience": 0.9,
	"input/sensitivity": 1.0,
	"input/invert_y": false,
	"input/vibration": true,
	"game/shake": 1.0,
	"game/flashes": true,
	"game/hitstop": true,
	"game/aim_assist": true,
	"game/damage_numbers": true,
	"game/training": true,
	"game/screen_fx": true,
	"game/blood": true,
	"horde/difficulty": 1,
	"horde/record_0": "",                 ## melhor resultado por dificuldade: "ondas/venceu/segundos/combo"
	"horde/record_1": "",
	"horde/record_2": "",
	"horde/record_3": "",
	"player/class": "guerreiro",
	"player/focus": "staff",
	"player/weapon": "sword_2m",
	"player/hair": "long",
	"player/chest": "camisa",
	"player/legs": "calca",
	"player/boots": true,
	"player/gloves": false,
	"player/holster": true,
}
## Acoes que o jogador pode remapear (teclado e mouse).
const REBINDABLE := {
	&"move_forward": "Avançar", &"move_back": "Recuar", &"move_left": "Esquerda", &"move_right": "Direita",
	&"run": "Correr", &"crouch": "Agachar", &"jump": "Pular", &"dash": "Esquiva",
	&"attack": "Atacar", &"shoot": "Atirar / canalizar", &"skill_1": "Habilidade 1", &"skill_2": "Habilidade 2",
	&"skill_3": "Habilidade 3", &"skill_q": "Habilidade 4", &"special": "Especial", &"inventory": "Arsenal",
}

var compat := false                       ## renderizador OpenGL (maquinas sem Vulkan)
var software := false                     ## sem GPU: rasterizacao por CPU
var adapter := ""
var last_input_pad := false
## Testes e ferramentas (godot -s ...) usam os padroes e nunca tocam nas opcoes do jogador.
var persist := not ("-s" in OS.get_cmdline_args() or "--script" in OS.get_cmdline_args())

var _values := {}
var _binds := {}                          ## acao -> InputEvent serializado
var _world: World
var _dyn := 1.0                           ## fator atual da resolucao dinamica
var _calm := 0.0                          ## tempo desde a ultima mudanca
var _calm_need := 12.0
var _frame_acc := 0.0
var _frame_n := 0
var _dirty := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	compat = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	adapter = RenderingServer.get_video_adapter_name()
	var low := adapter.to_lower()
	software = RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU or low.contains("llvmpipe") or low.contains("swiftshader") or low.contains("microsoft basic")
	_values = DEFAULTS.duplicate()
	_load()
	apply_all()
	get_window().size_changed.connect(_apply_scale)

func _exit_tree() -> void:
	if _dirty: save()

# --- acesso ------------------------------------------------------------------------
func get_value(key: String) -> Variant:
	return _values[key]

func set_value(key: String, v: Variant) -> void:
	if _values[key] == v: return
	_values[key] = v
	_dirty = true
	_apply(key)
	changed.emit(StringName(key))

## Volta as opcoes ao padrao; aparencia e arma do jogador ficam como estao.
func reset() -> void:
	for k: String in DEFAULTS:
		if not k.begins_with("player/") and not k.begins_with("horde/") and not k.begins_with("video/auto_"): set_value(k, DEFAULTS[k])
	reset_binds()

## Melhor partida de uma dificuldade: {waves, won, time, combo}; vazio se nunca jogou.
func record(level: int) -> Dictionary:
	var p := str(_values["horde/record_%d" % level]).split("/")
	if p.size() != 4: return {}
	return {"waves": int(p[0]), "won": p[1] == "1", "time": float(p[2]), "combo": int(p[3])}

## Guarda a partida se ela superar a anterior: vencer vale mais que perder; depois, mais ondas; depois, menos tempo.
func record_run(level: int, waves: int, won: bool, time: float, combo: int) -> void:
	var old := record(level)
	var better: bool = old.is_empty() or (won and not old.won) or (won == old.won and (waves > int(old.waves) or (waves == int(old.waves) and won and time < float(old.time))))
	var best := maxi(combo, int(old.get("combo", 0)))
	if better: set_value("horde/record_%d" % level, "%d/%d/%.1f/%d" % [waves, 1 if won else 0, time, best])
	elif best > int(old.combo): set_value("horde/record_%d" % level, "%d/%d/%.1f/%d" % [old.waves, 1 if old.won else 0, old.time, best])
	if _dirty: save()

func quality() -> int:
	var q: int = _values["video/quality"]
	return q if q >= 0 else detected_quality()

## Nivel automatico: o medido nesta placa ou, antes da medicao, uma estimativa conservadora.
func detected_quality() -> int:
	if software: return 0
	if _values["video/auto_level"] >= 0 and _values["video/auto_adapter"] == adapter: return clampi(_values["video/auto_level"], 0, 3)
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU: return 2
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU: return 1
		RenderingDevice.DEVICE_TYPE_CPU: return 0
	return 1

# --- arquivo -----------------------------------------------------------------------
func _load() -> void:
	if not persist: return
	var c := ConfigFile.new()
	if c.load(PATH) != OK: return
	for k: String in DEFAULTS:
		var p := k.split("/")
		var v: Variant = c.get_value(p[0], p[1], DEFAULTS[k])
		# tipo inesperado (arquivo editado a mao) volta ao padrao
		if typeof(v) == typeof(DEFAULTS[k]) or (v is int and DEFAULTS[k] is float): _values[k] = float(v) if DEFAULTS[k] is float else v
	if c.has_section("controles"):
		for a in c.get_section_keys("controles"):
			var e := _parse_event(str(c.get_value("controles", a, "")))
			if e and REBINDABLE.has(StringName(a)): rebind(StringName(a), e, false)

func save() -> void:
	_dirty = false
	if not persist: return
	var c := ConfigFile.new()
	for k: String in _values:
		var p := k.split("/")
		c.set_value(p[0], p[1], _values[k])
	for a: StringName in _binds: c.set_value("controles", String(a), _binds[a])
	c.save(PATH)

# --- controles ---------------------------------------------------------------------
func _parse_event(s: String) -> InputEvent:
	if s.begins_with("tecla:"):
		var e := InputEventKey.new()
		e.physical_keycode = int(s.substr(6)) as Key
		return e if e.physical_keycode != KEY_NONE else null
	if s.begins_with("mouse:"):
		var m := InputEventMouseButton.new()
		m.button_index = int(s.substr(6)) as MouseButton
		return m if m.button_index != MOUSE_BUTTON_NONE else null
	return null

func rebind(action: StringName, e: InputEvent, store := true) -> void:
	# preserva os botoes do controle; troca so' teclado/mouse
	for old in InputMap.action_get_events(action):
		if old is InputEventKey or old is InputEventMouseButton: InputMap.action_erase_event(action, old)
	InputMap.action_add_event(action, e)
	_binds[action] = "tecla:%d" % (e as InputEventKey).physical_keycode if e is InputEventKey else "mouse:%d" % (e as InputEventMouseButton).button_index
	if store:
		_dirty = true
		changed.emit(&"controles")

func reset_binds() -> void:
	_binds.clear()
	InputMap.load_from_project_settings()
	_dirty = true
	changed.emit(&"controles")

## Nome curto da tecla/botao de uma acao, conforme o dispositivo em uso.
func key_label(action: StringName, pad := last_input_pad) -> String:
	for e in InputMap.action_get_events(action):
		if pad:
			if e is InputEventJoypadButton: return ["A", "B", "X", "Y", "BACK", "GUIA", "START", "L3", "R3", "LB", "RB", "↑", "↓", "←", "→"][mini((e as InputEventJoypadButton).button_index, 14)]
			if e is InputEventJoypadMotion and (e as InputEventJoypadMotion).axis >= JOY_AXIS_TRIGGER_LEFT: return "LT" if (e as InputEventJoypadMotion).axis == JOY_AXIS_TRIGGER_LEFT else "RT"
		elif e is InputEventMouseButton:
			match (e as InputEventMouseButton).button_index:
				MOUSE_BUTTON_LEFT: return "LMB"
				MOUSE_BUTTON_RIGHT: return "RMB"
				MOUSE_BUTTON_MIDDLE: return "MMB"
				_: return "M%d" % (e as InputEventMouseButton).button_index
		elif e is InputEventKey:
			var k := (e as InputEventKey).physical_keycode
			if DisplayServer.get_name() != "headless": k = DisplayServer.keyboard_get_keycode_from_physical(k)
			match k:
				KEY_SPACE: return "ESPAÇO"
				KEY_CTRL: return "CTRL"
				KEY_ESCAPE: return "ESC"
			return OS.get_keycode_string(k).to_upper()
	return "—"

func _input(e: InputEvent) -> void:
	var pad := last_input_pad
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.4): pad = true
	elif e is InputEventKey or e is InputEventMouseButton or (e is InputEventMouseMotion and (e as InputEventMouseMotion).relative.length_squared() > 9.0): pad = false
	if pad != last_input_pad:
		last_input_pad = pad
		changed.emit(&"dispositivo")

func vibrate(weak: float, strong: float, time: float) -> void:
	if not _values["input/vibration"] or not last_input_pad: return
	for d in Input.get_connected_joypads(): Input.start_joy_vibration(d, weak, strong, time)

# --- aplicacao ---------------------------------------------------------------------
func attach_world(w: World) -> void:
	_world = w
	_apply("video/quality")
	_apply("game/flashes")
	_apply("video/brightness")

func apply_all() -> void:
	for k: String in _values: _apply(k)

func _apply(key: String) -> void:
	match key:
		"video/quality": _apply_quality()
		"video/render_scale", "video/dynamic_resolution":
			_dyn = 1.0
			_apply_scale()
		"video/fullscreen":
			if DisplayServer.get_name() == "headless" or Engine.is_embedded_in_editor() or OS.has_feature("movie"): return
			if "--windowed" in OS.get_cmdline_user_args(): return
			var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if _values[key] else DisplayServer.WINDOW_MODE_WINDOWED
			if DisplayServer.window_get_mode() != mode: DisplayServer.window_set_mode(mode)
		"video/vsync": DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if _values[key] else DisplayServer.VSYNC_DISABLED)
		"video/fps_limit": Engine.max_fps = _values[key]
		"video/brightness":
			if _world: _world.set_brightness(_values[key])
		"audio/master", "audio/music", "audio/sfx", "audio/ambience":
			var bus: String = {"audio/master": "Master", "audio/music": "Musica", "audio/sfx": "Efeitos", "audio/ambience": "Ambiente"}[key]
			var i := AudioServer.get_bus_index(bus)
			# curva quadratica: o controle deslizante soa linear ao ouvido
			if i >= 0: AudioServer.set_bus_volume_linear(i, pow(_values[key], 2.0))
			if key == "audio/sfx":
				var u := AudioServer.get_bus_index("Interface")
				if u >= 0: AudioServer.set_bus_volume_linear(u, pow(_values[key], 2.0))
		"game/flashes":
			if _world: _world.flash_scale = 1.0 if _values[key] else 0.18

func _apply_quality() -> void:
	var q := quality()
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	if not compat: vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q <= 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][q]
	vp.mesh_lod_threshold = [4.0, 2.0, 1.0, 0.75][q]
	vp.positional_shadow_atlas_size = [1024, 2048, 4096, 4096][q]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 4096][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])
	if not compat:
		RenderingServer.environment_set_ssao_quality([0, 1, 2, 3][q] as RenderingServer.EnvironmentSSAOQuality, q < 3, 0.5, 2, 50.0, 200.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50.0, 200.0)
		RenderingServer.sub_surface_scattering_set_quality([0, 1, 2, 2][q] as RenderingServer.SubSurfaceScatteringQuality)
	SpellFx.quality = [0.45, 0.70, 1.0, 1.0][q]
	_apply_scale()
	if _world: _world.apply_quality(q, compat)

## Mede o tempo real de GPU atras da tela de carregamento e escolhe o nivel que sustenta 60 FPS.
func autotune() -> void:
	if software or _values["video/quality"] != -1 or (_values["video/auto_level"] >= 0 and _values["video/auto_adapter"] == adapter): return
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var level := detected_quality()
	var raised := false
	_values["video/auto_adapter"] = adapter
	for attempt in 4:
		_values["video/auto_level"] = level
		_apply_quality()
		for i in 10: await get_tree().process_frame
		var ms := 0.0
		for i in 16:
			await get_tree().process_frame
			ms += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		ms /= 16.0
		if ms <= 0.01: break                              # sem medicao neste driver: fica a estimativa
		if ms > 13.0 and level > 0: level -= 1
		elif ms < 4.0 and level < 3 and not raised and attempt < 2:
			level += 1
			raised = level >= 3
		else: break
	_values["video/auto_level"] = level
	_apply_quality()
	_dirty = true

const PIXEL_BUDGET := [1.44e6, 2.1e6, 3.7e6, 8.3e6]

func effective_scale() -> float:
	var base: float = _values["video/render_scale"]
	if software: base = minf(base, 0.6)
	elif _values["video/quality"] == -1:
		# em telas 2K/4K o modo automatico limita os pixels 3D ao que o nivel aguenta
		var win := get_window().size
		base = minf(base, maxf(0.5, sqrt(PIXEL_BUDGET[quality()] / maxf(1.0, float(win.x) * win.y))))
	return clampf(base * _dyn, 0.4, 1.0)

func _apply_scale() -> void:
	var vp := get_viewport()
	var s := effective_scale()
	# FSR 1 so' compensa quando ha' reducao; em OpenGL cai para bilinear
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if s < 0.99 and not compat else Viewport.SCALING_3D_MODE_BILINEAR
	vp.fsr_sharpness = 0.35
	if not is_equal_approx(vp.scaling_3d_scale, s): vp.scaling_3d_scale = s

## Resolucao dinamica: olha a media de 45 quadros e muda no maximo um degrau por vez.
func _process(delta: float) -> void:
	if not _values["video/dynamic_resolution"] or _world == null or get_tree().paused: return
	var real := delta / maxf(Engine.time_scale, 0.001)
	if real > 0.25: return                    # carregamento/alt-tab nao conta
	_calm += real
	_frame_acc += real
	_frame_n += 1
	if _frame_n < 45: return
	var avg := _frame_acc / _frame_n
	_frame_acc = 0.0
	_frame_n = 0
	var next := next_scale(avg, _goal(), _gpu_ms(), _dyn, _calm > _calm_need)
	if is_equal_approx(next, _dyn): return
	# cada queda dobra a espera antes de tentar subir as cegas (drivers sem medicao de GPU)
	if next < _dyn: _calm_need = minf(_calm_need * 2.0, 240.0)
	_calm = 0.0
	_dyn = next
	_apply_scale()

## Tempo de quadro desejado: 60 FPS, ou menos se o monitor ou o limite escolhido forem mais lentos.
func _goal() -> float:
	var fps := 60.0
	var limit: int = _values["video/fps_limit"]
	if limit > 0: fps = minf(fps, limit)
	var hz := DisplayServer.screen_get_refresh_rate()
	if _values["video/vsync"] and hz > 20.0: fps = minf(fps, hz)
	return 1.0 / fps

func _gpu_ms() -> float:
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	return RenderingServer.viewport_get_measured_render_time_gpu(rid)

## Proximo fator de resolucao. gpu_ms = 0 quando o driver nao mede; "rested" libera a tentativa sem medicao.
static func next_scale(frame: float, goal: float, gpu_ms: float, now: float, rested: bool) -> float:
	var measured := gpu_ms > 0.05
	var budget := goal * 1000.0
	if frame > goal * 1.12:
		# quadro lento com a GPU folgada: o gargalo e' o processador, reduzir pixels nao ajuda
		return now if measured and gpu_ms < budget * 0.7 else maxf(0.55, now - 0.1)
	if frame < goal * 1.03 and now < 1.0:
		if (measured and gpu_ms < budget * 0.68) or (not measured and rested): return minf(1.0, now + 0.1)
	return now
