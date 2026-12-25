extends SceneTree
## Assa a malha de navegacao da praca (res://scenes/nav_plaza.res) a partir das colisoes. Rode de novo se mudar o cenario.
## Uso: godot --headless --path . -s res://tools/build_nav.gd

func _initialize() -> void: _run()

func _run() -> void:
	var w: Node3D = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	w.set_script(null)
	root.add_child(w)
	await physics_frame
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	nm.agent_height = 2.0
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 42.0
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.filter_baking_aabb = AABB(Vector3(-19.0, -1.0, -21.5), Vector3(38.0, 3.2, 45.0))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, w)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	var err := ResourceSaver.save(nm, "res://scenes/nav_plaza.res", ResourceSaver.FLAG_COMPRESS)
	print("navegacao: ", "ok" if err == OK else "ERRO %d" % err, ", ", nm.get_polygon_count(), " poligonos")
	w.free()
	quit(err)
