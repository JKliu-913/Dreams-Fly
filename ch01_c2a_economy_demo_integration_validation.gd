extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-c2a-economy-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const RUN_PROFILE: Ch01RunProfile = preload("res://ch01_run_profile.tres")
const LV1_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv1_profile.tres")
const LV2_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv2_profile.tres")
const TOWER_SCENE: PackedScene = preload("res://antibody_emission_node.tscn")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const SWIFT_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres")
const DENSE_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")
const BUILD_POINT: Vector2 = Vector2(602.0, 480.0)
const ROAD_POINT: Vector2 = Vector2(850.0, 400.0)
const HERO_POINT: Vector2 = Vector2(850.0, 610.0)
const MAX_INITIALIZATION_FRAMES: int = 120

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _log_lines: PackedStringArray = PackedStringArray()
var _initialization_failure: String = ""


class InjectedRunProfileDemo extends Ch01DemoScene:
	var run_profile_override: Ch01RunProfile
	var fail_next_create: bool = false
	var fail_next_remove: bool = false
	var fail_next_profile_sync: bool = false

	func _get_run_profile() -> Ch01RunProfile:
		return run_profile_override

	func _create_managed_tower(map_position: Vector2) -> Node2D:
		if fail_next_create:
			fail_next_create = false
			return null
		return super._create_managed_tower(map_position)

	func _remove_managed_tower(tower: Node2D) -> bool:
		if fail_next_remove:
			fail_next_remove = false
			return false
		return super._remove_managed_tower(tower)

	func _apply_managed_tower_profile(tower: Node2D, profile: AntibodyEmissionNodeProfile) -> bool:
		if fail_next_profile_sync:
			fail_next_profile_sync = false
			return false
		return super._apply_managed_tower_profile(tower, profile)


class FailingBoundaryTowerManager extends TowerManager:
	var fail_next_configure: bool = false
	var fail_next_registry_replace: bool = false

	func _configure_managed_tower_profile(tower: Node2D, profile: AntibodyEmissionNodeProfile) -> bool:
		if fail_next_configure:
			fail_next_configure = false
			return false
		return super._configure_managed_tower_profile(tower, profile)

	func _replace_registered_target_stat_block(target_id: StringName, stat_block: UnitStatBlock) -> bool:
		if fail_next_registry_replace:
			fail_next_registry_replace = false
			return false
		return super._replace_registered_target_stat_block(target_id, stat_block)


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_assert_result("Stable C2A evidence directory is writable / C2A稳定证据目录可写", output_ready, "The requested output directory is checked outside the Demo.", "output=%s" % _output_dir, "Directory access does not prove economy integration.")
	if output_ready:
		await _validate_initialization_and_single_owner()
		if _initialization_failure.is_empty():
			await _validate_build_and_failed_placement_paths()
			await _validate_insufficient_build()
			await _validate_build_creation_failure()
			await _validate_upgrade_and_prepare_sell()
			await _validate_upgrade_preparation_conflict()
			await _validate_upgrade_manager_failure_boundaries()
			await _validate_sell_remove_failure_identity()
			await _validate_upgrade_and_active_wave_sell()
			await _validate_upgrade_and_between_wave_sell()
			await _validate_insufficient_upgrade()
			await _validate_kill_rewards_and_leak_deduplication()
			await _validate_kill_reward_preparation_failure()
			await _validate_zero_reward_death_settlement()
			await _validate_hero_free_death_cooldown_and_redeploy()
			await _validate_current_r4_placement_and_wave_cancel_contract()
	var reports_written: bool = _write_reports()
	var passed: bool = output_ready and reports_written and _initialization_failure.is_empty() and _failure_count() == 0
	print("CH01_C2A_ECONOMY_DEMO_INTEGRATION tests=%d pass=%d fail=%d" % [_results.size(), _pass_count(), _failure_count()])
	get_tree().quit(0 if passed else 1)


func _validate_initialization_and_single_owner() -> void:
	var context: Dictionary = await _create_demo_context()
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var label: Label = demo.get("_energy_label") as Label if demo != null else null
	var snapshots: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots() if demo != null else []
	var source: String = FileAccess.get_file_as_string("res://ch01_demo_scene.gd")
	var valid: bool = demo != null and RUN_PROFILE.initial_energy == 100 and demo.get_economy_balance() == RUN_PROFILE.initial_energy and label != null and label.text == "Energy 100" and _ledger_matches(snapshots, [EconomyTransaction.TYPE_INITIAL_BALANCE], [100], 100, [&"ch01_run_initial_balance"]) and source.contains("var _economy_service: EconomyService") and source.count("_energy =") == 0 and source.count("_energy +=") == 0 and source.count("_energy -=") == 0
	_assert_result("Demo initializes one Profile-funded EconomyService ledger and HUD projection / Demo以Profile资金初始化唯一经济服务账本与HUD投影", valid, "The Resource initial value, public immutable snapshots, live HUD text, and source scan for removed writable energy operations are cross-checked.", "balance=%d transactions=%d hud=%s" % [demo.get_economy_balance() if demo != null else -1, snapshots.size(), label.text if label != null else "missing"], "This does not prove player-facing HUD readability or final UI quality.")
	await _destroy_context(context)


