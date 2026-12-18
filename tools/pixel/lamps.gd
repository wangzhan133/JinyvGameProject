extends RefCounted
## 一个灯位预算同时供应正面和水面。坐标以 640×360 画幅为单位，镜像另减离屏平移余量。
const LIMIT := 32
const FADE := .15 # 秒，只用于有竞争的槽位。换图、跳时直接恢复，不留下前一幅光斑。
const CENTER := Vector2(320,180)
const FRAME := Rect2(0,0,640,360)
const HERO_WEIGHT := .65
const MAIN_BONUS := 28. # 与同距离的次灯竞争时，主灯提前 28 画幅像素。
const EFFECT_BONUS := 1024.
enum { LANTERN, MAIN, EFFECT }

class Lamp:
	var key: Vector3
	var front: Vector4
	var mirror: Vector4
	var distance: float
	var gain := 0.
	var seen := false
	var effect := false

var lights := PackedVector4Array()
var reflections := PackedVector4Array()
var changed := false
var enabled := false
var _known := {}
var _order: Array[Lamp] = []
var _spare: Array[Lamp] = []
var _eye := CENTER
var _pan := Vector2.ZERO
var _level := 0.
var _step := 1.
var _written := 0
var _sort := false


func begin(eye: Vector2,pan: Vector2,level: float,dt: float,instant: bool) -> void:
	_eye = eye
	_pan = pan
	_level = level
	_step = 1. if instant else clampf(dt/FADE,0.,1.)
	_written = 0
	changed = false
	enabled = false
	_sort = false
	for lamp in _order: lamp.seen = false


## key 是固定世界灯座和高度，动态效果占独立的负高度编号。负功率表示潮汐冷光。
func offer(key: Vector3,foot: Vector2,height: float,radius: float,power: float,kind := LANTERN) -> void:
	var up := Vector2(0,height)
	var wick := foot-up
	var reflected := foot+up-_pan
	var bounds := FRAME.grow(radius)
	if radius<=0. or not (bounds.has_point(wick) or bounds.has_point(reflected)): return
	var lamp: Lamp = _known.get(key)
	if not lamp:
		lamp = Lamp.new() if _spare.is_empty() else _spare.pop_back()
		lamp.key = key
		lamp.gain = 0.
		_known[key] = lamp
		_order.append(lamp)
		_sort = true
	var score := lerpf(CENTER.distance_to(foot),_eye.distance_to(foot),HERO_WEIGHT)
	if kind==MAIN: score-=MAIN_BONUS
	if kind==EFFECT: score-=EFFECT_BONUS
	if lamp.distance!=score: _sort = true
	lamp.distance = score
	lamp.seen = true
	lamp.effect = kind==EFFECT
	var energy := power if lamp.effect else power*_level
	lamp.front = Vector4(wick.x,wick.y,radius,energy)
	lamp.mirror = Vector4(reflected.x,reflected.y,radius,energy)


static func _nearer(a: Lamp,b: Lamp) -> bool:
	return a.distance<b.distance or (a.distance==b.distance and a.key<b.key)


func finish() -> void:
	for i in range(_order.size()-1,-1,-1):
		var lamp := _order[i]
		if lamp.seen: continue
		_known.erase(lamp.key)
		_spare.append(lamp)
		_order.remove_at(i)
	if _sort: _order.sort_custom(_nearer)
	var used := mini(_order.size(),LIMIT)
	# 近灯保持亮度。技能已有自己的动作包络，不能再等一次淡入而错过命中帧。
	for i in used:
		var lamp := _order[i]
		if lamp.effect: lamp.gain = 1.
		if lamp.gain>0.:
			lamp.gain = minf(1.,lamp.gain+_step)
			_write(lamp)
	# 竞争边界的老灯淡出后，候补灯再入场。技能插入时只允许挤掉最远的尾灯。
	for i in range(used,_order.size()):
		var lamp := _order[i]
		lamp.gain = maxf(0.,lamp.gain-_step) if _written<LIMIT else 0.
		if lamp.gain>0.: _write(lamp)
	for i in used:
		if _written>=LIMIT: break
		var lamp := _order[i]
		if lamp.gain>0.: continue
		lamp.gain = _step
		_write(lamp)
	if lights.size()!=_written:
		lights.resize(_written)
		reflections.resize(_written)
		changed = true


func _write(lamp: Lamp) -> void:
	var p := lamp.front
	var q := lamp.mirror
	p.w *= lamp.gain
	q.w = p.w
	enabled = enabled or absf(p.w)>.001
	if _written==lights.size():
		lights.append(p)
		reflections.append(q)
		changed = true
	elif lights[_written]!=p or reflections[_written]!=q:
		lights[_written] = p
		reflections[_written] = q
		changed = true
	_written+=1
