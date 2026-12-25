class_name HeroVisual
extends Node3D
## Parte visual do protagonista: malhas modulares, roupas, armas nos soquetes, cabelo e tecido com fisica.
## Nao conhece regras de jogo; quem decide o que mostrar e' o Player.

enum Item { SHIRT = 1, TERNO = 2, COAT = 4, TROUSERS = 8, BOOTS = 16, GLOVES = 32 }

const HERO := preload("res://assets/hero/hero.glb")
const ANIMS := preload("res://assets/hero/hero_anims.glb")
const MAGIC_ANIMS := preload("res://assets/hero/hero_magic_anims.glb")
const WEAPONS := preload("res://assets/weapons/weapons.glb")
const STAFF := preload("res://assets/weapons/mage_staff.glb")
const HANDS := preload("res://assets/weapons/mage_hands.glb")
const STAFF_SCALE := 0.88
const DYNAMIC_LAYER := 4                 ## fora da sonda de reflexao; ainda projeta sombra da lua

## Catalogo de aparencia do prototipo original (js/equipment.js), agora de verdade.
const CATALOG := {
	"hair": [["careca", "Careca"], ["short", "Cabelo Curto"], ["mid", "Cabelo Médio"], ["long", "Cabelo Longo"]],
	"chest": [["nenhum", "Sem Camisa"], ["camisa", "Camisa Aberta"], ["terno", "Terno"], ["sobretudo", "Sobretudo"]],
	"legs": [["cueca", "Cueca"], ["calca", "Calça Social"]],
	"boots": [[false, "Descalço"], [true, "Botas Urbanas"]],
	"gloves": [[false, "Sem Luvas"], [true, "Luvas"]],
}
const DEFAULT_LOOK := {"hair": "long", "chest": "camisa", "legs": "calca", "boots": true, "gloves": false, "holster": true}

var skeleton: Skeleton3D
var anim: AnimationPlayer
var rig: ProceduralRig
var look := DEFAULT_LOOK.duplicate()
var parts: Array[Dictionary] = []
var visible_meshes: Array[MeshInstance3D] = []
var hand_sword: MeshInstance3D
var back_sword: MeshInstance3D
var hand_guns: Array[MeshInstance3D] = []      ## [esquerda preta, direita cromada]
var holster_guns: Array[MeshInstance3D] = []
var hand_staff: MeshInstance3D
var back_staff: MeshInstance3D
var ring: MeshInstance3D                       ## anel e correntes na mao esquerda
var glove: MeshInstance3D                      ## manopla na mao direita
var class_id: StringName = &"guerreiro"

var _meshes := {}
var _hair_springs: SpringBoneSimulator3D
var _coat_springs: SpringBoneSimulator3D
var _tail_springs: SpringBoneSimulator3D

func _ready() -> void:
	var h := HERO.instantiate()
	add_child(h)
	skeleton = h.get_node("HeroRig/Skeleton3D")
	_setup_animations(h)
	for m: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false):
		var n := String(m.name).split("__h")
		m.layers = DYNAMIC_LAYER
		parts.append({"node": m, "id": n[0], "hide": int(n[1]) if n.size() > 1 else 0})
	rig = ProceduralRig.new()
	rig.name = "RigProcedural"
	skeleton.add_child(rig)
	_setup_weapons()
	_setup_springs()
	dress(look)

func _setup_animations(h: Node) -> void:
	var a := ANIMS.instantiate()
	var src: AnimationPlayer = a.get_node("AnimationPlayer")
	anim = AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	var lib := src.get_animation_library(&"")
	var extra := MAGIC_ANIMS.instantiate()
	var magic := (extra.get_node("AnimationPlayer") as AnimationPlayer).get_animation_library(&"")
	for id in magic.get_animation_list():
		if not lib.has_animation(id): lib.add_animation(id, magic.get_animation(id))
	extra.free()
	anim.add_animation_library(&"", lib)
	h.add_child(anim)
	anim.root_node = anim.get_path_to(h)
	anim.playback_default_blend_time = 0.15
	a.free()

