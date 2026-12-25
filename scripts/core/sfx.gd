extends Node
## Autoload "Sfx": banco de sons, vozes reutilizadas, musica que acompanha o combo e ambiente.

const DIR := "res://assets/audio/"
## id: [variacoes, volume dB, variacao de tom, vozes simultaneas, intervalo minimo (s), barramento]
const BANK := {
	# corpo e movimento
	&"step": [8, -14.0, 0.08, 3, 0.07, &"Efeitos"],
	&"jump": [3, -10.0, 0.06, 1, 0.10, &"Efeitos"],
	&"double_jump": [2, -8.5, 0.05, 1, 0.10, &"Efeitos"],
	&"land": [3, -9.0, 0.06, 1, 0.10, &"Efeitos"],
	&"land_heavy": [2, -6.0, 0.05, 1, 0.10, &"Efeitos"],
	&"dash": [3, -7.0, 0.05, 1, 0.05, &"Efeitos"],
	&"evade": [1, -5.0, 0.02, 1, 0.20, &"Efeitos"],
	&"latch": [2, -9.5, 0.06, 1, 0.10, &"Efeitos"],
	# aco
	&"swing_light": [5, -10.5, 0.07, 2, 0.03, &"Efeitos"],
	&"swing_mid": [5, -9.5, 0.07, 2, 0.03, &"Efeitos"],
	&"swing_heavy": [4, -8.0, 0.06, 2, 0.03, &"Efeitos"],
	&"starter": [2, -7.5, 0.04, 1, 0.05, &"Efeitos"],
	&"wave": [2, -5.5, 0.04, 2, 0.05, &"Efeitos"],
	&"spin": [2, -7.0, 0.04, 1, 0.05, &"Efeitos"],
	&"launcher": [2, -6.5, 0.04, 1, 0.05, &"Efeitos"],
	# golpes: madeira do boneco e carne dos inimigos
	&"hit_blade": [6, -6.5, 0.06, 3, 0.02, &"Efeitos"],
	&"hit_heavy": [5, -5.0, 0.05, 3, 0.02, &"Efeitos"],
	&"hit_gun": [5, -9.5, 0.08, 3, 0.02, &"Efeitos"],
	&"flesh_blade": [6, -6.0, 0.06, 4, 0.02, &"Efeitos"],
	&"flesh_heavy": [5, -4.0, 0.05, 3, 0.03, &"Efeitos"],
	&"flesh_light": [4, -8.0, 0.08, 4, 0.02, &"Efeitos"],
	&"flesh_gun": [5, -7.0, 0.07, 4, 0.02, &"Efeitos"],
	&"flesh_magic": [4, -6.5, 0.07, 4, 0.03, &"Efeitos"],
	# pistolas
	&"shot": [6, -4.5, 0.04, 6, 0.02, &"Efeitos"],
	&"ricochet": [4, -13.0, 0.10, 3, 0.03, &"Efeitos"],
	&"casing": [6, -21.0, 0.10, 3, 0.03, &"Efeitos"],
	# o heroi apanha
	&"player_hit": [3, -4.5, 0.05, 2, 0.05, &"Efeitos"],
	&"player_hit_heavy": [2, -3.0, 0.04, 1, 0.08, &"Efeitos"],
	&"hero_pain": [5, -5.0, 0.04, 1, 0.35, &"Efeitos"],
	&"hero_death": [1, -2.5, 0.00, 1, 1.00, &"Efeitos"],
	# goblins e orks
	&"goblin_spot": [4, -11.0, 0.10, 3, 0.25, &"Efeitos"],
	&"goblin_atk": [5, -10.0, 0.10, 3, 0.10, &"Efeitos"],
	&"goblin_hurt": [5, -10.0, 0.12, 3, 0.10, &"Efeitos"],
	&"goblin_die": [4, -7.5, 0.08, 3, 0.06, &"Efeitos"],
	&"ork_spot": [3, -8.0, 0.07, 2, 0.40, &"Efeitos"],
	&"ork_atk": [5, -6.0, 0.06, 3, 0.12, &"Efeitos"],
	&"ork_hurt": [4, -7.5, 0.08, 2, 0.16, &"Efeitos"],
	&"ork_die": [3, -5.0, 0.05, 3, 0.10, &"Efeitos"],
	&"ork_roar": [2, -4.0, 0.04, 1, 1.20, &"Efeitos"],
	&"ork_step": [4, -11.0, 0.07, 3, 0.10, &"Efeitos"],
	&"club_swing": [3, -7.5, 0.06, 3, 0.06, &"Efeitos"],
	&"blade_swing": [4, -11.0, 0.08, 3, 0.04, &"Efeitos"],
	&"club_slam": [3, -5.0, 0.05, 2, 0.08, &"Efeitos"],
	&"body_fall": [3, -11.0, 0.08, 3, 0.05, &"Efeitos"],
	&"body_fall_big": [2, -7.0, 0.05, 2, 0.08, &"Efeitos"],
	&"shade": [2, -9.0, 0.08, 3, 0.10, &"Efeitos"],
	&"essence": [3, -9.0, 0.05, 3, 0.05, &"Efeitos"],
	&"hex_cast": [1, -7.5, 0.06, 2, 0.10, &"Efeitos"],
	&"hex_hit": [1, -6.5, 0.06, 3, 0.05, &"Efeitos"],
	&"hex_plague": [1, -7.0, 0.05, 2, 0.20, &"Efeitos"],
	# portais e ondas
	&"portal_open": [1, -3.5, 0.04, 2, 0.15, &"Efeitos"],
	&"portal_close": [1, -6.0, 0.05, 2, 0.15, &"Efeitos"],
	&"portal_step": [2, -10.0, 0.08, 2, 0.12, &"Efeitos"],
	&"wave_start": [1, -4.0, 0.00, 1, 0.50, &"Interface"],
	&"wave_clear": [1, -4.0, 0.00, 1, 0.50, &"Interface"],
	&"count": [1, -7.0, 0.00, 2, 0.20, &"Interface"],
	&"victory": [1, -3.0, 0.00, 1, 1.00, &"Interface"],
	&"defeat": [1, -2.5, 0.00, 1, 1.00, &"Interface"],
	# magia: focos
	&"focus_draw": [1, -8.0, 0.04, 1, 0.10, &"Efeitos"],
	&"focus_rest": [1, -10.0, 0.04, 1, 0.10, &"Efeitos"],
	&"cast": [3, -11.0, 0.07, 2, 0.04, &"Efeitos"],
	# magia: lua
	&"moon_cast": [3, -7.5, 0.06, 3, 0.04, &"Efeitos"],
	&"moon_pillar": [2, -6.0, 0.05, 3, 0.06, &"Efeitos"],
	&"moon_nova": [1, -5.5, 0.04, 2, 0.08, &"Efeitos"],
	&"moon_orbit": [1, -7.0, 0.03, 1, 0.20, &"Efeitos"],
	&"moon_ray": [3, -9.0, 0.05, 4, 0.03, &"Efeitos"],
	&"glass_open": [1, -5.5, 0.03, 1, 0.20, &"Efeitos"],
	&"glass_hit": [5, -7.5, 0.09, 4, 0.03, &"Efeitos"],
	&"eclipse_cast": [1, -6.5, 0.03, 1, 0.20, &"Efeitos"],
	&"eclipse_pull": [1, -4.0, 0.00, 1, 0.30, &"Efeitos"],
	&"eclipse_burst": [1, -4.5, 0.03, 1, 0.20, &"Efeitos"],
	# magia: sangue
	&"needle": [4, -8.0, 0.09, 4, 0.03, &"Efeitos"],
	&"blood_whip": [2, -5.5, 0.06, 2, 0.05, &"Efeitos"],
	&"thorns": [2, -5.0, 0.05, 2, 0.08, &"Efeitos"],
	&"blood_burst": [1, -4.5, 0.05, 2, 0.06, &"Efeitos"],
	&"blood_waltz": [1, -5.5, 0.04, 1, 0.10, &"Efeitos"],
	&"chains": [1, -5.5, 0.04, 1, 0.15, &"Efeitos"],
	&"blood_lance": [1, -5.0, 0.04, 1, 0.10, &"Efeitos"],
	# magia: tempestade
	&"claw": [3, -6.5, 0.07, 3, 0.04, &"Efeitos"],
	&"arc": [5, -7.5, 0.09, 4, 0.03, &"Efeitos"],
	&"thunder_clap": [2, -5.0, 0.05, 2, 0.06, &"Efeitos"],
	&"thunder_near": [3, -5.0, 0.05, 3, 0.06, &"Efeitos"],
	&"blink": [1, -5.5, 0.04, 1, 0.10, &"Efeitos"],
	&"cage": [1, -5.5, 0.03, 1, 0.20, &"Efeitos"],
	&"abyss_rise": [1, -5.5, 0.03, 1, 0.20, &"Efeitos"],
	&"abyss_crush": [1, -4.5, 0.03, 1, 0.20, &"Efeitos"],
	# especiais
	&"special_ready": [1, -5.5, 0.00, 1, 0.50, &"Interface"],
	&"requiem_start": [1, -2.5, 0.00, 1, 0.50, &"Efeitos"],
	&"requiem_vanish": [1, -5.5, 0.02, 1, 0.20, &"Efeitos"],
	&"requiem_cut": [4, -5.0, 0.05, 6, 0.02, &"Efeitos"],
	&"requiem_end": [1, -2.0, 0.00, 1, 0.50, &"Efeitos"],
	&"eclipse_start": [1, -2.0, 0.00, 1, 0.50, &"Efeitos"],
	&"bell": [1, -5.0, 0.00, 3, 0.20, &"Efeitos"],
	&"spires": [3, -4.5, 0.03, 3, 0.10, &"Efeitos"],
	&"eclipse_final": [1, -1.5, 0.00, 1, 0.50, &"Efeitos"],
	# apoio: botas na agua, tecido, saque, bonecos do treino e trovoada
	&"step_wet": [6, -17.0, 0.12, 3, 0.07, &"Efeitos"],
	&"cloth": [4, -20.0, 0.10, 2, 0.10, &"Efeitos"],
	&"straw": [4, -11.0, 0.10, 3, 0.02, &"Efeitos"],
	&"draw": [3, -12.0, 0.05, 1, 0.10, &"Efeitos"],
	&"sheathe": [2, -15.0, 0.05, 1, 0.10, &"Efeitos"],
	&"dummy_land": [4, -8.0, 0.07, 3, 0.04, &"Efeitos"],
	&"dummy_die": [3, -4.0, 0.05, 2, 0.05, &"Efeitos"],
	&"dummy_back": [2, -13.0, 0.05, 2, 0.05, &"Efeitos"],
	&"thunder": [3, -3.0, 0.08, 2, 0.50, &"Ambiente"],
	# interface
	&"rank": [3, -9.0, 0.0, 2, 0.05, &"Interface"],
	&"ready": [1, -20.0, 0.0, 2, 0.05, &"Interface"],
	&"denied": [1, -16.0, 0.0, 1, 0.12, &"Interface"],
	&"task": [1, -12.0, 0.0, 3, 0.10, &"Interface"],
	&"ui_move": [2, -20.0, 0.03, 2, 0.03, &"Interface"],
	&"ui_accept": [1, -12.0, 0.0, 3, 0.03, &"Interface"],
	&"ui_back": [1, -14.0, 0.0, 2, 0.03, &"Interface"],
	&"ui_open": [1, -13.0, 0.0, 1, 0.05, &"Interface"],
	&"ui_equip": [2, -11.0, 0.04, 2, 0.05, &"Interface"],
	&"ui_start": [1, -5.0, 0.0, 1, 0.10, &"Interface"],
	# a musica ficou mais pesada: pratos, bumbo e subgrave em cima da batida
	&"swell": [2, -7.0, 0.0, 2, 0.20, &"Musica"],
	&"surge": [3, -7.0, 0.0, 2, 0.20, &"Musica"],
}
const MUSIC := {&"menu": -1.5, &"combo": -4.0}

