extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-hero-vertical-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const LOBBY_SCENE: PackedScene = preload("res://lobby_test_scene.tscn")
const TEST_HERO_ID: StringName = &"workflow_test_hero_1"
const FORMAL_HERO_ID: StringName = &"ch01_macrophage_shooter"
const HERO_ANCHOR_PROGRESS: float = 1900.0

var _output_dir: String = ""
var _results: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	_assert_result("stable evidence directory", not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK, "Configured evidence directory is writable before workflow-test state is exercised.", "output=%s" % _output_dir)
	if not _results.back().passed:
		_finish()
		return
	var service: Node = get_node_or_null("/root/PlayerProfileService")
	_assert_result("profile service available", service != null and bool(service.call("reset_workflow_test_profile")), "The run uses the in-memory workflow-test profile service, never a UI-owned profile.", "service=%s" % service)
	if not _results.back().passed:
		_finish()
		return
	_validate_profile_and_snapshot(service)
	await _validate_lobby_projection(service)
	await _validate_single_hero_dispatch(service)
	_write_results()
	service.call("reset_workflow_test_profile")
	_finish()


func _validate_profile_and_snapshot(service: Node) -> void:
	var before: Dictionary = service.call("get_profile_snapshot") as Dictionary
	var unknown: HeroProfileOperationResult = service.call("request_hero_activation", &"unknown_hero", int(before.get("profile_revision", -1))) as HeroProfileOperationResult
	_assert_result("unknown hero activation is atomic", unknown != null and not unknown.success and unknown.reason == &"unknown_hero_id" and _same_snapshot(before, service.call("get_profile_snapshot") as Dictionary), "The service validates a catalog id before constructing a candidate profile.", "reason=%s" % (unknown.reason if unknown != null else &"missing"))
	var activation: HeroProfileOperationResult = service.call("request_hero_activation", TEST_HERO_ID, int(before.get("profile_revision", -1))) as HeroProfileOperationResult
	var after_activation: Dictionary = service.call("get_profile_snapshot") as Dictionary
	_assert_result("exclusive plus universal activation commits once", activation != null and activation.success and activation.universal_fragment_delta == -2 and int(after_activation.get("universal_fragment_balance", -1)) == int(before.get("universal_fragment_balance", 0)) - 2 and bool((service.call("get_hero_state", TEST_HERO_ID) as Dictionary).get("activated", false)), "Only PlayerProfileService writes activation state and the 1:1 universal shortfall.", "activation=%s before=%s after=%s" % [activation.as_dictionary() if activation != null else {}, before, after_activation])
	var stale: HeroProfileOperationResult = service.call("request_hero_upgrade", TEST_HERO_ID, int(before.get("profile_revision", -1))) as HeroProfileOperationResult
	_assert_result("stale hero upgrade has no side effect", stale != null and not stale.success and stale.reason == &"stale_profile_revision" and _same_snapshot(after_activation, service.call("get_profile_snapshot") as Dictionary), "The expected revision guards the clone-commit path.", "reason=%s" % (stale.reason if stale != null else &"missing"))
	var squad: Array[StringName] = [TEST_HERO_ID]
	var squad_result: HeroProfileOperationResult = service.call("request_hero_squad", squad, int(after_activation.get("profile_revision", -1))) as HeroProfileOperationResult
	_assert_result("single selected squad entry is accepted", squad_result != null and squad_result.success and (service.call("get_squad_hero_ids") as Array[StringName]) == squad, "The ordered squad is profile-owned and stays separate from in-run actors.", "result=%s squad=%s" % [squad_result.as_dictionary() if squad_result != null else {}, service.call("get_squad_hero_ids")])
	var duplicate_before: Dictionary = service.call("get_profile_snapshot") as Dictionary
	var duplicate_squad: Array[StringName] = [TEST_HERO_ID, TEST_HERO_ID]
	var duplicate_result: HeroProfileOperationResult = service.call("request_hero_squad", duplicate_squad, int(duplicate_before.get("profile_revision", -1))) as HeroProfileOperationResult
	_assert_result("duplicate squad id is rejected atomically", duplicate_result != null and not duplicate_result.success and duplicate_result.reason == &"duplicate_hero_id" and _same_snapshot(duplicate_before, service.call("get_profile_snapshot") as Dictionary), "Duplicate IDs fail before repository commit.", "reason=%s" % (duplicate_result.reason if duplicate_result != null else &"missing"))
	var unknown_squad_before: Dictionary = service.call("get_profile_snapshot") as Dictionary
	var unknown_squad: Array[StringName] = [&"workflow_test_unknown_hero"]
	var unknown_squad_result: HeroProfileOperationResult = service.call("request_hero_squad", unknown_squad, int(unknown_squad_before.get("profile_revision", -1))) as HeroProfileOperationResult
	_assert_result("unknown squad id is rejected atomically", unknown_squad_result != null and not unknown_squad_result.success and unknown_squad_result.reason == &"unknown_hero_id" and _same_snapshot(unknown_squad_before, service.call("get_profile_snapshot") as Dictionary), "Unknown squad IDs fail before any profile or currency state is committed.", "reason=%s" % (unknown_squad_result.reason if unknown_squad_result != null else &"missing"))
	var capacity_before: Dictionary = service.call("get_profile_snapshot") as Dictionary
	var capacity_squad: Array[StringName] = [TEST_HERO_ID, FORMAL_HERO_ID, &"workflow_test_hero_2", &"workflow_test_hero_3", &"workflow_test_hero_4", TEST_HERO_ID]
	var capacity_result: HeroProfileOperationResult = service.call("request_hero_squad", capacity_squad, int(capacity_before.get("profile_revision", -1))) as HeroProfileOperationResult
	_assert_result("six-slot squad is rejected atomically", capacity_result != null and not capacity_result.success and capacity_result.reason == &"squad_capacity_exceeded" and _same_snapshot(capacity_before, service.call("get_profile_snapshot") as Dictionary), "Capacity is rejected before lock-state or duplicate validation and cannot mutate the profile.", "reason=%s size=%d" % [capacity_result.reason if capacity_result != null else &"missing", capacity_squad.size()])
	var snapshot: HeroRunSnapshot = service.call("create_hero_run_snapshot") as HeroRunSnapshot
	_assert_result("immutable snapshot selects ordered first hero", snapshot != null and snapshot.is_valid() and snapshot.get_hero_id() == TEST_HERO_ID and snapshot.get_dispatch_cost() == 3, "Snapshot creation reads only the first ordered active squad id.", "hero=%s cost=%d" % [snapshot.get_hero_id() if snapshot != null else &"missing", snapshot.get_dispatch_cost() if snapshot != null else -1])
	var upgrade_before: Dictionary = service.call("get_profile_snapshot") as Dictionary
	var upgrade: HeroProfileOperationResult = service.call("request_hero_upgrade", TEST_HERO_ID, int(upgrade_before.get("profile_revision", -1))) as HeroProfileOperationResult
	_assert_result("snapshot remains isolated from later profile upgrade", upgrade != null and upgrade.success and snapshot.get_meta_level() == 1 and int((service.call("get_hero_state", TEST_HERO_ID) as Dictionary).get("level", 0)) == 2, "The existing snapshot keeps private copies while profile changes affect only future snapshots.", "snapshot_level=%d current_level=%s" % [snapshot.get_meta_level() if snapshot != null else -1, (service.call("get_hero_state", TEST_HERO_ID) as Dictionary).get("level", -1)])
	var core_before: Dictionary = service.call("get_profile_snapshot") as Dictionary
	var core_upgrade: HeroProfileOperationResult = service.call("request_core_upgrade", int(core_before.get("profile_revision", -1))) as HeroProfileOperationResult
	var next_snapshot: HeroRunSnapshot = service.call("create_hero_run_snapshot") as HeroRunSnapshot
	_assert_result("CORE only changes next snapshot max HP projection", core_upgrade != null and core_upgrade.success and snapshot.get_core_max_hp_bonus() == 0 and next_snapshot != null and next_snapshot.get_core_max_hp_bonus() == 10, "CORE star state is profile-owned and only the newly created run snapshot carries the max HP delta.", "old=%d new=%d" % [snapshot.get_core_max_hp_bonus() if snapshot != null else -1, next_snapshot.get_core_max_hp_bonus() if next_snapshot != null else -1])
	service.call("fail_next_commit_for_test")
	var rejected_before: Dictionary = service.call("get_profile_snapshot") as Dictionary
	var repository_squad: Array[StringName] = [FORMAL_HERO_ID]
	var rejected: HeroProfileOperationResult = service.call("request_hero_squad", repository_squad, int(rejected_before.get("profile_revision", -1))) as HeroProfileOperationResult
	_assert_result("repository rejection leaves hero profile unchanged", rejected != null and not rejected.success and rejected.reason == &"repository_rejected" and _same_snapshot(rejected_before, service.call("get_profile_snapshot") as Dictionary), "Repository compare-and-commit rejection is observed after candidate creation without publishing it.", "reason=%s" % (rejected.reason if rejected != null else &"missing"))