# --- roupas --------------------------------------------------------------------
func dress(o: Dictionary) -> void:
	look = o.duplicate()
	var on := {"body": true, "eyes": true, "brow": true, "lash": true}
	var bits := 0
	match String(o.chest):
		"camisa":
			on["shirt"] = true
			bits |= Item.SHIRT
		"terno":
			on["terno"] = true
			bits |= Item.TERNO
		"sobretudo":
			on["shirt"] = true
			on["coat"] = true
			bits |= Item.SHIRT | Item.COAT
	if o.legs == "calca":
		on["trousers"] = true
		bits |= Item.TROUSERS
	else:
		on["briefs"] = true
	if o.boots:
		on["boots"] = true
		bits |= Item.BOOTS
	var mage := class_id == &"mago"
	if o.gloves and not mage:                # a manopla e o anel ocupam as maos do mago
		on["gloves"] = true
		bits |= Item.GLOVES
	if o.hair != "careca": on["hair_" + String(o.hair)] = true
	if o.holster and not mage: on["holster"] = true
	visible_meshes.clear()
	for p in parts:
		var vis: bool = on.has(p.id) and (int(p.hide) & bits) == 0
		p.node.visible = vis
		if vis: visible_meshes.append(p.node)
	if _hair_springs: _hair_springs.active = o.hair in ["long", "mid"]
	if _coat_springs: _coat_springs.active = o.chest == "sobretudo"
	if _tail_springs: _tail_springs.active = o.chest == "terno"

# --- armas ---------------------------------------------------------------------
func _socket(bone: String) -> BoneAttachment3D:
	var at := BoneAttachment3D.new()
	at.name = "Soquete_" + bone
	skeleton.add_child(at)
	at.bone_name = bone
	return at

func _weapon_node(parent: Node, mesh_name: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _meshes.get(mesh_name)
	m.layers = DYNAMIC_LAYER
	parent.add_child(m)
	return m

func _setup_weapons() -> void:
	var w := WEAPONS.instantiate()
	for m: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false): _meshes[String(m.name)] = m.mesh
	w.free()
	hand_sword = _weapon_node(_socket("weapon_r"), "sword_2m")
	back_sword = _weapon_node(_socket("back_weapon"), "sword_2m")
	hand_guns = [_weapon_node(_socket("weapon_l"), "pistol_black"), _weapon_node(hand_sword.get_parent(), "pistol_chrome")]
	holster_guns = [_weapon_node(_socket("holster_l"), "pistol_black"), _weapon_node(_socket("holster_r"), "pistol_chrome")]
	for g in hand_guns: g.visible = false
	hand_sword.visible = false
	_setup_foci()

