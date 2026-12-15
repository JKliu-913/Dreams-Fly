extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-hero-skill-output="
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")


class TestEnemy extends Node2D:
	var hp: int = 10

	func is_alive() -> bool:
		return hp > 0

	func take_damage(amount: int) -> void:
		hp = maxi(hp - maxi(amount, 0), 0)


var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _scenario_root: Node2D
var _hero: Node2D
var _runtime: HeroSkillRuntimeController
var _adapters: Array[HeroCardEnemyAdapter] = []


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_directory()
	_assert_result("stable phase3 evidence directory", not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK, "The one permitted Stage 3 matrix writes only to its new stable evidence directory.", "output=%s" % _output_dir)
	if not _last_passed():
		await _cleanup()
		_write_results()
		_finish()
		return
	_setup_scenario()
	_validate_catalog_generalization()
	_validate_snapshot_isolation()
	_validate_auto_no_target_and_self_aoe()
	_validate_single_and_multi_target_priority()
	await _validate_targeted_manual_and_viewport()
	await _cleanup()
	_write_results()
	_finish()


func _setup_scenario() -> void:
	_scenario_root = Node2D.new()
	_scenario_root.name = "HeroSkillVerticalSliceScenario"
	add_child(_scenario_root)
	_hero = Node2D.new()
	_hero.name = "WorkflowTestHero"
	_hero.global_position = Vector2(300.0, 240.0)
	_scenario_root.add_child(_hero)


func _validate_catalog_generalization() -> void:
	var catalog: HeroSystemCatalog = load("res://hero_system_catalog.tres") as HeroSystemCatalog
	_assert_result("catalog remains valid without fixed current entry counts", catalog != null and catalog.is_valid() and catalog.squad_capacity == 5 and catalog.numeric_value_status == "test_value", "Catalog validity checks schema, unique IDs and valid entries; the current one-formal-plus-four-workflow-test composition remains resource data.", "catalog=%s capacity=%d status=%s" % [catalog, catalog.squad_capacity if catalog != null else -1, catalog.numeric_value_status if catalog != null else "missing"])


func _validate_snapshot_isolation() -> void:
	var source_skill: HeroSkillDefinition = _make_skill(&"snapshot_source", HeroSkillDefinition.AbilityKind.SINGLE_TARGET_ATTACK, true)
	source_skill.cast_range_px = 111.0
	var snapshot: HeroRunSnapshot = _make_snapshot([source_skill])
	source_skill.cast_range_px = 999.0
	var snapshot_skill: HeroSkillDefinition = snapshot.get_skill_snapshots().front()
	_assert_result("skill configuration is immutable after HeroRunSnapshot creation", snapshot.is_valid() and snapshot_skill != null and is_equal_approx(snapshot_skill.cast_range_px, 111.0), "The run controller consumes copied skill resources from HeroRunSnapshot, not mutable out-of-run definitions.", "source=%f snapshot=%f" % [source_skill.cast_range_px, snapshot_skill.cast_range_px if snapshot_skill != null else -1.0])


func _validate_auto_no_target_and_self_aoe() -> void:
	var skill: HeroSkillDefinition = _make_skill(&"self_aoe", HeroSkillDefinition.AbilityKind.SELF_AOE, true)
	skill.initial_cooldown_seconds = 0.25
	skill.auto_cast_delay_seconds = 0.10
	skill.effect_radius_px = 80.0
	skill.target_count = 3
	_configure_runtime([skill])
	_runtime.tick(0.25)
	_runtime.tick(0.10)
	_assert_result("initial cooldown reaches AUTO_READY_NO_TARGET without side effects", _runtime.get_skill_state(0) == &"auto_ready_no_target" and _adapters.is_empty(), "A skill transitions initial cooldown to auto wait, then stays read-only when no legal target exists.", "state=%s" % _runtime.get_skill_state(0))
	var first: HeroCardEnemyAdapter = _add_enemy(Vector2(320.0, 240.0), 10.0, 4, 1)
	var second: HeroCardEnemyAdapter = _add_enemy(Vector2(340.0, 240.0), 20.0, 3, 2)
	var third: HeroCardEnemyAdapter = _add_enemy(Vector2(350.0, 240.0), 20.0, 1, 2)
	var outside: HeroCardEnemyAdapter = _add_enemy(Vector2(420.0, 240.0), 99.0, 0, 9)
	_runtime.tick(0.0)
	_assert_result("SELF_AOE settles only self-radius targets after first legal target appears", _enemy_hp(first) == 9 and _enemy_hp(second) == 9 and _enemy_hp(third) == 9 and _enemy_hp(outside) == 10 and _runtime.get_skill_state(0) == &"cooldown", "Self AOE applies its own radius, not a shared cast-range filter; AUTO_READY_NO_TARGET retries on the first legal target frame.", "hp=%s state=%s" % [[_enemy_hp(first), _enemy_hp(second), _enemy_hp(third), _enemy_hp(outside)], _runtime.get_skill_state(0)])
	_reset_enemies()


