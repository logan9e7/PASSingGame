extends SceneTree
var session: Node
var role := "server"
var player_name := "Host"
var report_path := "/tmp/passing-ws.json"
var port := 24682
var endpoint := ""
var test_code := "TEST42"
var elapsed := 0.0
var stage := 0
var acted := false
var passed := false
var acknowledged := false
var saw_jump := false
var round_two := false
var delay := 0.0
var action_wait := 0.0
var original_host := 0
var owner_transferred := false
var expected_chaser := 0
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="): role = arg.get_slice("=", 1)
		if arg.begins_with("--name="): player_name = arg.get_slice("=", 1)
		if arg.begins_with("--report="): report_path = arg.get_slice("=", 1)
		if arg.begins_with("--port="): port = int(arg.get_slice("=", 1))
		if arg.begins_with("--endpoint="): endpoint = arg.trim_prefix("--endpoint=")
		if arg.begins_with("--code="): test_code = arg.trim_prefix("--code=")
	call_deferred("begin")
func begin() -> void:
	session = root.get_node("Session")
	if role == "server":
		session.updated.connect(func(state):
			if round_two and state.players.size() == 3 and state.host != original_host:
				owner_transferred = true)
		if session.serve_room("TEST42", port) != OK:
			finish(false, "WebSocket bind failed")
	else:
		if role == "intruder":
			session.notice.connect(func(message):
				if "does not match" in message:
					finish(session.state.is_empty() and not session.active, "Wrong code rejected without receiving room state"))
		session.join_room(player_name, 1, endpoint if not endpoint.is_empty() else "ws://127.0.0.1:%d" % port, "WRONG1" if role == "intruder" else test_code)
func _process(delta: float) -> bool:
	elapsed += delta
	action_wait -= delta
	if elapsed > 25:
		finish(false, "Timeout stage=%d jump=%s round2=%s state=%s" % [stage, saw_jump, round_two, str(session.state)])
		return false
	if session == null or not session.active or session.state.is_empty(): return false
	var state: Dictionary = session.state
	if role == "intruder":
		finish(false, "Unregistered connection received a snapshot")
		return false
	if role == "server":
		if owner_transferred:
			finish(true, "Dedicated authority validated four clients and owner transfer")
			return false
		if state.players.has(1):
			finish(false, "Dedicated authority consumed a player slot")
		elif state.players.size() == 4:
			original_host = state.host
			if state.round == 2: round_two = true
		elif round_two and state.players.size() == 3 and state.host != original_host:
			delay += delta
			if delay > 1:
				finish(true, "Dedicated authority validated four clients and owner transfer")
		return false
	if round_two and player_name == "Host":
		delay += delta
		if delay > 0.5:
			session.leave(false)
			finish(saw_jump, "Room owner observed jump/PASS/catch/round 2 then left")
		return false
	if round_two and state.players.size() == 3 and state.host != original_host:
		finish(saw_jump and state.transport == "websocket", "Client observed jump/PASS/catch/round 2 and owner transfer")
		return false
	if original_host == 0: original_host = state.host
	if state.players.size() == 4 and state.phase == "lobby" and session.my_id == state.host and action_wait <= 0:
		session.act("start")
		action_wait = 0.2
	if state.phase == "playing" and state.round == 1:
		var runners: Array = state.players.keys().filter(func(id): return id != state.chaser)
		runners.sort()
		var initial: int = runners[0]
		var recipient: int = runners[1]
		expected_chaser = recipient
		if session.my_id == state.chaser and state.target == 0 and action_wait <= 0:
			session.act("call", initial)
			acted = true
			action_wait = 0.2
		elif session.my_id == initial and state.target == initial and state.pending == 0 and action_wait <= 0:
			session.act("pass", recipient)
			passed = true
			action_wait = 0.2
		elif session.my_id == recipient and state.pending == recipient and action_wait <= 0:
			session.act("ack")
			acknowledged = true
			action_wait = 0.2
		if state.target == recipient:
			if state.players[recipient].y > 0.05: saw_jump = true
			if session.my_id == recipient and not saw_jump and action_wait <= 0:
				session.act("jump")
				stage = 1
				action_wait = 0.2
			if session.my_id == state.chaser and saw_jump and state.players[recipient].y < 0.01:
				session.input_direction = (state.players[recipient].position - state.players[state.chaser].position).normalized()
	if state.phase == "ended" and state.round == 1 and session.my_id == state.host and action_wait <= 0:
		session.input_direction = Vector2.ZERO
		session.act("start")
		action_wait = 0.2
	if state.round == 2:
		round_two = state.chaser == expected_chaser
	return false
func finish(success: bool, message: String) -> void:
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed": success, "name": player_name, "message": message}))
	print("WEBSOCKET_RESULT ", success, " ", message)
	quit(0 if success else 1)
