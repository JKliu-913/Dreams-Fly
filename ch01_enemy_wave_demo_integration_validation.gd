extends Node

const TASK_ID: String = "CH01-ENEMY-WAVE-DATA-01 Batch 3B"
const OUTPUT_ARG_PREFIX: String = "--ch01-enemy-wave-demo-03b-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const EnemyProfileType: GDScript = preload("res://enemy_profile.gd")
const WaveDefinitionType: GDScript = preload("res://wave_definition.gd")
const WaveSequenceGeneratorType: GDScript = preload("res://wave_sequence_generator.gd")
const HeroControllerType: GDScript = preload("res://hero_card_demo_controller.gd")
const HeroHUDType: GDScript = preload("res://hero_card_hud_input_controller.gd")
const HERO_PROFILE: HeroCardProfile = preload("res://hero_card_p0_graybox_profile.tres")
const SIZE_1536: Vector2i = Vector2i(1536, 864)
const SIZE_960: Vector2i = Vector2i(960, 540)
const CANVAS_CENTER: Vector2 = Vector2(960.0, 540.0)
const TOWER_POINT: Vector2 = Vector2(602.0, 480.0)
const TIME_TOLERANCE_S: float = 0.0011
const MAX_PUBLIC_INITIALIZATION_FRAMES: int = 120
const REQUIRED_RUNTIME_COMMIT: String = "f92b45effb32582e9756ceb7a0a5f3d292dc70bd"
const IMPLEMENTATION_FILES: PackedStringArray = [
	"res://ch01_demo_scene.gd",
	"res://ch01_demo_scene.tscn",
	"res://enemy_ch01_bilirubin_slime.gd",
	"res://enemy_profile.gd",
	"res://wave_sequence_generator.gd",
	"res://tower_manager.gd",
	"res://antibody_emission_node.gd",
	"res://hero_card_demo_controller.gd",
	"res://engagement_coordinator.gd",
]
const PROFILE_PATHS: Dictionary = {
	&"bilirubin_slime": "res://enemy_ch01_bilirubin_slime_profile.tres",
	&"bilirubin_swift_droplet": "res://enemy_ch01_bilirubin_swift_droplet_profile.tres",
	&"bilirubin_dense_cluster": "res://enemy_ch01_bilirubin_dense_cluster_profile.tres",
}
const EXPECTED_PROFILES: Dictionary = {
	&"bilirubin_slime": {"hp": 3, "speed": 140.0, "reward": 5, "base_damage": 1},
	&"bilirubin_swift_droplet": {"hp": 2, "speed": 200.0, "reward": 4, "base_damage": 1},
	&"bilirubin_dense_cluster": {"hp": 12, "speed": 100.0, "reward": 10, "base_damage": 1},
}
const EXPECTED_GROUPS: Array = [
	[{"id": &"bilirubin_slime", "count": 8, "interval": 1.2, "delay": 0.0}],
	[
		{"id": &"bilirubin_slime", "count": 4, "interval": 0.9, "delay": 0.0},
		{"id": &"bilirubin_swift_droplet", "count": 5, "interval": 0.55, "delay": 1.0},
		{"id": &"bilirubin_slime", "count": 4, "interval": 0.8, "delay": 1.0},
	],
	[
		{"id": &"bilirubin_dense_cluster", "count": 1, "interval": 1.2, "delay": 0.0},
		{"id": &"bilirubin_slime", "count": 6, "interval": 0.8, "delay": 1.0},
		{"id": &"bilirubin_swift_droplet", "count": 4, "interval": 0.55, "delay": 1.0},
		{"id": &"bilirubin_dense_cluster", "count": 2, "interval": 1.2, "delay": 1.0},
	],
	[
		{"id": &"bilirubin_dense_cluster", "count": 2, "interval": 1.2, "delay": 0.0},
		{"id": &"bilirubin_slime", "count": 4, "interval": 0.8, "delay": 0.7},
		{"id": &"bilirubin_swift_droplet", "count": 4, "interval": 0.55, "delay": 0.7},
		{"id": &"bilirubin_slime", "count": 4, "interval": 0.8, "delay": 0.7},
		{"id": &"bilirubin_swift_droplet", "count": 3, "interval": 0.55, "delay": 0.7},
		{"id": &"bilirubin_dense_cluster", "count": 2, "interval": 1.2, "delay": 0.7},
	],
	[
		{"id": &"bilirubin_dense_cluster", "count": 2, "interval": 1.2, "delay": 0.0},
		{"id": &"bilirubin_slime", "count": 5, "interval": 0.8, "delay": 0.6},
		{"id": &"bilirubin_swift_droplet", "count": 5, "interval": 0.55, "delay": 0.6},
		{"id": &"bilirubin_dense_cluster", "count": 2, "interval": 1.2, "delay": 0.6},
		{"id": &"bilirubin_slime", "count": 5, "interval": 0.8, "delay": 0.6},
		{"id": &"bilirubin_swift_droplet", "count": 4, "interval": 0.55, "delay": 0.6},
		{"id": &"bilirubin_dense_cluster", "count": 2, "interval": 1.2, "delay": 0.6},
	],
]
const EXPECTED_REWARDS: Array[int] = [40, 60, 76, 108, 146]
const SCREENSHOTS: PackedStringArray = [
	"ch01_enemy_wave_03b_start_1536x864.png",
	"ch01_enemy_wave_03b_three_types_1536x864.png",
	"ch01_enemy_wave_03b_tower_hero_combat_1536x864.png",
	"ch01_enemy_wave_03b_tower_upgrade_1536x864.png",
	"ch01_enemy_wave_03b_victory_1536x864.png",
	"ch01_enemy_wave_03b_defeat_1536x864.png",
	"ch01_enemy_wave_03b_active_battle_960x540.png",
]
const REQUIRED_SCENARIOS: PackedStringArray = [
	"gate", "wave_runtime", "profiles", "tower", "hero", "victory", "defeat", "camera",
]

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _events: Array[Dictionary] = []
var _metrics: Dictionary = {}
var _screenshots: Dictionary = {}
var _scenario_pass: Dictionary = {}
var _hashes_before: Dictionary = {}
var _hashes_after: Dictionary = {}
var _log_lines: PackedStringArray = []
var _camera_all_fixed: bool = true
var _required_commit_gate: Dictionary = {}
var _tower_first_fixture: Dictionary = {}


class EvidenceOverlay:
	extends CanvasLayer

	var _panel: PanelContainer
	var _label: Label

	func _ready() -> void:
		layer = 100
		_panel = PanelContainer.new()
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(0.015, 0.025, 0.04, 0.90)
		style.border_color = Color(0.26, 0.92, 0.90, 0.96)
		style.set_border_width_all(2)
		style.set_corner_radius_all(5)
		_panel.add_theme_stylebox_override("panel", style)
		add_child(_panel)
		_label = Label.new()
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.add_theme_color_override("font_color", Color.WHITE)
		_label.add_theme_color_override("font_shadow_color", Color.BLACK)
		_label.add_theme_constant_override("shadow_offset_x", 2)
		_label.add_theme_constant_override("shadow_offset_y", 2)
		_panel.add_child(_label)

	func configure(viewport_size: Vector2i, title: String, details: PackedStringArray) -> void:
		var compact: bool = viewport_size.x <= 1000
		var width: float = 330.0 if compact else 430.0
		_panel.position = Vector2(float(viewport_size.x) - width - 12.0, 12.0)
		_panel.custom_minimum_size = Vector2(width, 92.0 if compact else 112.0)
		_label.add_theme_font_size_override("font_size", 12 if compact else 16)
		_label.text = "%s\n%s\nNOT FINAL ART/BALANCE / 非最终美术与平衡" % [title, "\n".join(details)]


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	_output_dir = _read_output_dir()
	var output_ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK
	_hashes_before = _implementation_hashes()
	var gate_failures: int = _failure_count()
	_assert_result(
		"Stable evidence directory is writable / 稳定证据目录可写",
		output_ready,
		"A real project-stable path supplied by the command line is opened independently.",
		"output=%s" % _output_dir,
		"Directory access does not validate gameplay.",
		"Gate"
	)
	_required_commit_gate = _required_commit_is_ancestor()
	_assert_result(
		"Required Batch 3A runtime commit is included in current HEAD / 必要Batch 3A运行提交已包含于当前HEAD",
		bool(_required_commit_gate.get("ancestor_result", false)),
		"Git merge-base --is-ancestor independently verifies that the required five-wave runtime commit remains in the current history.",
		"required_commit=%s current_head=%s ancestor_result=%s git_exit=%s" % [_required_commit_gate.get("required_commit"), _required_commit_gate.get("current_head"), _required_commit_gate.get("ancestor_result"), _required_commit_gate.get("git_exit_code")],
		"Commit ancestry does not prove runtime behavior.",
		"Gate"
	)
	_assert_result(
		"Formal implementation files exist before validation / 正式实现文件在验证前存在",
		_hashes_before.size() == IMPLEMENTATION_FILES.size(),
		"Each locked runtime file is hashed before any scenario runs.",
		"hashes=%s" % _hashes_before,
		"Existence does not prove correctness.",
		"Gate"
	)
	_scenario_pass["gate"] = output_ready and _failure_count() == gate_failures
	if output_ready:
		await _validate_start_and_static_contract()
		await _validate_wave_runtime_timing()
		await _validate_profiles_death_and_leak()
		await _validate_tower_combat_and_economy()
		await _validate_hero_integration_lifecycle()
		await _validate_full_victory()
		await _validate_defeat_paths()
	_hashes_after = _implementation_hashes()
	_assert_result(
		"Formal implementation hashes remain unchanged / 正式实现哈希保持不变",
		_hashes_before == _hashes_after,
		"SHA-256 values are compared before and after all input, probe, combat, and capture scenarios.",
		"before=%s after=%s" % [_hashes_before, _hashes_after],
		"This does not cover files outside the locked runtime set.",
		"Gate"
	)
	_scenario_pass["camera"] = _camera_all_fixed
	var screenshots_complete: bool = _validate_screenshot_bundle()
	var scenarios_complete: bool = _all_required_scenarios_pass()
	_metrics = {
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"display_server": DisplayServer.get_name(),
		"renderer": RenderingServer.get_video_adapter_name(),
		"assertions": _results.size(),
		"passed": _passed_count(),
		"failed": _failure_count(),
		"probe_evidence_used": true,
		"real_input_events": _events.size(),
		"scenario_pass": _scenario_pass,
		"required_commit_gate": _required_commit_gate,
		"tower_first_fixture": _tower_first_fixture,
	}
	var reports_written: bool = _write_reports()
	var passed: bool = output_ready and screenshots_complete and scenarios_complete and reports_written and _failure_count() == 0 and _hashes_before == _hashes_after
	print("CH01_ENEMY_WAVE_DEMO_INTEGRATION_03B tests=%d pass=%d fail=%d screenshots=%d reports=%s" % [_results.size(), _passed_count(), _failure_count(), _screenshots.size(), reports_written])
	if not passed:
		printerr("%s FAIL-CLOSED scenarios=%s screenshots=%s reports=%s" % [TASK_ID, _scenario_pass, screenshots_complete, reports_written])
	get_tree().quit(0 if passed else 1)


