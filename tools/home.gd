extends Node2D
## 家园：草地院子 + 自由建造（放置 / 删除 / 存档）

const T := 16
const MAP_W := 40
const MAP_H := 22
const BUILD_TYPES := [
	{"id": "house", "name": "小木屋", "color": Color(0.58, 0.42, 0.28)},
	{"id": "fence", "name": "栅栏", "color": Color(0.72, 0.54, 0.32)},
	{"id": "flower", "name": "花", "color": Color(0.92, 0.5, 0.6)},
	{"id": "tree", "name": "装饰树", "color": Color(0.32, 0.62, 0.34)},
	{"id": "farm", "name": "农田", "color": Color(0.62, 0.5, 0.3)},
]

var _build_mode := false
var _selected := 0
var _ghost: Polygon2D
var _buildings_root: Node2D
var _occupied: Dictionary = {}
var _hint: Label
var _tool_btns: Array = []
var _player: CharacterBody2D


func _ready() -> void:
	_build_map()
	_make_player()
	_build_ui()
	for building in GameState.home_buildings:
		var cell := Vector2i(int(building.get("gx", 0)), int(building.get("gy", 0)))
		if _can_build(cell):
			_spawn_building(str(building.get("id", "fence")), cell)


func _build_map() -> void:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	ts.add_physics_layer(0)
	var src := TileSetAtlasSource.new()
	src.texture = load("res://assets/pixels/tiles3.png")
	src.texture_region_size = Vector2i(T, T)
	for ty in 6:
		for tx in 4:
			src.create_tile(Vector2i(tx, ty))
	ts.add_source(src, 0)
	var wall := src.get_tile_data(Vector2i(0, 1), 0)
	wall.add_collision_polygon(0)
	wall.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)
	]))
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = ts
	add_child(ground)
	for y in MAP_H:
		for x in MAP_W:
			var is_wall := x == 0 or y == 0 or x == MAP_W - 1 or y == MAP_H - 1
			if is_wall:
				ground.set_cell(Vector2i(x, y), 0, Vector2i(0, 1))
			else:
				ground.set_cell(Vector2i(x, y), 0, _floor_tile(x, y))
	_buildings_root = Node2D.new()
	_buildings_root.name = "Buildings"
	add_child(_buildings_root)


func _floor_tile(x: int, y: int) -> Vector2i:
	var h := (x * 73856093 + y * 19349663) % 100
	if h < 0:
		h = -h
	if h < 7:
		return Vector2i(2, 0)
	elif h < 14:
		return Vector2i(3, 0)
	elif h < 40:
		return Vector2i(1, 0)
	elif h < 70:
		return Vector2i(0, 0)
	else:
		return Vector2i(3, 3)


func _make_player() -> void:
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.position = Vector2(MAP_W * 0.5 * T, MAP_H * 0.6 * T)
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
	player.add_child(cam)
	add_child(player)
	_player = player


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HomeUI"
	add_child(layer)
	_hint = Label.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(8, 6)
	_hint.add_theme_font_size_override("font_size", 11)
	_hint.add_theme_color_override("font_color", Color(0.96, 0.96, 0.92))
	_hint.add_theme_constant_override("outline_size", 3)
	_hint.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.08, 0.95))
	layer.add_child(_hint)
	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.position = Vector2(8, 26)
	bar.size = Vector2(600, 26)
	layer.add_child(bar)
	for i in BUILD_TYPES.size():
		var b := Button.new()
		b.text = "%d %s" % [i + 1, BUILD_TYPES[i]["name"]]
		b.custom_minimum_size = Vector2(112, 24)
		b.add_theme_font_size_override("font_size", 11)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_select.bind(i))
		bar.add_child(b)
		_tool_btns.append(b)
	_ghost = Polygon2D.new()
	_ghost.polygon = PackedVector2Array([Vector2(-7, -7), Vector2(7, -7), Vector2(7, 7), Vector2(-7, 7)])
	_ghost.z_index = 10
	add_child(_ghost)
	InputConfig.changed.connect(_update_hint)
	_update_hint()


func _update_hint() -> void:
	if _hint == null:
		return
	_ghost.visible = _build_mode
	var return_key := InputConfig.primary_text("map_return")
	if _build_mode:
		var nm: String = BUILD_TYPES[_selected]["name"]
		_hint.text = "建造模式 · 当前：%s · 左键放置 · 右键删除 · 1-5 切换 · B 退出 · %s 回城" % [nm, return_key]
	else:
		_hint.text = "家园 · B 进入建造模式 · %s 回城" % return_key
	for i in _tool_btns.size():
		_tool_btns[i].modulate = Color(1, 1, 1) if (not _build_mode or i != _selected) else Color(1.0, 0.85, 0.4)


func _select(i: int) -> void:
	_selected = i
	_build_mode = true
	_update_hint()


func _unhandled_input(event: InputEvent) -> void:
	if InputConfig.pressed_event(event, "map_return"):
		get_tree().change_scene_to_file("res://scenes/city.tscn")
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode if event.physical_keycode else event.keycode
		if k == KEY_B:
			_build_mode = not _build_mode
			_update_hint()
		elif k >= KEY_1 and k <= KEY_5 and _build_mode:
			_selected = k - KEY_1
			_update_hint()
		return
	if not _build_mode:
		return
	if event is InputEventMouseButton and event.pressed:
		var world: Vector2 = get_canvas_transform().affine_inverse() * event.position
		var cell := _cell_at(world)
		if event.button_index == MOUSE_BUTTON_LEFT:
			_place(cell)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_remove(cell)


