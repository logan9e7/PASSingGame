extends Node3D

const Arena = preload("res://scripts/world/arena.gd")
const Avatar = preload("res://scripts/world/avatar.gd")
const HUD = preload("res://scripts/ui/game_hud.gd")
var avatars: Dictionary = {}
var hud: GameHUD
var rig: Node3D
var pitch_pivot: Node3D
var spring: SpringArm3D
var camera: Camera3D
var yaw := 0.0
var pitch := -0.37
var menu_open := true
var first_person := false
var fp_arms: Node3D
var _arm_character := -1
var orbit_time := 0.0
var _awaiting_join := false
var _last_target := 0
var _last_phase := "lobby"
var sound: AudioStreamPlayer

func _ready() -> void:
	if OS.get_cmdline_user_args().has("--server"):
		set_process(false)
		set_process_input(false)
		set_process_unhandled_input(false)
		var port := int(OS.get_environment("PORT")) if OS.has_environment("PORT") else 24568
		var code := OS.get_environment("ROOM_CODE")
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--port="): port = int(arg.get_slice("=", 1))
			if arg.begins_with("--code="): code = arg.get_slice("=", 1)
		var error := Session.serve_room(code, port)
		if error != OK:
			push_error("Dedicated room failed: " + error_string(error) + ". Set a six-character ROOM_CODE.")
			get_tree().quit(1)
		else:
			print("DEDICATED_READY port=", port)
		return
	print("PASSING_GAME_BUILD ", ProjectSettings.get_setting("application/config/version", "dev"))
	_install_inputs()
	add_child(Arena.new())
	rig = Node3D.new()
	add_child(rig)
	pitch_pivot = Node3D.new()
	rig.add_child(pitch_pivot)
	spring = SpringArm3D.new()
	spring.spring_length = 6.8
	spring.margin = 0.3
	spring.collision_mask = 1
	pitch_pivot.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 72
	camera.far = 120
	spring.add_child(camera)
	camera.current = true
	hud = HUD.new()
	add_child(hud)
	hud.practice_requested.connect(_practice)
	hud.host_requested.connect(_host)
	hud.join_requested.connect(_join)
	hud.action_requested.connect(Session.act)
	hud.leave_requested.connect(Session.leave)
	hud.menu_changed.connect(_menu_changed)
	hud.touch.look_drag.connect(_look)
	hud.view_requested.connect(_change_view)
	_build_first_person_arms()
	Session.updated.connect(_sync)
	Session.notice.connect(hud.show_notice)
	Session.session_closed.connect(_closed)
	sound = AudioStreamPlayer.new()
	sound.volume_db = -20
	add_child(sound)
	var args := OS.get_cmdline_user_args()
	if args.has("--practice"):
		_practice("Player", 0)

func _process(delta: float) -> void:
	if Session.active and avatars.has(Session.my_id):
		var actor: PlaygroundAvatar = avatars[Session.my_id]
		var focus := actor.global_position + Vector3(0, 1.68 if first_person else 1.3, 0)
		if rig.global_position.distance_to(focus) > 8:
			rig.global_position = focus
		else:
			rig.global_position = rig.global_position.lerp(focus, 1.0 - exp(-delta * 10))
		rig.rotation.y = yaw
		pitch_pivot.rotation.x = pitch
		spring.spring_length = 0.02 if first_person else 5.0
		camera.fov = 80 if first_person else 70
		actor.set_first_person(first_person)
	else:
		orbit_time += delta * 0.025
		rig.position = Vector3(sin(orbit_time) * 4, 1.2, cos(orbit_time) * 2)
		rig.rotation.y = orbit_time
		pitch_pivot.rotation.x = -0.48
		spring.spring_length = 28
	var direction := Vector2.ZERO
	if Session.active and not menu_open:
		direction = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if hud.touch.direction.length_squared() > 0.01:
			direction = hud.touch.direction
	Session.input_direction = direction.rotated(-yaw)
	fp_arms.visible = first_person and Session.active and not menu_open
	if fp_arms.visible:
		var index: int = Session.state.get("players", {}).get(Session.my_id, {}).get("avatar", {}).get("character", 0)
		_update_arm_materials(index)
		fp_arms.position.y = sin(Time.get_ticks_msec() * 0.012) * direction.length() * 0.018

func _input(event: InputEvent) -> void:
	if Session.active and not menu_open and event is InputEventKey and not event.echo:
		if event.is_action_pressed("jump"):
			Session.act("jump")
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		if hud.modal.visible:
			hud.close_modal()
		else:
			hud.show_menu(not hud.menu.visible)
		get_viewport().set_input_as_handled()
	if event.is_action_pressed("change_view") and not menu_open:
		_change_view()
		get_viewport().set_input_as_handled()
	if event.is_action_pressed("capture_mouse") and not menu_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion and not menu_open:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_look(event.relative)

