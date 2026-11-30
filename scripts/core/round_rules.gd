class_name RoundRules
extends RefCounted

# Pure server simulation. No scene tree, network, wall clock or client scores.
const Catalog = preload("res://scripts/core/avatar_catalog.gd")
const GRAVITY := 18.0
const STAND_HEIGHT := 1.95
const DUCK_HEIGHT := 1.0
const SLIDE_HEIGHT := 0.65
const LIMIT := 17.0
const SPEED := 5.2
const RADIUS := 0.36
const CATCH_DISTANCE := 0.85
const MAX_PLAYERS := 8
# These footprints are also used by Arena to construct the matching 3D props.
const BENCHES := [Vector2(-7, -3), Vector2(7, 3)]
const TREES := [Vector2(-12, -11), Vector2(12, -11), Vector2(-12, 11), Vector2(12, 11)]


# Shared physical boxes: horizontal center, half extents, bottom/top.
const OBSTACLES := [
	{"p": Vector2(-7, -3), "half": Vector2(1.35, 0.43), "bottom": 0, "top": 1.53, "kind": "bench"},
	{"p": Vector2(7, 3), "half": Vector2(1.35, 0.43), "bottom": 0, "top": 1.53, "kind": "bench"},
	{"p": Vector2(0, -10), "half": Vector2(2.1, 0.22), "bottom": 0, "top": 0.7, "kind": "hurdle"},
	{"p": Vector2(0, 10), "half": Vector2(2.1, 0.22), "bottom": 0, "top": 0.7, "kind": "hurdle"},
	{"p": Vector2(-5, -8), "half": Vector2(1.7, 0.4), "bottom": 0, "top": 1.8, "kind": "wall"},
	{"p": Vector2(5, 8), "half": Vector2(1.7, 0.4), "bottom": 0, "top": 1.8, "kind": "wall"},
	{"p": Vector2(8, -8), "half": Vector2(1.65, 0.9), "bottom": 1.1, "top": 1.5, "kind": "gate"},
	{"p": Vector2(6.2, -8), "half": Vector2(0.15, 0.9), "bottom": 0, "top": 1.5, "kind": "post"},
	{"p": Vector2(9.8, -8), "half": Vector2(0.15, 0.9), "bottom": 0, "top": 1.5, "kind": "post"},
	{"p": Vector2(-8, 8), "half": Vector2(1.65, 0.9), "bottom": 0.8, "top": 1.2, "kind": "slide_gate"},
	{"p": Vector2(-9.8, 8), "half": Vector2(0.15, 0.9), "bottom": 0, "top": 1.2, "kind": "post"},
	{"p": Vector2(-6.2, 8), "half": Vector2(0.15, 0.9), "bottom": 0, "top": 1.2, "kind": "post"},
	{"p": Vector2(-11, 1), "half": Vector2(0.9, 0.9), "bottom": 0, "top": 0.55, "kind": "step"},
	{"p": Vector2(-11, 3.5), "half": Vector2(0.9, 0.9), "bottom": 0, "top": 1.1, "kind": "step"},
	{"p": Vector2(-11, 6), "half": Vector2(0.9, 0.9), "bottom": 0, "top": 1.65, "kind": "step"}
]

var players: Dictionary = {}
var phase := "lobby"
var round_number := 0
var host_id := 1
var chaser := 0
var target := 0
var previous_target := 0
var pending_to := 0
var next_chaser := 0
var winner := 0
var round_time := 0.0
var events: Array[String] = []

func add_player(id: int, display_name: String, color_index: int = 0, avatar: Dictionary = {}) -> String:
	if phase == "playing":
		return "A chase is running. Join when this round ends."
	if players.size() >= MAX_PLAYERS:
		return "This playground is full (8 players)."
	var clean := display_name.strip_edges().replace("\n", " ").replace("\r", " ").left(16)
	if clean.is_empty():
		return "Enter a name."
	for p in players.values():
		if String(p.name).nocasecmp_to(clean) == 0:
			return "That name is already in the room."
	players[id] = {"id": id, "name": clean, "color": posmod(color_index, 8), "position": Vector2(cos(players.size() * 1.3), sin(players.size() * 1.3)) * 7.0,
		"y": 0.0, "vy": 0.0, "pose": "stand", "duck": false, "slide_left": 0.0, "slide_cooldown": 0.0, "slide_direction": Vector2.ZERO, "avatar": Catalog.clean(avatar),
		"direction": Vector2.ZERO, "eliminated": false, "total": 0.0, "streak": 0.0, "best": 0.0}
	_log(clean + " joined the playground")
	return ""

