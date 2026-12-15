extends Node

const OUTPUT_ARG_PREFIX: String = "--ch01-wave-data-output="
const OUTPUT_1536: String = "ch01_wave_data_timeline_1536x864.png"
const OUTPUT_960: String = "ch01_wave_data_timeline_960x540.png"
const OUTPUT_JSON: String = "ch01_wave_data_results.json"
const OUTPUT_REVIEW: String = "ch01_wave_data_review.md"
const OUTPUT_LOG: String = "ch01_wave_data.log"
const SIMULATION_STEP_S: float = 0.01
const TIMESTAMP_TOLERANCE_S: float = SIMULATION_STEP_S + 0.0001
const EXPECTED_TOTAL_ENEMIES: int = 78
const EXPECTED_TOTAL_REWARD: int = 430

const WaveSpawnGroupType = preload("res://wave_spawn_group.gd")
const WaveDefinitionType = preload("res://wave_definition.gd")
const WaveSequenceGeneratorType = preload("res://wave_sequence_generator.gd")

const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const SWIFT_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres")
const DENSE_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")
const WAVE_1: WaveDefinitionType = preload("res://ch01_wave_01.tres")
const WAVE_2: WaveDefinitionType = preload("res://ch01_wave_02.tres")
const WAVE_3: WaveDefinitionType = preload("res://ch01_wave_03.tres")
const WAVE_4: WaveDefinitionType = preload("res://ch01_wave_04.tres")
const WAVE_5: WaveDefinitionType = preload("res://ch01_wave_05.tres")

const EXPECTED_WAVES: Array[Dictionary] = [
	{
		"wave_number": 1, "total": 8, "reward": 40,
		"groups": [
			{"enemy_id": &"bilirubin_slime", "count": 8, "interval": 1.2, "delay": 0.0},
		],
	},
	{
		"wave_number": 2, "total": 13, "reward": 60,
		"groups": [
			{"enemy_id": &"bilirubin_slime", "count": 4, "interval": 0.9, "delay": 0.0},
			{"enemy_id": &"bilirubin_swift_droplet", "count": 5, "interval": 0.55, "delay": 1.0},
			{"enemy_id": &"bilirubin_slime", "count": 4, "interval": 0.8, "delay": 1.0},
		],
	},
	{
		"wave_number": 3, "total": 13, "reward": 76,
		"groups": [
			{"enemy_id": &"bilirubin_dense_cluster", "count": 1, "interval": 1.2, "delay": 0.0},
			{"enemy_id": &"bilirubin_slime", "count": 6, "interval": 0.8, "delay": 1.0},
			{"enemy_id": &"bilirubin_swift_droplet", "count": 4, "interval": 0.55, "delay": 1.0},
			{"enemy_id": &"bilirubin_dense_cluster", "count": 2, "interval": 1.2, "delay": 1.0},
		],
	},
	{
		"wave_number": 4, "total": 19, "reward": 108,
		"groups": [
			{"enemy_id": &"bilirubin_dense_cluster", "count": 2, "interval": 1.2, "delay": 0.0},
			{"enemy_id": &"bilirubin_slime", "count": 4, "interval": 0.8, "delay": 0.7},
			{"enemy_id": &"bilirubin_swift_droplet", "count": 4, "interval": 0.55, "delay": 0.7},
			{"enemy_id": &"bilirubin_slime", "count": 4, "interval": 0.8, "delay": 0.7},
			{"enemy_id": &"bilirubin_swift_droplet", "count": 3, "interval": 0.55, "delay": 0.7},
			{"enemy_id": &"bilirubin_dense_cluster", "count": 2, "interval": 1.2, "delay": 0.7},
		],
	},
	{
		"wave_number": 5, "total": 25, "reward": 146,
		"groups": [
			{"enemy_id": &"bilirubin_dense_cluster", "count": 2, "interval": 1.2, "delay": 0.0},
			{"enemy_id": &"bilirubin_slime", "count": 5, "interval": 0.8, "delay": 0.6},
			{"enemy_id": &"bilirubin_swift_droplet", "count": 5, "interval": 0.55, "delay": 0.6},
			{"enemy_id": &"bilirubin_dense_cluster", "count": 2, "interval": 1.2, "delay": 0.6},
			{"enemy_id": &"bilirubin_slime", "count": 5, "interval": 0.8, "delay": 0.6},
			{"enemy_id": &"bilirubin_swift_droplet", "count": 4, "interval": 0.55, "delay": 0.6},
			{"enemy_id": &"bilirubin_dense_cluster", "count": 2, "interval": 1.2, "delay": 0.6},
		],
	},
]

