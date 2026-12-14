extends Node2D
## 家园：草地院子 + 自由建造（放置 / 删除 / 存档）

const T := 16
const MAP_W := 40
const MAP_H := 22
const UI := preload("res://tools/harbor_ui.gd")
const Terrain := preload("res://tools/terrain.gd")
const Art := preload("res://tools/tide_art.gd")
const BUILD_TYPES := [
	{"id": "house", "name": "小木屋", "width": 29},
	{"id": "fence", "name": "栅栏", "width": 17},
	{"id": "flower", "name": "花", "width": 15},
	{"id": "tree", "name": "装饰树", "width": 25},
	{"id": "farm", "name": "农田", "width": 17}
]


var _build_mode := false
var _selected := 0
var _ghost: Polygon2D
var _preview: Sprite2D
var _balance: Label
var _notice: Label
var _notice_left := 0.0
var _bar: Control
var _buildings_root: Node2D
var _occupied: Dictionary = {}
var _hint: Label
var _tool_btns: Array = []
var _player: CharacterBody2D
var _farm_menu: CanvasLayer
var _manage: Button


func _ready() -> void:
	_build_map()
	_make_player()
	_build_ui()
	for building in GameState.home_buildings:
		var cell := Vector2i(int(building.get("gx", 0)), int(building.get("gy", 0)))
		if _can_build(cell):
			_spawn_building(building, cell)


func _build_map() -> void:
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	Terrain.prepare(ground)
	add_child(ground)
	for y in MAP_H:
		for x in MAP_W:
			var wall := x == 0 or y == 0 or x == MAP_W - 1 or y == MAP_H - 1
			Terrain.paint(ground, Vector2i(x, y), Terrain.ROAD if wall else Terrain.GRASS, wall)
	_buildings_root = Node2D.new()
	_buildings_root.name = "Buildings"
	_buildings_root.y_sort_enabled = true
	add_child(_buildings_root)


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
	_farm_menu = preload("res://tools/farm_menu.gd").new()
	_farm_menu.name = "FarmMenu"
	add_child(_farm_menu)
	layer.name = "HomeUI"
	add_child(layer)
	var top := UI.card(layer, Rect2(7, 5, 626, 26), Color("112635ed"))
	DisplayConfig.adapt(top, Vector2(0.5, 0))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balance = UI.label(top, Rect2(8, 0, 255, 26), "", 11, UI.GOLD)
	_hint = UI.label(top, Rect2(240, 0, 376, 26), "", 11, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_bar = Control.new()
	_bar.position = Vector2(7, 36)
	_bar.size = Vector2(626, 33)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DisplayConfig.adapt(_bar, Vector2(0.5, 0))
	layer.add_child(_bar)
	for i in BUILD_TYPES.size():
		var b := UI.button(_bar, Rect2(126 * i, 0, 120, 33),
			"%d  %s" % [i + 1, BUILD_TYPES[i].name], _select.bind(i), false, 11)
		b.icon = Art.home_icon(BUILD_TYPES[i].id)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 25)
		b.add_theme_constant_override("h_separation", 7)
		_tool_btns.append(b)
	_manage = UI.button(layer, Rect2(502, 322, 131, 28), "", _farm_menu.open, true, 11)
	DisplayConfig.adapt(_manage, Vector2.ONE)
	_notice = UI.label(layer, Rect2(7, 322, 488, 28), "", 11, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	DisplayConfig.adapt(_notice, Vector2(0, 1))
	_notice.add_theme_stylebox_override("normal", UI.box(Color("102335ea"), UI.EDGE))
	_ghost = Polygon2D.new()
	_ghost.polygon = PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)])
	_ghost.z_index = 10
	_preview = Sprite2D.new()
	_preview.modulate.a = 0.72
	_ghost.add_child(_preview)
	add_child(_ghost)
	InputConfig.changed.connect(_update_hint)
	_update_hint()


func _update_hint() -> void:
	_manage.visible = not _build_mode
	_manage.text = "农田管理  " + InputConfig.primary_text("bag")
	_balance.text = "安澜居    能量币 %d    潮露果 %d" % [GameState.gold, GameState.dewfruit]
	_ghost.visible = _build_mode
	_bar.visible = _build_mode
	var return_key := InputConfig.primary_text("map_return")
	if _build_mode:
		_hint.text = "左键放置    右键删除    B 退出建造    %s 回港" % return_key
	else:
		_hint.text = "B 建造    点击农田或靠近按 %s 照料    %s 回港" % [
			InputConfig.primary_text("interact"), return_key]
	_style_building(_preview, BUILD_TYPES[_selected].id)
	for i in _tool_btns.size():
		var chosen := i == _selected
		_tool_btns[i].add_theme_color_override("font_color", UI.GOLD if chosen else UI.TEXT)
		_tool_btns[i].add_theme_stylebox_override("normal", UI.box(
			Color("244d52") if chosen else UI.INK, UI.GOLD if chosen else UI.EDGE))


func _select(i: int) -> void:
	_selected = i
	_build_mode = true
	_notice_left = 0.0
	_update_hint()


