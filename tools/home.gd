extends Node2D
## 安澜居。北墙承载状态与建造工具，整片院内草地开放给玩家。

const Yard := preload("res://tools/world/yard.gd")
const T := Yard.CELL
const MAP_W := Yard.LOTS.x
const MAP_H := Yard.LOTS.y
const UI := preload("res://tools/harbor_ui.gd")
const Terrain := preload("res://tools/terrain.gd")
const Art := preload("res://tools/tide_art.gd")
signal row_changed(row: int)
const BUILD_TYPES := [
	{"id": "house", "name": Art.Cottage.STYLES[0]},
	{"id": "fence", "name": "栅栏"},
	{"id": "flower", "name": "花"},
	{"id": "tree", "name": "装饰树"},
	{"id": "farm", "name": "农田"}
]


var _build_mode := false
var _selected := 0
var _house_style := 0
var _ghost: Polygon2D
var _preview: Sprite2D
var _balance: Label
var _notice: Label
var _notice_left := 0.0
var _bar: Control
var _top: Control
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
	add_child(load("res://scenes/bag_ui.tscn").instantiate())
	_build_ui()
	for building in GameState.home_buildings:
		var cell := Vector2i(int(building.get("gx", 0)), int(building.get("gy", 0)))
		if Yard.LAND.has_point(cell) and not _occupied.has(cell):
			_spawn_building(building, cell)


func _build_map() -> void:
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.position = Yard.ORIGIN
	Terrain.prepare(ground)
	add_child(ground)
	for y in MAP_H:
		for x in MAP_W:
			var wall := x == 0 or y == 0 or x == MAP_W - 1 or y == MAP_H - 1
			Terrain.paint(ground, Vector2i(x, y), wall)
	_buildings_root = Node2D.new()
	_buildings_root.name = "Buildings"
	_buildings_root.visible = false
	add_child(_buildings_root)


func _make_player() -> void:
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.position = Yard.ORIGIN + Vector2(MAP_W * 0.5 * T, MAP_H * 0.6 * T)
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
	cam.limit_bottom = int(Yard.SIZE.y)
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
	_top = UI.card(layer, Rect2(8, 3, 495, 25), Color("112635ed"))
	DisplayConfig.adapt(_top, Vector2.ZERO)
	_top.add_to_group("wall_hud")
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balance = UI.label(_top, Rect2(8, 0, 187, 25), "", 11, UI.GOLD)
	_hint = UI.label(_top, Rect2(195, 0, 208, 25), "", 10, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_bar = Control.new()
	_bar.position = Vector2(8, 2)
	_bar.size = Vector2(624, 27)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DisplayConfig.adapt(_bar, Vector2(0.5, 0))
	_bar.add_to_group("wall_hud")
	layer.add_child(_bar)
	for i in BUILD_TYPES.size():
		var b := UI.button(_bar, Rect2(88 * i, 0, 86, 27),
			"%d  %s" % [i + 1, BUILD_TYPES[i].name], _select.bind(i), false, 11)
		var icon := Art.home_icon(BUILD_TYPES[i].id)
		b.icon = Art.region(icon, Rect2(icon.get_image().get_used_rect()))
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 21)
		b.add_theme_constant_override("h_separation", 4)
		_tool_btns.append(b)
	var help := UI.label(_bar, Rect2(440, 0, 116, 27), "左键放置   右键移除", 10, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	help.add_theme_stylebox_override("normal", UI.box(UI.INK, UI.EDGE, 2))
	UI.button(_bar, Rect2(558, 0, 66, 27), "B  完成", _toggle_build, true, 11)
	_manage = UI.button(_top, Rect2(411, 2, 81, 21), "", _farm_menu.open, true, 10)
	_notice = UI.label(layer, Rect2(69, 322, 502, 25), "", 11, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DisplayConfig.adapt(_notice, Vector2(.5, 1))
	_notice.hide()
	_notice.add_theme_stylebox_override("normal", UI.box(Color("102335ea"), UI.EDGE))
	_ghost = Polygon2D.new()
	_ghost.polygon = PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)])
	_ghost.z_index = 10
	_preview = Sprite2D.new()
	_preview.add_to_group("upright_preview")
	_preview.modulate.a = 0.72
	_ghost.add_child(_preview)
	add_child(_ghost)
	InputConfig.changed.connect(_update_hint)
	_update_hint()


