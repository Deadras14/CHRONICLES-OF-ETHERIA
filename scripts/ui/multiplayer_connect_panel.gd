class_name MultiplayerConnectPanel
extends CanvasLayer

## Minimal development-only multiplayer connection and debug panel (toggle with F4).
## Kept separate from the final login UI and never fakes server status.

signal connect_requested(address: String, port: int, display_name: String)
signal disconnect_requested()

@export var start_visible: bool = true
@export var toggle_key: Key = KEY_F4

var _panel: PanelContainer
var _address_input: LineEdit
var _port_input: LineEdit
var _name_input: LineEdit
var _connect_button: Button
var _disconnect_button: Button
var _status_label: Label
var _peer_label: Label
var _players_label: Label
var _debug_label: Label
var _manager: Variant


func _ready() -> void:
	layer = 18
	_manager = get_node_or_null("/root/NetworkManager")
	_build_ui()
	_panel.visible = start_visible
	_connect_manager_signals()
	_refresh_status()


func _build_ui() -> void:
	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.offset_left = -336.0
	_panel.offset_top = 18.0
	_panel.offset_right = -18.0
	_panel.offset_bottom = 320.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.055, 0.1, 0.88)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.56, 0.47, 0.3, 0.9)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_right = 8
	sb.corner_radius_bottom_left = 8
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_panel.add_theme_stylebox_override("panel", sb)
	root_ctrl.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(vbox)

	var title := Label.new()
	title.text = "MULTIPLAYER DEV (F4)"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.922, 0.769, 0.486, 1.0))
	vbox.add_child(title)

	var addr_row := HBoxContainer.new()
	addr_row.add_theme_constant_override("separation", 6)
	vbox.add_child(addr_row)

	_address_input = LineEdit.new()
	_address_input.placeholder_text = "Server IP"
	_address_input.text = ClientConfig.DEFAULT_SERVER_ADDRESS
	_address_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	addr_row.add_child(_address_input)

	_port_input = LineEdit.new()
	_port_input.placeholder_text = "Port"
	_port_input.text = str(ClientConfig.DEFAULT_PORT)
	_port_input.custom_minimum_size = Vector2(72, 0)
	addr_row.add_child(_port_input)

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Display Name"
	_name_input.text = ClientConfig.DEFAULT_DISPLAY_NAME
	vbox.add_child(_name_input)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_row)

	_connect_button = Button.new()
	_connect_button.text = "Connect"
	_connect_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_connect_button.pressed.connect(_on_connect_pressed)
	btn_row.add_child(_connect_button)

	_disconnect_button = Button.new()
	_disconnect_button.text = "Disconnect"
	_disconnect_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_disconnect_button.disabled = true
	_disconnect_button.pressed.connect(_on_disconnect_pressed)
	btn_row.add_child(_disconnect_button)

	_status_label = _make_info_label("Status: Offline (Local)")
	_peer_label = _make_info_label("Peer ID: -   Net ID: -")
	_players_label = _make_info_label("Players: 0")
	_debug_label = _make_info_label("Inputs: 0   Tick: 0")
	_debug_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_status_label)
	vbox.add_child(_peer_label)
	vbox.add_child(_players_label)
	vbox.add_child(_debug_label)


func _make_info_label(initial_text: String) -> Label:
	var lbl := Label.new()
	lbl.text = initial_text
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.84, 0.86, 0.92, 1.0))
	return lbl


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == toggle_key:
			_panel.visible = not _panel.visible
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _panel != null and _panel.visible:
		_refresh_status()


func set_fields(address: String, port: int, display_name: String) -> void:
	if _address_input != null:
		_address_input.text = address
	if _port_input != null:
		_port_input.text = str(port)
	if _name_input != null:
		_name_input.text = display_name


func _on_connect_pressed() -> void:
	var addr := _address_input.text.strip_edges()
	var port_text := _port_input.text.strip_edges()
	var port := int(port_text) if port_text.is_valid_int() else 0
	var disp := _name_input.text.strip_edges()
	connect_requested.emit(addr, port, disp)


func _on_disconnect_pressed() -> void:
	disconnect_requested.emit()


func _connect_manager_signals() -> void:
	if _manager == null:
		return
	for sig_name in ["client_status_changed", "connection_succeeded", "connection_failed", "server_disconnected", "client_disconnected", "client_players_changed", "snapshot_received"]:
		if _manager.has_signal(sig_name) and not _manager.is_connected(sig_name, _refresh_status_vararg):
			_manager.connect(sig_name, _refresh_status_vararg)


func _refresh_status_vararg(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
	_refresh_status()


func _refresh_status() -> void:
	if _manager == null or _status_label == null:
		return
	var snap: Dictionary = _manager.get_status_snapshot()
	var client_snap: Dictionary = snap.get("client", {})
	var status_name := str(client_snap.get("status_name", "disconnected"))
	var detail := str(client_snap.get("detail", ""))
	var peer_id := int(client_snap.get("local_peer_id", 0))
	var net_id := int(client_snap.get("local_network_id", 0))
	var player_count := int(client_snap.get("connected_player_count", 0))
	var stats: Dictionary = client_snap.get("stats", {})
	var last_tick := int(stats.get("last_snapshot_tick", 0))
	var inputs_sent := int(snap.get("input_sent_count", 0))
	var last_err := str(client_snap.get("last_error", ""))

	var is_active_conn := status_name in ["connecting", "connected", "handshaking", "active"]
	_connect_button.disabled = is_active_conn
	_disconnect_button.disabled = not is_active_conn

	_status_label.text = "Status: %s" % status_name.capitalize()
	_peer_label.text = "Peer ID: %s   Net ID: %s" % [str(peer_id) if peer_id > 0 else "-", str(net_id) if net_id > 0 else "-"]
	_players_label.text = "Connected Players: %d" % player_count
	var dbg := "Inputs: %d   Tick: %d" % [inputs_sent, last_tick]
	if not last_err.is_empty():
		dbg += "\nErr: " + last_err
	elif not detail.is_empty():
		dbg += "\n" + detail
	_debug_label.text = dbg
