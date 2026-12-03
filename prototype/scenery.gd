extends Node2D

const GameText = preload("res://prototype/text_vi.gd")

const INK := Color("#221d22")
const STONE := Color("#52463f")
const BEVEL := Color("#a38065")
const MOSS := Color("#68714f")
const GOLD := Color("#f2c484")
const PAPER := Color("#f8e5c5")
const COPPER := Color("#b97e4e")
const LIMESTONE := Color("#cfaf88")
const AQUEDUCT_START := 3880.0
const AQUEDUCT_END := 6890.0
const CISTERN_TRANSITION := Vector2(3720, 4010)
const HALL_TRANSITION := Vector2(6610, 6980)
const HALL_END := 7700.0
const CRYPT_TRANSITION := Vector2(7580, 7900)
const CRYPT_START := 7680.0
const EMBER_FRAME := 1.0 / 10.0
const FLOOD_END := 6822.0
const WATER_SURFACE := 397.0
const RIPPLE_FRAME := 1.0 / 12.0
const CISTERN_TORCHES: Array[Vector2] = [
	Vector2(4068, 301), Vector2(4660, 316), Vector2(5235, 250),
	Vector2(6090, 315), Vector2(6688, 310),
]
const HALL_TORCHES: Array[Vector2] = [
	Vector2(6960, 326), Vector2(7073, 326), Vector2(7398, 326), Vector2(7657, 326),
]
const WORLD_LENGTH := 11480.0
const CITY_TOP := 49.0
const CITY_HEIGHT := 462.0
const PANORAMA_MARGIN := 113.0
const RUIN_GATE := Rect2(0, 0, 619, 694)
const RUIN_RUBBLE := Rect2(626, 407, 1056, 289)
const RUIN_PILLAR := Rect2(1730, 6, 442, 688)
const CITY_TEXTURE := "res://prototype/art/city-dusk.webp"
const MASONRY_TEXTURE := "res://prototype/art/masonry.webp"
const RUINS_TEXTURE := "res://prototype/art/ruins.webp"
const CISTERN_TEXTURE := "res://prototype/art/cistern.webp"
const SUN_HALL_TEXTURE := "res://prototype/art/sun-hall.webp"
const CRYPT_TEXTURE := "res://prototype/art/crypt.webp"

var _terrain: Array[Rect2] = []
var _checkpoints: Array[Vector2] = []
var _murals: Array[Dictionary] = []
var _gate := Rect2()
var _finish := Vector2.ZERO
var _checkpoint := 0
var _gate_open := false
var _crypt_lanterns: Array[Vector2] = []
var _crypt_seal := Rect2()
var _crypt_seal_open := false
var _lit_crypt_lanterns: Dictionary[int, bool] = {}
var _seen_murals: Dictionary[int, bool] = {}
var _skyline: Node2D
var _cistern: Sprite2D
var _sun_hall: Sprite2D
var _crypt: Sprite2D
var _crypt_fx: Node2D
var _ember_time := 0.0
var _ember_accumulator := EMBER_FRAME
var _visible_lanterns: Array[Vector2] = []
var _water: Node2D
var _ripple_left := 0.0
var _ripple_right := 0.0
var _ripple_time := 0.0
var _ripple_accumulator := RIPPLE_FRAME
var _foreground: Node2D
var _city: Texture2D
var _stone: Texture2D
var _ruins: Texture2D
var _lamplight: GradientTexture2D
var _panorama_width := 1380.0


func configure(
	terrain: Array[Rect2],
	checkpoints: Array[Vector2],
	murals: Array[Dictionary],
	gate: Rect2,
	finish: Vector2,
) -> void:
	_terrain = terrain
	_checkpoints = checkpoints
	_murals = murals
	_gate = gate
	_finish = finish
	queue_redraw()


func _ready() -> void:
	z_index = -2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if ResourceLoader.exists(CITY_TEXTURE):
		_city = load(CITY_TEXTURE) as Texture2D
		_panorama_width = CITY_HEIGHT * _city.get_width() / float(_city.get_height())
	if ResourceLoader.exists(MASONRY_TEXTURE):
		_stone = load(MASONRY_TEXTURE) as Texture2D
	if ResourceLoader.exists(RUINS_TEXTURE):
		_ruins = load(RUINS_TEXTURE) as Texture2D
	_lamplight = GradientTexture2D.new()
	_lamplight.gradient = Gradient.new()
	_lamplight.gradient.offsets = PackedFloat32Array([0.0, 0.22, 0.62, 1.0])
	_lamplight.gradient.colors = PackedColorArray([
		Color(1, 1, 1, 0.87), Color(1, 1, 1, 0.54), Color(1, 1, 1, 0.13), Color(1, 1, 1, 0),
	])
	_lamplight.fill = GradientTexture2D.FILL_RADIAL
	_lamplight.fill_from = Vector2(0.5, 0.5)
	_lamplight.fill_to = Vector2(1, 0.5)
	_lamplight.width = 128
	_lamplight.height = 128

	_skyline = Node2D.new()
	_skyline.z_index = -4
	_skyline.draw.connect(_draw_skyline)
	add_child(_skyline)
	_cistern = _add_panorama(CISTERN_TEXTURE, -3)
	_sun_hall = _add_panorama(SUN_HALL_TEXTURE, -2)
	_crypt = _add_panorama(CRYPT_TEXTURE, -1)
	_crypt_fx = Node2D.new()
	_crypt_fx.draw.connect(_draw_crypt_embers)
	add_child(_crypt_fx)
	_water = Node2D.new()
	_water.z_index = -1
	_water.draw.connect(_draw_water)
	add_child(_water)
	_foreground = Node2D.new()
	_foreground.z_index = 1
	_foreground.draw.connect(_draw_foreground)
	add_child(_foreground)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var view_width := get_viewport_rect().size.x / camera.zoom.x
	var center := camera.get_screen_center_position().x
	var left := center - view_width * 0.5
	var journey := clampf(left / (AQUEDUCT_START + 60.0), 0.0, 1.0)
	var available_pan := maxf(_panorama_width - view_width, 0.0)
	var margin := minf(PANORAMA_MARGIN, available_pan * 0.2)
	_skyline.position.x = left - margin - journey * (available_pan - margin * 2.0)
	_foreground.position.x = -left * 0.13

	var wet := smoothstep(CISTERN_TRANSITION.x, CISTERN_TRANSITION.y, center)
	var hall := smoothstep(HALL_TRANSITION.x, HALL_TRANSITION.y, center)
	var crypt := smoothstep(CRYPT_TRANSITION.x, CRYPT_TRANSITION.y, center)
	_position_panorama(_cistern, left, view_width, CISTERN_TRANSITION.x, HALL_TRANSITION.x - 100.0, wet)
	_position_panorama(_sun_hall, left, view_width, HALL_TRANSITION.x - 240.0, HALL_END - 215.0, hall)
	_position_panorama(_crypt, left, view_width, CRYPT_TRANSITION.x - 185.0, WORLD_LENGTH, crypt)

	var wet_opaque := _cistern != null and wet >= 1.0
	var hall_opaque := _sun_hall != null and hall >= 1.0
	var crypt_opaque := _crypt != null and crypt >= 1.0
	_skyline.visible = not (wet_opaque or hall_opaque or crypt_opaque)
	if _cistern and (hall_opaque or crypt_opaque):
		_cistern.hide()
	if _sun_hall and crypt_opaque:
		_sun_hall.hide()
	_update_crypt_embers(left, left + view_width, delta)

	_water.visible = left + view_width >= AQUEDUCT_START and left <= FLOOD_END
	if _water.visible:
		_ripple_accumulator += delta
		if _ripple_accumulator >= RIPPLE_FRAME:
			_ripple_time = fposmod(_ripple_time + _ripple_accumulator, TAU * 180)
			_ripple_accumulator = 0.0
			_ripple_left = maxf(AQUEDUCT_START, left - 34.0)
			_ripple_right = minf(FLOOD_END, left + view_width + 34.0)
			_water.queue_redraw()


