extends RefCounted
## 御街穿过朱雀门，由望潮桥跨过南侧环城河。城门只负责通行，桥南才是旷野出口。
## 门址、桥面与出口均使用脚底的世界坐标。场景角色的原点比脚底高八个单位。
const SIZE := Vector2(1920,1536)
const CENTER := Vector2(960,640)
const FEET := Vector2(0,8)
const SPAWN := Vector2(960,614)
const BRIDGE := Rect2(904,1172,112,248)
const BRIDGE_CENTER := Vector2(960,1296)
const CLEAR_WIDTH := 92.
const QUAY := 1184.
const BANK := 1408.
const LANDING := Rect2(884,1420,152,44)
const EXIT := {"title":"望潮桥", "label":"望潮桥 · 前往旷野", "action":"wild", "at":Vector2(960,1392)}
const Park := preload("res://tools/world/garden.gd")
const NORTH := Vector2(960,145)
const BOARD := Vector2(1098,176)
const GARDEN := {"title":"精灵花园", "action":"garden","label":"进入精灵花园","at":Vector2(960,174)}
const REGISTER := {"title":"花园告示", "action":"register","label":"查看花园名册","at":Vector2(1098,204)}
const GATES := [
	{"title":"承天殿", "label":"查看皇城舆图", "action":"map", "at":Vector2(960,418)},
	{"title":"朱雀门", "action":"arch", "at":Vector2(960,1138)},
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
static var MASONRY := _walls()
static var BLOCKS := _blocks()
static var _chart: ImageTexture


static func footprint(action: String) -> Vector2:
	match action:
		"map": return Vector2(210,118)
		"arch": return Vector2(194,112)
	return Vector2(154,96)


static func base(gate: Dictionary) -> Rect2:
	var dims := footprint(gate.action)
	return Rect2(gate.at+Vector2(-dims.x*.5,-dims.y-18),dims)


## 相机只改变投影，不改变坡高。桥面弧线与砌石模型使用同一公式。
static func rise(local_y: float) -> float:
	var t := local_y / (BRIDGE.size.y*.5)
	return 30.*maxf(0.,1.-t*t)


static func height_at(feet: Vector2) -> float:
	return rise(feet.y-BRIDGE_CENTER.y) if BRIDGE.has_point(feet) else 0.


static func project_feet(lens, feet: Vector2) -> Vector2:
	var position: Vector2 = lens.project(feet)
	var h := height_at(feet)
	return lens.snap_pixel(position-Vector2(0,h*lens.zoom)) if h>0. else position


static func can_depart(feet: Vector2) -> bool:
	return (feet.y>=BRIDGE_CENTER.y and BRIDGE.has_point(feet) \
		and absf(feet.x-BRIDGE_CENTER.x)<CLEAR_WIDTH*.5) or LANDING.has_point(feet)


static func _walls() -> Array:
	var blocks := [Rect2(0,0,SIZE.x,86),Rect2(0,86,60,QUAY-86),Rect2(SIZE.x-60,86,60,QUAY-86)]
	blocks.append(Rect2(0,QUAY-12,BRIDGE.position.x,12))
	blocks.append(Rect2(BRIDGE.end.x,QUAY-12,SIZE.x-BRIDGE.end.x,12))
	for gate in GATES:
		var plot := base(gate)
		if gate.action=="arch":
			# 朱雀门中间留出宽 50 的通道，进门后可直接走到城外一侧。
			var pier := Vector2((plot.size.x-50.)*.5,plot.size.y)
			blocks.append(Rect2(plot.position,pier))
			blocks.append(Rect2(plot.end-pier,pier))
		else:
			blocks.append(plot)
	for area in POOLS:
		blocks.append(area)
	return blocks


## 河道两边和林间尽头只用于阻挡。它们不是石台，不能再绘成封住河面的整块城墙。
static func _blocks() -> Array:
	var blocks := MASONRY.duplicate()
	blocks.append_array(Park.portal_blocks(NORTH,BOARD))
	for zone: Rect2 in [Rect2(BRIDGE_CENTER.x-CLEAR_WIDTH*.5,BRIDGE.position.y,CLEAR_WIDTH,BRIDGE.size.y),LANDING]:
		blocks.append(Rect2(0,zone.position.y,zone.position.x,zone.size.y))
		blocks.append(Rect2(zone.end.x,zone.position.y,SIZE.x-zone.end.x,zone.size.y))
	blocks.append(Rect2(0,LANDING.end.y,SIZE.x,SIZE.y-LANDING.end.y))
	return blocks


## 舆图正北朝上。黄金标记为交互面，南侧浅石桥接到林道。

static func chart() -> Texture2D:
	if _chart: return _chart
	var p := preload("res://tools/pixel/brush.gd").new(333,222)
	p.image.fill(Color("769559"))
	var scale := Vector2(333,222)/SIZE
	for y in [436,766,920]:
		p.bar(12,roundi(y*scale.y)-5,310,10,Color("c6b887"))
	for x in [270,602,1318,1650]:
		p.bar(roundi(x*scale.x)-7,35,14,110,Color("c6b887"))
	p.bar(150,42,33,roundi(QUAY*scale.y)-42,Color("d7cda8"))
	var cy := roundi(CENTER.y*scale.y)
	p.oval(166,cy,25,21,Color("dfd0a6"))
	p.oval(166,cy,17,14,Color("547478"))
	p.oval(166,cy,14,11,Color("cebe94"))
	var top := roundi(QUAY*scale.y)
	var bottom := roundi(BANK*scale.y)
	p.bar(0,top,333,bottom-top,Color("397880"))
	for row in range(top+3,bottom,5):
		for col in range((row*7)%21,330,24):
			p.bar(col,row,8,1,Color("508d8a"))
	# 承天殿后沿两侧石径通向花园门，不覆盖正殿地基。
	for s: int in [-1,1]:
		p.bar(161+s*25,24,11,45,Color("d7cda8"))
	p.bar(135,23,63,10,Color("d7cda8"))
	p.bar(154,19,25,9,Color("375e46"))
	p.bar(153,17,27,4,Color("293e43"))
	p.bar(163,21,7,8,Color("ffda7e"))
	p.oval(144,20,5,4,Color("e69c8f"))
	p.oval(187,20,5,4,Color("e69c8f"))
	for area in MASONRY:
		var b := Rect2i(Rect2(area.position*scale,area.size*scale))
		var tint := Color("397880") if area in POOLS else Color("46524e")
		p.bar(b.position.x,b.position.y,b.size.x,b.size.y,tint)
		p.bar(b.position.x,b.position.y,b.size.x,1,Color("abc38b"))
	for gate in GATES:
		var plot := base(gate)
		var x := roundi(plot.get_center().x*scale.x)
		var y := roundi(plot.get_center().y*scale.y)
		var w := roundi(plot.size.x*.5*scale.x)
		p.bar(x-w,y-6,2*w,13,Color("4f302f"))
		p.bar(x-w+2,y-4,2*w-4,10,Color("994937"))
		p.poly([x-w-3,y-3,x-w+5,y-13,x+w-5,y-13,x+w+3,y-3],Color("243c4a"))
		p.line(x-w+5,y-13,x+w-5,y-13,Color("ebb75e"),2)
		if gate.action=="arch":
			p.bar(x-4,y,9,9,Color("d7cda8"))
		else:
			p.bar(x-3,roundi(gate.at.y*scale.y)-3,7,6,Color("ffda7e"))
	var mid := roundi(BRIDGE_CENTER.x*scale.x)
	p.bar(mid-9,top-4,19,bottom-top+8,Color("e8dcc0"))
	p.bar(mid-6,top-4,13,bottom-top+18,Color("b59d70"))
	for s: int in [-1,1]:
		p.bar(mid+s*8,top-4,1,bottom-top+8,Color("544a42"))
		for row in range(top-3,bottom+5,6):
			p.bar(mid+s*8-1,row,3,3,Color("faf1d9"))
		for col in range(12,159,17):
			p.oval(mid+s*(col+9),bottom+7+col%11,6,5,Color("416942"))
	p.bar(mid-4,roundi(EXIT.at.y*scale.y)-3,9,7,Color("ffda7e"))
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
