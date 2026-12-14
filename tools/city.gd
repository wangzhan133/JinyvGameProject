extends Node2D
## 主城：鲸落港（Whale-Fall Harbor）
## 60x40 tile；12 栋建筑 + 钟楼 + 鲸骨喷泉 + 进化祭坛 + 南北两门。
## 布局见 游戏策划/鲸域-主城鲸落港规划v1.0.md

const UI := preload("res://tools/harbor_ui.gd")
const T := 16
const MAP_W := 60
const MAP_H := 40
const SPAWN := Vector2(28.5 * 16.0, 20.0 * 16.0)

var _hint: Label
var _toast: Label
var _btn: Button
var _pc_ui: Node
var _shop_ui: Node
var _font: Font
var _route: Label
var _toast_t := 0.0
var _spots: Array = []
var _spawn := SPAWN

# 建筑：tile = 左上角，size = 宽高（tile）
var BUILDINGS := [
	{"id": "council", "name": "航路公所", "tile": Vector2i(17, 3), "size": Vector2i(9, 5),
		"roof": Color(0.28, 0.38, 0.56), "wall": Color(0.88, 0.85, 0.76)},
	{"id": "watch", "name": "守潮哨站", "tile": Vector2i(32, 4), "size": Vector2i(7, 4),
		"roof": Color(0.22, 0.42, 0.44), "wall": Color(0.86, 0.83, 0.74)},
	{"id": "house1", "name": "渔火小院", "tile": Vector2i(4, 4), "size": Vector2i(6, 4),
		"roof": Color(0.54, 0.35, 0.26), "wall": Color(0.90, 0.86, 0.78)},
	{"id": "house2", "name": "晒网人家", "tile": Vector2i(45, 4), "size": Vector2i(6, 4),
		"roof": Color(0.58, 0.40, 0.30), "wall": Color(0.90, 0.86, 0.78)},
	{"id": "lab", "name": "潮生研究所", "tile": Vector2i(4, 11), "size": Vector2i(10, 6),
		"roof": Color(0.34, 0.34, 0.60), "wall": Color(0.90, 0.90, 0.92)},
	{"id": "ear", "name": "听潮居", "tile": Vector2i(16, 12), "size": Vector2i(6, 5),
		"roof": Color(0.42, 0.32, 0.52), "wall": Color(0.88, 0.84, 0.80)},
	{"id": "shop", "name": "潮汐杂货", "tile": Vector2i(35, 11), "size": Vector2i(8, 6),
		"roof": Color(0.78, 0.50, 0.24), "wall": Color(0.92, 0.86, 0.74)},
	{"id": "smith", "name": "铁砧铺", "tile": Vector2i(47, 11), "size": Vector2i(8, 6),
		"roof": Color(0.50, 0.30, 0.24), "wall": Color(0.82, 0.78, 0.72)},
	{"id": "home", "name": "安澜居", "tile": Vector2i(4, 20), "size": Vector2i(8, 6),
		"roof": Color(0.72, 0.60, 0.36), "wall": Color(0.92, 0.88, 0.80)},
	{"id": "herb", "name": "药草堂", "tile": Vector2i(16, 21), "size": Vector2i(6, 5),
		"roof": Color(0.36, 0.54, 0.34), "wall": Color(0.88, 0.86, 0.78)},
	{"id": "dock", "name": "深潜坞", "tile": Vector2i(34, 21), "size": Vector2i(9, 6),
		"roof": Color(0.24, 0.46, 0.52), "wall": Color(0.80, 0.78, 0.70)},
	{"id": "arena", "name": "涨潮竞技场", "tile": Vector2i(46, 20), "size": Vector2i(10, 7),
		"roof": Color(0.66, 0.28, 0.26), "wall": Color(0.84, 0.80, 0.72)},
	{"id": "house3", "name": "潮声小筑", "tile": Vector2i(4, 30), "size": Vector2i(6, 5),
		"roof": Color(0.56, 0.38, 0.28), "wall": Color(0.90, 0.86, 0.78)},
	{"id": "house4", "name": "盐工家", "tile": Vector2i(45, 30), "size": Vector2i(6, 5),
		"roof": Color(0.52, 0.36, 0.28), "wall": Color(0.90, 0.86, 0.78)},
]