func _add_panorama(texture_path: String, depth: int) -> Sprite2D:
	if not ResourceLoader.exists(texture_path):
		return null
	var panorama := Sprite2D.new()
	panorama.texture = load(texture_path) as Texture2D
	panorama.centered = false
	panorama.scale = Vector2.ONE * CITY_HEIGHT / panorama.texture.get_height()
	panorama.position.y = CITY_TOP
	panorama.z_index = depth
	panorama.hide()
	add_child(panorama)
	return panorama


func _position_panorama(
	layer: Sprite2D, left: float, view_width: float, area_start: float, area_end: float, opacity: float,
) -> void:
	if layer == null:
		return
	layer.visible = opacity > 0.001
	if not layer.visible:
		return
	var texture_width := layer.texture.get_width()
	layer.scale.x = maxf(layer.scale.y, view_width / texture_width)
	var travel := maxf(layer.scale.x * texture_width - view_width, 0.0)
	var inset := minf(70.0, travel * 0.18)
	var progress := clampf((left + view_width * 0.5 - area_start) / (area_end - area_start), 0.0, 1.0)
	layer.position.x = left - inset - progress * (travel - 2.0 * inset)
	layer.modulate.a = opacity


func configure_crypt(lanterns: Array[Vector2], seal: Rect2) -> void:
	_crypt_lanterns = lanterns
	_crypt_seal = seal
	_crypt_seal_open = false
	_lit_crypt_lanterns.clear()
	queue_redraw()


func light_crypt_lantern(index: int) -> void:
	if index < 0 or index >= _crypt_lanterns.size() or _lit_crypt_lanterns.has(index):
		return
	_lit_crypt_lanterns[index] = true
	queue_redraw()


func open_crypt_seal() -> void:
	if _crypt_seal_open:
		return
	_crypt_seal_open = true
	queue_redraw()


func _update_crypt_embers(left: float, right: float, delta: float) -> void:
	_visible_lanterns.clear()
	for index in _lit_crypt_lanterns:
		var lantern := _crypt_lanterns[index]
		if lantern.x >= left - 52.0 and lantern.x <= right + 52.0:
			_visible_lanterns.append(lantern)
	_crypt_fx.visible = not _visible_lanterns.is_empty()
	if not _crypt_fx.visible:
		return
	_ember_accumulator += delta
	if _ember_accumulator < EMBER_FRAME:
		return
	_ember_time = fposmod(_ember_time + _ember_accumulator, 80.0)
	_ember_accumulator = 0.0
	_crypt_fx.queue_redraw()


func set_checkpoint(index: int) -> void:
	_checkpoint = index
	queue_redraw()


func set_gate_open(open: bool) -> void:
	_gate_open = open
	queue_redraw()


func set_mural_seen(index: int) -> void:
	_seen_murals[index] = true
	queue_redraw()


func _draw() -> void:
	_draw_ruins()
	_draw_aqueduct()
	_draw_crypt_ruins()
	_draw_lower_mist()
	for ledge in _terrain:
		_draw_ledge(ledge)

	if _terrain.is_empty():
		return

	if _ruins == null:
		_draw_foreground_pillar(Vector2(46, 326), 210)
		_draw_foreground_pillar(Vector2(261, 326), 119)
	_draw_sign(Vector2(536, 326), GameText.WORLD_SIGN_JUMP)
	_draw_sign(Vector2(3780, 326), GameText.WORLD_SIGN_MOVING)
	_draw_sign(Vector2(4115, 301), GameText.WORLD_SIGN_WAIT)
	for base in CISTERN_TORCHES:
		_draw_torch(base, 52.0)
	for base in HALL_TORCHES:
		_draw_torch(base, 81.0)

	for index in _checkpoints.size():
		_draw_checkpoint(_checkpoints[index] - Vector2(22, 0), index == _checkpoint)
	for index in _murals.size():
		var mural := _murals[index]
		_draw_mural(mural["position"], mural["symbol"], index, _seen_murals.has(index))

	_draw_gate()
	for index in _crypt_lanterns.size():
		_draw_crypt_lantern(_crypt_lanterns[index], _lit_crypt_lanterns.has(index))
	if _crypt_seal.has_area():
		_draw_crypt_seal()
	_draw_finish()


func _draw_crypt_ruins() -> void:
	if _ruins == null or _crypt_lanterns.is_empty():
		return
	_draw_atlas_prop(RUIN_GATE, Vector2(7780, 357), 240, Color("#a08a88"))
	for index in _crypt_lanterns.size():
		var at := _crypt_lanterns[index]
		var direction := -1.0 if index == 1 else 1.0
		_draw_atlas_prop(RUIN_PILLAR, at + Vector2(direction * 96.0, 41), 162.0,
			Color("#846d6c"), index == 1)
		_draw_atlas_prop(RUIN_RUBBLE, at + Vector2(-85.0 * direction, 1), 17.0, Color("#9d807a"),
			index == 2)
	if _crypt_seal.has_area():
		_draw_atlas_prop(RUIN_GATE, Vector2(_finish.x + 24.0, _finish.y + 34.0), 214.0,
			Color("#9a7d77"), true)


