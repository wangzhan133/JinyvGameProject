extends RefCounted
## 精灵花园是独立草原。场景和地形共用脚点，所有行走范围均离开水岸与树根。
const SIZE := Vector2(1344,992)
const CENTER := Vector2(672,492)
const SPAWN := Vector2(672,682)
const FEET := Vector2(0,8)
const BOUNDS := Rect2(80,88,1184,796)
const GATE := Vector2(672,840)
const BOARD := Vector2(812,770)
const GATE_SIZE := Vector2(148,32)
const CLEAR := 66.
const BOARD_SIZE := Vector2(88,24)
const PONDS := [Vector4(320,497,112,68),Vector4(1020,379,130,83)]
const BLOSSOMS := [
	Vector2(151,233),Vector2(233,180),Vector2(393,256),Vector2(531,137),
	Vector2(786,172),Vector2(897,214),Vector2(1117,159),Vector2(1190,302),
	Vector2(161,434),Vector2(257,622),Vector2(136,730),Vector2(351,802),
	Vector2(469,736),Vector2(1038,698),Vector2(1093,813),Vector2(1183,578),
	Vector2(556,364),Vector2(810,452)
]
const LAMPS := [
	Vector2(587,778),Vector2(755,820),Vector2(433,626),Vector2(895,602),
	Vector2(342,354),Vector2(674,188),Vector2(973,489),Vector2(1130,631)
]
const POINTS := [
	Vector2(562,654),Vector2(777,666),Vector2(678,528),Vector2(524,535),
	Vector2(798,560),Vector2(898,645),Vector2(460,697),Vector2(673,456),
	Vector2(916,496),Vector2(488,432),Vector2(718,353),Vector2(604,266)
]
static var WALLS := _walls()


static func portal_blocks(center: Vector2,board: Vector2) -> Array[Rect2]:
	var side := (GATE_SIZE.x-CLEAR)*.5
	return [
		Rect2(center-GATE_SIZE*.5, Vector2(side,GATE_SIZE.y)),
		Rect2(center+Vector2(CLEAR*.5,-GATE_SIZE.y*.5),Vector2(side,GATE_SIZE.y)),
		Rect2(board-BOARD_SIZE*.5,BOARD_SIZE)
	]


static func _walls() -> Array[Rect2]:
	var parts := portal_blocks(GATE,BOARD)
	parts.append_array([
		Rect2(0,0,SIZE.x,BOUNDS.position.y),Rect2(0,BOUNDS.end.y,SIZE.x,SIZE.y-BOUNDS.end.y),
		Rect2(0,0,BOUNDS.position.x,SIZE.y),Rect2(BOUNDS.end.x,0,SIZE.x-BOUNDS.end.x,SIZE.y)
	])
	for p: Vector2 in BLOSSOMS:
		parts.append(Rect2(p-Vector2(8,6),Vector2(16,12)))
	for p: Vector2 in LAMPS:
		parts.append(Rect2(p-Vector2(4,4),Vector2(8,8)))
	return parts


static func water_distance(p: Vector2) -> float:
	var d := 500.
	for pond: Vector4 in PONDS:
		var off := p-Vector2(pond.x,pond.y)
		d = minf(d,(Vector2(off.x/pond.z,off.y/pond.w).length()-1.)*pond.w)
	return d


static func on_trail(p: Vector2) -> float:
	# 园路为环道、两条弯曲支路和南北花径。中心圆场为赏花坪。
	var q := p-CENTER
	var loop := absf((q/Vector2(468,278)).length()-1.)*305.-18.
	var stem := absf(q.x-19.*sin(q.y*.017)*smoothstep(5.,120.,absf(q.y)))-17.
	if absf(q.y)>302. and q.y<0.: stem=100.
	if q.y>220.: stem=absf(q.x)-29.
	var branch := absf(q.y-122.*sin(q.x*.0082)) - 14.
	if absf(q.x)>472.: branch=100.
	return minf(minf(loop,stem),minf(branch,q.length()-59.))


static func can_roam(p: Vector2, space := 15.) -> bool:
	if not BOUNDS.grow(-space).has_point(p) or water_distance(p)<space+12.: return false
	if p.y>751. and absf(p.x-GATE.x)<202.: return false
	for part in WALLS:
		if part.grow(space).has_point(p): return false
	return true


static func build(parent: Node2D) -> void:
	var body := StaticBody2D.new()
	body.name = "GardenBanks"
	parent.add_child(body)
	for zone: Rect2 in WALLS:
		var shape := RectangleShape2D.new()
		shape.size=zone.size
		var obstacle := CollisionShape2D.new()
		obstacle.shape=shape
		obstacle.position=zone.get_center()
		body.add_child(obstacle)
	for pond: Vector4 in PONDS:
		var points := PackedVector2Array()
		for k in 36:
			points.append(Vector2(pond.x,pond.y)+Vector2.from_angle(TAU*k/36.)*Vector2(pond.z+12.,pond.w+10.))
		var boundary := CollisionPolygon2D.new()
		boundary.polygon=points
		body.add_child(boundary)


static func region(p: Vector2) -> String:
	if water_distance(p)<96.: return "莲花汀"
	if p.y<356.: return "桃林"
	if p.y>600.: return "迎春径"
	return "芳草坪"


static func hit_board(lens,board: Vector2,where: Vector2) -> bool:
	# 点击区域按告示的两个立柱与屋檐投影，侧看时不会拦住旁边的精灵。
	var p: Vector2=lens.project(board)
	var z: float=lens.zoom
	var half := absf(lens.world_to_view.x.x)*46.+absf(lens.world_to_view.y.x)*12.
	var h := absf(lens.world_to_view.x.y)*42.
	return Rect2(p-Vector2(half,90.*z+h),Vector2(half*2.,90.*z+h*2.)).has_point(where)


## 先在入园处安排一小群，再逐圈填充各处草坪。名册没有展示数量上限。
static func places(count: int) -> Array[Vector2]:
	var cells: Array[Vector2] = []
	for p: Vector2 in POINTS:
		if cells.size()>=count: return cells
		if can_roam(p): cells.append(p)
	var gen := RandomNumberGenerator.new()
	gen.seed=271986
	var gap := 84.
	while cells.size()<count:
		var batch: Array[Vector2] = []
		var row := 0
		var y := BOUNDS.position.y+50.
		while y<BOUNDS.end.y-25.:
			var x := BOUNDS.position.x+40.+(row%2)*gap*.5
			while x<BOUNDS.end.x-30.:
				var pt := Vector2(x,y) + Vector2(gen.randf_range(-5.,5.),gen.randf_range(-5.,5.))
				var good := can_roam(pt,20.)
				if good:
					for used in cells:
						if used.distance_squared_to(pt)<gap*gap*.5:
							good=false
							break
				if good: batch.append(pt)
				x+=gap
			y+=gap*.87
			row+=1
		while not batch.is_empty() and cells.size()<count:
			cells.append(batch.pop_at(gen.randi_range(0,batch.size()-1)))
		gap=maxf(14.,gap*.66)
		if gap==14. and cells.size()<count:
			# 极大收藏仍按原记录逐只入园，无需丢弃或合并同种精灵。
			while cells.size()<count:
				var next := BOUNDS.position+Vector2(gen.randf(),gen.randf())*BOUNDS.size
				if can_roam(next): cells.append(next)
	return cells
