extends SceneTree

const Loader := preload("res://scripts/world/map_loader.gd")

var checks := 0
var failures: Array[String] = []
var render := false


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("SETTINGS UI FAILED: " + message)


func _settle() -> void:
	for _i in 4:
		await process_frame


func _rect(control: Control) -> Rect2:
	if control == null:
		return Rect2()
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


func _click_control(control: Control) -> void:
	var event := InputEventMouseButton.new()
	event.position = _rect(control).get_center()
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	var release := event.duplicate()
	release.pressed = false
	root.push_input(release, true)


func _key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	var release := event.duplicate()
	release.pressed = false
	root.push_input(release, true)


func _capture(label: String) -> void:
	if not render:
		return
	await _settle()
	await RenderingServer.frame_post_draw
	var path := "res://.godot/settings-ui-%s.png" % label
	var err := root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	check(err == OK, "rendered screenshot: " + path)


func _disable_ai(world: Node) -> void:
	var ai := world.get_node_or_null("AiController")
	if ai != null and ai.has_method("stop"):
		ai.call("stop")
	var gateway := world.get_node_or_null("AiGateway")
	if gateway != null:
		gateway.set("enabled", false)
		gateway.process_mode = Node.PROCESS_MODE_DISABLED


func _verify_top_bar_layout(world: Node, viewport_size: Vector2i, expect_save_controls: bool) -> void:
	var hud := world.get_node("UILayer/HUD")
	var settings_btn: Button = hud.get_settings_button()
	var bounds := Rect2(Vector2.ZERO, Vector2(viewport_size))
	var btn_rect := _rect(settings_btn)
	check(settings_btn.is_visible_in_tree(), "settings button visible at %s" % viewport_size)
	check(bounds.encloses(btn_rect), "settings button fits viewport %s" % viewport_size)
	check(btn_rect.end.x >= viewport_size.x - 12.0, "settings button anchored at far top-right at %s" % viewport_size)
	var top_bar := hud.get_node("%ResourceTopBar") as Control
	check(btn_rect.end.y <= _rect(top_bar).end.y + 4.0, "settings button stays inside top bar at %s" % viewport_size)
	for digit_name in ["WoodDigits", "FoodDigits", "GoldDigits", "StoneDigits", "PopDigits"]:
		var digits := hud.get_node_or_null("%" + digit_name) as Control
		check(digits != null and not btn_rect.intersects(_rect(digits)), "settings button avoids %s at %s" % [digit_name, viewport_size])
	var age_label := hud.get_node_or_null("AgeLabel") as Control
	if age_label != null and age_label.is_visible_in_tree():
		check(not btn_rect.intersects(_rect(age_label)), "settings button avoids AgeLabel at %s" % viewport_size)
	var perf := world.get_node_or_null("UILayer/PerformanceOverlay") as Control
	if perf != null and perf.is_visible_in_tree():
		check(not btn_rect.intersects(_rect(perf)), "settings button avoids PerformanceOverlay at %s" % viewport_size)
	var save_controls := world.get_node_or_null("UILayer/SaveGameControls") as Control
	if expect_save_controls and save_controls != null:
		var notice := save_controls.get_node_or_null("SaveNotice") as Control
		if notice != null:
			check(not btn_rect.intersects(_rect(notice)), "settings button avoids SaveNotice at %s" % viewport_size)
		var buttons_box := save_controls.get_node_or_null("Buttons")
		check(buttons_box != null, "SaveGameControls/Buttons exists")
		if buttons_box != null:
			for child in buttons_box.get_children():
				if child is Control and child.visible:
					var save_rect := _rect(child)
					check(bounds.encloses(save_rect), "%s fits viewport %s" % [child.name, viewport_size])
					check(save_rect.end.x <= btn_rect.position.x + 0.5, "%s stays strictly left of SettingsButton at %s" % [child.name, viewport_size])
					check(not save_rect.intersects(btn_rect), "%s does not overlap SettingsButton at %s" % [child.name, viewport_size])