func _draw_ruins() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 60418
	if _ruins:
		_draw_atlas_prop(RUIN_GATE, Vector2(112, 331), 232, Color("#ded0c3"))
		_draw_atlas_prop(RUIN_RUBBLE, Vector2(480, 327), 24, Color("#b4a69a"))
		_draw_atlas_prop(RUIN_PILLAR, Vector2(716, 469), 245, Color("#c5ab9f"), true)
	else:
		_draw_broken_arch(Vector2(112, 350), 244.0, 109.0, 0, Color("#8c786c"))
		_draw_broken_arch(Vector2(623, 371), 171.0, 83.0, 2, Color("#7f6f65"))

	for x in range(972, 3790, 370):
		var at := Vector2(x + rng.randf_range(-39, 47), rng.randf_range(438, 478))
		if _ruins and x % 3 != 1:
			var mirror := rng.randf() < 0.5
			_draw_atlas_prop(RUIN_GATE, at, rng.randf_range(197, 266), Color("#a99a99"), mirror)
			_draw_atlas_prop(RUIN_RUBBLE, at + Vector2(97, 6), rng.randf_range(35, 71),
				Color("#a99a99"), not mirror)
		else:
			_draw_broken_arch(at, rng.randf_range(197, 278), rng.randf_range(63, 94),
				rng.randi_range(0, 4), Color("#776b64"))

	if _ruins:
		if _cistern:
			_draw_atlas_prop(RUIN_PILLAR, Vector2(3839, 326), 229, Color("#85818d"))
		if _sun_hall == null:
			_draw_atlas_prop(RUIN_GATE, Vector2(6945, 356), 194, Color("#b6a09a"))
		_draw_atlas_prop(RUIN_PILLAR, Vector2(7178, 335), 116, Color("#bca69b"), true)
		_draw_atlas_prop(RUIN_GATE, Vector2(7567, 336), 198, Color("#b7a18a"), true)
	else:
		_draw_broken_arch(Vector2(7032, 371), 216.0, 86.0, 2, Color("#7e6d5d"))
		_draw_broken_arch(Vector2(7527, 362), 262.0, 126.0, 0, Color("#927b66"))


func _draw_atlas_prop(
	region: Rect2, base: Vector2, height: float, tint: Color, mirror: bool = false,
) -> void:
	var width := height * region.size.x / region.size.y
	draw_set_transform(base, 0.0, Vector2(-1.0 if mirror else 1.0, 1.0))
	draw_texture_rect_region(_ruins, Rect2(-width * 0.5, -height, width, height), region, tint)
	draw_set_transform(Vector2.ZERO)


func _draw_broken_arch(
	base: Vector2, height: float, radius: float, damage: int, tint: Color,
) -> void:
	var center := base - Vector2(0, height - radius)
	var border := radius * 0.24
	var inner := radius - border
	var rng := RandomNumberGenerator.new()
	rng.seed = 7238 + int(base.x)
	for side in [-1.0, 1.0]:
		var pillar_x: float = center.x + side * (radius - border * 0.45)
		var cap_width := border * rng.randf_range(1.52, 1.9)
		var pillar_top := center.y - border * 0.2
		if damage == 3 and side > 0:
			pillar_top += height * 0.22
		elif damage == 4 and side < 0:
			pillar_top += height * 0.12
		_draw_shaft(Vector2(pillar_x, base.y), pillar_top, cap_width, tint, rng)
		var capstone := Rect2(pillar_x - cap_width * 0.61, pillar_top - 4, cap_width * 1.22, 12)
		_draw_ragged_brick(capstone, rng, tint.lightened(0.12))

	const SEGMENTS := 17
	for index in SEGMENTS:
		if (damage == 2 and index < 7) or (damage == 3 and index > 10):
			continue
		if damage == 4 and index in [3, 4, 6, 7, 8, 9, 10, 11]:
			continue
		var a := PI + PI * index / SEGMENTS
		var b := PI + PI * (index + 1) / SEGMENTS
		var outside := radius + rng.randf_range(-0.7, 3.8)
		var shade := tint.lightened(rng.randf_range(0.08, 0.29))
		var joint := PackedVector2Array([
			center + Vector2.from_angle(a + 0.005) * inner,
			center + Vector2.from_angle(a + 0.007) * outside,
			center + Vector2.from_angle(lerpf(a, b, 0.48)) * (outside + 0.8),
			center + Vector2.from_angle(b - 0.007) * outside,
			center + Vector2.from_angle(b - 0.005) * inner,
		])
		_draw_stone(joint, shade)
		draw_line(joint[1], joint[2], shade.lightened(0.19), 0.7, true)
		draw_line(joint[0], joint[4], shade.darkened(0.21), 1.2, true)
		if index % 5 == 1 and damage != 4:
			_draw_vine(joint[2], rng.randf_range(12, 37), MOSS.darkened(0.13))

	_draw_rubble_cluster(base - Vector2(radius - border, 3), radius * 0.8, tint, rng)
	_draw_rubble_cluster(base + Vector2(radius + border * 0.37, -2), radius * 0.63, tint, rng)


func _draw_shaft(
	base: Vector2, top: float, width: float, tint: Color, rng: RandomNumberGenerator,
) -> void:
	var y := top
	while y < base.y - 5.0:
		var depth := minf(rng.randf_range(15, 28), base.y - y)
		var width_at_row := width * rng.randf_range(0.84, 1.03)
		var face := Rect2(base.x - width_at_row * 0.5, y, width_at_row, depth - 1.1)
		_draw_ragged_brick(face, rng, tint.lightened(rng.randf_range(-0.05, 0.23)))
		if depth > 10 and rng.randf() < 0.26:
			var crack := PackedVector2Array([
				face.position + Vector2(face.size.x * 0.35, 1),
				face.get_center() + Vector2(-2, -3), face.get_center() + Vector2(2, 0),
				face.get_center() + Vector2(0, 4),
			])
			draw_polyline(crack, tint.darkened(0.36), 0.9, true)
		y += depth


func _draw_aqueduct() -> void:
	var iron := Color("#444b53")
	var rust := Color("#75594b")
	if _cistern:
		_draw_broken_arch(Vector2(4228, 473), 272.0, 94.0, 3, Color("#4d555b"))
		_draw_broken_arch(Vector2(5680, 473), 291.0, 107.0, 2, Color("#50585e"))
		if _ruins:
			_draw_atlas_prop(RUIN_PILLAR, Vector2(6150, 465), 244, Color("#8291a0"), true)
	else:
		for x in range(int(AQUEDUCT_START), int(AQUEDUCT_END), 286):
			var base := Vector2(x, 472)
			var height := 311.0 + 16.0 * sin(float(x) * 0.011)
			var damage := 3 if x % 5 == 1 else 0
			_draw_broken_arch(base, height, 128.0, damage, Color("#706960"))

	for x in [4284.0, 5664.0]:
		var pivot := Vector2(x, 159)
		var pivot_mount := pivot + Vector2(-62, -35)
		var cable_end := pivot + Vector2(125, 45)
		draw_line(pivot_mount, pivot, iron, 4, true)
		draw_line(pivot, pivot + Vector2(34, 39), iron, 3, true)
		draw_line(pivot_mount + Vector2(9, -6), pivot + Vector2(4, 5), rust, 2, true)
		draw_circle(pivot, 8.0, iron.darkened(0.22), true, -1.0, true)
		draw_circle(pivot, 6.0, rust, false, 1.5, true)
		draw_circle(pivot, 2.0, rust.lightened(0.24), true, -1.0, true)
		var cable := PackedVector2Array()
		for step in 16:
			var t := float(step) / 15.0
			cable.append(pivot.lerp(cable_end, t) + Vector2(0.0, sin(t * PI) * 21.0))
		draw_polyline(cable, iron.darkened(0.25), 1.65, true)


