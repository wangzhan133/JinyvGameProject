extends Node2D
## 逐行记录草地、沙滩和河道的分界。地表绘制与野怪选点共用同一组世界坐标。

const Art := preload("res://tools/tide_art.gd")
const Terrain := preload("res://tools/terrain.gd")
const SHEET := preload("res://assets/tide/riverbank.png")
const SHORE := preload("res://tools/riverbank.gdshader")
const HABITAT_MASK := 1 << 1
const GROUND_Z := -10
const BRIDGE := Rect2(28, 58, 1198, 427)
const REEDS := Rect2(58, 526, 334, 329)
const LOTUS := Rect2(469, 572, 344, 259)
const STONES := Rect2(870, 589, 346, 255)
const LOG := Rect2(57, 924, 350, 271)
const SHELLS := Rect2(473, 919, 342, 286)
const STAR := Rect2(891, 909, 312, 293)

enum Surface { GRASS, RIVER, BEACH, BRIDGE }

var banks: Array[Vector4] = []
var bridge: Rect2
var _props: Array[Vector2] = []
var _wading := PackedVector2Array()
var _phase := 0.0


func build(size: Vector2i) -> void:
	name = "Riverbank"
	z_index = 1 # 水面和岸边道具在角色下层，脚边涟漪在角色上层。
	var profile := Image.create_empty(1, size.y, false, Image.FORMAT_RGBAF)
	for y in size.y:
		var bank := _section(float(y) / size.y, size.x)
		banks.append(bank)
		profile.set_pixel(0, y, Color(bank.x, bank.y, bank.z, bank.w))
	var water := Sprite2D.new()
	water.z_index = GROUND_Z
	water.centered = false
	water.texture = ImageTexture.create_from_image(profile)
	water.scale.x = size.x
	var shader := ShaderMaterial.new()
	shader.shader = SHORE
	shader.set_shader_parameter("terrain", Terrain.SHEET)
	shader.set_shader_parameter("world_size", Vector2(size))
	water.material = shader
	add_child(water)
	_decorate(size)
	_build_boundaries()


func _process(delta: float) -> void:
	# 客机同样根据队员的实际脚底位置绘制，不需要同步额外特效。
	var had_ripples := not _wading.is_empty()
	_wading.clear()
	for actor in get_tree().get_nodes_in_group("player"):
		if actor.get_parent() != get_parent():
			continue
		var feet: Vector2 = actor.position + Vector2(0, 10)
		if actor.visible and surface_at(feet) == Surface.RIVER:
			_wading.append(feet)
	_phase = fmod(_phase + delta, 1.0)
	if had_ripples or not _wading.is_empty():
		queue_redraw()


func _draw() -> void:
	for feet in _wading:
		draw_set_transform(feet.round(), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 10, Color("65e4d98a"))
		draw_arc(Vector2.ZERO, 10, 0.05, PI - 0.05, 18, Color("dcfff7"), 2.3)
		var color := Color(0.8, 1.0, 1.0, 0.8 * (1.0 - _phase))
		draw_arc(Vector2.ZERO, 12.0 + _phase * 9.0, -0.8, 1.6, 16, color, 1.6)
		draw_arc(Vector2.ZERO, 12.0 + _phase * 9.0, 2.0, 3.9, 16, color, 1.6)


func _section(t: float, width: int) -> Vector4:
	# 河道在桥下收窄，两处河湾展开成沙洲。四条边各有轻微起伏。
	var bend := sin((t - 0.5) * TAU * 1.36)
	var center := width * (0.285 + 0.065 * bend * bend * bend)
	var radius := width * (0.051 + 0.014 * bend * bend)
	var left := center - radius + 3.0 * sin(t * 58.0) + 1.8 * sin(t * 119.0)
	var right := center + radius + 3.0 * sin(t * 72.0) + 1.7 * cos(t * 105.0)
	var west := 0.5 + 0.5 * cos((t - 0.36) * TAU * 2.25)
	var east := 0.5 + 0.5 * cos((t - 0.24) * TAU * 2.4)
	return Vector4(left - 18.0 - 68.0 * west * west + 4.0 * sin(t * 81.0), left,
		right, right + 20.0 + 81.0 * east * east + 4.0 * cos(t * 96.0))


