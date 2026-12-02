class_name PlaygroundAvatar
extends CharacterBody3D

const RUN_STRIDE_METERS := 3.1
const Catalog = preload("res://scripts/core/avatar_catalog.gd")
# Explicit resources are included by Godot exports, including dynamically selected models.
const MODELS := [preload("res://assets/characters/arin.glb"), preload("res://assets/characters/tara.glb"), preload("res://assets/characters/kavi.glb"), preload("res://assets/characters/nila.glb"), preload("res://assets/characters/dev.glb"), preload("res://assets/characters/mira.glb"), preload("res://assets/characters/dhruv.glb"), preload("res://assets/characters/vamshi.glb"), preload("res://assets/characters/sai.glb"), preload("res://assets/characters/yash.glb")]
var player_id := 0
var desired := Vector3.ZERO
var initialized := false
var model: Node3D
var character: Node3D
var animation: AnimationPlayer
var name_label: Label3D
var role_label: Label3D
var ring: MeshInstance3D
var beacon: Sprite3D
var target_name: Label3D
var _targeted := false
var _playing := false
var _local := false
var _ring_eligible := false
var _character_index := -1
var _last := Vector3.ZERO
var _speed := 0.0
var _airborne := false
var _eliminated := false
var _first_person := false
var _clock := 0.0
var _clip := ""

func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	var shape := CapsuleShape3D.new()
	shape.radius = 0.36
	shape.height = 1.95
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.975
	add_child(collision)
	model = Node3D.new()
	add_child(model)
	name_label = _label(2.25, 30)
	role_label = _label(2.55, 23)
	var circle := TorusMesh.new()
	circle.inner_radius = 0.48
	circle.outer_radius = 0.51
	ring = MeshInstance3D.new()
	ring.mesh = circle
	ring.position.y = 0.055
	ring.material_override = _material(Color("e7ce7e"))
	add_child(ring)
	beacon = Sprite3D.new()
	beacon.texture = preload("res://assets/ui/active_target.svg")
	beacon.pixel_size = 0.007
	beacon.position.y = 3.05
	beacon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	beacon.no_depth_test = true
	beacon.render_priority = 1
	beacon.shaded = false
	add_child(beacon)
	target_name = _label(3.20, 30)
	target_name.no_depth_test = true
	target_name.render_priority = 2
	target_name.outline_size = 0

func update_player(data: Dictionary, state: Dictionary, local_id: int) -> void:
	var pos: Vector2 = data.position
	desired = Vector3(pos.x, float(data.get("y", 0)), pos.y)
	_airborne = absf(float(data.get("vy", 0))) > 0.1
	if not initialized:
		global_position = desired
		_last = desired
		initialized = true
	var index := int(Catalog.clean(data.get("avatar", {})).character)
	if index != _character_index:
		_choose_model(index)
	_eliminated = bool(data.eliminated)
	model.visible = not _eliminated and not _first_person
	name_label.text = String(data.name)
	var chasing: bool = state.chaser == player_id
	var targeted: bool = state.target == player_id
	var playing: bool = state.phase == "playing"
	role_label.text = "OUT" if _eliminated else "ACTIVE TARGET" if targeted and playing else "CHASER" if chasing and playing else ""
	_targeted = targeted
	_local = player_id == local_id
	_playing = playing
	target_name.text = String(data.name)
	role_label.modulate = Color.WHITE if targeted else Color("e9d884")
	role_label.position.y = 2.98 if targeted and playing else 2.55
	role_label.font_size = 22 if targeted and playing else 23
	role_label.no_depth_test = targeted and playing
	role_label.render_priority = 2 if targeted and playing else 0
	_update_marker_visibility()
	_ring_eligible = playing and not _eliminated and (targeted or chasing or player_id == local_id)
	ring.visible = _ring_eligible and not _first_person
	beacon.visible = playing and targeted and not _eliminated and not _first_person

func _choose_model(index: int) -> void:
	if character != null:
		character.hide()
		character.queue_free()
	_character_index = index
	character = MODELS[index].instantiate()
	model.add_child(character)
	# Imported glTF uses +Z as its visual forward after Blender's axis conversion.
	character.rotation.y = PI
	animation = _find_animation(character)
	_clip = ""
	if animation != null:
		for clip_name in animation.get_animation_list():
			animation.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR

func _find_animation(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation(child)
		if found != null:
			return found
	return null

func _process(delta: float) -> void:
	if not initialized:
		return
	var displacement := desired - global_position
	global_position = desired if displacement.length() > 5 else global_position.lerp(desired, 1.0 - exp(-delta * 18.0))
	var motion := global_position - _last
	var horizontal := Vector2(motion.x, motion.z)
	_speed = lerpf(_speed, horizontal.length() / maxf(delta, 0.001), minf(1, delta * 12))
	if horizontal.length_squared() > 0.00001:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-motion.x, -motion.z), minf(1, delta * 14))
	if animation != null:
		var next_clip := "Jump" if _airborne else "Run" if _speed > 0.2 else "Idle"
		if next_clip != _clip:
			for available in animation.get_animation_list():
				if available == next_clip or available.ends_with("/" + next_clip):
					animation.play(available, 0.12)
					_clip = next_clip
					break
		animation.speed_scale = running_playback_rate(_speed) if next_clip == "Run" else 1.0
		model.rotation.x = lerpf(model.rotation.x, 0.1 if next_clip == "Run" else 0.0, minf(1, delta * 12))
	_clock += delta
	beacon.position.y = 3.05
	_last = global_position

func set_first_person(enabled: bool) -> void:
	_first_person = enabled
	model.visible = not enabled and not _eliminated
	_update_marker_visibility()
	ring.visible = _ring_eligible and not enabled

func _update_marker_visibility() -> void:
	var active_target := _playing and _targeted and not _eliminated
	name_label.visible = not _first_person and not active_target and not _local
	role_label.visible = not _first_person and (not _local or active_target)
	target_name.visible = not _first_person and active_target
	beacon.visible = not _first_person and active_target

func _label(y: float, size: int) -> Label3D:
	var result := Label3D.new()
	result.position.y = y
	result.font_size = size
	result.pixel_size = 0.007
	result.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	result.outline_size = 5
	result.no_depth_test = false
	add_child(result)
	return result

func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat

static func running_playback_rate(speed: float) -> float:
	# The authored cycle is 0.8 seconds and covers a 3.1 m running stride.
	return clampf(speed * 0.8 / RUN_STRIDE_METERS, 0.85, 2.4)
