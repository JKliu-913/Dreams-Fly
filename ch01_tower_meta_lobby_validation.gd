extends Node

const LOBBY_SCENE: PackedScene = preload("res://lobby_test_scene.tscn")
const OUTPUT_PREFIX: String = "--ch01-tower-meta-lobby-output="
const VIEWPORT_SIZES: Array[Vector2i] = [Vector2i(1536, 864), Vector2i(960, 540)]

var _checks: Array[Dictionary] = []
var _output_dir: String = ""


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_output_dir = _read_output_dir()
	_record("stable output directory is available", not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK)
	for size: Vector2i in VIEWPORT_SIZES:
		await _validate_viewport(size)
	await _validate_ch01_snapshot_connection()
	_write_results()
	var failed: int = _checks.filter(func(check: Dictionary) -> bool: return not bool(check.get("passed", false))).size()
	print("TOWER_META_LOBBY %d/%d" % [_checks.size() - failed, _checks.size()])
	get_tree().quit(0 if failed == 0 else 1)


func _validate_viewport(size: Vector2i) -> void:
	var service: Node = get_node_or_null("/root/PlayerProfileService")
	service.call("reset_workflow_test_profile")
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var lobby: LobbyTestScene = LOBBY_SCENE.instantiate() as LobbyTestScene
	viewport.add_child(lobby)
	await get_tree().process_frame
	await get_tree().process_frame
	lobby.show_tower_page()
	await get_tree().process_frame
	var suffix: String = "%dx%d" % [size.x, size.y]
	var snapshot: Dictionary = lobby.get_lobby_snapshot()
	var tower_page: Control = lobby.find_child("LobbyTowerPage", true, false) as Control
	var level_track: HBoxContainer = lobby.find_child("TowerMetaLevelTrack", true, false) as HBoxContainer
	var tower_list: VBoxContainer = lobby.get("_tower_list") as VBoxContainer
	var bounds := Rect2(Vector2.ZERO, Vector2(size))
	_record("%s tower page is responsive and visible" % suffix, bool(snapshot.get("tower_visible", false)) and tower_page != null and bounds.encloses(tower_page.get_global_rect()))
	_record("%s tower list exposes current and locked test families" % suffix, tower_list != null and tower_list.get_child_count() == 2 and (tower_list.get_child(0) as Button).text.contains("抗体发射节点") and (tower_list.get_child(1) as Button).text.contains("第二座塔测试"))
	_record("%s current tower shows a six-node ordered track" % suffix, level_track != null and level_track.get_child_count() == 6)
	_record("%s tower page keeps selection, progression, effects, and actions in ordered sections" % suffix, lobby.find_child("TowerSelectionSectionTitle", true, false) != null and lobby.find_child("TowerProgressionSectionTitle", true, false) != null and lobby.find_child("TowerEffectsSectionTitle", true, false) != null and lobby.find_child("TowerActionSectionTitle", true, false) != null and lobby.find_child("TowerFeedbackRegion", true, false) != null)

	var before_select: Dictionary = service.call("get_profile_snapshot") as Dictionary
	var second_tower_button: Button = tower_list.get_child(1) as Button if tower_list != null and tower_list.get_child_count() == 2 else null
	if second_tower_button != null:
		second_tower_button.pressed.emit()
	await get_tree().process_frame
	_record("%s actual locked-tower button press is read-only and does not free a live signal owner" % suffix, second_tower_button != null and is_instance_valid(second_tower_button) and service.call("get_profile_snapshot") == before_select and lobby.get_lobby_snapshot().get("selected_tower_family_id") == &"second_tower_test")

	var action_row: HBoxContainer = lobby.get("_tower_action_row") as HBoxContainer
	var unlock_button: Button = action_row.get_child(0) as Button if action_row != null and action_row.get_child_count() == 1 else null
	if unlock_button != null:
		unlock_button.pressed.emit()
	await get_tree().process_frame
	var confirmation: ConfirmationDialog = lobby.get("_tower_confirmation") as ConfirmationDialog
	_record("%s unlock opens a distinct confirmation without an early charge" % suffix, confirmation != null and confirmation.visible and service.call("get_profile_snapshot") == before_select)
	confirmation.hide()
	lobby.call("_on_tower_action_canceled")
	_record("%s cancel preserves fragments and locked state" % suffix, service.call("get_profile_snapshot") == before_select)

	unlock_button = (lobby.get("_tower_action_row") as HBoxContainer).get_child(0) as Button
	unlock_button.pressed.emit()
	lobby.call("_on_tower_action_confirmed")
	await get_tree().process_frame
	var after_unlock: Dictionary = service.call("get_profile_snapshot") as Dictionary
	_record("%s confirmed unlock updates the shared profile once" % suffix, int(after_unlock.get("universal_fragment_balance", -1)) == 2 and bool((service.call("get_tower_state", &"second_tower_test") as Dictionary).get("unlocked", false)))
	var upgrade_button: Button = (lobby.get("_tower_action_row") as HBoxContainer).get_child(0) as Button
	upgrade_button.pressed.emit()
	lobby.call("_on_tower_action_confirmed")
	await get_tree().process_frame
	_record("%s upgrade consumes configured stars and raises only the selected tower" % suffix, int((service.call("get_profile_snapshot") as Dictionary).get("star_balance", -1)) == 29 and int(((service.call("get_tower_state", &"second_tower_test") as Dictionary).get("meta_levels", {}) as Dictionary).get(&"base", -1)) == 2 and int(((service.call("get_tower_state", &"antibody_emission_node") as Dictionary).get("meta_levels", {}) as Dictionary).get(&"base", -1)) == 2)

	var second_lobby: LobbyTestScene = LOBBY_SCENE.instantiate() as LobbyTestScene
	viewport.add_child(second_lobby)
	await get_tree().process_frame
	second_lobby.show_tower_page()
	var second_lobby_list: VBoxContainer = second_lobby.get("_tower_list") as VBoxContainer
	var second_lobby_button: Button = second_lobby_list.get_child(1) as Button if second_lobby_list != null and second_lobby_list.get_child_count() == 2 else null
	if second_lobby_button != null:
		second_lobby_button.pressed.emit()
	await get_tree().process_frame
	_record("%s a new lobby controller reads the same in-memory profile revision" % suffix, second_lobby.get_lobby_snapshot().get("star_text") == "★  29" and (second_lobby.get("_tower_details") as Label).text.contains("Lv2 / 6"))
	second_lobby.queue_free()
	await get_tree().process_frame

	var image: Image = viewport.get_texture().get_image()
	var image_path: String = _output_dir.path_join("tower_meta_lobby_%s.png" % suffix)
	_record("%s saves one real tower-page viewport image" % suffix, image != null and image.save_png(image_path) == OK)
	viewport.queue_free()
	await get_tree().process_frame


