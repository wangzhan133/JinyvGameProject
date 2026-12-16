extends RefCounted
## 鲸阙皇城以鲸尾广场为心，西市补给、东坊养成，南门通向同一片旷野。
## at 是脚底交互位置。地基、阻挡、舆图和等距建筑全部取自同一组门址。
const SIZE := Vector2(1920,1280)
const CENTER := Vector2(960,640)
const FEET := Vector2(0,8)
const SPAWN := Vector2(960,614)
const GATES := [
	{"title":"承天殿", "label":"查看皇城舆图", "action":"map", "at":Vector2(960,418)},
	{"title":"朱雀门", "label":"出城 · 探索无尽旷野", "action":"wild", "at":Vector2(960,1138)},
	{"title":"药草堂", "label":"药草堂 · 潮露果", "action":"herb", "at":Vector2(270,436)},
	{"title":"潮汐商店", "label":"光顾潮汐商店", "action":"shop", "at":Vector2(602,436)},
	{"title":"告示坊", "label":"查看出城告示", "action":"notice", "at":Vector2(270,920)},
	{"title":"铁砧铺", "label":"铁砧铺 · 潮鳞甲与饰品", "action":"smith", "at":Vector2(602,920)},
	{"title":"精灵仓库", "label":"存取精灵", "action":"pc", "at":Vector2(1318,436)},
	{"title":"进化祭坛", "label":"查看进化条件", "action":"altar", "at":Vector2(1650,436)},
	{"title":"安澜居", "label":"进入安澜居", "action":"home", "at":Vector2(1318,920)},
	{"title":"演武场", "label":"参加涨潮竞技场", "action":"arena", "at":Vector2(1650,920)}
]
const POOLS := [Rect2(294,590,284,100),Rect2(1342,590,284,100)]
static var BLOCKS := _blocks()
static var _chart: ImageTexture


static func footprint(action: String) -> Vector2:
	match action:
		"map": return Vector2(210,118)
		"wild": return Vector2(194,112)
	return Vector2(154,96)


static func base(gate: Dictionary) -> Rect2:
	var dims := footprint(gate.action)
	return Rect2(gate.at+Vector2(-dims.x*.5,-dims.y-18),dims)


static func _blocks() -> Array:
	var blocks := [Rect2(0,0,1920,86),Rect2(0,1186,1920,94),Rect2(0,86,60,1100),Rect2(1860,86,60,1100)]
	for gate in GATES:
		var plot := base(gate)
		if gate.action=="wild":
			# 朱雀门中间留出宽 50 的通道，进门后可直接走到城外一侧。
			var pier := Vector2((plot.size.x-50.)*.5,plot.size.y)
			blocks.append(Rect2(plot.position,pier))
			blocks.append(Rect2(plot.end-pier,pier))
		else:
			blocks.append(plot)
	for area in POOLS:
		blocks.append(area)
	return blocks


## 正北朝上。金色门槛即交互面，朱雀门可穿行。
static func chart() -> Texture2D:
	if _chart: return _chart
	var p := preload("res://tools/pixel/brush.gd").new(333,222)
	p.image.fill(Color("769559"))
	var factor := 333.0 / SIZE.x
	for y in [86,132,170]:
		p.bar(12,y,310,11,Color("c6b887"))
	for x in [38,96,157,220,278]:
		p.bar(x,28,18,163,Color("c6b887"))
	p.bar(146,54,40,128,Color("d7cda8"))
	p.oval(166,111,25,25,Color("dfd0a6"))
	p.oval(166,111,17,17,Color("547478"))
	p.oval(166,111,14,14,Color("cebe94"))
	for area in BLOCKS:
		var b := Rect2i(Rect2(area.position*factor,area.size*factor))
		var tint := Color("397880") if area in POOLS else Color("46524e")
		p.bar(b.position.x,b.position.y,b.size.x,b.size.y,tint)
		p.bar(b.position.x,b.position.y,b.size.x,2,Color("abc38b"))
	for gate in GATES:
		var plot := base(gate)
		var x := roundi(plot.get_center().x*factor)
		var y := roundi(plot.get_center().y*factor)
		var w := roundi(plot.size.x*.5*factor)
		p.bar(x-w,y-6,2*w,13,Color("4f302f"))
		p.bar(x-w+2,y-4,2*w-4,10,Color("994937"))
		p.poly([x-w-3,y-3,x-w+5,y-13,x+w-5,y-13,x+w+3,y-3],Color("243c4a"))
		p.line(x-w+5,y-13,x+w-5,y-13,Color("ebb75e"),2)
		p.bar(x-3,roundi(gate.at.y*factor)-3,7,6,Color("ffda7e"))
	_chart = ImageTexture.create_from_image(p.image)
	return _chart


static func build(parent: Node2D) -> void:
	var walls := StaticBody2D.new()
	walls.name = "PalaceWalls"
	parent.add_child(walls)
	for area in BLOCKS:
		var shape := RectangleShape2D.new()
		shape.size = area.size
		var obstacle := CollisionShape2D.new()
		obstacle.position = area.get_center()
		obstacle.shape = shape
		walls.add_child(obstacle)