func _ready() -> void:
	y_sort_enabled = true
	var dv := OS.get_environment("WL_SPAWN")
	if dv != "":
		var parts := dv.split(",")
		if parts.size() == 2:
			_spawn = Vector2(float(parts[0]), float(parts[1]))
	_setup_font()
	_build_ground()
	_build_props()
	_build_actors()
	_build_hud()
	if not GameState.return_message.is_empty():
		_show_toast(GameState.return_message, 5.5)
		GameState.return_message = ""


# ---------------------------------------------------------------- 地形

func _setup_font() -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
	f.font_weight = 600
	_font = f


func _make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	ts.add_physics_layer(0)
	var tex: Texture2D = load("res://assets/pixels/tiles3.png")

	var solid := TileSetAtlasSource.new()
	solid.texture = tex
	solid.texture_region_size = Vector2i(T, T)

	var flat := TileSetAtlasSource.new()
	flat.texture = tex
	flat.texture_region_size = Vector2i(T, T)

	for ty in 6:
		for tx in 4:
			solid.create_tile(Vector2i(tx, ty))
			flat.create_tile(Vector2i(tx, ty))

	ts.add_source(solid, 0)
	ts.add_source(flat, 1)

	var td := solid.get_tile_data(Vector2i(0, 1), 0)
	td.add_collision_polygon(0)
	td.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)
	]))

	return ts


func _goes_through(x: int, y: int) -> bool:
	if y == 2 and x >= 2 and x <= 57 and x != 28 and x != 29:
		return false
	if y == 37 and x >= 2 and x <= 57 and x != 28 and x != 29:
		return false
	if x == 2 and y >= 2 and y <= 37:
		return false
	if x == 57 and y >= 2 and y <= 37:
		return false
	return true


func _is_road(x: int, y: int) -> bool:
	if x >= 28 and x <= 29 and y >= 0: return true
	if y >= 18 and y <= 19 and x >= 3 and x <= 56: return true
	if y >= 8 and y <= 9 and x >= 3 and x <= 56: return true
	if y >= 27 and y <= 28 and x >= 3 and x <= 56: return true
	if x >= 14 and x <= 15 and y >= 3 and y <= 36: return true
	if x >= 43 and x <= 44 and y >= 3 and y <= 36: return true
	if x >= 24 and x <= 33 and y >= 14 and y <= 23: return true
	return false


func _floor_tile(x: int, y: int) -> Vector2i:
	if _is_road(x, y):
		return Vector2i(0, 1)
	var h := (x * 73856093 + y * 19349663) % 100
	if h < 0:
		h = -h
	if h < 4:
		return Vector2i(2, 0)
	elif h < 8:
		return Vector2i(3, 0)
	elif h < 40:
		return Vector2i(0, 0)
	elif h < 70:
		return Vector2i(1, 0)
	elif h < 85:
		return Vector2i(0, 3)
	else:
		return Vector2i(1, 3)


func _build_ground() -> void:
	var ts := _make_tileset()

	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = ts
	ground.z_index = -20
	for y in MAP_H:
		for x in MAP_W:
			ground.set_cell(Vector2i(x, y), 1, _floor_tile(x, y))
	add_child(ground)

	var walls := TileMapLayer.new()
	walls.name = "Walls"
	walls.tile_set = ts
	walls.z_index = -19
	for y in MAP_H:
		for x in MAP_W:
			if not _goes_through(x, y):
				walls.set_cell(Vector2i(x, y), 0, Vector2i(0, 1))
	add_child(walls)

	# 城外土路
	for y in [0, 1, 38, 39]:
		for x in [28, 29]:
			ground.set_cell(Vector2i(x, y), 1, Vector2i(1, 1))

	# 门口杂物（木箱，纯装饰）
	for c in [Vector2i(41, 17), Vector2i(42, 17), Vector2i(17, 26), Vector2i(18, 26),
			Vector2i(11, 26), Vector2i(52, 27)]:
		ground.set_cell(c, 1, Vector2i(1, 2))

	# 地图四边隐形墙
	_add_bounds()