func _validate_lobby_projection(service: Node) -> void:
	var profile_before: Dictionary = service.call("get_profile_snapshot") as Dictionary
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960, 540)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var lobby: LobbyTestScene = LOBBY_SCENE.instantiate() as LobbyTestScene
	viewport.add_child(lobby)
	await get_tree().process_frame
	lobby.show_hero_page()
	await get_tree().process_frame
	var snapshot: Dictionary = lobby.get_lobby_snapshot()
	var selected_hero_id: StringName = StringName(snapshot.get("selected_hero_id", &""))
	var catalog: HeroSystemCatalog = service.call("get_hero_catalog") as HeroSystemCatalog
	var selection_is_catalog_backed: bool = catalog != null and catalog.get_hero(selected_hero_id) != null
	var profile_after: Dictionary = service.call("get_profile_snapshot") as Dictionary
	_assert_result("lobby hero and CORE page remains request-only projection", bool(snapshot.get("hero_visible", false)) and bool((snapshot.get("entry_enabled", {}) as Dictionary).get("hero", false)) and selection_is_catalog_backed and _same_snapshot(profile_before, profile_after), "The page selects a catalog-backed hero and reads PlayerProfileService projections without mutating the profile.", "selected=%s profile_unchanged=%s snapshot=%s" % [selected_hero_id, _same_snapshot(profile_before, profile_after), snapshot])
	viewport.queue_free()
	await get_tree().process_frame


func _validate_single_hero_dispatch(service: Node) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960, 540)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	viewport.add_child(demo)
	if not await _await_loaded_demo(demo):
		_assert_result("demo reaches public loading completion", false, "The vertical slice requires the public six-stage loading completion contract before dispatch validation.", "presentation=%s" % demo.get_test_presentation_snapshot())
		viewport.queue_free()
		return
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var manager: HeroCardManager = controller.get_manager() if controller != null else null
	var before: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var invalid: HeroCardPlacementResult = controller.preview_deploy(Vector2(-1000.0, -1000.0)) if controller != null else null
	var invalid_attempt: bool = controller != null and controller.begin_deploy() and not controller.confirm_deploy(invalid)
	_assert_result("invalid dispatch cancels reservation without transaction", invalid_attempt and demo.get_economy_balance() == 100 and demo.get_economy_transaction_snapshots().size() == before.size() and manager != null and manager.get_state_name() == &"ready", "The real manager reserves before confirmation and cancels on hero-specific path rejection.", "balance=%d transactions=%d state=%s" % [demo.get_economy_balance(), demo.get_economy_transaction_snapshots().size(), manager.get_state_name() if manager != null else &"missing"])
	var anchor: Vector2 = path.curve.sample_baked(HERO_ANCHOR_PROGRESS) if path != null and path.curve != null else Vector2.INF
	var preview: HeroCardPlacementResult = controller.preview_deploy(anchor) if controller != null else null
	var deployed: bool = controller != null and controller.begin_deploy() and preview != null and preview.allowed and controller.confirm_deploy(preview)
	var committed: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var dispatch: EconomyTransaction = committed.back() if not committed.is_empty() else null
	_assert_result("legal dispatch commits one real economy transaction", deployed and manager != null and manager.get_active_hero_count() == 1 and demo.get_economy_balance() == 97 and committed.size() == before.size() + 1 and dispatch != null and dispatch.transaction_type == EconomyTransaction.TYPE_HERO_DISPATCH_SPEND and dispatch.amount == 3, "A live HeroCardManager instance, EconomyService ledger and Transaction Log are read independently after placement registration succeeds.", "deployed=%s balance=%d transactions=%d type=%s amount=%d" % [deployed, demo.get_economy_balance(), committed.size(), dispatch.transaction_type if dispatch != null else &"missing", dispatch.amount if dispatch != null else -1])
	var alternate: HeroRunSnapshot = service.call("create_hero_run_snapshot") as HeroRunSnapshot
	var second_id_rejected: bool = alternate != null and alternate.get_hero_id() == TEST_HERO_ID
	var formal_squad_ids: Array[StringName] = [FORMAL_HERO_ID]
	var formal_squad: HeroProfileOperationResult = service.call("request_hero_squad", formal_squad_ids, int((service.call("get_profile_snapshot") as Dictionary).get("profile_revision", -1))) as HeroProfileOperationResult
	var different_snapshot: HeroRunSnapshot = service.call("create_hero_run_snapshot") as HeroRunSnapshot
	var rejected_parallel: bool = formal_squad != null and formal_squad.success and different_snapshot != null and not controller.set_run_snapshot(different_snapshot) and controller.get_multi_roster_rejection_reason() == &"FUTURE-GAP-COMBAT-FORMULA-MULTI-ROSTER-01"
	_assert_result("different second hero id fails closed", second_id_rejected and rejected_parallel, "The controller rejects a different immutable run hero after configuration; a five-slot squad cannot imply concurrent hero runtime.", "reason=%s" % (controller.get_multi_roster_rejection_reason() if controller != null else &"missing"))
	viewport.queue_free()
	await get_tree().process_frame


func _await_loaded_demo(demo: Ch01DemoScene) -> bool:
	for _frame: int in 120:
		await get_tree().process_frame
		var snapshot: Dictionary = demo.get_test_presentation_snapshot()
		if int(snapshot.get("loading_progress", -1)) == 6 and not bool(snapshot.get("loading_visible", true)):
			return true
	return false


func _same_snapshot(left: Dictionary, right: Dictionary) -> bool:
	return JSON.stringify(left) == JSON.stringify(right)


func _assert_result(name: String, passed: bool, basis: String, detail: String) -> void:
	_results.append({"name": name, "passed": passed, "basis": basis, "detail": detail})
	print("%s %s" % ["PASS" if passed else "FAIL", name])


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX)
	return ""


func _write_results() -> void:
	var payload := {"task_id": "CH01-HERO-SYSTEM-FIRST-VERTICAL-SLICE-IMPLEMENTATION-01", "results": _results, "pass_count": _results.filter(func(result: Dictionary) -> bool: return bool(result.get("passed", false))).size(), "failure_count": _results.filter(func(result: Dictionary) -> bool: return not bool(result.get("passed", false))).size()}
	FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE).store_string(JSON.stringify(payload, "\t"))


func _finish() -> void:
	var failed: bool = _results.any(func(result: Dictionary) -> bool: return not bool(result.get("passed", false)))
	print("CH01_HERO_SYSTEM_VERTICAL_SLICE tests=%d pass=%d fail=%d" % [_results.size(), _results.filter(func(result: Dictionary) -> bool: return bool(result.get("passed", false))).size(), _results.filter(func(result: Dictionary) -> bool: return not bool(result.get("passed", false))).size()])
	get_tree().quit(1 if failed else 0)