## Focos do mago: o cajado vai em soquete; anel e manopla sao malhas presas aos ossos dos dedos.
func _setup_foci() -> void:
	var s := STAFF.instantiate()
	var mesh: Mesh = (s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	s.free()
	_meshes["cajado"] = mesh
	hand_staff = _weapon_node(hand_sword.get_parent(), "cajado")
	back_staff = _weapon_node(back_sword.get_parent(), "cajado")
	var base := load("res://materials/weapon.tres") as ShaderMaterial
	var dye := func(c: Color) -> ShaderMaterial:
		var m := base.duplicate() as ShaderMaterial
		m.set_shader_parameter(&"rune_color", c)
		return m
	var moon: ShaderMaterial = dye.call(Color(0.42, 0.62, 1.0))
	for m: MeshInstance3D in [hand_staff, back_staff]:
		m.material_override = moon
		m.scale = Vector3.ONE * STAFF_SCALE
		m.visible = false
	# nas costas a lua fica sobre o ombro direito, com a haste mais em pe' que a espada e rente ao corpo
	var lean := Basis(Vector3.BACK, deg_to_rad(18.0))
	var lay := Basis(lean.x, deg_to_rad(-9.0)) * lean
	back_staff.transform = Transform3D(lay * Basis(Vector3.BACK, PI).scaled(Vector3.ONE * STAFF_SCALE), lay.y * 0.42 - Vector3(0, 0, 0.03))
	var h := HANDS.instantiate()
	for m: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
		var id := String(m.name)
		m.get_parent().remove_child(m)
		m.owner = null
		skeleton.add_child(m)
		m.skeleton = NodePath("..")
		m.layers = DYNAMIC_LAYER
		m.visible = false
		if id.begins_with("luva"):
			glove = m
			m.material_override = dye.call(Color(0.52, 0.20, 1.0))
		else:
			ring = m
			m.material_override = dye.call(Color(1.0, 0.05, 0.10))
	h.free()

## Mostra o equipamento da classe. Quem alterna mao e costas a cada quadro e' o kit de combate.
func set_loadout(c: StringName, w: WeaponData) -> void:
	class_id = c
	var mage := c == &"mago"
	if not mage: set_sword(w.mesh_name)
	for m: MeshInstance3D in [hand_sword, back_sword, hand_staff, back_staff] + hand_guns + holster_guns: m.visible = false
	ring.visible = mage
	glove.visible = mage
	dress(look)

## Ponto de onde sai a magia de cada foco.
func focus_point(id: StringName) -> Vector3:
	match id:
		&"staff": return hand_staff.global_transform * Vector3(0, 0.985, 0)
		&"ring": return bone_position(&"middle_01_l")
	return bone_position(&"middle_01_r")

func set_sword(mesh_name: String) -> void:
	hand_sword.mesh = _meshes.get(mesh_name)
	back_sword.mesh = _meshes.get(mesh_name)

## A lamina como ela aparece na tela neste quadro (sobe em +Y a partir do punho): a pose atual
## sobre o corpo interpolado. So' vale depois de `skeleton_updated`; antes, a pose e' a do quadro anterior.
func blade_transform() -> Transform3D:
	var body := get_parent_node_3d()
	return body.get_global_transform_interpolated() * body.global_transform.affine_inverse() * hand_sword.global_transform

## Do punho ate' a ponta da lamina (m).
func blade_reach() -> float:
	return hand_sword.mesh.get_aabb().end.y

func muzzle(side: int) -> Vector3:
	return hand_guns[side].global_transform * Vector3(0.21, 0.065, 0.0)

func bone_position(bone: StringName) -> Vector3:
	var b := skeleton.find_bone(bone)
	return skeleton.global_transform * skeleton.get_bone_global_pose(b).origin if b >= 0 else global_position

# --- cabelo, sobretudo e abas do terno -------------------------------------------
func _capsule(parent: Node, bone: String, radius: float, height: float, offset: Vector3) -> void:
	var c := SpringBoneCollisionCapsule3D.new()
	c.bone_name = bone
	c.radius = radius
	c.height = height
	c.position_offset = offset
	parent.add_child(c)

func _spring(id: String) -> SpringBoneSimulator3D:
	var s := SpringBoneSimulator3D.new()
	s.name = id
	skeleton.add_child(s)
	return s

func _chain(s: SpringBoneSimulator3D, i: int, root_bone: String, end_bone: String, stiffness: float, drag: float, gravity: float, radius: float) -> void:
	s.set_root_bone_name(i, root_bone)
	s.set_end_bone_name(i, end_bone)
	s.set_extend_end_bone(i, true)
	s.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
	s.set_end_bone_length(i, 0.08)
	s.set_radius(i, radius)
	s.set_stiffness(i, stiffness)
	s.set_drag(i, drag)
	s.set_gravity(i, gravity)
	s.set_gravity_direction(i, Vector3.DOWN)
	s.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_WORLD_ORIGIN)
	s.set_enable_all_child_collisions(i, true)

func _setup_springs() -> void:
	_hair_springs = _spring("Cabelo")
	_hair_springs.setting_count = 7
	for i in 7: _chain(_hair_springs, i, "hair_%d_0" % i, "hair_%d_2" % i, 1.5, 0.45, 0.55, 0.02)
	# os ossos do cabelo correm uns 5 cm a frente da superficie dos fios: a colisao fica por dentro da camisa
	_capsule(_hair_springs, "neck_01", 0.066, 0.24, Vector3(0, 0.03, 0.0))
	_capsule(_hair_springs, "spine_03", 0.095, 0.38, Vector3(0, 0.10, 0.036))
	_capsule(_hair_springs, "head", 0.095, 0.22, Vector3(0, 0.07, 0.01))
	_coat_springs = _spring("Sobretudo")
	_coat_springs.setting_count = 8
	for i in 8: _chain(_coat_springs, i, "coat_%d_0" % i, "coat_%d_3" % i, 1.1, 0.5, 0.8, 0.03)
	_tail_springs = _spring("AbasTerno")
	_tail_springs.setting_count = 2
	_chain(_tail_springs, 0, "tail_l_0", "tail_l_2", 1.4, 0.45, 0.6, 0.02)
	_chain(_tail_springs, 1, "tail_r_0", "tail_r_2", 1.4, 0.45, 0.6, 0.02)
	for s: SpringBoneSimulator3D in [_coat_springs, _tail_springs]:
		for side: String in ["l", "r"]:
			_capsule(s, "thigh_" + side, 0.105, 0.56, Vector3(0, 0.24, 0))
			_capsule(s, "calf_" + side, 0.080, 0.50, Vector3(0, 0.22, 0))
		_capsule(s, "pelvis", 0.150, 0.34, Vector3(0, 0.02, 0))