var _output_dir: String = ""
var _results: Array[Dictionary] = []
var _wave_metrics: Dictionary = {}
var _actual_events: Dictionary = {}
var _screenshot_records: Dictionary = {}


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var passed: bool = await _run_validation()
	_print_summary()
	get_tree().quit(0 if passed else 1)


func _run_validation() -> bool:
	if not _configure_output_directory():
		return false
	var waves: Array[WaveDefinitionType] = [WAVE_1, WAVE_2, WAVE_3, WAVE_4, WAVE_5]
	_validate_profile_ids()
	_validate_wave_number_sequence(waves)
	for wave_index: int in range(waves.size()):
		_validate_wave_resource(waves[wave_index], EXPECTED_WAVES[wave_index])
		_simulate_wave(waves[wave_index], EXPECTED_WAVES[wave_index])
	_validate_global_derivations(waves)
	_validate_timing_semantics()
	_validate_negative_contracts()
	await _capture_timeline_viewport(Vector2i(1536, 864), OUTPUT_1536)
	await _capture_timeline_viewport(Vector2i(960, 540), OUTPUT_960)
	_validate_evidence_bundle()
	var evidence_written: bool = _write_evidence_files()
	return _all_passed() and evidence_written


func _configure_output_directory() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var requested: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			_output_dir = requested.simplify_path() if requested.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(requested).simplify_path()
	var ready: bool = not _output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(_output_dir) == OK and DirAccess.dir_exists_absolute(_output_dir)
	_assert_result(
		"Stable evidence directory is available / 稳定证据目录可用",
		ready,
		"output=%s" % _output_dir,
		"Directory creation and existence are checked by FileAccess/DirAccess.",
		"It does not prove the wave resources or screenshots yet."
	)
	return ready


func _validate_profile_ids() -> void:
	var actual_ids: Array[StringName] = [SLIME_PROFILE.enemy_id, SWIFT_PROFILE.enemy_id, DENSE_PROFILE.enemy_id]
	var expected_ids: Array[StringName] = [&"bilirubin_slime", &"bilirubin_swift_droplet", &"bilirubin_dense_cluster"]
	_assert_result(
		"Batch 1 EnemyProfile IDs remain locked / Batch 1敌人ID保持锁定",
		actual_ids == expected_ids and SLIME_PROFILE.is_valid() and SWIFT_PROFILE.is_valid() and DENSE_PROFILE.is_valid(),
		"actual=%s" % [actual_ids],
		"The three submitted EnemyProfile resources are compared with the locked ID list.",
		"It does not migrate enemy rewards or ENGAGED cadence into the Demo."
	)


func _validate_wave_number_sequence(waves: Array[WaveDefinitionType]) -> void:
	var numbers: Array[int] = []
	for wave: WaveDefinitionType in waves:
		numbers.append(wave.wave_number)
	_assert_result(
		"Five wave resources are ordered continuously 1-5 / 五份波次资源按1至5连续排序",
		numbers == [1, 2, 3, 4, 5],
		"wave_numbers=%s" % [numbers],
		"Resource order is compared with an independent literal 1-5 sequence.",
		"This isolated Batch 2 check does not by itself prove live Demo integration."
	)


func _validate_wave_resource(wave: WaveDefinitionType, expected: Dictionary) -> void:
	var expected_groups: Array = expected.get("groups", []) as Array
	var groups_match: bool = wave.spawn_groups.size() == expected_groups.size()
	if groups_match:
		for group_index: int in range(expected_groups.size()):
			var group: WaveSpawnGroupType = wave.spawn_groups[group_index]
			var expected_group: Dictionary = expected_groups[group_index] as Dictionary
			groups_match = groups_match \
				and group != null and group.is_valid() \
				and group.enemy_profile.enemy_id == StringName(expected_group.get("enemy_id", &"")) \
				and group.count == int(expected_group.get("count", -1)) \
				and is_equal_approx(group.spawn_interval_s, float(expected_group.get("interval", -1.0))) \
				and is_equal_approx(group.group_delay_s, float(expected_group.get("delay", -1.0)))
	var totals_match: bool = wave.get_total_enemy_count() == int(expected.get("total", -1)) \
		and wave.get_total_kill_reward() == int(expected.get("reward", -1))
	_assert_result(
		"Wave %d group order and timing fields match the locked table / 第%d波组顺序与时间字段匹配" % [wave.wave_number, wave.wave_number],
		wave.is_valid() and wave.wave_number == int(expected.get("wave_number", -1)) and groups_match,
		"groups=%d expected_groups=%d" % [wave.spawn_groups.size(), expected_groups.size()],
		"Each Resource group is compared field-by-field with the independent locked table in this validation scene.",
		"It does not prove live Demo spawning or player pacing."
	)
	_assert_result(
		"Wave %d derives enemy total and theoretical reward / 第%d波派生总数与理论奖励" % [wave.wave_number, wave.wave_number],
		totals_match,
		"total=%d reward=%d" % [wave.get_total_enemy_count(), wave.get_total_kill_reward()],
		"Totals are recomputed from the locked expected groups and compared with Resource-derived values.",
		"It does not prove rewards enter the formal Demo economy."
	)


