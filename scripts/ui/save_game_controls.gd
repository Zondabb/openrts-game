extends Control

const SaveService := preload("res://scripts/core/save_game_service.gd")
const SaveDialog := preload("res://scripts/ui/save_game_dialog.gd")
const UiCatalogScript := preload("res://scripts/presentation/ui_catalog.gd")
const GameSettingsPanelScript := preload("res://scripts/ui/game_settings_panel.gd")

var _buttons: HBoxContainer
var _dialog
var _return_dialog: ConfirmationDialog
var _notice: Label
var _notice_time := 0.0
var _paused_for_dialog := false
var _previous_pause := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if GameSession.online_active:
		hide()
		set_process(false)
		set_process_unhandled_key_input(false)
		return
	_buttons = HBoxContainer.new()
	_buttons.name = "Buttons"
	_buttons.alignment = BoxContainer.ALIGNMENT_END
	add_child(_buttons)
	_buttons.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_buttons.add_theme_constant_override("separation", 6)
	_add_button(_buttons, "SaveButton", "保存游戏", open_save, "保存当前单机对局；F5 快速存档")
	_add_button(_buttons, "LoadButton", "读取存档", open_load, "从单机存档恢复游戏；F9 打开读档")
	_add_button(_buttons, "MenuButton", "主菜单", _open_return, "返回主菜单")
	resized.connect(_sync_layout)
	_sync_layout()
	call_deferred("_sync_layout")
	_notice = Label.new()
	_notice.name = "SaveNotice"
	add_child(_notice)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_notice.offset_left = -510
	_notice.offset_top = 38
	_notice.offset_right = -8
	_notice.offset_bottom = 70
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.add_theme_color_override("font_outline_color", Color.BLACK)
	_notice.add_theme_constant_override("outline_size", 5)
	_notice.add_theme_font_size_override("font_size", 16)
	_dialog = SaveDialog.new()
	add_child(_dialog)
	_dialog.save_requested.connect(_save)
	_dialog.load_requested.connect(_load)
	_dialog.visibility_changed.connect(func():
		if not _dialog.visible: _release_pause())
	_return_dialog = ConfirmationDialog.new()
	_return_dialog.title = "返回主菜单"
	_return_dialog.dialog_text = "返回主菜单前，请确认已保存当前游戏。"
	_return_dialog.ok_button_text = "返回主菜单"
	_return_dialog.cancel_button_text = "继续游戏"
	_return_dialog.confirmed.connect(_return_to_menu)
	_return_dialog.visibility_changed.connect(func():
		if not _return_dialog.visible: _release_pause())
	add_child(_return_dialog)

func _add_button(parent: Node, node_name: String, caption: String, action: Callable, hint: String) -> void:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.custom_minimum_size = Vector2(82, 28)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	GameSettingsPanelScript.style_aoe_button(button, 14)
	button.tooltip_text = hint
	button.pressed.connect(action)
	parent.add_child(button)

func _sync_layout() -> void:
	if _buttons == null:
		return
	var view_w := size.x if size.x > 0.0 else get_viewport_rect().size.x
	if view_w <= 0.0:
		view_w = 1280.0
	var band_h := UiCatalogScript.panel_scaled_top_band(view_w)
	var btn_h := clampf(band_h - 4.0, 22.0, 30.0)
	var btn_top := clampf(floor((band_h - btn_h) * 0.5), 2.0, 6.0)
	var right_margin := 8.0
	var hud := get_node_or_null("../HUD")
	if hud != null and hud.has_method("get_settings_button"):
		var settings_btn := hud.call("get_settings_button") as Button
		if settings_btn != null and settings_btn.visible:
			right_margin = 96.0
	_buttons.offset_right = -right_margin
	_buttons.offset_left = -right_margin - 270.0
	_buttons.offset_top = btn_top
	_buttons.offset_bottom = btn_top + btn_h
	var font_sz := 13 if btn_h <= 24.0 else 14
	for child in _buttons.get_children():
		if child is Button:
			child.custom_minimum_size = Vector2(82.0, btn_h)
			child.add_theme_font_size_override("font_size", font_sz)

func _close_settings_if_open() -> void:
	var hud := get_node_or_null("../HUD")
	if hud != null and hud.has_method("close_settings"):
		hud.call("close_settings")

func _bootstrap() -> Node:
	return get_node_or_null("../../Bootstrap")

func open_save() -> void:
	if GameSession.online_active or _bootstrap() == null or _dialog.visible or _return_dialog.visible: return
	_close_settings_if_open()
	_pause_for_dialog()
	_dialog.open_slots(true)

func open_load() -> void:
	if GameSession.online_active or _dialog.visible or _return_dialog.visible: return
	_close_settings_if_open()
	_pause_for_dialog()
	_dialog.open_slots(false)

func _save(path: String) -> void:
	var error := SaveService.save(_bootstrap(), path)
	if not error.is_empty():
		_dialog.show_error(error)
		_show_notice(error, true)
		return
	_dialog.hide()
	_show_notice("游戏已保存：" + ("快速存档" if path == SaveService.DEFAULT_SAVE_PATH else path.get_file().get_basename()))

func _load(path: String) -> void:
	var error := SaveService.prepare_load(path)
	if not error.is_empty():
		_dialog.show_error(error)
		return
	_release_pause()
	var scene_error := get_tree().change_scene_to_file("res://scenes/match_2d.tscn")
	if scene_error != OK:
		GameSession.pending_save_data = {}
		_pause_for_dialog()
		_dialog.show_error("无法进入存档对局：" + error_string(scene_error))
	else:
		_dialog.hide()

func _open_return() -> void:
	if _dialog.visible or _return_dialog.visible: return
	_close_settings_if_open()
	_pause_for_dialog()
	_return_dialog.popup_centered()

func _return_to_menu() -> void:
	_release_pause()
	get_tree().change_scene_to_file("res://scenes/civ_select.tscn")

func _pause_for_dialog() -> void:
	if _paused_for_dialog: return
	_previous_pause = get_tree().paused
	_paused_for_dialog = true
	get_tree().paused = true

func _release_pause() -> void:
	if not _paused_for_dialog: return
	get_tree().paused = _previous_pause
	_paused_for_dialog = false

func _show_notice(message: String, failed := false) -> void:
	_notice.text = message
	_notice.tooltip_text = message
	_notice.add_theme_color_override("font_color", Color("ffab91") if failed else Color("f1d395"))
	_notice_time = 5.0

func _process(delta: float) -> void:
	if _notice_time <= 0.0: return
	_notice_time -= delta
	if _notice_time <= 0.0: _notice.text = ""

func _unhandled_key_input(event: InputEvent) -> void:
	if GameSession.online_active or _dialog == null or _dialog.visible or _return_dialog.visible: return
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_F5:
		_close_settings_if_open()
		_save(SaveService.DEFAULT_SAVE_PATH)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_F9:
		open_load()
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	_release_pause()
