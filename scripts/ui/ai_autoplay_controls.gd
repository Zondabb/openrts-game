extends Control

const PREMIER_PANEL_PATH := "res://scripts/ui/premier_panel.gd"
const UiCatalogScript := preload("res://scripts/presentation/ui_catalog.gd")
const GameSettingsPanelScript := preload("res://scripts/ui/game_settings_panel.gd")

## The control belongs to the local player; the match controller owns authority.
var _controller: Node
## Subtitles and speech for what this player's premier says while the AI plays for them.
## Stays null when the panel's script cannot be loaded; everything else here works without it.
var _premier: Control
var _starting_broadcasts: Array[Array] = []
var _panel: PanelContainer
var _check: CheckBox
var _follow: CheckBox
var _status: Label
var _service_button: Button
var _service_panel: PanelContainer
var _service_rows: Dictionary = {}
var _service_note: Label
var _route_message := ""
var _instruction_panel: PanelContainer
var _instruction: LineEdit
var _send: Button
var _settings_container: VBoxContainer
var _display_options: HBoxContainer
var _hide_console: CheckBox
var _hosted_hint: Label
var _mounted_in_settings := false
const INSTRUCTION_HINT := "给本队 AI 下指令，例如：增加食物采集"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if get_node("/root/GameSession").get("online_spectator") == true:
		hide()
		set_process(false)
		return
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.08, 0.055, 0.88)
	style.border_color = Color(0.48, 0.39, 0.24, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 6
	style.content_margin_right = 8
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	_panel.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	_panel.add_child(row)
	_check = CheckBox.new()
	_check.name = "AutoplayCheck"
	_check.text = "AI 托管（Python LLM）"
	_check.focus_mode = Control.FOCUS_NONE
	_check.add_theme_font_size_override("font_size", 14)
	_apply_checkbox_icons(_check)
	_check.disabled = true
	_check.toggled.connect(_on_toggled)
	row.add_child(_check)
	_status = Label.new()
	_status.name = "Status"
	_status.add_theme_font_size_override("font_size", 13)
	_status.text = "准备中…"
	_status.mouse_filter = Control.MOUSE_FILTER_PASS
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_status)
	_follow = CheckBox.new()
	_follow.name = "BroadcastCamera"
	_follow.text = "自动运镜"
	_follow.focus_mode = Control.FOCUS_NONE
	_follow.tooltip_text = "优先展示视野内的交战，其次是建筑完工和新单位。方向键、小地图或滚轮可手动调整，7 秒后恢复。"
	_follow.add_theme_font_size_override("font_size", 14)
	_apply_checkbox_icons(_follow)
	_follow.button_pressed = true
	_follow.hide()
	_follow.toggled.connect(_on_follow_toggled)
	row.add_child(_follow)
	_service_button = Button.new()
	_service_button.name = "ServiceSettings"
	_service_button.text = "AI 地址"
	_service_button.focus_mode = Control.FOCUS_NONE
	_service_button.toggle_mode = true
	_service_button.visible = false
	GameSettingsPanelScript.style_aoe_button(_service_button, 13)
	_service_button.toggled.connect(_on_service_panel_toggled)
	row.add_child(_service_button)
	_build_instruction_panel(style)
	_build_service_panel(style)
	_build_premier_panel(style)
	_display_options = HBoxContainer.new()
	_display_options.name = "DisplayOptions"
	_display_options.add_theme_constant_override("separation", 8)
	_display_options.hide()
	add_child(_display_options)
	_hide_console = CheckBox.new()
	_hide_console.name = "HideConsoleCheck"
	_hide_console.text = "托管时隐藏底部控制台（仅保留小地图）"
	_hide_console.focus_mode = Control.FOCUS_NONE
	_hide_console.add_theme_font_size_override("font_size", 13)
	_apply_checkbox_icons(_hide_console)
	_hide_console.tooltip_text = "AI 托管期间隐藏下方命令与信息栏，仅保留右下角小地图，扩大战场视野。取消托管后自动恢复。"
	_hide_console.button_pressed = false
	_hide_console.toggled.connect(_on_hide_console_toggled)
	_display_options.add_child(_hide_console)
	_try_mount_in_settings()
	resized.connect(_sync_layout)
	_sync_layout()
	call_deferred("_bind_controller")