func _validate_start_and_static_contract() -> void:
	var start_failures: int = _failure_count()
	var source: String = FileAccess.get_file_as_string("res://ch01_demo_scene.gd")
	_assert_result(
		"Demo has one five-wave runtime source / Demo仅有一套五波运行事实源",
		source.contains("WAVE_DEFINITIONS") and source.contains("wave_sequence_generator.gd") and not source.contains("WAVE_CONFIGS"),
		"An independent static scan requires the five resources/generator and rejects the removed hardcoded array.",
		"definitions=%s generator=%s old_configs=%s" % [source.contains("WAVE_DEFINITIONS"), source.contains("wave_sequence_generator.gd"), source.contains("WAVE_CONFIGS")],
		"Static structure alone does not prove live spawning.",
		"Wave"
	)
	var context: Dictionary = await _create_context(SIZE_1536, "FIVE-WAVE DEMO / 五波DEMO", ["Wave 1-5 runtime loaded / 已加载第1至5波", "Independent integration validation / 独立整合验证"])
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	_assert_result(
		"Formal Demo scene starts clean with five wave data / 正式Demo以五波数据干净启动",
		demo != null and int(demo.get("_current_wave_index")) == -1 and (demo.get("_enemy_records") as Array).is_empty() and int(demo.get("_energy")) == 100 and int(demo.get("_base_hp")) == 10,
		"The actual scene is instantiated in a real SubViewport and observed through scene state plus visible HUD.",
		"wave=%d enemies=%d energy=%d hp=%d" % [int(demo.get("_current_wave_index")) if demo != null else -99, (demo.get("_enemy_records") as Array).size() if demo != null else -1, int(demo.get("_energy")) if demo != null else -1, int(demo.get("_base_hp")) if demo != null else -1],
		"Clean startup does not prove complete waves.",
		"Start"
	)
	if demo != null:
		var wave_label: Label = demo.get("_wave_label") as Label
		_assert_result(
			"Player HUD begins at Wave Ready / 玩家HUD从波次待命开始",
			wave_label != null and wave_label.text == "Wave: Ready",
			"The visible HUD label is cross-checked with the internal wave index.",
			"text=%s" % (wave_label.text if wave_label != null else "missing"),
			"This does not validate later HUD transitions.",
			"Start"
		)
		await _capture(context, SCREENSHOTS[0])
		_assert_camera_fixed(demo, _camera_signature(demo), "clean start / 干净开局")
	await _destroy_context(context)
	_scenario_pass["gate"] = bool(_scenario_pass.get("gate", false)) and _failure_count() == start_failures


func _validate_wave_runtime_timing() -> void:
	var scenario_failures: int = _failure_count()
	var total_runtime_enemies: int = 0
	var total_runtime_reward: int = 0
	var windows: Array[Dictionary] = []
	for wave_index: int in range(EXPECTED_GROUPS.size()):
		var expected_schedule: Array[Dictionary] = _build_expected_schedule(wave_index)
		var context: Dictionary = await _create_context(SIZE_960, "WAVE %d TIMELINE / 第%d波时间线" % [wave_index + 1, wave_index + 1], ["Controlled timing probe / 受控时间探针"])
		var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
		if demo == null:
			_assert_result("Wave %d context exists / 第%d波上下文存在" % [wave_index + 1, wave_index + 1], false, "Formal Demo did not instantiate.", "demo=null", "No wave facts are proven.", "Wave")
			continue
		var definitions: Array = demo.WAVE_DEFINITIONS
		var definition: Resource = definitions[wave_index] as Resource
		var resource_contract_ok: bool = _resource_groups_match(definition, EXPECTED_GROUPS[wave_index] as Array)
		_assert_result(
			"Wave %d resource groups match the locked table / 第%d波资源组匹配锁定表" % [wave_index + 1, wave_index + 1],
			resource_contract_ok,
			"Resource fields are compared with a literal table maintained only by this validator.",
			"groups=%d expected=%d" % [(definition.get("spawn_groups") as Array).size(), (EXPECTED_GROUPS[wave_index] as Array).size()],
			"Field agreement does not prove live scheduler timing.",
			"Wave"
		)
		demo.set("_current_wave_index", wave_index - 1)
		demo.call("_start_next_wave")
		var actual_elapsed: float = 0.0
		var timing_ok: bool = int(demo.get("_spawned_enemy_count")) == 1
		for event_index: int in range(1, expected_schedule.size()):
			var target_time: float = float(expected_schedule[event_index].get("timestamp", 0.0))
			var before_delta: float = maxf(target_time - actual_elapsed - 0.0005, 0.0)
			if before_delta > 0.0:
				demo.call("_process_wave_spawning", before_delta)
				actual_elapsed += before_delta
			timing_ok = timing_ok and int(demo.get("_spawned_enemy_count")) == event_index
			var cross_delta: float = maxf(target_time - actual_elapsed + 0.0006, 0.0006)
			demo.call("_process_wave_spawning", cross_delta)
			actual_elapsed += cross_delta
			timing_ok = timing_ok and int(demo.get("_spawned_enemy_count")) == event_index + 1 and absf(actual_elapsed - target_time) <= TIME_TOLERANCE_S
		var records: Array = demo.get("_enemy_records") as Array
		var actual_ids: Array[StringName] = _record_ids(records)
		var expected_ids: Array[StringName] = _schedule_ids(expected_schedule)
		var generator: WaveSequenceGeneratorType = demo.get("_wave_generator") as WaveSequenceGeneratorType
		_assert_result(
			"Wave %d live order, count, and timestamps match independently / 第%d波实时顺序数量时间独立匹配" % [wave_index + 1, wave_index + 1],
			timing_ok and actual_ids == expected_ids,
			"The validator advances the formal Demo across independently calculated event boundaries and inspects spawned records.",
			"count=%d first=%.3f last=%.3f elapsed=%.4f" % [actual_ids.size(), float(expected_schedule[0].get("timestamp")), float(expected_schedule[-1].get("timestamp")), actual_elapsed],
			"Controlled stepping is probe evidence, not normal-speed player pacing.",
			"Wave"
		)
		_assert_result(
			"Wave %d final spawn is not completion / 第%d波最后生成不等于完成" % [wave_index + 1, wave_index + 1],
			generator != null and generator.has_emitted_all() and not generator.is_complete() and bool(demo.get("_wave_in_progress")) and int(demo.get("_resolved_enemy_count")) == 0,
			"The real generator and Demo wave flag are sampled after the final spawn while no enemy has resolved.",
			"emitted=%d resolved=%d complete=%s" % [generator.get_emitted_count() if generator != null else -1, generator.get_resolved_count() if generator != null else -1, generator.is_complete() if generator != null else false],
			"This does not prove death/leak completion until later scenarios.",
			"Wave"
		)
		total_runtime_enemies += actual_ids.size()
		total_runtime_reward += int(definition.call("get_total_kill_reward"))
		windows.append({"wave": wave_index + 1, "first_s": 0.0, "last_s": float(expected_schedule[-1].get("timestamp")), "count": actual_ids.size()})
		await _destroy_context(context)
	_assert_result(
		"Five live wave probes derive 78 enemies and 430 reward / 五波实时探针派生78敌与430奖励",
		total_runtime_enemies == 78 and total_runtime_reward == 430,
		"Totals are accumulated from five independently observed Demo contexts and Resource rewards.",
		"enemies=%d reward=%d windows=%s" % [total_runtime_enemies, total_runtime_reward, windows],
		"Theoretical reward does not prove every reward delivery; runtime deaths are checked separately.",
		"Wave"
	)
	_metrics["wave_windows"] = windows
	_scenario_pass["wave_runtime"] = _failure_count() == scenario_failures


