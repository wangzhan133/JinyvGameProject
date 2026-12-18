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
	for spot in city._spots:
		var dest := Vector2i((spot.pos / STEP).round())
		var path := graph.get_id_path(origin, dest)
		_check(not path.is_empty(), "道路可达 " + spot.label)
		_check(city._nearest(Vector2(dest * STEP)).get("action") == spot.action, "可交互 " + spot.label)
	_check(graph.is_point_solid(Vector2i(Capital.base(Capital.GATES[0]).get_center()/STEP)), "正殿阻挡")
	var bridge := Vector2i((Capital.BRIDGE_CENTER-Capital.FEET)/STEP)
	_check(not graph.is_point_solid(bridge),"南城墙为桥面留出通道")
	for side in [-1,1]:
		_check(graph.is_point_solid(bridge+Vector2i(12*side,0)), "石栏阻挡 "+str(side))
		_check(graph.is_point_solid(bridge+Vector2i(58*side,0)), "桥外环城河不可通行 "+str(side))
	_check(city._nearest(Capital.GATES[1].at-Capital.FEET).is_empty(),"城门口不再提供出城交互")
	print("[check_capital] ", "PASS" if failures == 0 else "FAIL", " 入口 ", city._spots.size(), "，出生位 4")
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr("[FAIL] " + label)
		failures += 1