func _apply_checkbox_icons(checkbox: CheckBox) -> void:
	checkbox.add_theme_icon_override("unchecked", _checkbox_icon(false, false))
	checkbox.add_theme_icon_override("checked", _checkbox_icon(true, false))
	checkbox.add_theme_icon_override("unchecked_disabled", _checkbox_icon(false, true))
	checkbox.add_theme_icon_override("checked_disabled", _checkbox_icon(true, true))


func _try_mount_in_settings() -> void:
	var hud := get_node_or_null("../HUD")
	if hud == null or not hud.has_method("mount_ai_settings"):
		return
	_settings_container = VBoxContainer.new()
	_settings_container.name = "AiAutoplaySettings"
	_settings_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_container.add_theme_constant_override("separation", 8)

	var inner_style := StyleBoxFlat.new()
	inner_style.bg_color = Color(0.075, 0.06, 0.04, 0.85)
	inner_style.border_color = Color(0.45, 0.36, 0.22, 0.75)
	inner_style.set_border_width_all(1)
	inner_style.set_corner_radius_all(4)
	inner_style.content_margin_left = 10
	inner_style.content_margin_right = 10
	inner_style.content_margin_top = 6
	inner_style.content_margin_bottom = 6
	_panel.add_theme_stylebox_override("panel", inner_style)
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	remove_child(_panel)
	_settings_container.add_child(_panel)

	if _display_options != null:
		remove_child(_display_options)
		_settings_container.add_child(_display_options)
		_display_options.show()

	var service_style := inner_style.duplicate() as StyleBoxFlat
	service_style.content_margin_top = 8
	service_style.content_margin_bottom = 8
	_service_panel.add_theme_stylebox_override("panel", service_style)
	_service_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	remove_child(_service_panel)
	_settings_container.add_child(_service_panel)

	_hosted_hint = Label.new()
	_hosted_hint.name = "HostedHint"
	_hosted_hint.text = "开启托管后，可在屏幕左上角向本队 AI 下达指令并查看首相播报。"
	_hosted_hint.add_theme_font_size_override("font_size", 12)
	_hosted_hint.add_theme_color_override("font_color", Color("b8a982"))
	_hosted_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_container.add_child(_hosted_hint)

	if bool(hud.call("mount_ai_settings", _settings_container)):
		_mounted_in_settings = true


func get_autoplay_checkbox() -> CheckBox:
	return _check


func get_broadcast_camera_checkbox() -> CheckBox:
	return _follow


func get_hide_console_checkbox() -> CheckBox:
	return _hide_console


func get_status_label() -> Label:
	return _status


func get_service_settings_button() -> Button:
	return _service_button


func get_service_panel() -> PanelContainer:
	return _service_panel


func is_mounted_in_settings() -> bool:
	return _mounted_in_settings


func _build_instruction_panel(style: StyleBoxFlat) -> void:
	_instruction_panel = PanelContainer.new()
	_instruction_panel.name = "InstructionPanel"
	_instruction_panel.add_theme_stylebox_override("panel", style)
	_instruction_panel.hide()
	add_child(_instruction_panel)
	var row := HBoxContainer.new()
	_instruction_panel.add_child(row)
	_instruction = LineEdit.new()
	_instruction.placeholder_text = INSTRUCTION_HINT
	_instruction.max_length = AiProtocol.MAX_PLAYER_INSTRUCTION_LENGTH
	_instruction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_instruction.text_submitted.connect(_submit_instruction)
	row.add_child(_instruction)
	_send = Button.new()
	_send.text = "发送指令"
	_send.disabled = true
	_send.pressed.connect(func(): _submit_instruction(_instruction.text))
	_instruction.text_changed.connect(func(value: String): _send.disabled = value.strip_edges().is_empty())
	row.add_child(_send)

func _build_premier_panel(style: StyleBoxFlat) -> void:
	# Loaded by path when the controls are built, not preloaded: a fault in the
	# subtitle panel must not take the managed-play controls down with it.
	var panel_script := load(PREMIER_PANEL_PATH) as GDScript
	if panel_script == null or not panel_script.can_instantiate():
		push_warning("首相播报面板加载失败，托管控件照常工作。")
		return
	var panel: Variant = panel_script.new()
	if not (panel is Control):
		return
	_premier = panel
	_premier.name = "PremierPanel"
	var frame: StyleBoxFlat = style.duplicate()
	frame.content_margin_top = 4
	frame.content_margin_bottom = 6
	_premier.add_theme_stylebox_override("panel", frame)
	_premier.hide()
	add_child(_premier)


