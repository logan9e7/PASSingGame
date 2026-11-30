class_name AvatarCatalog
extends RefCounted
const SKINS := [Color("f2ccad"), Color("dfad85"), Color("bc8059"), Color("915c40"), Color("684433"), Color("493126")]
const HAIR := [Color("292d32"), Color("69442d"), Color("b78246"), Color("e6d2a4"), Color("8b65b7"), Color("c5604e")]
const SHORTS := [Color("314b56"), Color("493e6a"), Color("824e46"), Color("315e4a"), Color("b5ae90"), Color("252b35")]
static func clean(profile: Dictionary) -> Dictionary:
	var result := {}
	for key in {"skin": 6, "hair": 6, "style": 4, "shorts": 6, "accessory": 3}:
		var value: Variant = profile.get(key, 0)
		if value is float and not is_finite(value):
			value = 0
		result[key] = clampi(int(value), 0, 3 if key == "style" else 2 if key == "accessory" else 5) if value is int or value is float else 0
	return result