func _add_bounds() -> void:
	var world := Vector2(MAP_W * T, MAP_H * T)
	var frames := [
		[Vector2(-4, world.y * 0.5), Vector2(8, world.y + 16)],
		[Vector2(world.x + 4, world.y * 0.5), Vector2(8, world.y + 16)],
		[Vector2(world.x * 0.5, -4), Vector2(world.x + 16, 8)],
		[Vector2(world.x * 0.5, world.y + 4), Vector2(world.x + 16, 8)],
	]
	for f in frames:
		var body := StaticBody2D.new()
		body.position = f[0]
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = f[1]
		cs.shape = rs
		body.add_child(cs)
		add_child(body)


# ---------------------------------------------------------------- 建筑

func _rect(pos: Vector2, size: Vector2, color: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([
		pos, pos + Vector2(size.x, 0), pos + size, pos + Vector2(0, size.y)
	])
	p.color = color
	return p


func _circle(center: Vector2, radius: float, color: Color, segs: int = 20) -> Polygon2D:
	var p := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in segs:
		var a := TAU * float(i) / float(segs)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	p.polygon = pts
	p.color = color
	return p


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	if _font:
		l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.07, 0.11, 0.95))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _make_building(b: Dictionary) -> Node2D:
	var root := Node2D.new()
	root.name = String(b["id"])
	var tile: Vector2i = b["tile"]
	var size: Vector2i = b["size"]
	var w := float(size.x * T)
	var h := float(size.y * T)
	root.position = Vector2(float(tile.x * T), float((tile.y + size.y) * T))

	var roof: Color = b["roof"]
	var wall: Color = b["wall"]

	# 落影
	root.add_child(_rect(Vector2(5, -h + 8), Vector2(w, h - 14), Color(0, 0, 0, 0.16)))

	# 墙身（下半 20px）
	var wall_h := 20.0
	root.add_child(_rect(Vector2(0, -wall_h), Vector2(w, wall_h), wall))
	root.add_child(_rect(Vector2(0, -3), Vector2(w, 3), Color(0, 0, 0, 0.16)))

	# 屋顶
	var roof_h := h - wall_h
	root.add_child(_rect(Vector2(0, -h), Vector2(w, roof_h), roof))
	root.add_child(_rect(Vector2(0, -h), Vector2(w, 4), roof.lightened(0.25)))
	root.add_child(_rect(Vector2(0, -h + roof_h - 3), Vector2(w, 3), roof.darkened(0.28)))

	# 瓦纹
	var wy := -h + 13.0
	while wy < -h + roof_h - 10.0:
		root.add_child(_rect(Vector2(4, wy), Vector2(w - 8, 1), roof.darkened(0.10)))
		wy += 9.0

	# 烟囱
	if w >= 90.0:
		var cx := w - 26.0
		root.add_child(_rect(Vector2(cx, -h + 5), Vector2(9, 15), Color(0.42, 0.32, 0.28)))
		root.add_child(_rect(Vector2(cx - 1, -h + 3), Vector2(11, 4), Color(0.30, 0.22, 0.20)))

	# 门
	var door_w := 18.0
	var dx := w * 0.5 - door_w * 0.5
	root.add_child(_rect(Vector2(dx - 2, -17), Vector2(door_w + 4, 17), Color(0.24, 0.18, 0.14)))
	root.add_child(_rect(Vector2(dx, -15), Vector2(door_w, 15), Color(0.40, 0.28, 0.18)))
	root.add_child(_rect(Vector2(dx + door_w - 4, -9), Vector2(2, 2), Color(0.88, 0.76, 0.40)))

	# 窗
	var win_color := Color(0.55, 0.76, 0.92)
	if w >= 110.0:
		root.add_child(_rect(Vector2(dx - 26, -16), Vector2(9, 8), Color(0.26, 0.20, 0.16)))
		root.add_child(_rect(Vector2(dx - 25, -15), Vector2(7, 6), win_color))
		root.add_child(_rect(Vector2(dx + door_w + 17, -16), Vector2(9, 8), Color(0.26, 0.20, 0.16)))
		root.add_child(_rect(Vector2(dx + door_w + 18, -15), Vector2(7, 6), win_color))
	elif w >= 80.0:
		root.add_child(_rect(Vector2(dx - 24, -16), Vector2(8, 8), Color(0.26, 0.20, 0.16)))
		root.add_child(_rect(Vector2(dx - 23, -15), Vector2(6, 6), win_color))

	# 门牌（名字，挂在屋顶上方）
	var plate := _label(String(b["name"]), 11, Color(0.98, 0.96, 0.90))
	plate.position = Vector2(0, -h - 17)
	plate.size = Vector2(w, 14)
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(plate)

	# 碰撞
	var body := StaticBody2D.new()
	body.position = Vector2(w * 0.5, -h * 0.5)
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(w - 6, h + 2)
	cs.shape = rs
	body.add_child(cs)
	root.add_child(body)

	return root


