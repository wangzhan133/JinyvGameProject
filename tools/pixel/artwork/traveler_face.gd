extends "res://tools/pixel/brush.gd"
## 主角的头部与衣料色阶。各朝向先画发团，再分出额发、侧鬓与颈后的碎发。
const OUT := Color("0f1423")
const DEEP := Color("141c30")
const NIGHT := Color("1d2a42")
const BLUE := Color("2c4261")
const RIM := Color("506887")
const STEEL := Color("829bb0")
const SILVER := Color("b4d0d5")
const BRIGHT := Color("eef7e6")
const HAIR := Color("201f32")
const LOCK := Color("303046")
const SHEEN := Color("464862")
const GLOSS := Color("686884")
const RAY := Color("9091a6")
const BLOOD := Color("511e31")
const CRIMSON := Color("a63140")
const VERMILION := Color("e05545")
const CORAL := Color("ff9870")
const BRONZE := Color("815030")
const BRASS := Color("c48840")
const GOLD := Color("f1bc5f")
const LEAF := Color("ffe9a4")
const TEAL := Color("155161")
const KING := Color("19777a")
const AQUA := Color("39b5b1")
const LIGHT := Color("98f5dd")
const SHADE := Color("874649")
const TAN := Color("c17360")
const PEACH := Color("ebaa83")
const SKIN := Color("ffcf9e")
const PALE := Color("ffe7bc")


func _flat(pos: Vector2i, points: Array, tint: Color) -> void:
	var pts := points.duplicate()
	for i in range(0,pts.size(),2):
		pts[i]+=pos.x
		pts[i+1]+=pos.y
	poly(pts,tint)


func _path(pos: Vector2i, points: Array, tint: Color, size := 1) -> void:
	for i in range(2,points.size(),2):
		line(pos.x+points[i-2],pos.y+points[i-1],pos.x+points[i],pos.y+points[i+1],tint,size)


func _line(a: Vector2i,b: Vector2i,c: Color,size := 1) -> void:
	line(a.x,a.y,b.x,b.y,c,size)


func _gem(pos: Vector2i, r := 3) -> void:
	_flat(pos,[0,-r-1, r+1,0, 0,r+1, -r-1,0],OUT)
	_flat(pos,[0,-r, r,0, 0,r, -r,0],BRASS)
	_flat(pos,[0,-r+1, r-1,0, 0,r-1, -r+1,0],AQUA)
	dot(pos.x,pos.y-1,LIGHT)
	dot(pos.x+1,pos.y,TEAL)


func _eye(c: Vector2i,width: int,blink: bool,look: int) -> void:
	var x := c.x
	var y := c.y
	var l := x-width/2
	if blink:
		line(l,y+1,l+width-1,y+1,HAIR)
		dot(l+width-1,y,SHADE)
		return
	bar(l-1,y-1,width+1,1,OUT)
	bar(l,y,width,3,SHADE)
	bar(l,y,width,2,BRIGHT)
	var ix := clampi(x+look,l+1,l+width-2)
	bar(ix-1,y,3,3,BRONZE)
	bar(ix,y,1,2,OUT)
	bar(ix-1,y+2,3,1,GOLD)
	dot(ix-1,y,Color.WHITE)
	dot(ix,y+2,LEAF)
	dot(l-1,y,HAIR)
	dot(l+width-1,y,HAIR)
	bar(l,y+3,width-1,1,PEACH)


