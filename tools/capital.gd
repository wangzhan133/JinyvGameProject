extends RefCounted
## 景物、门前交互点和阻挡区都按同一张 1536 × 1024 舆图的像素坐标标定。
## 门前坐标是角色的脚底，角色原点相对脚底高 8 个世界像素。

const MAP := preload("res://assets/palace/capital.png")
const SCALE := 0.625
const SIZE := Vector2(960, 640)
const FEET := Vector2(0, 8)
const SPAWN := Vector2(480, 268)
const GATES := [
	{"title": "承天殿", "label": "经玄武门前往树林", "action": "forest", "at": Vector2(768, 254), "sign": Vector2(768, 162)},
	{"title": "朱雀门", "label": "南行 · 前往平原", "action": "plain", "at": Vector2(768, 810), "sign": Vector2(768, 874)},
	{"title": "文华殿", "label": "查看皇城舆图", "action": "map", "at": Vector2(349, 307), "sign": Vector2(349, 177)},
	{"title": "武英殿", "label": "查看试炼告示", "action": "notice", "at": Vector2(1186, 307), "sign": Vector2(1186, 177)},
	{"title": "药草堂", "label": "药草堂 · 潮露果", "action": "herb", "at": Vector2(196, 647), "sign": Vector2(196, 512)},
	{"title": "潮汐商店", "label": "光顾潮汐商店", "action": "shop", "at": Vector2(431, 647), "sign": Vector2(431, 512)},
	{"title": "告示坊", "label": "查看出城告示", "action": "notice", "at": Vector2(195, 858), "sign": Vector2(195, 720)},
	{"title": "铁砧铺", "label": "铁砧铺 · 潮鳞甲与饰品", "action": "smith", "at": Vector2(433, 858), "sign": Vector2(433, 720)},
	{"title": "精灵仓库", "label": "存取精灵", "action": "pc", "at": Vector2(1114, 652), "sign": Vector2(1114, 498)},
	{"title": "进化祭坛", "label": "查看进化条件", "action": "altar", "at": Vector2(1361, 652), "sign": Vector2(1361, 498)},
	{"title": "安澜居", "label": "进入安澜居", "action": "home", "at": Vector2(1113, 864), "sign": Vector2(1113, 714)},
	{"title": "演武场", "label": "参加涨潮竞技场", "action": "arena", "at": Vector2(1360, 864), "sign": Vector2(1360, 714)}
]

# 城垣与门楼、白玉台基、两侧御苑、坊市院墙。御道两侧的月门留出通往偏殿的步道。
const BLOCKS := [
	Rect2(0, 0, 1536, 240), Rect2(0, 240, 60, 684), Rect2(1476, 240, 60, 684),
	Rect2(0, 924, 1536, 100), Rect2(604, 827, 328, 107),
	Rect2(60, 238, 254, 103), Rect2(382, 238, 76, 68), Rect2(457, 238, 168, 40),
	Rect2(1222, 238, 254, 103), Rect2(1078, 238, 76, 68), Rect2(911, 238, 168, 40),
	Rect2(60, 342, 420, 33), Rect2(526, 342, 100, 33),
	Rect2(910, 342, 100, 33), Rect2(1056, 342, 420, 33),
	Rect2(630, 238, 84, 111), Rect2(822, 238, 84, 111),
	Rect2(64, 401, 399, 50), Rect2(1073, 401, 399, 50),
	Rect2(526, 401, 59, 115), Rect2(951, 401, 59, 115),
	Rect2(93, 485, 206, 145), Rect2(332, 485, 199, 145),
	Rect2(1006, 476, 212, 159), Rect2(1256, 476, 212, 159),
	Rect2(95, 690, 205, 148), Rect2(332, 690, 199, 148),
	Rect2(1006, 693, 212, 153), Rect2(1256, 693, 212, 153),
	Rect2(552, 554, 39, 77), Rect2(945, 554, 39, 77),
	Rect2(552, 696, 39, 151), Rect2(945, 696, 39, 151),
	Rect2(61, 891, 543, 34), Rect2(932, 891, 544, 34)
]


static func build(parent: Node2D) -> void:
	var ground := Sprite2D.new()
	ground.name = "ImperialCourt"
	ground.texture = MAP
	ground.centered = false
	ground.scale = Vector2.ONE * SCALE
	ground.z_index = -20
	parent.add_child(ground)
	var walls := StaticBody2D.new()
	walls.name = "PalaceWalls"
	parent.add_child(walls)
	for area in BLOCKS:
		var shape := RectangleShape2D.new()
		shape.size = area.size * SCALE
		var obstacle := CollisionShape2D.new()
		obstacle.position = area.get_center() * SCALE
		obstacle.shape = shape
		walls.add_child(obstacle)
