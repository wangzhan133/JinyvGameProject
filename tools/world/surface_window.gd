extends RefCounted
## 环形缓存仅复用显存位置。每个槽位对应唯一世界区块，跨边时只更新新增的行列。
const Land := preload("res://tools/world/land.gd")
const DIAMETER := 9
const SIZE := DIAMETER * Land.EDGE
const WRAP := Vector2i(DIAMETER,DIAMETER)
const DRAIN_RADIUS := 26. # surface.gdshaderinc 检查临水地带时最远的采样点

var land: Land
var pixels := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
var texture: ImageTexture
var slots := {}
var _center := Vector2i.MAX
var _radius := -1


func _init(source: Land) -> void:
	land = source
	texture = ImageTexture.create_from_image(pixels)


func project(focus: Vector2, zoom: float) -> void:
	var center := Land.key(focus)
	# 基距包含脚点偏移和相机抖动。取样半径和双线性滤波余量均使用世界单位。
	var radius := mini(DIAMETER/2,ceili((355./zoom+DRAIN_RADIUS+Land.SAMPLE)/Land.CHUNK))
	if center==_center and radius==_radius:
		return
	_center = center
	_radius = radius
	var dirty := false
	for y in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			var key := center+Vector2i(x,y)
			var slot := (key%WRAP+WRAP)%WRAP
			if slots.get(slot)==key:
				continue
			slots[slot] = key
			var page := land.surface_chunk(key)
			pixels.blit_rect(page,Rect2i(Vector2i.ZERO,page.get_size()),slot*Land.EDGE)
			dirty = true
	if dirty:
		texture.update(pixels)


func covers(p: Vector2) -> bool:
	if _radius<0: return false
	var min_corner := Vector2((_center-Vector2i.ONE*_radius)*Land.CHUNK)
	var span := (_radius*2+1)*Land.CHUNK-Land.SAMPLE
	return Rect2(min_corner,Vector2.ONE*span).has_point(p)


func read(p: Vector2) -> Color:
	var q := p/Land.SAMPLE
	var a := Vector2i(q.floor())
	var b := Vector2i(posmod(a.x,SIZE),posmod(a.y,SIZE))
	var u := (b.x+1)%SIZE
	var v := (b.y+1)%SIZE
	var f := q - Vector2(a)
	return pixels.get_pixel(b.x,b.y).lerp(pixels.get_pixel(u,b.y),f.x).lerp(
		pixels.get_pixel(b.x,v).lerp(pixels.get_pixel(u,v),f.x),f.y)