func _run() -> void:
	render = "--render" in OS.get_cmdline_user_args()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1280, 720)
	var audio := root.get_node("GameAudio")
	var saved_vol: float = audio.master_volume
	var saved_muted: bool = audio.muted
	var session := root.get_node("GameSession")
	session.online_active = false
	session.online_spectator = false
	session.match_ai_mode = "sandbox"
	session.match_map_data = Loader.load_file("res://data/maps/editor_demo.json").data

	# 1. Single-player match verification
	var world: Node = load("res://scenes/match_2d.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await _settle()
	_disable_ai(world)

	var hud := world.get_node("UILayer/HUD")
	var settings_btn: Button = hud.get_settings_button()
	var settings_panel: Control = hud.get_settings_panel()
	var audio_controls: Control = hud.get_audio_controls()
	var autoplay := world.get_node("UILayer/AiAutoplayControls")
	var autoplay_check: CheckBox = autoplay.get_autoplay_checkbox()
	var autoplay_status: Label = autoplay.get_status_label()
	var service_panel: PanelContainer = autoplay.get_service_panel()
	var instruction_panel := autoplay.get_node("InstructionPanel") as Control
	var premier_panel := autoplay.get_node_or_null("PremierPanel") as Control

	check(hud.get_node_or_null("AudioControls") == null, "floating HUD/AudioControls removed")
	check(autoplay.is_mounted_in_settings(), "AI autoplay settings mounted in HUD settings")
	check(not settings_panel.visible, "settings modal hidden by default")
	check(not audio_controls.is_visible_in_tree(), "audio controls hidden while settings closed")
	check(not autoplay_check.is_visible_in_tree(), "AI autoplay checkbox hidden while settings closed")
	check(not autoplay_status.is_visible_in_tree(), "AI autoplay status hidden while settings closed")
	check(not service_panel.is_visible_in_tree(), "AI service panel hidden while settings closed")
	check(not instruction_panel.is_visible_in_tree(), "instruction panel hidden when AI autoplay off")
	check(premier_panel == null or not premier_panel.is_visible_in_tree(), "premier panel hidden when AI autoplay off")

	for viewport_size in [Vector2i(1024, 768), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _settle()
		_verify_top_bar_layout(world, viewport_size, true)
		if viewport_size == Vector2i(1024, 768):
			await _capture("1024")

	root.size = Vector2i(1280, 720)
	await _settle()
	await _capture("closed")

	# Click top-right SettingsButton to open
	_click_control(settings_btn)
	await _settle()
	check(settings_panel.visible and hud.is_settings_open() and settings_btn.button_pressed, "clicking SettingsButton opens settings modal")
	check(not paused, "opening settings does not pause the simulation tree")
	check(audio_controls.is_visible_in_tree() and autoplay_check.is_visible_in_tree(), "both volume and AI autoplay controls visible inside settings")
	var card: Control = settings_panel.get_card()
	var bounds := Rect2(Vector2.ZERO, Vector2(root.size))
	check(bounds.encloses(_rect(card)), "settings card fits viewport 1280x720")
	check(bounds.encloses(_rect(audio_controls)), "audio controls fit viewport 1280x720")
	check(bounds.encloses(_rect(autoplay_check)), "AI autoplay checkbox fits viewport 1280x720")
	await _capture("open")

	# Test audio controls inside settings
	var mute_btn := audio_controls.get_node("MuteToggle") as CheckButton
	var slider := audio_controls.get_node("VolumeSlider") as HSlider
	var value_lbl := audio_controls.get_node("VolumeValue") as Label
	slider.value = 0.45
	await process_frame
	check(is_equal_approx(audio.master_volume, 0.45) and value_lbl.text == "45%", "volume slider updates GameAudio and readout")
	mute_btn.button_pressed = false
	await process_frame
	check(audio.muted and value_lbl.text == "静音", "mute toggle updates GameAudio and readout")
	mute_btn.button_pressed = true
	await process_frame
	check(not audio.muted and value_lbl.text == "45%", "unmuting restores percentage readout")

	# While Settings is open, gameplay hotkeys must not fire behind it
	var selection := world.get_node("UILayer/SelectionController")
	var villager: Node2D = null
	for ent in world.get_node("Entities").get_children():
		if ent is UnitAgent and ent.team == 0:
			villager = ent
			break
	if villager != null:
		selection._clear_selection(false)
		selection._add_selection(villager)
		await _settle()
		_key(KEY_B)
		await _settle()
		check(hud._command_page == "root", "pressing B while settings open does not switch HUD command page")

	# Esc closes settings
	_key(KEY_ESCAPE)
	await _settle()
	check(not settings_panel.visible and not settings_btn.button_pressed, "Escape closes settings")

	# F10 toggles settings open and closed
	_key(KEY_F10)
	await _settle()
	check(settings_panel.visible and settings_btn.button_pressed, "F10 opens settings")
	_key(KEY_F10)
	await _settle()
	check(not settings_panel.visible and not settings_btn.button_pressed, "F10 closes settings")

	# ResumeButton closes settings
	hud.open_settings()
	await _settle()
	_click_control(settings_panel.find_child("ResumeButton", true, false) as Control)
	await _settle()
	check(not settings_panel.visible, "ResumeButton closes settings")

	# CloseButton closes settings
	hud.open_settings()
	await _settle()
	_click_control(settings_panel.find_child("CloseButton", true, false) as Control)
	await _settle()
	check(not settings_panel.visible, "CloseButton closes settings")

	# Dim overlay click closes settings
	hud.open_settings()
	await _settle()
	var dim := settings_panel.get_node("Dim") as Control
	var dim_ev := InputEventMouseButton.new()
	dim_ev.position = Vector2(20, 20)
	dim_ev.global_position = dim_ev.position
	dim_ev.button_index = MOUSE_BUTTON_LEFT
	dim_ev.pressed = true
	root.push_input(dim_ev, true)
	var dim_rel := dim_ev.duplicate()
	dim_rel.pressed = false
	root.push_input(dim_rel, true)
	await _settle()
	check(not settings_panel.visible, "clicking dimmed backdrop closes settings")

	# Optional hide bottom console (minimap-only mode) during AI autoplay
	var hide_console: CheckBox = autoplay.get_hide_console_checkbox()
	var bottom_tex := hud.get_node("GamePanelFrame/BottomPanelTexture") as Control
	var cmd_panel := hud.get_node("%CommandPanel") as Control
	var minimap := hud.get_node("Minimap") as Minimap
	var player_ai := world.get_node("PlayerAiControl")
	check(hide_console != null and not hide_console.button_pressed, "hide bottom console option defaults to unchecked")
	check(bottom_tex.visible and cmd_panel.visible and minimap.visible and not hud.is_bottom_console_hidden(), "bottom console and minimap are visible by default")
	hud.open_settings()
	await _settle()
	check(hide_console.is_visible_in_tree(), "hide bottom console option visible inside settings")
	hide_console.button_pressed = true
	await _settle()
	check(not hud.is_bottom_console_hidden() and bottom_tex.visible and cmd_panel.visible, "hide console option does not hide console during manual play")
	player_ai._set_state(0, true, "active", "")
	hud.close_settings()
	await _settle()
	check(hud.is_bottom_console_hidden() and not bottom_tex.visible and not cmd_panel.visible, "active AI autoplay hides bottom console when checked")
	check(minimap.visible and minimap.bottom_console_hidden, "minimap stays visible in minimap-only mode")
	check(is_equal_approx((selection.get_meta("world_screen_rect") as Rect2).end.y, float(root.size.y)), "world screen rect expands to bottom when console hidden")
	check(not minimap._has_point(Vector2.ZERO) and minimap._has_point(minimap.size * 0.5), "minimap only captures clicks inside its diamond")
	await _capture("ai-minimap-only")
	for viewport_size in [Vector2i(1024, 768), Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = viewport_size
		await _settle()
		check(not bottom_tex.visible and not cmd_panel.visible and minimap.visible, "minimap-only state persists across resize %s" % viewport_size)
		check(Rect2(Vector2.ZERO, Vector2(viewport_size)).encloses(_rect(minimap)), "minimap fits viewport %s in minimap-only mode" % viewport_size)
		check(is_equal_approx((selection.get_meta("world_screen_rect") as Rect2).end.y, float(viewport_size.y)), "world screen rect tracks height %s when console hidden" % viewport_size)
	hide_console.button_pressed = false
	await _settle()
	check(not hud.is_bottom_console_hidden() and bottom_tex.visible and cmd_panel.visible and not minimap.bottom_console_hidden, "unchecking restores bottom console immediately during AI autoplay")
	check((selection.get_meta("world_screen_rect") as Rect2).end.y < float(root.size.y), "world screen rect shrinks above bottom console when restored")
	hide_console.button_pressed = true
	await _settle()
	check(hud.is_bottom_console_hidden() and not bottom_tex.visible and not cmd_panel.visible, "rechecking hides bottom console again during AI autoplay")
	player_ai._set_state(0, false, "off", "")
	await _settle()
	check(not hud.is_bottom_console_hidden() and bottom_tex.visible and cmd_panel.visible and not minimap.bottom_console_hidden, "cancelling AI autoplay automatically restores bottom console")
	hide_console.button_pressed = false
	await _settle()

	# Winner closes open settings so ResultPanel is unobstructed
	hud.open_settings()
	await _settle()
	check(settings_panel.visible, "settings open before match ends")
	world.get_node("Bootstrap").match_state.set_winner(0)
	await _settle()
	check(not settings_panel.visible and hud.get_node("%ResultPanel").visible, "winner auto-closes settings")
	hud.open_settings()
	await _settle()
	check(not settings_panel.visible, "settings cannot reopen after match result panel appears")

	world.free()
	await _settle()

	# 2. Online player mode (no SaveGameControls, AI ServiceSettings visible inside Settings)
	var network := root.get_node("NetworkSession")
	network.state = "playing"
	network.team = 0
	network.host_team = 0
	network.spectator = false
	network.match_info = {"match_id": "test_online_settings"}
	session.online_active = true
	session.online_spectator = false
	session.online_team = 0
	var online_world: Node = load("res://scenes/match_2d.tscn").instantiate()
	root.add_child(online_world)
	current_scene = online_world
	await _settle()
	_disable_ai(online_world)
	_verify_top_bar_layout(online_world, Vector2i(1280, 720), false)
	var online_hud := online_world.get_node("UILayer/HUD")
	var online_autoplay := online_world.get_node("UILayer/AiAutoplayControls")
	var service_btn: Button = online_autoplay.get_service_settings_button()
	var online_service_panel: PanelContainer = online_autoplay.get_service_panel()
	online_hud.open_settings()
	await _settle()
	check(service_btn.is_visible_in_tree(), "online player sees AI address button inside settings")
	service_btn.button_pressed = true
	await _settle()
	check(online_service_panel.is_visible_in_tree(), "AI service URL panel expands inside settings")
	check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(_rect(online_hud.get_settings_panel().get_card())), "expanded online settings card fits viewport")
	await _capture("online-open")
	online_world.free()
	await _settle()

	# 3. Spectator mode (AudioSection visible, AiSection hidden)
	session.online_active = false
	session.online_spectator = true
	network.leave()
	var spec_world: Node = load("res://scenes/match_2d.tscn").instantiate()
	root.add_child(spec_world)
	current_scene = spec_world
	await _settle()
	_disable_ai(spec_world)
	var spec_hud := spec_world.get_node("UILayer/HUD")
	spec_hud.open_settings()
	await _settle()
	check(spec_hud.get_audio_controls().is_visible_in_tree(), "spectator settings show audio controls")
	check(not spec_hud.get_settings_panel().has_ai_settings(), "spectator settings hide AI autoplay section")
	spec_world.free()
	await _settle()

	# 4. Combat arena scene (no AiAutoplayControls; AudioSection visible, AiSection hidden)
	session.online_active = false
	session.online_spectator = false
	var arena_world: Node = load("res://scenes/combat_arena.tscn").instantiate()
	root.add_child(arena_world)
	current_scene = arena_world
	await _settle()
	var arena_hud := arena_world.get_node("UILayer/HUD")
	check(arena_hud.get_settings_button().is_visible_in_tree(), "combat arena shows top-right settings button")
	arena_hud.open_settings()
	await _settle()
	check(not arena_hud.is_settings_open(), "settings stay blocked while ArenaSetupPanel modal is visible")
	arena_world.get_node("UILayer/ArenaSetupPanel").hide()
	arena_hud.open_settings()
	await _settle()
	check(arena_hud.get_audio_controls().is_visible_in_tree(), "combat arena settings show audio controls")
	check(not arena_hud.get_settings_panel().has_ai_settings(), "combat arena settings hide AI autoplay section")
	arena_world.free()
	await _settle()

	audio.set_master_volume(saved_vol)
	audio.set_muted(saved_muted)
	print("SETTINGS UI: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
