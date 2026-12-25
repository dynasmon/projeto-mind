class_name Flex
extends SkeletonModifier3D
## Vida por cima de qualquer animacao: cada golpe torce a coluna como uma mola, a cabeca procura o jogador
## e o tronco sobe ou desce para mirar a arma.

const BONES := [["spine_01", 0.25], ["spine_02", 0.35], ["spine_03", 0.45], ["neck_01", 0.35], ["head", 0.5]]
const LEAN := [0.30, 0.35, 0.35]
const LOOK := [0.0, 0.0, 0.0, 0.40, 0.60]

var stiffness := 150.0
var damping := 11.0
var look_to := Vector2.ZERO               ## x: giro da cabeca, y: para cima (radianos)
var lean_to := 0.0                        ## tronco para cima (radianos)
var _ids := PackedInt32Array()
var _ang := Vector3.ZERO
var _vel := Vector3.ZERO
var _look := Vector2.ZERO
var _lean := 0.0

func _skeleton_changed(_old: Skeleton3D, sk: Skeleton3D) -> void:
	_ids.clear()
	if sk == null: return
	for b: Array in BONES: _ids.append(sk.find_bone(b[0]))

## Torque em espaco do esqueleto (x: para tras/frente, y: giro, z: lado).
func kick(v: Vector3) -> void: _vel = (_vel + v).limit_length(14.0)

func calm() -> void:
	_ang = Vector3.ZERO
	_vel = Vector3.ZERO
	_look = Vector2.ZERO
	_lean = 0.0
	look_to = Vector2.ZERO
	lean_to = 0.0

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null: return
	delta = minf(delta, 0.033)
	_vel += (-_ang * stiffness - _vel * damping) * delta
	_ang += _vel * delta
	if _ang.length_squared() < 0.00002 and _vel.length_squared() < 0.002:
		_ang = Vector3.ZERO
		_vel = Vector3.ZERO
	_look = _look.lerp(look_to, 1.0 - exp(-7.0 * delta))
	_lean = lerpf(_lean, lean_to, 1.0 - exp(-16.0 * delta))
	var len := _ang.length()
	var gaze := _look.length_squared() > 0.0001
	if len < 0.0005 and not gaze and absf(_lean) < 0.002: return
	var axis := _ang / len if len >= 0.0005 else Vector3.UP
	for i in _ids.size():
		if _ids[i] < 0: continue
		var turn := Basis(Quaternion(axis, len * float(BONES[i][1])))
		if i < 3: turn = Basis(Vector3.RIGHT, -_lean * float(LEAN[i])) * turn
		elif gaze: turn = Basis(Vector3.UP, _look.x * float(LOOK[i])) * Basis(Vector3.RIGHT, -_look.y * float(LOOK[i])) * turn
		var g := sk.get_bone_global_pose(_ids[i])
		g.basis = turn * g.basis
		sk.set_bone_global_pose(_ids[i], g)
