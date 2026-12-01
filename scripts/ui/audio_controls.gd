extends HBoxContainer
## Shared compact sound control for the menu and in-game settings.

var _mute: CheckButton
var _volume: HSlider
var _value_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_constant_override("separation", 6)
	_mute = CheckButton.new()
	_mute.name = "MuteToggle"
	_mute.text = "音效"
	_mute.focus_mode = Control.FOCUS_NONE
	_mute.tooltip_text = "开启或静音原版音效"
	add_child(_mute)
	_volume = HSlider.new()
	_volume.name = "VolumeSlider"
	_volume.custom_minimum_size = Vector2(96, 28)
	_volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume.min_value = 0.0
	_volume.max_value = 1.0
	_volume.step = 0.05
	_volume.tooltip_text = "音效音量"
	add_child(_volume)
	_value_label = Label.new()
	_value_label.name = "VolumeValue"
	_value_label.custom_minimum_size = Vector2(38, 0)
	_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_value_label.add_theme_font_size_override("font_size", 13)
	add_child(_value_label)
	var audio := _audio()
	_mute.toggled.connect(func(enabled: bool):
		var target := _audio()
		if target != null:
			target.set_muted(not enabled, true))
	_volume.value_changed.connect(func(value: float):
		var target := _audio()
		if target != null:
			target.set_master_volume(value))
	_volume.drag_ended.connect(func(_changed: bool):
		var target := _audio()
		if target != null:
			target.save_settings())
	_volume.focus_exited.connect(func():
		var target := _audio()
		if target != null:
			target.save_settings())
	if audio != null and audio.has_signal("settings_changed") and not audio.settings_changed.is_connected(_sync):
		audio.settings_changed.connect(_sync)
	_sync()


func _audio() -> Node:
	return get_node_or_null("/root/GameAudio")


func _sync() -> void:
	var audio := _audio()
	if audio == null:
		return
	var raw_muted: Variant = audio.get("muted")
	var raw_volume: Variant = audio.get("master_volume")
	if raw_muted == null or raw_volume == null:
		return
	var muted := bool(raw_muted)
	var master_volume := float(raw_volume)
	_mute.set_pressed_no_signal(not muted)
	_volume.set_value_no_signal(master_volume)
	if _value_label != null:
		_value_label.text = "静音" if muted else "%d%%" % int(round(master_volume * 100.0))
		_value_label.add_theme_color_override("font_color", Color("9a8d71") if muted else Color("e0d0a7"))
