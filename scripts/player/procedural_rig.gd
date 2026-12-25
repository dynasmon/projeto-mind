class_name ProceduralRig
extends SkeletonModifier3D
## Camada procedural sobre as animacoes: mira das pistolas, segunda mao na espada,
## pes apoiados no relevo, cabeca que acompanha a camera e balanco do tronco.
## Trabalha em espaco de esqueleto; ordem: tronco -> bracos -> pernas.

signal foot_contact(side: int, position: Vector3)

const ARM_REACH := 0.94
const FOOT_HEIGHT := 0.085

# --- entradas (preenchidas pelo Player a cada quadro) ---
var aim_point := Vector3.ZERO            ## mundo
var aim_weight := [0.0, 0.0]             ## [esquerda, direita]
var recoil := [0.0, 0.0]
var grip_weight := 0.0                   ## mao esquerda no cabo
var grip_offset := -0.17
var guard_weight := 0.0                  ## guarda parada da arma sobre a animacao de base
var guard_hand := Vector3.ZERO           ## mao direita em relacao ao peito
var guard_blade := Vector3.UP            ## direcao da lamina
var guard_edge := Vector3.BACK           ## direcao do fio
var guard_twist := 0.0                   ## giro do tronco (rad)
var foot_ik := true
var foot_weight := 1.0
var look_point := Vector3.ZERO
var look_weight := 0.0
var spine_pitch := 0.0                   ## inclinacao extra do tronco (rad)
var spine_twist := 0.0
var exclude: Array[RID] = []

var _b := {}
var _len := {}
var _hand_to_socket := []                ## base do soquete relativa a mao
var _grip_ok := 0.0                      ## 1 quando a mao alcanca o cabo sem cruzar o corpo
var _pelvis_drop := 0.0
var _foot_off := [0.0, 0.0]
var _foot_n := [Vector3.UP, Vector3.UP]
var _foot_down := [true, true]
var _ready_ok := false

func _skeleton_changed(_old: Skeleton3D, sk: Skeleton3D) -> void:
	_ready_ok = false
	if sk == null: return
	for n: String in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "weapon_l", "weapon_r"]: _b[n] = sk.find_bone(n)
	for s: String in ["l", "r"]:
		for n: String in ["clavicle", "upperarm", "lowerarm", "hand", "thigh", "calf", "foot", "ball"]: _b[n + "_" + s] = sk.find_bone(n + "_" + s)
	for k: String in _b:
		if _b[k] < 0: return
	_hand_to_socket.clear()
	for s: String in ["l", "r"]:
		var up := _rest(sk, "upperarm_" + s).origin
		var lo := _rest(sk, "lowerarm_" + s).origin
		var ha := _rest(sk, "hand_" + s).origin
		_len["arm_" + s] = [up.distance_to(lo), lo.distance_to(ha)]
		var th := _rest(sk, "thigh_" + s).origin
		var ca := _rest(sk, "calf_" + s).origin
		var fo := _rest(sk, "foot_" + s).origin
		_len["leg_" + s] = [th.distance_to(ca), ca.distance_to(fo)]
		_hand_to_socket.append(_rest(sk, "hand_" + s).affine_inverse() * _rest(sk, "weapon_" + s))
	_ready_ok = true

func _rest(sk: Skeleton3D, n: String) -> Transform3D:
	return sk.get_bone_global_rest(_b[n])

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or not _ready_ok: return
	var inv := sk.global_transform.affine_inverse()
	_torso(sk, inv)
	for i in 2:
		if aim_weight[i] > 0.001: _aim_arm(sk, inv, i)
	if guard_weight > 0.001: _guard(sk)
	if grip_weight > 0.001 and aim_weight[0] < 0.5: _grip(sk, delta)
	else: _grip_ok = 0.0
	_feet(sk, inv, delta)

# --- utilitarios -------------------------------------------------------------------
func _rotate_bone(sk: Skeleton3D, bone: int, q: Quaternion) -> void:
	var g := sk.get_bone_global_pose(bone)
	g.basis = Basis(q) * g.basis
	sk.set_bone_global_pose(bone, g)

