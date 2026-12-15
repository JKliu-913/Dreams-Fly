class_name RogueStatusRunSnapshot
extends RefCounted

var _profile_revision: int
var _entries: Array[Dictionary]


func _init(profile_revision: int, entries: Array[Dictionary]) -> void:
	_profile_revision = profile_revision
	_entries = entries.duplicate(true)


func is_valid() -> bool:
	if _profile_revision < 0 or _entries.size() < 3 or _entries.size() > 8:
		return false
	var ids: Dictionary[StringName, bool] = {}
	for entry: Dictionary in _entries:
		var status_id: StringName = entry.get("status_id", &"") as StringName
		if status_id.is_empty() or ids.has(status_id) or int(entry.get("rank", 0)) < 1 or int(entry.get("max_rank", 0)) < int(entry.get("rank", 0)):
			return false
		ids[status_id] = true
	return true


func get_profile_revision() -> int:
	return _profile_revision


func get_entries() -> Array[Dictionary]:
	return _entries.duplicate(true)

