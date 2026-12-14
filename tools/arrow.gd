extends Node2D
## 木弓的箭：飞行 + 命中怪物扣血

var dir := Vector2.RIGHT
var speed := 260.0
var life := 1.4
var damage := 18.0


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	position += dir * speed * delta
	for m in get_tree().get_nodes_in_group("monsters"):
		if is_instance_valid(m) and not m.is_queued_for_deletion() and position.distance_to(m.position) < float(m.hit_radius):
			m.take_hit(damage, global_position)
			var par := get_parent()
			if par:
				var p := par.get_node_or_null("Player")
				if p and p.has_method("add_tide"):
					p.add_tide(4.0)
			queue_free()
			return