# ---------------------------------------------------------------- 地标

func _make_tower() -> Node2D:
	var root := Node2D.new()
	root.name = "Tower"
	var w := 4 * T
	var h := 4 * T
	root.position = Vector2(24 * T + w * 0.5, (14 + 4) * T)

	root.add_child(_circle(Vector2(3, -2), w * 0.52, Color(0, 0, 0, 0.16), 18))
	root.add_child(_rect(Vector2(-w * 0.5, -16), Vector2(w, 16), Color(0.62, 0.60, 0.56)))
	root.add_child(_rect(Vector2(-w * 0.34, -h + 6), Vector2(w * 0.68, h - 22), Color(0.82, 0.79, 0.72)))
	# 钟面
	root.add_child(_circle(Vector2(0, -h + 30), 11, Color(0.30, 0.26, 0.22), 16))
	root.add_child(_circle(Vector2(0, -h + 30), 9, Color(0.96, 0.92, 0.78), 16))
	root.add_child(_rect(Vector2(-1, -h + 21), Vector2(2, 10), Color(0.30, 0.26, 0.22)))
	root.add_child(_rect(Vector2(0, -h + 26), Vector2(6, 2), Color(0.30, 0.26, 0.22)))
	# 尖顶
	var spire := Polygon2D.new()
	spire.polygon = PackedVector2Array([
		Vector2(-w * 0.42, -h + 4), Vector2(w * 0.42, -h + 4), Vector2(0, -h - 18)
	])
	spire.color = Color(0.34, 0.44, 0.60)
	root.add_child(spire)
	# 鲸尾风向标
	root.add_child(_rect(Vector2(-2, -h - 24), Vector2(4, 8), Color(0.72, 0.70, 0.64)))

	var plate := _label("潮汐钟楼", 11, Color(1.0, 0.94, 0.70))
	plate.position = Vector2(-w * 0.5 - 6, -h - 48)
	plate.size = Vector2(w + 12, 14)
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(plate)
	return root


func _make_fountain() -> Node2D:
	var root := Node2D.new()
	root.name = "Fountain"
	var w := 4 * T
	root.position = Vector2(30 * T + w * 0.5, (20 + 4) * T)
	root.add_child(_circle(Vector2(2, 0), 31, Color(0, 0, 0, 0.16), 20))
	root.add_child(_circle(Vector2(0, -8), 31, Color(0.70, 0.68, 0.63), 20))
	root.add_child(_circle(Vector2(0, -8), 25, Color(0.32, 0.62, 0.82), 20))
	root.add_child(_circle(Vector2(-6, -14), 12, Color(0.50, 0.78, 0.94), 16))
	# 鲸尾雕塑
	var bone := Color(0.96, 0.94, 0.86)
	root.add_child(_rect(Vector2(-2, -40), Vector2(4, 32), bone))
	var fin_l := Polygon2D.new()
	fin_l.polygon = PackedVector2Array([
		Vector2(0, -40), Vector2(0, -22), Vector2(-15, -17), Vector2(-12, -34)
	])
	fin_l.color = bone
	root.add_child(fin_l)
	var fin_r := Polygon2D.new()
	fin_r.polygon = PackedVector2Array([
		Vector2(0, -40), Vector2(0, -22), Vector2(15, -17), Vector2(12, -34)
	])
	fin_r.color = bone
	root.add_child(fin_r)
	root.add_child(_circle(Vector2(-9, -45), 3, Color(0.70, 0.90, 1.0, 0.75), 8))
	root.add_child(_circle(Vector2(10, -43), 2, Color(0.70, 0.90, 1.0, 0.75), 8))

	var plate := _label("鲸骨喷泉", 10, Color(0.92, 0.96, 1.0))
	plate.position = Vector2(-31, -58)
	plate.size = Vector2(62, 13)
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(plate)

	var body := StaticBody2D.new()
	body.position = Vector2(0, -8)
	var cs := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 27.0
	cs.shape = circle
	body.add_child(cs)
	root.add_child(body)
	return root


