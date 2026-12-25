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
	for id: String in ["sword_1m", "sword_2m", "sword_heavy", "pistols"]:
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
		vp.size = Vector2i(int(1024.0 if id != "pistols" else 420.0), 0)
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
