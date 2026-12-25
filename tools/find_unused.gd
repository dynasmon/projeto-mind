extends SceneTree
## Lista arquivos do projeto que nenhuma cena, material ou script usa.
## Uso: godot --headless --path . -s res://tools/find_unused.gd
var seen := {}
var all: Array[String] = []

func _init() -> void:
	_scan("res://")
	var todo: Array[String] = ["res://scenes/main.tscn", "res://project.godot"]
	var rx := RegEx.create_from_string("res://[A-Za-z0-9_\\-./%]+")
	while todo:
		var p: String = todo.pop_back()
		if seen.has(p): continue
		seen[p] = true
		if not FileAccess.file_exists(p): continue
		for d in ResourceLoader.get_dependencies(p):
			todo.append(d.get_slice("::", d.get_slice_count("::") - 1))
		if p.get_extension() in ["gd", "gdshader", "tres", "tscn", "godot"]:
			for m in rx.search_all(FileAccess.get_file_as_string(p)): 
				var r := m.get_string()
				if "%" in r: _expand(r, todo)
				else: todo.append(r)
			if p.ends_with(".gd"): _classes(p, todo)
	var size := 0
	var out: Array[String] = []
	for f in all:
		if not seen.has(f) and not f.begins_with("res://tools/") and not f.begins_with("res://tests/"):
			out.append(f)
			size += FileAccess.get_file_as_bytes(f).size()
	out.sort()
	for f in out: print(f)
	print("sem uso: %d arquivos, %.1f MB" % [out.size(), size / 1048576.0])
	quit()

func _scan(d: String) -> void:
	for s in DirAccess.get_directories_at(d):
		if not s.begins_with("."): _scan(d.path_join(s))
	for f in DirAccess.get_files_at(d):
		if f.get_extension() not in ["import", "uid", "md", "cfg", "godot", "txt"]: all.append(d.path_join(f))

## "res://pasta/%s_%d.wav" cobre todos os arquivos que casam com o molde.
func _expand(t: String, todo: Array[String]) -> void:
	var pat := t.replace(".", "\\.")
	pat = RegEx.create_from_string("%[sd]").sub(pat, "[^/]+", true)
	var rx := RegEx.create_from_string("^" + pat + "$")
	for f in all:
		if rx.search(f): todo.append(f)

func _classes(p: String, todo: Array[String]) -> void:
	var src := FileAccess.get_file_as_string(p)
	for c in ProjectSettings.get_global_class_list():
		if RegEx.create_from_string("\\b" + String(c.class) + "\\b").search(src): todo.append(c.path)
	# sons e imagens montados por pedacos de caminho
	for base: String in ["res://assets/audio/", "res://assets/ui/", "res://assets/fx/"]:
		if base in src:
			for f in all:
				if f.begins_with(base): todo.append(f)