func _make_altar() -> Node2D:
	var root := Node2D.new()
	root.name = "Altar"
	var w := 5 * T
	var h := 5 * T
	root.position = Vector2(16 * T + w * 0.5, (29 + 5) * T)
	root.add_child(_circle(Vector2(2, 0), w * 0.5, Color(0, 0, 0, 0.16), 20))
	root.add_child(_circle(Vector2(0, -8), w * 0.5, Color(0.66, 0.64, 0.60), 20))
	root.add_child(_circle(Vector2(0, -8), w * 0.36, Color(0.30, 0.32, 0.44), 20))
	root.add_child(_circle(Vector2(0, -10), w * 0.24, Color(0.44, 0.62, 0.86, 0.7), 18))
	# 中央晶石
	var gem := Polygon2D.new()
	gem.polygon = PackedVector2Array([
		Vector2(0, -46), Vector2(8, -34), Vector2(0, -22), Vector2(-8, -34)
	])
	gem.color = Color(0.62, 0.88, 1.0)
	root.add_child(gem)

	var plate := _label("进化祭坛", 11, Color(0.78, 0.92, 1.0))
	plate.position = Vector2(-w * 0.5, -h - 26)
	plate.size = Vector2(w, 14)
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(plate)

	var body := StaticBody2D.new()
	body.position = Vector2(0, -8)
	var cs := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 36.0
	cs.shape = circle
	body.add_child(cs)
	root.add_child(body)
	return root


# ---------------------------------------------------------------- 城门

func _make_gate(x_center: float, y_base: float, gate_name: String) -> Node2D:
	var root := Node2D.new()
	root.name = "Gate_" + gate_name
	root.position = Vector2(x_center, y_base)
	var pw := 10.0
	var ph := 46.0
	for side in [-1, 1]:
		root.add_child(_rect(Vector2(side * 22 - pw * 0.5, -ph), Vector2(pw, ph), Color(0.58, 0.56, 0.52)))
		root.add_child(_rect(Vector2(side * 22 - pw * 0.5 - 1, -ph - 3), Vector2(pw + 2, 4), Color(0.46, 0.44, 0.41)))
	root.add_child(_rect(Vector2(-30, -ph - 16), Vector2(60, 18), Color(0.40, 0.34, 0.30)))
	root.add_child(_rect(Vector2(-28, -ph - 14), Vector2(56, 3), Color(0.56, 0.48, 0.40)))

	var city := _label("鲸 落 港", 11, Color(1.0, 0.92, 0.62))
	city.position = Vector2(-30, -ph - 15)
	city.size = Vector2(60, 12)
	city.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(city)

	var tag := _label(gate_name, 10, Color(0.94, 0.92, 0.84))
	tag.position = Vector2(-30, -ph + 2)
	tag.size = Vector2(60, 12)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(tag)
	return root


# ---------------------------------------------------------------- 道具

func _make_lamp(pos: Vector2) -> Node2D:
	var root := Node2D.new()
	root.position = pos
	root.add_child(_rect(Vector2(-1, -20), Vector2(2, 20), Color(0.30, 0.28, 0.26)))
	root.add_child(_circle(Vector2(0, -22), 4, Color(1.0, 0.90, 0.55, 0.35), 10))
	root.add_child(_circle(Vector2(0, -22), 2, Color(1.0, 0.94, 0.72), 8))
	return root


