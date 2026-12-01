class_name GameSettingsPanel
extends Control
## AoE2-styled in-game settings modal hosting audio and AI autoplay controls.

signal visibility_toggled(opened: bool)

const AudioControlsScript := preload("res://scripts/ui/audio_controls.gd")

var _dim: ColorRect
var _card: PanelContainer
var _audio_controls: Control
var _ai_divider: HSeparator
var _ai_section: VBoxContainer
var _ai_body: VBoxContainer
var _blocked_callback: Callable


static func style_aoe_button(button: Button, font_size := 14) -> void:
	if button == null:
		return
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		if state == "hover":
			style.bg_color = Color("4a3c24")
			style.border_color = Color("f1d395")
		elif state == "pressed":
			style.bg_color = Color("5b4826")
			style.border_color = Color("fff0b3")
		elif state == "disabled":
			style.bg_color = Color("1c1912")
			style.border_color = Color("514831")
		else:
			style.bg_color = Color("2a2317")
			style.border_color = Color("9e8452")
		style.set_border_width_all(2 if state == "pressed" else 1)
		style.set_corner_radius_all(3)
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 3
		style.content_margin_bottom = 3
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("f6e6bd"))
	button.add_theme_color_override("font_hover_color", Color("fff6d6"))
	button.add_theme_color_override("font_pressed_color", Color("fff6d6"))
	button.add_theme_color_override("font_disabled_color", Color("8f8368"))
	button.add_theme_font_size_override("font_size", font_size)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	resized.connect(_sync_card_width)
	_sync_card_width()


func _build_ui() -> void:
	_dim = ColorRect.new()
	_dim.name = "Dim"
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.color = Color(0.02, 0.015, 0.01, 0.55)
	_dim.gui_input.connect(_on_dim_gui_input)
	add_child(_dim)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_card = PanelContainer.new()
	_card.name = "Card"
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.11, 0.085, 0.055, 0.96)
	card_style.border_color = Color("a6884e")
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(4)
	card_style.content_margin_left = 22
	card_style.content_margin_right = 22
	card_style.content_margin_top = 18
	card_style.content_margin_bottom = 18
	card_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	card_style.shadow_size = 12
	_card.add_theme_stylebox_override("panel", card_style)
	center.add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 12)
	_card.add_child(vbox)

	var header := HBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	var title := Label.new()
	title.name = "Title"
	title.text = "游戏设置"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("f6e6bd"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_button := Button.new()
	close_button.name = "CloseButton"
	close_button.text = "×"
	close_button.custom_minimum_size = Vector2(32, 30)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_button.tooltip_text = "关闭设置 [Esc / F10]"
	style_aoe_button(close_button, 15)
	close_button.pressed.connect(close)
	header.add_child(close_button)

	vbox.add_child(_make_separator("TopDivider"))

	var audio_section := VBoxContainer.new()
	audio_section.name = "AudioSection"
	audio_section.add_theme_constant_override("separation", 8)
	vbox.add_child(audio_section)

	var audio_heading := Label.new()
	audio_heading.name = "AudioHeading"
	audio_heading.text = "音量设置"
	audio_heading.add_theme_font_size_override("font_size", 15)
	audio_heading.add_theme_color_override("font_color", Color("e9d6a6"))
	audio_section.add_child(audio_heading)

	_audio_controls = AudioControlsScript.new()
	_audio_controls.name = "AudioControls"
	_audio_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	audio_section.add_child(_audio_controls)

	_ai_divider = _make_separator("AiDivider")
	_ai_divider.visible = false
	vbox.add_child(_ai_divider)

	_ai_section = VBoxContainer.new()
	_ai_section.name = "AiSection"
	_ai_section.visible = false
	_ai_section.add_theme_constant_override("separation", 8)
	vbox.add_child(_ai_section)

	var ai_heading := Label.new()
	ai_heading.name = "AiHeading"
	ai_heading.text = "AI 托管"
	ai_heading.add_theme_font_size_override("font_size", 15)
	ai_heading.add_theme_color_override("font_color", Color("e9d6a6"))
	_ai_section.add_child(ai_heading)

	_ai_body = VBoxContainer.new()
	_ai_body.name = "AiBody"
	_ai_body.add_theme_constant_override("separation", 6)
	_ai_section.add_child(_ai_body)

	vbox.add_child(_make_separator("BottomDivider"))

	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.add_theme_constant_override("separation", 8)
	vbox.add_child(footer)

	var hint := Label.new()
	hint.name = "ShortcutHint"
	hint.text = "快捷键：F10 打开/关闭设置"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("9e8f6e"))
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint)

	var resume_button := Button.new()
	resume_button.name = "ResumeButton"
	resume_button.text = "继续游戏"
	resume_button.custom_minimum_size = Vector2(108, 34)
	resume_button.focus_mode = Control.FOCUS_NONE
	resume_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	style_aoe_button(resume_button, 14)
	resume_button.pressed.connect(close)
	footer.add_child(resume_button)


func _make_separator(node_name: String) -> HSeparator:
	var sep := HSeparator.new()
	sep.name = node_name
	var line := StyleBoxFlat.new()
	line.bg_color = Color("6c5733")
	line.content_margin_top = 1
	line.content_margin_bottom = 1
	sep.add_theme_stylebox_override("separator", line)
	return sep


func _sync_card_width() -> void:
	if _card == null:
		return
	var view_w := size.x if size.x > 0.0 else get_viewport_rect().size.x
	if view_w <= 0.0:
		view_w = 1280.0
	_card.custom_minimum_size.x = minf(500.0, maxf(320.0, view_w - 32.0))


func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()
		accept_event()


func open() -> void:
	if _blocked_callback.is_valid() and bool(_blocked_callback.call()):
		visibility_toggled.emit(false)
		return
	_sync_card_width()
	if not visible:
		visible = true
		visibility_toggled.emit(true)


func close() -> void:
	if not visible:
		return
	visible = false
	var vp := get_viewport()
	if vp != null:
		var focused := vp.gui_get_focus_owner()
		if focused != null and is_ancestor_of(focused):
			focused.release_focus()
	visibility_toggled.emit(false)


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func is_open() -> bool:
	return visible


func get_audio_controls() -> Control:
	return _audio_controls


func get_card() -> PanelContainer:
	return _card


func mount_ai_settings(node: Control) -> bool:
	if node == null or _ai_body == null:
		return false
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	_ai_body.add_child(node)
	_ai_divider.visible = true
	_ai_section.visible = true
	return true


func has_ai_settings() -> bool:
	return _ai_section != null and _ai_section.visible


func set_blocked_callback(callback: Callable) -> void:
	_blocked_callback = callback


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key == KEY_F10 and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
		toggle()
		get_viewport().set_input_as_handled()
		return
	if visible:
		if key == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
			return
		if key != KEY_F3:
			get_viewport().set_input_as_handled()
