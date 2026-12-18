extends Panel
## 头像取自新版图鉴的静止帧，不随角色转向、动作或镜头缩放而变化。
const Art := preload("res://tools/tide_art.gd")
const UI := preload("res://tools/harbor_ui.gd")
const HERO := Rect2(56, 17, 32, 34)
# 每个形态的裁框相对自己的画格，保留耳朵、王冠、触角等特征。
const FACES := {
	"watercat": [Rect2(0, 1, 20, 20), Rect2(1, 5, 22, 22), Rect2(2, 8, 26, 26)],
	"emberfox": [Rect2(0, 1, 20, 20), Rect2(1, 5, 22, 22), Rect2(2, 8, 26, 26)],
	"grass": [Rect2(2, 0, 23, 23), Rect2(2, 0, 28, 28), Rect2(3, 1, 34, 34)],
	"rock": [Rect2(0, 5, 21, 21), Rect2(0, 9, 24, 24), Rect2(4, 12, 28, 28)],
	"treant": [Rect2(2, 0, 22, 22), Rect2(3, 1, 26, 26), Rect2(4, 3, 32, 32)],
	"jelly": [Rect2(2, 0, 22, 22), Rect2(3, 1, 26, 26), Rect2(4, 4, 32, 32)],
	"sandcrab": [Rect2(2, 5, 21, 21), Rect2(4, 8, 25, 25), Rect2(5, 10, 30, 30)]
}

var picture := TextureRect.new()
var _form := ""


func _init(area: Rect2, player: bool) -> void:
	position = area.position
	size = area.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color := UI.GOLD if player else UI.SEA
	add_theme_stylebox_override("panel", UI.box(Color("50405a") if player else Color("104052"), color, 4))
	picture.position = Vector2(2, 2)
	picture.size = size - Vector2(4, 4)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	if player:
		var frame := Art.hero_frame(0, Art.Stride.STILL) as AtlasTexture
		picture.texture = Art.region(frame.atlas, Rect2(frame.region.position + HERO.position, HERO.size))


func set_companion(record: Dictionary, downed: bool) -> void:
	var form := str(record.get("form_id", ""))
	if form != _form:
		_form = form
		var family := str(record.get("family_id", ""))
		var stage := PetData.form_index(record) if not record.is_empty() else 0
		var frame := Art.portrait(family, stage) as AtlasTexture
		if frame and FACES.has(family):
			var crop: Rect2 = FACES[family][stage]
			picture.texture = Art.region(frame.atlas, Rect2(frame.region.position + crop.position, crop.size))
		else:
			picture.texture = frame
		picture.flip_h = family in ["watercat", "emberfox", "grass", "rock"]
	visible = picture.texture != null
	picture.modulate = Color("99a8b9") if downed else Color.WHITE
