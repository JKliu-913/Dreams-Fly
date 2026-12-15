class_name LobbyPresentationConfig
extends Resource

@export_category("Test-only data")
@export var star_balance: int = 12
@export var star_balance_kind: StringName = &"test_value"
@export var backdrop: Texture2D
@export_category("Responsive layout")
@export var horizontal_margin_ratio: float = 0.06
@export var top_margin_ratio: float = 0.045
@export var bottom_margin_ratio: float = 0.065
@export var entry_minimum_width: float = 118.0
@export var entry_gap: float = 14.0
@export_category("Navigation")
@export var entries: Array[LobbyEntryDefinition] = []
@export var settings_entry: LobbyEntryDefinition
@export var test_levels: Array[LobbyTestLevelDefinition] = []


func has_valid_minimum_contract() -> bool:
	if star_balance_kind != &"test_value" or entries.size() != 5 or settings_entry == null or settings_entry.enabled:
		return false
	var expected_ids: Array[StringName] = [&"level", &"hero", &"tower", &"status", &"reward"]
	for index: int in entries.size():
		var entry: LobbyEntryDefinition = entries[index]
		if entry == null or entry.entry_id != expected_ids[index] or entry.enabled != (entry.entry_id in [&"level", &"hero", &"tower"]):
			return false
	return test_levels.size() == 1 and test_levels[0] != null and test_levels[0].level_id == &"ch01_test_level" and test_levels[0].enabled and test_levels[0].target_scene != null