var _streams := {}
var _voices3d: Array[AudioStreamPlayer3D] = []
var _voices: Array[AudioStreamPlayer] = []
var _voice_id := {}                       ## voz -> som que ela tocou por ultimo
var _last := {}                           ## id -> ultimo instante
var _last_variant := {}
var _music: Array[AudioStreamPlayer] = []
var _music_id: StringName = &""
var _music_i := 0
var _fades: Array[Tween] = [null, null]
var _muffle: Tween
var _rain: AudioStreamPlayer
var _score: AudioStreamSynchronized       ## os oito arranjos do treino
var _conductor := Conductor.new()
var _clock := 0.0                         ## tempo da musica desde que comecou, contando as voltas
var _clock_pos := 0.0
var _sent := PackedFloat32Array()

func _enter_tree() -> void:
	_setup_buses()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 32:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 7.0
		p.max_distance = 70.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.8
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		_voices3d.append(p)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Musica"
		p.volume_db = -60.0
		add_child(p)
		_music.append(p)
	_rain = AudioStreamPlayer.new()
	_rain.bus = &"Ambiente"
	add_child(_rain)
	_conductor.surged.connect(func(l: int) -> void: play(&"swell" if l < 3 else &"surge"))

func _setup_buses() -> void:
	if AudioServer.get_bus_index("Efeitos") >= 0: return
	for b: String in ["Musica", "Efeitos", "Ambiente", "Interface"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, b)
		AudioServer.set_bus_send(i, &"Master")
	# reflexos curtos da praca de pedra
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.62
	rev.damping = 0.55
	rev.wet = 0.10
	rev.dry = 1.0
	rev.predelay_msec = 38.0
	rev.hipass = 0.25
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Efeitos"), rev)
	# a musica abaixa sozinha quando os golpes falam mais alto
	var duck := AudioEffectCompressor.new()
	duck.sidechain = &"Efeitos"
	duck.threshold = -15.0
	duck.ratio = 1.7
	duck.attack_us = 2000.0
	duck.release_ms = 280.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Musica"), duck)
	for b: String in ["Musica", "Ambiente"]:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000.0
		lp.resonance = 0.4
		AudioServer.add_bus_effect(AudioServer.get_bus_index(b), lp)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.8
	AudioServer.add_bus_effect(0, lim)

