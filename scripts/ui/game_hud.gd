class_name GameHUD
extends CanvasLayer

signal practice_requested(display_name: String, color: int)
signal host_requested(display_name: String, color: int)
signal join_requested(display_name: String, color: int, address: String, code: String)
signal action_requested(kind: String, recipient: int)
signal leave_requested
signal menu_changed(open: bool)
signal view_requested

const Catalog = preload("res://scripts/core/avatar_catalog.gd")
const AvatarScene = preload("res://scripts/world/avatar.gd")
const INK := Color("2f2848")
const PURPLE := Color("655087")
const CREAM := Color("fff3dc")
var root: Control
var menu: PanelContainer
var modal: ColorRect
var modal_text: RichTextLabel
var name_input: LineEdit
var ip_input: LineEdit
var code_input: LineEdit
var role_picker: OptionButton
var error_label: Label
var role: Label
var instruction: Label
var timer: Label
var room_label: Label
var roster: Label
var chatter: Label
var acknowledgement: Button
var start_button: Button
var action_box: HFlowContainer
var toast: Label
var touch: TouchControls
var preview: PlaygroundAvatar
var character_buttons: Array[Button] = []
var resume_button: Button
var leave_button: Button
var _previous_phase := ""
var selected := 0
var toast_time := 0.0
var _last_state: Dictionary = {}
var _local_id := 1
var _action_key := ""
var _focus_return: Control
var hud_layer: Control

func _ready() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var theme := Theme.new()
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", INK)
	theme.set_color("font_color", "Button", INK)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("e0d4ec") if state == "hover" else Color("cab8dc") if state == "pressed" else CREAM
		style.set_corner_radius_all(16)
		style.set_content_margin_all(13)
		if state == "focus":
			style.border_color = PURPLE
			style.set_border_width_all(3)
		theme.set_stylebox(state, "Button", style)
	root.theme = theme
	_build_hud()
	_build_menu()
	_build_modal()
	touch = TouchControls.new()
	root.add_child(touch)
	_load_selection()
	show_menu(true)

func _build_hud() -> void:
	hud_layer = Control.new()
	hud_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_layer)
	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 24
	top.offset_right = -24
	top.offset_top = 20
	top.add_theme_constant_override("separation", 16)
	hud_layer.add_child(top)
	var badge := panel()
	top.add_child(badge)
	var identity := VBoxContainer.new()
	badge.add_child(identity)
	role = label("READY TO RUN", 20)
	identity.add_child(role)
	room_label = label("SHANTI COURT", 14)
	identity.add_child(room_label)
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(center)
	var banner := panel(PURPLE)
	center.add_child(banner)
	instruction = label("PASSING GAME", 25, CREAM)
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(instruction)
	timer = label("SURVIVAL 00:00", 16, CREAM)
	timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer.add_theme_color_override("font_shadow_color", Color("302944"))
	timer.add_theme_constant_override("shadow_offset_y", 2)
	center.add_child(timer)
	var options := VBoxContainer.new()
	top.add_child(options)
	options.add_child(button("Change view · V", func(): view_requested.emit()))
	options.add_child(button("Menu · Esc", func(): show_menu(true)))
	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.offset_left = -390
	bottom.offset_right = 390
	bottom.offset_top = -160
	bottom.offset_bottom = -42
	hud_layer.add_child(bottom)
	acknowledgement = button("YES · ACKNOWLEDGE PASS", func(): action_requested.emit("ack", 0))
	bottom.add_child(acknowledgement)
	acknowledgement.hide()
	action_box = HFlowContainer.new()
	action_box.alignment = FlowContainer.ALIGNMENT_CENTER
	action_box.add_theme_constant_override("h_separation", 7)
	bottom.add_child(action_box)
	start_button = button("Start chase", func(): action_requested.emit("start", 0))
	bottom.add_child(start_button)
	start_button.hide()
	var jump := button("JUMP", func(): action_requested.emit("jump", 0))
	jump.focus_mode = Control.FOCUS_NONE
	jump.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	jump.offset_left = -145
	jump.offset_top = -132
	jump.offset_right = -25
	jump.offset_bottom = -35
	hud_layer.add_child(jump)
	toast = label("", 17, CREAM)
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toast.offset_left = 280
	toast.offset_right = -190
	toast.offset_top = 135
	toast.offset_bottom = 210
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.add_theme_color_override("font_outline_color", INK)
	toast.add_theme_constant_override("outline_size", 5)
	hud_layer.add_child(toast)
	var hint := label("WASD / arrows · run     Space · jump     Right drag / swipe · look     V · change view", 14, CREAM)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -380
	hint.offset_right = 380
	hint.offset_top = -27
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_outline_color", INK)
	hint.add_theme_constant_override("outline_size", 4)
	hud_layer.add_child(hint)
	# Compatibility labels used by main when clearing a session; kept off the arena.
	roster = label("")
	root.add_child(roster)
	roster.hide()
	chatter = label("")
	root.add_child(chatter)
	chatter.hide()