func _make_bench(pos: Vector2) -> Node2D:
	var root := Node2D.new()
	root.position = pos
	root.add_child(_rect(Vector2(-11, -8), Vector2(22, 4), Color(0.52, 0.36, 0.24)))
	root.add_child(_rect(Vector2(-10, -11), Vector2(20, 3), Color(0.62, 0.44, 0.30)))
	root.add_child(_rect(Vector2(-10, -4), Vector2(2, 4), Color(0.34, 0.26, 0.20)))
	root.add_child(_rect(Vector2(8, -4), Vector2(2, 4), Color(0.34, 0.26, 0.20)))
	return root


func _make_signpost(pos: Vector2) -> Node2D:
	var root := Node2D.new()
	root.name = "Signpost"
	root.position = pos
	root.add_child(_rect(Vector2(-1, -22), Vector2(3, 22), Color(0.42, 0.30, 0.20)))
	root.add_child(_rect(Vector2(-16, -30), Vector2(32, 12), Color(0.66, 0.50, 0.32)))
	root.add_child(_rect(Vector2(-16, -30), Vector2(32, 2), Color(0.78, 0.62, 0.42)))
	var l := _label("城 图", 8, Color(0.26, 0.16, 0.08))
	l.position = Vector2(-16, -30)
	l.size = Vector2(32, 12)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(l)
	return root


func _make_npc(pos: Vector2, npc_name: String, body_color: Color) -> Node2D:
	var root := Node2D.new()
	root.position = pos
	root.add_child(_rect(Vector2(-2, -15), Vector2(5, 10), body_color))
	root.add_child(_rect(Vector2(-2, -19), Vector2(2, 4), Color(0.94, 0.82, 0.70)))
	root.add_child(_rect(Vector2(-5, -25), Vector2(10, 8), Color(0.94, 0.82, 0.70)))
	root.add_child(_rect(Vector2(-5, -27), Vector2(10, 3), Color(0.26, 0.22, 0.20)))
	var l := _label(npc_name, 8, Color(0.98, 0.95, 0.84))
	l.position = Vector2(-32, -42)
	l.size = Vector2(64, 11)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(l)
	return root


func _make_tree(tx: int, ty: int) -> Node2D:
	var root := Node2D.new()
	root.name = "Tree"
	root.position = Vector2(tx * T, ty * T)
	var crown := Sprite2D.new()
	var tex: Texture2D = load("res://assets/pixels/tiles3.png")
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(0, 4 * T, 2 * T, 2 * T)
	crown.texture = at
	crown.position = Vector2(T, 0)
	root.add_child(crown)
	root.add_child(_rect(Vector2(-3, 1), Vector2(6, 12), Color(0.44, 0.32, 0.20)))
	var body := StaticBody2D.new()
	body.position = Vector2(0, 10)
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(14, 10)
	cs.shape = rs
	body.add_child(cs)
	root.add_child(body)
	return root


# ---------------------------------------------------------------- 场景装配

func _plaza_frame() -> void:
	var x0 := 24.0 * T
	var y0 := 14.0 * T
	var w := 10.0 * T
	var h := 10.0 * T
	var lift := _rect(Vector2(x0, y0), Vector2(w, h), Color(1, 1, 1, 0.16))
	lift.z_index = -18
	add_child(lift)
	var c := Color(0.20, 0.17, 0.14, 0.45)
	for r in [
		_rect(Vector2(x0, y0), Vector2(w, 3), c),
		_rect(Vector2(x0, y0 + h - 3), Vector2(w, 3), c),
		_rect(Vector2(x0, y0), Vector2(3, h), c),
		_rect(Vector2(x0 + w - 3, y0), Vector2(3, h), c),
	]:
		r.z_index = -17
		add_child(r)


