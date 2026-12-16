extends RefCounted
## 世界坐标是唯一输入。采样点、地貌、出生点、树根都不依赖区块加载顺序。
## 地图每格 16，区块 16×16 格。岸高图 8 单位采一次，由相邻区块共享边缘采样。
enum { PLAIN, BEACH, OCEAN, DESERT, JUNGLE, FOREST, RIVER, BRIDGE }
const TITLES := ["平原","沙滩","海洋","沙漠","丛林","森林","河流","木桥"]
const CHUNK := 256
const SAMPLE := 8
const EDGE := CHUNK / SAMPLE
const BRIDGE_RECT := Rect2(-334, -18, 152, 36)
const COAST_MARGIN := 11. # 最高潮位高出常水位 8.4，再为岸线噪声留出 2.6。
const FOOTPRINT := [Vector2.ZERO,Vector2(-5,-3),Vector2(5,-3),Vector2(-5,3),Vector2(5,3)]
const WOODY := ["oak","birch","pine","fir","jungle","palm","cypress"]
const TREES := [
	["oak","birch"], ["palm"], [], ["cactus","boulder"], ["jungle","palm","jungle"],
	["pine","fir","birch","oak"], [], []
]
const LOW := [
	["rush","flowers","shrub","rock","rush"], ["shells","rock","reeds"], [], ["dry","rock","dry"],
	["fern","shrub","flowers","fern","mushroom"], ["shrub","mushroom","fern","rock","rush"], ["lotus","reeds"], []
]
const CANOPY := [.075,.052,0.,.085,.285,.245,0.,0.]
const GROUND := [.30,.18,0.,.16,.46,.39,.10,0.]
const FAMILIES := [[0,0,1,2,3],[6],[],[0,3,3],[2,4,1],[2,4,4,1],[5],[]]
const JELLY := 5
const CRAB := 6

var world_seed: int
var _continent: FastNoiseLite
var _flow: FastNoiseLite
var _rainfall: FastNoiseLite
var _heat: FastNoiseLite
var _warp: FastNoiseLite
var _chunks := {}


func _init(world_id: int) -> void:
	world_seed = world_id
	_continent = _noise(1, .00061, 4)
	_flow = _noise(2, .00053, 2)
	_rainfall = _noise(3, .00093, 3)
	_heat = _noise(4, .00072, 2)
	_warp = _noise(5, .0021, 3)


func _noise(index: int, scale: float, octaves: int) -> FastNoiseLite:
	var source := FastNoiseLite.new()
	source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	source.seed = (world_seed + index * 195457) & 0x7fffffff
	source.frequency = scale
	source.fractal_octaves = octaves
	source.fractal_gain = .42
	return source


static func key(pos: Vector2) -> Vector2i:
	return Vector2i((pos / CHUNK).floor())


func random_at(k: Vector2i, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, k.x, k.y, salt])
	return rng


## R 岸高、G 湿度、B 温度、A 河道。近城有一条穿过木桥的支流，
## 往外连续混入大陆架和水系噪声，不用预制地图片段，也不平铺世界。
func climate(x: float, y: float) -> Color:
	var radius := sqrt(x*x+y*y)
	var irregular := _warp.get_noise_2d(x,y)
	var a := x + irregular*103.
	var b := y + _warp.get_noise_2d(x+1701.,y)*103.
	var sea := (_continent.get_noise_2d(a,b)+.205)*640.
	sea += maxf(0.,755.-radius)*1.35
	sea = maxf(sea, (455.-radius)*.80+irregular*46.)
	var stream := absf(_flow.get_noise_2d(a,b))*575.-30.
	stream += maxf(0.,610.-radius)*.39
	var center := -258. + _warp.get_noise_2d(-104.,y)*108.*smoothstep(24.,260.,absf(y))
	var tributary := absf(x-center) - 42. - irregular*15.
	tributary += maxf(0.,absf(y)-790.)*.52
	var river := minf(stream,tributary)
	var bank := minf(sea,river) - pow(maxf(0.,24.-absf(sea-river)),2.)/96.
	var blend := smoothstep(194.,620.,radius)
	var wet := _rainfall.get_noise_2d(a,b)*blend
	var temp := _heat.get_noise_2d(a,b)*blend
	# 河口归入海域，避免在潮水盖住沙洲时留下可钻过的狭缝。
	return Color(clampf(.5+bank/192.,0.,1.),.5+.5*wet,.5+.5*temp,float(river<sea and sea>COAST_MARGIN))


static func biome(c: Color) -> int:
	var height := (c.r-.5)*192.
	if height < 0.:
		return RIVER if c.a>=.5 else OCEAN
	if height < lerpf(58.,40.,c.a):
		return BEACH
	if c.g<.438 and c.b>.524:
		return DESERT
	if c.g>.55:
		return JUNGLE if c.b>.531 else FOREST
	return PLAIN