func _update_hint() -> void:
	_top.visible = not _build_mode
	_manage.text = "农田管理"
	_balance.text = "安澜居   能量币 %d   潮露果 %d" % [GameState.gold, GameState.dewfruit]
	_ghost.visible = _build_mode
	_bar.visible = _build_mode
	var return_key := InputConfig.primary_text("map_return")
	_hint.text = "B 建造   %s 行囊   %s 照料   %s 回城" % [
		InputConfig.primary_text("bag"), InputConfig.primary_text("interact"), return_key]
	var selected: String = BUILD_TYPES[_selected].id
	_style_building(_preview, selected, "", _house_style if selected == "house" else 0)
	var house_button: Button = _tool_btns[0]
	var house := Art.home_icon("house",_house_style)
	house_button.text = "1  " + Art.Cottage.STYLES[_house_style]
	house_button.icon = Art.region(house, Rect2(house.get_image().get_used_rect()))
	house_button.tooltip_text = "选中后再次点击或按 1，切换宅院样式"
	var half := Vector2(Yard.footprint(Vector2i.ZERO, selected).size) * T * 0.5
	_ghost.polygon = PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
	for i in _tool_btns.size():
		var chosen := i == _selected
		_tool_btns[i].add_theme_color_override("font_color", UI.GOLD if chosen else UI.TEXT)
		_tool_btns[i].add_theme_stylebox_override("normal", UI.box(
			Color("244d52") if chosen else UI.INK, UI.GOLD if chosen else UI.EDGE))


func _toggle_build() -> void:
	_build_mode = not _build_mode
	_notice_left = 0.0
	_update_hint()


func _select(i: int) -> void:
	if i == 0 and _build_mode and _selected == 0:
		_house_style = (_house_style + 1) % Art.Cottage.STYLES.size()
	_selected = i
	_build_mode = true
	_notice_left = 0.0
	_update_hint()


func _unhandled_input(event: InputEvent) -> void:
	if GameState.bag_open or PauseMenu.is_open():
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
			_toggle_build()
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
	return Yard.cell_at(world)


## 只检查目标附近可能伸入的院落，即使满地都是田也不必在鼠标移动时遍历全场。
## 旧档农田若与加宽后的房屋重叠，两者的原始锚点都保留，操作时优先选中锚点。
func _occupant(plot: Rect2i) -> Vector2i:
	if _occupied.is_empty():
		return Vector2i(-1, -1)
	var edge := Yard.HOUSE_RADII
	for y in range(plot.position.y - edge.y, plot.end.y + edge.y):
		for x in range(plot.position.x - edge.x, plot.end.x + edge.x):
			var at := Vector2i(x, y)
			if _occupied.has(at) and plot.intersects(Yard.footprint(at, _occupied[at].get_meta("building").id)):
				return at
	return Vector2i(-1, -1)


func _can_build(cell: Vector2i) -> bool:
	var selected: String = BUILD_TYPES[_selected].id
	var plot := Yard.footprint(cell, selected)
	if not Yard.LAND.encloses(plot):
		return false
	if selected == "tree" and not Yard.grass_at(Yard.center(cell)):
		return false
	return _occupant(plot).x < 0


func _place(cell: Vector2i) -> void:
	if not _can_build(cell):
		if BUILD_TYPES[_selected].id == "tree" and not Yard.grass_at(Yard.center(cell)):
			_notify("树木只能种在院墙内的草地上。")
		elif BUILD_TYPES[_selected].id == "house":
			var area := Yard.footprint(cell, "house").size
			_notify("%s需要连续 %d × %d 格空地。" % [Art.Cottage.STYLES[_house_style],area.x,area.y])
		else:
			_notify("请在院墙内选择空地。")
		return
	var entry := {"id": BUILD_TYPES[_selected].id, "gx": cell.x, "gy": cell.y}
	if entry.id == "house" and _house_style > 0:
		entry.style = _house_style
	GameState.home_buildings.append(entry)
	if not GameState.save():
		GameState.home_buildings.pop_back()
		_notify("建造未能保存，已撤销放置。")
		return
	_spawn_building(entry, cell)
	Combat.cue("plant")
	if entry.id == "farm":
		_notify("农田已放置  ·  按 B 离开建造模式，点击农田播种")