func _on_premier_spoke(team: int, lines: Array) -> void:
	# A player sees and hears only their own premier.
	var local: Variant = _controller.get("local_team") if is_instance_valid(_controller) else null
	if not is_inside_tree() or _premier == null or local == null or team != int(local):
		return
	if not _premier.visible:
		# A private message can arrive before the replica applies the AI-enable frame.
		var state: Dictionary = _controller.local_state()
		if state.enabled and state.status in ["pending", "connecting"]:
			while _starting_broadcasts.size() >= _premier.KEPT:
				_starting_broadcasts.pop_front()
			_starting_broadcasts.append(lines)
		return
	_premier.call("receive", lines)
	call_deferred("_sync_layout")


func _submit_instruction(value: String) -> void:
	if not _instruction_panel.is_visible_in_tree() or value.strip_edges().is_empty(): return
	if _controller.request_local_instruction(value):
		_instruction.clear()
		_send.disabled = true
		_instruction.placeholder_text = "已提交：" + value.strip_edges()
		_instruction.tooltip_text = _instruction.placeholder_text
	else:
		_status.text = "指令未提交，请重试"

func _build_service_panel(style: StyleBoxFlat) -> void:
	_service_panel = PanelContainer.new()
	_service_panel.name = "ServicePanel"
	_service_panel.visible = false
	_service_panel.add_theme_stylebox_override("panel", style.duplicate())
	add_child(_service_panel)
	var contents := VBoxContainer.new()
	contents.name = "Contents"
	contents.add_theme_constant_override("separation", 4)
	_service_panel.add_child(contents)
	for team in [0, 1]:
		var row := HBoxContainer.new()
		row.name = "Team%d" % team
		contents.add_child(row)
		var label := Label.new()
		label.text = "队伍 %d AI" % (team + 1)
		label.add_theme_font_size_override("font_size", 13)
		row.add_child(label)
		var address := LineEdit.new()
		address.name = "Address"
		address.placeholder_text = "http://127.0.0.1:8765"
		address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		address.custom_minimum_size.x = 80
		address.add_theme_font_size_override("font_size", 13)
		address.add_theme_color_override("font_uneditable_color", Color("e0d0a7"))
		address.text_submitted.connect(func(_value: String) -> void: _apply_service_url(team))
		row.add_child(address)
		var apply := Button.new()
		apply.name = "Apply"
		apply.text = "应用"
		apply.pressed.connect(_apply_service_url.bind(team))
		row.add_child(apply)
		var status := Label.new()
		status.name = "Team%dStatus" % team
		status.add_theme_font_size_override("font_size", 12)
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		contents.add_child(status)
		_service_rows[team] = {"row": row, "address": address, "apply": apply, "status": status}
	_service_note = Label.new()
	_service_note.name = "Note"
	_service_note.add_theme_font_size_override("font_size", 12)
	_service_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	contents.add_child(_service_note)


func _on_service_panel_toggled(open: bool) -> void:
	_service_panel.visible = open and _service_button.visible
	_sync_layout()


func _sync_service_settings(state: Dictionary) -> void:
	var game := get_node_or_null("/root/GameSession")
	var online := game != null and bool(game.get("online_active"))
	var local_team := int(game.call("local_team")) if game != null else 0
	_service_button.visible = online and _controller.has_method("team_service_url")
	_service_panel.visible = _service_button.visible and _service_button.button_pressed
	for team: int in _service_rows:
		var entry: Dictionary = _service_rows[team]
		entry.row.visible = team == local_team
		var address: LineEdit = entry.address
		address.editable = team == local_team and String(state.get("status", "")) != "ended"
		entry.apply.visible = entry.row.visible
		entry.apply.disabled = not address.editable
		var team_state: Dictionary = state
		var team_status := String(team_state.get("status", "off"))
		var status_text := {"active": "托管中", "connecting": "正在连接…", "error": "连接失败", "ended": "对局结束"}
		entry.status.text = String(status_text.get(team_status, "手动控制"))
		if team_status == "error":
			entry.status.text = String(team_state.get("message", "连接失败，请检查 Python 服务"))
		entry.status.visible = entry.row.visible
		entry.status.add_theme_color_override("font_color", Color("ffb195") if team_status == "error" else Color("e0d0a7"))
		if _controller.has_method("team_service_url"):
			var actual := String(_controller.call("team_service_url", team))
			# Preserve unsubmitted edits while state updates arrive from the AI.
			if not address.has_focus() and not bool(address.get_meta("dirty", false)):
				address.text = actual
			address.tooltip_text = "当前服务：" + actual
		if not address.text_changed.is_connected(_on_address_edited.bind(team)):
			address.text_changed.connect(_on_address_edited.bind(team))
	var note := "此地址由本机访问；127.0.0.1 指本机。更换地址会重连自己的 AI。"
	_service_note.text = note + ("\n" + _route_message if not _route_message.is_empty() else "")
	# Fit the panel to the local player's row.
	call_deferred("_sync_layout")


