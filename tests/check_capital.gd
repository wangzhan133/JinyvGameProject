extends SceneTree
## 使用人物的真实脚底碰撞盒验证主城所有入口与四人出生位。

const Capital := preload("res://tools/capital.gd")
const STEP := 4
var failures := 0


func _initialize() -> void:
	await process_frame
	root.get_node("GameState").sandbox = true
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	await physics_frame
	await physics_frame
	var city := current_scene
	var hero := city.get_node("Player") as CharacterBody2D
	hero.set_physics_process(false)
	var graph := AStarGrid2D.new()
	graph.region = Rect2i(Vector2i.ZERO, Vector2i(Capital.SIZE / STEP))
	graph.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	graph.update()
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = (hero.find_children("*", "CollisionShape2D", false, false)[0] as CollisionShape2D).shape
	query.exclude = [hero.get_rid()]
	var space := hero.get_world_2d().direct_space_state
	for y in graph.region.size.y:
		for x in graph.region.size.x:
			var cell := Vector2i(x, y)
			query.transform = Transform2D(0, Vector2(cell * STEP) + Capital.FEET)
			if not space.intersect_shape(query, 1).is_empty():
				graph.set_point_solid(cell, true)
	var origin := Vector2i(city._spawn / STEP)
	var world_script := load("res://tools/lan/world.gd")
	for offset: Vector2 in world_script.CITY_SPAWNS:
		var spawn := Vector2i(((city._spawn + offset) / STEP).round())
		_check(not graph.get_id_path(origin, spawn).is_empty(), "队友出生位 " + str(offset))
		_check(city._nearest(city._spawn + offset).is_empty(), "出生时远离交互点 " + str(offset))
	_check(city._spots.size() == 12 and city._nearest(city._spawn).is_empty(), "十二处地标和广场出生点")
	for spot in city._spots:
		var dest := Vector2i((spot.pos / STEP).round())
		var path := graph.get_id_path(origin, dest)
		_check(not path.is_empty(), "道路可达 " + spot.label)
		_check(city._nearest(Vector2(dest * STEP)).get("action") == spot.action, "可交互 " + spot.label)
	# 走得通还不够。验证不绕路就能走出四个方向，以及南门两侧的通道没有被墙角卡住。
	var start: Vector2 = city._spawn + Capital.FEET
	for gate in Capital.GATES:
		var end: Vector2 = gate.at * Capital.SCALE
		match gate.action:
			"plain", "forest":
				end.x = start.x
			"herb", "shop", "pc", "altar":
				end.y = start.y
			_:
				continue
		_clear_way(space, query, start, end, gate.title)
		_check(city._nearest(end - Capital.FEET).get("action") == gate.action, "沿直街交互 " + gate.title)
	for corner: Vector2 in [Vector2(624, 836), Vector2(893, 836)]:
		var turn := corner * Capital.SCALE
		var lane := Vector2(turn.x, start.y)
		var end := Vector2(268 if corner.x < 768 else 1304, 836) * Capital.SCALE
		_clear_way(space, query, lane, turn, "朱雀门侧路")
		_clear_way(space, query, turn, end, "沿城南街")
	_check(graph.is_point_solid(Vector2i(120, 22)), "北城墙阻挡")
	_check(graph.is_point_solid(Vector2i(120, 146)), "南城墙阻挡")
	_check(graph.is_point_solid(Vector2i(8, 88)) and graph.is_point_solid(Vector2i(232, 88)), "东西城墙阻挡")
	print("[check_capital] ", "PASS" if failures == 0 else "FAIL", " 入口 ", city._spots.size(), "，出生位 4")
	quit(1 if failures else 0)


func _clear_way(space: PhysicsDirectSpaceState2D, query: PhysicsShapeQueryParameters2D,
		start: Vector2, end: Vector2, label: String) -> void:
	query.transform = Transform2D(0, start)
	query.motion = end - start
	_check(space.intersect_shape(query, 1).is_empty() and space.cast_motion(query)[0] == 1.0,
		"直线路径 " + label)


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr("[FAIL] " + label)
		failures += 1