func _validate_profiles_death_and_leak() -> void:
	var scenario_failures: int = _failure_count()
	var context: Dictionary = await _create_context(SIZE_1536, "THREE ENEMY PROFILES / 三类敌人配置", ["Real actors on R4 Path2D / 真实角色位于R4路径", "TEST VISUAL / 测试视觉"])
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		_assert_result("Profile runtime context exists / 配置运行上下文存在", false, "Formal Demo did not instantiate.", "demo=null", "Profile runtime is unverified.", "Profile")
		_scenario_pass["profiles"] = false
		return
	var camera_before: Dictionary = _camera_signature(demo)
	demo.set("_current_wave_index", 1)
	demo.call("_start_next_wave")
	demo.call("_process_wave_spawning", 20.0)
	var records: Array = demo.get("_enemy_records") as Array
	var by_id: Dictionary = _records_by_profile_id(records)
	var injection_ok: bool = true
	var visual_tokens: Dictionary = {}
	var progress_before: Dictionary = {}
	for enemy_id_variant: Variant in EXPECTED_PROFILES.keys():
		var enemy_id: StringName = enemy_id_variant as StringName
		var typed_records: Array = by_id.get(enemy_id, []) as Array
		var record: Dictionary = typed_records[0] as Dictionary if not typed_records.is_empty() else {}
		var profile: EnemyProfileType = record.get("profile") as EnemyProfileType
		var enemy: Node2D = record.get("enemy") as Node2D
		var follow: PathFollow2D = record.get("follow") as PathFollow2D
		var expected: Dictionary = EXPECTED_PROFILES[enemy_id] as Dictionary
		var profile_ok: bool = profile != null and enemy != null and follow != null and profile.enemy_id == enemy_id and int(enemy.call("get_hp")) == int(expected.get("hp")) and is_equal_approx(float(enemy.call("get_move_speed_px_s")), float(expected.get("speed"))) and int(enemy.call("get_kill_reward")) == int(expected.get("reward")) and int(enemy.call("get_base_damage")) == int(expected.get("base_damage"))
		injection_ok = injection_ok and profile_ok
		if profile != null:
			visual_tokens[enemy_id] = "%s|%s|%s" % [profile.visual_state, profile.visual_tint.to_html(), profile.visual_label]
		if enemy != null and follow != null:
			progress_before[enemy.get_instance_id()] = follow.progress
		_assert_result(
			"%s actor receives locked profile values / %s运行体接收锁定配置" % [enemy_id, enemy_id],
			profile_ok,
			"Actor getters, record profile identity, and an independent literal value table are cross-checked.",
			"hp=%s speed=%s reward=%s base=%s" % [enemy.call("get_hp") if enemy != null else -1, enemy.call("get_move_speed_px_s") if enemy != null else -1, enemy.call("get_kill_reward") if enemy != null else -1, enemy.call("get_base_damage") if enemy != null else -1],
			"This does not promote temporary visuals to final art.",
			"Profile"
		)
	demo.call("_update_enemy_movement", 0.1)
	var movement_ok: bool = true
	for enemy_id_variant: Variant in EXPECTED_PROFILES.keys():
		var enemy_id: StringName = enemy_id_variant as StringName
		var record: Dictionary = (by_id[enemy_id] as Array)[0] as Dictionary
		var enemy: Node2D = record.get("enemy") as Node2D
		var follow: PathFollow2D = record.get("follow") as PathFollow2D
		var expected_delta: float = float((EXPECTED_PROFILES[enemy_id] as Dictionary).get("speed")) * 0.1
		movement_ok = movement_ok and absf(follow.progress - float(progress_before.get(enemy.get_instance_id())) - expected_delta) <= 0.01 and is_equal_approx(float(record.get("progress")), follow.progress)
	_assert_result(
		"All three enemies move from profile speed with PathFollow as truth / 三类敌人按配置速度且PathFollow为真值移动",
		injection_ok and movement_ok,
		"PathFollow and record cache are sampled before/after 0.1 seconds and compared with 14/20/10px independent expectations.",
		"expected_deltas=14/20/10",
		"A controlled delta does not prove long-session movement feel.",
		"Profile"
	)
	_assert_result(
		"Three runtime visuals are distinguishable and new types remain test-only / 三类运行视觉可区分且新类型仅测试",
		visual_tokens.size() == 3 and String(visual_tokens.get(&"bilirubin_swift_droplet", "")).contains("non_final_graybox") and String(visual_tokens.get(&"bilirubin_dense_cluster", "")).contains("non_final_graybox") and visual_tokens.values().duplicate().size() == 3,
		"Profile visual provenance, tint, and visible graybox labels are inspected independently of wave order.",
		"tokens=%s" % visual_tokens,
		"Distinct proxies do not prove final enemy art.",
		"Visual"
	)
	_arrange_three_type_evidence(by_id)
	await _capture(context, SCREENSHOTS[1])
	var energy_before: int = int(demo.get("_energy"))
	var expected_energy: int = energy_before
	var expected_hp: int = int(demo.get("_base_hp"))
	var expected_armor: int = demo.get_base_current_armor()
	var death_and_leak_ok: bool = true
	for enemy_id_variant: Variant in EXPECTED_PROFILES.keys():
		var enemy_id: StringName = enemy_id_variant as StringName
		var typed_records: Array = by_id[enemy_id] as Array
		var death_record: Dictionary = typed_records[0] as Dictionary
		var death_enemy: Node2D = death_record.get("enemy") as Node2D
		var death_profile: EnemyProfileType = death_record.get("profile") as EnemyProfileType
		death_enemy.call("take_damage", death_profile.get_effective_max_health() + death_profile.get_effective_armor_max())
		expected_energy += death_profile.kill_reward
		death_and_leak_ok = death_and_leak_ok and int(demo.get("_energy")) == expected_energy and bool(death_record.get("resolved", false))
		var leak_record: Dictionary = typed_records[1] as Dictionary
		var leak_follow: PathFollow2D = leak_record.get("follow") as PathFollow2D
		var leak_profile: EnemyProfileType = leak_record.get("profile") as EnemyProfileType
		var path: Path2D = leak_follow.get_parent() as Path2D
		leak_follow.progress = path.curve.get_baked_length() - 0.01
		leak_record["progress"] = leak_follow.progress
		demo.call("_update_enemy_movement", 0.01)
		var leak_damage: int = leak_profile.base_damage
		var absorbed: int = mini(expected_armor, leak_damage)
		expected_armor -= absorbed
		expected_hp -= leak_damage - absorbed
		death_and_leak_ok = death_and_leak_ok and int(demo.get("_base_hp")) == expected_hp and demo.get_base_current_armor() == expected_armor and bool(leak_record.get("resolved", false))
	_assert_result(
		"Each profile applies death reward and leak damage exactly once / 各配置死亡奖励与漏怪伤害仅结算一次",
		death_and_leak_ok and int(demo.get("_energy")) == energy_before + 19 and int(demo.get("_base_hp")) == 10 and demo.get_base_current_armor() == 0,
		"Real actor death signals and real PathFollow leak movement are observed for one instance of every profile, with core armor consumed before HP.",
		"energy=%d->%d base_hp=10->%d base_armor=3->%d" % [energy_before, int(demo.get("_energy")), int(demo.get("_base_hp")), demo.get_base_current_armor()],
		"This controlled profile sampling does not represent a full natural battle.",
		"Resolution"
	)
	_assert_camera_fixed(demo, camera_before, "profile movement/death/leak / 配置移动死亡漏怪")
	await _destroy_context(context)
	_scenario_pass["profiles"] = _failure_count() == scenario_failures


