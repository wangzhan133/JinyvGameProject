extends RefCounted
## 每个物件运行时按配方绘制一次。原材质和积雪材质并排保存，所有视口读同一份缓存。
const Brush := preload("res://tools/pixel/brush.gd")
const Grove := preload("res://tools/pixel/grove.gd")
const Art := preload("res://tools/tide_art.gd")
const Pavilion := preload("res://tools/pixel/pavilion.gd")
const Capital := preload("res://tools/capital.gd")
const WIDTH := 2048
const HEIGHT := 4096
static var cache
var dry: Texture2D
var winter: Texture2D
var entries := {}
var _page: Image
var _ice: Image
var _cursor := Vector2i(2,2)
var _line := 0


static func get_sheet(_city: bool):
	if not cache:
		cache = new()
		cache._build()
	return cache


func _build() -> void:
	var page_height := HEIGHT
	_page = Image.create_empty(WIDTH,page_height,false,Image.FORMAT_RGBA8)
	_ice = Image.create_empty(WIDTH,page_height,false,Image.FORMAT_RGBA8)
	var index := 0
	for kind in Grove.VARIANTS:
		for i in Grove.VARIANTS[kind]:
			var art := Grove.new(index)
			var base := _store(kind,art.grow(kind,true),Grove.ROOT)
			for part in art.parts:
				var leaves := _store("",part.image,Grove.ROOT-part.at)
				leaves.center = Vector2(part.center)
				base.parts.append(leaves)
			index += 1
	for kind in ["house","fence","farm","growing","ripe","flower"]:
		var image := Art.home_icon(kind).get_image()
		_store("home_"+kind,image,Art.home_anchor(kind,image.get_size()))
	entries.home_tree = [entries.fir[0]]
	for kind in ["seller","keeper"]:
		_store(kind,Art.harbor_icon(kind).get_image(),Vector2i(Art.Traveler.ORIGIN) + Vector2i(0,8),false)
	for gate in Capital.GATES:
		# 同一门址随转向交换两条屋檐的朝向。
		for side in 2:
			var house := Pavilion.new(gate.action,side)
			_store(gate.title,house.build(),Pavilion.ROOT)
	_page.crop(WIDTH,_cursor.y+_line+2)
	_ice.crop(WIDTH,_cursor.y+_line+2)
	dry = ImageTexture.create_from_image(_page)
	winter = ImageTexture.create_from_image(_ice)
	_page = null
	_ice = null


func _store(kind: String, picture: Image, anchor: Vector2i, can_snow := true) -> Dictionary:
	var area := picture.get_used_rect()
	if _cursor.x + area.size.x+2>WIDTH:
		_cursor.x = 2
		_cursor.y += _line + 3
		_line = 0
	assert(_cursor.y + area.size.y < _page.get_height())
	_page.blit_rect(picture,area,_cursor)
	var white := Brush.winter(picture) if can_snow else picture
	_ice.blit_rect(white,area,_cursor)
	var info := {
		"parts":[],
		"uv":Color(_cursor.x,_cursor.y,area.size.x,area.size.y),
		"size":Vector2(area.size),
		"anchor":Vector2(anchor-area.position)
	}
	if kind!="":
		if not entries.has(kind): entries[kind] = []
		entries[kind].append(info)
	_cursor.x += area.size.x+3
	_line = maxi(_line,area.size.y)
	return info


func item(kind: String, index: int) -> Dictionary:
	return entries[kind][posmod(index,entries[kind].size())]