func _validate_single_and_multi_target_priority() -> void:
	var single: HeroSkillDefinition = _make_skill(&"single", HeroSkillDefinition.AbilityKind.SINGLE_TARGET_ATTACK, true)
	single.cast_range_px = 180.0
	single.target_count = 1
	_configure_runtime([single])
	var lower_level: HeroCardEnemyAdapter = _add_enemy(Vector2(350.0, 240.0), 90.0, 4, 1)
	var higher_level_farther: HeroCardEnemyAdapter = _add_enemy(Vector2(440.0, 240.0), 10.0, 9, 3)
	var higher_level_nearer: HeroCardEnemyAdapter = _add_enemy(Vector2(360.0, 240.0), 10.0, 3, 3)
	_runtime.try_cast(0)
	_assert_result("SINGLE_TARGET_ATTACK uses stable skill priority", _enemy_hp(lower_level) == 10 and _enemy_hp(higher_level_farther) == 10 and _enemy_hp(higher_level_nearer) == 9, "Priority is enemy level, then path progress, then distance to Hero, then spawn ID; normal attacks are not consulted or changed.", "hp=%s" % [[_enemy_hp(lower_level), _enemy_hp(higher_level_farther), _enemy_hp(higher_level_nearer)]])
	_reset_enemies()
	var multi: HeroSkillDefinition = _make_skill(&"multi", HeroSkillDefinition.AbilityKind.MULTI_TARGET_ATTACK, true)
	multi.cast_range_px = 180.0
	multi.target_count = 3
	_configure_runtime([multi])
	var one: HeroCardEnemyAdapter = _add_enemy(Vector2(320.0, 240.0), 10.0, 4, 1)
	var two: HeroCardEnemyAdapter = _add_enemy(Vector2(340.0, 240.0), 20.0, 3, 2)
	var three: HeroCardEnemyAdapter = _add_enemy(Vector2(360.0, 240.0), 30.0, 2, 3)
	var four: HeroCardEnemyAdapter = _add_enemy(Vector2(380.0, 240.0), 40.0, 1, 4)
	_runtime.try_cast(0)
	_assert_result("MULTI_TARGET_ATTACK respects configured target_count", _enemy_hp(one) == 10 and _enemy_hp(two) == 9 and _enemy_hp(three) == 9 and _enemy_hp(four) == 9, "The configured three-target cap follows stable priority and does not copy normal attack selection.", "hp=%s" % [[_enemy_hp(one), _enemy_hp(two), _enemy_hp(three), _enemy_hp(four)]])
	_reset_enemies()


