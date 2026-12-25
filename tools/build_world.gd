extends SceneTree
## Monta a praca (res://scenes/world.tscn) a partir das malhas importadas.
## Uso: godot --headless --path . -s res://tools/build_world.gd
## O resultado e' uma cena comum: pode ser aberta e editada livremente no editor.
## Convencao: norte = -Z (catedral), unidades em metros.

const ENV := "res://assets/env/"
const PROPS := "res://assets/env/props/"
const BLUE := Color("99b8ff")
const AMBER := Color("ffc680")
const RED := Color("ff5a6a")
const LAYER_WORLD := 1
const LAYER_CAMERA := 8   # bit 4: so' volumes grandes empurram a camera
const LAYER_LATCH := 16   # bit 5: paredes onde da' para se agarrar

var root_node: Node3D
var body: StaticBody3D
var props: Node3D
var lights: Node3D
var cache := {}

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/env/meshes"))
	root_node = Node3D.new()
	root_node.name = "World"
	root_node.set_script(load("res://scripts/world/world.gd"))
	var statics := group("Cenario")
	props = group("Aderecos")
	lights = group("Luzes")
	body = StaticBody3D.new()
	body.name = "Colisao"
	body.collision_layer = LAYER_WORLD
	add(root_node, body)
	_environment()
	_ground(statics)
	_buildings(statics)
	_cathedral(statics)
	_street(statics)
	_props()
	_weather()
	_markers()
	var ps := PackedScene.new()
	var err := ps.pack(root_node)
	if err == OK: err = ResourceSaver.save(ps, "res://scenes/world.tscn")
	print("world.tscn: ", "ok" if err == OK else "ERRO %d" % err, " | nos: ", root_node.find_children("*", "", true, false).size())
	root_node.free()
	cache.clear()
	quit(0 if err == OK else 1)

# --- utilitarios -----------------------------------------------------------
func add(parent: Node, n: Node) -> Node:
	parent.add_child(n)
	n.owner = root_node
	return n

func group(id: String) -> Node3D:
	var g := Node3D.new()
	g.name = id
	root_node.add_child(g)
	g.owner = root_node
	return g

func meshes(path: String) -> Dictionary:
	if not cache.has(path):
		var d := {}
		var s: Node = (load(path) as PackedScene).instantiate()
		for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			# cada malha vira um .res binario proprio: a cena fica leve e legivel
			var out := "res://assets/env/meshes/%s.res" % String(m.name).to_lower()
			ResourceSaver.save(m.mesh, out, ResourceSaver.FLAG_COMPRESS)
			d[String(m.name)] = ResourceLoader.load(out, "ArrayMesh", ResourceLoader.CACHE_MODE_REPLACE)
		cache[path] = d
		s.free()
	return cache[path]

func mesh_at(parent: Node, path: String, id: String, pos: Vector3, rot_y := 0.0, scl := Vector3.ONE, node_name := "") -> MeshInstance3D:
	var d := meshes(path)
	if id == "": id = d.keys()[0]
	assert(d.has(id), "malha %s nao existe em %s" % [id, path])
	var m := MeshInstance3D.new()
	m.name = node_name if node_name != "" else id
	m.mesh = d[id]
	m.position = pos
	m.rotation.y = deg_to_rad(rot_y)
	m.scale = scl
	parent.add_child(m, true)
	m.owner = root_node
	return m

func col(shape: Shape3D, pos: Vector3, rot := Vector3.ZERO, extra_layers := 0, id := "") -> void:
	var target := body
	if extra_layers:
		var key := "Colisao%d" % extra_layers
		target = root_node.get_node_or_null(key)
		if target == null:
			target = StaticBody3D.new()
			target.name = key
			target.collision_layer = LAYER_WORLD | extra_layers
			add(root_node, target)
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = pos
	c.rotation_degrees = rot
	c.name = id if id != "" else "Forma"
	target.add_child(c, true)
	c.owner = root_node

