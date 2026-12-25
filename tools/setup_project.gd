extends SceneTree
## Gera a parte "chata" do project.godot: autoloads, mapa de controles, camadas e janela.
## Uso: godot --headless --path . -s res://tools/setup_project.gd

func key(k: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = k
	return e

## Tecla pelo simbolo (menus): Enter, Esc e Espaco nao mudam de lugar entre teclados.
func symbol(k: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = k
	return e

func mouse(b: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = b
	return e

func pad(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	return e

func axis(a: JoyAxis, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	return e

func action(id: String, events: Array, deadzone := 0.2) -> void:
	for e: InputEvent in events: e.device = -1
	ProjectSettings.set_setting("input/" + id, {"deadzone": deadzone, "events": events})

func _init() -> void:
	action("move_forward", [key(KEY_W), key(KEY_UP), axis(JOY_AXIS_LEFT_Y, -1.0)])
	action("move_back", [key(KEY_S), key(KEY_DOWN), axis(JOY_AXIS_LEFT_Y, 1.0)])
	action("move_left", [key(KEY_A), key(KEY_LEFT), axis(JOY_AXIS_LEFT_X, -1.0)])
	action("move_right", [key(KEY_D), key(KEY_RIGHT), axis(JOY_AXIS_LEFT_X, 1.0)])
	action("look_up", [axis(JOY_AXIS_RIGHT_Y, -1.0)], 0.12)
	action("look_down", [axis(JOY_AXIS_RIGHT_Y, 1.0)], 0.12)
	action("look_left", [axis(JOY_AXIS_RIGHT_X, -1.0)], 0.12)
	action("look_right", [axis(JOY_AXIS_RIGHT_X, 1.0)], 0.12)
	action("run", [key(KEY_SHIFT), axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.4)
	action("crouch", [key(KEY_CTRL)])
	action("crouch_toggle", [key(KEY_C), pad(JOY_BUTTON_RIGHT_STICK)])
	action("jump", [key(KEY_SPACE), pad(JOY_BUTTON_A)])
	action("dash", [key(KEY_E), pad(JOY_BUTTON_B)])
	action("attack", [mouse(MOUSE_BUTTON_LEFT), pad(JOY_BUTTON_X)])
	action("shoot", [mouse(MOUSE_BUTTON_RIGHT), axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.4)
	action("skill_1", [key(KEY_1), pad(JOY_BUTTON_RIGHT_SHOULDER)])
	action("skill_2", [key(KEY_2), pad(JOY_BUTTON_LEFT_SHOULDER)])
	action("skill_3", [key(KEY_3), pad(JOY_BUTTON_DPAD_UP)])
	action("skill_q", [key(KEY_Q), pad(JOY_BUTTON_Y)])
	action("special", [key(KEY_R), pad(JOY_BUTTON_LEFT_STICK)])
	action("weapon_next", [mouse(MOUSE_BUTTON_WHEEL_DOWN), pad(JOY_BUTTON_DPAD_RIGHT)])
	action("weapon_prev", [mouse(MOUSE_BUTTON_WHEEL_UP), pad(JOY_BUTTON_DPAD_LEFT)])
	action("inventory", [key(KEY_I), key(KEY_TAB), pad(JOY_BUTTON_BACK)])
	action("pause", [key(KEY_ESCAPE), pad(JOY_BUTTON_START)])
	action("foot_ik", [key(KEY_L)])
	action("debug_skeleton", [key(KEY_K)])
	action("toggle_fps", [key(KEY_F3)])
	action("toggle_fullscreen", [key(KEY_F11)])
	action("toggle_hud", [key(KEY_F2)])
	# o Godot nao liga A e B do controle aos menus por padrao
	action("ui_accept", [symbol(KEY_ENTER), symbol(KEY_KP_ENTER), symbol(KEY_SPACE), pad(JOY_BUTTON_A)], 0.5)
	action("ui_cancel", [symbol(KEY_ESCAPE), pad(JOY_BUTTON_B)], 0.5)
	var auto := {"Settings": "res://scripts/core/settings.gd", "Game": "res://scripts/core/game.gd", "Sfx": "res://scripts/core/sfx.gd", "Fx": "res://scripts/fx/fx.gd", "SpellFx": "res://scripts/fx/spell_fx.gd"}
	# Sfx antes de Settings: os volumes salvos precisam dos barramentos prontos
	for id: String in ["Sfx", "Settings", "Game", "Fx", "SpellFx"]:
		ProjectSettings.set_setting("autoload/" + id, null)
		ProjectSettings.set_setting("autoload/" + id, "*" + String(auto[id]))
	var s := {
		"application/run/main_scene": "res://scenes/main.tscn",
		"application/config/icon": "res://assets/ui/icon.png",
		"application/boot_splash/bg_color": Color(0.031, 0.016, 0.024),
		"application/boot_splash/show_image": false,
		"application/config/use_custom_user_dir": true,
		"application/config/custom_user_dir_name": "ProjetoMind",
		"display/window/size/viewport_width": 1920,
		"display/window/size/viewport_height": 1080,
		"display/window/size/window_width_override": 1280,
		"display/window/size/window_height_override": 720,
		"display/window/stretch/mode": "canvas_items",
		"display/window/stretch/aspect": "expand",
		"display/mouse_cursor/custom_image": "res://assets/ui/gothic/cursor.png",
		"display/mouse_cursor/custom_image_hotspot": Vector2(3, 3),
		# os ornamentos da interface tem o dobro da resolucao: sem mipmaps serrilham em telas menores
		"rendering/textures/canvas_textures/default_texture_filter": 2,
		"rendering/renderer/rendering_method.mobile": "gl_compatibility",
		"rendering/rendering_device/fallback_to_opengl3": true,
		"rendering/rendering_device/fallback_to_vulkan": true,
		"rendering/textures/vram_compression/import_s3tc_bptc": true,
		"rendering/lights_and_shadows/use_physical_light_units": false,
		"rendering/limits/opengl/max_lights_per_object": 16,
		# o padrao (64) reserva ~480 MB de memoria de video; a praca usa uma sonda so'
		"rendering/reflections/reflection_atlas/reflection_count": 2,
		"physics/3d/physics_engine": "Jolt Physics",
		"physics/common/physics_ticks_per_second": 60,
		"physics/common/physics_interpolation": true,
		"layer_names/3d_physics/layer_1": "Mundo",
		"layer_names/3d_physics/layer_2": "Jogador",
		"layer_names/3d_physics/layer_3": "Alvos",
		"layer_names/3d_physics/layer_4": "Bloqueia camera",
		"layer_names/3d_physics/layer_5": "Parede agarravel",
		"layer_names/3d_render/layer_1": "Objetos",
		"layer_names/3d_render/layer_2": "Predios",
		"layer_names/3d_render/layer_3": "Dinamicos",
		"debug/gdscript/warnings/integer_division": 0,
		"debug/gdscript/warnings/narrowing_conversion": 0,
	}
	for k: String in s: ProjectSettings.set_setting(k, s[k])
	var err := ProjectSettings.save()
	print("project.godot salvo: ", error_string(err))
	quit(0 if err == OK else 1)