func _simulate_wave(wave: WaveDefinitionType, expected: Dictionary) -> void:
	var expected_events: Array[Dictionary] = _build_expected_events(expected)
	var generator: WaveSequenceGeneratorType = WaveSequenceGeneratorType.new()
	var configured: bool = generator.configure(wave)
	var emitted: Array[Dictionary] = []
	var elapsed_s: float = 0.0
	var safety_steps: int = 0
	while configured and not generator.has_emitted_all() and safety_steps < 10000:
		var polled: Array[Dictionary] = generator.poll(elapsed_s)
		for event: Dictionary in polled:
			event["observed_timestamp"] = elapsed_s
			emitted.append(event)
		elapsed_s += SIMULATION_STEP_S
		safety_steps += 1
	var sequence_valid: bool = configured and emitted.size() == expected_events.size()
	var timestamps_valid: bool = sequence_valid
	var max_observed_error_s: float = 0.0
	if sequence_valid:
		for event_index: int in range(expected_events.size()):
			var actual: Dictionary = emitted[event_index]
			var locked: Dictionary = expected_events[event_index]
			var scheduled_error: float = absf(float(actual.get("timestamp", -999.0)) - float(locked.get("timestamp", 999.0)))
			var observed_error: float = absf(float(actual.get("observed_timestamp", -999.0)) - float(locked.get("timestamp", 999.0)))
			max_observed_error_s = maxf(max_observed_error_s, observed_error)
			sequence_valid = sequence_valid \
				and int(actual.get("wave_number", -1)) == int(locked.get("wave_number", -2)) \
				and int(actual.get("group_index", -1)) == int(locked.get("group_index", -2)) \
				and StringName(actual.get("enemy_id", &"")) == StringName(locked.get("enemy_id", &"invalid")) \
				and int(actual.get("spawn_index", -1)) == int(locked.get("spawn_index", -2))
			timestamps_valid = timestamps_valid and scheduled_error <= 0.0001 and observed_error <= TIMESTAMP_TOLERANCE_S
	var first_time: float = float(expected_events[0].get("timestamp", -1.0)) if not expected_events.is_empty() else -1.0
	var last_time: float = float(expected_events[-1].get("timestamp", -1.0)) if not expected_events.is_empty() else -1.0
	_wave_metrics[wave.wave_number] = {
		"first_spawn_s": first_time,
		"last_spawn_s": last_time,
		"generation_window_s": last_time - first_time,
		"enemy_count": emitted.size(),
		"theoretical_reward": wave.get_total_kill_reward(),
		"max_observed_timestamp_error_s": max_observed_error_s,
		"timestamp_tolerance_s": TIMESTAMP_TOLERANCE_S,
	}
	_actual_events[wave.wave_number] = _serializable_events(emitted)
	_assert_result(
		"Wave %d emits the locked type/count/order sequence / 第%d波生成锁定类型数量与顺序" % [wave.wave_number, wave.wave_number],
		sequence_valid,
		"events=%d first=%.2fs last=%.2fs" % [emitted.size(), first_time, last_time],
		"Polled generator events are compared index-by-index with a separately calculated locked schedule.",
		"It does not instantiate formal Demo enemies."
	)
	_assert_result(
		"Wave %d timestamps match independent timing semantics / 第%d波时间戳匹配独立语义" % [wave.wave_number, wave.wave_number],
		timestamps_valid,
		"max_observed_error=%.5fs tolerance=%.5fs" % [max_observed_error_s, TIMESTAMP_TOLERANCE_S],
		"Expected timestamps use the locked table and an independent N-1/group-delay algorithm; poll observation uses a 0.01s step.",
		"It does not prove normal-speed player pacing or 5-7 minute battle duration."
	)

	var incomplete_after_generation: bool = generator.has_emitted_all() and not generator.is_complete()
	var unknown_before: int = generator.get_resolved_count()
	var unknown_rejected: bool = not generator.mark_resolved(&"unknown_instance", &"death") and generator.get_resolved_count() == unknown_before
	var first_key: StringName = StringName(emitted[0].get("instance_key", &""))
	var invalid_reason_rejected: bool = not generator.mark_resolved(first_key, &"invalid_reason") and generator.get_resolved_count() == unknown_before
	var first_accepted: bool = generator.mark_resolved(first_key, &"death")
	var duplicate_rejected: bool = not generator.mark_resolved(first_key, &"leaked") and generator.get_resolved_count() == 1
	for event_index: int in range(1, emitted.size() - 1):
		var resolution_kind: StringName = &"death" if event_index % 2 == 0 else &"leaked"
		generator.mark_resolved(StringName(emitted[event_index].get("instance_key", &"")), resolution_kind)
	var incomplete_before_last: bool = not generator.is_complete() and generator.get_resolved_count() == emitted.size() - 1
	var last_accepted: bool = generator.mark_resolved(StringName(emitted[-1].get("instance_key", &"")), &"leaked")
	_assert_result(
		"Wave %d completes only after every emitted enemy resolves once / 第%d波仅在全部敌人各结算一次后完成" % [wave.wave_number, wave.wave_number],
		incomplete_after_generation and unknown_rejected and invalid_reason_rejected and first_accepted and duplicate_rejected and incomplete_before_last and last_accepted and generator.is_complete(),
		"spawned=%d resolved=%d complete=%s unknown=%s invalid_reason=%s duplicate=%s" % [generator.get_emitted_count(), generator.get_resolved_count(), generator.is_complete(), unknown_rejected, invalid_reason_rejected, duplicate_rejected],
		"Resolution requires an emitted instance key and an explicit death/leaked reason; unknown, invalid-reason and duplicate probes run before final completion.",
		"It does not prove Demo death/leak callbacks are connected to this generator."
	)