func box(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b

func cyl(r: float, h: float) -> CylinderShape3D:
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	return c

func wedge(points: PackedVector3Array) -> ConvexPolygonShape3D:
	var c := ConvexPolygonShape3D.new()
	c.points = points
	return c

# --- ceu, neblina, lua ------------------------------------------------------
func _environment() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("noise_tex", load("res://assets/fx/noise.png"))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY       # uma vez, no carregamento
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 0.35
	e.ambient_light_color = Color(0.30, 0.38, 0.60)
	e.ambient_light_energy = 0.62
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.15
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.1
	e.fog_enabled = true
	e.fog_light_color = Color(0.10, 0.13, 0.22)
	e.fog_light_energy = 0.55
	e.fog_density = 0.007
	e.fog_sky_affect = 0.15
	e.fog_height = 1.0
	e.fog_height_density = 0.035
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.0065
	e.volumetric_fog_albedo = Color(0.72, 0.80, 0.95)
	e.volumetric_fog_emission = Color(0.012, 0.016, 0.030)
	e.volumetric_fog_length = 56.0
	e.volumetric_fog_anisotropy = 0.45
	e.volumetric_fog_ambient_inject = 0.2
	e.ssao_enabled = true
	e.ssao_radius = 1.2
	e.ssao_intensity = 2.2
	e.ssr_enabled = true
	e.ssr_max_steps = 48
	e.ssr_fade_in = 0.12
	e.ssr_fade_out = 2.0
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.06
	e.adjustment_saturation = 1.08
	ResourceSaver.save(e, "res://scenes/env_night.tres")
	var we := WorldEnvironment.new()
	we.name = "Ambiente"
	we.environment = load("res://scenes/env_night.tres")
	add(root_node, we)
	var moon := DirectionalLight3D.new()
	moon.name = "Lua"
	moon.light_color = Color(0.58, 0.70, 1.0)
	moon.light_energy = 1.15
	moon.light_angular_distance = 0.6
	moon.light_volumetric_fog_energy = 0.35
	moon.shadow_enabled = true
	moon.shadow_blur = 1.2
	moon.shadow_caster_mask = 5          # camada 2 (predios) nao encobre a lua: a praca fica legivel
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 32.0
	moon.directional_shadow_split_1 = 0.28
	moon.position = Vector3(-14, 20, -32)
	add(root_node, moon)
	moon.look_at_from_position(Vector3(-0.42, 0.60, -0.82) * 30.0, Vector3.ZERO)
	var rim := DirectionalLight3D.new()
	rim.name = "ContraluzRubra"
	rim.light_color = Color("b8485c")
	rim.light_energy = 0.28
	rim.light_volumetric_fog_energy = 0.0
	rim.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add(root_node, rim)
	rim.look_at_from_position(Vector3(0.75, 0.42, 0.55) * 30.0, Vector3.ZERO)
	var probe := ReflectionProbe.new()
	probe.name = "Sonda"
	probe.position = Vector3(0, 3.0, -1)
	probe.size = Vector3(38.4, 34, 50)
	probe.origin_offset = Vector3(0, -0.6, 0)
	probe.box_projection = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.cull_mask = 0xFFFFB               # camada 3 = dinamicos, fora da sonda
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.max_distance = 90.0
	probe.intensity = 1.0
	probe.mesh_lod_threshold = 4.0
	add(root_node, probe)

# --- chao, calcadas e muros ---------------------------------------------------
func _ground(g: Node3D) -> void:
	var mat: Material = load("res://materials/ground.tres")
	# 3 x 4 placas: cada uma recebe so' as luzes proximas (limite do renderizador Compatibility)
	for ix in 3:
		for iz in 4:
			var pm := PlaneMesh.new()
			pm.size = Vector2(26.2 / 3.0, 11.4)
			pm.material = mat
			var m := MeshInstance3D.new()
			m.name = "Chao_%d%d" % [ix, iz]
			m.mesh = pm
			m.position = Vector3((ix - 1) * 26.2 / 3.0, 0, -18.2 + 5.7 + iz * 11.4)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.add_child(m)
			m.owner = root_node
	for s: String in ["sidewalk", "walls", "cables", "skyline"]:
		var m := mesh_at(g, ENV + "street.glb", s, Vector3.ZERO)
		if s != "walls": m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = 2 if s != "sidewalk" else 1
	col(box(Vector3(90, 1, 110)), Vector3(0, -0.5, 0), Vector3.ZERO, LAYER_CAMERA, "Chao")
	for s: float in [-1.0, 1.0]:
		col(box(Vector3(6.4, 0.16, 50.4)), Vector3(s * 16.2, 0.08, 0.4), Vector3.ZERO, 0, "Calcada")
		col(box(Vector3(11.4, 0.16, 6.0)), Vector3(s * 7.3, 0.08, 23.0), Vector3.ZERO, 0, "CalcadaSul")
		# rampas invisiveis no meio-fio: o personagem sobe sem tropecar
		var x0 := 12.62 * s
		var x1 := 13.02 * s
		col(wedge([Vector3(x0, 0, -17.8), Vector3(x1, 0, -17.8), Vector3(x1, 0.16, -17.8), Vector3(x0, 0, 20.0), Vector3(x1, 0, 20.0), Vector3(x1, 0.16, 20.0)]), Vector3.ZERO, Vector3.ZERO, 0, "RampaMeioFio")
		var a := 1.62 * s
		var b := 13.0 * s
		col(wedge([Vector3(a, 0, 19.60), Vector3(a, 0, 20.02), Vector3(a, 0.16, 20.02), Vector3(b, 0, 19.60), Vector3(b, 0, 20.02), Vector3(b, 0.16, 20.02)]), Vector3.ZERO, Vector3.ZERO, 0, "RampaMeioFioSul")
		for z: float in [-7.5, 7.5]: col(box(Vector3(0.6, 9, 3.4)), Vector3(s * 21.5, 4.5, z), Vector3.ZERO, LAYER_CAMERA | LAYER_LATCH, "MuroBeco")
		col(box(Vector3(0.6, 9, 5)), Vector3(s * 19.7, 4.5, -23.2), Vector3.ZERO, LAYER_CAMERA | LAYER_LATCH, "MuroNorte")
		col(box(Vector3(3.4, 9, 0.6)), Vector3(s * 17.9, 4.5, 21.8), Vector3.ZERO, LAYER_CAMERA | LAYER_LATCH, "MuroSul")
		col(box(Vector3(0.9, 9, 0.9)), Vector3(s * 1.95, 4.5, 25.45), Vector3.ZERO, LAYER_CAMERA, "PilarPortao")
	col(box(Vector3(4, 9, 0.4)), Vector3(0, 4.5, 25.55), Vector3.ZERO, LAYER_CAMERA, "Portao")

func _buildings(g: Node3D) -> void:
	var list := [["w1", -19.0, -15.0, 90.0], ["w2", -19.0, 0.0, 90.0], ["w3", -19.0, 15.0, 90.0], ["e1", 19.0, -15.0, -90.0], ["e2", 19.0, 0.0, -90.0], ["e3", 19.0, 15.0, -90.0], ["s1", -9.6, 22.0, 180.0], ["s2", 9.6, 22.0, 180.0]]
	for b: Array in list:
		var m := mesh_at(g, ENV + "bld_%s.glb" % b[0], "", Vector3(b[1], 0, b[2]), b[3], Vector3.ONE, "Predio_%s" % String(b[0]).to_upper())
		m.layers = 2
		m.lod_bias = 0.8
		var w := 15.4 if String(b[0]).begins_with("s") else 12.4
		var c := Vector3(b[1], 0, b[2]) + Vector3(0, 0, -2.85).rotated(Vector3.UP, deg_to_rad(b[3]))
		col(box(Vector3(w, 26, 6.1)), c + Vector3(0, 13, 0), Vector3(0, b[3], 0), LAYER_CAMERA | LAYER_LATCH, "Predio_%s" % b[0])
	for fe: Array in [[-19.0, 0.2, 90.0, 0.0], [19.0, 14.6, -90.0, 0.0]]:
		mesh_at(g, ENV + "street.glb", "fire_escape", Vector3(fe[0], fe[3], fe[1]), fe[2]).layers = 2

func _cathedral(g: Node3D) -> void:
	var o := Vector3(0, 0, -24)
	var m := mesh_at(g, ENV + "cathedral.glb", "", o, 0.0, Vector3.ONE, "Catedral")
	m.layers = 2
	# portas escaneadas nos tres portais
	for s: float in [-1.0, 1.0]:
		mesh_at(g, PROPS + "large_castle_door.glb", "", o + Vector3(s * 1.04, 0.78, -2.06), 0.0, Vector3(-1.04 * s, 1.22, 1.0), "PortaCentral").layers = 2
		for q: float in [-1.0, 1.0]:
			mesh_at(g, PROPS + "large_castle_door.glb", "", o + Vector3(s * 11.0 + q * 0.84, 0.78, 0.40), 0.0, Vector3(-0.84 * q, 0.92, 0.9), "PortaLateral").layers = 2
		mesh_at(g, ENV + "street.glb", "pedestal", Vector3(s * 5.0, 0, -16.6)).layers = 1
		var st := mesh_at(g, PROPS + "gothic_statue.glb", "", Vector3(s * 5.0, 1.47, -16.75), -14.0 * s, Vector3(1.22 * -s, 1.22, 1.22), "Estatua")
		st.layers = 1
		col(cyl(0.95, 3.4), Vector3(s * 5.0, 1.7, -16.6), Vector3.ZERO, 0, "Estatua")
		_brazier(Vector3(s * 3.55, 0.8, -21.5), s)
	# degraus: rampa unica
	col(wedge([Vector3(-15.2, 0, -17.55), Vector3(15.2, 0, -17.55), Vector3(-15.2, 0, -20.3), Vector3(15.2, 0, -20.3), Vector3(-15.2, 0.8, -20.3), Vector3(15.2, 0.8, -20.3)]), Vector3.ZERO, Vector3.ZERO, 0, "Escadaria")
	col(box(Vector3(30.4, 0.8, 8)), Vector3(0, 0.4, -24.3), Vector3.ZERO, LAYER_CAMERA, "Adro")
	for s: float in [-1.0, 1.0]:
		col(box(Vector3(5.2, 30, 3)), Vector3(s * 5.35, 15, -25.4), Vector3.ZERO, LAYER_CAMERA | LAYER_LATCH, "Nave")
		col(box(Vector3(7.9, 40, 7)), Vector3(s * 11.0, 20, -26.45), Vector3.ZERO, LAYER_CAMERA | LAYER_LATCH, "Torre")
		for x: float in [7.2, 14.8]: col(box(Vector3(1.3, 20, 1.6)), Vector3(s * x, 10, -22.45), Vector3.ZERO, LAYER_CAMERA, "Contraforte")
	col(box(Vector3(5.6, 30, 1)), Vector3(0, 15, -26.6), Vector3.ZERO, LAYER_CAMERA, "PortaCentral")

	# iluminacao de fachada: focos frios de baixo para cima e um brilho quente nos campanarios
	for s: float in [-1.0, 1.0]:
		_flood(Vector3(s * 9.6, 1.0, -19.2), Vector3(s * 11.4, 22.0, -24.2), Color(0.55, 0.68, 1.0), 46.0, 40.0, 30.0)
		_flood(Vector3(s * 3.0, 1.0, -19.0), Vector3(s * 3.4, 19.0, -24.4), Color(0.84, 0.80, 0.90), 26.0, 34.0, 34.0)
		var bell := OmniLight3D.new()
		bell.name = "BrilhoCampanario"
		bell.position = Vector3(s * 11.0, 25.5, -19.6)
		bell.light_color = Color(1.0, 0.30, 0.22)
		bell.light_energy = 7.0
		bell.omni_range = 9.0
		bell.light_volumetric_fog_energy = 0.4
		bell.add_to_group("luz_detalhe", true)
		add(lights, bell)

func _flood(from: Vector3, to: Vector3, c: Color, energy: float, reach: float, angle: float) -> void:
	var l := SpotLight3D.new()
	l.name = "FocoFachada"
	l.light_color = c
	l.light_energy = energy
	l.spot_range = reach
	l.spot_angle = angle
	l.spot_attenuation = 0.8
	l.spot_angle_attenuation = 0.6
	l.light_cull_mask = 2
	l.light_volumetric_fog_energy = 0.25
	add(lights, l)
	l.look_at_from_position(from, to)

func _brazier(p: Vector3, s: float) -> void:
	var b := mesh_at(lights, ENV + "street.glb", "brazier", p, 40.0 * s, Vector3.ONE, "Braseiro")
	b.layers = 1
	var f := MeshInstance3D.new()
	f.name = "Chama"
	f.mesh = QuadMesh.new()
	var fm: ShaderMaterial = (load("res://materials/flame.tres") as ShaderMaterial).duplicate()
	fm.set_shader_parameter("seed", 0.31 if s > 0 else 0.77)
	f.material_override = fm
	f.position = Vector3(0, 1.10, 0)
	f.extra_cull_margin = 1.0
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add(b, f)
	var l := OmniLight3D.new()
	l.name = "LuzChama"
	l.position = Vector3(0, 1.75, 0.25)
	l.light_color = Color(1.0, 0.45, 0.16)
	l.light_energy = 6.0
	l.omni_range = 11.0
	l.omni_attenuation = 1.4
	l.light_volumetric_fog_energy = 1.4
	l.add_to_group("chama", true)
	add(b, l)
	col(cyl(0.42, 1.3), p + Vector3(0, 0.65, 0), Vector3.ZERO, 0, "Braseiro")

func _street(g: Node3D) -> void:
	mesh_at(g, PROPS + "large_iron_gate.glb", "", Vector3(0, 0.0, 25.42), 0.0, Vector3(1.08, 1.18, 1.0), "Portao").layers = 2
	# lampioes nas posicoes e cores do prototipo original
	var id := 0
	for l: Array in [[-13.7, -10.0, BLUE], [13.7, -10.0, AMBER], [-13.7, 6.0, AMBER], [13.7, 6.0, BLUE], [-8.6, -16.9, RED], [8.6, -16.9, BLUE]]:
		id += 1
		_lamp(id, Vector3(l[0], 0.16 if absf(l[0]) > 13.0 else 0.0, l[1]), l[2])

func _lamp(id: int, p: Vector3, c: Color) -> void:
	var m := mesh_at(lights, PROPS + "street_lamp_01.glb", "", p, 0.0, Vector3.ONE * 1.12, "Lampiao%d" % id)
	m.set_instance_shader_parameter("lamp_color", c)
	m.set_instance_shader_parameter("lamp_power", 1.0)
	m.add_to_group("lampiao", true)
	col(cyl(0.16, 4.2), p + Vector3(0, 2.1, 0), Vector3.ZERO, 0, "Lampiao")
	var head := Vector3(0, 3.42, 0)
	var spot := SpotLight3D.new()
	spot.name = "Foco"
	spot.position = head + Vector3(0, 0.25, 0)
	spot.rotation_degrees = Vector3(-90, 0, 0)
	spot.light_color = c
	spot.light_energy = 30.0
	spot.spot_range = 9.5
	spot.spot_angle = 58.0
	spot.spot_angle_attenuation = 0.9
	spot.spot_attenuation = 0.9
	spot.light_size = 0.08
	spot.shadow_enabled = true
	spot.shadow_blur = 1.4
	spot.shadow_caster_mask = 0xFFFFE | 1
	spot.light_volumetric_fog_energy = 1.0
	spot.add_to_group("luz_sombra", true)
	add(m, spot)
	var omni := OmniLight3D.new()
	omni.name = "Halo"
	omni.position = head
	omni.light_color = c
	omni.light_energy = 3.2
	omni.omni_range = 11.0
	omni.omni_attenuation = 1.2
	omni.light_volumetric_fog_energy = 0.6
	add(m, omni)
	var cone := MeshInstance3D.new()
	cone.name = "Feixe"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 2.3
	cm.height = 3.5
	cm.radial_segments = 24
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	var mt: ShaderMaterial = (load("res://materials/light_cone.tres") as ShaderMaterial).duplicate()
	mt.set_shader_parameter("color", c)
	cm.material = mt
	cone.mesh = cm
	cone.position = head - Vector3(0, 1.72, 0)
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.add_to_group("feixe_falso", true)
	add(m, cone)

func _props() -> void:
	var W := PROPS + "wooden_crate_02.glb"
	var S := PROPS + "wooden_crate_01.glb"
	# caixotes nas posicoes originais: servem de plataforma para o pulo
	var crates := [
		[W, -11.2, 0.0, -3.4, 12.0, 1.35], [W, -10.35, 0.0, -3.0, 98.0, 1.35], [W, -10.9, 0.62, -3.2, 40.0, 1.30], [S, -11.8, 0.0, -2.1, -20.0, 1.45],
		[W, 11.1, 0.0, -4.3, -8.0, 1.35], [W, 11.9, 0.0, -4.0, 84.0, 1.35], [S, 11.4, 0.62, -4.2, 25.0, 1.5], [S, 10.6, 0.0, -3.1, 60.0, 1.4],
		[W, -10.7, 0.0, 12.3, 5.0, 1.35], [W, -9.9, 0.0, 12.0, 95.0, 1.35], [W, -10.4, 0.62, 12.1, -30.0, 1.30], [S, -11.6, 0.0, 11.4, 35.0, 1.45]]
	for c: Array in crates: mesh_at(props, c[0], "", Vector3(c[1], c[2], c[3]), c[4], Vector3.ONE * c[5], "Caixote")
	for c: Array in [[-10.75, -3.15, 10.0], [11.45, -4.15, -8.0], [-10.35, 12.15, 5.0]]:
		col(box(Vector3(2.0, 0.62, 1.55)), Vector3(c[0], 0.31, c[1]), Vector3(0, c[2], 0), 0, "Caixotes")
		col(box(Vector3(0.75, 0.6, 1.35)), Vector3(c[0], 0.92, c[1]), Vector3(0, c[2] + 40.0, 0), 0, "CaixoteAlto")
	for b: Array in [["wine_barrel_01", -12.1, 0.0, -4.3, 0.0], ["wine_barrel_01", 12.3, 0.0, -5.2, 70.0], ["Barrel_01", -9.0, 0.0, 12.9, 20.0], ["Barrel_01", 18.2, 0.16, 5.6, 0.0], ["Barrel_01", 17.6, 0.16, 5.2, 140.0], ["wine_barrel_01", -18.1, 0.16, -5.2, 30.0], ["wine_barrel_01", -17.3, 0.16, -5.5, 200.0]]:
		mesh_at(props, PROPS + "%s.glb" % b[0], "", Vector3(b[1], b[2], b[3]), b[4], Vector3.ONE * (1.05 if b[0] == "wine_barrel_01" else 1.0), "Barril")
		col(cyl(0.36, 0.9), Vector3(b[1], b[2] + 0.45, b[3]), Vector3.ZERO, 0, "Barril")
	mesh_at(props, PROPS + "covered_car.glb", "", Vector3(-11.35, 0.0, 16.6), 176.0, Vector3.ONE, "CarroCoberto")
	col(box(Vector3(1.75, 1.4, 4.3)), Vector3(-11.35, 0.7, 16.6), Vector3(0, -4, 0), 0, "Carro")
	mesh_at(props, PROPS + "fire_hydrant.glb", "", Vector3(13.85, 0.16, 0.9), -90.0, Vector3.ONE, "Hidrante")
	col(cyl(0.18, 0.8), Vector3(13.85, 0.56, 0.9), Vector3.ZERO, 0, "Hidrante")
	for u: Array in [[-18.55, 3.2, 90.0], [18.55, -3.0, -90.0], [-18.55, 17.9, 90.0], [18.5, -17.6, -90.0]]:
		mesh_at(props, PROPS + "utility_box_01.glb", "", Vector3(u[0], 0.16, u[1]), u[2], Vector3.ONE, "CaixaEletrica")
		col(box(Vector3(0.45, 1.1, 0.55)), Vector3(u[0], 0.7, u[1]), Vector3.ZERO, 0, "CaixaEletrica")
	mesh_at(props, PROPS + "korean_public_payphone_01.glb", "", Vector3(18.72, 1.05, 2.9), -90.0, Vector3.ONE, "Telefone")
	for t: Array in [[-18.4, 6.9, 15.0], [-17.9, 8.2, 80.0], [18.3, -7.1, -30.0], [18.1, 8.4, 0.0], [-18.3, -8.3, 60.0], [6.4, 21.3, 10.0], [-4.2, 21.4, 200.0]]:
		mesh_at(props, PROPS + "metal_trash_can.glb", "", Vector3(t[0], 0.16, t[1]), t[2], Vector3.ONE, "Lixeira")
		col(cyl(0.34, 0.9), Vector3(t[0], 0.6, t[1]), Vector3.ZERO, 0, "Lixeira")
	for t: Array in [[-18.9, 7.7, 0.0, 1.25], [-18.4, 7.5, 70.0, 1.1], [-19.6, 8.2, 140.0, 1.3], [18.8, -7.9, 20.0, 1.25], [19.4, -7.2, 100.0, 1.1], [18.6, 7.6, 200.0, 1.2], [19.3, 7.1, 300.0, 1.3], [5.7, 21.5, 40.0, 1.15], [5.2, 21.3, 120.0, 1.0], [-19.2, -7.6, 210.0, 1.2]]:
		mesh_at(props, PROPS + "trashbag.glb", "", Vector3(t[0], 0.16, t[1]), t[2], Vector3.ONE * t[3], "SacoLixo")
	for t: Array in [[20.4, 0.16, 6.4, 20.0], [20.2, 0.16, 8.5, 75.0], [-20.6, 0.16, -8.4, 0.0], [-20.3, 0.52, -8.3, 40.0], [-20.1, 0.16, 6.5, 110.0]]: mesh_at(props, PROPS + "cardboard_box_01.glb", "", Vector3(t[0], t[1], t[2]), t[3], Vector3.ONE * 1.15, "Papelao")
	for t: Array in [[20.8, 0.30, 7.9], [20.8, 0.47, 7.95]]:
		var y := mesh_at(props, PROPS + "old_tyre.glb", "", Vector3(t[0], t[1] - 0.05, t[2]), 0.0, Vector3.ONE * 1.1, "Pneu")
		y.rotation_degrees = Vector3(90, 30, 0)
	for t: Array in [[2.6, -0.030, 9.4], [-4.6, -0.030, -1.4], [5.8, -0.030, -12.6]]: mesh_at(props, PROPS + "water_manhole_cover.glb", "", Vector3(t[0], t[1], t[2]), t[0] * 40.0, Vector3.ONE * 1.1, "TampaBueiro").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# ar-condicionado nas fachadas (sob as janelas, entre pilastras de 3 m)
	for a: Array in [[-1, -15.0 + 4.5, 2], [-1, -15.0 - 1.5, 3], [-1, 15.0 + 1.5, 1], [-1, 15.0 - 4.5, 3], [1, -15.0 + 1.5, 2], [1, -15.0 - 4.5, 1], [1, 0.0 + 4.5, 2], [1, 0.0 - 1.5, 3], [1, 0.0 + 1.5, 1], [-1, 0.0 + 4.5, 4]]:
		mesh_at(props, PROPS + "exterior_aircon_unit.glb", "", Vector3(a[0] * 18.86, 3.0 * a[2] + 0.42, a[1]), -90.0 * a[0], Vector3.ONE * 0.92, "ArCondicionado").layers = 2
	# luminarias de parede junto as entradas e refletores nos becos
	for w: Array in [[-18.92, -16.6, 90.0], [-18.92, 4.6, 90.0], [18.92, -13.4, -90.0], [18.92, 1.4, -90.0], [18.92, 13.6, -90.0], [-18.92, 16.6, 90.0]]:
		var m := mesh_at(props, PROPS + "industrial_wall_lamp.glb", "", Vector3(w[0], 2.95, w[1]), w[2], Vector3.ONE * 1.1, "Arandela")
		m.layers = 2
		m.set_instance_shader_parameter("lamp_color", AMBER)
		m.set_instance_shader_parameter("lamp_power", 0.6)
	for a: Array in [[-21.15, 7.5, 90.0, AMBER], [21.15, -7.5, -90.0, Color("b9d0ff")], [21.15, 7.5, -90.0, AMBER], [-21.15, -7.5, 90.0, Color("ff7a5a")]]:
		var m := mesh_at(props, PROPS + "security_light.glb", "", Vector3(a[0], 3.7, a[1]), a[2], Vector3.ONE * 1.1, "Refletor")
		m.layers = 2
		m.set_instance_shader_parameter("lamp_color", a[3])
		m.set_instance_shader_parameter("lamp_power", 0.9)
		var l := OmniLight3D.new()
		l.name = "LuzBeco"
		l.position = Vector3(-0.0, -0.4, 0.75)
		l.light_color = a[3]
		l.light_energy = 1.5
		l.omni_range = 6.5
		l.omni_attenuation = 1.3
		l.add_to_group("luz_detalhe", true)
		add(m, l)

func _weather() -> void:
	var rose := SpotLight3D.new()
	rose.name = "LuzRosacea"
	rose.light_color = Color(1.0, 0.62, 0.56)
	rose.light_energy = 26.0
	rose.spot_range = 34.0
	rose.spot_angle = 17.0
	rose.spot_attenuation = 0.55
	rose.spot_angle_attenuation = 0.25
	rose.light_projector = load(ENV + "tex/rose_glass.png")
	rose.light_volumetric_fog_energy = 1.2
	rose.shadow_enabled = false
	rose.add_to_group("rosacea", true)
	add(lights, rose)
	rose.look_at_from_position(Vector3(0, 16.4, -23.4), Vector3(0, 0, -7.5))
	# o conteudo dos MultiMesh e' preenchido em tempo de execucao (world.gd), conforme a qualidade
	for w: Array in [["Chuva", "rain"], ["Respingos", "splash"]]:
		var mi := MultiMeshInstance3D.new()
		mi.name = w[0]
		mi.material_override = load("res://materials/%s.tres" % w[1])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 4
		add(root_node, mi)

func _markers() -> void:
	var g := group("Marcadores")
	var m := Marker3D.new()
	m.name = "InicioJogador"
	m.position = Vector3(0, 0, 4)
	add(g, m)
	var i := 0
	for d: Array in [[0.0, -6.5, 250, "dummy"], [-4.2, -8.5, 250, "dummy_b"], [4.2, -8.5, 250, "dummy"], [0.0, -13.5, 400, "dummy_heavy"]]:
		i += 1
		var k := Marker3D.new()
		k.name = "Boneco%d" % i
		k.position = Vector3(d[0], 0, d[1])
		k.set_meta("hp", d[2])
		k.set_meta("modelo", d[3])
		k.add_to_group("boneco_spawn", true)
		add(g, k)