## Carrega os sons curtos e os arranjos do treino: nada engasga no primeiro golpe. A musica do menu entra sob demanda.
func preload_bank() -> void:
	if _score == null: _score = _load_score()
	for id: StringName in BANK:
		var a: Array[AudioStream] = []
		for i in int(BANK[id][0]):
			var p := "%ssfx/%s_%d.wav" % [DIR, id, i + 1]
			if ResourceLoader.exists(p): a.append(load(p))
		_streams[id] = a

func play(id: StringName, pos: Variant = null, db := 0.0, pitch := 1.0) -> void:
	var cfg: Array = BANK.get(id, [])
	if cfg.is_empty(): return
	if not _streams.has(id): preload_bank()
	var bank: Array = _streams[id]
	if bank.is_empty(): return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id, -10000)) < int(cfg[4] * 1000.0): return
	if _active(id) >= int(cfg[3]): return
	_last[id] = now
	# nunca repete a mesma variacao em seguida
	var v := randi() % bank.size()
	if bank.size() > 1 and v == int(_last_variant.get(id, -1)): v = (v + 1) % bank.size()
	_last_variant[id] = v
	var list: Array = _voices3d if pos is Vector3 else _voices
	var player: Node = null
	for p: Node in list:
		if not p.playing:
			player = p
			break
	if player == null: player = _steal(list, float(cfg[1]) + db)
	if player == null: return
	if pos is Vector3: (player as AudioStreamPlayer3D).global_position = pos
	player.stream = bank[v]
	player.bus = cfg[5]
	player.volume_db = float(cfg[1]) + db
	player.pitch_scale = maxf(0.1, pitch * (1.0 + randf_range(-1.0, 1.0) * float(cfg[2])))
	_voice_id[player] = id
	player.play()