func remove_player(id: int) -> void:
	if not players.has(id):
		return
	var departing: String = players[id].name
	players.erase(id)
	if phase == "playing":
		if id == chaser:
			_abort("Chaser disconnected. Round stopped.")
		elif id == target:
			target = 0
			pending_to = 0
			_log("Target disconnected. Chaser: call another runner.")
		elif id == pending_to:
			pending_to = 0
		if phase == "playing" and runners().is_empty():
			_abort("No runners remain. Round stopped.")
	_log(departing + " left")

func set_input(id: int, direction: Vector2, duck: bool = false) -> void:
	if not players.has(id) or not direction.is_finite():
		return
	players[id].direction = direction.limit_length(1.0)
	players[id].duck = duck

func action(id: int, kind: String, recipient: int = 0) -> String:
	if not players.has(id):
		return "Join the room first."
	# Resolve touching before applying any handover, including a pending ACK.
	_check_catch()
	if kind == "start":
		if id != host_id:
			return "Only the host can start a round."
		if phase == "playing":
			return "A chase is already running."
		if players.size() < 4:
			return "At least 4 players are needed."
		_start_round()
		return ""
	if phase != "playing" or players[id].eliminated:
		return "You cannot do that right now."
	if kind in ["jump", "high_jump", "slide"]:
		return _movement_action(players[id], kind)
	if kind == "call":
		if id != chaser or target != 0:
			return "Only the chaser can call an initial target."
		if not runners().has(recipient):
			return "Choose a runner."
		target = recipient
		_log(_name(id) + " called " + _name(recipient))
	elif kind == "pass":
		if id != target:
			return "Only the active target can PASS."
		if not runners().has(recipient) or recipient == id or recipient == previous_target:
			return "Choose a runner other than yourself or the previous target."
		pending_to = recipient
		_log(_name(id) + ": PASS " + _name(recipient) + "?")
	elif kind == "ack":
		if pending_to != id:
			return "No PASS is waiting for you."
		previous_target = target
		target = id
		pending_to = 0
		_log(_name(id) + " acknowledged. Target changed.")
	else:
		return "Unknown action."
	return ""

func simulate(delta: float) -> void:
	# Bounded substeps prevent fast crossings from skipping a catch or a prop.
	var remaining := clampf(delta, 0.0, 0.25)
	while remaining > 0.00001 and phase == "playing":
		var dt := minf(remaining, 0.02)
		_tick(dt)
		remaining -= dt

func _tick(dt: float) -> void:
	round_time += dt
	for id in players:
		var p: Dictionary = players[id]
		if p.eliminated:
			continue
		if id != chaser:
			p.total += dt
			p.streak += dt
			p.best = maxf(p.best, p.streak)
		_update_body(p, dt)
		var pos: Vector2 = p.position
		var move: Vector2 = p.direction
		var speed := SPEED
		if p.pose == "slide":
			move = p.slide_direction if p.slide_left > 0.0 else p.direction
			speed *= 1.15 if p.slide_left > 0.0 else 0.4
		elif p.pose == "duck":
			speed *= 0.55
		var movement: Vector2 = move * speed * dt
		var proposed := Vector2(pos.x + movement.x, pos.y)
		if not _blocked(proposed, p.y, body_height(p)):
			pos.x = proposed.x
		proposed = Vector2(pos.x, pos.y + movement.y)
		if not _blocked(proposed, p.y, body_height(p)):
			pos.y = proposed.y
		p.position = pos
		if absf(pos.x) > LIMIT or absf(pos.y) > LIMIT:
			p.eliminated = true
			p.direction = Vector2.ZERO
			_log(_name(id) + " crossed the boundary")
			if id == chaser:
				_abort("Chaser out. Round stopped without a winner.")
				return
			if id == target:
				target = 0
				pending_to = 0
				_log("Chaser: call another runner")
			if id == pending_to:
				pending_to = 0
	_check_catch()
	if phase == "playing" and runners().is_empty():
		_abort("No runners remain. Round stopped without a winner.")

func body_height(p: Dictionary) -> float:
	return SLIDE_HEIGHT if p.pose == "slide" else DUCK_HEIGHT if p.pose == "duck" else STAND_HEIGHT

func _movement_action(p: Dictionary, kind: String) -> String:
	if absf(p.vy) > 0.01 or p.slide_left > 0.0:
		return "Land or finish your slide first."
	if p.y > 0.02 and not _supported(p.position, p.y):
		return "Land first."
	if kind == "slide":
		if p.direction.length_squared() < 0.04 or p.slide_cooldown > 0.0:
			return "Move to slide. Let your slide recover before using it again."
		p.slide_left = 0.7
		p.slide_cooldown = 1.15
		p.slide_direction = p.direction.normalized()
		p.pose = "slide"
	else:
		if _blocked(p.position, p.y, STAND_HEIGHT):
			return "Move out from under the obstacle before jumping."
		p.pose = "stand"
		p.vy = 10.2 if kind == "high_jump" else 7.0
	return ""

