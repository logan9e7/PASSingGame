# Render a deterministic scene in a real Compatibility renderer for review.
extends SceneTree
func _initialize() -> void: call_deferred("capture")
func capture() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._practice("Vamshi", 0)
	var session := root.get_node("Session")
	session.set_physics_process(false)
	session.rules.players[1].position = Vector2(1, 6)
	session.rules.players[2].position = Vector2(1, 0)
	session.rules.action(1, "call", 2)
	session._publish()
	main.yaw = 0.0
	for i in range(20): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://artifacts/courtyard-hud.png")
	main.hud.action_button.hide()
	# Capture the chaser's picker before initial call as a second layout state.
	session.rules.target = 0
	session._publish()
	main.hud.action_button.pressed.emit()
	for i in range(3): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://artifacts/courtyard-actions.png")
	main.queue_free()
	session.leave(false)
	await process_frame
	quit()
