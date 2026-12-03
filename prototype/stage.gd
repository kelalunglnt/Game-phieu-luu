extends Node2D

const PlayerController = preload("res://Template/Scenes/Player/player.gd")
const CheckpointScene = preload("res://Template/Scenes/Levels/Chack_point/check_point.tscn")
const Scenery = preload("res://prototype/scenery.gd")
const Interface = preload("res://prototype/interface.gd")
const CryptBridge = preload("res://prototype/crypt_bridge.gd")
const GameText = preload("res://prototype/text_vi.gd")

enum Area { BRIDGE, CISTERN, HALL, CRYPT }

const WORLD_WIDTH := 11480.0
const FALL_LIMIT := 427.0
const CISTERN_START_X := 3910.0
const HALL_START_X := 6810.0
const CRYPT_START_X := 7680.0
const GATE := Rect2(7230, 211, 50, 115)
const CRYPT_SEAL := Rect2(11115, 211, 50, 115)
const FINISH := Vector2(11280, 326)
const CHECKPOINTS: Array[Vector2] = [
	Vector2(128, 326), Vector2(3360, 326), Vector2(4700, 316), Vector2(6890, 326),
	Vector2(7835, 326), Vector2(9180, 310), Vector2(10935, 326),
]
const CRYPT_LANTERNS: Array[Vector2] = [
	Vector2(7946, 326), Vector2(9315, 310), Vector2(11015, 326),
]
const CRYPT_BRIDGES: Array[Rect2] = [
	Rect2(8081, 313, 250, 18), Rect2(9440, 291, 272, 18),
]
const MURALS: Array[Dictionary] = [
	{"position": Vector2(330, 326), "symbol": GameText.SYMBOL_SUN},
	{"position": Vector2(3550, 326), "symbol": GameText.SYMBOL_LEAF},
	{"position": Vector2(6640, 310), "symbol": GameText.SYMBOL_WAVE},
]
const CHOICES: Array[String] = [GameText.SYMBOL_LEAF, GameText.SYMBOL_WAVE, GameText.SYMBOL_SUN]

# Each span defines the left edge, right edge and height of its walkable surface.
const TERRAIN_SPANS: Array[Vector3i] = [
	Vector3i(0, 590, 326),
	Vector3i(700, 868, 314),
	Vector3i(969, 1105, 283),
	Vector3i(1200, 1385, 303),
	Vector3i(1485, 1650, 270),
	Vector3i(1760, 1925, 316),
	Vector3i(2020, 2235, 297),
	Vector3i(2344, 2504, 274),
	Vector3i(2607, 2775, 301),
	Vector3i(2887, 3140, 284),
	Vector3i(3238, 3895, 326),
	Vector3i(4015, 4230, 301),
	Vector3i(4565, 4780, 316),
	Vector3i(4900, 5028, 280),
	Vector3i(5144, 5350, 250),
	Vector3i(5465, 5610, 280),
	Vector3i(5960, 6150, 315),
	Vector3i(6260, 6435, 288),
	Vector3i(6552, 6730, 310),
	Vector3i(6822, 8050, 326),
	Vector3i(8360, 8560, 325),
	Vector3i(8662, 8786, 305),
	Vector3i(8890, 9010, 274),
	Vector3i(9129, 9410, 310),
	Vector3i(9744, 9935, 308),
	Vector3i(10034, 10210, 286),
	Vector3i(10325, 10495, 309),
	Vector3i(10606, 10755, 278),
	Vector3i(10865, 11480, 326),
]

@onready var player: PlayerController = $Player
@onready var interface: Interface = $Interface
@onready var scenery: Scenery = $Scenery
@onready var camera: Camera2D = $Camera

var clues_found: Array[int] = []
var crypt_lanterns_lit: Array[int] = []
var gate_open := false
var crypt_seal_open := false
var finished := false

var _checkpoint_index := 0
var _gate_collision: CollisionShape2D
var _seal_collision: CollisionShape2D
var _crypt_bridges: Array[CryptBridge] = []
var _elapsed_seconds := 0.0
var _interaction_hint := ""
var _current_area := -1


