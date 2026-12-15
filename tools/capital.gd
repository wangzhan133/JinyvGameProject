extends RefCounted
## 景物、门前交互点和阻挡区都按同一张 1536 × 1024 舆图的像素坐标标定。
## 门前坐标是角色的脚底，角色原点相对脚底高 8 个世界像素。

const MAP := preload("res://assets/palace/capital.png")
const SCALE := 0.625
const SIZE := Vector2(960, 640)
const FEET := Vector2(0, 8)
# 鲸纹南沿即正街，出生后四个方向都能沿直线到达服务点或城门。
const SPAWN := Vector2(768, 568) * SCALE - FEET

# 分区顺序同时用于舆图。牌匾挂在建筑上，交互点留在台阶、店门或场地入口。
const GATES := [
	{"title": "玄武门", "label": "北行 · 前往树林", "action": "forest", "at": Vector2(768, 224), "sign": Vector2(768, 109)},
	{"title": "朱雀门", "label": "南行 · 前往平原", "action": "plain", "at": Vector2(768, 768), "sign": Vector2(768, 845)},
	{"title": "武英殿", "label": "查看试炼告示", "action": "trial_notice", "at": Vector2(382, 261), "sign": Vector2(382, 151)},
	{"title": "文华殿", "label": "查看皇城舆图", "action": "map", "at": Vector2(1152, 261), "sign": Vector2(1152, 151)},

	{"title": "药草堂", "label": "药草堂 · 潮露果", "action": "herb", "at": Vector2(265, 555), "sign": Vector2(253, 442)},
	{"title": "潮汐商店", "label": "光顾潮汐商店", "action": "shop", "at": Vector2(471, 555), "sign": Vector2(466, 438)},
	{"title": "铁砧铺", "label": "铁砧铺 · 潮鳞甲与饰品", "action": "smith", "at": Vector2(268, 834), "sign": Vector2(306, 680)},
	{"title": "告示坊", "label": "查看出城告示", "action": "notice", "at": Vector2(533, 834), "sign": Vector2(533, 724)},

	{"title": "精灵仓库", "label": "存取精灵", "action": "pc", "at": Vector2(1068, 558), "sign": Vector2(1067, 447)},
	{"title": "进化祭坛", "label": "查看进化条件", "action": "altar", "at": Vector2(1307, 542), "sign": Vector2(1307, 393)},
	{"title": "演武场", "label": "参加涨潮竞技场", "action": "arena", "at": Vector2(901, 735), "sign": Vector2(1038, 641)},
	{"title": "安澜居", "label": "进入安澜居", "action": "home", "at": Vector2(1304, 836), "sign": Vector2(1304, 665)}
]
const ATTENDANTS := {"seller": Vector2(523, 547), "keeper": Vector2(1018, 547)}

# 灯心与窗棂随建筑一起标定。灯座落地位置另设碰撞，悬挂的灯笼不阻挡通行。
const LAMPS := [
	Vector2(315, 307), Vector2(452, 307), Vector2(659, 273), Vector2(877, 273),
	Vector2(1084, 307), Vector2(1221, 307), Vector2(587, 387), Vector2(948, 387),
	Vector2(121, 529), Vector2(1415, 529), Vector2(594, 610), Vector2(909, 610)
]
const WINDOWS := [
	Vector2(335, 228), Vector2(433, 228), Vector2(1103, 228), Vector2(1201, 228),
	Vector2(650, 177), Vector2(886, 177), Vector2(395, 473), Vector2(566, 473),
	Vector2(253, 496), Vector2(468, 502), Vector2(1067, 496), Vector2(269, 766),
	Vector2(353, 687), Vector2(1265, 688), Vector2(1340, 688), Vector2(768, 902)
]

# 北面三段台阶、东西两条横街和南墙内的沿城路互通。用脚底检测，不把飞檐算成墙。
const BLOCKS := [
	Rect2(0, 0, 1536, 205), Rect2(0, 205, 105, 653), Rect2(1430, 205, 106, 653),
	Rect2(0, 858, 1536, 166),
	# 北门、两侧殿宇与御苑，留出三条直上台阶的通道。
	Rect2(105, 205, 630, 36), Rect2(801, 205, 629, 36),
	Rect2(105, 241, 231, 117), Rect2(429, 241, 237, 117),
	Rect2(869, 241, 237, 117), Rect2(1199, 241, 231, 117),
	Rect2(666, 241, 19, 86), Rect2(850, 241, 19, 86),
	# 西市和东坊正街。祭坛留出南向登阶口，牌坊两侧的灯柱只挡住底座。
	Rect2(138, 406, 222, 136), Rect2(360, 406, 214, 134),
	Rect2(949, 405, 258, 142), Rect2(1207, 408, 197, 101),
	Rect2(1207, 509, 69, 38), Rect2(1340, 509, 64, 38),
	Rect2(579, 415, 16, 22), Rect2(940, 415, 16, 22),
	Rect2(105, 545, 25, 33), Rect2(1406, 545, 24, 33),
	# 西南作坊与告示牌。沿南墙的街道从炉前通往朱雀门。
	Rect2(105, 608, 119, 210), Rect2(224, 645, 66, 173),
	Rect2(290, 606, 176, 212), Rect2(466, 606, 119, 82),
	Rect2(585, 632, 14, 24), Rect2(489, 738, 90, 80),
	# 与御道相接的演武场西口、安澜居南院门，以及正南的门楼。
	Rect2(904, 632, 13, 24), Rect2(917, 608, 244, 214),
	Rect2(1169, 606, 254, 172), Rect2(1169, 778, 111, 48), Rect2(1328, 778, 95, 48),
	Rect2(679, 787, 178, 71), Rect2(659, 811, 218, 47)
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