func _supported(pos: Vector2, y: float) -> bool:
	for o in OBSTACLES:
		if absf(y - o.top) < 0.04 and _inside(pos, o, RADIUS * 0.5):
			return true
	return false

func _inside(pos: Vector2, o: Dictionary, margin: float = RADIUS) -> bool:
	var local: Vector2 = pos - o.p
	return absf(local.x) < o.half.x + margin and absf(local.y) < o.half.y + margin

func _update_body(p: Dictionary, dt: float) -> void:
	p.slide_left = maxf(0, p.slide_left - dt)
	p.slide_cooldown = maxf(0, p.slide_cooldown - dt)
	if p.slide_left > 0.0:
		p.pose = "slide"
	else:
		var wants_low: bool = p.duck or _blocked(p.position, p.y, STAND_HEIGHT)
		p.pose = "slide" if _blocked(p.position, p.y, DUCK_HEIGHT) and wants_low else "duck" if wants_low else "stand"
	var old_y: float = p.y
	p.vy -= GRAVITY * dt
	var next_y: float = old_y + p.vy * dt
	var floor_y := 0.0
	for o in OBSTACLES:
		if not _inside(p.position, o, RADIUS * 0.5):
			continue
		if p.vy <= 0.0 and old_y >= o.top - 0.03:
			floor_y = maxf(floor_y, o.top)
		elif p.vy > 0.0 and old_y + body_height(p) <= o.bottom + 0.02 and next_y + body_height(p) >= o.bottom:
			next_y = o.bottom - body_height(p)
			p.vy = 0.0
	if next_y <= floor_y:
		next_y = floor_y
		p.vy = 0.0
	p.y = maxf(0.0, next_y)

func _blocked(pos: Vector2, feet: float = 0.0, height: float = STAND_HEIGHT) -> bool:
	for o in OBSTACLES:
		if _inside(pos, o) and feet < o.top - 0.02 and feet + height > o.bottom + 0.02:
			return true
	for center in TREES:
		if pos.distance_to(center) < 0.45 + RADIUS and feet < 7.0:
			return true
	return false

func _can_touch(a: Dictionary, b: Dictionary) -> bool:
	var low: float = maxf(a.y, b.y)
	var high: float = minf(a.y + body_height(a), b.y + body_height(b))
	if high <= low or a.position.distance_to(b.position) > CATCH_DISTANCE:
		return false
	for fraction in [0.25, 0.5, 0.75]:
		var pos: Vector2 = a.position.lerp(b.position, fraction)
		for o in OBSTACLES:
			if _inside(pos, o, 0.0) and low < o.top and high > o.bottom:
				return false
	return true

func _check_catch() -> void:
	if phase != "playing" or not players.has(target) or not players.has(chaser):
		return
	if players[target].eliminated or players[chaser].eliminated:
		return
	if _can_touch(players[chaser], players[target]):
		phase = "ended"
		winner = chaser
		next_chaser = target
		pending_to = 0
		_log(_name(chaser) + " caught " + _name(target))
		players[target].best = maxf(players[target].best, players[target].streak)
		players[target].streak = 0.0
		for p in players.values():
			p.direction = Vector2.ZERO

func _start_round() -> void:
	var ids := players.keys()
	ids.sort()
	round_number += 1
	round_time = 0.0
	phase = "playing"
	chaser = next_chaser if players.has(next_chaser) else int(ids[0])
	target = 0
	previous_target = 0
	pending_to = 0
	winner = 0
	for i in range(ids.size()):
		var p: Dictionary = players[ids[i]]
		var angle := TAU * float(i) / float(ids.size())
		p.position = Vector2(cos(angle), sin(angle)) * 7.0
		p.direction = Vector2.ZERO
		p.eliminated = false
		p.y = 0.0
		p.vy = 0.0
		p.pose = "stand"
		p.duck = false
		p.slide_left = 0.0
		p.slide_cooldown = 0.0
	players[chaser].streak = 0.0
	_log("Round %d · %s is the chaser" % [round_number, _name(chaser)])

func runners() -> Array:
	var result: Array = []
	for id in players:
		if id != chaser and not players[id].eliminated:
			result.append(id)
	return result

func snapshot() -> Dictionary:
	return {"players": players.duplicate(true), "phase": phase, "round": round_number, "host": host_id,
		"chaser": chaser, "target": target, "previous": previous_target, "pending": pending_to,
		"next_chaser": next_chaser, "winner": winner, "time": round_time, "events": events.duplicate()}

func _abort(reason: String) -> void:
	phase = "ended"
	winner = 0
	next_chaser = 0
	pending_to = 0
	for p in players.values():
		p.direction = Vector2.ZERO
	_log(reason)

func _name(id: int) -> String:
	return String(players[id].name) if players.has(id) else "Player"

func _log(text: String) -> void:
	events.push_front(text)
	if events.size() > 12:
		events.resize(12)