func _ready() -> void:
	player.get_node("HUD").queue_free()
	player.get_node("Health_bar").hide()
	var terrain: Array[Rect2] = []
	for span in TERRAIN_SPANS:
		var rect := Rect2(span.x, span.z, span.y - span.x, FALL_LIMIT - span.z)
		terrain.append(rect)
		_add_solid($Terrain, rect)
	_add_solid($Terrain, Rect2(-36, -100, 36, 530))
	_add_solid($Terrain, Rect2(WORLD_WIDTH, -100, 36, 530))
	_gate_collision = _add_solid(self, GATE, "Gate").get_node("CollisionShape2D")
	_seal_collision = _add_solid(self, CRYPT_SEAL, "CryptSeal").get_node("CollisionShape2D")
	_add_moving_slab("MovingSlab1", Vector2(4250, 278), 4460, 92, 0.0)
	_add_moving_slab("MovingSlab2", Vector2(5630, 284), 5850, 94, 1.2)
	for index in range(CRYPT_BRIDGES.size()):
		var bridge := CryptBridge.new()
		bridge.name = "CryptBridge%d" % (index + 1)
		bridge.configure(CRYPT_BRIDGES[index])
		bridge.raised.connect(_on_crypt_bridge_raised.bind(index))
		add_child(bridge)
		_crypt_bridges.append(bridge)
	for index in range(CHECKPOINTS.size()):
		var checkpoint := CheckpointScene.instantiate() as Marker2D
		checkpoint.position = CHECKPOINTS[index]
		checkpoint.get_node("AnimatedSprite2D").hide()
		add_child(checkpoint)
		var area: Area2D = checkpoint.get_node("Area2D")
		area.body_entered.connect(_on_checkpoint_entered.bind(index))
	scenery.configure(terrain, CHECKPOINTS, MURALS, GATE, FINISH)
	scenery.configure_crypt(CRYPT_LANTERNS, CRYPT_SEAL)
	scenery.set_checkpoint(_checkpoint_index)
	interface.interact_requested.connect(_try_interact)
	interface.puzzle_solved.connect(_open_gate)
	interface.restart_requested.connect(_restart)
	_update_area()
	interface.show_notice(GameText.INTRO_HINT)
	_update_camera()
	camera.reset_smoothing()


func _physics_process(delta: float) -> void:
	if finished:
		return
	_elapsed_seconds += delta
	if interface.is_modal_open():
		return
	if not player.is_physics_processing():
		player.set_physics_process(true)
	if player.position.y > FALL_LIMIT:
		_respawn()
	_update_area()
	_observe_nearby_murals()
	_update_interaction_hint()
	_update_camera()
	if crypt_seal_open and player.position.x >= FINISH.x and absf(player.position.y - FINISH.y) < 110:
		finished = true
		_freeze_player()
		interface.show_completion(_elapsed_seconds)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_echo() and event.is_action_pressed(&"interact"):
		_try_interact()
		get_viewport().set_input_as_handled()


func _try_interact() -> void:
	if finished or interface.is_modal_open():
		return
	var lantern := _near_unlit_crypt_lantern()
	if lantern >= 0:
		_light_crypt_lantern(lantern)
		return
	if not crypt_seal_open and _is_near_door(CRYPT_SEAL):
		interface.show_notice(GameText.SEAL_NEEDS_LANTERNS_NOTICE)
		return
	if gate_open or not _is_near_door(GATE):
		return
	if clues_found.size() < MURALS.size():
		interface.show_notice(GameText.GATE_MISSING_NOTICE_FORMAT % [clues_found.size(), MURALS.size()])
		return
	var solution: Array[String] = []
	for mural in MURALS:
		solution.append(mural["symbol"])
	# Shuffle the buttons on every attempt so the answer cannot be guessed by position.
	var choices: Array[String] = CHOICES.duplicate()
	choices.shuffle()
	_freeze_player()
	interface.open_puzzle(solution, choices)


func _freeze_player() -> void:
	player.velocity = Vector2.ZERO
	player.set_physics_process(false)


func _update_area() -> void:
	var area := Area.BRIDGE
	if player.position.x >= CRYPT_START_X:
		area = Area.CRYPT
	elif player.position.x >= HALL_START_X:
		area = Area.HALL
	elif player.position.x >= CISTERN_START_X:
		area = Area.CISTERN
	if area != _current_area:
		_current_area = area
		interface.set_area_name(GameText.AREA_NAMES[area])
		if area == Area.CRYPT:
			interface.set_lantern_progress(crypt_lanterns_lit.size())
		else:
			interface.set_progress(clues_found.size())


func _observe_nearby_murals() -> void:
	for index in range(MURALS.size()):
		if clues_found.has(index):
			continue
		var location: Vector2 = MURALS[index]["position"]
		if absf(player.position.x - location.x) < 62 and absf(player.position.y - location.y) < 110:
			clues_found.append(index)
			interface.set_progress(clues_found.size())
			scenery.set_mural_seen(index)


func _is_near_door(door: Rect2) -> bool:
	return player.position.x >= door.position.x - 120 and player.position.x < door.end.x \
		and absf(player.position.y - door.end.y) < 95


func _near_unlit_crypt_lantern() -> int:
	if not gate_open or _current_area != Area.CRYPT:
		return -1
	for index in range(CRYPT_LANTERNS.size()):
		if crypt_lanterns_lit.has(index):
			continue
		var location := CRYPT_LANTERNS[index]
		if absf(player.position.x - location.x) < 65 and absf(player.position.y - location.y) < 90:
			return index
	return -1


