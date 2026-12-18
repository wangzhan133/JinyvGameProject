extends RefCounted
## 每个物件运行时按配方绘制一次。原材质和积雪材质并排保存，所有视口读同一份缓存。
const Brush := preload("res://tools/pixel/brush.gd")
const Grove := preload("res://tools/pixel/grove.gd")
const Art := preload("res://tools/tide_art.gd")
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
	for style in Art.Cottage.STYLES.size():
		var house := Art.home_icon("house",style).get_image()
		var snow := Art.Cottage.new().build(style,true)
		_store("home_house",house,Art.Cottage.ANCHOR,true,snow)
	for kind in ["fence","farm","growing","ripe","flower"]:
		var image := Art.home_icon(kind).get_image()
		_store("home_"+kind,image,Art.home_anchor(kind,image.get_size()))
	entries.home_tree = [entries.fir[0]]
	for kind in ["seller","keeper"]:
		_store(kind,Art.harbor_icon(kind).get_image(),Vector2i(Art.Traveler.ORIGIN) + Vector2i(0,8),false)
	_page.crop(WIDTH,_cursor.y+_line+2)
	_ice.crop(WIDTH,_cursor.y+_line+2)
	dry = ImageTexture.create_from_image(_page)
	winter = ImageTexture.create_from_image(_ice)
	_page = null
	_ice = null


func _store(kind: String, picture: Image, anchor: Vector2i, can_snow := true, snow: Image = null) -> Dictionary:
	var area := picture.get_used_rect()
	if _cursor.x + area.size.x+2>WIDTH:
		_cursor.x = 2
		_cursor.y += _line + 3
		# GL Compatibility 的 MultiMesh 自定义数据用半精度，2048–4096 只能精确表示偶数。
		# 让整行对齐，家园、花木及它们的覆雪图都从同一像素开始。
		if _cursor.y>2048: _cursor.y+=_cursor.y%2
		_line = 0
	assert(_cursor.y + area.size.y < _page.get_height())
	_page.blit_rect(picture,area,_cursor)
	var white := snow if snow else (Brush.winter(picture) if can_snow else picture)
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
