extends Node2D
## 木弓的箭：飞行 + 命中怪物扣血

var dir := Vector2.RIGHT
var speed := 260.0
var life := 1.4
var damage := 18.0
var archer: Node


# 飞行时和搭在弦上时使用同一个箭形。碰撞仍按脚底平面的原轨迹计算。
func _ready() -> void:
	var shaft := Node2D.new()
	shaft.position.y = -30
	# 离弦高度随新人物的肩线调整，经过短暂飞行后下降至精灵的身体高度。
	var flight := shaft.create_tween()
	flight.tween_property(shaft, "position:y", -13., .19)
	shaft.draw.connect(paint.bind(shaft))
	add_child(shaft)
	var pivot := PixelStage.mount(self,[shaft])
	pivot.set_meta("effect", true)
	pivot.set_meta("projectile", true)


static func paint(canvas: Node2D, tint := Color.WHITE) -> void:
	canvas.draw_line(Vector2(-10, 0), Vector2(12, 0), Color("392338") * tint, 2.0)
	canvas.draw_line(Vector2(-10, 0), Vector2(12, 0), Color("ffdc89") * tint, 0.85)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-11, -2), Vector2(-6, -1),
		Vector2(-4, 0), Vector2(-6, 1), Vector2(-11, 2), Vector2(-10, 0)]), Color("65e5cf") * tint)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(10, -2.5), Vector2(16, 0),
		Vector2(10, 2.5), Vector2(11, 0)]), Color("e4ffff") * tint)
	canvas.draw_line(Vector2(11, 1), Vector2(15, 0), Color("55afce") * tint, 1.0)


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	position += dir * speed * delta
	for m in Lan.members(self, "monsters"):
		if is_instance_valid(m) and not m.is_queued_for_deletion() and position.distance_to(m.position) < float(m.hit_radius):
			m.take_hit(damage, global_position)
			if is_instance_valid(archer):
				archer.add_tide(4.0)
			queue_free()
			return