func _face_plate(c: Vector2i,row: int,blink: bool) -> void:
	match row:
		0:
			_flat(c,[-10,-5,9,-5,10,5,7,10,2,13,-2,13,-8,10,-10,5],SHADE)
			_flat(c,[-9,-4,8,-4,8,6,5,10,1,12,-2,12,-7,9,-9,5],PEACH)
			_flat(c,[-7,-2,7,-2,7,7,3,10,0,11,-5,9,-7,7],SKIN)
			_flat(c,[-5,3,4,2,5,6,2,9,-4,8],PALE)
			_eye(c+Vector2i(-4,3),5,blink,0)
			_eye(c+Vector2i(4,3),5,blink,0)
			dot(c.x+1,c.y+6,PEACH)
			bar(c.x-1,c.y+9,3,1,TAN)
			dot(c.x-5,c.y+7,PEACH)
		1:
			_flat(c,[-8,-3,10,-4,11,5,9,9,5,13,0,12,-6,9,-8,4],SHADE)
			_flat(c,[-7,-3,10,-3,10,6,7,10,4,12,-1,10,-6,8],PEACH)
			_flat(c,[-5,-1,9,-1,10,5,7,10,3,11,-3,8],SKIN)
			_flat(c,[-2,3,8,2,8,7,6,10,2,9],PALE)
			_eye(c+Vector2i(0,3),5,blink,0)
			_eye(c+Vector2i(8,3),3,blink,0)
			bar(c.x+4,c.y+9,3,1,TAN)
			dot(c.x+6,c.y+6,PEACH)
		2:
			_flat(c,[-3,-4,10,-5,11,2,13,6,11,6,10,10,6,12,-2,9],SHADE)
			_flat(c,[-2,-3,10,-3,10,2,12,5,10,6,9,10,6,11,-1,8],SKIN)
			_flat(c,[3,0,9,-2,10,5,8,9,4,8],PALE)
			_eye(c+Vector2i(6,3),5,blink,1)
			bar(c.x+9,c.y+8,2,1,TAN)
		3:
			_flat(c,[8,0,10,-1,11,4,8,9,6,8],TAN)
			_flat(c,[9,2,10,1,10,5,9,6],SKIN)
			_path(c,[8,-3,8,1,7,4,7,8],HAIR,2)
	if row in [1,2,3]:
		var ear := c+Vector2i([-1,-6,-1,7][row],6)
		oval(ear.x,ear.y,1,2,SHADE)
		oval(ear.x,ear.y-1,1,1,PEACH)
		dot(ear.x,ear.y,TAN)