func _build_props() -> void:
	_plaza_frame()

	for b in BUILDINGS:
		add_child(_make_building(b))

	add_child(_make_tower())
	add_child(_make_fountain())
	add_child(_make_altar())
	add_child(_make_gate(28.5 * T + 8, 38.0 * T, "落潮门"))
	add_child(_make_gate(28.5 * T + 8, 5.0 * T, "望林门"))

	for p in [Vector2(25 * T, 15 * T), Vector2(32.5 * T, 15 * T),
			Vector2(25 * T, 22.5 * T), Vector2(32.5 * T, 22.5 * T)]:
		add_child(_make_lamp(p))
	add_child(_make_bench(Vector2(26 * T, 19.5 * T)))
	add_child(_make_bench(Vector2(31.5 * T, 19.5 * T)))
	add_child(_make_signpost(Vector2(23.5 * T, 21 * T)))

	for t in [Vector2i(11, 3), Vector2i(40, 3), Vector2i(54, 3),
			Vector2i(11, 30), Vector2i(23, 31), Vector2i(52, 30)]:
		add_child(_make_tree(t.x, t.y))

	add_child(_make_npc(Vector2(600, 286), "潮汐商人", Color(0.90, 0.70, 0.22)))
	add_child(_make_npc(Vector2(184, 286), "精灵仓库", Color(0.42, 0.56, 0.82)))

	_build_spots()
	_build_uis()


func _build_spots() -> void:
	_spots.clear()
	# 建筑门口
	for b in BUILDINGS:
		var tile: Vector2i = b["tile"]
		var size: Vector2i = b["size"]
		var door := Vector2((float(tile.x) + float(size.x) * 0.5) * T,
			(float(tile.y) + float(size.y) + 0.6) * T)
		var id := String(b["id"])
		match id:
			"shop":
				_spots.append({"pos": door, "label": "潮汐商店", "action": "shop"})
			"lab":
				_spots.append({"pos": door, "label": "精灵仓库", "action": "pc"})
			"home":
				_spots.append({"pos": door, "label": "进入安澜居", "action": "home"})
			"watch":
				_spots.append({"pos": door, "label": "查看出港告示", "action": "notice"})
			_:
				_spots.append({"pos": door, "label": String(b["name"]) + " · 未开放", "action": "locked"})

	_spots.append({"pos": Vector2(29 * T, 37.5 * T), "label": "南行 · 前往平原", "action": "plain"})
	_spots.append({"pos": Vector2(29 * T, 3 * T), "label": "北行 · 前往树林", "action": "forest"})
	_spots.append({"pos": Vector2(23.5 * T, 21 * T), "label": "查看城图", "action": "map"})
	_spots.append({"pos": Vector2(18.5 * T, 34.6 * T), "label": "查看进化条件", "action": "altar"})


func _build_uis() -> void:
	var pc := CanvasLayer.new()
	pc.name = "PcUI"
	pc.set_script(load("res://tools/pc_ui.gd"))
	add_child(pc)
	_pc_ui = pc

	var shop_ui := CanvasLayer.new()
	shop_ui.name = "ShopUI"
	shop_ui.set_script(load("res://tools/shop_ui.gd"))
	add_child(shop_ui)
	_shop_ui = shop_ui

	add_child(load("res://scenes/bag_ui.tscn").instantiate())


