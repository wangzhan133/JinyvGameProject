extends RefCounted
## 北侧院墙容纳工具栏。墙内是一整片连续草场，不用预设道路切开可用田格。
## 原有 gx/gy 沿用原点与网格编号，往东、往南扩建时无须改写存档。
const CELL := 16
const LOTS := Vector2i(80,42)
const ORIGIN := Vector2(0,48)
const SIZE := ORIGIN+Vector2(LOTS*CELL)
const LAND := Rect2i(1,1,LOTS.x-2,LOTS.y-2)
const HOUSE_RADII := Vector2i(4,2)
# 与建造格共用原画像素，不受人物倍率影响。
const NATIVE_ART := ["house","fence","farm","growing","ripe"]
const TYPES := ["house","fence","flower","tree","farm"]


## JSON 解析后的整数可能为浮点数。旧档只检验锚点，不按新版占地淘汰相邻建筑。
static func valid_layout(entries: Array) -> bool:
	if entries.size() > LAND.get_area(): return false
	var used := {}
	for entry in entries:
		if not entry is Dictionary or entry.get("id") not in TYPES: return false
		# 先校验范围再转 Vector2i，避免超大坐标截断后落回场内。
		if not _valid_axis(entry.get("gx"),LAND.position.x,LAND.end.x): return false
		if not _valid_axis(entry.get("gy"),LAND.position.y,LAND.end.y): return false
		var cell := Vector2i(int(entry.gx),int(entry.gy))
		if used.has(cell): return false
		used[cell] = true
		var crop = entry.get("crop","")
		if not crop is String or (crop!="" and (entry.id!="farm" or crop not in ["growing","ripe"])): return false
	return true


static func _valid_axis(n: Variant, start: int, end: int) -> bool:
	return typeof(n) in [TYPE_INT,TYPE_FLOAT] and n>=start and n<end and n==int(n)


static func center(cell: Vector2i) -> Vector2:
	return ORIGIN+Vector2(cell*CELL)+Vector2.ONE*CELL*.5


static func cell_at(world: Vector2) -> Vector2i:
	return Vector2i(((world-ORIGIN)/CELL).floor())


static func grass_at(p: Vector2) -> bool:
	return LAND.has_point(cell_at(p))


static func footprint(cell: Vector2i, id: String) -> Rect2i:
	var radius := HOUSE_RADII if id=="house" else Vector2i.ZERO
	return Rect2i(cell-radius,radius*2+Vector2i.ONE)