func _cell_at(world: Vector2) -> Vector2i:
	return Vector2i((world / T).floor())


func _can_build(cell: Vector2i) -> bool:
	return Rect2i(1, 1, MAP_W - 2, MAP_H - 2).has_point(cell) and not _occupied.has(cell)


func _place(cell: Vector2i) -> void:
	if not _can_build(cell):
		return
	var id := str(BUILD_TYPES[_selected]["id"])
	GameState.home_buildings.append({"id": id, "gx": cell.x, "gy": cell.y})
	_spawn_building(id, cell)
	GameState.save()


func _remove(cell: Vector2i) -> void:
	if not _occupied.has(cell):
		return
	for i in GameState.home_buildings.size():
		var entry: Dictionary = GameState.home_buildings[i]
		if int(entry.get("gx", -1)) == cell.x and int(entry.get("gy", -1)) == cell.y:
			GameState.home_buildings.remove_at(i)
			_occupied[cell].queue_free()
			_occupied.erase(cell)
			GameState.save()
			return


func _spawn_building(id: String, cell: Vector2i) -> void:
	var root := Node2D.new()
	root.position = Vector2(cell * T) + Vector2.ONE * T * 0.5
	_buildings_root.add_child(root)
	_occupied[cell] = root
	match id:
		"house":
			var body := Polygon2D.new()
			body.polygon = PackedVector2Array([
				Vector2(-7, -1), Vector2(7, -1), Vector2(7, 7), Vector2(-7, 7)
			])
			body.color = Color(0.58, 0.42, 0.28)
			root.add_child(body)
			var roof := Polygon2D.new()
			roof.polygon = PackedVector2Array([
				Vector2(-8, -1), Vector2(0, -10), Vector2(8, -1)
			])
			roof.color = Color(0.72, 0.3, 0.25)
			root.add_child(roof)
			var door := Polygon2D.new()
			door.polygon = PackedVector2Array([
				Vector2(-2, 3), Vector2(2, 3), Vector2(2, 7), Vector2(-2, 7)
			])
			door.color = Color(0.35, 0.24, 0.16)
			root.add_child(door)
		"fence":
			var post := Polygon2D.new()
			post.polygon = PackedVector2Array([
				Vector2(-1.5, -6), Vector2(1.5, -6), Vector2(1.5, 6), Vector2(-1.5, 6)
			])
			post.color = Color(0.72, 0.54, 0.32)
			root.add_child(post)
			var rail := Polygon2D.new()
			rail.polygon = PackedVector2Array([
				Vector2(-8, -3), Vector2(8, -3), Vector2(8, -1), Vector2(-8, -1)
			])
			rail.color = Color(0.65, 0.48, 0.28)
			root.add_child(rail)
		"flower":
			var stem := Polygon2D.new()
			stem.polygon = PackedVector2Array([
				Vector2(-0.8, 0), Vector2(0.8, 0), Vector2(0.8, 6), Vector2(-0.8, 6)
			])
			stem.color = Color(0.35, 0.62, 0.32)
			root.add_child(stem)
			var head := Polygon2D.new()
			var pts := PackedVector2Array()
			for i in 8:
				var a := TAU * float(i) / 8.0
				pts.append(Vector2(cos(a), sin(a)) * 3.0)
			head.polygon = pts
			head.color = Color(0.92, 0.5, 0.6)
			head.position = Vector2(0, -3)
			root.add_child(head)
		"tree":
			var trunk := Polygon2D.new()
			trunk.polygon = PackedVector2Array([
				Vector2(-2, 0), Vector2(2, 0), Vector2(2, 7), Vector2(-2, 7)
			])
			trunk.color = Color(0.5, 0.36, 0.24)
			root.add_child(trunk)
			var crown := Polygon2D.new()
			crown.polygon = PackedVector2Array([
				Vector2(-9, -2), Vector2(0, -13), Vector2(9, -2)
			])
			crown.color = Color(0.32, 0.62, 0.34)
			root.add_child(crown)
		"farm":
			var soil := Polygon2D.new()
			soil.polygon = PackedVector2Array([
				Vector2(-7, -5), Vector2(7, -5), Vector2(7, 7), Vector2(-7, 7)
			])
			soil.color = Color(0.62, 0.5, 0.3)
			root.add_child(soil)
			for i in 3:
				var row := Polygon2D.new()
				row.polygon = PackedVector2Array([
					Vector2(-5, -3 + i * 4), Vector2(5, -3 + i * 4),
					Vector2(5, -2 + i * 4), Vector2(-5, -2 + i * 4)
				])
				row.color = Color(0.5, 0.4, 0.24)
				root.add_child(row)
		_:
			var dot := Polygon2D.new()
			dot.polygon = PackedVector2Array([
				Vector2(-4, -4), Vector2(4, -4), Vector2(4, 4), Vector2(-4, 4)
			])
			dot.color = Color(0.7, 0.7, 0.7)
			root.add_child(dot)


func _process(_delta: float) -> void:
	if not _build_mode:
		return
	_ghost.visible = get_viewport().gui_get_hovered_control() == null
	var cell := _cell_at(get_global_mouse_position())
	_ghost.position = Vector2(cell.x * T + T * 0.5, cell.y * T + T * 0.5)
	_ghost.color = Color(1.0, 0.95, 0.5, 0.48) if _can_build(cell) else Color(1.0, 0.3, 0.2, 0.48)
