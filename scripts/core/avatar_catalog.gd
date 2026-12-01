class_name AvatarCatalog
extends RefCounted

# Fixed approved roster. Appearance never changes physics or jump reach.
const IDS := ["arin", "tara", "kavi", "nila", "dev", "mira", "dhruv", "vamshi", "sai", "yash"]
const NAMES := ["Arin", "Tara", "Kavi", "Nila", "Dev", "Mira", "Dhruv", "Vamshi", "Sai", "Yash"]
const COLORS := [Color("b8cf3e"), Color("a68ad0"), Color("e98b66"), Color("3e7c7f"), Color("699ccf"), Color("edab83"), Color("4d52a5"), Color("9664b1"), Color("9acbad"), Color("b85e50")]

static func clean(profile: Dictionary) -> Dictionary:
	var value: Variant = profile.get("character", 0)
	if not (value is int or value is float) or not is_finite(float(value)):
		value = 0
	return {"character": clampi(int(value), 0, IDS.size() - 1)}

static func scene_path(index: int) -> String:
	return "res://assets/characters/" + IDS[clampi(index, 0, IDS.size()-1)] + ".glb"