## Todas as vozes ocupadas: cede a que ja' esta' na cauda, desde que nao soe mais alto que a nova.
func _steal(list: Array, db: float) -> Node:
	var best: Node = null
	var most := 0.45
	for p: Node in list:
		if p.stream == null or p.volume_db > db + 6.0: continue
		var done: float = p.get_playback_position() / maxf(p.stream.get_length(), 0.05)
		if done > most:
			most = done
			best = p
	return best

## Quantas vozes tocam este som agora. Conta as vozes em vez de manter um contador:
## um som interrompido por stop() nao emite "finished" e deixaria o contador preso.
func _active(id: StringName) -> int:
	var n := 0
	for p: Node in _voice_id:
		if _voice_id[p] == id and p.playing: n += 1
	return n

## Silencia tudo antes de fechar: a thread de audio solta os recursos com calma.
func shutdown() -> void:
	set_process(false)
	for t in _fades: if t: t.kill()
	for p: Node in _music + _voices: p.stop()
	for p in _voices3d: p.stop()
	_rain.stop()
	for f in get_tree().get_nodes_in_group("chama"):
		for c in f.get_children():
			if c is AudioStreamPlayer3D: c.stop()

func stop_all() -> void:
	for p in _voices3d: p.stop()
	for p in _voices: p.stop()