func biome_at(p: Vector2) -> int:
	if BRIDGE_RECT.has_point(p):
		return BRIDGE
	return biome(climate(p.x, p.y))


## 树根也要落在草面上。把土路、沙丘混色和海滩噪声最宽的边缘算进去。
func grass_at(p: Vector2) -> bool:
	if BRIDGE_RECT.grow(8.).has_point(p): return false
	var center := 30.*sin((p.x+227.)*.008)*smoothstep(-180.,40.,p.x)
	if p.x>-868. and p.x<702. and absf(p.y-center)<34.: return false
	for offset in FOOTPRINT:
		var c := climate(p.x+offset.x,p.y+offset.y)
		if (c.r-.5)*192.<lerpf(58.,40.,c.a)+12.: return false
		if c.b>.5 and c.g<.515: return false
	return true


## 物理岸线按最高潮位预留安全带。河流和海洋汇合时，海岸优先。
## 不依赖局部渲染缓存，因此后台房间、客机和单机判断一致。
func is_sea(p: Vector2, margin := 0.) -> bool:
	var c := climate(p.x,p.y)
	return c.a<.5 and (c.r-.5)*192. <= margin


func can_stand(feet: Vector2) -> bool:
	for d in FOOTPRINT:
		if is_sea(feet+d,COAST_MARGIN):
			return false
	return true


func habitat(p: Vector2, kind: int) -> bool:
	if BRIDGE_RECT.grow(6.).has_point(p):
		return false
	var c := climate(p.x,p.y)
	var which := biome(c)
	if kind == JELLY:
		return which == RIVER and c.r<.453 and c.a>.5
	if kind == CRAB:
		return which == BEACH and c.r>.552 and (c.r-.5)*192. < lerpf(52.,34.,c.a)
	if which == OCEAN:
		return false
	return which not in [BEACH,RIVER] and kind in FAMILIES[which]


func surface_chunk(k: Vector2i) -> Image:
	var img := Image.create_empty(EDGE,EDGE,false,Image.FORMAT_RGBA8)
	var start := k * CHUNK
	for y in EDGE:
		for x in EDGE:
			img.set_pixel(x,y,climate(start.x+x*SAMPLE,start.y+y*SAMPLE))
	return img


## 物理和渲染共享同一个配方。相邻格各退 16 像素，根部永不重叠。
func props(k: Vector2i) -> Array:
	if _chunks.has(k):
		return _chunks[k]
	var result := []
	var rng := random_at(k,37)
	for j in 16:
		var at := Vector2(k*CHUNK) + Vector2(j%4,j/4)*64. + Vector2(rng.randi_range(16,48),rng.randi_range(16,48))
		if at.length_squared()<100.*100. or BRIDGE_RECT.grow(32.).has_point(at):
			continue
		var c := climate(at.x,at.y)
		var area := biome(c)
		var rate := rng.randf()
		var tall: bool = rate < CANOPY[area]
		if tall and absf(at.x)<580. and absf(at.y-30.*sin((at.x+227.)*.008)*smoothstep(-180.,40.,at.x))<34.:
			continue
		var pool: Array = TREES[area] if tall else LOW[area]
		if pool.is_empty() or rate>float(GROUND[area])+float(CANOPY[area]):
			continue
		if area == BEACH and c.r < .56 and tall:
			continue
		if area == RIVER and c.r < .43:
			continue
		var kind: String = pool[rng.randi_range(0,pool.size()-1)]
		var prop := {"at":at, "kind":kind, "solid":tall, "flip":rng.randf()>.5,
			"slot":rng.randi_range(0,999), "seed":rng.randf()}
		# 先消费该格全部随机数，禁种位置不改变相邻格的生成结果。
		if kind in WOODY and not grass_at(at): continue
		result.append(prop)
	_chunks[k] = result
	return result


func trim(keep: Dictionary) -> void:
	for k in _chunks.keys():
		if not keep.has(k):
			_chunks.erase(k)


func open_at(p: Vector2) -> bool:
	for prop in props(key(p)):
		if prop.solid and absf(p.x-prop.at.x)<15. and absf(p.y-prop.at.y)<12.:
			return false
	return true


func encounter(k: Vector2i) -> Dictionary:
	var rng := random_at(k,81)
	# 给探索保留无怪的空地，外海不产生不可达的遭遇。
	if rng.randf() < .21:
		return {}
	for i in 12:
		var at := Vector2(k*CHUNK) + Vector2(rng.randi_range(2,13),rng.randi_range(2,13))*16. + Vector2(8,8)
		if at.length_squared() < 208.*208. or not open_at(at):
			continue
		var which := biome_at(at)
		if which in [BRIDGE,OCEAN]:
			continue
		var pool: Array = FAMILIES[which]
		var kind: int = pool[rng.randi_range(0,pool.size()-1)]
		if habitat(at,kind):
			return {"at":at,"kind":kind}
	return {}
