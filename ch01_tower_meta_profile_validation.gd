extends Node

const OUTPUT_PREFIX: String = "--ch01-tower-meta-profile-output="

var _checks: Array[Dictionary] = []
var _output_dir: String = ""


func _ready() -> void:
	_output_dir = _read_output_dir()
	_record("stable output directory is available", not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK)
	var service: Node = get_node_or_null("/root/PlayerProfileService")
	_record("profile service is available", service != null)
	if service == null:
		_finish()
		return

	_record("workflow-test profile resets", bool(service.call("reset_workflow_test_profile")))
	var initial: Dictionary = service.call("get_profile_snapshot") as Dictionary
	var catalog: TowerMetaCatalog = service.call("get_catalog") as TowerMetaCatalog
	_record("all configurable numeric inputs are explicitly test values", catalog != null and _catalog_values_are_test_values(catalog))
	_record("initial balances are catalog test values", int(initial.get("star_balance", -1)) == 30 and int(initial.get("universal_fragment_balance", -1)) == 5)
	_record("current tower starts unlocked", bool((service.call("get_tower_state", &"antibody_emission_node") as Dictionary).get("unlocked", false)))
	_record("existing tower migration preserves its available Lv2", int(((service.call("get_tower_state", &"antibody_emission_node") as Dictionary).get("meta_levels", {}) as Dictionary).get(&"base", -1)) == 2)
	_record("second test tower starts locked", not bool((service.call("get_tower_state", &"second_tower_test") as Dictionary).get("unlocked", true)))

	service.call("fail_next_commit_for_test")
	var rejected: ProfileOperationResult = service.call("request_unlock", &"second_tower_test", _revision(service)) as ProfileOperationResult
	var after_rejected: Dictionary = service.call("get_profile_snapshot") as Dictionary
	_record("repository rejection fails closed", rejected != null and not rejected.success and rejected.reason == &"repository_rejected")
	_record("failed unlock preserves balance state and revision", after_rejected == initial)

	var stale_revision: int = _revision(service)
	var unlocked: ProfileOperationResult = service.call("request_unlock", &"second_tower_test", stale_revision) as ProfileOperationResult
	var after_unlock: Dictionary = service.call("get_profile_snapshot") as Dictionary
	_record("fragment unlock commits atomically", unlocked != null and unlocked.success and int(after_unlock.get("universal_fragment_balance", -1)) == 2 and bool((service.call("get_tower_state", &"second_tower_test") as Dictionary).get("unlocked", false)))
	var stale_upgrade: ProfileOperationResult = service.call("request_meta_upgrade", &"second_tower_test", stale_revision) as ProfileOperationResult
	_record("stale profile revision fails closed without mutation", stale_upgrade != null and not stale_upgrade.success and stale_upgrade.reason == &"stale_profile_revision" and service.call("get_profile_snapshot") == after_unlock)
	var duplicate: ProfileOperationResult = service.call("request_unlock", &"second_tower_test", _revision(service)) as ProfileOperationResult
	_record("duplicate unlock changes nothing", duplicate != null and not duplicate.success and service.call("get_profile_snapshot") == after_unlock)

	var upgraded_all: bool = true
	for _target_level: int in range(2, 7):
		var upgrade: ProfileOperationResult = service.call("request_meta_upgrade", &"second_tower_test", _revision(service)) as ProfileOperationResult
		upgraded_all = upgraded_all and upgrade != null and upgrade.success
	var base_state: Dictionary = service.call("get_tower_state", &"second_tower_test") as Dictionary
	var after_levels: Dictionary = service.call("get_profile_snapshot") as Dictionary
	_record("ordered six-level meta progression commits", upgraded_all and int((base_state.get("meta_levels", {}) as Dictionary).get(&"base", -1)) == 6)
	_record("level costs are data-driven and total fifteen stars", int(after_levels.get("star_balance", -1)) == 15)
	var max_result: ProfileOperationResult = service.call("request_meta_upgrade", &"second_tower_test", _revision(service)) as ProfileOperationResult
	_record("max level rejects without mutation", max_result != null and not max_result.success and max_result.reason == &"max_level" and service.call("get_profile_snapshot") == after_levels)

	var promoted: ProfileOperationResult = service.call("request_promotion", &"second_tower_test", &"a1", _revision(service)) as ProfileOperationResult
	var promoted_state: Dictionary = service.call("get_tower_state", &"second_tower_test") as Dictionary
	_record("promotion selects exactly one current form", promoted != null and promoted.success and promoted_state.get("current_form_id") == &"a1" and int((service.call("get_profile_snapshot") as Dictionary).get("star_balance", -1)) == 9)
	var second_promotion: ProfileOperationResult = service.call("request_promotion", &"second_tower_test", &"a2", _revision(service)) as ProfileOperationResult
	_record("mutually exclusive promotion fails closed", second_promotion != null and not second_promotion.success and (service.call("get_tower_state", &"second_tower_test") as Dictionary).get("current_form_id") == &"a1")

	var run_snapshot: Dictionary = service.call("create_run_snapshot") as Dictionary
	var run_families: Array = run_snapshot.get("families", []) as Array
	_record("run snapshot exposes both unlocked families", run_families.size() == 2)
	_record("run snapshot carries independent form and cap state", _snapshot_has(run_families, &"antibody_emission_node", &"base", 2) and _snapshot_has(run_families, &"second_tower_test", &"a1", 1))

	var reset: ProfileOperationResult = service.call("request_promotion_reset", &"second_tower_test", _revision(service)) as ProfileOperationResult
	_record("promotion reset charges stars and returns to base", reset != null and reset.success and int((service.call("get_profile_snapshot") as Dictionary).get("star_balance", -1)) == 7 and (service.call("get_tower_state", &"second_tower_test") as Dictionary).get("current_form_id") == &"base")
	_record("meta profile system does not write user storage", not _system_source_contains("user://"))
	_finish()


