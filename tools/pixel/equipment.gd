extends "res://tools/pixel/brush.gd"
const TEAL := Color("56d6cb")
const GOLD := Color("eda647")


func _init() -> void:
	super(32, 32)


func lance() -> Image:
	line(3,28,28,3,Color("594440"),2)
	line(6,25,25,6,Color("a39180"))
	for side in [-1,1]:
		var a := 16 + int(side)*9
		line(a-2,30-a,a+2,34-a,Color("8f8584"))
		line(a,32-a,16+int(side)*12,16-int(side)*12,Color("828080"),3)
		line(a,32-a,16+int(side)*14,16-int(side)*14,Color("eeedec"))
		bar(a-1,31-a,2,2,Color("dfc789"))
	return finish()


func sword() -> Image:
	image = Image.create_empty(32,12,false,Image.FORMAT_RGBA8)
	w=32
	h=12
	bar(2,5,10,3,Color("53323c"))
	bar(2,5,9,1,GOLD)
	poly([8,4,24,3,30,5,24,8,8,8],Color("347899"))
	path([9,5,24,4,29,5],Color("e1fff7"),2)
	line(10,6,26,6,Color("60d8de"))
	path([6,2,8,4,8,7,6,9],Color("eda647"),2)
	bar(7,5,3,2,Color("ffe697"))
	bar(2,5,2,3,TEAL)
	return finish()


func bow() -> Image:
	# 装备图标有独立的握点和大小。
	w = 32
	h = 44
	image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	# 这里仅生成弓臂，内侧弓弦由动作控制器连接两个弓梢。
	var limb := [7,6,12,8,16,13,18,20,18,24,16,31,12,36,7,38]
	path(limb, Color("6f3c32"),3)
	path(limb, Color("d18749"))
	for sy in [1,-1]:
		var cy := 22 + int(sy)*10
		line(15,cy-int(sy)*2,18,cy,TEAL,2)
		bar(15,cy,3,1,GOLD)
		bar(7,22+int(sy)*16,3,1,Color("ffdb76"))
	bar(17,19,3,6,Color("583433"))
	bar(17,19,3,1,GOLD)
	bar(17,24,3,1,GOLD)
	return finish()
