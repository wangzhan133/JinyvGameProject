extends Node2D
## 野外与竞技场只共享角色、精灵构造和返回逻辑。地图生成由各场景负责。
var astar: AStarGrid2D
var field_name := ""
var monsters_left := 0
var marked_monster: Node


func _unhandled_input(event: InputEvent) -> void:
	if GameState.bag_open or PauseMenu.is_open() or Lan.typing():
		return
	if InputConfig.pressed_event(event, "map_return"):
		if Lan.active:
			Lan.travel("city")
		else:
			get_tree().change_scene_to_file("res://scenes/city.tscn")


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