func _validate_global_derivations(waves: Array[WaveDefinitionType]) -> void:
	var total_enemies: int = 0
	var total_reward: int = 0
	for wave: WaveDefinitionType in waves:
		total_enemies += wave.get_total_enemy_count()
		total_reward += wave.get_total_kill_reward()
	_assert_result(
		"Five waves derive 78 enemies and 430 theoretical reward / 五波派生78名敌人与430理论奖励",
		total_enemies == EXPECTED_TOTAL_ENEMIES and total_reward == EXPECTED_TOTAL_REWARD,
		"total_enemies=%d total_reward=%d" % [total_enemies, total_reward],
		"Per-wave derived totals are summed and compared with the locked global constants.",
		"It does not prove reward delivery, spending, or final economy balance."
	)


func _validate_timing_semantics() -> void:
	var wave_three_expected: Array[Dictionary] = _build_expected_events(EXPECTED_WAVES[2])
	var count_one_valid: bool = float(wave_three_expected[0].get("timestamp", -1.0)) == 0.0 \
		and float(wave_three_expected[1].get("timestamp", -1.0)) == 1.0
	var wave_one_expected: Array[Dictionary] = _build_expected_events(EXPECTED_WAVES[0])
	var n_minus_one_valid: bool = wave_one_expected.size() == 8 \
		and is_equal_approx(float(wave_one_expected[-1].get("timestamp", -1.0)), 7.0 * 1.2)
	var wave_two_expected: Array[Dictionary] = _build_expected_events(EXPECTED_WAVES[1])
	var no_double_interval: bool = is_equal_approx(float(wave_two_expected[4].get("timestamp", -1.0)), 3.0 * 0.9 + 1.0) \
		and is_equal_approx(float(wave_two_expected[9].get("timestamp", -1.0)), 3.0 * 0.9 + 1.0 + 4.0 * 0.55 + 1.0)
	_assert_result(
		"count=1 has no internal interval and groups use N-1 intervals / 单敌组无组内间隔且同组仅N减1个间隔",
		count_one_valid and n_minus_one_valid,
		"wave3_dense_first=0.00s next_group=1.00s wave1_last=%.2fs" % float(wave_one_expected[-1].get("timestamp", -1.0)),
		"Literal expected schedules test the first singleton group and an eight-member group independently.",
		"It does not validate frame pacing in the formal Demo."
	)
	_assert_result(
		"group_delay starts after the previous final spawn without duplicate interval / 组前停顿不重复叠加上一组间隔",
		no_double_interval,
		"wave2_group2_first=%.2fs wave2_group3_first=%.2fs" % [float(wave_two_expected[4].get("timestamp", -1.0)), float(wave_two_expected[9].get("timestamp", -1.0))],
		"Expected group starts are calculated from the previous group's final timestamp plus only the current group delay.",
		"It does not replace Demo spawn timing."
	)