# --- musica ------------------------------------------------------------------------
func music(id: StringName, fade := 1.8) -> void:
	if id == _music_id: return
	_music_id = id
	_fade_to(_music_i, -60.0, fade * 1.2, true)
	var track := _track(id)
	if track == null: return
	_music_i = 1 - _music_i
	var p := _music[_music_i]
	if id == &"combo":
		_conductor.reset()
		_clock = 0.0
		_clock_pos = 0.0
		_send_mix()
	p.stream = track
	p.volume_db = -40.0
	p.play()
	_fade_to(_music_i, MUSIC[id], fade, false)

func _track(id: StringName) -> AudioStream:
	if id == &"combo":
		if _score == null: _score = _load_score()
		return _score
	var path := "%smusic/%s.ogg" % [DIR, id]
	if id == &"" or not ResourceLoader.exists(path): return null
	var ogg := load(path) as AudioStreamOggVorbis
	ogg.loop = true
	return ogg

## Os arranjos tem a mesma duracao, andamento e harmonia: tocam sempre juntos e so' o volume de cada um muda.
func _load_score() -> AudioStreamSynchronized:
	var s := AudioStreamSynchronized.new()
	s.stream_count = Conductor.LEVELS
	for i in Conductor.LEVELS:
		var ogg := load("%smusic/combo_%d.ogg" % [DIR, i]) as AudioStreamOggVorbis
		ogg.loop = true
		s.set_sync_stream(i, ogg)
	return s

func _fade_to(i: int, db: float, time: float, stop: bool) -> void:
	if _fades[i]: _fades[i].kill()
	var t := create_tween()
	t.tween_property(_music[i], "volume_db", db, time).set_ease(Tween.EASE_IN if stop else Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if stop: t.tween_callback(_music[i].stop)
	_fades[i] = t

## O treino recomecou do zero: a musica volta direto ao lento.
func relax() -> void: _conductor.relax()

## Intensidade que se ouve agora, de 0 (lento) a 7 (metal).
func intensity() -> int: return _conductor.level if _music_id == &"combo" else 0

## Batida de 0 a 1, mais forte quanto mais pesada a musica: a interface pulsa junto.
func pulse() -> float:
	if _music_id != &"combo": return 0.0
	return exp(-8.0 * fposmod(_clock, Conductor.BEAT) / Conductor.BEAT) * _conductor.level / 7.0

func _process(delta: float) -> void:
	if _music_id != &"combo": return
	var pos := _music[_music_i].get_playback_position()
	var length := _score.get_sync_stream(0).get_length()
	var gone := fposmod(pos - _clock_pos, length)
	if gone < length * 0.5:                   # um recuo minusculo do relogio nao conta como uma volta inteira
		_clock += gone
		_clock_pos = pos
	_conductor.advance(_clock, Game.intensity(), delta / maxf(Engine.time_scale, 0.01))
	_send_mix()

func _send_mix() -> void:
	_sent.resize(Conductor.LEVELS)
	for i in Conductor.LEVELS:
		var v := _conductor.volume(i)
		if is_equal_approx(v, _sent[i]) and v != 0.0: continue
		_sent[i] = v
		_score.set_sync_stream_volume(i, v)

func muffle(on: bool) -> void:
	if _muffle: _muffle.kill()
	_muffle = create_tween().set_parallel()
	for b: String in ["Musica", "Ambiente"]:
		var i := AudioServer.get_bus_index(b)
		var lp := AudioServer.get_bus_effect(i, AudioServer.get_bus_effect_count(i) - 1)
		_muffle.tween_property(lp, "cutoff_hz", 900.0 if on else 20000.0, 0.35)

# --- ambiente ----------------------------------------------------------------------
func start_ambience(world: World) -> void:
	var p := DIR + "ambience/rain.ogg"
	if ResourceLoader.exists(p):
		_rain.stream = load(p)
		(_rain.stream as AudioStreamOggVorbis).loop = true
		_rain.volume_db = -11.0
		_rain.play()
	var fire := DIR + "ambience/fire.ogg"
	if ResourceLoader.exists(fire):
		for f: Node3D in get_tree().get_nodes_in_group("chama"):
			var a := AudioStreamPlayer3D.new()
			a.stream = load(fire)
			(a.stream as AudioStreamOggVorbis).loop = true
			a.bus = &"Ambiente"
			a.unit_size = 2.6
			a.max_distance = 18.0
			a.volume_db = -5.0
			f.add_child(a)
			a.play(randf() * 3.0)
	world.lightning_struck.connect(func(delay: float) -> void:
		get_tree().create_timer(delay, false).timeout.connect(func() -> void: play(&"thunder", null, -delay * 2.5)))