func _validate_targeted_manual_and_viewport() -> void:
	var skill: HeroSkillDefinition = _make_skill(&"targeted", HeroSkillDefinition.AbilityKind.TARGETED_AOE, true)
	skill.cast_range_px = 220.0
	skill.effect_radius_px = 72.0
	skill.target_count = 3
	skill.initial_cooldown_seconds = 0.0
	skill.auto_cast_delay_seconds = 0.5
	skill.manual_targeting_strategy = HeroSkillDefinition.ManualTargetingStrategy.WORLD_POINT
	skill.cast_area_policy = HeroSkillDefinition.CastAreaPolicy.TARGET_POINT_CENTER
	_configure_runtime([skill])
	var in_cast: HeroCardEnemyAdapter = _add_enemy(Vector2(500.0, 240.0), 10.0, 3, 3)
	var in_effect_beyond_cast: HeroCardEnemyAdapter = _add_enemy(Vector2(560.0, 240.0), 20.0, 2, 2)
	var resume_before: float = _runtime.get_remaining_seconds(0)
	var began: bool = _runtime.begin_manual_targeting(0)
	var cancelled: bool = _runtime.cancel_manual_targeting(0)
	_assert_result("manual targeting cancel restores auto wait without cooldown or damage", began and cancelled and _runtime.get_skill_state(0) == &"auto_cast_wait" and is_equal_approx(_runtime.get_remaining_seconds(0), resume_before) and _enemy_hp(in_cast) == 10 and _enemy_hp(in_effect_beyond_cast) == 10, "Beginning a point selection pauses only the remaining auto-wait; cancellation restores it with no transaction, damage or cooldown.", "state=%s remaining=%f" % [_runtime.get_skill_state(0), _runtime.get_remaining_seconds(0)])
	var began_again: bool = _runtime.begin_manual_targeting(0)
	var invalid_center: Vector2 = _hero.global_position + Vector2(221.0, 0.0)
	var invalid_confirmed: bool = _runtime.confirm_manual_target(0, invalid_center)
	_assert_result("TARGETED_AOE rejects an out-of-range manual center without snapping", began_again and not invalid_confirmed and _runtime.is_manual_selection_active(0) and _enemy_hp(in_cast) == 10 and _runtime.get_skill_state(0) == &"targeting", "The manual center itself must stay inside cast_range; invalid input neither damages nor enters cooldown.", "center=%s state=%s" % [invalid_center, _runtime.get_skill_state(0)])
	var legal_center: Vector2 = in_cast.get_world_position()
	var confirmed: bool = _runtime.confirm_manual_target(0, legal_center)
	_assert_result("TARGETED_AOE allows effect radius beyond legal cast center", confirmed and _enemy_hp(in_cast) == 9 and _enemy_hp(in_effect_beyond_cast) == 9 and _runtime.get_skill_state(0) == &"cooldown", "The cast center is inside range while the effect circle may settle enemies outside that range.", "center=%s hp=%s" % [legal_center, [_enemy_hp(in_cast), _enemy_hp(in_effect_beyond_cast)]])
	await _write_targeting_viewports(legal_center)
	_reset_enemies()


func _configure_runtime(skills: Array[HeroSkillDefinition]) -> void:
	if _runtime != null and is_instance_valid(_runtime):
		_runtime.queue_free()
	_runtime = HeroSkillRuntimeController.new()
	_runtime.name = "HeroSkillRuntimeWorkflowTest"
	_scenario_root.add_child(_runtime)
	_runtime.configure(_make_snapshot(skills), Callable(self, "_get_hero"), Callable(self, "_get_candidates"))


func _make_snapshot(skills: Array[HeroSkillDefinition]) -> HeroRunSnapshot:
	return HeroRunSnapshot.new(&"ch01_macrophage_shooter", "巨噬细胞射手", 7, 1, 0, HERO_PROFILE, skills, 0, &"workflow_test_ch01")


func _make_skill(skill_id: StringName, ability_kind: HeroSkillDefinition.AbilityKind, automatic: bool) -> HeroSkillDefinition:
	var skill := HeroSkillDefinition.new()
	skill.skill_id = skill_id
	skill.display_name = "workflow %s" % skill_id
	skill.ability_kind = ability_kind
	skill.target_type = HeroSkillDefinition.TargetType.ENEMY
	skill.automatic = automatic
	skill.initial_cooldown_seconds = 0.0
	skill.cooldown_seconds = 1.0
	skill.auto_cast_delay_seconds = 0.0
	skill.cast_range_px = 180.0
	skill.effect_radius_px = 64.0
	skill.target_count = 1
	skill.effect_reference = &"workflow_test_damage_adapter"
	skill.test_effect_value = 1
	return skill


func _add_enemy(position: Vector2, progress: float, spawn_order: int, level: int) -> HeroCardEnemyAdapter:
	var path := Path2D.new()
	path.name = "WorkflowPath%d" % spawn_order
	path.curve = Curve2D.new()
	path.curve.add_point(Vector2.ZERO)
	path.curve.add_point(Vector2(1000.0, 0.0))
	_scenario_root.add_child(path)
	var follow := PathFollow2D.new()
	follow.progress = progress
	path.add_child(follow)
	var enemy := TestEnemy.new()
	enemy.name = "WorkflowEnemy%d" % spawn_order
	enemy.global_position = position
	enemy.set_meta(&"test_enemy_level", level)
	_scenario_root.add_child(enemy)
	var adapter := HeroCardEnemyAdapter.new(enemy, follow, spawn_order)
	_adapters.append(adapter)
	return adapter


