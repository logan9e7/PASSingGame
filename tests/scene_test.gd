extends SceneTree
const Avatar = preload("res://scripts/world/avatar.gd")
var checks := 0
var failures: Array[String] = []
func _initialize() -> void: call_deferred("run")
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)
func run() -> void:
	for i in range(10):
		var avatar := Avatar.new()
		root.add_child(avatar)
		avatar.update_player({"position": Vector2.ZERO, "y": 0, "vy": 0, "eliminated": false, "name": "Test", "avatar": {"character": i}}, {"chaser": 0, "target": 0, "phase": "lobby"}, 0)
		expect(avatar.character != null and avatar.animation != null, "Character %d loads skinned model/animation" % i)
		for clip in ["Idle", "Run", "Jump"]:
			expect(avatar.animation.has_animation(clip), "Character %d has %s clip" % [i, clip])
		var skeletons := avatar.character.find_children("*", "Skeleton3D", true, false)
		expect(skeletons.size() == 1 and skeletons[0].get_bone_count() == 13, "Character %d uses the shared 13-bone rig" % i)
		if not skeletons.is_empty():
			avatar.animation.play("Run")
			avatar.animation.advance(0.13)
			var thigh: int = skeletons[0].find_bone("ThighL")
			expect(skeletons[0].get_bone_pose_rotation(thigh).angle_to(Quaternion.IDENTITY) > 0.01, "Character %d run clip actually moves bones" % i)
			avatar.animation.seek(0.4, true)
			for specification in [["Spine", 0.15], ["ForearmL", 0.8], ["ThighL", 0.8]]:
				var bone_index: int = skeletons[0].find_bone(specification[0])
				expect(skeletons[0].get_bone_pose_rotation(bone_index).angle_to(Quaternion.IDENTITY) > float(specification[1]), "Character %d running pose: %s" % [i, specification[0]])
		avatar.queue_free()
	expect(Avatar.running_playback_rate(7.0) > 1.75, "Cadence matches full running speed")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var session := root.get_node("Session")
	session.desired_avatar = {"character": 8}
	main._practice("Sai", 0)
	expect(session.rules.players.size() == 6, "Practice includes five roster bots")
	expect(session.rules.players[1].avatar.character == 8, "Selected Sai replicated to player state")
	expect(main.hud.character_buttons.size() == 10, "Selection screen includes all ten")
	expect(not InputMap.has_action("slide") and not InputMap.has_action("duck"), "Removed movement not bound")
	main._change_view()
	main._process(0.05)
	expect(main.first_person and main.spring.spring_length < 0.1, "First-person camera enters eye position")
	expect(not main.avatars[1].model.visible, "First person hides own model")
	main._change_view()
	main._process(0.05)
	expect(not main.first_person and main.avatars[1].model.visible, "Third-person restores character")
	session.leave()
	main.queue_free()
	await process_frame
	await process_frame
	print("SCENE_RESULT " + JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