func surface_at(point: Vector2) -> Surface:
	if bridge.has_point(point):
		return Surface.BRIDGE
	var bank := banks[clampi(floori(point.y), 0, banks.size() - 1)]
	if point.x < bank.x or point.x >= bank.w:
		return Surface.GRASS
	if point.x >= bank.y and point.x < bank.z:
		return Surface.RIVER
	return Surface.BEACH


func fits(point: Vector2, surface: Surface, half_size: Vector2) -> bool:
	# 检查脚下整块区域，避免生成点跨过水线、岸线或桥面。
	if bridge.grow_individual(half_size.x, half_size.y, half_size.x, half_size.y).has_point(point):
		return false
	for dy in [-half_size.y, 0.0, half_size.y]:
		if surface_at(point + Vector2(-half_size.x, dy)) != surface \
				or surface_at(point + Vector2(half_size.x, dy)) != surface:
			return false
	return true


func spawn_surface(point: Vector2) -> int:
	var surface := surface_at(point)
	if not fits(point, surface, Vector2(14, 11)):
		return -1
	if surface != Surface.GRASS:
		for prop in _props:
			if point.distance_squared_to(prop) < 22.0 * 22.0:
				return -1
	return surface


func _build_boundaries() -> void:
	# 只有野生灯水母和沙蟹碰到这层边界。玩家与出战伙伴可以涉水或过桥。
	var body := StaticBody2D.new()
	body.collision_layer = HABITAT_MASK
	body.collision_mask = 0
	var segments := PackedVector2Array()
	for i in 4:
		for y in range(0, banks.size() - 1, 4):
			var next := mini(y + 4, banks.size() - 1)
			segments.append(Vector2(banks[y][i], y))
			segments.append(Vector2(banks[next][i], next))
	var shore := CollisionShape2D.new()
	shore.shape = ConcavePolygonShape2D.new()
	shore.shape.segments = segments
	body.add_child(shore)
	var deck := CollisionShape2D.new()
	deck.shape = RectangleShape2D.new()
	deck.shape.size = bridge.size
	deck.position = bridge.get_center()
	body.add_child(deck)
	add_child(body)


func _prop(region: Rect2, center: Vector2, width: float, flip := false) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.z_index = GROUND_Z
	sprite.texture = Art.region(SHEET, region)
	sprite.scale = Vector2.ONE * width / region.size.x
	sprite.flip_h = flip
	sprite.position = center.round()
	add_child(sprite)
	return sprite


func _decorate(size: Vector2i) -> void:
	var mid := banks[size.y / 2]
	var span := roundf(mid.z - mid.y + 60.0)
	var center := Vector2((mid.y + mid.z) * 0.5, size.y * 0.5).round()
	var deck := Vector2(span, roundf(span * BRIDGE.size.y / BRIDGE.size.x))
	bridge = Rect2(center - deck * 0.5, deck)
	var shadow := _prop(BRIDGE, center + Vector2(2, 5), span)
	shadow.modulate = Color("14333f70")
	_prop(BRIDGE, center, span)
	# 每项为图集区域、纵向比例、距岸距离（正为西岸，负为东岸）、显示宽度。
	for item in [
		[REEDS, 0.078,  2, 26], [LOTUS, 0.12,  22, 21], [STONES, 0.166, -3, 27],
		[REEDS, 0.175, -13, 18], [SHELLS, 0.217, -55, 16], [LOG, 0.26, -79, 29],
		[LOTUS, 0.28,  15, 24], [STAR, 0.315, -24, 13], [SHELLS, 0.36,  44, 16],
		[REEDS, 0.415, -6, 26], [STONES, 0.42,  4, 23], [REEDS, 0.43,  12, 20],
		[REEDS, 0.59,  2, 24], [LOTUS, 0.62,  26, 18], [STAR, 0.622, -52, 12],
		[SHELLS, 0.677, -36, 19], [LOG, 0.72, -66, 26], [STONES, 0.732,  3, 26],
		[REEDS, 0.743,  15, 24], [LOTUS, 0.78, -18, 21], [STAR, 0.80,  37, 14],
		[SHELLS, 0.846,  64, 14], [REEDS, 0.885, -3, 28], [STONES, 0.94,  3, 28]
	]:
		var y := roundi(size.y * item[1])
		var bank := banks[y]
		var outside: bool = item[0] in [LOG, SHELLS, STAR]
		var west: bool = item[2] > 0
		var x: float = (bank.y if west else bank.z) + item[2] * (-1 if outside else 1)
		var sprite := _prop(item[0], Vector2(x, y), item[3], not west)
		_props.append(sprite.position)