func _validate_negative_contracts() -> void:
	var invalid_definitions: Array[WaveDefinitionType] = []
	var empty_wave: WaveDefinitionType = WaveDefinitionType.new()
	empty_wave.wave_number = 1
	invalid_definitions.append(empty_wave)

	var count_zero_group: WaveSpawnGroupType = _make_group(SLIME_PROFILE, 0, 1.0, 0.0)
	invalid_definitions.append(_make_wave(1, [count_zero_group]))
	var null_profile_group: WaveSpawnGroupType = _make_group(null, 1, 1.0, 0.0)
	invalid_definitions.append(_make_wave(1, [null_profile_group]))
	var negative_interval_group: WaveSpawnGroupType = _make_group(SLIME_PROFILE, 1, -0.1, 0.0)
	invalid_definitions.append(_make_wave(1, [negative_interval_group]))
	var negative_delay_group: WaveSpawnGroupType = _make_group(SLIME_PROFILE, 1, 0.0, -0.1)
	invalid_definitions.append(_make_wave(1, [negative_delay_group]))
	var first_delay_group: WaveSpawnGroupType = _make_group(SLIME_PROFILE, 1, 0.0, 0.5)
	invalid_definitions.append(_make_wave(1, [first_delay_group]))
	invalid_definitions.append(_make_wave(0, [_make_group(SLIME_PROFILE, 1, 0.0, 0.0)]))
	invalid_definitions.append(_make_wave(6, [_make_group(SLIME_PROFILE, 1, 0.0, 0.0)]))

	var rejected_count: int = 0
	var partial_event_count: int = 0
	for definition: WaveDefinitionType in invalid_definitions:
		var generator: WaveSequenceGeneratorType = WaveSequenceGeneratorType.new()
		if not definition.is_valid() and not generator.configure(definition):
			rejected_count += 1
		partial_event_count += generator.poll(999.0).size()
	_assert_result(
		"Invalid wave/group contracts are rejected explicitly / 非法波次与生成组契约被显式拒绝",
		rejected_count == invalid_definitions.size(),
		"rejected=%d expected=%d covers=empty,count0,null_profile,negative_interval,negative_delay,first_delay,wave0,wave6" % [rejected_count, invalid_definitions.size()],
		"Each required invalid case is constructed independently and checked through both Resource and generator validation.",
		"It does not prove editor-time inspector warnings."
	)
	_assert_result(
		"Invalid configuration emits no partial wave / 非法配置不会静默生成部分波次",
		partial_event_count == 0,
		"partial_events=%d" % partial_event_count,
		"Every rejected configuration is polled far past its possible schedule and must still return no event.",
		"It does not validate future Demo error presentation."
	)


func _make_group(profile: EnemyProfile, count: int, interval: float, delay: float) -> WaveSpawnGroupType:
	var group: WaveSpawnGroupType = WaveSpawnGroupType.new()
	group.enemy_profile = profile
	group.count = count
	group.spawn_interval_s = interval
	group.group_delay_s = delay
	return group


func _make_wave(wave_number: int, groups: Array[WaveSpawnGroupType]) -> WaveDefinitionType:
	var wave: WaveDefinitionType = WaveDefinitionType.new()
	wave.wave_number = wave_number
	wave.spawn_groups = groups
	return wave


func _build_expected_events(expected: Dictionary) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var groups: Array = expected.get("groups", []) as Array
	var previous_last: float = 0.0
	var spawn_index: int = 0
	for group_index: int in range(groups.size()):
		var group: Dictionary = groups[group_index] as Dictionary
		var count: int = int(group.get("count", 0))
		var interval: float = float(group.get("interval", 0.0))
		var delay: float = float(group.get("delay", 0.0))
		var first_time: float = 0.0 if group_index == 0 else previous_last + delay
		for group_spawn_index: int in range(count):
			events.append({
				"wave_number": int(expected.get("wave_number", 0)),
				"group_index": group_index,
				"enemy_id": StringName(group.get("enemy_id", &"")),
				"spawn_index": spawn_index,
				"group_spawn_index": group_spawn_index,
				"timestamp": first_time + float(group_spawn_index) * interval,
			})
			spawn_index += 1
		previous_last = first_time + float(count - 1) * interval
	return events


func _serializable_events(events: Array[Dictionary]) -> Array[Dictionary]:
	var serialized: Array[Dictionary] = []
	for event: Dictionary in events:
		serialized.append({
			"wave_number": int(event.get("wave_number", 0)),
			"group_index": int(event.get("group_index", 0)),
			"enemy_id": String(event.get("enemy_id", "")),
			"spawn_index": int(event.get("spawn_index", 0)),
			"group_spawn_index": int(event.get("group_spawn_index", 0)),
			"timestamp": float(event.get("timestamp", 0.0)),
			"observed_timestamp": float(event.get("observed_timestamp", 0.0)),
			"instance_key": String(event.get("instance_key", "")),
		})
	return serialized