func _validate_build_and_failed_placement_paths() -> void:
	var context: Dictionary = await _create_demo_context()
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	demo.call("_set_build_mode", true)
	var invalid_placed: bool = bool(demo.call("_confirm_antibody_node_placement", ROAD_POINT))
	var after_invalid: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	demo.call("_set_build_mode", true)
	var cancel_event: InputEventMouseButton = InputEventMouseButton.new()
	cancel_event.button_index = MOUSE_BUTTON_RIGHT
	cancel_event.pressed = true
	demo.call("_unhandled_input", cancel_event)
	var after_cancel: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	demo.call("_set_build_mode", true)
	var built: bool = bool(demo.call("_confirm_antibody_node_placement", BUILD_POINT))
	var towers: Array = demo.call("_get_managed_towers") as Array
	var snapshots: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var valid: bool = not invalid_placed and after_invalid.size() == 1 and after_cancel.size() == 1 and built and towers.size() == 1 and demo.get_economy_balance() == 60 and _hud_matches_balance(demo) and _ledger_matches(snapshots, [EconomyTransaction.TYPE_INITIAL_BALANCE, EconomyTransaction.TYPE_BUILD_SPEND], [100, -40], 60, [&"ch01_run_initial_balance", &"ch01_run_tower_0_build"])
	_assert_result("Real build commits once while invalid placement and cancellation write nothing / 真实建塔仅提交一次且非法放置与取消零写入", valid, "TowerManager's actual tower list, placement outcomes, and public ledger snapshots are sampled separately.", "invalid=%s cancel_log=%d built=%s towers=%d balance=%d transactions=%d" % [invalid_placed, after_cancel.size(), built, towers.size(), demo.get_economy_balance(), snapshots.size()], "This does not prove placement-feedback visual quality.")
	await _destroy_context(context)


func _validate_insufficient_build() -> void:
	var profile: Ch01RunProfile = RUN_PROFILE.duplicate_deep() as Ch01RunProfile
	profile.initial_energy = LV1_PROFILE.build_cost - 1
	var context: Dictionary = await _create_demo_context(InjectedRunProfileDemo, profile)
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	demo.call("_set_build_mode", true)
	var before: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var placed: bool = bool(demo.call("_confirm_antibody_node_placement", BUILD_POINT))
	var after: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var valid: bool = not placed and (demo.call("_get_managed_towers") as Array).is_empty() and demo.get_economy_balance() == profile.initial_energy and _snapshots_equal(before, after)
	_assert_result("Insufficient build preserves tower count, balance, and ledger / 能源不足建塔保持塔数余额与账本不变", valid, "A Profile-injected insufficient balance is checked against TowerManager's collection and complete snapshots.", "placed=%s towers=%d balance=%d transactions=%d" % [placed, (demo.call("_get_managed_towers") as Array).size(), demo.get_economy_balance(), after.size()], "This does not prove player-visible affordability feedback.")
	await _destroy_context(context)


func _validate_build_creation_failure() -> void:
	var context: Dictionary = await _create_demo_context(InjectedRunProfileDemo, RUN_PROFILE)
	var demo: InjectedRunProfileDemo = context.get("demo") as InjectedRunProfileDemo
	if demo == null:
		return
	demo.fail_next_create = true
	var before: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var balance_before: int = demo.get_economy_balance()
	demo.call("_set_build_mode", true)
	var placed: bool = bool(demo.call("_confirm_antibody_node_placement", BUILD_POINT))
	var after: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var valid: bool = not placed and (demo.call("_get_managed_towers") as Array).is_empty() and demo.get_economy_balance() == balance_before and _snapshots_equal(before, after) and _hud_matches_balance(demo)
	_assert_result("Prepared build cancellation preserves gameplay and ledger when creation fails / 建造预留在创建失败时取消并保持玩法与账本", valid, "The real placement handler reaches a controlled TowerManager creation failure after preparation; actual tower collection, balance, HUD, and full snapshots are compared.", "placed=%s towers=%d balance=%d transactions=%d" % [placed, (demo.call("_get_managed_towers") as Array).size(), demo.get_economy_balance(), after.size()], "This does not prove placement feedback visuals.")
	await _destroy_context(context)


func _validate_upgrade_and_prepare_sell() -> void:
	var context: Dictionary = await _create_demo_context()
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	demo.call("_set_build_mode", true)
	var built: bool = bool(demo.call("_confirm_antibody_node_placement", BUILD_POINT))
	var tower: Node2D = (demo.call("_get_managed_towers") as Array)[0] as Node2D if not (demo.call("_get_managed_towers") as Array).is_empty() else null
	var lv1_interval: float = float(tower.call("get_effective_attack_interval_seconds")) if tower != null else NAN
	demo.set("_selected_tower", tower)
	demo.call("_on_tower_upgrade_pressed")
	var upgraded_profile: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null else null
	var manager: TowerManager = demo.get("_tower_manager") as TowerManager
	var registry: GlobalStatusRegistry = demo.get_run_global_status_registry()
	var target_id: StringName = manager.get_global_status_target_id(tower) if manager != null and tower != null else &""
	var runtime_interval: float = float(tower.call("get_effective_attack_interval_seconds")) if tower != null else NAN
	var registry_interval: float = registry.resolve_target_value(target_id, SharedStatDefinition.STAT_ATTACK_INTERVAL) if registry != null else NAN
	var details: Label = demo.get("_tower_selection_details") as Label
	var investment: int = int(tower.get_meta("tower_total_invested", -1)) if tower != null else -1
	var upgraded: bool = upgraded_profile != null and upgraded_profile.level == 2 and is_equal_approx(lv1_interval, 0.8) and is_equal_approx(runtime_interval, 0.6) and is_equal_approx(registry_interval, 0.6) and details != null and details.text.contains("Cooldown 0.6s") and demo.get_economy_balance() == 10 and investment == 90 and _hud_matches_balance(demo)
	demo.call("_on_tower_sell_pressed")
	var snapshots: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var valid: bool = built and upgraded and (demo.call("_get_managed_towers") as Array).is_empty() and demo.get_economy_balance() == 100 and _hud_matches_balance(demo) and _ledger_matches(snapshots, [EconomyTransaction.TYPE_INITIAL_BALANCE, EconomyTransaction.TYPE_BUILD_SPEND, EconomyTransaction.TYPE_UPGRADE_SPEND, EconomyTransaction.TYPE_SELL_REFUND], [100, -40, -50, 90], 100, [&"ch01_run_initial_balance", &"ch01_run_tower_0_build", &"ch01_run_tower_0_upgrade", &"ch01_run_tower_0_sell"])
	_assert_result("Successful upgrade synchronizes 0.8-to-0.6 runtime state and PREPARE sell refunds 100 percent / 成功升级同步0.8到0.6运行状态且准备阶段出售返还100%", valid, "The live getter before/after, registry value, runtime Profile, HUD details, investment, actual collection, and independently recomputed exact-source ledger are cross-checked.", "interval=%.1f->%.1f registry=%.1f invested=%d towers=%d balance=%d transactions=%d" % [lv1_interval, runtime_interval, registry_interval, investment, (demo.call("_get_managed_towers") as Array).size(), demo.get_economy_balance(), snapshots.size()], "This does not prove button visual quality or active-wave refund behavior.")
	await _destroy_context(context)