func _build_menu() -> void:
	menu = panel(Color("fbedd7"))
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	menu.offset_left = -570
	menu.offset_right = 570
	menu.offset_top = -325
	menu.offset_bottom = 325
	root.add_child(menu)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	menu.add_child(row)
	var left_scroll := ScrollContainer.new()
	left_scroll.custom_minimum_size.x = 365
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(left_scroll)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	left_scroll.add_child(left)
	left.add_child(label("SHANTI COURT · v0.4.0", 16, PURPLE))
	left.add_child(label("PASSING\nGAME", 49, PURPLE))
	left.add_child(label("Call. Chase. Pass. Survive.", 20))
	left.add_child(label("YOUR PLAYGROUND NAME", 14))
	name_input = field("Your name", "Arin")
	left.add_child(name_input)
	role_picker = OptionButton.new()
	role_picker.add_item("Practice · start as chaser")
	role_picker.add_item("Practice · start as runner")
	left.add_child(role_picker)
	left.add_child(button("Play practice · you + 5 bots", _practice))
	if OS.has_feature("web"):
		var note := label("Browser edition · practice with bots.\nOnline rooms are not connected yet.", 15)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(note)
	else:
		left.add_child(button("Create private LAN room", _host))
		ip_input = field("Host IP", "127.0.0.1")
		left.add_child(ip_input)
		code_input = field("6-character room code", "")
		code_input.max_length = 6
		left.add_child(code_input)
		left.add_child(button("Join private room", _join))
	error_label = label("", 15, Color("9e433d"))
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(error_label)
	var links := HBoxContainer.new()
	links.add_child(button("How to play", _rules))
	links.add_child(button("Records", _records))
	left.add_child(links)
	resume_button = button("Back to chase", func(): show_menu(false))
	left.add_child(resume_button)
	leave_button = button("Leave playground", func(): leave_requested.emit())
	left.add_child(leave_button)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	row.add_child(right)
	right.add_child(label("PICK YOUR PLAYGROUND PERSONA", 21, PURPLE))
	var container := SubViewportContainer.new()
	container.stretch = true
	container.custom_minimum_size = Vector2(630, 300)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(container)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(630, 300)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	container.add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -30, 0)
	light.light_energy = 0.8
	world.add_child(light)
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("eee5d8")
	settings.ambient_light_energy = 0.7
	environment.environment = settings
	world.add_child(environment)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.45
	world.add_child(camera)
	camera.position = Vector3(2.1, 1.6, -4)
	camera.look_at(Vector3(0, 1.04, 0))
	camera.current = true
	preview = AvatarScene.new()
	preview.player_id = 1
	world.add_child(preview)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	right.add_child(grid)
	for i in range(10):
		var index := i
		var pick := button(Catalog.NAMES[i], func(): _select(index))
		pick.custom_minimum_size = Vector2(110, 53)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(pick)
		character_buttons.append(pick)
	var caption := label("Ten friends. Same speed. One jump.\nShanti Court · Indian neighborhood playground", 16)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(caption)