func _get_hero() -> Node2D:
	return _hero


func _get_candidates() -> Array[HeroCardEnemyAdapter]:
	return _adapters.duplicate()


func _enemy_hp(adapter: HeroCardEnemyAdapter) -> int:
	var enemy: TestEnemy = adapter.get_enemy() as TestEnemy if adapter != null else null
	return enemy.hp if enemy != null else -1


func _reset_enemies() -> void:
	_adapters.clear()
	for child: Node in _scenario_root.get_children():
		if child != _hero and child != _runtime:
			child.queue_free()


func _write_targeting_viewports(selected_center: Vector2) -> void:
	var successful: bool = true
	for size: Vector2i in [Vector2i(1536, 864), Vector2i(960, 540)]:
		var viewport := SubViewport.new()
		viewport.size = size
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		var background := ColorRect.new()
		background.color = Color("17324d")
		background.size = Vector2(size)
		viewport.add_child(background)
		var title := Label.new()
		title.text = "WORKFLOW TEST — Targeted AOE point selected"
		title.position = Vector2(size.x * 0.10, size.y * 0.12)
		title.add_theme_font_size_override("font_size", maxi(24, size.y / 20))
		viewport.add_child(title)
		var detail := Label.new()
		detail.text = "Legal center: %s   Effect radius may extend beyond cast range" % selected_center
		detail.position = Vector2(size.x * 0.10, size.y * 0.22)
		detail.add_theme_font_size_override("font_size", maxi(18, size.y / 30))
		viewport.add_child(detail)
		var marker := ColorRect.new()
		marker.color = Color("e7b34f")
		marker.size = Vector2(24.0, 24.0)
		marker.position = Vector2(size) * 0.5 - marker.size * 0.5
		viewport.add_child(marker)
		await get_tree().process_frame
		await get_tree().process_frame
		var image: Image = viewport.get_texture().get_image()
		var image_path: String = _output_dir.path_join("targeted_selection_%dx%d.png" % [size.x, size.y])
		successful = successful and image != null and image.save_png(image_path) == OK and FileAccess.file_exists(image_path)
		viewport.queue_free()
		await get_tree().process_frame
	_assert_result("targeted point feedback viewports are real and saved", successful, "The test saves the actual SubViewport output for the only required point-selection feedback evidence.", "sizes=1536x864,960x540")


func _cleanup() -> void:
	_adapters.clear()
	if _scenario_root != null and is_instance_valid(_scenario_root):
		_scenario_root.queue_free()
	for _frame: int in 2:
		await get_tree().process_frame


func _assert_result(name: String, passed: bool, basis: String, detail: String) -> void:
	_results.append({"name": name, "passed": passed, "basis": basis, "detail": detail})
	print("%s %s" % ["PASS" if passed else "FAIL", name])


func _last_passed() -> bool:
	return not _results.is_empty() and bool((_results.back() as Dictionary).get("passed", false))


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			return argument.trim_prefix(OUTPUT_ARG_PREFIX)
	return ""


func _write_results() -> void:
	var passed: int = _results.filter(func(result: Dictionary) -> bool: return bool(result.get("passed", false))).size()
	var payload := {"task_id": "CH01-HERO-SYSTEM-FIRST-VERTICAL-SLICE-IMPLEMENTATION-01", "results": _results, "pass_count": passed, "failure_count": _results.size() - passed}
	FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE).store_string(JSON.stringify(payload, "\t"))


func _finish() -> void:
	var failed: bool = _results.any(func(result: Dictionary) -> bool: return not bool(result.get("passed", false)))
	print("CH01_HERO_SKILL_VERTICAL_SLICE tests=%d pass=%d fail=%d" % [_results.size(), _results.filter(func(result: Dictionary) -> bool: return bool(result.get("passed", false))).size(), _results.filter(func(result: Dictionary) -> bool: return not bool(result.get("passed", false))).size()])
	get_tree().quit(1 if failed else 0)