func _draw_rubble_cluster(
	base: Vector2, span: float, tint: Color, rng: RandomNumberGenerator,
) -> void:
	var x := base.x - span * 0.5
	while x < base.x + span * 0.5:
		var width := rng.randf_range(7, 29)
		var height := width * rng.randf_range(0.2, 0.67)
		var face := Rect2(x, base.y - height, width, height)
		_draw_ragged_brick(face, rng, tint.lightened(rng.randf_range(-0.11, 0.23)))
		x += width * rng.randf_range(0.76, 1.18)


func _draw_lower_mist() -> void:
	var before_cistern := Rect2(-1000, 343, AQUEDUCT_START + 1000.0, 162)
	var hall := Rect2(FLOOD_END, 343, CRYPT_START - FLOOD_END, 162)
	var crypt := Rect2(CRYPT_START, 353, WORLD_LENGTH + 300.0 - CRYPT_START, 155)
	_gradient(self, before_cistern, Color("#3b2f3400"), Color("#211c26"))
	_gradient(self, hall, Color("#472b2300"), Color("#28202a"))
	_gradient(self, crypt, Color("#3a242700"), Color("#211a22"))


func _draw_water() -> void:
	var water_bounds := Rect2(AQUEDUCT_START, WATER_SURFACE, FLOOD_END - AQUEDUCT_START, 135.0)
	_gradient(_water, water_bounds, Color("#38627a48"), Color("#101725a6"))
	_water.draw_line(water_bounds.position, Vector2(water_bounds.end.x, WATER_SURFACE),
		Color("#a4ceed2e"), 0.85, true)
	for lane in 5:
		var spacing := 52.0 + float(lane) * 9.0
		var offset := float(lane) * 33.0
		var x := floorf((_ripple_left - offset) / spacing) * spacing + offset
		while x < _ripple_right:
			var pulse := x * 0.047 + _ripple_time * (0.79 + float(lane) * 0.13)
			var y := WATER_SURFACE + 3.0 + float(lane) * 11.0 + sin(pulse) * 1.7
			var drift := 8.0 * sin(pulse * 0.79)
			var line_start := clampf(x + drift, AQUEDUCT_START, FLOOD_END)
			var line_end := clampf(line_start + 9.0 + 15.0 * (0.5 + sin(pulse * 1.9) * 0.5),
				AQUEDUCT_START, FLOOD_END)
			var shine := Color(0.63, 0.82, 0.94, (0.21 - 0.032 * lane) * (0.67 + 0.33 * sin(pulse)))
			_water.draw_line(Vector2(line_start, y), Vector2(line_end, y), shine, 0.9, true)
			x += spacing

	for torch in CISTERN_TORCHES:
		if torch.x < _ripple_left - 50.0 or torch.x > _ripple_right + 50.0:
			continue
		for strip in 7:
			var wave := sin(_ripple_time * 1.38 + float(strip) * 1.88)
			var y := WATER_SURFACE + 6.0 + float(strip) * 7.0
			var x := torch.x + wave * (2.2 + float(strip) * 1.7)
			var width := 4.0 + (wave + 1.0) * 5.0 + float(strip) * 1.1
			var amber := Color(0.89, 0.62, 0.29, 0.19 * (1.0 - float(strip) / 8.0))
			_water.draw_line(Vector2(x - width, y), Vector2(x + width, y), amber, 1.2, true)


func _draw_torch(base: Vector2, elevation: float) -> void:
	var flame := base - Vector2(0, elevation)
	var socket := flame + Vector2(0, 8)
	var staff := Color("#514338")
	draw_rect(Rect2(socket.x - 2, socket.y + 3, 4, base.y - socket.y - 3), staff)
	draw_line(socket + Vector2(0, 12), base - Vector2(0, 3), Color("#9b6b4d73"), 1.0)
	draw_rect(Rect2(base.x - 6, base.y - 4, 12, 4), Color("#4e3d34"))
	_draw_glow(flame, 36.0, Color("#f3914f9b"))
	draw_colored_polygon(PackedVector2Array([
		socket + Vector2(-6, -2), socket + Vector2(6, -2),
		socket + Vector2(4, 4), socket + Vector2(-4, 4),
	]), Color("#9f7150"))
	draw_colored_polygon(PackedVector2Array([
		flame + Vector2(-3.4, 4.7), flame + Vector2(-4.2, 0.4),
		flame + Vector2(-0.8, -6.8), flame + Vector2(0.0, -10.7),
		flame + Vector2(4.3, -3.0), flame + Vector2(4.0, 2.3), flame + Vector2(1.7, 5.3),
	]), Color("#fab266"))
	draw_colored_polygon(_diamond(flame + Vector2(0, 1.2), 1.7, 3.7), Color("#f9dfac"))


func _draw_ledge(ledge: Rect2) -> void:
	var support := Rect2(ledge.position, Vector2(ledge.size.x, 515.0 - ledge.position.y))
	draw_rect(support, INK)
	if _stone:
		_draw_painted_ledge(ledge, support)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 16484 + int(ledge.position.x)
	var face := Rect2(ledge.position + Vector2(2, 7), ledge.size - Vector2(4, 7))
	_gradient(self, face, STONE, STONE.darkened(0.34))

	for row in range(0, ceili((ledge.size.y - 12.0) / 21.0)):
		var y := ledge.position.y + 12.0 + 21.0 * row
		var depth := minf(19.5, ledge.end.y - y)
		var x := ledge.position.x + 2.0
		while x < ledge.end.x - 4.0:
			var width := minf(rng.randf_range(24, 65), ledge.end.x - x - 1.0)
			var shade := STONE.lightened(rng.randf_range(0.07, 0.23)).darkened(float(row) * 0.075)
			_draw_ragged_brick(Rect2(x, y, width - 1.3, depth), rng, shade)
			x += width

	var cap_x := ledge.position.x
	while cap_x < ledge.end.x - 1.5:
		var span := minf(rng.randf_range(16, 35), ledge.end.x - cap_x)
		var cap := Rect2(cap_x, ledge.position.y, span - 0.65, rng.randf_range(9.0, 11.4))
		_draw_ragged_brick(cap, rng, BEVEL.lightened(rng.randf_range(0.12, 0.26)))
		draw_line(Vector2(cap.position.x + 0.7, ledge.position.y + 0.7),
			Vector2(cap.end.x - 0.4, ledge.position.y + 0.7), LIMESTONE, 1.25)
		cap_x += span

	for offset in range(19, int(ledge.size.x - 21), 43):
		var wear := ledge.position + Vector2(offset, rng.randf_range(1.4, 6))
		if rng.randf() < 0.6:
			_draw_vine(wear, rng.randf_range(7, 32), MOSS)
		if rng.randf() < 0.23:
			var clutter := Vector2(wear.x, ledge.position.y + 0.3)
			_draw_rubble_cluster(clutter, 13, BEVEL.darkened(0.22), rng)