func _validate_tower_combat_and_economy() -> void:
	var scenario_failures: int = _failure_count()
	var context: Dictionary = await _create_context(SIZE_1536, "ANTIBODY NODE COMBAT / 抗体发射节点战斗", ["Real build input / 真实建造输入", "FIRST projectile + hit VFX / FIRST投射物与命中特效"])
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var camera_before: Dictionary = _camera_signature(demo)
	var placed: bool = await _place_tower_with_real_input(context, TOWER_POINT)
	var towers: Array = demo.get("_managed_towers") as Array
	_assert_result(
		"Real mouse input places one Lv1 tower and spends 40 / 真实鼠标输入放置一座Lv1塔并扣40",
		placed and towers.size() == 1 and int(demo.get("_energy")) == 60,
		"InputEventMouseButton is dispatched through the SubViewport; tower count and Energy HUD/state are cross-checked.",
		"placed=%s towers=%d energy=%d" % [placed, towers.size(), int(demo.get("_energy"))],
		"This does not prove human pointing comfort.",
		"Input"
	)
	var tower: Node2D = towers[0] as Node2D if not towers.is_empty() else null
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var runtime_profile: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null else null
	var attack_profile: AttackProfile = runtime_profile.attack_profile if runtime_profile != null else null
	var attack_range: float = attack_profile.attack_range_px if attack_profile != null and attack_profile.is_valid() else -1.0
	var range_origin: Vector2 = tower.call("get_range_origin_world_position") as Vector2 if tower != null and tower.has_method("get_range_origin_world_position") else Vector2.INF
	var nearest_progress: float = path.curve.get_closest_offset(range_origin) if path != null and path.curve != null and range_origin.is_finite() else -1.0
	var path_length: float = path.curve.get_baked_length() if path != null and path.curve != null else 0.0
	var candidate_pair: Dictionary = _select_tower_first_candidate_pair(path, range_origin, nearest_progress, path_length, attack_range)
	var forward_progress: float = float(candidate_pair.get("forward_progress", -1.0))
	var other_progress: float = float(candidate_pair.get("other_progress", -1.0))
	var swift: EnemyProfileType = load(PROFILE_PATHS[&"bilirubin_swift_droplet"]) as EnemyProfileType
	var dense: EnemyProfileType = load(PROFILE_PATHS[&"bilirubin_dense_cluster"]) as EnemyProfileType
	var swift_enemy: Node2D = demo.call("_spawn_enemy", 0.0, swift, &"") as Node2D
	var dense_enemy: Node2D = demo.call("_spawn_enemy", 0.0, dense, &"") as Node2D
	var swift_record: Dictionary = demo.call("_find_enemy_record", swift_enemy) as Dictionary
	var dense_record: Dictionary = demo.call("_find_enemy_record", dense_enemy) as Dictionary
	_set_record_progress(swift_record, forward_progress)
	_set_record_progress(dense_record, other_progress)
	var swift_distance: float = range_origin.distance_to(swift_enemy.global_position) if range_origin.is_finite() and swift_enemy != null else INF
	var dense_distance: float = range_origin.distance_to(dense_enemy.global_position) if range_origin.is_finite() and dense_enemy != null else INF
	var swift_in_range: bool = tower != null and tower.has_method("is_target_in_range") and bool(tower.call("is_target_in_range", swift_enemy))
	var dense_in_range: bool = tower != null and tower.has_method("is_target_in_range") and bool(tower.call("is_target_in_range", dense_enemy))
	_tower_first_fixture = {
		"range_origin": _vector_json(range_origin),
		"attack_range": attack_range,
		"nearest_progress": nearest_progress,
		"candidate_pair": candidate_pair,
		"swift": {"distance": swift_distance, "eligible": swift_in_range, "path_progress": swift_record.get("progress", -1.0)},
		"dense": {"distance": dense_distance, "eligible": dense_in_range, "path_progress": dense_record.get("progress", -1.0)},
	}
	_assert_result(
		"Tower FIRST fixture has two eligible ordered candidates / 防御塔FIRST夹具包含两个合格且进度有序的候选",
		tower != null and attack_range > 0.0 and swift_distance <= attack_range and dense_distance <= attack_range and swift_in_range and dense_in_range and float(swift_record.get("progress", -1.0)) > float(dense_record.get("progress", -1.0)),
		"Independent Euclidean distances from the formal tower range origin are cross-checked with the runtime is_target_in_range contract and synchronized PathFollow progress.",
		"origin=%s range=%.2f swift(distance=%.2f eligible=%s progress=%.2f) dense(distance=%.2f eligible=%s progress=%.2f)" % [range_origin, attack_range, swift_distance, swift_in_range, float(swift_record.get("progress", -1.0)), dense_distance, dense_in_range, float(dense_record.get("progress", -1.0))],
		"This fixture proves only the controlled pair qualifies before FIRST selection, not every map position.",
		"Tower"
	)
	var signal_counts: Dictionary = {"projectile": 0, "vfx": 0}
	var tower_events: Array[Dictionary] = []
	if tower != null:
		tower.projectile_fired.connect(func(_projectile: Sprite2D, _target: Node2D, _direction: StringName) -> void:
			signal_counts["projectile"] = int(signal_counts["projectile"]) + 1
			tower_events.append({"kind": &"projectile_fired", "target_id": _target.get_instance_id() if _target != null else -1})
		)
		tower.hit_vfx_spawned.connect(func(_position_world: Vector2, _target: Node2D) -> void:
			signal_counts["vfx"] = int(signal_counts["vfx"]) + 1
			tower_events.append({"kind": &"body_first_contact", "target_id": _target.get_instance_id() if _target != null else -1, "hp_after": int(_target.call("get_hp")) if _target != null else -1, "armor_after": int(_target.call("get_current_armor")) if _target != null else -1})
		)
	var swift_hp_before: int = int(swift_enemy.call("get_hp"))
	var swift_armor_before: int = int(swift_enemy.call("get_current_armor"))
	var dense_hp_before: int = int(dense_enemy.call("get_hp"))
	demo.call("_process_antibody_node_attacks", 0.0)
	var projectile_visible: bool = tower != null and int(tower.call("get_active_projectile_count")) == 1
	await _capture(context, SCREENSHOTS[2])
	_advance_tower_visuals(tower, 1.0)
	var first_hit_ok: bool = int(swift_enemy.call("get_hp")) == swift_hp_before and int(swift_enemy.call("get_current_armor")) == 0 and int(dense_enemy.call("get_hp")) == dense_hp_before
	demo.call("_process_antibody_node_attacks", 0.8)
	_advance_tower_visuals(tower, 1.0)
	demo.call("_process_antibody_node_attacks", 0.8)
	_advance_tower_visuals(tower, 1.0)
	var swift_dead_after_third_contact: bool = bool(swift_enemy.call("is_dead")) and not bool(swift_record.get("active", true))
	var dense_only_legal_after_swift_death: bool = swift_dead_after_third_contact and bool(dense_record.get("active", false)) and not bool(dense_record.get("resolved", true)) and tower != null and bool(tower.call("is_target_in_range", dense_enemy))
	var event_count_before_dense_switch: int = tower_events.size()
	var dense_hp_before_switch: int = int(dense_enemy.call("get_hp"))
	var dense_armor_before_switch: int = int(dense_enemy.call("get_current_armor"))
	demo.call("_process_antibody_node_attacks", 0.8)
	var selected_after_swift_death: Node2D = tower.call("get_current_target") as Node2D if tower != null else null
	_advance_tower_visuals(tower, 1.0)
	var dense_projectiles_after_swift_death: int = 0
	var dense_contacts_after_swift_death: int = 0
	for event_index: int in range(event_count_before_dense_switch, tower_events.size()):
		var event: Dictionary = tower_events[event_index] as Dictionary
		if int(event.get("target_id", -1)) != dense_enemy.get_instance_id():
			continue
		if event.get("kind") == &"projectile_fired":
			dense_projectiles_after_swift_death += 1
		elif event.get("kind") == &"body_first_contact":
			dense_contacts_after_swift_death += 1
	_tower_first_fixture["after_swift_death"] = {
		"swift_dead_and_inactive": swift_dead_after_third_contact,
		"dense_only_legal": dense_only_legal_after_swift_death,
		"selected_target_id": selected_after_swift_death.get_instance_id() if selected_after_swift_death != null else -1,
		"dense_target_id": dense_enemy.get_instance_id(),
		"projectile_events": dense_projectiles_after_swift_death,
		"body_first_contacts": dense_contacts_after_swift_death,
		"dense_hp": {"before": dense_hp_before_switch, "after": int(dense_enemy.call("get_hp"))},
		"dense_armor": {"before": dense_armor_before_switch, "after": int(dense_enemy.call("get_current_armor"))},
	}
	_assert_result(
		"Tower FIRST selects dense and its next body contact consumes only dense armor / FIRST死亡后防御塔选择浓积团且下一次身体接触仅消耗护甲",
		dense_only_legal_after_swift_death and selected_after_swift_death == dense_enemy and dense_projectiles_after_swift_death == 1 and dense_contacts_after_swift_death == 1 and dense_armor_before_switch == 4 and int(dense_enemy.call("get_current_armor")) == 3 and dense_hp_before_switch == 12 and int(dense_enemy.call("get_hp")) == 12,
		"The controlled pair has synchronized PathFollow progress and runtime range eligibility; after the former FIRST target is inactive, the real tower target, projectile signal, body-first-contact signal, and dense armor/HP are sampled independently.",
		"swift_dead=%s dense_only_legal=%s selected=%d dense=%d projectiles=%d contacts=%d dense_armor=%d->%d dense_hp=%d->%d" % [swift_dead_after_third_contact, dense_only_legal_after_swift_death, selected_after_swift_death.get_instance_id() if selected_after_swift_death != null else -1, dense_enemy.get_instance_id(), dense_projectiles_after_swift_death, dense_contacts_after_swift_death, dense_armor_before_switch, int(dense_enemy.call("get_current_armor")), dense_hp_before_switch, int(dense_enemy.call("get_hp"))],
		"One controlled target pair does not prove every battlefield arrangement or final combat balance.",
		"Tower"
	)
	demo.call("_process_antibody_node_attacks", 0.8)
	_advance_tower_visuals(tower, 1.0)
	_assert_result(
		"Tower FIRST projectile and hit VFX consume forward-target armor before HP / 防御塔FIRST投射物与命中特效先消耗前方目标护甲",
		projectile_visible and first_hit_ok and bool(swift_enemy.call("is_dead")) and int(signal_counts.get("projectile")) >= 5 and int(signal_counts.get("vfx")) >= 5,
		"Two real enemies in range have independently assigned path progress; runtime projectile/VFX signals and the forward target's armor-first state are observed.",
		"swift_hp=%d armor=%d->%d dense_hp=%d->%d projectiles=%d vfx=%d" % [swift_hp_before, swift_armor_before, int(swift_enemy.call("get_current_armor")), dense_hp_before, int(dense_enemy.call("get_hp")), int(signal_counts.get("projectile")), int(signal_counts.get("vfx"))],
		"This does not prove final projectile feel or balance.",
		"Tower"
	)
	await _select_tower_with_real_input(context, TOWER_POINT)
	var upgrade_button: Button = demo.get("_tower_upgrade_button") as Button
	await _dispatch_click(context, upgrade_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "upgrade_lv2", false)
	var upgraded_profile: AntibodyEmissionNodeProfile = tower.get("runtime_profile") as AntibodyEmissionNodeProfile
	var upgraded_attack: AttackProfile = upgraded_profile.attack_profile if upgraded_profile != null else null
	_assert_result(
		"Real upgrade input changes only Lv2 cooldown and spends 50 / 真实升级输入仅改变Lv2冷却并扣50",
		int(demo.get("_energy")) == 14 and upgraded_profile != null and upgraded_profile.level == 2 and upgraded_attack != null and is_equal_approx(upgraded_attack.attack_interval_seconds, 0.8) and is_equal_approx(upgraded_profile.get_effective_attack_interval_seconds(), 0.6) and is_equal_approx(upgraded_attack.attack_range_px, 220.0) and upgraded_attack.damage == 1,
		"The selected real tower profile, energy, range, damage, and cooldown are sampled after the UI button event. Energy includes the observed +4 swift reward.",
		"energy=%d level=%d cooldown=%.1f range=%.1f damage=%d" % [int(demo.get("_energy")), upgraded_profile.level if upgraded_profile != null else -1, upgraded_profile.get_effective_attack_interval_seconds() if upgraded_profile != null else -1.0, upgraded_attack.attack_range_px if upgraded_attack != null else -1.0, upgraded_attack.damage if upgraded_attack != null else -1],
		"This does not prove final upgrade economy balance.",
		"Economy"
	)
	await _capture(context, SCREENSHOTS[3])
	var sell_button: Button = demo.get("_tower_sell_button") as Button
	await _dispatch_click(context, sell_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "sell_preparation", false)
	_assert_result(
		"Preparation sale refunds 100 percent of total investment / 准备期出售返还总投入100%",
		(demo.get("_managed_towers") as Array).is_empty() and int(demo.get("_energy")) == 104,
		"The real sell button removes the selected tower and Energy changes by the tower's 90 total investment; prior +4 reward remains visible.",
		"energy=%d towers=%d" % [int(demo.get("_energy")), (demo.get("_managed_towers") as Array).size()],
		"The +4 combat reward makes this scenario end at 104 rather than the clean-build 100 baseline.",
		"Economy"
	)
	_assert_camera_fixed(demo, camera_before, "tower input/combat/economy / 防御塔输入战斗经济")
	await _destroy_context(context)

	var refund_context: Dictionary = await _create_context(SIZE_1536, "WAVE SALE / 波次中出售", ["70% floor refund / 70%向下取整退款"])
	var refund_demo: Ch01DemoScene = refund_context.get("demo") as Ch01DemoScene
	var refund_placed: bool = await _place_tower_with_real_input(refund_context, TOWER_POINT)
	await _select_tower_with_real_input(refund_context, TOWER_POINT)
	await _dispatch_click(refund_context, (refund_demo.get("_tower_upgrade_button") as Button).get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "upgrade_before_wave_sale", false)
	await _dispatch_click(refund_context, (refund_demo.get("_wave_button") as Button).get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "start_wave_for_sale", false)
	await _dispatch_click(refund_context, (refund_demo.get("_tower_sell_button") as Button).get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "sell_during_wave", false)
	_assert_result(
		"Wave sale refunds floor(90 x 70%) through real buttons / 波次中真实按钮出售返还floor(90x70%)",
		refund_placed and (refund_demo.get("_managed_towers") as Array).is_empty() and int(refund_demo.get("_energy")) == 73 and int(refund_demo.get("_current_wave_index")) == 0,
		"Build, upgrade, Start Wave, and sell all use UI events; energy is compared with an independent floor calculation.",
		"energy=%d expected=73 wave=%d" % [int(refund_demo.get("_energy")), int(refund_demo.get("_current_wave_index"))],
		"This does not prove long-term economy balance.",
		"Economy"
	)
	await _destroy_context(refund_context)
	_scenario_pass["tower"] = _failure_count() == scenario_failures


