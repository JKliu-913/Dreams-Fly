extends Node

const OUTPUT_PREFIX: String = "--ch01-lobby-minimum-test-output="
const LOBBY_SCENE: PackedScene = preload("res://lobby_test_scene.tscn")
const CH01_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SIZE_WIDE := Vector2i(1536, 864)
const SIZE_SMALL := Vector2i(960, 540)

var _output_dir := ""
var _results: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	if not _configure_output():
		get_tree().quit(1)
		return
	await _validate_size(SIZE_WIDE, "1536x864", true)
	await _validate_size(SIZE_SMALL, "960x540", true)
	await _validate_size(SIZE_SMALL, "fallback_960x540", false)
	_validate_static_contract()
	_validate_ch01_direct_load()
	_write_results()
	var passed := _results.all(func(item: Dictionary) -> bool: return bool(item["passed"]))
	print("CH01_LOBBY_VALIDATION %s tests=%d" % ["PASS" if passed else "FAIL", _results.size()])
	get_tree().quit(0 if passed else 1)


func _configure_output() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_PREFIX):
			_output_dir = argument.trim_prefix(OUTPUT_PREFIX)
	if _output_dir.is_empty():
		push_error("Missing output argument")
		return false
	if not _output_dir.is_absolute_path():
		_output_dir = ProjectSettings.globalize_path("res://").path_join(_output_dir)
	return DirAccess.make_dir_recursive_absolute(_output_dir) == OK


func _validate_size(size: Vector2i, suffix: String, with_backdrop: bool) -> void:
	var profile_service: Node = get_node_or_null("/root/PlayerProfileService")
	if profile_service != null:
		profile_service.call("reset_workflow_test_profile")
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var lobby := LOBBY_SCENE.instantiate() as LobbyTestScene
	if not with_backdrop:
		lobby.presentation_config = lobby.presentation_config.duplicate(true) as LobbyPresentationConfig
		lobby.presentation_config.backdrop = null
	viewport.add_child(lobby)
	await get_tree().process_frame
	await get_tree().process_frame
	var snapshot := lobby.get_lobby_snapshot()
	var bounds := Rect2(Vector2.ZERO, Vector2(size))
	var star := lobby.find_child("StarBalanceLabel", true, false) as Control
	var bottom := lobby.find_child("LobbyBottomEntries", true, false) as Control
	var settings := lobby.find_child("settings", true, false) as Button
	_record("%s responsive header and footer remain visible" % suffix, star != null and bottom != null and settings != null and bounds.encloses(star.get_global_rect()) and bounds.encloses(bottom.get_global_rect()) and bounds.encloses(settings.get_global_rect()), "star=%s bottom=%s settings=%s" % [star.get_global_rect() if star else Rect2(), bottom.get_global_rect() if bottom else Rect2(), settings.get_global_rect() if settings else Rect2()])
	_record("%s presents profile star summary and ordered entries" % suffix, snapshot["star_text"] == "★  30" and snapshot["entry_enabled"] == {&"level": true, &"hero": false, &"tower": true, &"status": false, &"reward": false} and bool(snapshot["settings_disabled"]), str(snapshot))
	_record("%s publishes lobby_presented exactly once" % suffix, int(snapshot["presented_count"]) == 1, "presented=%s" % snapshot["presented_count"])
	if with_backdrop:
		_record("%s loads workflow-test background" % suffix, snapshot["background_mode"] == &"image", str(snapshot))
	else:
		_record("%s preserves readable fallback when background is missing" % suffix, snapshot["background_mode"] == &"fallback", str(snapshot))
	lobby.show_test_level_page()
	await get_tree().process_frame
	snapshot = lobby.get_lobby_snapshot()
	_record("%s level entry opens the sole test-level page" % suffix, not bool(snapshot["home_visible"]) and bool(snapshot["level_visible"]) and snapshot["test_level_path"] == "res://ch01_demo_scene.tscn", str(snapshot))
	lobby.set_test_star_balance(27)
	snapshot = lobby.get_lobby_snapshot()
	_record("%s star test value changes presentation only" % suffix, snapshot["star_text"] == "★  27" and lobby.presentation_config.star_balance == 12, str(snapshot))
	var image := viewport.get_texture().get_image()
	var saved := image != null and image.save_png(_output_dir.path_join("lobby_%s.png" % suffix)) == OK
	_record("%s saves a real viewport image" % suffix, saved, _output_dir.path_join("lobby_%s.png" % suffix))
	viewport.queue_free()
	await get_tree().process_frame


func _validate_static_contract() -> void:
	var source := FileAccess.get_file_as_string("res://lobby_test_scene.gd")
	_record("disabled entries cannot navigate or initialize gameplay subsystems", source.contains("button.disabled = not definition.enabled") and source.contains("definition.entry_id == &\"level\"") and source.contains("definition.entry_id == &\"tower\"") and not source.contains("EconomyService"), "static lobby ownership scan")
	_record("test level button routes to existing Ch01 scene", source.contains("change_scene_to_packed") and ResourceLoader.exists("res://ch01_demo_scene.tscn"), "route=ch01_demo_scene")


func _validate_ch01_direct_load() -> void:
	var direct := CH01_SCENE.instantiate()
	_record("existing Ch01 battle scene remains directly instantiable", direct != null and direct.scene_file_path == "res://ch01_demo_scene.tscn", "scene=%s" % (direct.scene_file_path if direct else "missing"))
	if direct != null:
		direct.free()


func _record(name: String, passed: bool, detail: String) -> void:
	_results.append({"name": name, "passed": passed, "detail": detail})
	if not passed:
		push_error("FAIL: %s :: %s" % [name, detail])


func _write_results() -> void:
	var file := FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"task_id": "CH01-LOBBY-MINIMUM-TEST-IMPLEMENTATION-01", "results": _results}, "\t") + "\n")

