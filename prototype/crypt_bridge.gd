extends AnimatableBody2D

signal raised

enum State { LOWERED, RISING, RAISED }

const LIFT_HEIGHT := 56.0
const LIFT_DURATION := 1.15
const MASONRY := preload("res://prototype/art/masonry.webp")

const DARK := Color("#282024")
const STONE := Color("#594739")
const EDGING := Color("#987252")
const GOLD := Color("#f3bd79")

var _deck := Rect2()
var _state := State.LOWERED
var _elapsed := 0.0
var _collider: CollisionShape2D


func configure(rect: Rect2) -> void:
	_deck = rect
	position = _deck.position + Vector2.DOWN * LIFT_HEIGHT


func _ready() -> void:
	# The body only supports the player once it is stationary at the landing.
	sync_to_physics = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 1
	var shape := RectangleShape2D.new()
	shape.size = _deck.size
	_collider = CollisionShape2D.new()
	_collider.name = "CollisionShape2D"
	_collider.position = _deck.size * 0.5
	_collider.shape = shape
	_collider.disabled = true
	add_child(_collider)
	set_physics_process(_state == State.RISING)


func rise() -> void:
	if _state != State.LOWERED:
		return
	_state = State.RISING
	set_physics_process(true)
	queue_redraw()


func is_ready_for_crossing() -> bool:
	return _state == State.RAISED


func _physics_process(delta: float) -> void:
	_elapsed = minf(_elapsed + delta, LIFT_DURATION)
	var progress := smoothstep(0.0, LIFT_DURATION, _elapsed)
	position.y = _deck.position.y + LIFT_HEIGHT * (1.0 - progress)
	queue_redraw()
	if _elapsed >= LIFT_DURATION:
		set_physics_process(false)
		_lock_into_place.call_deferred()


func _lock_into_place() -> void:
	_collider.disabled = false
	_state = State.RAISED
	queue_redraw()
	raised.emit()


func _draw() -> void:
	var width := _deck.size.x
	var height := _deck.size.y
	var raised_amount := smoothstep(0.0, LIFT_DURATION, _elapsed)
	var deck := Rect2(Vector2.ZERO, _deck.size)
	draw_rect(deck, DARK)
	var block_count := maxi(1, roundi(width / 29.0))
	var block_width := width / block_count
	for index in range(block_count):
		_draw_block(index, block_width, height, raised_amount)

	var edge := EDGING.lerp(GOLD, raised_amount)
	draw_line(Vector2.ZERO, Vector2(width, 0), edge, 1.8, true)
	draw_line(Vector2(0, 2), Vector2(width, 2), edge.darkened(0.25), 1.0, true)
	draw_line(Vector2(0, height - 2), Vector2(width, height - 2), EDGING.darkened(0.30), 1.2)
	if _state == State.RISING:
		_draw_dust(width, raised_amount)


func _draw_block(index: int, width: float, height: float, progress: float) -> void:
	var left := index * width
	var face := Rect2(left + 0.75, 2, width - 1.5, height - 4)
	var tint := STONE.lightened(0.025 * (index % 3) + 0.12 * progress)
	draw_rect(face, tint)
	var patch := Rect2(125 + (index * 161) % 640, 25 + (index * 71) % 260, 132, 58)
	var pigment := tint.lightened(0.52)
	pigment.a = 0.70
	draw_texture_rect_region(MASONRY, face, patch, pigment)
	draw_line(Vector2(face.position.x + 1, 4), Vector2(face.position.x + 6, 3),
		EDGING.lerp(GOLD, progress * 0.30), 0.7, true)
	var center := Vector2(left + width * 0.5, height * 0.53)
	var detail := PackedVector2Array([
		center + Vector2(-3.7, 0), center + Vector2(0, -2.7),
		center + Vector2(3.7, 0), center + Vector2(0, 2.7), center + Vector2(-3.7, 0),
	])
	draw_polyline(detail, DARK, 1.4, true)
	draw_polyline(detail, EDGING.lerp(GOLD, progress * 0.7), 0.6, true)


func _draw_dust(width: float, progress: float) -> void:
	for index in range(14):
		var offset := fposmod(float(index * 179), width)
		var drift := sin(progress * TAU + index) * 8.0
		var height := 6.0 + float((index * 7) % 13) * progress
		var color := EDGING.lerp(GOLD, float(index % 3) / 4.0)
		color.a = sin(progress * PI) * 0.4
		draw_circle(Vector2(offset + drift, -height), 0.65 + 0.27 * (index % 3), color)
