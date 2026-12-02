extends Node

signal updated(state: Dictionary)
signal notice(message: String)
signal session_closed

const Rules = preload("res://scripts/core/round_rules.gd")
const PROTOCOL := 4
const DEFAULT_PORT := 24567
var rules: RoundRules
var state: Dictionary = {}
var active := false
var practice_as_runner := false
var practice := false
var my_id := 1
var room_code := ""
var desired_name := "Player"
var desired_color := 0
var authority := false
var dedicated := false
var websocket := false
var _admission_deadlines: Dictionary = {}
var input_direction := Vector2.ZERO
var desired_avatar: Dictionary = {}
var sequence := 0
var _last_input: Dictionary = {}
var _last_sequence: Dictionary = {}
var _action_times: Dictionary = {}
var _avatar_times: Dictionary = {}
var _send_clock := 0.0
var _bot_ack_clock := 0.0
var _pending_bot := 0
var _snapshot_sequence := 0
var _received_sequence := -1
var _critical_signature := ""

func _ready() -> void:
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_server_lost)

func start_practice(display_name: String, color: int) -> void:
	leave(false)
	practice = true
	authority = true
	active = true
	my_id = 1
	room_code = "PRACTICE"
	rules = Rules.new()
	rules.add_player(1, display_name, color, desired_avatar)
	var character := int(Rules.Catalog.clean(desired_avatar).character)
	var count := 0
	for offset in range(1, 10):
		var pick := (character + offset) % 10
		var bot_name: String = Rules.Catalog.NAMES[pick]
		if bot_name.nocasecmp_to(display_name.strip_edges()) == 0:
			continue
		count += 1
		rules.add_player(count + 1, bot_name, pick % 8, {"character": pick})
		if count == 5:
			break
	if practice_as_runner:
		rules.next_chaser = 2
	rules.action(1, "start")
	_publish()
	notice.emit("Practice · keyboard or joystick to move. Call a runner to begin.")

func host_room(display_name: String, color: int, port: int = DEFAULT_PORT) -> Error:
	if OS.has_feature("web"):
		notice.emit("Browser preview supports practice. Use a dedicated wss:// server to join an online room.")
		return ERR_UNAVAILABLE
	leave(false)
	var peer = ClassDB.instantiate("ENetMultiplayerPeer")
	var error: Error = peer.create_server(port, 9)
	if error != OK:
		notice.emit("Cannot host on UDP port %d (%s)." % [port, error_string(error)])
		return error
	multiplayer.multiplayer_peer = peer
	rules = Rules.new()
	rules.add_player(1, display_name, color, desired_avatar)
	room_code = _new_code()
	my_id = 1
	authority = true
	active = true
	_publish()
	notice.emit("Room ready. Share your host IP, port %d and code %s." % [port, room_code])
	return OK

# One dedicated authoritative room per process; TLS terminates at the proxy.
func serve_room(code: String, port: int = 24568, bind_address: String = "0.0.0.0") -> Error:
	if OS.has_feature("web"):
		return ERR_UNAVAILABLE
	var clean_code := code.strip_edges().to_upper()
	if clean_code.length() != 6:
		return ERR_INVALID_PARAMETER
	leave(false)
	var peer := WebSocketMultiplayerPeer.new()
	var error := peer.create_server(port, bind_address)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	# All game RPCs go through authority; no client-to-client relay is needed.
	multiplayer.server_relay = false
	rules = Rules.new()
	room_code = clean_code
	dedicated = true
	websocket = true
	authority = true
	active = true
	my_id = 1 # Server is authority only and never consumes a player slot.
	_publish()
	return OK

