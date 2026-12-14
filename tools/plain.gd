extends "res://tools/field.gd"

const Riverbank := preload("res://tools/riverbank.gd")
const Art := preload("res://tools/tide_art.gd")
const Surface := Riverbank.Surface
const JELLY := 5
const SANDCRAB := 6
const HABITATS := {JELLY: Surface.RIVER, SANDCRAB: Surface.BEACH}

@export var world_seed: int = 1234
var river := Riverbank.new()
var _surfaces: Dictionary[Vector2i, int] = {}
var _routes: Dictionary[int, AStarGrid2D] = {}


func _ready() -> void:
	generate()


func generate() -> void:
	field_name = "平原"
	var grid := _ground(world_seed)
	river.build(Vector2i(map_w, map_h) * 16)
	add_child(river)
	# 花树在平原四周形成路标，留出桥头和中央队伍出生区。
	for cell in [Vector2i(7, 8), Vector2i(29, 7), Vector2i(39, 15),
			Vector2i(53, 10), Vector2i(37, 34), Vector2i(52, 32)]:
		_place_prop(grid, cell, true)
	var stones := rng.randi_range(5, 8)
	for i in stones:
		var cell := Vector2i(rng.randi_range(4, map_w - 4), rng.randi_range(4, map_h - 4))
		_place_prop(grid, cell, false)

	_populate(grid, [[0, 0], [3, 1], [JELLY, SANDCRAB]])


func _suits_habitat(cell: Vector2i, kind: int) -> bool:
	if not _surfaces.has(cell):
		_surfaces[cell] = river.spawn_surface(Vector2(cell * 16) + Vector2(8, 8))
	return _surfaces[cell] == HABITATS.get(kind, Surface.GRASS)


func _make_monster(pos: Vector2, ti: int = 0) -> CharacterBody2D:
	var monster := super._make_monster(pos, ti)
	if ti in HABITATS and not Lan.is_guest():
		monster.collision_mask |= Riverbank.HABITAT_MASK
		# 巡逻、追击沿本族可行走的区域寻路，受击位移由实际岸线碰撞约束。
		if not _routes.has(ti):
			var nav := _new_grid()
			for y in map_h:
				for x in map_w:
					var cell := Vector2i(x, y)
					var point := Vector2(cell * 16) + Vector2(8, 8)
					if astar.is_point_solid(cell) or not river.fits(point, HABITATS[ti], Vector2(5, 5)):
						nav.set_point_solid(cell, true)
			_routes[ti] = nav
		monster.habitat_grid = _routes[ti]
	return monster


func _place_prop(grid: PackedByteArray, cell: Vector2i, tree: bool) -> void:
	if not Rect2i(0, 0, map_w, map_h).grow(-3).has_point(cell):
		return
	if absi(cell.x - map_w / 2) <= 5 and absi(cell.y - map_h / 2) <= 5:
		return
	var pos := Vector2(cell * 16)
	if not river.fits(pos, Surface.GRASS, Vector2(28, 24) if tree else Vector2(18, 18)):
		return
	for y in range(cell.y - 2, cell.y + 2):
		for x in range(cell.x - 2, cell.x + 2):
			if grid[y * map_w + x] == 0:
				return
	for y in range(cell.y - 1, cell.y + 1):
		for x in range(cell.x - 1, cell.x + 1):
			grid[y * map_w + x] = 0
	var body := StaticBody2D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var sprite := Sprite2D.new()
	sprite.flip_h = cell.x % 2 == 0
	if tree:
		sprite.texture = Art.home_icon("tree")
		sprite.scale = Vector2.ONE * 55.0 / sprite.texture.get_height()
		sprite.position.y = -19
	else:
		sprite.texture = Art.region(Riverbank.SHEET, Riverbank.STONES)
		sprite.scale = Vector2.ONE * 32.0 / Riverbank.STONES.size.x
	body.add_child(sprite)
	if tree or cell.x % 3 == 0:
		var flowers := Sprite2D.new()
		flowers.texture = Art.home_icon("flower")
		flowers.scale = Vector2.ONE * 19.0 / flowers.texture.get_width()
		flowers.position = Vector2(13 if sprite.flip_h else -13, 6)
		body.add_child(flowers)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 10)
	shape.shape = rect
	shape.position = Vector2(0, 3 if tree else 8)
	body.add_child(shape)
	add_child(body)