func _remove(cell: Vector2i) -> void:
	if not Yard.LAND.has_point(cell):
		return
	if not _occupied.has(cell):
		cell = _occupant(Rect2i(cell, Vector2i.ONE))
	if not _occupied.has(cell):
		return
	var entry: Dictionary = _occupied[cell].get_meta("building")
	if not str(entry.get("crop", "")).is_empty():
		_notify("这块田里有作物，请先收获再移除。")
		return
	var index := GameState.home_buildings.find(entry)
	if index<0: return
	GameState.home_buildings.remove_at(index)
	if not GameState.save():
		GameState.home_buildings.insert(index,entry)
		_notify("移除未能保存，已保留原建筑。")
		return
	Combat.cue("knock")
	_occupied[cell].queue_free()
	_occupied.erase(cell)
	row_changed.emit(cell.y)


func _spawn_building(entry: Dictionary, cell: Vector2i) -> void:
	var sprite := Sprite2D.new()
	sprite.set_meta("building", entry)
	sprite.position = Yard.center(cell)
	var style = entry.get("style",0)
	# JSON 中的整数可能以浮点读回。旧档和未知样式仍能按默认房屋显示。
	if entry.id != "house" or typeof(style) not in [TYPE_FLOAT,TYPE_INT] \
			or style < 0 or style >= Art.Cottage.STYLES.size() or style != int(style):
		style = 0
	_style_building(sprite, str(entry.get("id", "fence")), str(entry.get("crop", "")), int(style))
	_buildings_root.add_child(sprite)
	_occupied[cell] = sprite
	row_changed.emit(cell.y)


func _style_building(sprite: Sprite2D, id: String, crop := "", style := 0) -> void:
	var visual := crop if id=="farm" and crop in ["growing","ripe"] else id
	if sprite.get_meta("yard_item","")==visual and sprite.get_meta("house_style",0)==style: return
	sprite.set_meta("yard_item", visual)
	if visual=="house" or sprite.has_meta("house_style"):
		sprite.set_meta("house_style",style)
	sprite.texture = Art.home_icon(visual,style)
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset = -Vector2(Art.home_anchor(visual,Vector2i(sprite.texture.get_size())))
	if sprite!=_preview and sprite.is_inside_tree():
		row_changed.emit(_cell_at(sprite.position).y)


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
			var d := (_player.position + Vector2(0, 8)).distance_to(Yard.center(cell))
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
	_notice.show()


func _process(delta: float) -> void:
	var cell := _cell_at(get_global_mouse_position())
	var pointer := get_viewport().get_mouse_position()
	_notice.position.y = 34 if pointer.y > 278 else 328
	var choosing_house := _build_mode and _selected == 0
	_notice.visible = _notice_left > 0.0 or choosing_house or (not _build_mode and _is_plot(cell))
	if _build_mode:
		_ghost.visible = get_viewport().gui_get_hovered_control() == null and Yard.LAND.has_point(cell)
		if _ghost.visible:
			_ghost.position = Yard.center(cell)
			_ghost.color = Color(1.0, 0.95, 0.5, 0.48) if _can_build(cell) else Color(1.0, 0.3, 0.2, 0.48)
	if _notice_left > 0.0:
		_notice_left -= delta
	elif choosing_house:
		_notice.text = "%s  %d / %d   ·   再按 1 或点击房屋切换样式   ·   占地 9 × 5 格" % [
			Art.Cottage.STYLES[_house_style], _house_style+1, Art.Cottage.STYLES.size()]
	elif not _build_mode and _is_plot(cell):
		var plot: Dictionary = _occupied[cell].get_meta("building")
		match plot.get("crop", ""):
			"growing":
				_notice.text = "生长中   ·   完成一次野外探索或赢下竞技场即可成熟"
			"ripe":
				_notice.text = "潮露果成熟了   ·   点击农田收获"
			_:
				_notice.text = "空闲农田   ·   点击花费 %d 能量币播种" % GameState.SEED_PRICE
