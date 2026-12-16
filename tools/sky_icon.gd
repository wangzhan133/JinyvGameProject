extends Control
## 时钟和天时预报共用的小图标。以 20 × 20 为基准，避免依赖系统表情字体。
const Clock := preload("res://tools/sky_clock.gd")
var at := 0.0


func set_time(value: float) -> void:
	at = value
	queue_redraw()


func _draw() -> void:
	var center := Vector2(9, 9)
	var period := Clock.period(at)
	var kind := Clock.weather(at)
	if period == 3:
		# 两个圆相减形成像素月牙，透明部分保留底色。
		for y in range(-7, 8):
			for x in range(-7, 8):
				var p := Vector2(x, y)
				if p.length_squared() <= 49 and p.distance_squared_to(Vector2(3, -3)) > 36:
					draw_rect(Rect2(center + p, Vector2.ONE), Color("fff0b8"))
		draw_rect(Rect2(14, 3, 2, 2), Color("e1f6ff"))
	else:
		var sun := Color("ffda76") if period == 1 else Color("ff9e65")
		draw_circle(center, 4.5, sun)
		for i in 8:
			var ray := Vector2.from_angle(i * TAU / 8.0)
			draw_line(center + ray * 6.0, center + ray * 8.0, sun, 1.6)
	if kind != Clock.CLEAR:
		var cloud := Color("deedf8") if kind == Clock.CLOUD else Color("9bbbd9")
		draw_circle(Vector2(9, 12), 3.0, cloud)
		draw_circle(Vector2(13, 10), 4.0, cloud)
		draw_circle(Vector2(17, 12), 3.0, cloud)
		draw_rect(Rect2(9, 11, 8, 4), cloud)
		if kind == Clock.SNOW:
			for x in [10, 16]:
				draw_rect(Rect2(x, 16, 1, 3), Color("e0faff"))
				draw_rect(Rect2(x-1, 17, 3, 1), Color("e0faff"))
		if kind == Clock.RAIN:
			for x in [10, 14, 18]:
				draw_line(Vector2(x, 16), Vector2(x - 1, 19), Color("81e5ff"), 1.5)
