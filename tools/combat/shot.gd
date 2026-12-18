extends RefCounted
## 轨迹的 x 为离弦到目标的地面距离，y 为到达目标时箭头从肩线下降的屏幕原画像素。
## 自由瞄准时高度不变。瞄准身体时，纵向补偿正比于飞过的距离，与帧率无关。
const CHEST := Vector2(0,-42)
const FEET := Vector2(0,8)
const SPEED := 260.
const LIFETIME := 1.4
const START := 12.
const REACH := SPEED*LIFETIME+START
const SPREAD := .18
const TIP := 16.


static func drop(path: Vector2,travel: float) -> float:
	if path.x<.001: return 0.
	return clampf(travel/path.x,0.,1.)*path.y


static func view_leg(direction: Vector2,ground: Transform2D,path: Vector2,travel: float) -> Vector2:
	return ground.basis_xform(direction*travel)+Vector2.DOWN*drop(path,travel)


static func view_dir(direction: Vector2,ground: Transform2D,path: Vector2,travel := 0.) -> Vector2:
	var delta := ground.basis_xform(direction)
	if path.x>.001 and travel<path.x: delta.y+=path.y/path.x
	if delta.length_squared()<.00001: return ground.basis_xform(direction).normalized()
	return delta.normalized()


## 物理步内按线段进入圆形碰撞区的先后顺序结算。返回值是本步沿射线前进的距离。
static func entry(origin: Vector2,forward: Vector2,length: float,center: Vector2,radius: float) -> float:
	var rel := center-origin
	var ahead := rel.dot(forward)
	if ahead<0.: return INF
	var side := rel.cross(forward)
	var sq := radius*radius-side*side
	if sq<0.: return INF
	var half := sqrt(sq)
	if ahead-half>length: return INF
	return maxf(0.,ahead-half)