func _draw_painted_ledge(ledge: Rect2, support: Rect2) -> void:
	var texture_size := _stone.get_size()
	var texture_scale := 4.3
	var height := minf(support.size.y, texture_size.y / texture_scale)
	var left := ledge.position.x
	var start := fposmod(left * 7.11 + 188.0, texture_size.x * 0.54)
	var wet := ledge.get_center().x >= AQUEDUCT_START and ledge.get_center().x < FLOOD_END
	while left < ledge.end.x - 0.01:
		var width := minf(ledge.end.x - left, (texture_size.x - start) / texture_scale)
		var source := Rect2(start, 0, width * texture_scale, height * texture_scale)
		var destination := Rect2(left, ledge.position.y, width, height)
		var left_pigment := _ledge_pigment(left, wet)
		var right_pigment := _ledge_pigment(destination.end.x, wet)
		if left_pigment.is_equal_approx(right_pigment):
			draw_texture_rect_region(_stone, destination, source, left_pigment)
		else:
			var uv := _rect_points(source)
			for index in uv.size():
				uv[index] /= texture_size
			draw_polygon(_rect_points(destination), PackedColorArray([
				left_pigment, right_pigment, right_pigment, left_pigment,
			]), uv, _stone)
		left += width
		start = 0.0

	var shade_top := ledge.position.y + height * 0.44
	_gradient(self, Rect2(ledge.position.x, shade_top, ledge.size.x, ledge.position.y + height - shade_top),
		Color("#291d2a00"), INK)
	var rim := Color("#e0b3846e")
	if wet:
		rim = Color("#b5d9ed8c")
	elif ledge.position.x >= CRYPT_START:
		rim = Color("#ead3bc8c")
	draw_line(ledge.position + Vector2(0.5, 0.6), Vector2(ledge.end.x - 0.5, ledge.position.y + 0.6), rim, 1.1)
	draw_line(ledge.position + Vector2(0.5, 1.0), Vector2(ledge.position.x + 0.5, support.end.y),
		Color("#2c2222ad"), 2.0)
	draw_line(Vector2(ledge.end.x - 0.5, ledge.position.y + 1.0),
		Vector2(ledge.end.x - 0.5, support.end.y), Color("#2c2222ad"), 2.0)


func _ledge_pigment(x: float, wet: bool) -> Color:
	if wet:
		return Color("#adbfcb")
	if x < FLOOD_END:
		return Color("#ebd5c6")
	var crypt_shade := smoothstep(CRYPT_TRANSITION.x, CRYPT_TRANSITION.y, x)
	return Color("#ecd1ba").lerp(Color("#c1a39e"), crypt_shade)


func _draw_ragged_brick(face: Rect2, rng: RandomNumberGenerator, tint: Color) -> void:
	if face.size.x < 7 or face.size.y < 5:
		draw_rect(face, tint)
		return
	var cut := minf(face.size.x, face.size.y) * 0.23
	var left := face.position.x
	var top := face.position.y
	var right := face.end.x
	var bottom := face.end.y
	var points := PackedVector2Array([
		Vector2(left, top + cut), Vector2(left + cut * 1.25, top),
		Vector2(right - cut * rng.randf_range(0.6, 1.4), top + rng.randf_range(0.0, 0.9)),
		Vector2(right, top + cut), Vector2(right - 0.45, bottom - cut),
		Vector2(right - cut, bottom), Vector2(left + cut * 0.48, bottom - 0.35),
		Vector2(left + 0.25, bottom - cut),
	])
	_draw_stone(points, tint)
	draw_line(points[1], points[2], tint.lightened(0.14), 0.7, true)
	draw_line(points[5], points[6], tint.darkened(0.24), 0.8, true)


func _draw_stone(points: PackedVector2Array, tint: Color, texture_opacity: float = 0.65) -> void:
	draw_colored_polygon(points, tint)
	if _stone == null:
		return
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var texture_size := _stone.get_size()
	var scale := minf(1.95, minf(texture_size.x / maxf(bounds.size.x, 1.0),
		texture_size.y / maxf(bounds.size.y, 1.0)))
	var slack := (texture_size - bounds.size * scale).max(Vector2.ZERO)
	var shift := Vector2(
		fposmod(bounds.position.x * 0.187 + bounds.position.y * 0.339, 1.0),
		fposmod(bounds.position.x * 0.231 - bounds.position.y * 0.111, 1.0),
	)
	var uv := PackedVector2Array()
	for point in points:
		uv.append((slack * shift + (point - bounds.position) * scale) / texture_size)
	var pigment := tint.lightened(0.52)
	pigment.a = texture_opacity
	draw_polygon(points, PackedColorArray([pigment]), uv, _stone)


static func draw_moving_slab(canvas: Node2D, slab: Rect2) -> void:
	canvas.draw_rect(slab, Color("#443729"))
	var masonry: Texture2D
	if ResourceLoader.exists(MASONRY_TEXTURE):
		masonry = load(MASONRY_TEXTURE) as Texture2D
	if masonry:
		var source := Rect2(769, 0, slab.size.x * 4.6, minf(74, masonry.get_height()))
		canvas.draw_texture_rect_region(masonry, slab, source, Color("#e5ba94"))
	canvas.draw_line(slab.position, Vector2(slab.end.x, slab.position.y), GOLD, 2.0, true)
	var rail := Rect2(slab.position + Vector2(0, slab.size.y - 6), Vector2(slab.size.x, 6))
	canvas.draw_rect(rail, Color("#302620"))
	canvas.draw_line(rail.position, rail.position + Vector2(rail.size.x, 0), COPPER, 1)
	for x in range(int(slab.position.x) + 11, int(slab.end.x) - 5, 18):
		canvas.draw_colored_polygon(_diamond(Vector2(x, slab.end.y - 3), 1.7, 1.1), GOLD)