func _build_modal() -> void:
	modal = ColorRect.new()
	modal.color = Color(0.07, 0.04, 0.11, 0.65)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(modal)
	modal.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			close_modal())
	var card := panel()
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.offset_left = -350
	card.offset_right = 350
	card.offset_top = -270
	card.offset_bottom = 270
	modal.add_child(card)
	var box := VBoxContainer.new()
	card.add_child(box)
	modal_text = RichTextLabel.new()
	modal_text.bbcode_enabled = true
	modal_text.add_theme_color_override("default_color", INK)
	modal_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(modal_text)
	box.add_child(button("Close", close_modal))
	modal.hide()

func _select(index: int) -> void:
	selected = index
	if name_input.text.is_empty() or name_input.text in Catalog.NAMES:
		name_input.text = Catalog.NAMES[index]
	Session.customize_avatar({"character": index}, index % 8)
	for i in range(character_buttons.size()):
		character_buttons[i].text = ("• " if i == index else "") + Catalog.NAMES[i]
	preview.update_player({"position": Vector2.ZERO, "y": 0.0, "vy": 0.0, "eliminated": false, "name": "", "avatar": {"character": index}}, {"phase": "lobby", "chaser": 0, "target": 0}, 0)
	preview.name_label.hide()
	preview.role_label.hide()
	var config := ConfigFile.new()
	config.set_value("avatar", "character", index)
	config.set_value("avatar", "name", name_input.text.strip_edges())
	if config.save("user://avatar.cfg") != OK:
		error_label.text = "Selection works now; this device could not save it."

func _load_selection() -> void:
	var config := ConfigFile.new()
	if config.load("user://avatar.cfg") == OK:
		selected = clampi(int(config.get_value("avatar", "character", 0)), 0, 9)
		name_input.text = String(config.get_value("avatar", "name", Catalog.NAMES[selected]))
	_select(selected)

func update_state(state: Dictionary, local_id: int) -> void:
	_last_state = state
	_local_id = local_id
	var mine: Dictionary = state.players.get(local_id, {})
	var playing: bool = state.phase == "playing"
	room_label.text = "SHANTI COURT · ROUND %02d" % state.round
	timer.text = "CHASE " + time_string(float(state.time)) if state.chaser == local_id else "SURVIVAL " + time_string(float(mine.get("streak", 0)))
	role.text = "YOU ARE THE CHASER" if state.chaser == local_id else "YOU ARE THE TARGET" if state.target == local_id else "YOU ARE A RUNNER"
	if mine.get("eliminated", false):
		role.text = "OUT THIS ROUND"
	if not playing:
		role.text = "ROUND COMPLETE" if state.phase == "ended" else "GATHER THE GANG"
		instruction.text = player_name(int(state.winner)) + " MADE THE CATCH" if state.winner != 0 else "READY TO RUN?"
		if state.phase == "ended" and _previous_phase != "ended":
			show_notice("Next chaser: " + player_name(int(state.next_chaser)) if state.next_chaser != 0 else "Round stopped without a catch. Play again.")
	elif state.target == 0:
		instruction.text = "CALL A RUNNER TO BEGIN"
	else:
		instruction.text = "CHASING " + player_name(int(state.target)).to_upper()
	if playing and state.pending != 0:
		toast.text = "PASS to %s? Awaiting acknowledgement. %s stays the target." % [player_name(int(state.pending)), player_name(int(state.target))]
		toast_time = 0.3
	_previous_phase = String(state.phase)
	start_button.visible = not playing and local_id == state.host
	start_button.disabled = state.players.size() < 4
	start_button.text = "Play next round" if state.phase == "ended" else "Start chase · %d/4 ready" % mini(4, state.players.size())
	acknowledgement.visible = playing and state.pending == local_id
	var choices: Array = []
	var can_call: bool = playing and state.chaser == local_id and state.target == 0
	var can_pass: bool = playing and state.target == local_id and not mine.get("eliminated", false)
	if can_call or can_pass:
		for id in state.players:
			if id != state.chaser and id != local_id and not state.players[id].eliminated and not (can_pass and id == state.previous):
				choices.append(id)
	var key := str(choices) + str(can_call)
	if key != _action_key:
		_action_key = key
		for child in action_box.get_children():
			child.hide()
			child.queue_free()
		for id in choices:
			var recipient: int = id
			var kind := "call" if can_call else "pass"
			var pick := button(("Call " if can_call else "PASS ") + player_name(id), func(): action_requested.emit(kind, recipient))
			pick.focus_mode = Control.FOCUS_NONE
			action_box.add_child(pick)