static func _swing(from: Vector3, to: Vector3) -> Quaternion:
	if from.length_squared() < 1e-9 or to.length_squared() < 1e-9: return Quaternion.IDENTITY
	var a := from.normalized()
	var b := to.normalized()
	if a.dot(b) < -0.9999: return Quaternion(a.cross(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT).normalized(), PI)
	return Quaternion(a, b)

## IK de dois ossos por posicao; preserva a torcao que veio da animacao.
func _two_bone(sk: Skeleton3D, root_b: int, mid_b: int, end_b: int, l1: float, l2: float, target: Vector3, pole: Vector3) -> void:
	var s := sk.get_bone_global_pose(root_b).origin
	var to := target - s
	var d := clampf(to.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.999)
	var dir := to.normalized()
	var side := (pole - dir * pole.dot(dir))
	side = side.normalized() if side.length_squared() > 1e-6 else dir.cross(Vector3.RIGHT).normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var mid := s + dir * l1 * ca + side * l1 * sqrt(1.0 - ca * ca)
	_rotate_bone(sk, root_b, _swing(sk.get_bone_global_pose(mid_b).origin - s, mid - s))
	var m := sk.get_bone_global_pose(mid_b).origin
	_rotate_bone(sk, mid_b, _swing(sk.get_bone_global_pose(end_b).origin - m, s + dir * d - m))

# --- tronco e cabeca ---------------------------------------------------------------
func _torso(sk: Skeleton3D, inv: Transform3D) -> void:
	var aim: float = maxf(aim_weight[0], aim_weight[1])
	var pitch := spine_pitch
	var twist := spine_twist + guard_twist * smoothstep(0.0, 1.0, guard_weight)
	if aim > 0.001:
		var c := sk.get_bone_global_pose(_b["spine_03"]).origin
		var v := inv * aim_point - c
		pitch -= clampf(atan2(v.y, Vector2(v.x, v.z).length()), -0.9, 0.9) * 0.45 * aim
	if absf(pitch) > 0.001 or absf(twist) > 0.001:
		for n: String in ["spine_01", "spine_02", "spine_03"]:
			_rotate_bone(sk, _b[n], Quaternion(Vector3.RIGHT, pitch / 3.0) * Quaternion(Vector3.UP, twist / 3.0))
	if look_weight > 0.001:
		var h := sk.get_bone_global_pose(_b["head"])
		var to := inv * look_point - h.origin
		var yaw := clampf(atan2(to.x, to.z), -1.05, 1.05)
		var pit := clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.5, 0.5)
		if absf(atan2(to.x, to.z)) > 2.1: yaw = 0.0     # alvo atras: nao forca o pescoco
		var q := Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pit), 0.5 * look_weight)
		_rotate_bone(sk, _b["neck_01"], q)
		_rotate_bone(sk, _b["head"], q)

# --- bracos ------------------------------------------------------------------------
func _aim_arm(sk: Skeleton3D, inv: Transform3D, i: int) -> void:
	var s: String = ["l", "r"][i]
	var w: float = smoothstep(0.0, 1.0, aim_weight[i])
	var sg := 1.0 if i == 0 else -1.0
	var sh := sk.get_bone_global_pose(_b["upperarm_" + s]).origin
	var tgt := inv * aim_point
	# ponto da mao: braco quase esticado, levemente para dentro, recuando no disparo
	var fwd := (tgt - sh).normalized()
	var l: Array = _len["arm_" + s]
	var reach: float = (l[0] + l[1]) * ARM_REACH
	var kick: float = recoil[i]
	var hand := sh + fwd * (reach - 0.10 * kick) + Vector3(-sg * 0.05, 0.02 + 0.06 * kick, 0.0)
	var cur := sk.get_bone_global_pose(_b["hand_" + s])
	var cur_q := cur.basis.get_rotation_quaternion()
	var goal := cur.origin.lerp(hand, w)
	var el := sk.get_bone_global_pose(_b["lowerarm_" + s]).origin - sh
	var pole := el.normalized().lerp(Vector3(sg * 0.75, -0.65, -0.1), w)
	_two_bone(sk, _b["upperarm_" + s], _b["lowerarm_" + s], _b["hand_" + s], l[0], l[1], goal, pole)
	# orientacao: cano (+X do soquete) para o alvo, com o coice levantando a mao
	var x := (tgt - hand).normalized().rotated(Vector3.RIGHT, -0.38 * kick)
	var up := Vector3(sg * 0.10, 1.0, 0.0)
	var z := x.cross(up).normalized()
	var basis_socket := Basis(x, z.cross(x).normalized(), z)
	var want := (basis_socket * (_hand_to_socket[i] as Transform3D).basis.inverse()).get_rotation_quaternion()
	var g := sk.get_bone_global_pose(_b["hand_" + s])
	g.basis = Basis(cur_q.slerp(want, w))
	sk.set_bone_global_pose(_b["hand_" + s], g)