func _validate_hero_integration_lifecycle() -> void:
	var scenario_failures: int = _failure_count()
	var context: Dictionary = await _create_context(SIZE_1536, "HERO ENGAGEMENT / 英雄交战", ["Real Hero Card input / 真实英雄卡输入", "One bound, others moving / 一名绑定其余移动"])
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var camera_before: Dictionary = _camera_signature(demo)
	var tower_placed: bool = await _place_tower_with_real_input(context, TOWER_POINT)
	var controller: HeroControllerType = demo.get("_hero_card_controller") as HeroControllerType
	var hud: HeroHUDType = demo.get("_hero_card_hud_input") as HeroHUDType
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var hero_progress: float = 1720.0
	var hero_anchor: Vector2 = path.curve.sample_baked(hero_progress)
	var swift: EnemyProfileType = load(PROFILE_PATHS[&"bilirubin_swift_droplet"]) as EnemyProfileType
	var dense: EnemyProfileType = load(PROFILE_PATHS[&"bilirubin_dense_cluster"]) as EnemyProfileType
	var slime: EnemyProfileType = load(PROFILE_PATHS[&"bilirubin_slime"]) as EnemyProfileType
	var near_enemy: Node2D = demo.call("_spawn_enemy", 0.0, swift, &"") as Node2D
	var next_enemy: Node2D = demo.call("_spawn_enemy", 0.0, dense, &"") as Node2D
	var moving_enemy: Node2D = demo.call("_spawn_enemy", 0.0, slime, &"") as Node2D
	var near_record: Dictionary = demo.call("_find_enemy_record", near_enemy) as Dictionary
	var next_record: Dictionary = demo.call("_find_enemy_record", next_enemy) as Dictionary
	var moving_record: Dictionary = demo.call("_find_enemy_record", moving_enemy) as Dictionary
	_set_record_progress(near_record, hero_progress + 18.0)
	# Keep the second candidate inside the 72 px interception radius after its
	# independently observed 0.5 second movement sample.
	_set_record_progress(next_record, hero_progress + 19.0)
	_set_record_progress(moving_record, hero_progress + 130.0)
	var energy_before: int = int(demo.get("_energy"))
	var deployed: bool = await _deploy_hero_with_real_input(context, hero_anchor, "initial_hero_deploy")
	controller.tick(0.0)
	var bound: Node2D = controller.get_engaged_enemy()
	var near_adapter: HeroCardEnemyAdapter = controller.get_enemy_adapter(near_enemy)
	var next_adapter: HeroCardEnemyAdapter = controller.get_enemy_adapter(next_enemy)
	var moving_adapter: HeroCardEnemyAdapter = controller.get_enemy_adapter(moving_enemy)
	_assert_result(
		"Real Hero Card input deploys free and binds the nearest legal enemy / 真实英雄卡输入免费部署并绑定最近合法敌人",
		tower_placed and deployed and int(demo.get("_energy")) == energy_before and bound == near_enemy and near_adapter != null and near_adapter.is_movement_paused(),
		"The HUD button and world click are real input events; Manager state, energy, bound identity, and adapter pause are cross-checked.",
		"state=%s energy=%d bound=%s" % [controller.get_manager_state_name(), int(demo.get("_energy")), bound],
		"This does not prove final player-facing engagement feel.",
		"Hero"
	)
	var held_before: float = near_adapter.get_path_progress()
	var next_before: float = next_adapter.get_path_progress()
	var moving_before: float = moving_adapter.get_path_progress()
	var next_hp_before: int = int(next_enemy.call("get_hp"))
	var moving_hp_before: int = int(moving_enemy.call("get_hp"))
	demo.call("_update_enemy_movement", 0.5)
	var movement_ok: bool = is_equal_approx(near_adapter.get_path_progress(), held_before) and absf(next_adapter.get_path_progress() - next_before - dense.get_effective_move_speed_px_s() * 0.5) <= 0.01 and absf(moving_adapter.get_path_progress() - moving_before - slime.get_effective_move_speed_px_s() * 0.5) <= 0.01
	_assert_result(
		"Only the bound enemy pauses while two others keep moving / 仅绑定敌人暂停且另外两名继续移动",
		movement_ok,
		"Three real PathFollow progress values are sampled before/after 0.5 seconds with independent profile-speed expectations.",
		"held=%.2f->%.2f next=%.2f->%.2f moving=%.2f->%.2f" % [held_before, near_adapter.get_path_progress(), next_before, next_adapter.get_path_progress(), moving_before, moving_adapter.get_path_progress()],
		"A controlled half-second sample does not prove all crowd configurations.",
		"Hero"
	)
	var binder: HeroCardShooterVisualBinder = controller.get_visual_binder()
	var impact_count: Array[int] = [0]
	var impacted_target_ids: Array[int] = []
	var impacted_target_hps: Array[int] = []
	if binder != null:
		binder.visual_projectile_impacted.connect(func(target: Node2D, _position_world: Vector2, _damage: int) -> void:
			impact_count[0] += 1
			impacted_target_ids.append(target.get_instance_id() if target != null and is_instance_valid(target) else 0)
			impacted_target_hps.append(int(target.call("get_hp")) if target != null and is_instance_valid(target) and target.has_method("get_hp") else -1)
		)
	var near_hp_before: int = int(near_enemy.call("get_hp"))
	var near_armor_before: int = int(near_enemy.call("get_current_armor"))
	controller.tick(0.8)
	var first_impact_wait_frames: int = 0
	while impact_count[0] < 1 and first_impact_wait_frames < 180:
		await _wait_frames(1)
		controller.tick(get_process_delta_time())
		first_impact_wait_frames += 1
	controller.tick(0.0)
	_assert_result(
		"First projectile body impact consumes bound swift-droplet armor once and retains binding / 首次弹体身体命中只消耗绑定疾滴护甲并保持绑定",
		impact_count[0] == 1 and impacted_target_ids.size() == 1 and impacted_target_ids[0] == near_enemy.get_instance_id() and impacted_target_hps[0] == near_hp_before and int(near_enemy.call("get_current_armor")) == 0 and not bool(near_enemy.call("is_dead")) and controller.get_engaged_enemy() == near_enemy and int(next_enemy.call("get_hp")) == next_hp_before and int(moving_enemy.call("get_hp")) == moving_hp_before,
		"The real Binder body-impact signal is paired with target armor, HP, death state, bound identity, and both unbound target HP values after the first physical projectile contact.",
		"impacts=%d target_ids=%s target_hps=%s near_hp=%d->%d near_armor=%d->%d near_dead=%s bound=%s waited_frames=%d next_hp=%d moving_hp=%d" % [impact_count[0], impacted_target_ids, impacted_target_hps, near_hp_before, int(near_enemy.call("get_hp")), near_armor_before, int(near_enemy.call("get_current_armor")), near_enemy.call("is_dead"), controller.get_engaged_enemy(), first_impact_wait_frames, next_enemy.call("get_hp"), moving_enemy.call("get_hp")],
		"This does not prove final Hero damage balance.",
		"Hero"
	)
	var second_impact_wait_frames: int = 0
	while impact_count[0] < 2 and second_impact_wait_frames < 240:
		await _wait_frames(1)
		controller.tick(get_process_delta_time())
		second_impact_wait_frames += 1
	controller.tick(0.0)
	var switched: Node2D = controller.get_engaged_enemy()
	_assert_result(
		"Second projectile body impact damages the bound swift droplet after armor exhaustion / 第二次弹体身体命中在护甲耗尽后伤害绑定疾滴",
		impact_count[0] == 2 and impacted_target_ids.size() == 2 and impacted_target_ids[1] == near_enemy.get_instance_id() and impacted_target_hps[1] == near_hp_before - HERO_PROFILE.attack_profile.damage and not bool(near_enemy.call("is_dead")) and controller.get_engaged_enemy() == near_enemy and int(next_enemy.call("get_hp")) == next_hp_before and int(moving_enemy.call("get_hp")) == moving_hp_before,
		"A second real projectile body-impact event is observed after live cooldown progression; the target remains bound after its first HP loss.",
		"impacts=%d target_ids=%s target_hps=%s near_dead=%s bound=%s waited_frames=%d next_hp=%d moving_hp=%d" % [impact_count[0], impacted_target_ids, impacted_target_hps, near_enemy.call("is_dead"), controller.get_engaged_enemy(), second_impact_wait_frames, next_enemy.call("get_hp"), moving_enemy.call("get_hp")],
		"This does not prove final Hero damage balance.",
		"Hero"
	)
	var third_impact_wait_frames: int = 0
	while impact_count[0] < 3 and third_impact_wait_frames < 240:
		await _wait_frames(1)
		controller.tick(get_process_delta_time())
		third_impact_wait_frames += 1
	controller.tick(0.0)
	switched = controller.get_engaged_enemy()
	_assert_result(
		"Third projectile body impact kills the armored swift droplet and switches once / 第三次弹体身体命中击杀带护甲疾滴并完成一次切换",
		impact_count[0] == 3 and impacted_target_ids.size() == 3 and impacted_target_ids[2] == near_enemy.get_instance_id() and impacted_target_hps[2] == 0 and bool(near_enemy.call("is_dead")) and int(next_enemy.call("get_hp")) == next_hp_before and int(moving_enemy.call("get_hp")) == moving_hp_before and switched == next_enemy,
		"A third real body-impact is observed after the armor-first capacity is exhausted; death, release, nearest legal replacement, and unbound HP are cross-checked.",
		"impacts=%d target_ids=%s target_hps=%s near_dead=%s switched=%s waited_frames=%d next_hp=%d moving_hp=%d" % [impact_count[0], impacted_target_ids, impacted_target_hps, near_enemy.call("is_dead"), switched, third_impact_wait_frames, next_enemy.call("get_hp"), moving_enemy.call("get_hp")],
		"This does not prove final Hero damage balance.",
		"Hero"
	)
	await _capture(context, SCREENSHOTS[2])
	var viewport: SubViewport = context.get("viewport") as SubViewport
	viewport.size = SIZE_960
	demo.call("_refresh_camera_for_viewport")
	(context.get("overlay") as EvidenceOverlay).configure(SIZE_960, "ACTIVE BATTLE / 战斗中", ["Tower + Hero + 3 enemy profiles / 防御塔+英雄+三类敌人", "Fixed world framing / 固定世界构图"])
	await _capture(context, SCREENSHOTS[6])
	var hero: HeroCardGrayboxActor = controller.get_manager().get_hero()
	var engaged_before_death: Node2D = controller.get_engaged_enemy()
	hero.take_damage(HERO_PROFILE.hero_max_hp)
	await _wait_frames(3)
	var released_adapter: HeroCardEnemyAdapter = controller.get_enemy_adapter(engaged_before_death)
	_assert_result(
		"Hero death unbinds enemy and enters 10-second cooldown / 英雄死亡解绑敌人并进入10秒冷却",
		controller.get_manager_state_name() == &"cooldown" and is_equal_approx(controller.get_cooldown_remaining(), 10.0) and controller.get_engaged_enemy() == null and (released_adapter == null or not released_adapter.is_movement_paused()),
		"Real Hero HP reaches zero; Manager state, remaining cooldown, binding, and adapter pause are sampled.",
		"state=%s cooldown=%.3f engaged=%s" % [controller.get_manager_state_name(), controller.get_cooldown_remaining(), controller.get_engaged_enemy()],
		"This does not validate final cooldown HUD art.",
		"Hero"
	)
	controller.tick(9.99)
	var still_cooling: bool = controller.get_manager_state_name() == &"cooldown" and controller.get_cooldown_remaining() > 0.0
	controller.tick(0.011)
	var ready_after: bool = controller.get_manager_state_name() == &"ready" and is_zero_approx(controller.get_cooldown_remaining())
	# This real R4 centerline point stays clear of the compact 960 px HUD panel.
	var redeploy_anchor: Vector2 = Vector2(850.0, 610.0)
	var energy_before_redeploy: int = int(demo.get("_energy"))
	var redeployed: bool = await _deploy_hero_with_real_input(context, redeploy_anchor, "hero_redeploy")
	_assert_result(
		"9.99/10.00 cooldown boundary and free redeploy remain intact / 9.99与10.00秒边界及免费重部署保持",
		still_cooling and ready_after and redeployed and int(demo.get("_energy")) == energy_before_redeploy and controller.get_manager().get_active_hero_count() == 1,
		"Manager time is advanced at the locked boundary, followed by a second real HUD/world input deployment.",
		"still_cooling=%s ready=%s redeployed=%s energy=%d active=%d" % [still_cooling, ready_after, redeployed, int(demo.get("_energy")), controller.get_manager().get_active_hero_count()],
		"Controlled time advancement is not a ten-second human wait test.",
		"Hero"
	)
	_assert_camera_fixed(demo, {"position": CANVAS_CENTER, "zoom": Vector2(0.5, 0.5)}, "960 hero combat/death/redeploy / 960英雄战斗死亡重部署")
	await _destroy_context(context)
	_scenario_pass["hero"] = _failure_count() == scenario_failures


