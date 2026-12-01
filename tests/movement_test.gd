extends SceneTree
const Rules = preload("res://scripts/core/round_rules.gd")
var checks := 0
var failures: Array[String] = []
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)
func fixture() -> RoundRules:
	var r := Rules.new()
	for id in range(1, 5): r.add_player(id, str(id))
	r.action(1, "start")
	r.players[2].position = Vector2(0, 3)
	return r
func advance(r: RoundRules, seconds: float) -> void:
	for i in range(int(ceil(seconds / 0.01))): r.simulate(0.01)
func _initialize() -> void:
	var r := fixture()
	r.set_input(2, Vector2.RIGHT)
	advance(r, 0.25)
	expect(is_equal_approx(r.players[2].position.x, 1.75), "Running moves at 7 m/s")
	r = fixture()
	expect(not r.action(2, "slide").is_empty(), "Authority rejects removed slide action")
	expect(not r.action(2, "duck").is_empty(), "Authority rejects removed duck action")
	expect(not r.action(2, "high_jump").is_empty(), "Authority rejects removed high jump")
	expect(r.action(2, "jump").is_empty(), "Only ordinary jump accepted")
	advance(r, 0.1)
	expect(not r.action(2, "jump").is_empty(), "No double jumping")
	advance(r, 1.0)
	expect(is_zero_approx(r.players[2].y), "Jump lands on ground")
	r = fixture()
	r.players[2].position = Vector2(-11, 1)
	r.players[2].y = 1.1
	r.players[2].vy = -1
	advance(r, 0.7)
	expect(is_equal_approx(r.players[2].y, 0.35), "Land on low platform")
	r.set_input(2, Vector2.RIGHT)
	advance(r, 0.8)
	expect(is_zero_approx(r.players[2].y), "Walking off platform falls")
	for o in Rules.OBSTACLES:
		expect(o.bottom == 0 and o.top <= 0.9, "Every obstacle suits a single jump; no overhead gate")
	r = fixture()
	r.players[2].position = Vector2(0, -8)
	r.set_input(2, Vector2.UP)
	r.action(2, "jump")
	advance(r, 1.1)
	expect(r.players[2].position.y < -11, "Ordinary jump traverses low courtyard wall")
	r = fixture()
	r.action(1, "call", 2)
	r.players[1].position = r.players[2].position
	r.players[2].y = 2.8
	r._check_catch()
	expect(r.phase == "playing", "Separated body volumes do not touch")
	r.players[2].y = 0
	r._check_catch()
	expect(r.phase == "ended", "Landing in chaser reach catches target")
	r = fixture()
	r.players[2].position = Vector2(17.1, 0)
	r.players[2].y = 1
	advance(r, 0.02)
	expect(r.players[2].eliminated, "Airborne boundary crossing still eliminates")
	expect(Rules.Catalog.NAMES.size() == 10 and Rules.Catalog.NAMES[8] == "Sai", "Approved ten-character roster")
	expect(Rules.Catalog.clean({"character": 99}).character == 9, "Roster index clamped by authority")
	expect(Rules.Catalog.clean({"character": NAN}).character == 0, "Invalid avatar input sanitized")
	r = Rules.new()
	for id in range(1, 11): expect(r.add_player(id, str(id), 0, {"character": id-1}).is_empty(), "Ten-player admission")
	expect(not r.add_player(11, "Overflow").is_empty(), "Room capped at ten")
	expect(r.action(1, "start").is_empty(), "Ten-player room can start")
	print("MOVEMENT_RESULT " + JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