func _draw_foreground_pillar(base: Vector2, height: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4843 + int(base.x)
	var top := base.y - height
	_draw_shaft(base, top + 7, 28, STONE.lightened(0.32), rng)
	var broken := PackedVector2Array([
		Vector2(base.x - 14, top + 10), Vector2(base.x - 13, top + 2),
		Vector2(base.x - 8, top - 7), Vector2(base.x + 3, top - 2),
		Vector2(base.x + 9, top - 6), Vector2(base.x + 13, top + 10),
	])
	_draw_stone(broken, BEVEL.darkened(0.21))
	for dy in [12.0, height * 0.41, height - 22.0, height - 11.0]:
		_draw_ragged_brick(Rect2(base.x - 17, top + dy, 34, 6), rng, BEVEL.darkened(0.22))
	_draw_vine(Vector2(base.x - 10, top + 8), height * 0.43, MOSS)


func _draw_vine(start: Vector2, length: float, color: Color) -> void:
	var trail := PackedVector2Array()
	for segment in 8:
		var height := segment * length / 7.0
		var sway := sin(float(segment) * 1.3 + start.x) * 5.0 * float(segment) / 7.0
		var point := start + Vector2(sway, height)
		trail.append(point)
		if segment % 2 == 0:
			draw_colored_polygon(PackedVector2Array([
				point, point + Vector2(3, -4), point + Vector2(8, -4), point + Vector2(4, 1),
			]), color)
		else:
			draw_colored_polygon(PackedVector2Array([
				point, point + Vector2(-4, -4), point + Vector2(-7, -4), point + Vector2(-3, 1),
			]), color.darkened(0.1))
	draw_polyline(trail, color, 1.3, true)


func _draw_sign(base: Vector2, label: String) -> void:
	var face := Rect2(base.x - 49, base.y - 43, 98, 24)
	draw_rect(Rect2(base.x - 3, base.y - 23, 6, 23), Color("#75634f"))
	_draw_stone(_rect_points(face.grow(2)), Color("#4f3d34"))
	draw_rect(face.grow(-2), Color("#3e332e"))
	draw_line(face.position + Vector2(2, 0), Vector2(face.end.x - 2, face.position.y), Color("#c6a274"), 1)
	for side in [-1, 1]:
		var stud: Vector2 = face.get_center() + Vector2(side * 44, 0)
		draw_colored_polygon(_diamond(stud, 1.0, 1.2), Color("#b18968"))
	_center_text(label, base + Vector2(0, -26), 89, 11, PAPER)


func _draw_checkpoint(base: Vector2, active: bool) -> void:
	var flame_color := GOLD if active else Color("#93966d")
	var center := base + Vector2(0, -33)
	if active:
		_draw_glow(center, 36, Color("#f5ab52a8"))
		_draw_glow(base + Vector2(0, -5), 22, Color("#f5a54b59"))
	draw_rect(Rect2(base.x - 13, base.y - 4, 26, 4), BEVEL)
	draw_rect(Rect2(base.x - 9, base.y - 8, 18, 4), STONE)
	draw_rect(Rect2(base.x - 2, base.y - 26, 4, 21), BEVEL)
	draw_colored_polygon(_diamond(center, 9, 13), INK)
	draw_colored_polygon(_diamond(center, 6, 10), flame_color)
	draw_colored_polygon(_diamond(center - Vector2(1, 2), 2, 3), PAPER)


func _draw_mural(base: Vector2, symbol: String, index: int, seen: bool) -> void:
	var stem_top := base + Vector2(0, -120)
	var face := _arch(stem_top, 59, 117)
	var carved := _arch(stem_top + Vector2(0, 5), 54, 112)
	var inset := _arch(stem_top + Vector2(0, 10), 46, 100)
	draw_colored_polygon(face, INK)
	_draw_stone(carved, Color("#756053"))
	draw_colored_polygon(inset, Color("#332c2b"))
	draw_rect(Rect2(base.x - 57, base.y - 6, 114, 6), BEVEL)
	draw_rect(Rect2(base.x - 54, base.y - 6, 108, 1), MOSS)
	draw_line(base + Vector2(-48, -62), base + Vector2(-48, -13), Color("#b49970"))
	draw_line(base + Vector2(48, -62), base + Vector2(48, -13), Color("#5c4b38"))
	var color := GOLD if seen else Color("#d8b887")
	var center := base + Vector2(0, -59)
	draw_circle(center, 25, Color("#bb95562c"), true, -1.0, true)
	if seen:
		_draw_glow(center, 29, Color("#e9a95f66"))
	draw_arc(center, 24, 0, TAU, 32, Color("#b49465"), 1, true)
	draw_arc(center, 21, 0, TAU, 32, Color("#75654d"), 1, true)
	_draw_symbol(symbol, center, color)
	_center_text(GameText.WORLD_MURAL_INDEX_FORMAT % (index + 1), base + Vector2(0, -91), 104, 10, color)
	_center_text(GameText.symbol_label(symbol), base + Vector2(0, -17), 104, 14, PAPER)


func _draw_symbol(symbol: String, at: Vector2, color: Color) -> void:
	match symbol:
		GameText.SYMBOL_SUN:
			draw_circle(at, 7, color, false, 1.5, true)
			for ray in 8:
				var axis := Vector2.from_angle(float(ray) * TAU / 8.0)
				draw_line(at + axis * 11, at + axis * 17, color, 1.5, true)
		GameText.SYMBOL_LEAF:
			var profile := PackedVector2Array([
				at + Vector2(-12, 12), at + Vector2(-11, 2), at + Vector2(-6, -7),
				at + Vector2(3, -12), at + Vector2(13, -14), at + Vector2(13, -4),
				at + Vector2(8, 5), at + Vector2(0, 10), at + Vector2(-12, 12),
			])
			draw_polyline(profile, color, 1.6, true)
			draw_line(at + Vector2(-14, 15), at + Vector2(7, -7), color, 1.6, true)
			draw_line(at + Vector2(-4, 5), at + Vector2(-5, -2), color, 1.2, true)
			draw_line(at + Vector2(0, 1), at + Vector2(7, 1), color, 1.2, true)
		GameText.SYMBOL_WAVE:
			for row in [-8, 0, 8]:
				var wave := PackedVector2Array()
				for step in 25:
					var x := float(step - 12)
					wave.append(at + Vector2(x * 1.24, row + sin(x * TAU / 12) * 2.8))
				draw_polyline(wave, color, 1.5, true)


func _draw_gate() -> void:
	var base := Vector2(_gate.get_center().x, _gate.end.y)
	var top := Vector2(base.x, _gate.position.y)
	var span := _gate.size.x / 2.0
	draw_colored_polygon(_arch(top - Vector2(0, 27), span + 33, _gate.size.y + 27), INK)
	_draw_stone(_arch(top - Vector2(0, 24), span + 29, _gate.size.y + 24), Color("#756052"))
	_draw_stone(_arch(top - Vector2(0, 12), span + 15, _gate.size.y + 12), Color("#49392f"), 0.40)
	draw_colored_polygon(_arch(top, span, _gate.size.y), Color("#2e2424"))
	for side in [-1, 1]:
		var column_x: float = base.x + side * (span + 19)
		var column := Rect2(column_x - 7, top.y + 24, 14, _gate.size.y - 24)
		_draw_stone(_rect_points(column), Color("#725944"))
		_draw_stone(_rect_points(Rect2(column_x - 12, base.y - 9, 24, 9)), Color("#69564a"))
		_draw_stone(_rect_points(Rect2(column_x - 12, top.y + 20, 24, 7)), Color("#82664e"))
		draw_line(column.position + Vector2(2, 6), column.position + Vector2(2, column.size.y - 7),
			Color("#c9a87e59"), 1.1, true)
		var torch := Vector2(column_x, top.y + 11)
		_draw_glow(torch, 29, Color("#ffc065a5"))
		draw_colored_polygon(_diamond(torch, 3, 6), GOLD)

	if _gate_open:
		draw_colored_polygon(_arch(top + Vector2(0, 5), span - 3, _gate.size.y - 5), Color("#482e31"))
		draw_colored_polygon(_arch(top + Vector2(0, 25), span - 8, _gate.size.y - 25), Color("#976049"))
		_draw_glow(base - Vector2(0, 28), 36, Color("#f6b260ac"))
		draw_rect(Rect2(base - Vector2(span, 4), Vector2(span * 2, 4)), GOLD)
	else:
		var leaf := _arch(top + Vector2(0, 2), span - 2, _gate.size.y - 2)
		_draw_stone(leaf, Color("#66483a"), 0.38)
		draw_line(top + Vector2(0, 3), base, Color("#d297598c"), 1.6)
		draw_line(top + Vector2(-3, 5), base - Vector2(3, 0), INK, 1)
		for offset in [-18, -9, 9, 18]:
			draw_line(top + Vector2(offset, 29), base + Vector2(offset, -3), Color("#4e382da4"), 1.0)
			draw_line(top + Vector2(offset + 1, 29), base + Vector2(offset + 1, -3), Color("#c88d5966"), 0.8)
		for y in [28, 66, 96]:
			draw_line(top + Vector2(-span + 2, y), top + Vector2(span - 2, y), Color("#8a634a"), 2)
			for rivet_x in [-18, -6, 6, 18]:
				draw_circle(top + Vector2(rivet_x, y), 0.85, Color("#d19e68"), true, -1.0, true)
		for offset in [-13, 0, 13]:
			var center := top + Vector2(offset, 54)
			draw_circle(center, 6, INK, true, -1, true)
			draw_colored_polygon(_diamond(center, 3, 4), GOLD)
	_center_text(GameText.WORLD_GATE_TITLE, top + Vector2(0, -9), 116, 10, PAPER)


func _draw_crypt_lantern(base: Vector2, lit: bool) -> void:
	var flame := base - Vector2(0, 66)
	if lit:
		draw_texture_rect(_lamplight, Rect2(base - Vector2(58, 13), Vector2(116, 25)), false,
			Color("#f7a35d98"))
		_draw_glow(flame, 46.0, Color("#f6a96b99"))
		_draw_glow(flame, 24.0, Color("#fac2768e"))
	else:
		_draw_glow(flame, 23.0, Color("#d1b5ad40"))

	_draw_stone(_rect_points(Rect2(base.x - 23, base.y - 8, 46, 8)), Color("#715653"))
	_draw_stone(_rect_points(Rect2(base.x - 16, base.y - 14, 32, 6)), Color("#896b64"))
	var pedestal := PackedVector2Array([
		base + Vector2(-12, -14), base + Vector2(-8, -43),
		base + Vector2(8, -43), base + Vector2(12, -14),
	])
	_draw_stone(pedestal, Color("#78615c"))
	draw_colored_polygon(_diamond(base - Vector2(0, 28), 4.2, 6.0),
		Color("#e5b284") if lit else Color("#ad928a"))
	_draw_stone(_rect_points(Rect2(base.x - 14, base.y - 48, 28, 6)), Color("#927169"))

	var cage := PackedVector2Array([
		flame + Vector2(-10, 17), flame + Vector2(-13, -9), flame + Vector2(-7, -15),
		flame + Vector2(7, -15), flame + Vector2(13, -9), flame + Vector2(10, 17),
	])
	var brass := Color("#bd8b6d") if lit else Color("#a38c85")
	draw_colored_polygon(cage, brass)
	var glass := PackedVector2Array([
		flame + Vector2(-8, 14), flame + Vector2(-10, -8), flame + Vector2(-5, -12),
		flame + Vector2(5, -12), flame + Vector2(10, -8), flame + Vector2(8, 14),
	])
	draw_colored_polygon(glass, Color("#a25b37") if lit else Color("#40373d"))
	draw_polyline(PackedVector2Array([cage[1], cage[2], cage[3], cage[4]]),
		brass.lightened(0.22), 1.2, true)
	for side in [-1.0, 1.0]:
		draw_line(flame + Vector2(side * 5.0, -12), flame + Vector2(side * 3.5, 14),
			brass.darkened(0.28), 1.1, true)
	draw_rect(Rect2(flame.x - 14, flame.y + 15, 28, 3), brass.darkened(0.29))
	draw_colored_polygon(_diamond(flame + Vector2(0, -17), 3.5, 4.0), brass)
	if lit:
		draw_colored_polygon(PackedVector2Array([
			flame + Vector2(-5, 6), flame + Vector2(-4, 0), flame + Vector2(0, -8),
			flame + Vector2(1, -3), flame + Vector2(4, -1), flame + Vector2(5, 5),
			flame + Vector2(2, 9), flame + Vector2(-2, 9),
		]), Color("#ffd08a"))
		draw_colored_polygon(_diamond(flame + Vector2(0, 4), 2.0, 4.8), Color("#fff1bf"))
	else:
		draw_colored_polygon(_diamond(flame + Vector2(0, 4), 1.7, 2.5), Color("#dac3b2"))


func _draw_crypt_embers() -> void:
	for base in _visible_lanterns:
		for spark in 5:
			var seed := base.x * 0.031 + float(spark) * 0.226
			var progress := fposmod(_ember_time * (0.36 + float(spark) * 0.026) + seed, 1.0)
			var drift := sin(progress * 4.8 + seed * 5.0) * (3.1 + progress * 10.0)
			var point := base + Vector2(drift, -79.0 - progress * 42.0)
			var color := Color(1.0, 0.72, 0.42, 0.83 * (1.0 - progress))
			_crypt_fx.draw_circle(point, lerpf(1.05, 0.32, progress), color, true, -1.0, true)


func _draw_crypt_seal() -> void:
	var base := Vector2(_crypt_seal.get_center().x, _crypt_seal.end.y)
	var top := Vector2(base.x, _crypt_seal.position.y)
	var span := _crypt_seal.size.x * 0.5
	var height := _crypt_seal.size.y
	draw_colored_polygon(_arch(top - Vector2(0, 32), span + 35, height + 32), INK)
	_draw_stone(_arch(top - Vector2(0, 28), span + 31, height + 28), Color("#664d4c"))
	_draw_stone(_arch(top - Vector2(0, 13), span + 17, height + 13), Color("#463637"), 0.49)
	draw_colored_polygon(_arch(top, span + 1, height), Color("#2f242a"))
	for side in [-1.0, 1.0]:
		var x: float = base.x + side * (span + 23.0)
		var column := Rect2(x - 6, top.y + 22, 12, height - 22)
		_draw_stone(_rect_points(column), Color("#765850"))
		_draw_stone(_rect_points(Rect2(x - 11, base.y - 9, 22, 9)), Color("#70544e"))
		_draw_stone(_rect_points(Rect2(x - 10, top.y + 23, 20, 5)), Color("#956e5a"))
		draw_line(column.position + Vector2(3, 8), column.position + Vector2(3, column.size.y - 9),
			Color("#c08d7277"), 1.15)

	if _crypt_seal_open:
		var passage := _arch(top + Vector2(0, 4), span - 3, height - 4)
		var hues := PackedColorArray()
		for point in passage:
			var warmth := clampf((point.y - top.y) / height, 0.0, 1.0)
			hues.append(Color("#4d3138").lerp(Color("#b2754b"), warmth))
		draw_polygon(passage, hues)
		_draw_glow(base - Vector2(0, 25), 39.0, Color("#fdab6489"))
		draw_line(base + Vector2(-span + 1, -1), base + Vector2(span - 1, -1), GOLD, 2)
	else:
		_draw_stone(_arch(top + Vector2(0, 2), span - 2, height - 2), Color("#5d423e"), 0.51)
		var center := top + Vector2(0, 51.0)
		draw_arc(center, 16.0, 0.0, TAU, 28, Color("#bc9178"), 1.0, true)
		draw_colored_polygon(_diamond(center, 8.0, 12.0), Color("#9a705c"))
		draw_line(top + Vector2(-span + 1, 76), top + Vector2(span - 1, 76), Color("#b5886c"), 1.1)
		draw_line(top + Vector2(0, 77), base - Vector2(0, 2), Color("#31262a"), 1.8)
	for index in _crypt_lanterns.size():
		var at := top + Vector2((float(index) - float(_crypt_lanterns.size() - 1) * 0.5) * 13.0, 11.0)
		var lit := _lit_crypt_lanterns.has(index)
		if lit:
			_draw_glow(at, 12.0, Color("#ffb671a0"))
		draw_colored_polygon(_diamond(at, 5.1, 6.0), INK)
		draw_colored_polygon(_diamond(at, 2.8, 3.7), GOLD if lit else Color("#9a7976"))
	_center_text(GameText.WORLD_SEAL_TITLE, top - Vector2(0, 10), 116, 10, PAPER)


func _draw_finish() -> void:
	var base := _finish
	var top := base + Vector2(0, -149)
	draw_colored_polygon(_arch(top, 62, 149), INK)
	_draw_stone(_arch(top + Vector2(0, 4), 57, 145), Color("#766052"))
	_draw_stone(_arch(top + Vector2(0, 13), 46, 136), Color("#433330"), 0.45)
	var threshold := _arch(top + Vector2(0, 23), 38, 126)
	var shades := PackedColorArray()
	for point in threshold:
		var depth := clampf((point.y - top.y - 23.0) / 126.0, 0.0, 1.0)
		shades.append(Color("#4c3233").lerp(Color("#a66d48"), depth))
	draw_polygon(threshold, shades)
	_draw_glow(base + Vector2(0, -37), 71, Color("#ed9b4fbb"))
	var center := base + Vector2(0, -62)
	draw_arc(center, 16, 0, TAU, 40, Color("#f3d096"), 0.95, true)
	draw_colored_polygon(_diamond(center, 7, 10), GOLD)
	_center_text(GameText.WORLD_EXIT_TITLE, base + Vector2(0, -124), 104, 11, PAPER)


func _draw_glow(center: Vector2, radius: float, color: Color) -> void:
	if _lamplight:
		var size := Vector2(radius * 2.0, radius * 2.0)
		draw_texture_rect(_lamplight, Rect2(center - size * 0.5, size), false, color)


func _center_text(label: String, baseline: Vector2, width: float, size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var left := baseline - Vector2(width * 0.5, 0)
	draw_string(font, left + Vector2(0, 1), label, HORIZONTAL_ALIGNMENT_CENTER, width, size, INK)
	draw_string(font, left, label, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)


static func _rect_points(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y),
	])