func _validate_upgrade_preparation_conflict() -> void:
	var context: Dictionary = await _create_demo_context()
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	demo.call("_set_build_mode", true)
	var built: bool = bool(demo.call("_confirm_antibody_node_placement", BUILD_POINT))
	var tower: Node2D = (demo.call("_get_managed_towers") as Array)[0] as Node2D if not (demo.call("_get_managed_towers") as Array).is_empty() else null
	var manager: TowerManager = demo.get("_tower_manager") as TowerManager
	var registry: GlobalStatusRegistry = demo.get_run_global_status_registry()
	var target_id: StringName = manager.get_global_status_target_id(tower) if manager != null and tower != null else &""
	var service: EconomyService = demo.get("_economy_service") as EconomyService
	var upgrade_source: StringName = &"ch01_run_tower_0_upgrade"
	var conflict: EconomyReservation = service.prepare_transaction(EconomyTransaction.TYPE_KILL_REWARD, 1, upgrade_source) if service != null else null
	var before: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var balance_before: int = demo.get_economy_balance()
	var investment_before: int = int(tower.get_meta("tower_total_invested", -1)) if tower != null else -1
	var instance_id_before: int = tower.get_instance_id() if tower != null else -1
	demo.set("_selected_tower", tower)
	demo.call("_on_tower_upgrade_pressed")
	var after: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var runtime_profile: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null else null
	var runtime_interval: float = float(tower.call("get_effective_attack_interval_seconds")) if tower != null else NAN
	var registry_interval: float = registry.resolve_target_value(target_id, SharedStatDefinition.STAT_ATTACK_INTERVAL) if registry != null else NAN
	var valid: bool = built and conflict != null and tower.get_instance_id() == instance_id_before and runtime_profile != null and runtime_profile.level == 1 and is_equal_approx(runtime_interval, 0.8) and is_equal_approx(registry_interval, 0.8) and int(tower.get_meta("tower_total_invested", -1)) == investment_before and demo.get_economy_balance() == balance_before and _snapshots_equal(before, after)
	if conflict != null:
		service.cancel_prepared_transaction(conflict)
	_assert_result("Prepared-source conflict rejects upgrade before any runtime mutation / 预留来源冲突在运行状态变更前拒绝升级", valid, "A conflicting typed reservation is held while the real handler is invoked; instance identity, Profile, live getter, registry, investment, balance, and complete snapshots are sampled.", "prepared=%s same_instance=%s level=%d runtime=%.2f registry=%.2f transactions=%d" % [conflict != null, tower != null and tower.get_instance_id() == instance_id_before, runtime_profile.level if runtime_profile != null else -1, runtime_interval, registry_interval, after.size()], "This proves pre-operation rejection, not TowerManager's internal rollback after a registry failure.")
	await _destroy_context(context)


