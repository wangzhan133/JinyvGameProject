extends Panel
## 血条旁的头像只引用原图集，不受场景角色的朝向、攻击动作或显隐影响。
const Art := preload("res://tools/tide_art.gd")
const UI := preload("res://tools/harbor_ui.gd")
const HERO := Rect2(338, 40, 116, 116)
# 依次为三个形态的面部裁框，保留耳朵、头冠、甲壳等辨识特征。
const FACES := {
	"watercat": [Rect2(77, 72, 124, 124), Rect2(36, 306, 147, 147), Rect2(7, 586, 183, 183)],
	"emberfox": [Rect2(392, 79, 123, 123), Rect2(362, 309, 145, 145), Rect2(329, 594, 170, 170)],
	"grass": [Rect2(716, 62, 150, 150), Rect2(691, 303, 171, 171), Rect2(644, 588, 209, 209)],
	"rock": [Rect2(1039, 117, 130, 130), Rect2(985, 347, 160, 160), Rect2(947, 649, 202, 202)],
	"treant": [Rect2(1378, 43, 152, 152), Rect2(1331, 299, 206, 206), Rect2(1326, 568, 240, 240)],
	"jelly": [Rect2(102, 111, 202, 202), Rect2(455, 58, 256, 256), Rect2(848, 12, 300, 300)],
	"sandcrab": [Rect2(76, 540, 177, 177), Rect2(444, 478, 220, 220), Rect2(843, 425, 316, 316)]
}

var picture := TextureRect.new()
var _form := ""


func _init(area: Rect2, player: bool) -> void:
	position = area.position
	size = area.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color := UI.GOLD if player else UI.SEA
	add_theme_stylebox_override("panel", UI.box(Color("292739") if player else Color("103a45"), color, 5))
	picture.position = Vector2(2, 2)
	picture.size = size - Vector2(4, 4)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	if player:
		picture.texture = Art.region(Art.HERO_SHEET, HERO)


func set_companion(record: Dictionary, downed: bool) -> void:
	var form := str(record.get("form_id", ""))
	if form != _form:
		_form = form
		if record.is_empty():
			picture.texture = null
			hide()
			return
		var family := str(record.get("family_id", ""))
		var stage := PetData.form_index(record)
		if FACES.has(family):
			var sheet := Art.REEF_SHEET if Art.REEF_REGIONS.has(family) else Art.PET_SHEET
			picture.texture = Art.region(sheet, FACES[family][stage])
		else:
			picture.texture = Art.portrait(family, stage)
		picture.flip_h = family in ["watercat", "emberfox", "grass", "rock"]
	visible = picture.texture != null
	picture.modulate = Color("99a8b9") if downed else Color.WHITE