func _unhandled_input(event: InputEvent) -> void:
	if InputConfig.pressed_event(event, "bag"):
		get_viewport().set_input_as_handled()
		_farm_menu.open()
		return
	if InputConfig.pressed_event(event, "map_return"):
		get_tree().change_scene_to_file("res://scenes/city.tscn")
		return
	if not _build_mode and InputConfig.pressed_event(event, "interact"):
		_tend(_nearby_plot())
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode if event.physical_keycode else event.keycode
		if k == KEY_B:
			_build_mode = not _build_mode
			_notice_left = 0.0
			_update_hint()
		elif k >= KEY_1 and k <= KEY_5 and _build_mode:
			_select(k - KEY_1)
		return
	if event is InputEventMouseButton and event.pressed:
		var cell := _cell_at(get_canvas_transform().affine_inverse() * event.position)
		if _build_mode:
			if event.button_index == MOUSE_BUTTON_LEFT:
				_place(cell)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				_remove(cell)
		elif event.button_index == MOUSE_BUTTON_LEFT and _is_plot(cell):
			_tend(cell)


func _cell_at(world: Vector2) -> Vector2i:
	return Vector2i((world / T).floor())


func _can_build(cell: Vector2i) -> bool:
	return Rect2i(1, 1, MAP_W - 2, MAP_H - 2).has_point(cell) and not _occupied.has(cell)


func _place(cell: Vector2i) -> void:
	if not _can_build(cell):
		return
	var entry := {"id": BUILD_TYPES[_selected].id, "gx": cell.x, "gy": cell.y}
	GameState.home_buildings.append(entry)
	_spawn_building(entry, cell)
	GameState.save()
	if entry.id == "farm":
		_notify("农田已放置  ·  按 B 离开建造模式，点击农田播种")


func _remove(cell: Vector2i) -> void:
	if not _occupied.has(cell):
		return
	var entry: Dictionary = _occupied[cell].get_meta("building")
	if not str(entry.get("crop", "")).is_empty():
		_notify("这块田里有作物，请先收获再移除。")
		return
	GameState.home_buildings.erase(entry)
	_occupied[cell].queue_free()
	_occupied.erase(cell)
	GameState.save()


func _spawn_building(entry: Dictionary, cell: Vector2i) -> void:
	var sprite := Sprite2D.new()
	sprite.set_meta("building", entry)
	sprite.position = Vector2(cell * T) + Vector2.ONE * T * 0.5
	_style_building(sprite, str(entry.get("id", "fence")), str(entry.get("crop", "")))
	_buildings_root.add_child(sprite)
	_occupied[cell] = sprite


func _style_building(sprite: Sprite2D, id: String, crop := "") -> void:
	var width := 16.0
	for kind in BUILD_TYPES:
		if kind.id == id:
			width = float(kind.width)
			break
	sprite.texture = Art.home_icon(crop if crop in ["growing", "ripe"] else id)
	sprite.scale = Vector2.ONE * width / sprite.texture.get_width()
	sprite.offset.y = 7.0 / sprite.scale.y - sprite.texture.get_height() * 0.5


func _is_plot(cell: Vector2i) -> bool:
	return _occupied.has(cell) and _occupied[cell].get_meta("building").get("id") == "farm"


func _nearby_plot() -> Vector2i:
	var origin := _cell_at(_player.position + Vector2(0, 8))
	var nearest := Vector2i(-1, -1)
	var distance := 35.0
	for x in range(origin.x - 2, origin.x + 3):
		for y in range(origin.y - 2, origin.y + 3):
			var cell := Vector2i(x, y)
			if not _is_plot(cell):
				continue
			var d := _player.position.distance_to(Vector2(cell * T) + Vector2(8, 0))
			if d < distance:
				distance = d
				nearest = cell
	return nearest


func _tend(cell: Vector2i) -> void:
	if not _is_plot(cell):
		_notify("靠近农田再按交互键，或直接点击农田。")
		return
	var sprite: Sprite2D = _occupied[cell]
	var entry: Dictionary = sprite.get_meta("building")
	var index := GameState.home_buildings.find(entry)
	_notify(GameState.tend_farm(index))
	_style_building(sprite, "farm", str(entry.get("crop", "")))
	_update_hint()


func refresh_farms() -> void:
	for sprite in _buildings_root.get_children():
		var entry: Dictionary = sprite.get_meta("building")
		if entry.get("id") == "farm":
			_style_building(sprite, "farm", str(entry.get("crop", "")))
	_update_hint()


func _notify(text: String) -> void:
	_notice.text = text
	_notice_left = 2.4


func _process(delta: float) -> void:
	var cell := _cell_at(get_global_mouse_position())
	if _build_mode:
		_ghost.visible = get_viewport().gui_get_hovered_control() == null
		_ghost.position = Vector2(cell * T) + Vector2(8, 8)
		_ghost.color = Color(1.0, 0.95, 0.5, 0.48) if _can_build(cell) else Color(1.0, 0.3, 0.2, 0.48)
	if _notice_left > 0.0:
		_notice_left -= delta
	elif _build_mode:
		_notice.text = "1–5 选择建筑   ·   当前 " + str(BUILD_TYPES[_selected].name)
	elif _is_plot(cell):
		var plot: Dictionary = _occupied[cell].get_meta("building")
		match plot.get("crop", ""):
			"growing":
				_notice.text = "生长中   ·   完成一次野外探索或赢下竞技场即可成熟"
			"ripe":
				_notice.text = "潮露果成熟了   ·   点击农田收获"
			_:
				_notice.text = "空闲农田   ·   点击花费 %d 能量币播种" % GameState.SEED_PRICE
	else:
		_notice.text = "B 建造 → 5 农田 → 左键放置 → B 退出 → 点击农田播种（%d 币）" % GameState.SEED_PRICE