func _capture_timeline_viewport(size: Vector2i, filename: String) -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var background: ColorRect = ColorRect.new()
	background.color = Color("101923")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(background)
	var canvas: CanvasLayer = CanvasLayer.new()
	viewport.add_child(canvas)
	var compact: bool = size.x < 1200
	var margin: float = 16.0 if compact else 28.0
	var title_size: int = 17 if compact else 23
	_add_label(canvas, "Ch01 Five-Wave Data Timeline / Ch01五波数据时间线", Vector2(margin, 8.0), Vector2(float(size.x) - margin * 2.0, 40.0), title_size, Color("fff0b4"), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(canvas, "NOT DEMO INTEGRATION / 未接Demo | NON-FINAL CONFIG / 非最终配置\n78 enemies / 78名敌人 | Theoretical reward 430 / 理论奖励430\nS = Slime / 软泥 | F = Swift / 疾滴 | D = Dense / 浓积", Vector2(margin, 46.0), Vector2(float(size.x) - margin * 2.0, 58.0), 10 if compact else 14, Color("b8d8ef"), HORIZONTAL_ALIGNMENT_CENTER)
	var row_top: float = 110.0 if compact else 116.0
	var row_height: float = 82.0 if compact else 132.0
	var label_width: float = 130.0 if compact else 130.0
	var timeline_x: float = margin + label_width
	var timeline_width: float = float(size.x) - timeline_x - margin
	var max_window_s: float = 17.45
	for wave_index: int in range(EXPECTED_WAVES.size()):
		var expected: Dictionary = EXPECTED_WAVES[wave_index]
		var wave_number: int = int(expected.get("wave_number", 0))
		var metric: Dictionary = _wave_metrics.get(wave_number, {}) as Dictionary
		var y: float = row_top + float(wave_index) * row_height
		var row_bg: ColorRect = ColorRect.new()
		row_bg.color = Color("192838") if wave_index % 2 == 0 else Color("152331")
		row_bg.position = Vector2(margin, y)
		row_bg.size = Vector2(float(size.x) - margin * 2.0, row_height - 8.0)
		canvas.add_child(row_bg)
		_add_label(canvas, "W%d / 第%d波\n%d enemies / %d名\n+%d energy / 能源" % [wave_number, wave_number, int(expected.get("total", 0)), int(expected.get("total", 0)), int(expected.get("reward", 0))], Vector2(margin + 6.0, y + 8.0), Vector2(label_width - 10.0, row_height - 16.0), 11 if compact else 14, Color("ffffff"), HORIZONTAL_ALIGNMENT_LEFT)
		var expected_events: Array[Dictionary] = _build_expected_events(expected)
		var groups: Array = expected.get("groups", []) as Array
		for group_index: int in range(groups.size()):
			var group: Dictionary = groups[group_index] as Dictionary
			var group_events: Array[Dictionary] = []
			for event: Dictionary in expected_events:
				if int(event.get("group_index", -1)) == group_index:
					group_events.append(event)
			var start_s: float = float(group_events[0].get("timestamp", 0.0))
			var end_s: float = float(group_events[-1].get("timestamp", start_s))
			var block_x: float = timeline_x + start_s / max_window_s * timeline_width
			var block_width: float = maxf(24.0 if compact else 32.0, (end_s - start_s) / max_window_s * timeline_width)
			var block: ColorRect = ColorRect.new()
			block.color = _enemy_color(StringName(group.get("enemy_id", &"")))
			block.position = Vector2(block_x, y + 12.0)
			block.size = Vector2(minf(block_width, timeline_x + timeline_width - block_x), 25.0 if compact else 34.0)
			canvas.add_child(block)
			_add_label(canvas, "%s%d" % [_enemy_code(StringName(group.get("enemy_id", &""))), int(group.get("count", 0))], block.position + Vector2(2.0, 2.0), block.size - Vector2(4.0, 4.0), 9 if compact else 12, Color("0b1218"), HORIZONTAL_ALIGNMENT_CENTER)
		var sequence_text: String = _sequence_label(groups, compact)
		_add_label(canvas, sequence_text, Vector2(timeline_x, y + (42.0 if compact else 52.0)), Vector2(timeline_width, 18.0 if compact else 28.0), 9 if compact else 12, Color("d6e5ef"), HORIZONTAL_ALIGNMENT_LEFT)
		_add_label(canvas, "t=0.00 -> %.2fs / 生成窗口 %.2fs" % [float(metric.get("last_spawn_s", 0.0)), float(metric.get("generation_window_s", 0.0))], Vector2(timeline_x, y + (59.0 if compact else 79.0)), Vector2(timeline_width, 18.0), 9 if compact else 12, Color("89c9c2"), HORIZONTAL_ALIGNMENT_RIGHT)
	var transform_before: Transform2D = viewport.canvas_transform
	await _wait_frames(8)
	var can_capture: bool = DisplayServer.get_name().to_lower() != "headless"
	var texture: ViewportTexture = viewport.get_texture() if can_capture else null
	var image: Image = texture.get_image() if texture != null else null
	var output_path: String = _output_dir.path_join(filename)
	var save_error: Error = image.save_png(output_path) if image != null and not image.is_empty() else ERR_CANT_CREATE
	var saved: Image = Image.load_from_file(output_path) if save_error == OK and FileAccess.file_exists(output_path) else null
	var capture_valid: bool = can_capture and saved != null and not saved.is_empty() \
		and saved.get_size() == size and save_error == OK and viewport.canvas_transform == transform_before
	_assert_result(
		"Real Godot viewport saves %s / 真实Godot视口保存%s" % [filename, filename],
		capture_valid,
		"display=%s renderer=%s size=%s save=%s fixed_canvas=%s" % [DisplayServer.get_name(), RenderingServer.get_current_rendering_method(), saved.get_size() if saved != null else Vector2i.ZERO, error_string(save_error), viewport.canvas_transform == transform_before],
		"A live Compatibility SubViewport renders the timeline Controls; its canvas transform is compared before and after.",
		"It does not show the formal Demo or final UI art."
	)
	if capture_valid:
		_screenshot_records[filename] = {
			"path": output_path,
			"sha256": FileAccess.get_sha256(output_path),
			"size": [saved.get_width(), saved.get_height()],
			"source": "real_godot_subviewport",
			"canvas_transform": str(viewport.canvas_transform),
		}
	viewport.queue_free()
	await get_tree().process_frame


func _enemy_color(enemy_id: StringName) -> Color:
	match enemy_id:
		&"bilirubin_slime":
			return Color("f0c85a")
		&"bilirubin_swift_droplet":
			return Color("63c7e8")
		&"bilirubin_dense_cluster":
			return Color("db829a")
	return Color("aab5bf")


func _enemy_code(enemy_id: StringName) -> String:
	match enemy_id:
		&"bilirubin_slime":
			return "S"
		&"bilirubin_swift_droplet":
			return "F"
		&"bilirubin_dense_cluster":
			return "D"
	return "?"


func _sequence_label(groups: Array, compact: bool) -> String:
	var parts: PackedStringArray = []
	for group_value: Variant in groups:
		var group: Dictionary = group_value as Dictionary
		var id: StringName = StringName(group.get("enemy_id", &""))
		var short_name: String = "S" if id == &"bilirubin_slime" else ("F" if id == &"bilirubin_swift_droplet" else "D")
		parts.append("%s%d" % [short_name, int(group.get("count", 0))])
	var prefix: String = "Groups / 组: " if not compact else "组: "
	return prefix + " -> ".join(parts)


func _add_label(parent: CanvasLayer, text_value: String, position_value: Vector2, size_value: Vector2, font_size: int, color_value: Color, alignment: HorizontalAlignment) -> void:
	var label: Label = Label.new()
	label.text = text_value
	label.position = position_value
	label.size = size_value
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color_value)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	parent.add_child(label)


