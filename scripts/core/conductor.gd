class_name Conductor
extends RefCounted
## Rege a musica do treino. Oito arranjos do mesmo tema, do lento ao metal mais pesado, tocam em sincronia;
## aqui se decide quanto de cada um se ouve. O tempo vem da propria musica, entao toda troca cai no compasso.

signal surged(level: int)                  ## um arranjo mais pesado acabou de entrar, em cima da batida

const LEVELS := 8
const BEAT := 0.4                          ## 150 batidas por minuto
const BAR := 1.6
const RISE := 0.12                         ## a subida termina exatamente na batida
const FALL := 1.6                          ## a descida comeca no compasso e ocupa ele inteiro
const HOLD := 3.2                          ## depois de subir, segura dois compassos
const PATIENCE := 1.2                      ## o combate precisa esfriar de verdade antes da descida

var level := 0
var gains := PackedFloat32Array()          ## parte de cada arranjo; somam 1
var _from := PackedFloat32Array()
var _next := -1                            ## arranjo que espera a hora de entrar
var _at := 0.0                             ## hora marcada, no tempo da musica
var _start := 0.0
var _end := 0.0
var _rising := false
var _cold := -1.0                          ## desde quando o combate pede menos
var _held := 0.0
var _drop := false

func _init() -> void: reset()

func reset() -> void:
	level = 0
	gains.resize(LEVELS)
	gains.fill(0.0)
	gains[0] = 1.0
	_from = gains.duplicate()
	_next = -1
	_start = 0.0
	_end = 0.0
	_rising = false
	_cold = -1.0
	_held = 0.0
	_drop = false

## O treino recomecou: volta direto ao arranjo pedido, sem descer degrau por degrau.
func relax() -> void: _drop = true

## now: tempo da musica, sempre crescente. step: duracao do quadro, para acertar a batida mais proxima.
func advance(now: float, target: int, step := 0.0167) -> void:
	target = clampi(target, 0, LEVELS - 1)
	if target > level:
		_cold = -1.0
		_drop = false
		if _next <= level:
			_at = _grid(now + RISE * 0.5, BEAT)
		_next = target
		if now >= _at - RISE: _begin(now, _at, true)
	elif target < level:
		if _cold < 0.0: _cold = now
		var ready := _drop or (now - _cold >= PATIENCE and now >= _held)
		if not ready: _next = -1
		else:
			# a proxima descida emenda no fim da anterior: um nivel por compasso
			if _next < 0: _at = _grid(maxf(now, _end - 0.01), BEAT if _drop else BAR)
			_next = target if _drop else level - 1
			if now + step * 0.5 >= _at: _begin(now, _at + FALL, false)
	else:
		_cold = -1.0
		_next = -1
		_drop = false
	_mix(now, step)

func _begin(now: float, end: float, up: bool) -> void:
	_from = gains.duplicate()
	level = _next
	_next = -1
	_start = now
	_end = end
	_rising = up
	if up: _held = end + HOLD

func _mix(now: float, step: float) -> void:
	if _end <= 0.0: return
	var x := clampf((now - _start) / maxf(_end - _start, 0.001), 0.0, 1.0)
	if now + step * 0.5 >= _end: x = 1.0
	for i in LEVELS: gains[i] = lerpf(_from[i], 1.0 if i == level else 0.0, x)
	if x < 1.0: return
	_end = 0.0
	if _rising: surged.emit(level)
	_rising = false

func _grid(t: float, unit: float) -> float: return (floorf(t / unit) + 1.0) * unit

## Volume em dB. O expoente fica entre a soma linear (partes iguais nos dois arranjos) e a de potencia (partes diferentes).
func volume(i: int) -> float:
	return linear_to_db(pow(gains[i], 0.7)) if gains[i] > 0.0005 else -80.0