func _on_address_edited(_text: String, team: int) -> void:
	_service_rows[team].address.set_meta("dirty", true)


func _apply_service_url(team: int) -> void:
	if not is_instance_valid(_controller) or not _controller.has_method("request_team_service_url"):
		return
	var entry: Dictionary = _service_rows[team]
	var accepted := bool(_controller.call("request_team_service_url", team, String(entry.address.text)))
	_route_message = "地址已应用。" if accepted else "地址无效或无权修改；请输入 http:// 或 https:// 服务地址。"
	if accepted:
		entry.address.set_meta("dirty", false)
		entry.address.text = String(_controller.call("team_service_url", team))
	_sync_state()


func _checkbox_icon(checked: bool, disabled: bool) -> Texture2D:
	# An explicit gold outline stays visible on the original dark game theme.
	# These native SVG icons scale cleanly and require no bitmap assets.
	var border := "#978b6a" if disabled else "#ddc792"
	var fill := "#25251e" if disabled else "#1c2016"
	var mark := ""
	if checked:
		fill = "#3d4431" if disabled else "#365833"
		border = "#a99b75" if disabled else "#f1d395"
		var ink := "#bdc69f" if disabled else "#eaf8bf"
		mark = "<path d='M4 9 L7.2 12.2 L13.6 5.8' fill='none' stroke='%s' stroke-width='2.5' stroke-linecap='round' stroke-linejoin='round'/>" % ink
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='18' height='18' viewBox='0 0 18 18'><rect x='1' y='1' width='16' height='16' rx='2' fill='%s' stroke='%s' stroke-width='2'/>%s</svg>" % [fill, border, mark]
	var icon := Image.new()
	icon.load_svg_from_string(svg)
	return ImageTexture.create_from_image(icon)


func _process(_delta: float) -> void:
	# Bootstrap creates the controller after the scene's child _ready calls.
	if _controller == null:
		_bind_controller()


func _bind_controller() -> void:
	_controller = get_node_or_null("../../PlayerAiControl")
	if _controller == null or not _controller.has_method("local_state"):
		_controller = null
		return
	if _controller.has_signal("state_changed") and not _controller.is_connected("state_changed", _sync_state):
		_controller.connect("state_changed", _sync_state)
	if _controller.has_signal("premier_spoke") and not _controller.is_connected("premier_spoke", _on_premier_spoke):
		_controller.connect("premier_spoke", _on_premier_spoke)
	_sync_state()
	set_process(false)


