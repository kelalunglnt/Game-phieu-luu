extends Node2D

const PlayerController = preload("res://Template/Scenes/Player/player.gd")
const CheckpointScene = preload("res://Template/Scenes/Levels/Chack_point/check_point.tscn")
const Scenery = preload("res://prototype/scenery.gd")
const Interface = preload("res://prototype/interface.gd")

const WORLD_WIDTH := 7700.0
const FALL_LIMIT := 427.0
const CISTERN_START_X := 3910.0
const HALL_START_X := 6810.0
const AREA_NAMES: Array[String] = ["Cầu đổ", "Hồ chứa ngầm", "Sảnh tượng"]
const GATE := Rect2(7230, 211, 50, 115)
const FINISH := Vector2(7525, 326)
const CHECKPOINTS: Array[Vector2] = [
	Vector2(128, 326), Vector2(3360, 326), Vector2(4700, 316), Vector2(6890, 326),
]
const MURALS: Array[Dictionary] = [
	{"position": Vector2(330, 326), "symbol": "Mặt trời"},
	{"position": Vector2(3550, 326), "symbol": "Lá"},
	{"position": Vector2(6640, 310), "symbol": "Sóng"},
]
const CHOICES: Array[String] = ["Lá", "Sóng", "Mặt trời"]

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
	Vector3i(6822, 7700, 326),
]

@onready var player: PlayerController = $Player
@onready var interface: Interface = $Interface
@onready var scenery: Scenery = $Scenery
@onready var camera: Camera2D = $Camera

var clues_found: Array[int] = []
var gate_open := false
var finished := false

var _checkpoint_index := 0
var _gate_collision: CollisionShape2D
var _elapsed_seconds := 0.0
var _near_gate := false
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
	_add_moving_slab("MovingSlab1", Vector2(4250, 278), 4460, 92, 0.0)
	_add_moving_slab("MovingSlab2", Vector2(5630, 284), 5850, 94, 1.2)
	for index in range(CHECKPOINTS.size()):
		var checkpoint := CheckpointScene.instantiate() as Marker2D
		checkpoint.position = CHECKPOINTS[index]
		checkpoint.get_node("AnimatedSprite2D").hide()
		add_child(checkpoint)
		var area: Area2D = checkpoint.get_node("Area2D")
		area.body_entered.connect(_on_checkpoint_entered.bind(index))
	scenery.configure(terrain, CHECKPOINTS, MURALS, GATE, FINISH)
	scenery.set_checkpoint(_checkpoint_index)
	interface.interact_requested.connect(_try_interact)
	interface.puzzle_solved.connect(_open_gate)
	interface.restart_requested.connect(_restart)
	interface.set_progress(0)
	_update_area()
	interface.show_notice("Nhớ thứ tự các dấu khắc trên đường.")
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
	_update_gate_hint()
	_update_camera()
	if gate_open and player.position.x >= FINISH.x and absf(player.position.y - FINISH.y) < 110:
		finished = true
		_freeze_player()
		interface.show_completion(_elapsed_seconds)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_echo() and event.is_action_pressed(&"interact"):
		_try_interact()
		get_viewport().set_input_as_handled()


func _try_interact() -> void:
	if not _near_gate or gate_open or interface.is_modal_open():
		return
	var solution: Array[String] = []
	for mural in MURALS:
		solution.append(mural["symbol"])
	_freeze_player()
	interface.open_puzzle(solution, CHOICES)


func _freeze_player() -> void:
	player.velocity = Vector2.ZERO
	player.set_physics_process(false)


func _update_area() -> void:
	var area := 0
	if player.position.x >= HALL_START_X:
		area = 2
	elif player.position.x >= CISTERN_START_X:
		area = 1
	if area != _current_area:
		_current_area = area
		interface.set_area_name(AREA_NAMES[area])


func _observe_nearby_murals() -> void:
	for index in range(MURALS.size()):
		if clues_found.has(index):
			continue
		var location: Vector2 = MURALS[index]["position"]
		if absf(player.position.x - location.x) < 62 and absf(player.position.y - location.y) < 110:
			clues_found.append(index)
			interface.set_progress(clues_found.size())
			scenery.set_mural_seen(index)


func _update_gate_hint() -> void:
	var nearby := not gate_open and player.position.x >= GATE.position.x - 120 \
		and player.position.x < GATE.end.x and absf(player.position.y - GATE.end.y) < 95
	if nearby != _near_gate:
		_near_gate = nearby
		interface.set_interact_hint("Mở cửa ký hiệu · E hoặc Tương tác" if nearby else "")


func _on_checkpoint_entered(body: Node2D, index: int) -> void:
	if body != player or _checkpoint_index == index:
		return
	_checkpoint_index = index
	scenery.set_checkpoint(index)
	interface.show_notice("Đã thắp đèn hồi sinh")


func _respawn() -> void:
	player.Respwnable_Death(0)
	player.velocity = Vector2.ZERO
	player.coyote = false
	player.was_on_floor = false
	player.coyote_time.stop()
	_update_camera()
	camera.reset_smoothing()
	interface.show_notice("Trở lại đèn hồi sinh")


func _open_gate() -> void:
	gate_open = true
	_gate_collision.set_deferred(&"disabled", true)
	scenery.set_gate_open(true)
	_update_gate_hint()
	interface.show_notice("Cửa đã mở. Đi tiếp để tìm lối ra.")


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