## Guarda da arma: leva a mao direita a um ponto fixo do peito e aponta a lamina.
func _guard(sk: Skeleton3D) -> void:
	var w := smoothstep(0.0, 1.0, guard_weight)
	var by := guard_blade.normalized()
	var bx := (guard_edge - by * guard_edge.dot(by)).normalized()
	var chest := sk.get_bone_global_pose(_b["spine_02"]).origin
	var goal := Transform3D(Basis(bx, by, bx.cross(by)), chest + guard_hand) * (_hand_to_socket[1] as Transform3D).affine_inverse()
	var cur := sk.get_bone_global_pose(_b["hand_r"])
	var el := sk.get_bone_global_pose(_b["lowerarm_r"]).origin - sk.get_bone_global_pose(_b["upperarm_r"]).origin
	var l: Array = _len["arm_r"]
	_two_bone(sk, _b["upperarm_r"], _b["lowerarm_r"], _b["hand_r"], l[0], l[1], cur.origin.lerp(goal.origin, w), el.normalized().lerp(Vector3(-0.75, -0.75, -0.25), w))
	var g := sk.get_bone_global_pose(_b["hand_r"])
	g.basis = Basis(cur.basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(), w))
	sk.set_bone_global_pose(_b["hand_r"], g)

func _grip(sk: Skeleton3D, delta: float) -> void:
	var sword := sk.get_bone_global_pose(_b["weapon_r"])
	var by := sword.basis.y.normalized()
	# soquete esquerdo alinhado ao cabo; a palma fica do lado oposto ao da mao direita
	var goal_socket := Transform3D(Basis(sword.basis.x.normalized(), by, sword.basis.z.normalized()), sword.origin + by * grip_offset)
	var h2s: Transform3D = _hand_to_socket[0]
	var hand_goal := goal_socket * h2s.affine_inverse()
	var cur := sk.get_bone_global_pose(_b["hand_l"])
	var sh := sk.get_bone_global_pose(_b["upperarm_l"]).origin
	var l: Array = _len["arm_l"]
	# escolhe o giro em torno do cabo que deixa a mao mais perto do antebraco
	var best := hand_goal
	var best_score := -INF
	for k in 8:
		var cand := Transform3D(goal_socket.basis.rotated(by, TAU * k / 8.0), goal_socket.origin) * h2s.affine_inverse()
		var fore := (cand.origin - sh).normalized()
		var score := cand.basis.y.normalized().dot(fore) - 0.6 * maxf(0.0, cand.origin.distance_to(sh) - (l[0] + l[1])) * 10.0
		if score > best_score:
			best_score = score
			best = cand
	# so' segura o cabo se alcanca sem atravessar o tronco; senao o braco segue a animacao
	var arm: float = l[0] + l[1]
	var cross := Geometry3D.get_closest_points_between_segments(sh, best.origin, sk.get_bone_global_pose(_b["pelvis"]).origin, sk.get_bone_global_pose(_b["neck_01"]).origin)
	var can := (1.0 - smoothstep(arm * 1.02, arm * 1.28, best.origin.distance_to(sh))) * smoothstep(0.07, 0.14, cross[0].distance_to(cross[1]))
	_grip_ok = lerpf(_grip_ok, can, 1.0 - exp(-22.0 * delta))
	var w := smoothstep(0.0, 1.0, grip_weight) * _grip_ok
	if w < 0.002: return
	var goal := cur.origin.lerp(best.origin, w)
	var el := sk.get_bone_global_pose(_b["lowerarm_l"]).origin - sh
	_two_bone(sk, _b["upperarm_l"], _b["lowerarm_l"], _b["hand_l"], l[0], l[1], goal, el.normalized().lerp(Vector3(0.6, -0.8, -0.1), w * 0.6))
	var g := sk.get_bone_global_pose(_b["hand_l"])
	g.basis = Basis(cur.basis.get_rotation_quaternion().slerp(best.basis.get_rotation_quaternion(), w))
	sk.set_bone_global_pose(_b["hand_l"], g)

