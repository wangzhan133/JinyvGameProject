extends Node2D
## 地形由固定种子生成；每次出港重新挑选可达的遭遇地点。

const Terrain := preload("res://tools/terrain.gd")

@export var map_w := 60
@export var map_h := 40
@export var encounter_seed := 0
var rng := RandomNumberGenerator.new()
var astar: AStarGrid2D
var field_name := ""
var monsters_left := 0
var _spawn_rng := RandomNumberGenerator.new()


func _unhandled_input(event: InputEvent) -> void:
	if InputConfig.pressed_event(event, "map_return"):
		get_tree().change_scene_to_file("res://scenes/city.tscn")


func _ground(world_seed: int) -> PackedByteArray:
	y_sort_enabled = true
	var ground: TileMapLayer = $Ground
	ground.z_index = -10
	Terrain.prepare(ground)
	var surface := Terrain.FOREST if field_name == "树林" else Terrain.GRASS
	rng.seed = world_seed
	var grid := PackedByteArray()
	grid.resize(map_w * map_h)
	for y in map_h:
		for x in map_w:
			var wall := x == 0 or y == 0 or x == map_w - 1 or y == map_h - 1
			grid[y * map_w + x] = 0 if wall else 1
			Terrain.paint(ground, Vector2i(x, y), Terrain.ROAD if wall else surface, wall)
	return grid


func _populate(grid: PackedByteArray, habitat: Array) -> void:
	# 玩家 / 宠物 / 相机
	var player: Node2D = $Player
	player.position = Vector2(map_w / 2 * 16, map_h / 2 * 16)
	var pet: Node2D = get_node_or_null("Pet")
	if pet and player:
		pet.position = player.position + Vector2(-30, 10)
	var cam: Camera2D = $Player/Camera2D
	if cam:
		cam.limit_left = 0
		cam.limit_top = 0
		cam.limit_right = map_w * 16
		cam.limit_bottom = map_h * 16

	# 寻路网格
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, map_w, map_h)
	astar.cell_size = Vector2i(16, 16)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()
	for y in map_h:
		for x in map_w:
			if grid[y * map_w + x] == 0:
				astar.set_point_solid(Vector2i(x, y), true)

	if encounter_seed == 0:
		_spawn_rng.randomize()
	else:
		_spawn_rng.seed = encounter_seed
	var anchor_cells: Array[Vector2i] = []
	var remaining := habitat.duplicate()
	while not remaining.is_empty():
		var kind: int = remaining.pop_at(_spawn_rng.randi_range(0, remaining.size() - 1))
		var pair := _find_pair(anchor_cells, player.position)
		if pair.is_empty():
			push_warning("没有找到可达的精灵刷新点")
			continue
		anchor_cells.append_array(pair)
		for cell in pair:
			var monster := _make_monster(Vector2(cell) * 16.0 + Vector2(8, 8), kind)
			monster.connect("resolved", _on_resolved)
			add_child(monster)
			monsters_left += 1


func _find_pair(used: Array[Vector2i], center: Vector2) -> Array[Vector2i]:
	var origin := Vector2i(center / 16.0)
	for attempt in 250:
		var cell := Vector2i(_spawn_rng.randi_range(3, map_w - 4), _spawn_rng.randi_range(4, map_h - 4))
		var offset := Vector2(cell) * 16.0 + Vector2(8, 8) - center
		if used.is_empty() and attempt < 140 and (absf(offset.x) > 265.0 or absf(offset.y) > 115.0):
			continue
		if not _spawn_valid(cell, origin, used):
			continue
		var step := 4 if _spawn_rng.randi_range(0, 1) else -4
		for diff in [Vector2i(step, 1), Vector2i(-1, step), Vector2i(-step, -1), Vector2i(1, -step)]:
			var second: Vector2i = cell + diff
			if _spawn_valid(second, origin, used):
				return [cell, second]
	return []


func _spawn_valid(cell: Vector2i, origin: Vector2i, used: Array[Vector2i]) -> bool:
	if cell.x < 3 or cell.y < 4 or cell.x >= map_w - 3 or cell.y >= map_h - 2:
		return false
	if astar.is_point_solid(cell) or cell.distance_to(origin) < 12.0:
		return false
	for other in used:
		if cell.distance_to(other) < 10.0:
			return false
	return not astar.get_id_path(origin, cell).is_empty()


func _on_resolved() -> void:
	if monsters_left <= 0:
		return
	monsters_left -= 1
	if monsters_left == 0:
		GameState.complete_outing(60, 4, "探索完成")


func _make_monster(pos: Vector2, ti: int = 0) -> CharacterBody2D:
	var monster := CharacterBody2D.new()
	monster.position = pos
	monster.set_script(load("res://tools/monster.gd"))
	monster.set("type_index", ti)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(10, 10)
	shape.shape = rect
	monster.add_child(shape)
	return monster