func _validate_evidence_bundle() -> void:
	var valid: bool = _screenshot_records.size() == 2
	for filename: String in [OUTPUT_1536, OUTPUT_960]:
		var record: Dictionary = _screenshot_records.get(filename, {}) as Dictionary
		var path: String = _output_dir.path_join(filename)
		valid = valid and FileAccess.file_exists(path) \
			and not String(record.get("sha256", "")).is_empty() \
			and FileAccess.get_sha256(path) == String(record.get("sha256", ""))
	_assert_result(
		"Both timeline screenshots exist with current-run hashes / 两张时间线截图存在且哈希属于本轮",
		valid,
		"generated=%d required=2" % _screenshot_records.size(),
		"Saved files and recorded SHA-256 values are checked after both real viewport captures.",
		"It does not substitute for human final-UI review."
	)


func _write_evidence_files() -> bool:
	var payload: Dictionary = {
		"task": "CH01-ENEMY-WAVE-DATA-01 Batch 2",
		"stage": "production_wip",
		"not_demo_integration": true,
		"non_final_config": true,
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"renderer": RenderingServer.get_current_rendering_method(),
		"display_server": DisplayServer.get_name(),
		"tests": _results.size(),
		"pass": _passed_count(),
		"fail": _results.size() - _passed_count(),
		"timestamp_tolerance_s": TIMESTAMP_TOLERANCE_S,
		"global_total_enemies": EXPECTED_TOTAL_ENEMIES,
		"global_theoretical_kill_reward": EXPECTED_TOTAL_REWARD,
		"wave_metrics": _wave_metrics,
		"spawn_events": _actual_events,
		"screenshots": _screenshot_records,
		"results": _results,
		"limits": [
			"This proves isolated five-wave data and scheduling semantics only.",
			"This Batch 2 evidence does not by itself prove the later formal Demo integration.",
			"This does not migrate reward delivery, base damage, or ENGAGED cadence into the formal runtime chain.",
			"This does not prove 5-7 minute human pacing, final balance, or final art.",
		],
	}
	var json_ok: bool = _write_text_file(OUTPUT_JSON, JSON.stringify(payload, "\t"))
	var review: String = "# Ch01 Wave Data Batch 2 Validation\n\n"
	review += "- Stage: production_wip.\n"
	review += "- Scope: isolated WaveSpawnGroup, WaveDefinition and WaveSequenceGenerator.\n"
	review += "- Renderer: %s / %s.\n" % [RenderingServer.get_current_rendering_method(), DisplayServer.get_name()]
	review += "- NOT DEMO INTEGRATION / 未接 Demo; NON-FINAL CONFIG / 非最终配置.\n\n"
	review += "## Generation windows / 生成窗口\n\n"
	for wave_number: int in range(1, 6):
		var metric: Dictionary = _wave_metrics.get(wave_number, {}) as Dictionary
		review += "- Wave %d: first %.2fs, last %.2fs, enemies %d, theoretical reward %d.\n" % [wave_number, float(metric.get("first_spawn_s", 0.0)), float(metric.get("last_spawn_s", 0.0)), int(metric.get("enemy_count", 0)), int(metric.get("theoretical_reward", 0))]
	review += "\n## Acceptance evidence mapping / 验收证据映射\n\n"
	for result: Dictionary in _results:
		review += "### %s\n\n" % String(result.get("target", ""))
		review += "- Result: %s\n" % ("PASS" if bool(result.get("passed", false)) else "FAIL")
		review += "- Independent basis: %s\n" % String(result.get("independent_basis", ""))
		review += "- Output evidence: %s\n" % String(result.get("evidence", ""))
		review += "- PASS proves: %s\n" % String(result.get("proves", ""))
		review += "- Does not prove: %s\n\n" % String(result.get("does_not_prove", ""))
	review += "## Scope limits / 范围限制\n\n"
	review += "- PASS proves the five-wave Resources and isolated timing/completion semantics.\n"
	review += "- It does not prove Demo integration, reward/base-damage/ENGAGED migration, 5-7 minute human pacing, final balance, or final art.\n"
	var review_ok: bool = _write_text_file(OUTPUT_REVIEW, review)
	var log: String = "CH01-ENEMY-WAVE-DATA-01 Batch 2\n"
	for index: int in range(_results.size()):
		var result: Dictionary = _results[index]
		log += "%03d %s | %s | %s\n" % [index + 1, "PASS" if bool(result.get("passed", false)) else "FAIL", result.get("target", ""), result.get("evidence", "")]
	log += "SUMMARY tests=%d pass=%d fail=%d\n" % [_results.size(), _passed_count(), _results.size() - _passed_count()]
	var log_ok: bool = _write_text_file(OUTPUT_LOG, log)
	return json_ok and review_ok and log_ok


