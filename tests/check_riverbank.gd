extends SceneTree
## Godot --headless --path . --script res://tests/check_riverbank.gd
## 在真实场景中检查地表、成组刷新、追猎和物理边界，测试只使用内存存档。

const Surface := preload("res://tools/riverbank.gd").Surface
const EXPECTED := {"jelly": Surface.RIVER, "sandcrab": Surface.BEACH}
var _plain: PackedScene
var _checks := 0
var _failed := 0


func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.sandbox = true
	gs._restore({"caught": [], "hunts_unlocked": true})
	_plain = load("res://scenes/plain.tscn")
	var seen := {"jelly": {}, "sandcrab": {}}
	for n in range(1, 65):
		var field := _field(_plain, n)
		var kinds := {}
		var origin := Vector2i(field.get_node("Player").position / 16)
		var valid: bool = field.monsters_left == 6
		for m in get_nodes_in_group("monsters"):
			var cell := Vector2i(m.position / 16)
			var surface: int = field.river.surface_at(m.position)
			valid = valid and surface == EXPECTED.get(m.family_id, Surface.GRASS)
			valid = valid and cell.distance_to(origin) >= 12 and not field.astar.get_id_path(origin, cell).is_empty()
			if m.family_id in EXPECTED:
				valid = valid and not kinds.has(m.family_id)
				seen[m.family_id][cell] = true
			kinds[m.family_id] = m.type_index
		_check(valid and kinds.size() == 5 and kinds.has_all(EXPECTED.keys()), "六只野怪可达且栖息地正确，种子 %d" % n)
		if n <= 8:
			for m in get_nodes_in_group("monsters"):
				m.retire()
			var family := "jelly" if n % 2 else "sandcrab"
			field._hunt_type = kinds[family]
			var point: Vector2 = [Vector2(915, 580), Vector2(915, 40), Vector2(480, 320), Vector2(245, 280)][(n - 1) / 2]
			field.get_node("Player").position = point
			field._start_hunt()
			var elite: Node = get_first_node_in_group("monsters")
			_check(elite != null and elite.is_hunt and elite.family_id == family
				and field.river.surface_at(elite.position) == EXPECTED[family]
				and elite.position.distance_to(point) > 110.0
				and not field.astar.get_id_path(origin, Vector2i(elite.position / 16)).is_empty(),
				"%s 追猎从 %s 触发后仍在对应地形" % [family, point])
		field.free()
	for family in seen:
		_check(seen[family].size() > 1, "%s 每次进图可换刷新点" % family)

	var forest := _field(load("res://scenes/forest.tscn"), 108)
	_check(forest.monsters_left == 6 and get_nodes_in_group("monsters").all(
		func(m): return m.family_id not in EXPECTED), "树林无野生灯水母或沙蟹")
	for m in get_nodes_in_group("monsters"):
		m.retire()
	for kind in [5, 6]:
		forest._hunt_type = kind
		forest._start_hunt()
		_check(not forest.hunt_started and forest.monsters_left == 0, "树林不能追猎河滩精灵 %d" % kind)
	forest.free()
	await _boundaries()
	print("[check_riverbank] %d / %d PASS" % [_checks - _failed, _checks])
	quit(0 if _failed == 0 else 1)


func _field(packed: PackedScene, encounter_seed: int) -> Node:
	var field := packed.instantiate()
	field.encounter_seed = encounter_seed
	root.add_child(field)
	current_scene = field
	return field


func _boundaries() -> void:
	var field := _field(_plain, 108)
	var player: CharacterBody2D = field.get_node("Player")
	player.set_physics_process(false)
	for m in get_nodes_in_group("monsters"):
		m.set_physics_process(false)
	await physics_frame
	await physics_frame
	for m in get_nodes_in_group("monsters"):
		if m.family_id not in EXPECTED:
			continue
		var start: Vector2 = m.position
		var cell := Vector2i(start / 16.0)
		m._repath_to(cell, Vector2i(player.position / 16.0))
		_check(not m.path.is_empty() and m.path.all(func(p):
			return field.river.surface_at(Vector2(p * 16) + Vector2(8, 8)) == EXPECTED[m.family_id]
		), "%s 向草地追击时路径止于栖息地边界" % m.family_id)
		var confined := true
		for i in 16:
			m.position = start
			for step in 6:
				m.knockback(Vector2.from_angle(i * TAU / 16), 40.0)
				confined = confined and field.river.surface_at(m.position) == EXPECTED[m.family_id]
		_check(confined, "%s 向各方向连续击退不会越界" % m.family_id)
	for m in get_nodes_in_group("monsters"):
		m.retire()
	await physics_frame
	var bridge: Rect2 = field.river.bridge
	_check(field.river.surface_at(bridge.get_center()) == Surface.BRIDGE, "木桥单独标记")
	for y in [bridge.get_center().y, bridge.position.y - 65]:
		player.position = Vector2(410, y - 8)
		player.move_and_collide(Vector2(-290, 0))
		_check(player.position.x < 130, "玩家可涉水或过桥，y=%s" % y)
	field.queue_free()
	await process_frame


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("[FAIL] ", label)
