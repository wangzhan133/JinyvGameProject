extends RefCounted
## 原生像素画布。所有点均在局部整数格上，大片颜色按结构成簇。
## 图形先组成完整的剪影，最后统一给外轮廓描边，避免每个叶团都有黑圈。

const INK := Color("171923")
const SUN := Vector3(-0.57, -0.72, 0.4)
var image: Image
var rng := RandomNumberGenerator.new()
var w: int
var h: int


func _init(width: int, height: int, variation := 1) -> void:
	w = width
	h = height
	image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	rng.seed = variation


func roll(lo: int, hi: int) -> int:
	return rng.randi_range(lo, hi)


func dot(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < w and y < h:
		image.set_pixel(x, y, c)


func bar(x: int, y: int, width: int, height: int, c: Color) -> void:
	if width <= 0 or height <= 0:
		return
	var area := Rect2i(x, y, width, height).intersection(Rect2i(0, 0, w, h))
	if area.has_area():
		image.fill_rect(area, c)


func line(ax: int, ay: int, bx: int, by: int, c: Color, width := 1) -> void:
	var dx := absi(bx - ax)
	var dy := -absi(by - ay)
	var sx := signi(bx - ax)
	var sy := signi(by - ay)
	var e := dx + dy
	while true:
		if width == 1:
			dot(ax, ay, c)
		else:
			bar(ax - width / 2, ay - width / 2, width, width, c)
		if ax == bx and ay == by:
			return
		var e2 := e * 2
		if e2 >= dy:
			e += dy
			ax += sx
		if e2 <= dx:
			e += dx
			ay += sy


func path(points: Array, c: Color, width := 1) -> void:
	for i in range(2, points.size(), 2):
		line(points[i - 2], points[i - 1], points[i], points[i + 1], c, width)


func poly(points: Array, c: Color) -> void:
	var low := h
	var high := 0
	for i in range(1, points.size(), 2):
		low = mini(low, points[i])
		high = maxi(high, points[i])
	for y in range(maxi(low, 0), mini(high, h - 1) + 1):
		var xs := PackedFloat32Array()
		var j := points.size() - 2
		for i in range(0, points.size(), 2):
			var a: int = points[j + 1]
			var b: int = points[i + 1]
			if (a > y) != (b > y):
				xs.append(float(points[j]) + (y - a) * float(points[i] - points[j]) / float(b - a))
			j = i
		xs.sort()
		for i in range(0, xs.size() - 1, 2):
			var x := roundi(xs[i])
			bar(x, y, roundi(xs[i + 1]) - x + 1, 1, c)


func oval(x: int, y: int, rx: int, ry: int, c: Color) -> void:
	if ry <= 0:
		bar(x - rx, y, rx * 2 + 1, 1, c)
		return
	for dy in range(-ry, ry + 1):
		var dx := roundi(rx * sqrt(maxf(0.0, 1.0 - pow(float(dy) / (ry + 0.25), 2))))
		bar(x - dx, y + dy, dx * 2 + 1, 1, c)


## 以椭球局部法线和左上方主光计算材质色阶。褶皱、羽毛、叶片另画结构。
func dome(x: int, y: int, rx: int, ry: int, ramp: Array, bias := 0.0) -> void:
	for dy in range(-ry, ry + 1):
		var v := dy / (ry + 0.4)
		var dx := roundi(rx * sqrt(maxf(0.0, 1.0 - v * v)))
		for ix in range(-dx, dx + 1):
			var u := ix / (rx + 0.4)
			var n := Vector3(u, v, sqrt(maxf(0.0, 1.0 - v * v - u * u)))
			var lit := n.dot(SUN) * 0.52 + 0.39 + bias
			dot(x + ix, y + dy, ramp[clampi(floori(lit * ramp.size()), 0, ramp.size() - 1)])


func outline(c := INK) -> void:
	var body := image.duplicate() as Image
	var bounds := image.get_used_rect().grow(1).intersection(Rect2i(0, 0, w, h))
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			if body.get_pixel(x, y).a > 0.0:
				continue
			if (x > 0 and body.get_pixel(x - 1, y).a > 0.0) or (x + 1 < w and body.get_pixel(x + 1, y).a > 0.0) \
					or (y > 0 and body.get_pixel(x, y - 1).a > 0.0) or (y + 1 < h and body.get_pixel(x, y + 1).a > 0.0):
				image.set_pixel(x, y, c)


## 把叶面上零星的近似色并回相邻色块，保留边界、针尖和高反差的花蕊。
## 只在生成时执行一次，移动镜头不会使图案重新排列。
func cluster_foliage() -> void:
	var area := image.get_used_rect().intersection(Rect2i(1,1,w-2,h-2))
	var fixed := image.duplicate() as Image
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var base := image.get_pixel(x,y)
			if base.a<.5:
				continue
			var tone := base
			var best := .17
			for step in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
				var c := image.get_pixelv(Vector2i(x,y)+step)
				if c.a<.5:
					continue
				if base==c:
					tone = base
					break
				var delta := maxf(absf(c.r-base.r),maxf(absf(c.g-base.g),absf(c.b-base.b)))
				if delta<best:
					best = delta
					tone = c
			if tone!=base:
				fixed.set_pixel(x,y,tone)
	image = fixed


func finish(ink := INK) -> Image:
	outline(ink)
	return image


## 积雪另存一层。向上的边、枝梢和凸起留雪，檐下与背阴处保留原材质。
static func winter(source: Image, coverage := 1.0) -> Image:
	var frozen := source.duplicate() as Image
	var b := source.get_used_rect()
	var colors := [Color("526789"), Color("738bac"), Color("98b5d2"), Color("bcd7ea"), Color("e5f5fc"), Color("fffefa")]
	for x in range(b.position.x, b.end.x):
		var ridge := -1
		var last := 0.0
		for y in range(b.position.y, b.end.y):
			var base := source.get_pixel(x, y)
			if base.a == 0:
				ridge = -1
				last = 0.0
				continue
			var l := base.get_luminance()
			if l > last + 0.09 and (l > 0.32 or last < 0.13):
				ridge = y
			last = l
			if l < 0.13 or (base.r > 0.9 and base.g > 0.58 and base.b < 0.5):
				continue
			var relief := sin(x * 0.51 + floorf(y * 0.22)) + sin(x * 0.31 - y * 0.54)
			var thick := (2.2 + l * 5.5 + relief * 1.6) * coverage
			if ridge >= 0 and y - ridge < thick:
				var step := clampi(roundi(l * 7 - float(y - ridge) * 0.39 + 0.3), 0, 5)
				frozen.set_pixel(x, y, colors[step])
			elif base.g >= base.r * 0.83:
				frozen.set_pixel(x, y, base.lerp(Color("466080"), 0.34))
	return frozen