func _write_text_file(filename: String, content: String) -> bool:
	var path: String = _output_dir.path_join(filename)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Evidence write failed: %s" % path)
		return false
	file.store_string(content)
	var write_error: Error = file.get_error()
	file.close()
	return write_error == OK and FileAccess.file_exists(path) and not FileAccess.get_file_as_string(path).is_empty()


func _assert_result(target: String, passed: bool, evidence: String, independent_basis: String, does_not_prove: String) -> void:
	_results.append({
		"target": target,
		"passed": passed,
		"independent_basis": independent_basis,
		"evidence": evidence,
		"proves": target if passed else "No acceptance claim; this item failed.",
		"does_not_prove": does_not_prove,
	})
	print("%s %s | %s" % ["PASS" if passed else "FAIL", target, evidence])


func _all_passed() -> bool:
	return not _results.is_empty() and _passed_count() == _results.size()


func _passed_count() -> int:
	var count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("passed", false)):
			count += 1
	return count


func _wait_frames(frame_count: int) -> void:
	for frame_index: int in range(frame_count):
		await get_tree().process_frame


func _print_summary() -> void:
	print("CH01-WAVE-DATA-BATCH-2 tests=%d pass=%d fail=%d" % [_results.size(), _passed_count(), _results.size() - _passed_count()])