func _build_actors() -> void:
	add_child(_make_hero())

	var pet := CharacterBody2D.new()
	pet.name = "Pet"
	pet.position = _spawn + Vector2(-30, 10)
	pet.set_script(load("res://tools/pet.gd"))
	var ps := Sprite2D.new()
	ps.texture = load("res://assets/pixels/pet_watercat.png")
	pet.add_child(ps)
	pet.collision_layer = 0
	pet.collision_mask = 0
	add_child(pet)


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(preload("res://tools/hud.gd"))
	var top := UI.card(hud, Rect2(8, 6, 624, 24), Color("102335ee"), UI.EDGE)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint = UI.label(top, Rect2(10, 0, 305, 24), "", 11, UI.GOLD)
	_route = UI.label(top, Rect2(275, 0, 339, 24), "", 11, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_toast = UI.label(hud, Rect2(36, 267, 568, 44), "", 11, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_toast.add_theme_stylebox_override("normal", UI.box(Color("0c2234f5"), UI.EDGE))
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.hide()
	_btn = UI.button(hud, Rect2(222, 320, 196, 30), "", _on_button, true)
	_btn.hide()
	add_child(hud)


func _physics_process(delta: float) -> void:
	_toast_t = maxf(0.0, _toast_t - delta)
	_toast.visible = _toast_t > 0.0
	var near := _nearest($Player.position)
	_btn.visible = not near.is_empty()
	var key := InputConfig.primary_text("interact")
	if _btn.visible:
		_btn.text = "%s    %s" % [key, near.label]
	_hint.text = "鲸落港    能量币 %d    捕捉球 %d    图鉴 %d/%d" % [
		GameState.gold, GameState.balls, GameState.dex_count(), PetData.families().size()
	]
	_route.text = "↑ 树林    ↓ 平原     %s 交互    %s 行囊    Esc 菜单" % [key, InputConfig.primary_text("bag")]


func _unhandled_input(event: InputEvent) -> void:
	if InputConfig.pressed_event(event, "interact"):
		get_viewport().set_input_as_handled()
		_on_button()


func _nearest(pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var bd := 54.0
	for s in _spots:
		var d := pos.distance_to(s["pos"])
		if d < bd:
			bd = d
			best = s
	return best


func _do_action(action: String, _spot: Dictionary) -> void:
	match action:
		"shop":
			if _shop_ui:
				_shop_ui.call("toggle")
		"pc":
			if _pc_ui:
				_pc_ui.call("toggle")
		"plain":
			get_tree().change_scene_to_file("res://scenes/plain.tscn")
		"forest":
			get_tree().change_scene_to_file("res://scenes/forest.tscn")
		"home":
			get_tree().change_scene_to_file("res://scenes/home.tscn")
		"map":
			_show_toast("北门通往树林，南门通往平原。\n西边的潮生研究所可存取精灵，东边的潮汐商店可补给。", 6.0)
		"notice":
			_show_toast("每片野外有 6 只精灵，全部击败或捕捉即可领取探索奖励。\n%s 标记目标让伙伴留血，%s 朝鼠标方向投球。" % [
				InputConfig.primary_text("mark"), InputConfig.primary_text("catch")], 6.0)
		"altar":
			var active := GameState.pet_inst
			var next := PetData.next_evolution(active)
			if active.is_empty():
				_show_toast("精灵在 12 级和 24 级自动进化。出战的伙伴可以获得经验。", 5.0)
			elif next.is_empty():
				_show_toast("%s 已达到最终形态。" % active.form_name, 5.0)
			else:
				_show_toast("%s  Lv.%d   ·   经验 %d / %d\n达到 %d 级后会自动进化为%s。" % [
					active.form_name, active.level, active.exp, GameState.exp_need(), next.level, next.name], 5.0)
		"locked":
			_show_toast("这里还未开门。可到潮汐商店补给，或到潮生研究所整理精灵。", 3.0)


func _on_button() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		return
	var near := _nearest(player.position)
	if not near.is_empty():
		_do_action(String(near["action"]), near)


func _show_toast(text: String, dur: float) -> void:
	if _toast == null:
		return
	_toast.text = text
	_toast_t = dur
	_toast.visible = true


# ---------------------------------------------------------------- 玩家

func _make_hero() -> CharacterBody2D:
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.position = _spawn
	player.set_script(load("res://tools/hero.gd"))
	player.set("peaceful", true)
	var anim := AnimatedSprite2D.new()
	anim.name = "AnimatedSprite2D"
	player.add_child(anim)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(10, 6)
	shape.shape = rect
	shape.position = Vector2(0, 8)
	player.add_child(shape)
	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.enabled = true
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = MAP_W * T
	cam.limit_bottom = MAP_H * T
	cam.position = Vector2(0, -8)
	var zs := OS.get_environment("WL_ZOOM")
	if zs != "":
		cam.zoom = Vector2(float(zs), float(zs))
	player.add_child(cam)
	return player
