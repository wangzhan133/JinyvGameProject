extends Node2D
## 绘制与命中共用同一组尺寸和局部坐标。敌方预警在结算、控制打断或离场时结束。

const FAN_ANGLE := 0.60

var kind := "circle"
var dir := Vector2.RIGHT
var radius := 24.0
var length := 80.0
var width := 24.0
var color := Color(1.0, 0.28, 0.22)
var duration := 0.55
var managed := false
var _t := 0.0


func setup(p_kind: String, p_dir: Vector2, p_radius: float, p_length: float, p_duration: float) -> void:
	kind = p_kind
	dir = p_dir.normalized() if p_dir != Vector2.ZERO else Vector2.RIGHT
	radius = p_radius
	length = p_length
	duration = p_duration
	rotation = dir.angle()
	z_index = 6
	_t = 0.0
	queue_redraw()


func covers(world_pos: Vector2) -> bool:
	var local := to_local(world_pos)
	match kind:
		"line":
			return local.x >= 0.0 and local.x <= length and absf(local.y) <= width * 0.5
		"fan":
			return local.length() <= radius and absf(local.angle()) <= FAN_ANGLE
		_:
			return local.length() <= radius


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if not managed and _t >= duration:
		queue_free()


func _draw() -> void:
	var progress := clampf(_t / duration, 0.0, 1.0)
	var fill := Color(color, 0.16 + 0.22 * progress)
	var edge := Color(color, 0.9)
	match kind:
		"line":
			var rect := Rect2(0, -width * 0.5, length, width)
			draw_rect(rect, fill)
			draw_rect(rect, edge, false, 1.5)
			draw_line(Vector2.ZERO, Vector2(length * progress, 0), edge, 2.0)
		"fan":
			var pts := PackedVector2Array([Vector2.ZERO])
			for i in 19:
				var angle := lerpf(-FAN_ANGLE, FAN_ANGLE, float(i) / 18.0)
				pts.append(Vector2.from_angle(angle) * radius)
			draw_colored_polygon(pts, fill)
			pts.append(Vector2.ZERO)
			draw_polyline(pts, edge, 1.5)
			draw_arc(Vector2.ZERO, radius * progress, -FAN_ANGLE, FAN_ANGLE, 18, edge, 1.0)
		_:
			draw_circle(Vector2.ZERO, radius, fill)
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, edge, 1.5)
			draw_arc(Vector2.ZERO, radius * progress, 0.0, TAU, 40, edge, 1.0)
