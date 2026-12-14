extends Node2D
## 木弓的箭：飞行 + 命中怪物扣血

var dir := Vector2.RIGHT
var speed := 260.0
var life := 1.4
var damage := 18.0
var archer: Node


static func draw_arrow(arrow: Node2D) -> void:
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([Vector2(-5, -1), Vector2(5, -1), Vector2(5, 1), Vector2(-5, 1)])
	poly.color = Color(0.68, 0.48, 0.28)
	arrow.add_child(poly)
	var tip := Polygon2D.new()
	tip.polygon = PackedVector2Array([Vector2(5, -2), Vector2(8, 0), Vector2(5, 2)])
	tip.color = Color(0.92, 0.92, 0.86)
	arrow.add_child(tip)


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	position += dir * speed * delta
	for m in get_tree().get_nodes_in_group("monsters"):
		if is_instance_valid(m) and not m.is_queued_for_deletion() and position.distance_to(m.position) < float(m.hit_radius):
			m.take_hit(damage, global_position)
			if is_instance_valid(archer):
				archer.add_tide(4.0)
			queue_free()
			return
