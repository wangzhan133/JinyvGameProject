extends Control
## 皇城指南里四幅小景使用各自预报的时辰、云量与降水。
const Clock := preload("res://tools/sky_clock.gd")
const PALETTES := [
	["6386b3", "ffcba1", "9486a8", "535d82", "333952", "eaad85"],
	["298dcc", "b2f0ea", "64a9ac", "367888", "194158", "48b4cc"],
	["8c547d", "ffad64", "b76a66", "773f58", "352543", "dc7954"],
	["101b43", "596caa", "394a80", "1f315e", "101e3a", "2b477d"]
]
var at := 0.0


func _draw() -> void:
	var phase := Clock.period(at)
	var palette: Array = PALETTES[phase]
	var wet := Clock.conditions(at)
	var horizon := 51
	var frost := Clock.cover(at)
	var sky := Color(palette[0]).lerp(Color("465c7a"), wet.x * 0.38)
	var haze := Color(palette[1]).lerp(Color("8b9daf"), wet.x * 0.48)
	for y in range(0, horizon, 2):
		draw_rect(Rect2(0, y, size.x, 2), sky.lerp(haze, y / 51.0))
	var orb := Vector2([30, 44, 80, 78][phase], [29, 15, 33, 15][phase])
	var moon := Color("fff5cc")
	if phase == 3:
		for i in 20:
			draw_rect(Rect2(2 + i * 47 % 113, 2 + i * i * 7 % 27, 1, 1), Color("b8ecff"))
	draw_circle(orb, 11, Color(moon, 0.16))
	draw_circle(orb, 8, moon)
	if wet.x > 0:
		for i in 12:
			var x := (i * 31) % 89
			draw_rect(Rect2(x, 8 + (i * 11) % 24, 15 + i, 2 + (i % 3)), Color(haze, 0.54))
	for layer in 2:
		for x in range(0, int(size.x), 2):
			var h := 36.0 + layer * 8 + 4 * sin(x * 0.09 + phase + layer) + 2 * cos(x * 0.29 + layer)
			draw_rect(Rect2(x, floorf(h), 2, horizon - floorf(h)), Color(palette[2 + layer]).lerp(Color("dcebf0"),frost*.71))
	# 楼阁、挑檐、灯窗和远岸。
	var ink := Color(palette[4])
	var cx := 88 if phase < 2 else 30
	draw_rect(Rect2(0, 49, size.x, 2), ink)
	draw_rect(Rect2(cx, 13, 1, 13), ink)
	for i in 3:
		var y := 22 + i * 9
		var w := 10 + i * 3
		draw_rect(Rect2(cx - w + 5, y, 2 * w - 9, 10), ink)
		for x in range(-w, w + 1):
			var edge := mini(5, absi(x) / 2)
			if absi(x) == w:
				edge -= 2
			draw_rect(Rect2(cx + x, y - 5 + edge, 1, 8 - edge), ink)
			if frost > .02:
				draw_rect(Rect2(cx+x,y-5+edge,1,2),Color("deefff",frost))
		for x in [-3, 0, 3]:
			draw_rect(Rect2(cx + x, y + 4, 1, 3), Color("ffcf72") if phase >= 2 else haze)
	draw_rect(Rect2(0, horizon, size.x, size.y - horizon), Color(palette[5]))
	for i in 6:
		var width := 5 + i * 13 % 15
		draw_rect(Rect2(orb.x - width / 2.0 + 3 * sin(i * 5.0), 52 + 3 * i, width, 1), Color(moon, 0.72))
		draw_rect(Rect2(cx - 14 + i * 2, 51 + i * 2, 28 - i * 4, 1), Color(ink, 0.6))
	if Clock.weather(at) == Clock.SNOW:
		for i in 40:
			var p := Vector2(3+i*39%109,2+(i*i*29+i*3)%63)
			draw_rect(Rect2(p,Vector2.ONE*(1+i%2)),Color("f3ffffe4"))
	if wet.y > 0:
		for i in 42:
			var p := Vector2(3 + i * 41 % 110, 1 + i * i * 23 % 62)
			draw_line(p, p + Vector2(-2, 6), Color("cff2ff91"), 0.75)