func _head(c: Vector2i,row: int,blink: bool,wave: int) -> void:
	var rear := row>=3
	var side := row==2
	# 半束发髻与铜钗，保留原本的短发轮廓，靠风的几缕形成错层。
	var pin_x: int=[-6,-8,-9,-7,0][row]
	var tie := c+Vector2i(pin_x,-12)
	oval(tie.x,tie.y,5,5,OUT)
	oval(tie.x,tie.y-1,4,3,HAIR)
	_path(tie,[-4,-1,-2,-4,2,-4,3,-2],SHEEN,2)
	_path(tie,[-3,-3,-1,-4,1,-3],GLOSS)
	_path(tie,[-6,2,-3,0,2,0,5,1],BRONZE,3)
	_path(tie,[-6,1,-3,-1,1,-1,4,0],GOLD)
	_flat(c,[-13,-4,-9,-11,-3,-14,6,-13,11,-9,13,-4,12,7,10,12,
		9,7,6,12,3,10,-1,13,-4,11,-6,14,-10,9,-12,12,-13,6,-15+wave,7,-13,1],OUT)
	_flat(c,[-12,-4,-8,-11,0,-13,7,-11,11,-7,12,0,10,9,6,6,3,11,-3,10,-5,12,-9,7,-12,9,-11,4,-13,5],HAIR)
	_flat(c,[-12,-5,-6,-11,1,-12,9,-9,10,-4,6,0,0,3,-5,0,-11,2],LOCK)
	_flat(c,[-11,-5,-6,-11,0,-11,-5,-8,-8,-5,-9,1,-11,4],SHEEN)
	_flat(c,[-5,-8,1,-12,7,-10,11,-5,9,-4,5,-8,1,-8,-3,-5],SHEEN)
	_path(c,[-11,-5,-8,-9,-5,-10],GLOSS)
	_path(c,[-7,-5,-5,-7,0,-9,4,-8],GLOSS)
	_path(c,[1,-11,5,-10,9,-7],GLOSS)
	bar(c.x-10,c.y-6,2,1,RAY)
	bar(c.x-5,c.y-6,3,1,RAY)
	dot(c.x+7,c.y-7,RAY)
	if rear:
		_flat(c,[-10,-3,-3,0,3,-1,10,-4,9,6,5,11,4,7,1,12,-2,9,-4,12,-7,8,-8,10],LOCK)
		_flat(c,[-10,-2,-5,3,-6,9,-4,12,-8,9],HAIR)
		_flat(c,[-4,1,1,3,7,-1,4,5,0,9,-2,10],HAIR)
		_path(c,[-10,-4,-7,-2,-2,-1,3,-1,7,-3],SHEEN)
		_path(c,[-9,-2,-7,2,-8,6],GLOSS)
		_path(c,[5,2,4,5,1,8],SHEEN)
		_path(c,[-3,4,-4,7,-3,10],SHEEN)
		_path(c,[9,-3,10,3,8,7],SHEEN)
		if row==3: _face_plate(c,row,blink)
	else:
		_face_plate(c,row,blink)
		# 分束刘海给眼睛留出高光，额前一缕随转向移到鼻侧。
		var x: int=[0,3,4][row]
		_flat(c,[-8,-6,-1,-7,x+4,-6,x+2,-2,x,2,x-1,6,x-3,2,x-3,-1,-6,2,-5,-1,-9,3],HAIR)
		_flat(c,[-5,-5,1,-7,x+3,-5,x,0,x-1,3,x-2,0,x-1,-4,-4,-1,-7,0],LOCK)
		_path(c,[x-3,-5,x,-6,x+1,-5,x,-3],SHEEN)
		_path(c,[x-1,-5,x,-5],GLOSS)
		_flat(c,[x+3,-6,10,-7,12,-4,13,2,9,-2,9,1,x+4,-2],HAIR)
		_flat(c,[x+4,-5,9,-6,11,-3,10,-2,7,-4],SHEEN)
		_path(c,[x+3,-3,x+5,-1,x+7,0],LOCK)
		_flat(c,[-12,-5,-8,-5,-6,-2,-8,3,-7,10,-9+wave,14,-11,7,-13,10,-11,4],HAIR)
		_flat(c,[-11,-3,-9,-2,-9,4,-8,8,-10,11,-11,5],SHEEN)
		_path(c,[-10,-2,-10,2,-9,4],GLOSS)
		if side:
			_flat(c,[-7,-4,0,-5,3,-1,1,4,2,9,0,12,-1,6,-4,2,-4,9,-6,3],LOCK)
			_path(c,[-3,-4,0,-1,0,3],SHEEN)
		elif row==0:
			_flat(c,[10,-3,12,-1,12,7,10,13,9,6,8,8,8,3],LOCK)
			_path(c,[10,-1,11,2,10,6],SHEEN)
	var accent := c+Vector2i([-10,-10,-7,-6,0][row],[-3,-3,-4,-3,-1][row])
	if rear:
		_path(accent,[-6,-3,-3,-1,0,0,4,-1,7,-3],BRONZE,2)
		_path(accent,[-5,-3,-2,-1,1,-1,5,-2],GOLD)
		_path(accent,[-1,2,-2,5,-1+wave,9],CRIMSON,2)
		_path(accent,[1,2,2,5,2+wave,7],VERMILION)
	else:
		_path(accent,[-4,-4,-1,-3,1,-1],BRONZE,2)
		_path(accent,[-4,-5,-1,-4,1,-2],GOLD)
		dot(accent.x-4,accent.y-5,LEAF)
	_gem(accent,3 if rear else 2)
	var jewel := c+Vector2i([-9,-6,-1,8,8][row],7)
	if row!=4:
		_path(jewel,[0,0,0,3,wave,5],BRASS)
		bar(jewel.x-1,jewel.y,2,2,LEAF)
		bar(jewel.x+wave-1,jewel.y+4,2,3,AQUA)
		dot(jewel.x+wave-1,jewel.y+4,LIGHT)
