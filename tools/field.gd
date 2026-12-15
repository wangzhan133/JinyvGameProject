extends Node2D
## 地形由固定种子生成；每次出城重新挑选可达的遭遇地点。

const Terrain := preload("res://tools/terrain.gd")

@export var map_w := 60
@export var map_h := 40
@export var encounter_seed := 0
var rng := RandomNumberGenerator.new()
var astar: AStarGrid2D
var field_name := ""
var monsters_left := 0
var marked_monster: Node # 房主在其他区域时保存本图的协作标记。
var _spawn_rng := RandomNumberGenerator.new()
var _habitat: Array = []
var hunt_name := ""
var hunt_started := false
var _hunt_type := -1
var _hunt_effect := ""


func _unhandled_input(event: InputEvent) -> void:
	if PauseMenu.is_open() or Lan.typing():
		return
	if InputConfig.pressed_event(event, "map_return"):
		if Lan.active:
			Lan.travel("city")
		else:
			get_tree().change_scene_to_file("res://scenes/city.tscn")
	elif not hunt_name.is_empty() and not hunt_started and InputConfig.pressed_event(event, "interact"):
		if Lan.is_guest():
			Lan.send_action("hunt", Vector2.ZERO)
		else:
			_start_hunt()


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


func setup_player() -> void:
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


func _populate(grid: PackedByteArray, groups: Array) -> void:
	setup_player()
	var player: Node2D = $Player
	# 寻路网格
	astar = _new_grid()
	for y in map_h:
		for x in map_w:
			if grid[y * map_w + x] == 0:
				astar.set_point_solid(Vector2i(x, y), true)

	if Lan.is_guest():
		return
	if encounter_seed == 0:
		_spawn_rng.randomize()
	else:
		_spawn_rng.seed = encounter_seed
	var anchor_cells: Array[Vector2i] = []
	_habitat.clear()
	var remaining := groups.duplicate()
	while not remaining.is_empty():
		var kinds: Array = remaining.pop_at(_spawn_rng.randi_range(0, remaining.size() - 1))
		var pair := _find_pair(anchor_cells, player.position, kinds)
		if pair.is_empty():
			push_warning("没有找到可达的精灵刷新点")
			continue
		anchor_cells.append_array(pair)
		for i in pair.size():
			var kind: int = kinds[i]
			if kind not in _habitat:
				_habitat.append(kind)
			var monster := _make_monster(Vector2(pair[i]) * 16.0 + Vector2(8, 8), kind)
			monster.connect("resolved", _on_resolved)
			add_child(monster)
			monsters_left += 1


func _new_grid() -> AStarGrid2D:
	var nav := AStarGrid2D.new()
	nav.region = Rect2i(0, 0, map_w, map_h)
	nav.cell_size = Vector2i(16, 16)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	nav.update()
	return nav


func _suits_habitat(_cell: Vector2i, _kind: int) -> bool:
	return true


func _find_pair(used: Array[Vector2i], center: Vector2, kinds: Array) -> Array[Vector2i]:
	var origin := Vector2i(center / 16.0)
	# 河岸只有少量合法的配对位置。无放回地抽取，避免因随机重试耗尽而少刷。
	var nearby: Array[Vector2i] = []
	var distant: Array[Vector2i] = []
	for y in range(4, map_h - 3):
		for x in range(3, map_w - 3):
			var cell := Vector2i(x, y)
			if not _suits_habitat(cell, kinds[0]):
				continue
			var offset := Vector2(cell * 16) + Vector2(8, 8) - center
			if used.is_empty() and absf(offset.x) <= 265.0 and absf(offset.y) <= 115.0:
				nearby.append(cell)
			else:
				distant.append(cell)
	for pool in [nearby, distant]:
		while not pool.is_empty():
			var cell: Vector2i = pool.pop_at(_spawn_rng.randi_range(0, pool.size() - 1))
			if not _spawn_valid(cell, origin, used):
				continue
			var step := 4 if _spawn_rng.randi_range(0, 1) else -4
			for diff in [Vector2i(step, 1), Vector2i(-1, step), Vector2i(-step, -1), Vector2i(1, -step)]:
				var second: Vector2i = cell + diff
				if _suits_habitat(second, kinds[1]) and _spawn_valid(second, origin, used):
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
		if Lan.active:
			Lan.team_reward(self, false, true)
		else:
			GameState.complete_field()
		if Lan.can_hunt(self):
			_offer_hunt()


func _offer_hunt() -> void:
	var types := preload("res://tools/monster.gd").TYPES
	var effects := preload("res://tools/combat/trial_rules.gd").AFFIXES
	_hunt_type = _habitat[_spawn_rng.randi_range(0, _habitat.size() - 1)]
	_hunt_effect = effects[_spawn_rng.randi_range(0, effects.size() - 1)]
	var form := PetData.get_form(types[_hunt_type].family, 1)
	hunt_name = "%s · %s" % [_hunt_effect, form.name]


func _hunt_spawn(center: Vector2) -> Vector2:
	# 从玩家身边一圈可达的格子中选择出生点，避免靠墙时把目标刷到地图外。
	var origin := Vector2i(map_w / 2, map_h / 2)
	var start_angle := _spawn_rng.randf_range(0.0, TAU)
	for radius in [165.0, 130.0, 210.0]:
		for step in 24:
			var pos: Vector2 = center + Vector2.from_angle(start_angle + step * TAU / 24.0) * radius
			var cell := Vector2i((pos / 16.0).floor())
			if not astar.region.grow(-2).has_point(cell) or cell.y < 4 or astar.is_point_solid(cell):
				continue
			if _suits_habitat(cell, _hunt_type) and not astar.get_id_path(origin, cell).is_empty():
				return Vector2(cell * 16) + Vector2(8, 8)
	# 距栖息地较远时，优先选靠近玩家的合适地点，不能在草地保底生成水生精灵。
	var best := Vector2.INF
	var best_distance := INF
	for y in range(4, map_h - 2):
		for x in range(2, map_w - 2):
			var cell := Vector2i(x, y)
			if not _suits_habitat(cell, _hunt_type) or astar.is_point_solid(cell):
				continue
			var pos := Vector2(cell * 16) + Vector2(8, 8)
			var distance := absf(pos.distance_to(center) - 165.0)
			if distance < best_distance and not astar.get_id_path(origin, cell).is_empty():
				best = pos
				best_distance = distance
	return best


func _start_hunt(hero: Node = null) -> void:
	if not hero:
		hero = get_node_or_null("Player")
	if not hero or hero.hp <= 0 or hunt_started or _hunt_type not in _habitat or monsters_left != 0:
		return
	var point := _hunt_spawn(hero.position)
	if point == Vector2.INF:
		return
	hunt_started = true
	var opponent := _make_monster(point, _hunt_type)
	_hunt_type = -1
	opponent.is_hunt = true
	opponent.affix = _hunt_effect
	opponent.connect("resolved", _hunt_complete, CONNECT_ONE_SHOT)
	monsters_left = 1
	add_child(opponent)
	opponent.prepare_elite({"hp": 3.6, "power": 1.5, "speed": 1.25})


func _hunt_complete() -> void:
	monsters_left = 0
	hunt_name = ""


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
