class_name SimBase extends RefCounted
## Snapshots every script variable automatically, so a newly added field can't be forgotten.
static var _cache := {}

func _skip() -> Array:
	return []

func field_names() -> Array:
	var s: Script = get_script()
	if not _cache.has(s):
		var out := []
		for p in get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not (p.name in _skip()):
				out.append(p.name)
		_cache[s] = out
	return _cache[s]

func snap() -> Array:
	var out := []
	for n in field_names():
		var v = get(n)
		out.append(v.duplicate(true) if v is Array or v is Dictionary else v)
	return out

func restore(a: Array) -> void:
	var names := field_names()
	for i in names.size():
		var v = a[i]
		set(names[i], v.duplicate(true) if v is Array or v is Dictionary else v)