func _revision(service: Node) -> int:
	return int((service.call("get_profile_snapshot") as Dictionary).get("profile_revision", -1))


func _snapshot_has(families: Array, family_id: StringName, form_id: StringName, cap: int) -> bool:
	for entry: Dictionary in families:
		if entry.get("tower_family_id") == family_id:
			return entry.get("current_form_id") == form_id and int(entry.get("meta_level_cap", -1)) == cap
	return false


func _catalog_values_are_test_values(catalog: TowerMetaCatalog) -> bool:
	for family: TowerMetaFamilyDefinition in catalog.families:
		if family == null or family.numeric_value_status != "test_value":
			return false
		for form: TowerMetaFormDefinition in family.forms:
			for definition: TowerMetaLevelDefinition in form.levels:
				if definition == null or definition.numeric_value_status != "test_value":
					return false
	return true


func _system_source_contains(fragment: String) -> bool:
	for path: String in [
		"res://player_profile.gd",
		"res://profile_repository.gd",
		"res://in_memory_profile_repository.gd",
		"res://player_profile_service.gd",
	]:
		if FileAccess.get_file_as_string(path).contains(fragment):
			return true
	return false


func _record(label: String, passed: bool) -> void:
	_checks.append({"label": label, "passed": passed})
	print("PASS " if passed else "FAIL ", label)


func _finish() -> void:
	var failed: int = 0
	for check: Dictionary in _checks:
		if not bool(check.get("passed", false)):
			failed += 1
	var payload: Dictionary = {"total": _checks.size(), "passed": _checks.size() - failed, "failed": failed, "checks": _checks}
	if not _output_dir.is_empty():
		var file := FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(payload, "  "))
	print(JSON.stringify(payload))
	get_tree().quit(0 if failed == 0 else 1)


func _read_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_PREFIX):
			var path: String = argument.trim_prefix(OUTPUT_PREFIX).strip_edges()
			return path.simplify_path() if path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(path).simplify_path()
	return ""