# --- pes ---------------------------------------------------------------------------
func _feet(sk: Skeleton3D, inv: Transform3D, delta: float) -> void:
	var xf := sk.global_transform
	var hits := [0.0, 0.0]
	var on := foot_ik and foot_weight > 0.01 and is_inside_tree()
	var space := sk.get_world_3d().direct_space_state if on else null
	for i in 2:
		var s: String = ["l", "r"][i]
		var ball := sk.get_bone_global_pose(_b["ball_" + s]).origin
		# contato: o antepe cruzou a altura de apoio (gera som de passo)
		var down := ball.y < 0.055
		if down and not _foot_down[i]: foot_contact.emit(i, xf * ball)
		_foot_down[i] = down
		if not on: continue
		var foot := sk.get_bone_global_pose(_b["foot_" + s]).origin
		var p := xf * Vector3(foot.x, 0.0, foot.z)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.55, p + Vector3.DOWN * 0.50, 1, exclude)
		var r := space.intersect_ray(q)
		var off := 0.0
		var n := Vector3.UP
		if r:
			off = clampf((r.position as Vector3).y - p.y, -0.42, 0.42)
			n = r.normal
			if n.y < 0.6: n = Vector3.UP
		var k := 1.0 - exp(-16.0 * delta)
		_foot_off[i] = lerpf(_foot_off[i], off, k)
		# lerp, nao slerp: entre duas normais quase iguais o eixo do slerp perde precisao e o motor acusa erro a cada quadro
		_foot_n[i] = (_foot_n[i] as Vector3).lerp(n, k).normalized()
		hits[i] = _foot_off[i]
	var w := foot_weight if on else 0.0
	_pelvis_drop = lerpf(_pelvis_drop, minf(minf(hits[0], hits[1]), 0.0) * w, 1.0 - exp(-12.0 * delta))
	if absf(_pelvis_drop) < 0.002 and absf(hits[0]) < 0.004 and absf(hits[1]) < 0.004: return
	var pel := sk.get_bone_global_pose(_b["pelvis"])
	var before := [sk.get_bone_global_pose(_b["foot_l"]), sk.get_bone_global_pose(_b["foot_r"])]
	pel.origin.y += _pelvis_drop
	sk.set_bone_global_pose(_b["pelvis"], pel)
	for i in 2:
		var s: String = ["l", "r"][i]
		var f: Transform3D = before[i]
		var l: Array = _len["leg_" + s]
		var knee := sk.get_bone_global_pose(_b["calf_" + s]).origin - sk.get_bone_global_pose(_b["thigh_" + s]).origin
		_two_bone(sk, _b["thigh_" + s], _b["calf_" + s], _b["foot_" + s], l[0], l[1], f.origin + Vector3(0, float(hits[i]) * w, 0), knee.normalized() * 0.4 + Vector3(0, 0, 1))
		var planted := clampf(1.0 - (f.origin.y - FOOT_HEIGHT) / 0.16, 0.0, 1.0) * w
		var nl := (inv.basis * (_foot_n[i] as Vector3)).normalized()
		var g := sk.get_bone_global_pose(_b["foot_" + s])
		g.basis = Basis(Quaternion.IDENTITY.slerp(_swing(Vector3.UP, nl), planted)) * f.basis
		sk.set_bone_global_pose(_b["foot_" + s], g)
