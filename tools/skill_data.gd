class_name SkillData
## 技能表：从 res://data/skills.json 读，按 id 取。


static var _skills: Dictionary = {}


static func all() -> Array:
	_load()
	return _skills.values()


static func get_skill(id: String) -> Dictionary:
	_load()
	return _skills.get(id, {})


static func _load() -> void:
	if not _skills.is_empty():
		return
	var f := FileAccess.open("res://data/skills.json", FileAccess.READ)
	if f == null:
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		for s in d.get("skills", []):
			if s is Dictionary and s.has("id"):
				_skills[str(s["id"])] = s