func _validate_full_victory() -> void:
	var scenario_failures: int = _failure_count()
	var context: Dictionary = await _create_context(SIZE_1536, "WAVE 5 VICTORY / 第5波胜利", ["Controlled full resolution probe / 受控完整结算探针", "78 deaths, profile rewards / 78次死亡与配置奖励"])
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var camera_before: Dictionary = _camera_signature(demo)
	var all_orders_match: bool = true
	var all_waited_for_resolution: bool = true
	for wave_index: int in range(5):
		await _dispatch_click(context, (demo.get("_wave_button") as Button).get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "start_wave_%d" % (wave_index + 1), false)
		demo.call("_process_wave_spawning", 100.0)
		var records: Array = (demo.get("_enemy_records") as Array).duplicate()
		all_orders_match = all_orders_match and _record_ids(records) == _schedule_ids(_build_expected_schedule(wave_index))
		var generator: WaveSequenceGeneratorType = demo.get("_wave_generator") as WaveSequenceGeneratorType
		all_waited_for_resolution = all_waited_for_resolution and generator != null and generator.has_emitted_all() and not generator.is_complete() and bool(demo.get("_wave_in_progress"))
		for record_variant: Variant in records:
			var record: Dictionary = record_variant as Dictionary
			var enemy: Node2D = record.get("enemy") as Node2D
			var profile: EnemyProfileType = record.get("profile") as EnemyProfileType
			enemy.call("take_damage", profile.get_effective_max_health() + profile.get_effective_armor_max())
		# Let the formal death signal and its 0.9 second cleanup timer own
		# resolution; bypassing it here would create a second cleanup source.
		await get_tree().create_timer(1.0).timeout
	_assert_result(
		"Controlled formal Demo resolves all five configured waves in order / 受控正式Demo按顺序结算全部五波",
		all_orders_match and all_waited_for_resolution and int(demo.get("_current_wave_index")) == 4,
		"Each wave is started through the real Start Wave button; generation is accelerated as an explicit probe, then every real actor dies through its damage contract.",
		"orders=%s waited=%s final_wave=%d" % [all_orders_match, all_waited_for_resolution, int(demo.get("_current_wave_index")) + 1],
		"This does not prove normal-speed human pacing or winnability with normal economy.",
		"Victory"
	)
	var victory_label: Label = demo.get("_victory_label") as Label
	var wave_label: Label = demo.get("_wave_label") as Label
	_assert_result(
		"Wave 5 completion reaches Victory with 430 profile reward / 第5波完成以430配置奖励到达胜利",
		bool(demo.get("_is_victorious")) and not bool(demo.get("_is_failed")) and int(demo.get("_base_hp")) == 10 and int(demo.get("_energy")) == 530 and victory_label.visible and wave_label.text.contains("Wave 5/5"),
		"Victory flag, Defeat flag, Base HP, Energy, and visible result/HUD labels are independently cross-checked.",
		"victory=%s defeat=%s hp=%d energy=%d wave_text=%s" % [demo.get("_is_victorious"), demo.get("_is_failed"), demo.get("_base_hp"), demo.get("_energy"), wave_label.text],
		"It proves controlled closure, not final balance or settlement presentation.",
		"Victory"
	)
	await _capture(context, SCREENSHOTS[4])
	_assert_camera_fixed(demo, camera_before, "five-wave Victory / 五波胜利")
	await _destroy_context(context)
	_scenario_pass["victory"] = _failure_count() == scenario_failures


