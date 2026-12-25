@tool
extends EditorScenePostImport
## Pos-importacao: troca os materiais do glTF pelos materiais do projeto (res://materials/<nome>.tres)
## e aplica convencoes de nome (loops de animacao, colisao simples).

const LOOPS := ["idle_a", "idle_subtle", "idle_sword", "idle_foldarms", "walk", "walk_relaxed", "walk_backwards", "strafe_left", "strafe_right", "jog", "sprint", "run_anime",
	"crouch_idle", "crouch_walk", "jump_air", "ninjajump_idle", "freefall", "wall_run", "ledge_hang", "climb_wall", "slide", "polearm_idle", "polearm_run", "one_hand_weapon_idle",
	"staff_spin", "cast_hold", "grasp_hold", "levitate", "claw_idle", "charge_up", "pistol_aim_neutral", "pistol_idle", "pistol_idle_aim", "pistol_walk"]

## Clipes repetidos dos inimigos (assets/monsters/*_anims.glb).
const MONSTER_LOOPS := ["idle", "guard", "walk", "jog", "run", "charge", "frenzy", "dart", "sneak", "polearm_run", "spear_idle", "spear_run", "strafe_left", "strafe_right", "walk_backwards", "channel", "dizzy", "power"]

## Clipes com deslocamento proprio: quem move o corpo e' o jogo, entao o quadril fica no lugar.
## [y minimo, y maximo, altura maxima, correcao de y] no espaco do osso raiz (-y = frente, z = cima)
const IN_PLACE := {"sword_dash_rm": [-0.22, 0.33, 9.0, 0.0], "backflip": [-0.12, 0.10, 1.0, 0.0], "land_three_point": [-0.05, 0.05, 1.0, -0.55]}

func _in_place(an: Animation, lim: Array) -> void:
	for t in an.get_track_count():
		if an.track_get_type(t) != Animation.TYPE_POSITION_3D or not String(an.track_get_path(t)).ends_with(":pelvis"): continue
		for k in an.track_get_key_count(t):
			var v: Vector3 = an.track_get_key_value(t, k)
			v.y = clampf(v.y + float(lim[3]), lim[0], lim[1])
			v.z = minf(v.z, lim[2])
			an.track_set_key_value(t, k, v)

## Guarda de duas maos: a pose inicial do golpe vertical, com respiracao e um leve balanco do tronco.
## [osso, giro lateral x (graus), giro vertical y (graus), atraso no ciclo]
const BREATH := [["spine_01", 0.7, 0.9, 0.0], ["spine_02", -1.1, 0.5, 0.05], ["spine_03", -1.3, 0.4, 0.10], ["neck_01", 1.2, -0.9, 0.14], ["head", 0.6, -0.9, 0.18],
	["clavicle_l", -1.4, 0.0, 0.10], ["clavicle_r", -1.4, 0.0, 0.10], ["upperarm_l", 1.6, 0.0, 0.22], ["upperarm_r", 1.6, 0.0, 0.22]]

func _breathing_idle(src: Animation, sk: Skeleton3D) -> Animation:
	const LEN := 3.8
	const KEYS := 16
	var out := Animation.new()
	out.length = LEN
	out.loop_mode = Animation.LOOP_LINEAR
	for t in src.get_track_count():
		var type := src.track_get_type(t)
		var path := src.track_get_path(t)
		var v: Variant = src.track_get_key_value(t, 0)
		var id := out.add_track(type)
		out.track_set_path(id, path)
		var move: Array = []
		if type == Animation.TYPE_ROTATION_3D:
			for b: Array in BREATH:
				if String(path).ends_with(":" + String(b[0])): move = b
		if move.is_empty():
			out.track_insert_key(id, 0.0, v)
			continue
		var bone := sk.find_bone(move[0])
		var rest := sk.get_bone_global_rest(bone).basis.get_rotation_quaternion().inverse()
		var ax := rest * Vector3.RIGHT
		var ay := rest * Vector3.UP
		for k in KEYS + 1:
			var ph := TAU * (float(k) / KEYS - float(move[3]))
			var q := Quaternion(ax.normalized(), deg_to_rad(float(move[1])) * sin(ph)) * Quaternion(ay.normalized(), deg_to_rad(float(move[2])) * sin(ph * 1.0 + 1.1))
			out.track_insert_key(id, LEN * k / KEYS, (v as Quaternion) * q)
	return out

func _post_import(scene: Node) -> Object:
	_walk(scene)
	return scene

func _walk(n: Node) -> void:
	if n is MeshInstance3D and n.mesh:
		var m: Mesh = n.mesh
		for i in m.get_surface_count():
			var mat := m.surface_get_material(i)
			if mat == null: continue
			var key: String = mat.resource_name if mat.resource_name != "" else m.surface_get_name(i)
			key = key.get_slice(".", 0)
			var path := "res://materials/%s.tres" % key
			if ResourceLoader.exists(path): m.surface_set_material(i, load(path))
	elif n is AnimationPlayer:
		for a in n.get_animation_list():
			var an: Animation = n.get_animation(a)
			if IN_PLACE.has(String(a)): _in_place(an, IN_PLACE[String(a)])
			an.loop_mode = Animation.LOOP_LINEAR if String(a) in (MONSTER_LOOPS if get_source_file().contains("/monsters/") else LOOPS) else Animation.LOOP_NONE
		if n.has_animation("two_handed_overhead_slam"):
			var sk := n.get_parent().find_children("*", "Skeleton3D", true, false)
			if not sk.is_empty(): n.get_animation_library("").add_animation("idle_two_hand", _breathing_idle(n.get_animation("two_handed_overhead_slam"), sk[0]))
	for c in n.get_children(): _walk(c)