func _update_interaction_hint() -> void:
	var hint := ""
	if not gate_open and _is_near_door(GATE):
		if clues_found.size() < MURALS.size():
			hint = GameText.GATE_MISSING_HINT_FORMAT % [MURALS.size(), clues_found.size()]
		else:
			hint = GameText.GATE_INTERACTION_FORMAT % GameText.CONTROLS_INTERACT
	elif _near_unlit_crypt_lantern() >= 0:
		hint = GameText.LANTERN_INTERACTION_FORMAT % GameText.CONTROLS_INTERACT
	elif not crypt_seal_open and _is_near_door(CRYPT_SEAL):
		hint = GameText.SEAL_NEEDS_LANTERNS
	if hint != _interaction_hint:
		_interaction_hint = hint
		interface.set_interact_hint(hint)


func _light_crypt_lantern(index: int) -> void:
	crypt_lanterns_lit.append(index)
	scenery.light_crypt_lantern(index)
	interface.set_lantern_progress(crypt_lanterns_lit.size())
	if index < _crypt_bridges.size():
		_crypt_bridges[index].rise()
		interface.show_notice(GameText.BRIDGE_RAISING)
	if crypt_lanterns_lit.size() == CRYPT_LANTERNS.size():
		crypt_seal_open = true
		_seal_collision.set_deferred(&"disabled", true)
		scenery.open_crypt_seal()
		interface.show_notice(GameText.SEAL_OPEN)
	_update_interaction_hint()


func _on_crypt_bridge_raised(index: int) -> void:
	if absf(player.position.x - CRYPT_LANTERNS[index].x) < 260 and not finished:
		interface.show_notice(GameText.BRIDGE_READY)


func _on_checkpoint_entered(body: Node2D, index: int) -> void:
	if body != player or _checkpoint_index == index:
		return
	_checkpoint_index = index
	scenery.set_checkpoint(index)
	interface.show_notice(GameText.CHECKPOINT_LIT)


func _respawn() -> void:
	player.Respwnable_Death(0)
	player.velocity = Vector2.ZERO
	player.coyote = false
	player.was_on_floor = false
	player.coyote_time.stop()
	_update_camera()
	camera.reset_smoothing()
	interface.show_notice(GameText.CHECKPOINT_RESPAWN)


func _open_gate() -> void:
	gate_open = true
	_gate_collision.set_deferred(&"disabled", true)
	scenery.set_gate_open(true)
	_update_interaction_hint()
	interface.show_notice(GameText.GATE_OPEN)


func _update_camera() -> void:
	var half_width := get_viewport_rect().size.x / (2.0 * camera.zoom.x)
	camera.position.x = clampf(player.position.x + 50.0, half_width, WORLD_WIDTH - half_width)


func _restart() -> void:
	get_tree().reload_current_scene.call_deferred()


func _add_solid(parent: Node, rect: Rect2, body_name: String = "") -> StaticBody2D:
	var body := StaticBody2D.new()
	if not body_name.is_empty():
		body.name = body_name
	body.position = rect.get_center()
	body.add_child(_make_collision(rect.size))
	parent.add_child(body)
	return body


func _make_collision(dimensions: Vector2) -> CollisionShape2D:
	var collider := CollisionShape2D.new()
	collider.name = "CollisionShape2D"
	var rectangle := RectangleShape2D.new()
	rectangle.size = dimensions
	collider.shape = rectangle
	return collider


func _add_moving_slab(slab_name: String, start: Vector2, end_x: float, width: float, offset: float) -> void:
	var slab := MovingSlab.new()
	slab.name = slab_name
	slab.position = start
	slab.origin_x = start.x
	slab.destination_x = end_x
	slab.dimensions = Vector2(width, 16)
	slab.elapsed = offset
	slab.z_index = 1
	slab.process_physics_priority = -10
	var collider := _make_collision(slab.dimensions)
	collider.position = slab.dimensions / 2.0
	slab.add_child(collider)
	add_child(slab)


class MovingSlab extends AnimatableBody2D:
	const LOOP_DURATION := 5.2
	const START_DELAY := 0.6
	const CROSS_DURATION := 1.4

	var origin_x: float
	var destination_x: float
	var dimensions: Vector2
	var elapsed := 0.0

	func _ready() -> void:
		_update_position()

	func _physics_process(delta: float) -> void:
		elapsed = fposmod(elapsed + delta, LOOP_DURATION)
		_update_position()

	func _update_position() -> void:
		var leg_time := minf(elapsed, LOOP_DURATION - elapsed)
		var progress := smoothstep(START_DELAY, START_DELAY + CROSS_DURATION, leg_time)
		position.x = lerpf(origin_x, destination_x, progress)

	func _draw() -> void:
		Scenery.draw_moving_slab(self, Rect2(Vector2.ZERO, dimensions))