func _validate_defeat_paths() -> void:
	var scenario_failures: int = _failure_count()
	var context: Dictionary = await _create_context(SIZE_1536, "NO-DEFENSE DEFEAT / 无防守失败", ["Real PathFollow leaks / 真实PathFollow漏怪", "Battle Failed / 战斗失败"])
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var camera_before: Dictionary = _camera_signature(demo)
	await _dispatch_click(context, (demo.get("_wave_button") as Button).get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "start_no_defense_wave_1", false)
	demo.call("_process_wave_spawning", 100.0)
	_leak_records_through_path(demo, (demo.get("_enemy_records") as Array).duplicate(), 8)
	var wave1_hp: int = int(demo.get("_base_hp"))
	await _dispatch_click(context, (demo.get("_wave_button") as Button).get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "start_no_defense_wave_2", false)
	demo.call("_process_wave_spawning", 100.0)
	_leak_records_through_path(demo, (demo.get("_enemy_records") as Array).duplicate(), 5)
	var failure_label: Label = demo.get("_failure_label") as Label
	var wave_button: Button = demo.get("_wave_button") as Button
	_assert_result(
		"No-defense PathFollow leaks produce real Defeat / 无防守PathFollow漏怪产生真实失败",
		wave1_hp == 5 and int(demo.get("_base_hp")) == 0 and bool(demo.get("_is_failed")) and not bool(demo.get("_is_victorious")),
		"Wave 1 and Wave 2 use the real Start Wave button; PathFollow nodes are moved to the goal and the formal armor-first leak chain applies profile base damage.",
		"wave1_hp=%d final_hp=%d final_armor=%d failed=%s victory=%s" % [wave1_hp, int(demo.get("_base_hp")), demo.get_base_current_armor(), demo.get("_is_failed"), demo.get("_is_victorious")],
		"Accelerated path placement is probe evidence, not natural travel duration.",
		"Defeat"
	)
	_assert_result(
		"Defeat HUD shows DEFEAT and Battle Failed / 失败HUD显示DEFEAT与Battle Failed",
		failure_label != null and failure_label.visible and failure_label.text == "DEFEAT" and wave_button.text == "Battle Failed",
		"Visible labels are cross-checked with Base HP zero and the formal failed flag.",
		"failure=%s wave_button=%s" % [failure_label.text if failure_label != null else "missing", wave_button.text],
		"This does not prove final settlement UI art.",
		"Defeat"
	)
	await _capture(context, SCREENSHOTS[5])
	_assert_camera_fixed(demo, camera_before, "no-defense Defeat / 无防守失败")
	await _destroy_context(context)

	var priority_context: Dictionary = await _create_context(SIZE_1536, "DEFEAT PRIORITY / 失败优先", ["Final wave last leak / 末波最后一敌漏怪", "Probe evidence / 探针证据"])
	var priority_demo: Ch01DemoScene = priority_context.get("demo") as Ch01DemoScene
	priority_demo.set("_current_wave_index", 3)
	priority_demo.set("_base_hp", 1)
	priority_demo.set("_base_current_armor", 0)
	priority_demo.call("_refresh_gameplay_hud")
	await _dispatch_click(priority_context, (priority_demo.get("_wave_button") as Button).get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "start_priority_wave_5", false)
	priority_demo.call("_process_wave_spawning", 100.0)
	var records: Array = (priority_demo.get("_enemy_records") as Array).duplicate()
	for index: int in range(records.size() - 1):
		var record: Dictionary = records[index] as Dictionary
		var enemy: Node2D = record.get("enemy") as Node2D
		var profile: EnemyProfileType = record.get("profile") as EnemyProfileType
		enemy.call("take_damage", profile.get_effective_max_health() + profile.get_effective_armor_max())
	_leak_records_through_path(priority_demo, [records[-1]], 1)
	priority_demo.call("_check_wave_completion")
	_assert_result(
		"Base HP zero wins priority over final-wave Victory / 主城HP归零优先于末波Victory",
		bool(priority_demo.get("_is_failed")) and not bool(priority_demo.get("_is_victorious")) and int(priority_demo.get("_base_hp")) == 0,
		"Twenty-four real deaths and one real final PathFollow leak resolve Wave 5 while Base HP starts at one.",
		"failed=%s victory=%s hp=%d" % [priority_demo.get("_is_failed"), priority_demo.get("_is_victorious"), priority_demo.get("_base_hp")],
		"This is an explicit edge-case probe, not a normal player run.",
		"Defeat"
	)
	await _destroy_context(priority_context)
	_scenario_pass["defeat"] = _failure_count() == scenario_failures


func _create_context(size: Vector2i, title: String, details: PackedStringArray) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "Batch3BViewport"
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = true
	viewport.world_2d = World2D.new()
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		viewport.queue_free()
		return {}
	viewport.add_child(demo)
	var overlay: EvidenceOverlay = EvidenceOverlay.new()
	viewport.add_child(overlay)
	overlay.configure(size, title, details)
	if not await _wait_for_public_loading_completion(demo):
		viewport.queue_free()
		await _wait_frames(3)
		return {}
	demo.set_process(false)
	demo.call("_refresh_camera_for_viewport")
	demo.call("_refresh_result_label_layout")
	await _wait_frames(3)
	return {"viewport": viewport, "demo": demo, "overlay": overlay, "last_pointer": Vector2.ZERO}


func _wait_for_public_loading_completion(demo: Ch01DemoScene) -> bool:
	for _frame: int in range(MAX_PUBLIC_INITIALIZATION_FRAMES):
		if demo == null or not is_instance_valid(demo):
			return false
		var snapshot: Dictionary = demo.get_test_presentation_snapshot()
		var loading_progress: int = int(snapshot.get("loading_progress", -1.0))
		var loading_visible: bool = bool(snapshot.get("loading_visible", true))
		if loading_progress == 6 and not loading_visible:
			return true
		await get_tree().process_frame
	return false


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	await _wait_frames(3)


func _place_tower_with_real_input(context: Dictionary, world_position: Vector2) -> bool:
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var build_button: Button = demo.get("_build_button") as Button
	await _dispatch_click(context, build_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "select_antibody_node", false)
	var screen_position: Vector2 = _world_to_screen(demo, world_position)
	await _dispatch_motion(context, screen_position, "tower_preview")
	demo.call("_update_placement_preview")
	await _dispatch_click(context, screen_position, MOUSE_BUTTON_LEFT, "confirm_antibody_node", true)
	return (demo.get("_managed_towers") as Array).size() == 1


func _select_tower_with_real_input(context: Dictionary, world_position: Vector2) -> void:
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	await _dispatch_click(context, _world_to_screen(demo, world_position), MOUSE_BUTTON_LEFT, "select_placed_tower", true)


func _deploy_hero_with_real_input(context: Dictionary, world_position: Vector2, label: String) -> bool:
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var hud: HeroHUDType = demo.get("_hero_card_hud_input") as HeroHUDType
	await _dispatch_click(context, hud.get_card_button().get_global_rect().get_center(), MOUSE_BUTTON_LEFT, "%s_card" % label, false)
	var screen_position: Vector2 = _world_to_screen(demo, world_position)
	await _dispatch_motion(context, screen_position, "%s_preview" % label)
	await _dispatch_click(context, screen_position, MOUSE_BUTTON_LEFT, "%s_confirm" % label, true)
	return (demo.get("_hero_card_controller") as HeroControllerType).get_manager_state_name() == &"deployed"


func _dispatch_motion(context: Dictionary, screen_position: Vector2, label: String) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var previous: Vector2 = context.get("last_pointer", screen_position) as Vector2
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = screen_position
	event.global_position = screen_position
	event.relative = screen_position - previous
	viewport.push_input(event, true)
	context["last_pointer"] = screen_position
	_events.append({"type": "InputEventMouseMotion", "label": label, "screen": _vector_json(screen_position), "world": _vector_json(_screen_to_world(demo, screen_position))})
	await _wait_frames(2)


func _dispatch_click(context: Dictionary, screen_position: Vector2, button: MouseButton, label: String, world_target: bool) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	await _dispatch_motion(context, screen_position, "%s_motion" % label)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = screen_position
		event.global_position = screen_position
		event.button_index = button
		event.pressed = pressed
		event.button_mask = (1 << (int(button) - 1)) as MouseButtonMask if pressed else 0 as MouseButtonMask
		viewport.push_input(event, true)
		_events.append({"type": "InputEventMouseButton", "label": label, "pressed": pressed, "button": int(button), "screen": _vector_json(screen_position), "world": _vector_json(_screen_to_world(demo, screen_position)) if world_target else null})
		await _wait_frames(2)


func _build_expected_schedule(wave_index: int) -> Array[Dictionary]:
	var schedule: Array[Dictionary] = []
	var previous_last: float = 0.0
	var spawn_index: int = 0
	var groups: Array = EXPECTED_GROUPS[wave_index] as Array
	for group_index: int in range(groups.size()):
		var group: Dictionary = groups[group_index] as Dictionary
		var first_time: float = 0.0 if group_index == 0 else previous_last + float(group.get("delay"))
		for group_spawn_index: int in range(int(group.get("count"))):
			var timestamp: float = first_time + float(group_spawn_index) * float(group.get("interval"))
			schedule.append({"enemy_id": group.get("id"), "timestamp": timestamp, "group_index": group_index, "spawn_index": spawn_index})
			spawn_index += 1
		previous_last = first_time + float(int(group.get("count")) - 1) * float(group.get("interval"))
	return schedule


func _resource_groups_match(definition: Resource, expected_groups: Array) -> bool:
	if definition == null or int(definition.get("wave_number")) < 1:
		return false
	var groups: Array = definition.get("spawn_groups") as Array
	if groups.size() != expected_groups.size():
		return false
	for index: int in range(groups.size()):
		var actual: Resource = groups[index] as Resource
		var expected: Dictionary = expected_groups[index] as Dictionary
		var profile: EnemyProfileType = actual.get("enemy_profile") as EnemyProfileType
		if profile == null or profile.enemy_id != expected.get("id") or int(actual.get("count")) != int(expected.get("count")) or not is_equal_approx(float(actual.get("spawn_interval_s")), float(expected.get("interval"))) or not is_equal_approx(float(actual.get("group_delay_s")), float(expected.get("delay"))):
			return false
	return true


func _schedule_ids(schedule: Array[Dictionary]) -> Array[StringName]:
	var ids: Array[StringName] = []
	for event: Dictionary in schedule:
		ids.append(event.get("enemy_id") as StringName)
	return ids


func _record_ids(records: Array) -> Array[StringName]:
	var ids: Array[StringName] = []
	for record_variant: Variant in records:
		var profile: EnemyProfileType = (record_variant as Dictionary).get("profile") as EnemyProfileType
		ids.append(profile.enemy_id if profile != null else &"missing")
	return ids


func _records_by_profile_id(records: Array) -> Dictionary:
	var result: Dictionary = {}
	for record_variant: Variant in records:
		var record: Dictionary = record_variant as Dictionary
		var profile: EnemyProfileType = record.get("profile") as EnemyProfileType
		if profile == null:
			continue
		if not result.has(profile.enemy_id):
			result[profile.enemy_id] = []
		(result[profile.enemy_id] as Array).append(record)
	return result