func _validate_upgrade_manager_failure_boundaries() -> void:
	var registry: GlobalStatusRegistry = GlobalStatusRegistry.new()
	var manager: FailingBoundaryTowerManager = FailingBoundaryTowerManager.new()
	manager.name = "FailingBoundaryTowerManager"
	add_child(manager)
	var configured: bool = manager.configure(TOWER_SCENE, LV1_PROFILE, null, null, null, registry)
	var tower: Node2D = manager.create_tower(Vector2.ZERO) if configured else null
	var target_id: StringName = manager.get_global_status_target_id(tower) if tower != null else &""
	var instance_id_before: int = tower.get_instance_id() if tower != null else -1
	var interval_before: float = float(tower.call("get_effective_attack_interval_seconds")) if tower != null else NAN
	var cooldown_before: float = float(tower.call("get_cooldown_remaining")) if tower != null and tower.has_method(&"get_cooldown_remaining") else NAN
	manager.fail_next_configure = true
	var configure_failed_closed: bool = not manager.apply_tower_profile_and_sync_global_status(tower, LV2_PROFILE)
	var after_configure_profile: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null else null
	var after_configure_interval: float = float(tower.call("get_effective_attack_interval_seconds")) if tower != null else NAN
	var after_configure_registry: float = registry.resolve_target_value(target_id, SharedStatDefinition.STAT_ATTACK_INTERVAL)
	manager.fail_next_registry_replace = true
	var registry_failed_closed: bool = not manager.apply_tower_profile_and_sync_global_status(tower, LV2_PROFILE)
	var after_registry_profile: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null else null
	var after_registry_interval: float = float(tower.call("get_effective_attack_interval_seconds")) if tower != null else NAN
	var after_registry_value: float = registry.resolve_target_value(target_id, SharedStatDefinition.STAT_ATTACK_INTERVAL)
	var cooldown_after: float = float(tower.call("get_cooldown_remaining")) if tower != null and tower.has_method(&"get_cooldown_remaining") else NAN
	var valid: bool = configured and tower != null and configure_failed_closed and registry_failed_closed and tower.get_instance_id() == instance_id_before and manager.get_global_status_target_id(tower) == target_id and after_configure_profile == LV1_PROFILE and after_registry_profile == LV1_PROFILE and is_equal_approx(interval_before, 0.8) and is_equal_approx(after_configure_interval, 0.8) and is_equal_approx(after_configure_registry, 0.8) and is_equal_approx(after_registry_interval, 0.8) and is_equal_approx(after_registry_value, 0.8) and is_equal_approx(cooldown_before, cooldown_after)
	_assert_result("TowerManager configure and registry failures preserve one Lv1 runtime instance / 塔管理器配置与注册表失败保持同一Lv1运行实例", valid, "A real managed tower crosses two separately injected internal failure boundaries; instance ID, target ID, runtime Profile, effective getter, registry resolution, and cooldown are sampled before and after.", "configure_fail=%s registry_fail=%s instance=%d target=%s interval=%.1f/%.1f registry=%.1f cooldown=%.3f/%.3f" % [configure_failed_closed, registry_failed_closed, instance_id_before, target_id, after_registry_interval, interval_before, after_registry_value, cooldown_before, cooldown_after], "This isolates TowerManager rollback; Demo balance and ledger are covered by its prepared-operation tests.")
	manager.queue_free()
	await get_tree().process_frame


func _validate_sell_remove_failure_identity() -> void:
	var context: Dictionary = await _create_demo_context(InjectedRunProfileDemo, RUN_PROFILE)
	var demo: InjectedRunProfileDemo = context.get("demo") as InjectedRunProfileDemo
	if demo == null:
		return
	demo.call("_set_build_mode", true)
	var built: bool = bool(demo.call("_confirm_antibody_node_placement", BUILD_POINT))
	var tower: Node2D = (demo.call("_get_managed_towers") as Array)[0] as Node2D if not (demo.call("_get_managed_towers") as Array).is_empty() else null
	demo.set("_selected_tower", tower)
	demo.call("_on_tower_upgrade_pressed")
	var manager: TowerManager = demo.get("_tower_manager") as TowerManager
	var registry: GlobalStatusRegistry = demo.get_run_global_status_registry()
	var instance_id_before: int = tower.get_instance_id() if tower != null else -1
	var target_id_before: StringName = manager.get_global_status_target_id(tower) if manager != null and tower != null else &""
	var profile_before: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null else null
	var interval_before: float = float(tower.call("get_effective_attack_interval_seconds")) if tower != null else NAN
	var investment_before: int = int(tower.get_meta("tower_total_invested", -1)) if tower != null else -1
	var balance_before: int = demo.get_economy_balance()
	var snapshots_before: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	demo.fail_next_remove = true
	demo.call("_on_tower_sell_pressed")
	var towers_after: Array = demo.call("_get_managed_towers") as Array
	var snapshots_after: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var profile_after: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null else null
	var valid: bool = built and tower != null and towers_after.size() == 1 and towers_after[0] == tower and tower.get_instance_id() == instance_id_before and manager.get_global_status_target_id(tower) == target_id_before and registry.has_registered_target(target_id_before) and profile_after == profile_before and profile_after != null and profile_after.level == 2 and is_equal_approx(interval_before, 0.6) and is_equal_approx(float(tower.call("get_effective_attack_interval_seconds")), 0.6) and int(tower.get_meta("tower_total_invested", -1)) == investment_before and demo.get_economy_balance() == balance_before and _snapshots_equal(snapshots_before, snapshots_after) and _hud_matches_balance(demo)
	_assert_result("Failed sell removal cancels reservation without replacement or identity drift / 出售移除失败取消预留且无替代塔或身份漂移", valid, "The controlled removal failure is observed after preparation; the exact tower object and instance ID, registry target, Profile, live interval, investment, balance, HUD, and full snapshots are compared.", "same_instance=%s target=%s registered=%s level=%d invested=%d balance=%d transactions=%d" % [not towers_after.is_empty() and towers_after[0] == tower, target_id_before, registry.has_registered_target(target_id_before), profile_after.level if profile_after != null else -1, investment_before, demo.get_economy_balance(), snapshots_after.size()], "This does not prove sell-button visual feedback.")
	await _destroy_context(context)


func _validate_upgrade_and_active_wave_sell() -> void:
	var context: Dictionary = await _create_demo_context()
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	demo.call("_set_build_mode", true)
	var built: bool = bool(demo.call("_confirm_antibody_node_placement", BUILD_POINT))
	var tower: Node2D = (demo.call("_get_managed_towers") as Array)[0] as Node2D if not (demo.call("_get_managed_towers") as Array).is_empty() else null
	demo.set("_selected_tower", tower)
	demo.call("_on_tower_upgrade_pressed")
	demo.call("_start_next_wave")
	var wave_started: bool = bool(demo.get("_wave_in_progress"))
	demo.call("_on_tower_sell_pressed")
	var snapshots: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var valid: bool = built and wave_started and (demo.call("_get_managed_towers") as Array).is_empty() and demo.get_economy_balance() == 73 and _hud_matches_balance(demo) and _ledger_matches(snapshots, [EconomyTransaction.TYPE_INITIAL_BALANCE, EconomyTransaction.TYPE_BUILD_SPEND, EconomyTransaction.TYPE_UPGRADE_SPEND, EconomyTransaction.TYPE_SELL_REFUND], [100, -40, -50, 63], 73, [&"ch01_run_initial_balance", &"ch01_run_tower_0_build", &"ch01_run_tower_0_upgrade", &"ch01_run_tower_0_sell"])
	_assert_result("Successful active-wave sell floors the Profile 70-percent refund / 成功开波后出售向下取整Profile百分之七十返还", valid, "The actual wave state, tower total investment, TowerManager collection, and ledger are checked separately.", "wave_started=%s towers=%d balance=%d transactions=%d" % [wave_started, (demo.call("_get_managed_towers") as Array).size(), demo.get_economy_balance(), snapshots.size()], "This does not prove the between-wave phase presentation.")
	await _destroy_context(context)


func _validate_upgrade_and_between_wave_sell() -> void:
	var context: Dictionary = await _create_demo_context()
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	demo.call("_set_build_mode", true)
	var built: bool = bool(demo.call("_confirm_antibody_node_placement", BUILD_POINT))
	var tower: Node2D = (demo.call("_get_managed_towers") as Array)[0] as Node2D if not (demo.call("_get_managed_towers") as Array).is_empty() else null
	demo.set("_selected_tower", tower)
	demo.call("_on_tower_upgrade_pressed")
	demo.set("_current_wave_index", 0)
	demo.set("_wave_in_progress", false)
	var between_wave: bool = int(demo.get("_current_wave_index")) >= 0 and not bool(demo.get("_wave_in_progress"))
	demo.call("_on_tower_sell_pressed")
	var snapshots: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var valid: bool = built and between_wave and (demo.call("_get_managed_towers") as Array).is_empty() and demo.get_economy_balance() == 73 and _hud_matches_balance(demo) and _ledger_matches(snapshots, [EconomyTransaction.TYPE_INITIAL_BALANCE, EconomyTransaction.TYPE_BUILD_SPEND, EconomyTransaction.TYPE_UPGRADE_SPEND, EconomyTransaction.TYPE_SELL_REFUND], [100, -40, -50, 63], 73, [&"ch01_run_initial_balance", &"ch01_run_tower_0_build", &"ch01_run_tower_0_upgrade", &"ch01_run_tower_0_sell"])
	_assert_result("Between-wave sell floors the same 70-percent total-investment refund / 波间出售同样按总投入百分之七十向下取整", valid, "A completed-wave phase state is sampled independently from the Profile refund and exact-source ledger recomputation.", "between=%s towers=%d balance=%d transactions=%d" % [between_wave, (demo.call("_get_managed_towers") as Array).size(), demo.get_economy_balance(), snapshots.size()], "This does not prove between-wave UI presentation.")
	await _destroy_context(context)


func _validate_insufficient_upgrade() -> void:
	var profile: Ch01RunProfile = RUN_PROFILE.duplicate(true) as Ch01RunProfile
	profile.initial_energy = LV1_PROFILE.build_cost
	var context: Dictionary = await _create_demo_context(InjectedRunProfileDemo, profile)
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	demo.call("_set_build_mode", true)
	var built: bool = bool(demo.call("_confirm_antibody_node_placement", BUILD_POINT))
	var tower: Node2D = (demo.call("_get_managed_towers") as Array)[0] as Node2D if not (demo.call("_get_managed_towers") as Array).is_empty() else null
	demo.set("_selected_tower", tower)
	var before: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	demo.call("_on_tower_upgrade_pressed")
	var runtime_profile: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null else null
	var after: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var valid: bool = built and demo.get_economy_balance() == 0 and runtime_profile != null and runtime_profile.level == 1 and _snapshots_equal(before, after)
	_assert_result("Insufficient upgrade preserves actual tower, balance, and ledger / 能源不足升级保持实际塔、余额与账本不变", valid, "A Profile-injected low-energy Demo compares the live tower Profile with complete snapshots before and after the real upgrade handler.", "balance=%d level=%d transactions=%d" % [demo.get_economy_balance(), runtime_profile.level if runtime_profile != null else -1, after.size()], "This does not prove player-visible insufficient-energy messaging.")
	await _destroy_context(context)


func _validate_kill_rewards_and_leak_deduplication() -> void:
	var context: Dictionary = await _create_demo_context()
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	var before: int = demo.get_economy_balance()
	var hud_after_each: bool = true
	var expected_balance: int = before
	for profile: EnemyProfile in [SLIME_PROFILE, SWIFT_PROFILE, DENSE_PROFILE]:
		var enemy: Node2D = demo.call("_spawn_enemy", 0.0, profile, &"") as Node2D
		if enemy != null:
			enemy.call("take_damage", 999)
			await get_tree().process_frame
			expected_balance += profile.kill_reward
			hud_after_each = hud_after_each and demo.get_economy_balance() == expected_balance and _hud_matches_balance(demo)
			demo.call("_on_enemy_died", enemy)
	var leak_enemy: Node2D = demo.call("_spawn_enemy", 0.0, SLIME_PROFILE, &"") as Node2D
	var leak_record: Dictionary = demo.call("_find_enemy_record", leak_enemy) as Dictionary if leak_enemy != null else {}
	demo.call("_on_enemy_reached_base", leak_record)
	var snapshots: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var valid: bool = hud_after_each and demo.get_economy_balance() == before + 19 and snapshots.size() == 4 and _hud_matches_balance(demo) and _ledger_matches(snapshots, [EconomyTransaction.TYPE_INITIAL_BALANCE, EconomyTransaction.TYPE_KILL_REWARD, EconomyTransaction.TYPE_KILL_REWARD, EconomyTransaction.TYPE_KILL_REWARD], [100, 5, 4, 10], 119, [&"ch01_run_initial_balance", &"ch01_run_kill_enemy_0", &"ch01_run_kill_enemy_1", &"ch01_run_kill_enemy_2"])
	_assert_result("Three Profile kill rewards settle once each while leak and duplicate death write nothing / 三类Profile击杀奖励各结算一次且漏怪与重复死亡零写入", valid, "Three actual enemy death signals, a second death callback, a leak resolution, and public ledger snapshots are cross-checked.", "balance=%d transactions=%d leaked=%s" % [demo.get_economy_balance(), snapshots.size(), not leak_record.is_empty()], "This does not prove complete five-wave pacing.")
	await _destroy_context(context)


func _validate_kill_reward_preparation_failure() -> void:
	var context: Dictionary = await _create_demo_context()
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	var enemy: Node2D = demo.call("_spawn_enemy", 0.0, SLIME_PROFILE, &"") as Node2D
	var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary if enemy != null else {}
	var enemy_instance_id: int = enemy.get_instance_id() if enemy != null else -1
	var spawn_order: int = int(record.get("spawn_order", -1))
	var registry: GlobalStatusRegistry = demo.get_run_global_status_registry()
	var target_id: StringName = record.get("global_status_target_id", &"") as StringName
	var service: EconomyService = demo.get("_economy_service") as EconomyService
	var source_id: StringName = &"ch01_run_kill_enemy_0"
	var conflict: EconomyReservation = service.prepare_transaction(EconomyTransaction.TYPE_BUILD_SPEND, 1, source_id) if service != null else null
	var before: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var balance_before: int = demo.get_economy_balance()
	if enemy != null:
		enemy.call("take_damage", 999)
	await get_tree().process_frame
	var still_active: bool = enemy != null and (demo.get("_enemies") as Array).has(enemy) and bool(record.get("active", false)) and not bool(record.get("resolved", true)) and registry.has_registered_target(target_id)
	var rejected_unchanged: bool = conflict != null and still_active and demo.get_economy_balance() == balance_before and _snapshots_equal(before, demo.get_economy_transaction_snapshots())
	var released: bool = service.cancel_prepared_transaction(conflict) if service != null and conflict != null else false
	if released and enemy != null:
		demo.call("_on_enemy_died", enemy)
	await get_tree().create_timer(1.0).timeout
	var after: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var enemy_records_after: Array = demo.get("_enemy_records") as Array
	var enemy_removed: bool = not _contains_valid_enemy_instance_id(demo.get("_enemies") as Array, enemy_instance_id)
	var record_removed: bool = not _contains_enemy_record_spawn_order(enemy_records_after, spawn_order)
	var resolved_once: bool = record_removed and enemy_removed and not registry.has_registered_target(target_id) and demo.get_economy_balance() == balance_before + 5 and _ledger_matches(after, [EconomyTransaction.TYPE_INITIAL_BALANCE, EconomyTransaction.TYPE_KILL_REWARD], [100, 5], 105, [&"ch01_run_initial_balance", source_id])
	var valid: bool = rejected_unchanged and released and resolved_once and _hud_matches_balance(demo)
	_assert_result("Kill preparation failure leaves enemy active, then released retry settles exactly once / 击杀预留失败保持敌人活动且释放后仅结算一次", valid, "A conflicting typed reservation blocks the real death callback before record, collection, and registry mutations; after cancellation the same record is finalized and the exact-source ledger is recomputed.", "prepared=%s active_after_reject=%s released=%s resolved_once=%s balance=%d transactions=%d" % [conflict != null, still_active, released, resolved_once, demo.get_economy_balance(), after.size()], "This does not prove death VFX timing in a rendered viewport.")
	await _destroy_context(context)


func _validate_zero_reward_death_settlement() -> void:
	var context: Dictionary = await _create_demo_context()
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	var zero_profile: EnemyProfile = SLIME_PROFILE.duplicate_deep() as EnemyProfile
	zero_profile.enemy_id = &"bilirubin_zero_reward"
	zero_profile.display_name = "Zero Reward Bilirubin"
	zero_profile.kill_reward = 0
	var before: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var enemy: Node2D = demo.call("_spawn_enemy", 0.0, zero_profile, &"") as Node2D
	var record: Dictionary = demo.call("_find_enemy_record", enemy) as Dictionary if enemy != null else {}
	if enemy != null:
		enemy.call("take_damage", 999)
		await get_tree().create_timer(1.0).timeout
	var after: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var enemy_instance_id: int = enemy.get_instance_id() if enemy != null else -1
	var spawn_order: int = int(record.get("spawn_order", -1))
	var removed: bool = (record.is_empty() or not _contains_enemy_record_spawn_order(demo.get("_enemy_records") as Array, spawn_order)) and not _contains_valid_enemy_instance_id(demo.get("_enemies") as Array, enemy_instance_id)
	var valid: bool = zero_profile.is_valid() and not record.is_empty() and demo.get_economy_balance() == 100 and _snapshots_equal(before, after) and removed
	_assert_result("Legal zero-reward death resolves and cleans up without an economy transaction / 合法零奖励死亡正常结算清理且不写经济交易", valid, "A cloned valid zero-reward EnemyProfile is killed through the real signal, then ledger and record cleanup are sampled after deferred resolution.", "valid_profile=%s removed=%s balance=%d transactions=%d" % [zero_profile.is_valid(), removed, demo.get_economy_balance(), after.size()], "This does not prove full-wave visual pacing.")
	await _destroy_context(context)


func _validate_hero_free_death_cooldown_and_redeploy() -> void:
	var context: Dictionary = await _create_demo_context()
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var before: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var started: bool = controller != null and controller.begin_deploy()
	var preview: HeroCardPlacementResult = controller.preview_deploy(HERO_POINT) if controller != null and started else null
	var deployed: bool = controller != null and preview != null and controller.confirm_deploy(preview)
	var manager: HeroCardManager = controller.get_manager() if controller != null else null
	var hero: HeroCardGrayboxActor = manager.get_hero() if manager != null else null
	if hero != null:
		hero.take_damage(hero.get_hp())
	var cooldown_started: bool = manager != null and manager.get_state_name() == &"cooldown" and is_equal_approx(manager.get_cooldown_remaining(), 10.0)
	if controller != null:
		controller.tick(9.99)
	var blocked_at_999: bool = manager != null and manager.get_state_name() == &"cooldown" and manager.get_cooldown_remaining() > 0.0 and not manager.begin_deploy()
	if controller != null:
		controller.tick(0.01)
	var ready_at_1000: bool = manager != null and manager.get_state_name() == &"ready" and is_zero_approx(manager.get_cooldown_remaining())
	var redeploy_started: bool = controller != null and controller.begin_deploy()
	var redeploy_preview: HeroCardPlacementResult = controller.preview_deploy(HERO_POINT) if controller != null and redeploy_started else null
	var redeployed: bool = controller != null and redeploy_preview != null and controller.confirm_deploy(redeploy_preview)
	var after: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var valid: bool = deployed and cooldown_started and blocked_at_999 and ready_at_1000 and redeployed and manager.get_active_hero_count() == 1 and demo.get_economy_balance() == RUN_PROFILE.initial_energy and _snapshots_equal(before, after) and _hud_matches_balance(demo)
	_assert_result("Hero deploy, death, 9.99/10.00 cooldown, and redeploy remain fully free / 英雄部署死亡9.99与10.00秒冷却及重部署全程免费", valid, "The real Hero manager state, live hero death, both cooldown boundaries, redeployed instance count, balance, HUD, and complete ledger snapshots are cross-checked.", "deployed=%s cooldown=%s blocked_9.99=%s ready_10=%s redeployed=%s heroes=%d balance=%d transactions=%d" % [deployed, cooldown_started, blocked_at_999, ready_at_1000, redeployed, manager.get_active_hero_count() if manager != null else -1, demo.get_economy_balance(), after.size()], "This does not prove cooldown animation, sound, or viewport readability.")
	await _destroy_context(context)


func _validate_current_r4_placement_and_wave_cancel_contract() -> void:
	var context: Dictionary = await _create_demo_context()
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		return
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var road_point: Vector2 = path.to_global(path.curve.sample_baked(path.curve.get_baked_length() * 0.5)) if path != null and path.curve != null else Vector2.INF
	var road_allowed: bool = demo.call("_is_antibody_node_placement_allowed", road_point) if road_point.is_finite() else true
	var legal_point: Vector2 = Vector2.INF
	for y: int in range(240, 721, 40):
		for x: int in range(280, 1261, 40):
			var candidate: Vector2 = Vector2(x, y)
			var candidate_allowed: bool = demo.call("_is_antibody_node_placement_allowed", candidate)
			if candidate_allowed:
				legal_point = candidate
				break
		if legal_point.is_finite():
			break
	var legal_allowed: bool = legal_point.is_finite() and demo.call("_is_antibody_node_placement_allowed", legal_point)
	demo.call("_set_build_mode", true)
	var before: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	demo.call("_start_next_wave")
	var preview_active: bool = demo.call("_is_placement_preview_active")
	var wave_in_progress: bool = demo.get("_wave_in_progress")
	var after: Array[EconomyTransaction] = demo.get_economy_transaction_snapshots()
	var valid: bool = path != null and path.curve != null and not road_allowed and legal_allowed and wave_in_progress and not preview_active and (demo.call("_get_managed_towers") as Array).is_empty() and _snapshots_equal(before, after)
	_assert_result("Current R4 path-derived placement and wave-start cancellation keep economy untouched / 当前R4路径派生放置与开波取消保持经济不变", valid, "The live ordered Path2D supplies a road sample, a canvas scan finds currently legal blank ground without a legacy coordinate oracle, and the current wave-start function boundary cancels the real build preview while tower collection and snapshots remain unchanged.", "road=%s road_allowed=%s legal=%s legal_allowed=%s wave=%s preview=%s towers=%d transactions=%d" % [road_point, road_allowed, legal_point, legal_allowed, wave_in_progress, preview_active, (demo.call("_get_managed_towers") as Array).size(), after.size()], "This is a non-visual current-contract regression; headless screenshot evidence remains C2B.")
	await _destroy_context(context)


