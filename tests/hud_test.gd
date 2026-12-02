extends SceneTree
const Rules = preload("res://scripts/core/round_rules.gd")
const Avatar = preload("res://scripts/world/avatar.gd")
var checks := 0
var failures: Array[String] = []
var sent: Array = []
func _initialize() -> void: call_deferred("run")
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)
func run() -> void:
	root.size = Vector2i(1280, 720)
	var hud = load("res://scripts/ui/game_hud.gd").new()
	root.add_child(hud)
	var session := root.get_node("Session")
	session.set_physics_process(false)
	session.active = true
	var rules := Rules.new()
	for id in range(1, 11):
		rules.add_player(id, "LongRunnerName%02d" % id)
	rules.action(1, "start")
	hud.show_menu(false)
	hud.action_requested.connect(func(kind, recipient): sent = [kind, recipient])
	hud.update_state(rules.snapshot(), 1)
	await process_frame
	expect(hud.ip_input.max_length >= 256, "Server field accepts full WebSocket URLs")
	expect(hud.role.text == "CHASER", "Compact role badge")
	expect(hud.action_button.visible and hud.action_button.text == "Call", "Chaser can call before selection")
	expect(hud.action_box.get_child_count() == 9, "Ten-player chooser includes all eligible runners")
	expect(not hud.action_panel.visible, "Chooser starts collapsed")
	hud.action_button.pressed.emit()
	await process_frame
	await process_frame
	expect(hud.action_panel.visible, "Call opens recipient chooser")
	expect(hud.action_panel.get_global_rect().end.y < hud.jump_button.get_global_rect().position.y, "Nine recipients stay above jump")
	expect(hud.action_panel.get_global_rect().position.y > 140, "Nine recipients stay below header")
	expect(hud.instruction.get_parent().get_global_rect().get_center().x == root.size.x / 2.0, "Target pill stays centered")
	hud.action_box.get_child(2).pressed.emit()
	expect(sent == ["call", 4], "Recipient button sends its own ID")
	expect(not hud.action_panel.visible, "Selection closes chooser")
	rules.action(1, "call", 2)
	hud.update_state(rules.snapshot(), 1)
	expect(not hud.action_button.visible and not hud.acknowledgement.visible, "Chaser has no call/pass after initial target")
	hud.update_state(rules.snapshot(), 2)
	expect(hud.action_button.text == "PASS" and hud.action_button.visible, "Only active target gets PASS")
	rules.action(2, "pass", 3)
	hud.update_state(rules.snapshot(), 3)
	expect(hud.acknowledgement.visible and not hud.action_button.visible, "Only pending recipient gets acknowledgement")
	hud.acknowledgement.pressed.emit()
	expect(sent == ["ack", 0], "Acknowledgement wired to rule action")
	expect(rules.target == 2, "Pending request keeps current target active")
	rules.action(3, "ack")
	hud.update_state(rules.snapshot(), 3)
	expect(hud.action_box.get_child_count() == 7, "Previous target excluded after acknowledgement")
	hud.action_button.pressed.emit()
	hud.update_state(rules.snapshot(), 3)
	expect(hud.action_panel.visible, "Repeated state snapshots preserve open chooser")
	hud.update_state(rules.snapshot(), 4)
	expect(not hud.action_button.visible and not hud.action_panel.visible, "Runner loses stale target controls")
	rules.players[4].eliminated = true
	hud.update_state(rules.snapshot(), 4)
	expect(not hud.jump_button.visible and not hud.acknowledgement.visible, "Eliminated players have no actions")
	hud.update_state(rules.snapshot(), 3)
	hud.show_menu(true)
	expect(not hud.touch.enabled and not hud.hud_layer.visible, "Menu suspends input and HUD")
	expect(hud.timer.get_parent() != hud.hud_layer and hud.room_label.get_parent() != hud.hud_layer, "Timer and room details live in pause drawer")
	hud._rules()
	hud.close_modal()
	expect(hud.menu.visible and not hud.touch.enabled, "Closing help returns to pause without movement")
	hud.show_menu(false)
	hud.touch.direction = Vector2.ONE
	hud.show_menu(true)
	expect(hud.touch.direction == Vector2.ZERO, "Pause clears held joystick")
	hud.show_menu(false)
	var touch := InputEventScreenTouch.new()
	touch.index = 7
	touch.pressed = true
	touch.position = Vector2(110, hud.touch.get_viewport_rect().size.y - 115)
	hud.touch._unhandled_input(touch)
	expect(hud.touch.stick_id == 7, "Joystick acquires touch")
	touch.pressed = false
	touch.position = Vector2(root.size.x - 70, root.size.y - 80)
	hud.touch._input(touch)
	expect(hud.touch.stick_id == -1, "Joystick release over GUI cannot leave movement held")
	var avatar := Avatar.new()
	avatar.player_id = 3
	root.add_child(avatar)
	avatar.update_player(rules.players[3], rules.snapshot(), 1)
	expect(avatar.beacon.visible and avatar.target_name.visible, "Active target gets badge and name")
	expect(avatar.beacon.no_depth_test and avatar.target_name.no_depth_test and avatar.role_label.no_depth_test, "All target marker layers remain readable through props")
	avatar.set_first_person(true)
	expect(not avatar.beacon.visible and not avatar.target_name.visible, "First person hides own target badge")
	avatar.set_first_person(false)
	expect(avatar.beacon.visible and avatar.target_name.visible and avatar.ring.visible, "Follow view restores target badge and ring")
	rules.phase = "ended"
	avatar.update_player(rules.players[3], rules.snapshot(), 1)
	expect(not avatar.beacon.visible and not avatar.target_name.visible, "Round end clears marker")
	hud.update_state(rules.snapshot(), 3)
	expect(not hud.action_button.visible and not hud.acknowledgement.visible and not hud.jump_button.visible, "Round end clears gameplay controls")
	session.active = false
	hud.queue_free()
	avatar.queue_free()
	await process_frame
	print("HUD_RESULT " + JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