func join_room(display_name: String, color: int, address: String, code: String, port: int = DEFAULT_PORT) -> Error:
	var endpoint := address.strip_edges()
	var use_ws := endpoint.begins_with("ws://") or endpoint.begins_with("wss://")
	if OS.has_feature("web") and not use_ws:
		notice.emit("Enter a wss:// dedicated server URL. LAN IP rooms require the native game.")
		return ERR_UNAVAILABLE
	leave(false)
	desired_name = display_name
	desired_color = color
	room_code = code.strip_edges().to_upper()
	var peer: MultiplayerPeer
	var error: Error
	websocket = use_ws
	if use_ws:
		var socket := WebSocketMultiplayerPeer.new()
		error = socket.create_client(endpoint)
		peer = socket
	else:
		var enet = ClassDB.instantiate("ENetMultiplayerPeer")
		error = enet.create_client(endpoint, port)
		peer = enet
	if error != OK:
		notice.emit("Could not connect: " + error_string(error))
		return error
	multiplayer.multiplayer_peer = peer
	notice.emit("Connecting to " + endpoint + "…")
	return OK

func leave(announce: bool = true) -> void:
	active = false
	practice = false
	authority = false
	dedicated = false
	websocket = false
	_admission_deadlines.clear()
	state = {}
	input_direction = Vector2.ZERO
	_last_input.clear()
	_last_sequence.clear()
	_action_times.clear()
	_avatar_times.clear()
	_pending_bot = 0
	_bot_ack_clock = 0.0
	_send_clock = 0.0
	sequence = 0
	_snapshot_sequence = 0
	_received_sequence = -1
	_critical_signature = ""
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	multiplayer.server_relay = true
	if announce:
		session_closed.emit()

func act(kind: String, recipient: int = 0) -> void:
	if not active:
		return
	if authority:
		_apply_action(my_id, kind, recipient)
	else:
		_receive_action.rpc_id(1, kind, recipient)

func _physics_process(delta: float) -> void:
	if not active:
		return
	_send_clock += delta
	if authority:
		if not dedicated:
			rules.set_input(my_id, input_direction)
		for id in _admission_deadlines.keys():
			if Time.get_ticks_msec() > int(_admission_deadlines[id]):
				_admission_deadlines.erase(id)
				multiplayer.multiplayer_peer.disconnect_peer(id)
		if practice:
			_update_bots(delta)
		else:
			var now := Time.get_ticks_msec()
			for id in rules.players:
				if id != my_id and now - int(_last_input.get(id, 0)) > 350:
					rules.set_input(id, Vector2.ZERO)
		rules.simulate(delta)
	if _send_clock >= 0.05:
		_send_clock = 0.0
		if authority:
			_publish()
		else:
			sequence += 1
			if websocket:
				_receive_ws_input.rpc_id(1, input_direction, sequence)
			else:
				_receive_input.rpc_id(1, input_direction, sequence)

func _update_bots(delta: float) -> void:
	if rules.phase != "playing":
		return
	var chase_pos: Vector2 = rules.players[rules.chaser].position
	for id in rules.players:
		if id == my_id:
			continue
		var p: Dictionary = rules.players[id]
		if p.eliminated:
			continue
		var direction: Vector2
		if id == rules.chaser and rules.players.has(rules.target):
			direction = (rules.players[rules.target].position - p.position).normalized()
		elif id == rules.target:
			direction = (p.position - chase_pos).normalized()
		else:
			var angle := rules.round_time * 0.5 + float(id) * 2.0
			direction = Vector2(cos(angle), sin(angle)) * 0.55
		# Bots steer away from the edge, but follow the same obstacle/catch rules.
		if absf(p.position.x) > 14.0:
			direction.x = -signf(p.position.x)
		if absf(p.position.y) > 14.0:
			direction.y = -signf(p.position.y)
		var ahead: Vector2 = p.position + direction.normalized() * 0.8
		if rules._blocked(ahead, p.y):
			rules.action(id, "jump")
			# Keep bots moving around corners instead of pushing into obstacles.
			if rules._blocked(ahead, 1.1):
				direction = direction.rotated(PI * 0.5)
		rules.set_input(id, direction * 0.82)
	if rules.chaser != my_id and rules.target == 0:
		var eligible := rules.runners()
		if not eligible.is_empty():
			rules.action(rules.chaser, "call", int(eligible[0]))
	if rules.pending_to != 0 and rules.pending_to != my_id:
		if _pending_bot != rules.pending_to:
			_pending_bot = rules.pending_to
			_bot_ack_clock = 0.0
		_bot_ack_clock += delta
		if _bot_ack_clock > 1.0:
			rules.action(_pending_bot, "ack")
			_pending_bot = 0
	else:
		_pending_bot = 0
	if rules.players.has(rules.target) and rules.target != my_id and rules.pending_to == 0:
		var target_pos: Vector2 = rules.players[rules.target].position
		if target_pos.distance_to(chase_pos) < 2.5 and randf() < delta * 0.9:
			for candidate in rules.runners():
				if candidate != rules.target and candidate != rules.previous_target:
					rules.action(rules.target, "pass", candidate)
					break

func _publish() -> void:
	state = rules.snapshot()
	state["code"] = room_code
	state["practice"] = practice
	state["transport"] = "websocket" if websocket else "enet"
	_snapshot_sequence += 1
	state["sequence"] = _snapshot_sequence
	updated.emit(state)
	if not practice:
		var encoded := var_to_bytes(state).compress(FileAccess.COMPRESSION_DEFLATE)
		var signature := str([state.phase, state.round, state.chaser, state.target, state.pending, state.winner, state.players.keys()])
		var critical := signature != _critical_signature
		_critical_signature = signature
		# Only admitted players receive room state, never unregistered connections.
		for id in rules.players:
			if id == 1 or id not in multiplayer.get_peers():
				continue
			if websocket and multiplayer.multiplayer_peer.get_peer(id).get_ready_state() != WebSocketPeer.STATE_OPEN:
				continue
			if websocket:
				_receive_ws_snapshot.rpc_id(id, encoded)
			elif critical:
				_receive_critical_snapshot.rpc_id(id, encoded)
			else:
				_receive_snapshot.rpc_id(id, encoded)

func _apply_action(id: int, kind: String, recipient: int) -> void:
	var error := rules.action(id, kind, recipient)
	if not error.is_empty():
		if id == my_id:
			notice.emit(error)
		else:
			_show_notice.rpc_id(id, error)
	_publish()

func _connected() -> void:
	my_id = multiplayer.get_unique_id()
	_register.rpc_id(1, desired_name, desired_color, room_code, PROTOCOL, desired_avatar)

func _failed() -> void:
	leave()
	notice.emit("Connection failed. Check the server URL/IP, room code and network connection.")

func _server_lost() -> void:
	leave()
	notice.emit("Host disconnected. Rejoin a new private room.")

func _peer_connected(id: int) -> void:
	if authority:
		_admission_deadlines[id] = Time.get_ticks_msec() + 10000

func _peer_disconnected(id: int) -> void:
	if authority and active:
		rules.remove_player(id)
		_admission_deadlines.erase(id)
		if dedicated:
			if rules.players.is_empty():
				rules = Rules.new()
			elif rules.host_id == id:
				rules.host_id = int(rules.players.keys()[0])
		_last_input.erase(id)
		_last_sequence.erase(id)
		_action_times.erase(id)
		_avatar_times.erase(id)
		# Publish after the multiplayer poll finishes removing closing peers.
		_publish.call_deferred()

@rpc("any_peer", "call_remote", "reliable", 0)
func _register(display_name: String, color: int, code: String, protocol: int, avatar: Dictionary = {}) -> void:
	if not authority or practice:
		return
	var id := multiplayer.get_remote_sender_id()
	if rules.players.has(id):
		return
	if protocol != PROTOCOL or code != room_code:
		_rejected.rpc_id(id, "Room code or game version does not match.")
		return
	var error := rules.add_player(id, display_name, color, avatar)
	if not error.is_empty():
		_rejected.rpc_id(id, error)
		return
	_admission_deadlines.erase(id)
	if dedicated and rules.players.size() == 1:
		rules.host_id = id
	_last_input[id] = Time.get_ticks_msec()
	_welcome.rpc_id(id)
	_publish()