static func _diamond(center: Vector2, half_width: float, half_height: float) -> PackedVector2Array:
	return PackedVector2Array([
		center + Vector2(0, -half_height), center + Vector2(half_width, 0),
		center + Vector2(0, half_height), center + Vector2(-half_width, 0),
	])


static func _arch(top: Vector2, half_width: float, height: float) -> PackedVector2Array:
	var radius := minf(half_width, height * 0.44)
	var contour := PackedVector2Array([top + Vector2(-half_width, height)])
	for segment in 15:
		var angle := PI + PI * float(segment) / 14
		contour.append(top + Vector2(cos(angle) * half_width, radius + sin(angle) * radius))
	contour.append(top + Vector2(half_width, height))
	return contour


static func _gradient(canvas: Node2D, area: Rect2, top: Color, bottom: Color) -> void:
	canvas.draw_polygon(
		PackedVector2Array([
			area.position, Vector2(area.end.x, area.position.y),
			area.end, Vector2(area.position.x, area.end.y),
		]),
		PackedColorArray([top, top, bottom, bottom]),
	)


func _draw_skyline() -> void:
	var viewport_width := get_viewport_rect().size.x
	var canvas_width := maxf(_panorama_width, viewport_width)
	var view := Rect2(0.0, CITY_TOP, canvas_width, CITY_HEIGHT)
	if _city:
		_skyline.draw_texture_rect(_city, Rect2(0.0, CITY_TOP, _panorama_width, CITY_HEIGHT), false)
	else:
		_gradient(_skyline, view, Color("#524453"), Color("#b38665"))
	_gradient(_skyline, Rect2(0.0, 255.0, canvas_width, 237.0), Color("#28242d00"), Color("#28232cb3"))


func _draw_foreground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 788
	for x in range(-150, ceili(WORLD_LENGTH * 1.14 + 330), 149):
		var y := rng.randf_range(411, 462)
		var size := rng.randf_range(17, 43)
		var at := Vector2(x + rng.randf_range(-20, 43), y)
		_foreground.draw_colored_polygon(PackedVector2Array([
			at + Vector2(-size, size), at + Vector2(-size * 0.72, 8),
			at + Vector2(-size * 0.2, 6), at + Vector2(size * 0.21, -size * 0.37),
			at + Vector2(size * 0.58, -size * 0.28), at + Vector2(size, size),
		]), Color("#211b21b0"))