func _ledger_matches(snapshots: Array[EconomyTransaction], expected_types: Array[StringName], expected_deltas: Array[int], expected_balance: int, expected_sources: Array[StringName] = []) -> bool:
	if snapshots.size() != expected_types.size() or snapshots.size() != expected_deltas.size() or (not expected_sources.is_empty() and snapshots.size() != expected_sources.size()):
		return false
	var recomputed: int = 0
	var observed_sources: Dictionary[StringName, bool] = {}
	for index: int in snapshots.size():
		var transaction: EconomyTransaction = snapshots[index]
		if transaction.sequence != index + 1 or transaction.transaction_type != expected_types[index] or transaction.amount != absi(expected_deltas[index]) or transaction.balance_delta != expected_deltas[index] or transaction.balance_before != recomputed or transaction.source_id.is_empty() or observed_sources.has(transaction.source_id) or (not expected_sources.is_empty() and transaction.source_id != expected_sources[index]):
			return false
		observed_sources[transaction.source_id] = true
		recomputed += expected_deltas[index]
		if transaction.balance_after != recomputed:
			return false
	return recomputed == expected_balance


func _contains_valid_enemy_instance_id(enemies: Array, expected_instance_id: int) -> bool:
	if expected_instance_id < 0:
		return false
	for candidate: Variant in enemies:
		var enemy: Node2D = candidate as Node2D
		if enemy != null and is_instance_valid(enemy) and enemy.get_instance_id() == expected_instance_id:
			return true
	return false


func _contains_enemy_record_spawn_order(records: Array, expected_spawn_order: int) -> bool:
	if expected_spawn_order < 0:
		return false
	for candidate: Variant in records:
		var record: Dictionary = candidate as Dictionary
		if not record.is_empty() and int(record.get("spawn_order", -1)) == expected_spawn_order:
			return true
	return false


func _hud_matches_balance(demo: Ch01DemoScene) -> bool:
	var label: Label = demo.get("_energy_label") as Label if demo != null else null
	return demo != null and label != null and label.text == "Energy %d" % demo.get_economy_balance()


func _snapshots_equal(first: Array[EconomyTransaction], second: Array[EconomyTransaction]) -> bool:
	if first.size() != second.size():
		return false
	for index: int in first.size():
		var left: EconomyTransaction = first[index]
		var right: EconomyTransaction = second[index]
		if left.sequence != right.sequence or left.transaction_type != right.transaction_type or left.amount != right.amount or left.balance_delta != right.balance_delta or left.balance_before != right.balance_before or left.balance_after != right.balance_after or left.source_id != right.source_id:
			return false
	return true


func _create_demo_context(script_override: Script = null, run_profile_override: Ch01RunProfile = null) -> Dictionary:
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		return {}
	if script_override != null:
		demo.set_script(script_override)
		if run_profile_override != null:
			demo.set("run_profile_override", run_profile_override)
	add_child(demo)
	if not await _wait_for_public_loading_completion(demo):
		demo.queue_free()
		await get_tree().process_frame
		return {}
	return {"demo": demo}


func _wait_for_public_loading_completion(demo: Ch01DemoScene) -> bool:
	for _frame: int in MAX_INITIALIZATION_FRAMES:
		if demo == null or not is_instance_valid(demo):
			_initialization_failure = "Demo instance became invalid while waiting for public loading completion."
			return false
		var presentation: Dictionary = demo.get_test_presentation_snapshot()
		var loading_progress: int = int(presentation.get("loading_progress", -1.0))
		var loading_visible: bool = bool(presentation.get("loading_visible", true))
		if loading_progress == 6 and not loading_visible:
			return true
		await get_tree().process_frame
	_initialization_failure = "Public loading completion timed out after %d frames." % MAX_INITIALIZATION_FRAMES
	return false


func _destroy_context(context: Dictionary) -> void:
	var demo: Node = context.get("demo") as Node
	if demo != null and is_instance_valid(demo):
		demo.queue_free()
	await get_tree().process_frame


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw_path: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			return raw_path.simplify_path() if raw_path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(raw_path).simplify_path()
	return ""


func _assert_result(target: String, passed: bool, independent_basis: String, evidence: String, does_not_prove: String) -> void:
	_results.append({"target": target, "passed": passed, "independent_basis": independent_basis, "evidence": evidence, "does_not_prove": does_not_prove})
	_log_lines.append("[%s] %s :: %s" % ["PASS" if passed else "FAIL", target, evidence])
	print("%s: %s :: %s" % ["PASS" if passed else "FAIL", target, evidence])


func _pass_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		count += 1 if bool(result.get("passed", false)) else 0
	return count


func _failure_count() -> int:
	return _results.size() - _pass_count()


func _write_reports() -> bool:
	var json_file: FileAccess = FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	var log_file: FileAccess = FileAccess.open(_output_dir.path_join("command_log.txt"), FileAccess.WRITE)
	var review_file: FileAccess = FileAccess.open(_output_dir.path_join("review.md"), FileAccess.WRITE)
	if json_file == null or log_file == null or review_file == null:
		return false
	json_file.store_string(JSON.stringify({"tests": _results.size(), "pass": _pass_count(), "fail": _failure_count(), "results": _results}, "\t"))
	json_file.close()
	log_file.store_string("\n".join(_log_lines) + "\n")
	log_file.close()
	var review: String = "# CH01-C2A Economy Demo Integration validation\n\n- Scope: non-visual run-scoped EconomyService Demo integration.\n- Result: %d/%d PASS.\n\n" % [_pass_count(), _results.size()]
	for result: Dictionary in _results:
		review += "## %s\n\n- Independent basis: %s\n- Evidence: %s\n- Does not prove: %s\n\n" % [String(result.get("target", "")), String(result.get("independent_basis", "")), String(result.get("evidence", "")), String(result.get("does_not_prove", ""))]
	review_file.store_string(review)
	review_file.close()
	return FileAccess.file_exists(_output_dir.path_join("results.json")) and FileAccess.file_exists(_output_dir.path_join("command_log.txt")) and FileAccess.file_exists(_output_dir.path_join("review.md"))

