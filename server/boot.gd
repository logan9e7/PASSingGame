extends Node
func _ready() -> void:
	var port := int(OS.get_environment("GODOT_PORT"))
	if port == 0: port = 24568
	var error := Session.serve_room(OS.get_environment("ROOM_CODE"), port, "127.0.0.1")
	if error != OK:
		push_error("Dedicated server could not start: " + error_string(error))
		get_tree().quit(1)
	else:
		print("DEDICATED_READY")