func show_menu(open: bool) -> void:
	if not open and not Session.active:
		return
	menu.visible = open
	resume_button.disabled = not Session.active
	leave_button.disabled = not Session.active
	hud_layer.visible = not open
	if touch != null:
		touch.enabled = not open and not modal.visible
		touch.reset()
	menu_changed.emit(open)

func show_notice(message: String) -> void:
	toast.text = message
	toast_time = 4.0
	if menu.visible:
		error_label.text = message

func _process(delta: float) -> void:
	toast_time -= delta
	if toast_time <= 0:
		toast.text = ""

func _valid_name() -> bool:
	if name_input.text.strip_edges().is_empty():
		error_label.text = "Enter your playground name."
		name_input.grab_focus()
		return false
	_select(selected)
	error_label.text = ""
	return true

func _practice() -> void:
	if _valid_name():
		Session.practice_as_runner = role_picker.selected == 1
		practice_requested.emit(name_input.text.strip_edges(), selected % 8)

func _host() -> void:
	if _valid_name():
		host_requested.emit(name_input.text.strip_edges(), selected % 8)

func _join() -> void:
	if not _valid_name(): return
	if ip_input.text.strip_edges().is_empty():
		error_label.text = "Enter the host IP."
		ip_input.grab_focus()
		return
	if code_input.text.strip_edges().length() != 6:
		error_label.text = "Enter the 6-character room code."
		code_input.grab_focus()
		return
	join_requested.emit(name_input.text.strip_edges(), selected % 8, ip_input.text, code_input.text)

func _open_modal(text: String) -> void:
	_focus_return = get_viewport().gui_get_focus_owner()
	modal_text.text = text
	modal.show()
	touch.enabled = false
	menu_changed.emit(true)

func close_modal() -> void:
	modal.hide()
	touch.enabled = not menu.visible
	menu_changed.emit(menu.visible)
	if is_instance_valid(_focus_return):
		_focus_return.grab_focus()

func _rules() -> void:
	_open_modal("[font_size=28]THE WAY WE PLAYED.[/font_size]\n\nFour or more players. One chaser. One active target.\n\nThe chaser calls a runner. Only touching that target counts. The target can PASS to another runner. The recipient must acknowledge; until then the old target stays active. A catch before acknowledgement wins.\n\nUnlimited passing, but no immediate pass back. Crossing the yellow line eliminates you this round. There are no safe zones. The caught player becomes the next chaser.\n\nRun and use one jump. Every character has the same movement and collision size.\n\nWASD/arrows: run. Space: jump. Right drag/swipe: look. V or Change view: switch first/third person. Touch: left joystick and Jump.\n\nThe browser edition is practice with bots. Native builds also support private LAN rooms. Buttons represent calls and verbal acknowledgement; microphone input is not connected.")

func _records() -> void:
	var text := "[font_size=28]SURVIVAL RECORDS[/font_size]\n\n"
	if _last_state.is_empty():
		text += "Your survival story starts with your first chase."
	else:
		for p in _last_state.players.values():
			text += "%s  ·  Best %s  ·  Total %s\n" % [String(p.name).replace("[", "("), time_string(p.best), time_string(p.total)]
		text += "\nCurrent session only."
	_open_modal(text)

func player_name(id: int) -> String:
	return String(_last_state.get("players", {}).get(id, {}).get("name", "—"))

static func time_string(seconds: float) -> String:
	return "%02d:%02d" % [int(seconds)/60, int(seconds)%60]

func label(text: String, size: int = 18, color: Color = INK) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result

func button(text: String, callback: Callable) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size.y = 46
	result.pressed.connect(callback)
	return result

func field(placeholder: String, value: String) -> LineEdit:
	var result := LineEdit.new()
	result.placeholder_text = placeholder
	result.text = value
	result.max_length = 16
	result.custom_minimum_size.y = 44
	return result

func panel(color: Color = CREAM) -> PanelContainer:
	var result := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(20)
	style.set_content_margin_all(15)
	result.add_theme_stylebox_override("panel", style)
	return result