func _validate_ch01_snapshot_connection() -> void:
	var service: Node = get_node_or_null("/root/PlayerProfileService")
	service.call("reset_workflow_test_profile")
	var locked_snapshot: Dictionary = service.call("create_run_snapshot") as Dictionary
	service.call("request_unlock", &"second_tower_test", _revision(service))
	var unlocked_snapshot: Dictionary = service.call("create_run_snapshot") as Dictionary
	_record("locked second tower is absent from Ch01 run data", (locked_snapshot.get("families", []) as Array).size() == 1)
	_record("unlocked second tower enters Ch01 run data as a second family", (unlocked_snapshot.get("families", []) as Array).size() == 2)
	var source: String = FileAccess.get_file_as_string("res://ch01_demo_scene.gd")
	_record("Ch01 build controls are generated from the run snapshot", source.contains("for entry_index: int in _tower_run_entries.size()") and source.contains("create_tower_from_run_entry") and not source.contains("second_tower_test"))
	var lobby_source: String = FileAccess.get_file_as_string("res://lobby_test_scene.gd")
	_record("tower track and summary follow the selected form data", lobby_source.contains("_refresh_level_track(form, level)") and lobby_source.contains("_progression_summary(form)") and not lobby_source.contains("var base_form: TowerMetaFormDefinition"))


func _revision(service: Node) -> int:
	return int((service.call("get_profile_snapshot") as Dictionary).get("profile_revision", -1))


func _read_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_PREFIX):
			var path: String = argument.trim_prefix(OUTPUT_PREFIX)
			return path if path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(path)
	return ""


func _record(label: String, passed: bool) -> void:
	_checks.append({"label": label, "passed": passed})
	print("PASS " if passed else "FAIL ", label)


func _write_results() -> void:
	var file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"task_id": "CH01-TOWER-META-PROGRESSION-IMPLEMENTATION-01", "checks": _checks}, "\t") + "\n")