func _look(relative: Vector2) -> void:
	if menu_open:
		return
	yaw -= relative.x * 0.004
	pitch = clampf(pitch - relative.y * 0.003, -0.8, 0.65 if first_person else -0.08)

func _menu_changed(open: bool) -> void:
	menu_open = open
	Session.input_direction = Vector2.ZERO
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _practice(display_name: String, color: int) -> void:
	Session.start_practice(display_name, color)
	hud.show_menu(false)

func _host(display_name: String, color: int) -> void:
	if Session.host_room(display_name, color) == OK:
		hud.show_menu(false)

func _join(display_name: String, color: int, address: String, code: String) -> void:
	_awaiting_join = Session.join_room(display_name, color, address, code) == OK

func _sync(state: Dictionary) -> void:
	var players: Dictionary = state.players
	for id in avatars.keys():
		if not players.has(id):
			avatars[id].queue_free()
			avatars.erase(id)
	for id in players:
		if not avatars.has(id):
			var actor := Avatar.new()
			actor.player_id = int(id)
			add_child(actor)
			avatars[id] = actor
		avatars[id].update_player(players[id], state, Session.my_id)
	hud.update_state(state, Session.my_id)
	if _awaiting_join and Session.active and not Session.authority:
		_awaiting_join = false
		hud.show_menu(false)
	if int(state.target) == Session.my_id and _last_target != Session.my_id:
		_beep(640)
	if state.phase == "ended" and _last_phase == "playing":
		_beep(260)
	_last_target = int(state.target)
	_last_phase = state.phase

func _closed() -> void:
	_awaiting_join = false
	for actor in avatars.values():
		actor.queue_free()
	avatars.clear()
	first_person = false
	hud.show_menu(true)
	hud._action_key = ""
	hud.action_panel.hide()
	hud.action_button.hide()
	hud.role.text = "READY TO RUN"
	hud.instruction.text = ""
	hud.roster.text = ""
	hud.chatter.text = ""
	hud.room_label.text = "THE ORIGINAL CHILDHOOD CHASE"
	hud.start_button.hide()
	hud.acknowledgement.hide()
	for child in hud.action_box.get_children():
		hud.action_box.remove_child(child)
		child.queue_free()

func _beep(frequency: float) -> void:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	var bytes := PackedByteArray()
	var samples := 3300
	bytes.resize(samples * 2)
	for i in range(samples):
		var sample := sin(float(i) * frequency * TAU / 22050.0) * 12000.0 * (1.0 - float(i) / samples)
		bytes.encode_s16(i * 2, int(sample))
	wave.data = bytes
	sound.stream = wave
	sound.play()

func _install_inputs() -> void:
	var bindings := {"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN], "menu": [KEY_ESCAPE], "capture_mouse": [KEY_TAB], "jump": [KEY_SPACE], "change_view": [KEY_V]}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)

func _change_view() -> void:
	if not Session.active:
		return
	first_person = not first_person
	pitch = -0.05 if first_person else -0.28
	if avatars.has(Session.my_id):
		avatars[Session.my_id].set_first_person(first_person)

func _build_first_person_arms() -> void:
	fp_arms = Node3D.new()
	camera.add_child(fp_arms)
	for sign_value in [-1, 1]:
		var sleeve := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.075
		capsule.height = 0.36
		sleeve.mesh = capsule
		sleeve.position = Vector3(sign_value * 0.34, -0.39, -0.56)
		sleeve.rotation_degrees.x = -48
		sleeve.material_override = StandardMaterial3D.new()
		sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fp_arms.add_child(sleeve)
		var hand := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.07
		sphere.height = 0.15
		hand.mesh = sphere
		hand.position = Vector3(sign_value * 0.34, -0.28, -0.67)
		hand.material_override = StandardMaterial3D.new()
		hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fp_arms.add_child(hand)
	fp_arms.hide()

func _update_arm_materials(index: int) -> void:
	if index == _arm_character:
		return
	_arm_character = index
	var skins := [Color("b97b50"), Color("795038"), Color("c39168"), Color("ac764f"), Color("8d5b3f"), Color("c68d61"), Color("ad7851"), Color("b27e56"), Color("855739"), Color("c18c60")]
	for i in range(fp_arms.get_child_count()):
		var part: MeshInstance3D = fp_arms.get_child(i)
		part.material_override.albedo_color = skins[index] if i % 2 else Avatar.Catalog.COLORS[index]