func _sync_state() -> void:
	if not is_inside_tree() or not is_instance_valid(_controller):
		return
	var state: Dictionary = _controller.call("local_state")
	var enabled := bool(state.get("enabled", false))
	var status := String(state.get("status", "off"))
	var available := bool(state.get("available", false))
	var message := String(state.get("message", ""))
	_instruction_panel.visible = available and enabled and status == "active" and _controller.has_method("request_local_instruction")
	if not _instruction_panel.visible:
		_instruction.clear()
		_send.disabled = true
		_instruction.placeholder_text = INSTRUCTION_HINT
		_instruction.tooltip_text = ""
	if _premier != null:
		# The premier speaks only while the AI plays for this player.
		var hosted := enabled and status == "active" and _controller.has_signal("premier_spoke")
		var waiting_host := enabled and status in ["pending", "connecting"]
		if not hosted and (_premier.visible or not waiting_host):
			_premier.call("clear")
		_premier.visible = hosted
		if hosted:
			for lines in _starting_broadcasts:
				_premier.call("receive", lines)
			_starting_broadcasts.clear()
		elif not waiting_host:
			_starting_broadcasts.clear()
	_follow.visible = enabled and status == "active" and has_node("../../Camera2D/BroadcastDirector")
	_check.set_pressed_no_signal(enabled)
	_check.disabled = status == "ended" or (not available and not enabled)
	match status:
		"connecting": _status.text = "正在连接…"
		"active": _status.text = "托管中"
		"error": _status.text = "连接失败，勾选重试"
		"ended": _status.text = "对局结束"
		_: _status.text = "手动控制" if available else "准备中…"
	var color := Color("e0d0a7")
	if status == "active": color = Color("c2e5ad")
	elif status == "error": color = Color("ffb195")
	_status.add_theme_color_override("font_color", color)
	var hint := "勾选后，外部 Python LLM 接管自己的队伍，负责探索、建设、生产和出兵。\n取消会停止本机 AI；已提交的游戏指令仍按帧执行。"
	var game := get_node_or_null("/root/GameSession")
	if game != null and bool(game.get("online_active")):
		hint += "\n联机时由本机连接自己的 Python AI 服务。"
	if not message.is_empty(): hint += "\n" + message
	_check.tooltip_text = hint
	_status.tooltip_text = message if not message.is_empty() else hint
	var active := enabled and status == "active"
	if _hide_console != null:
		_hide_console.disabled = status == "ended"
	_sync_bottom_console(active)
	_sync_service_settings(state)


func _on_toggled(enabled: bool) -> void:
	if is_instance_valid(_controller):
		_controller.call("request_local_enabled", enabled)
	# Render authoritative state, including a rejected or pending request.
	_sync_state()

func _on_follow_toggled(enabled: bool) -> void:
	var director := get_node_or_null("../../Camera2D/BroadcastDirector")
	if director != null:
		director.set_follow_enabled(enabled)

func _on_hide_console_toggled(_hidden: bool) -> void:
	var active := false
	if is_instance_valid(_controller) and _controller.has_method("local_state"):
		var state: Dictionary = _controller.call("local_state")
		active = bool(state.get("enabled", false)) and String(state.get("status", "off")) == "active"
	_sync_bottom_console(active)

func _sync_bottom_console(active: bool) -> void:
	var hud := get_node_or_null("../HUD")
	if hud != null and hud.has_method("set_bottom_console_hidden"):
		hud.call("set_bottom_console_hidden", active and _hide_console != null and _hide_console.button_pressed)

func _exit_tree() -> void:
	_sync_bottom_console(false)


func _sync_layout() -> void:
	if _panel == null:
		return
	var view_w := size.x if size.x > 0.0 else get_viewport_rect().size.x
	if view_w <= 0.0:
		view_w = 1280.0
	var panel_w := minf(440.0, maxf(280.0, view_w - 32.0))
	if _mounted_in_settings:
		var top_y := UiCatalogScript.panel_scaled_top_band(view_w) + 6.0
		_instruction_panel.position = Vector2(16.0, top_y)
		_instruction_panel.size = Vector2(panel_w, 0.0)
		if _premier != null:
			var premier_top := _instruction_panel.position.y + _instruction_panel.size.y + 4.0 if _instruction_panel.visible else top_y
			_premier.position = Vector2(16.0, premier_top)
			_premier.size = Vector2(panel_w, 0.0)
		return
	_panel.position = Vector2(16, 36)
	_panel.size = Vector2(panel_w, 34)
	_instruction_panel.position = Vector2(16, 74)
	_instruction_panel.size = Vector2(_panel.size.x, 0)
	if _service_panel != null:
		_service_panel.position = Vector2(16, _instruction_panel.position.y + _instruction_panel.size.y + 4 if _instruction_panel.visible else 74.0)
		_service_panel.size = Vector2(_panel.size.x, 0)
	if _premier != null:
		var top := _instruction_panel.position.y + _instruction_panel.size.y + 4 if _instruction_panel.visible else 74.0
		if _service_panel != null and _service_panel.visible:
			top = _service_panel.position.y + _service_panel.size.y + 4
		_premier.position = Vector2(16, top)
		_premier.size = Vector2(_panel.size.x, 0)