func _arrange_three_type_evidence(by_id: Dictionary) -> void:
	var offsets: Dictionary = {&"bilirubin_slime": 1050.0, &"bilirubin_swift_droplet": 1420.0, &"bilirubin_dense_cluster": 1800.0}
	for enemy_id_variant: Variant in offsets.keys():
		var enemy_id: StringName = enemy_id_variant as StringName
		var record: Dictionary = (by_id[enemy_id] as Array)[0] as Dictionary
		_set_record_progress(record, float(offsets[enemy_id]))


func _set_record_progress(record: Dictionary, progress: float) -> void:
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	if follow != null:
		follow.progress = progress
		record["progress"] = follow.progress


func _select_tower_first_candidate_pair(path: Path2D, range_origin: Vector2, nearest_progress: float, path_length: float, attack_range: float) -> Dictionary:
	if path == null or path.curve == null or not range_origin.is_finite() or nearest_progress < 0.0 or path_length <= 0.0 or attack_range <= 0.0:
		return {}
	var candidate_offsets: Array[float] = [25.0, 45.0, 70.0]
	for offset: float in candidate_offsets:
		var forward_progress: float = clampf(nearest_progress + offset, 0.0, path_length)
		var other_progress: float = clampf(nearest_progress - offset, 0.0, path_length)
		if forward_progress <= other_progress:
			continue
		var forward_distance: float = range_origin.distance_to(path.curve.sample_baked(forward_progress))
		var other_distance: float = range_origin.distance_to(path.curve.sample_baked(other_progress))
		if forward_distance <= attack_range and other_distance <= attack_range:
			return {
				"offset_px": offset,
				"forward_progress": forward_progress,
				"other_progress": other_progress,
				"forward_distance": forward_distance,
				"other_distance": other_distance,
			}
	return {}


func _advance_tower_visuals(tower: Node2D, delta: float) -> void:
	if tower != null and is_instance_valid(tower) and tower.has_method("advance_visuals"):
		tower.call("advance_visuals", delta)


func _leak_records_through_path(demo: Ch01DemoScene, records: Array, count: int) -> void:
	for index: int in range(mini(count, records.size())):
		var record: Dictionary = records[index] as Dictionary
		var follow: PathFollow2D = record.get("follow") as PathFollow2D
		if follow == null or not is_instance_valid(follow):
			continue
		var path: Path2D = follow.get_parent() as Path2D
		follow.progress = path.curve.get_baked_length() - 0.01
		record["progress"] = follow.progress
	demo.call("_update_enemy_movement", 0.01)


func _camera_signature(demo: Ch01DemoScene) -> Dictionary:
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	return {"position": camera.position if camera != null else Vector2.INF, "zoom": camera.zoom if camera != null else Vector2.ZERO}


func _assert_camera_fixed(demo: Ch01DemoScene, before: Dictionary, stage: String) -> void:
	var after: Dictionary = _camera_signature(demo)
	var fixed: bool = before == after and before.get("position") == CANVAS_CENTER
	_camera_all_fixed = _camera_all_fixed and fixed
	_assert_result(
		"Fixed camera remains unchanged during %s / %s期间固定相机不变" % [stage, stage],
		fixed,
		"The actual Camera2D position and zoom are sampled before and after the scenario.",
		"before=%s after=%s" % [before, after],
		"This does not evaluate final camera composition aesthetics.",
		"Camera"
	)


func _capture(context: Dictionary, filename: String) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var display_name: String = DisplayServer.get_name()
	var adapter_name: String = RenderingServer.get_video_adapter_name()
	var valid_renderer: bool = not OS.has_feature("headless") and display_name.to_lower() != "headless" and not adapter_name.to_lower().contains("dummy")
	if viewport == null or demo == null or not valid_renderer:
		_assert_result("Real viewport capture %s / 真实视口截图%s" % [filename, filename], false, "A non-dummy renderer is required.", "display=%s adapter=%s" % [display_name, adapter_name], "No visual evidence was produced.", "Evidence")
		return
	demo.call("_refresh_camera_for_viewport")
	demo.call("_refresh_result_label_layout")
	await _wait_frames(8)
	var texture: ViewportTexture = viewport.get_texture()
	var image: Image = texture.get_image() if texture != null else null
	var path: String = _output_dir.path_join(filename)
	var save_error: Error = image.save_png(path) if image != null and not image.is_empty() else ERR_CANT_CREATE
	var saved: Image = Image.load_from_file(path) if save_error == OK else null
	var valid: bool = saved != null and not saved.is_empty() and saved.get_size() == viewport.size
	if valid:
		_screenshots[filename] = {"path": path, "size": [viewport.size.x, viewport.size.y], "sha256": FileAccess.get_sha256(path), "real_viewport": true}
	_assert_result(
		"Real viewport capture %s / 真实视口截图%s" % [filename, filename],
		valid,
		"The current SubViewport texture is read from a non-dummy Compatibility renderer and saved directly.",
		"path=%s size=%s save=%s" % [path, viewport.size, error_string(save_error)],
		"A screenshot proves only its captured moment, not temporal behavior by itself.",
		"Evidence"
	)


func _assert_result(name: String, passed: bool, basis: String, evidence: String, not_proven: String, category: String) -> void:
	var item: Dictionary = {"target": name, "passed": passed, "independent_basis": basis, "evidence": evidence, "not_proven": not_proven, "category": category}
	_results.append(item)
	_log_lines.append("%s | %s | %s" % ["PASS" if passed else "FAIL", name, evidence])
	print("%s [%s] %s | %s" % ["PASS" if passed else "FAIL", category, name, evidence])


func _validate_screenshot_bundle() -> bool:
	if _screenshots.size() != SCREENSHOTS.size():
		return false
	for filename: String in SCREENSHOTS:
		if not _screenshots.has(filename):
			return false
		var item: Dictionary = _screenshots[filename] as Dictionary
		var path: String = String(item.get("path", ""))
		var image: Image = Image.load_from_file(path)
		if image == null or image.is_empty() or FileAccess.get_sha256(path) != item.get("sha256"):
			return false
	return true


func _all_required_scenarios_pass() -> bool:
	for scenario: String in REQUIRED_SCENARIOS:
		if not bool(_scenario_pass.get(scenario, false)):
			return false
	return true


func _write_reports() -> bool:
	var payload: Dictionary = {
		"task": TASK_ID,
		"head": _read_git_head(),
		"metrics": _metrics,
		"implementation_hashes_before": _hashes_before,
		"implementation_hashes_after": _hashes_after,
		"results": _results,
		"input_events": _events,
		"screenshots": _screenshots,
		"scope": {
			"proved": "Independent formal Demo integration behavior under real input plus explicitly labeled controlled probes.",
			"not_proved": ["5-7 minute human pacing", "normal-economy winnability", "final balance", "final enemy art", "final audio/VFX", "final settlement experience"],
		},
	}
	var json_ok: bool = _write_text(_output_dir.path_join("validation_results.json"), JSON.stringify(payload, "  "))
	var log_ok: bool = _write_text(_output_dir.path_join("validation.log"), "\n".join(_log_lines) + "\n")
	var review: String = "# Ch01 Enemy Wave Demo Integration 03B\n\n"
	review += "- Status: independent integration validation / 独立整合验证。\n"
	review += "- Godot: %s; display: %s; renderer: %s.\n" % [_metrics.get("godot_version"), _metrics.get("display_server"), _metrics.get("renderer")]
	review += "- Assertions: %d pass / %d fail.\n" % [_passed_count(), _failure_count()]
	review += "- Real input events: %d. Controlled wave/edge acceleration is explicitly probe evidence.\n" % _events.size()
	review += "- PASS does not promote test visuals, prove final balance, or replace a 5-7 minute human playtest.\n\n"
	review += "## Acceptance Mapping\n\n"
	for result: Dictionary in _results:
		review += "- %s %s\n  - Independent basis: %s\n  - Evidence: %s\n  - Not proved: %s\n" % ["PASS" if bool(result.get("passed")) else "FAIL", result.get("target"), result.get("independent_basis"), result.get("evidence"), result.get("not_proven")]
	var review_ok: bool = _write_text(_output_dir.path_join("validation_review.md"), review)
	return json_ok and log_ok and review_ok


func _write_text(path: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) == content


func _implementation_hashes() -> Dictionary:
	var hashes: Dictionary = {}
	for path: String in IMPLEMENTATION_FILES:
		if FileAccess.file_exists(path):
			hashes[path] = FileAccess.get_sha256(path)
	return hashes


func _required_commit_is_ancestor() -> Dictionary:
	var project_path: String = ProjectSettings.globalize_path("res://").trim_suffix("/")
	var output: Array = []
	var exit_code: int = OS.execute("git", ["-C", project_path, "merge-base", "--is-ancestor", REQUIRED_RUNTIME_COMMIT, "HEAD"], output, true)
	return {
		"required_commit": REQUIRED_RUNTIME_COMMIT,
		"current_head": _read_git_head(),
		"ancestor_result": exit_code == 0,
		"git_exit_code": exit_code,
	}


func _read_git_head() -> String:
	var project_path: String = ProjectSettings.globalize_path("res://").trim_suffix("/")
	var output: Array = []
	var exit_code: int = OS.execute("git", ["-C", project_path, "rev-parse", "HEAD"], output, true)
	return String(output[0]).strip_edges() if exit_code == 0 and not output.is_empty() else "unavailable"


func _read_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			return raw.simplify_path() if raw.is_absolute_path() else ProjectSettings.globalize_path(raw).simplify_path()
	return ""


func _passed_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			count += 1
	return count


func _failure_count() -> int:
	return _results.size() - _passed_count()


func _world_to_screen(demo: Ch01DemoScene, world_position: Vector2) -> Vector2:
	return demo.get_global_transform_with_canvas() * world_position


func _screen_to_world(demo: Ch01DemoScene, screen_position: Vector2) -> Vector2:
	return demo.get_global_transform_with_canvas().affine_inverse() * screen_position


func _vector_json(value: Vector2) -> Array[float]:
	return [value.x, value.y]


func _wait_frames(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame

