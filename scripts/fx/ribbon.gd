class_name Ribbon
extends MeshInstance3D
## Rastro de um projetil: fita virada para a camera que passa pelos ultimos pontos.

var _pts := PackedVector3Array()
var _max := 14
var _width := 0.1
var _im := ImmediateMesh.new()

static func new_in(parent: Node, mat: Material) -> Ribbon:
	var r := Ribbon.new()
	r.mesh = r._im
	r.material_override = mat
	r.layers = 4
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.custom_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 60, 120))
	r.visible = false
	parent.add_child(r)
	return r

func begin(color: Color, width: float, points: int) -> void:
	global_transform = Transform3D.IDENTITY
	_pts.clear()
	_max = points
	_width = width
	set_instance_shader_parameter(&"tint", color)
	set_instance_shader_parameter(&"life", 1.0)

func push(p: Vector3) -> void:
	if _pts.size() > 0 and _pts[-1].distance_squared_to(p) < 0.0009: return
	_pts.append(p)
	if _pts.size() > _max: _pts.remove_at(0)

func wipe() -> void:
	_pts.clear()
	_im.clear_surfaces()

func _process(_d: float) -> void:
	_im.clear_surfaces()
	var n := _pts.size()
	if n < 2 or not visible: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var eye := cam.global_position
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n:
		var d := (_pts[mini(i + 1, n - 1)] - _pts[maxi(i - 1, 0)])
		var side := d.cross(eye - _pts[i]).normalized() * _width * (0.25 + 0.75 * float(i) / (n - 1))
		for j in 2:
			_im.surface_set_uv(Vector2(float(i) / (n - 1), j))
			_im.surface_add_vertex(_pts[i] + side * (1.0 if j == 0 else -1.0))
	_im.surface_end()
