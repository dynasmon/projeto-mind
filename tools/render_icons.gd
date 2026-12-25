extends SceneTree
## Gera as imagens de arma usadas na interface a partir dos modelos 3D.
## Precisa de janela: godot --path . -s res://tools/render_icons.gd
const OUT := "res://assets/ui/weapons/"

func _initialize() -> void: _run()

func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(OUT)
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.70, 0.95)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var sky := Sky.new()
	var pm := ProceduralSkyMaterial.new()
	pm.sky_top_color = Color(0.75, 0.82, 1.0)
	pm.sky_horizon_color = Color(0.10, 0.12, 0.18)
	pm.ground_bottom_color = Color(0.02, 0.02, 0.03)
	pm.ground_horizon_color = Color(0.25, 0.10, 0.12)
	sky.sky_material = pm
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	vp.add_child(we)
	for l: Array in [[Vector3(-35, 40, 0), 2.6, Color(1, 0.97, 0.92)], [Vector3(20, -140, 0), 1.6, Color(1.0, 0.35, 0.42)]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_energy = l[1]
		d.light_color = l[2]
		vp.add_child(d)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	cam.current = true
	var src: Node = (load("res://assets/weapons/weapons.glb") as PackedScene).instantiate()
	var mage := {}                             # focos do Mago: malha solta, na pose de repouso
	for f: String in ["mage_staff", "mage_hands"]:
		var n: Node = (load("res://assets/weapons/%s.glb" % f) as PackedScene).instantiate()
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): mage[String(m.name)] = m.mesh
		n.free()
	var only := OS.get_cmdline_user_args()
	for id: String in ["sword_1m", "sword_2m", "sword_heavy", "pistols", "cajado", "anel", "luva"]:
		if not only.is_empty() and not id in only: continue
		var hold := Node3D.new()
		vp.add_child(hold)
		var box := AABB()
		if id == "pistols":
			for i in 2:
				var m := MeshInstance3D.new()
				m.mesh = (src.find_child(["pistol_chrome", "pistol_black"][i], true, false) as MeshInstance3D).mesh
				m.position = Vector3(0.10 * i, -0.035 * i, 0.06 * i)
				hold.add_child(m)
			box = AABB(Vector3(-0.12, -0.17, -0.1), Vector3(0.50, 0.27, 0.2))
		elif mage.has(id):
			var m := MeshInstance3D.new()
			m.mesh = mage[id]
			m.basis = {"cajado": Basis(Vector3.BACK, PI * 0.5), "anel": Basis(Vector3.BACK, 0.62) * Basis.from_euler(Vector3(-PI * 0.5, 0, -PI * 0.5)), "luva": Basis(Vector3.BACK, -0.72) * Basis.from_euler(Vector3(PI * 0.5, 0, -PI * 0.5))}[id]
			env.ambient_light_energy = 1.5            # ferro escuro sobre cartao escuro: precisa de mais luz
			for l in vp.find_children("*", "DirectionalLight3D", false, false): l.light_energy = 6.5
			hold.add_child(m)
			box = _tight(m)
		else:
			var m := MeshInstance3D.new()
			m.mesh = (src.find_child(id, true, false) as MeshInstance3D).mesh
			# lamina (+Y) deitada para a esquerda, chapa voltada para a camera
			m.basis = Basis(Vector3.BACK, PI * 0.5)
			m.set_instance_shader_parameter(&"charge", 0.12)
			hold.add_child(m)
			box = m.transform * m.mesh.get_aabb()
		var c := box.get_center()
		var w := box.size.x * 1.06
		var h := maxf(box.size.y * 1.12, w / 7.0)
		vp.size = Vector2i(int({"pistols": 420.0, "anel": 300.0, "luva": 420.0}.get(id, 1024.0)), 0)
		vp.size.y = int(vp.size.x * h / w)
		cam.size = h
		cam.position = c + Vector3(0, 0, 4)
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_LANCZOS)
		img.save_png(OUT + id + ".png")
		print(id, " ", img.get_size())
		hold.queue_free()
		await process_frame
	quit()

## Caixa justa da malha ja' girada: a caixa do motor cresce demais quando o objeto esta' inclinado.
func _tight(m: MeshInstance3D) -> AABB:
	var b := AABB()
	var first := true
	for i in m.mesh.get_surface_count():
		for v: Vector3 in m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			var q := m.transform * v
			if first: b = AABB(q, Vector3.ZERO)
			first = false
			b = b.expand(q)
	return b