@rpc("authority", "call_remote", "reliable", 0)
func _welcome() -> void:
	active = true
	authority = false
	notice.emit("Joined the playground. The host starts with 4 players.")

@rpc("authority", "call_remote", "reliable", 0)
func _rejected(message: String) -> void:
	leave()
	notice.emit(message)

@rpc("authority", "call_remote", "reliable", 0)
func _show_notice(message: String) -> void:
	notice.emit(message)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _receive_input(direction: Vector2, input_sequence: int) -> void:
	_apply_input(multiplayer.get_remote_sender_id(), direction, input_sequence)

@rpc("any_peer", "call_remote", "reliable", 0)
func _receive_ws_input(direction: Vector2, input_sequence: int) -> void:
	_apply_input(multiplayer.get_remote_sender_id(), direction, input_sequence)

func _apply_input(id: int, direction: Vector2, input_sequence: int) -> void:
	if not authority or practice or not direction.is_finite():
		return
	if not rules.players.has(id) or input_sequence <= int(_last_sequence.get(id, -1)):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_input.get(id, 0)) < 10:
		return
	_last_sequence[id] = input_sequence
	_last_input[id] = now
	rules.set_input(id, direction)

@rpc("any_peer", "call_remote", "reliable", 0)
func _receive_action(kind: String, recipient: int) -> void:
	if not authority or practice:
		return
	var id := multiplayer.get_remote_sender_id()
	if not rules.players.has(id):
		return
	var now := Time.get_ticks_msec()
	if now - int(_action_times.get(id, -1000)) < 100:
		return
	_action_times[id] = now
	_apply_action(id, kind, recipient)

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _receive_snapshot(encoded: PackedByteArray) -> void:
	_accept_snapshot(encoded)

@rpc("authority", "call_remote", "reliable", 0)
func _receive_critical_snapshot(encoded: PackedByteArray) -> void:
	_accept_snapshot(encoded)

@rpc("authority", "call_remote", "reliable", 0)
func _receive_ws_snapshot(encoded: PackedByteArray) -> void:
	_accept_snapshot(encoded)

func _accept_snapshot(encoded: PackedByteArray) -> void:
	if authority or encoded.size() > 32768:
		return
	var decoded := encoded.decompress_dynamic(65536, FileAccess.COMPRESSION_DEFLATE)
	var snapshot: Variant = bytes_to_var(decoded)
	if not snapshot is Dictionary or int(snapshot.get("sequence", -1)) <= _received_sequence:
		return
	_received_sequence = int(snapshot.sequence)
	state = snapshot
	updated.emit(state)

func _new_code() -> String:
	var alphabet := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var code := ""
	for i in range(6):
		code += alphabet[randi() % alphabet.length()]
	return code

func customize_avatar(profile: Dictionary, color: int) -> void:
	desired_avatar = Rules.Catalog.clean(profile)
	desired_color = clampi(color, 0, 7)
	if not active:
		return
	if authority and rules.players.has(my_id):
		rules.players[my_id].avatar = desired_avatar.duplicate()
		rules.players[my_id].color = desired_color
		_publish()
	else:
		_receive_avatar.rpc_id(1, desired_avatar, desired_color)

@rpc("any_peer", "call_remote", "reliable", 0)
func _receive_avatar(profile: Dictionary, color: int) -> void:
	if not authority or practice:
		return
	var id := multiplayer.get_remote_sender_id()
	if not rules.players.has(id):
		return
	var now := Time.get_ticks_msec()
	if now - int(_avatar_times.get(id, -1000)) < 100:
		return
	_avatar_times[id] = now
	rules.players[id].avatar = Rules.Catalog.clean(profile)
	rules.players[id].color = clampi(color, 0, 7)
	_publish()
