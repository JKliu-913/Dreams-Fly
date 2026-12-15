extends Node

const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const WaveDefinitionType: GDScript = preload("res://wave_definition.gd")
const WaveSequenceGeneratorType: GDScript = preload("res://wave_sequence_generator.gd")
const OUTPUT_ARG_PREFIX: String = "--ch01-enemy-wave-demo-output="
const EXPECTED_WAVES: Array[Dictionary] = [
	{"ids": [&"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime"], "reward": 40},
	{"ids": [&"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime"], "reward": 60},
	{"ids": [&"bilirubin_dense_cluster", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_dense_cluster", &"bilirubin_dense_cluster"], "reward": 76},
	{"ids": [&"bilirubin_dense_cluster", &"bilirubin_dense_cluster", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_dense_cluster", &"bilirubin_dense_cluster"], "reward": 108},
	{"ids": [&"bilirubin_dense_cluster", &"bilirubin_dense_cluster", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_dense_cluster", &"bilirubin_dense_cluster", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_slime", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_swift_droplet", &"bilirubin_dense_cluster", &"bilirubin_dense_cluster"], "reward": 146},
]
const EXPECTED_PROFILE_VALUES: Dictionary = {
	&"bilirubin_slime": {"hp": 3, "speed": 140.0, "reward": 5, "base_damage": 1},
	&"bilirubin_swift_droplet": {"hp": 2, "speed": 200.0, "reward": 4, "base_damage": 1},
	&"bilirubin_dense_cluster": {"hp": 12, "speed": 100.0, "reward": 10, "base_damage": 1},
}
const SCREENSHOTS: PackedStringArray = [
	"ch01_enemy_wave_demo_start_1536x864.png",
	"ch01_enemy_wave_demo_start_960x540.png",
	"ch01_enemy_wave_demo_three_types_1536x864.png",
	"ch01_enemy_wave_demo_three_types_960x540.png",
	"ch01_enemy_wave_demo_wave5_victory_1536x864.png",
	"ch01_enemy_wave_demo_wave5_victory_960x540.png",
	"ch01_enemy_wave_demo_defeat_1536x864.png",
	"ch01_enemy_wave_demo_defeat_960x540.png",
]

var _output_dir: String = ""
var _pass_count: int = 0
var _fail_count: int = 0
var _results: Array[Dictionary] = []
var _screenshots: Dictionary = {}
var _metrics: Dictionary = {}
var _log_lines: PackedStringArray = []


func _ready() -> void:
	_output_dir = _read_output_dir()
	if _output_dir.is_empty() or DirAccess.make_dir_recursive_absolute(_output_dir) != OK:
		_assert_result("Stable evidence directory is writable / 稳定证据目录可写", false, _output_dir)
		_finish()
		return
	await _run_smoke()
	_finish()


func _run_smoke() -> void:
	_validate_static_runtime_contract()
	_validate_wave_resources()
	await _validate_profile_runtime_and_visuals()
	await _validate_five_wave_victory()
	await _validate_defeat_priority()


func _validate_static_runtime_contract() -> void:
	var source: String = FileAccess.get_file_as_string("res://ch01_demo_scene.gd")
	var movement_body: String = _get_function_body(source, "func _update_enemy_movement")
	var move_speed_resolver_body: String = _get_function_body(source, "func _resolve_enemy_move_speed")
	var death_body: String = _get_function_body(source, "func _on_enemy_died")
	var leak_body: String = _get_function_body(source, "func _on_enemy_reached_base")
	_assert_result(
		"Demo has one five-wave runtime source / Demo仅保留一套五波运行事实源",
		source.contains("WAVE_DEFINITIONS") and not source.contains("WAVE_CONFIGS") and source.contains("wave_sequence_generator.gd"),
		"WAVE_DEFINITIONS=%s WAVE_CONFIGS=%s generator=%s" % [source.contains("WAVE_DEFINITIONS"), source.contains("WAVE_CONFIGS"), source.contains("wave_sequence_generator.gd")]
	)
	_assert_result(
		"Enemy movement reward and leak damage are profile-driven / 敌人移动奖励与漏怪伤害由配置驱动",
		movement_body.contains("var move_speed: float = _resolve_enemy_move_speed(record)") and movement_body.contains("follow.progress += move_speed * delta") and movement_body.contains("not is_finite(move_speed) or move_speed <= 0.0") and move_speed_resolver_body.contains("resolve_target_value(target_id, SharedStatDefinition.STAT_MOVE_SPEED)") and death_body.contains("profile.kill_reward") and leak_body.contains("_apply_base_damage(profile.base_damage)") and not source.contains("BILIRUBIN_KILL_REWARD") and not source.contains("BILIRUBIN_BASE_DAMAGE") and not source.contains("const ENEMY_SPEED"),
		"movement delegates to shared move-speed resolver; runtime profile reward/base-damage settlement remains present; legacy global values absent"
	)
	_assert_result(
		"Formal camera remains fixed / 正式相机保持固定",
		not source.contains("_main_camera.position =") or source.contains("_main_camera.position = CANVAS_CENTER"),
		"Camera source does not derive position from actors or waves"
	)


func _validate_wave_resources() -> void:
	var definitions: Array[WaveDefinitionType] = Ch01DemoScene.WAVE_DEFINITIONS
	var numbers: Array[int] = []
	var total_enemies: int = 0
	var total_reward: int = 0
	for definition: WaveDefinitionType in definitions:
		numbers.append(definition.wave_number)
		total_enemies += definition.get_total_enemy_count()
		total_reward += definition.get_total_kill_reward()
	_assert_result("Demo loads five continuous WaveDefinitions / Demo加载连续五份波次定义", definitions.size() == 5 and numbers == [1, 2, 3, 4, 5], "numbers=%s" % [numbers])
	_assert_result("Five-wave totals remain 78 enemies and 430 energy / 五波总计保持78敌与430能量", total_enemies == 78 and total_reward == 430, "enemies=%d reward=%d" % [total_enemies, total_reward])


func _validate_profile_runtime_and_visuals() -> void:
	var context: Dictionary = await _create_demo_context(Vector2i(1536, 864))
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		_assert_result("Profile runtime Demo context exists / 配置运行Demo上下文存在", false, "Demo context creation failed")
		return
	_add_evidence_overlay(demo, "BATCH 3A IMPLEMENTATION SMOKE / 第3A批实现侧自检\nFIVE-WAVE RUNTIME / 五波运行接入\nTEST VISUAL - NON-FINAL / 测试视觉 - 非最终")
	_assert_result("Default Demo starts without auto-deployed enemies / Demo默认启动不自动生成敌人", (demo.get("_enemy_records") as Array).is_empty() and int(demo.get("_current_wave_index")) == -1, "records=%d wave_index=%d" % [(demo.get("_enemy_records") as Array).size(), int(demo.get("_current_wave_index"))])
	await _capture_context(context, SCREENSHOTS[0], SCREENSHOTS[1])

	demo.set("_current_wave_index", 1)
	demo.call("_start_next_wave")
	demo.call("_process_wave_spawning", 20.0)
	var records: Array = (demo.get("_enemy_records") as Array).duplicate()
	var actual_ids: Array[StringName] = _record_profile_ids(records)
	_assert_result("Wave 3 Demo spawn order matches locked data / 第3波Demo生成顺序匹配锁定数据", actual_ids == EXPECTED_WAVES[2].get("ids"), "actual=%s" % [actual_ids])
	_assert_result("Last spawn is not wave completion / 最后生成不等于波次完成", int(demo.get("_spawned_enemy_count")) == 13 and int(demo.get("_resolved_enemy_count")) == 0 and bool(demo.get("_wave_in_progress")), "spawned=%d resolved=%d in_progress=%s" % [int(demo.get("_spawned_enemy_count")), int(demo.get("_resolved_enemy_count")), bool(demo.get("_wave_in_progress"))])

	var runtime_values_valid: bool = true
	var visual_ids: Dictionary = {}
	var movement_before: Dictionary = {}
	for record_variant: Variant in records:
		var record: Dictionary = record_variant as Dictionary
		var profile: EnemyProfile = record.get("profile") as EnemyProfile
		var enemy: Node2D = record.get("enemy") as Node2D
		var follow: PathFollow2D = record.get("follow") as PathFollow2D
		if profile == null or enemy == null or follow == null:
			runtime_values_valid = false
			continue
		var expected: Dictionary = EXPECTED_PROFILE_VALUES.get(profile.enemy_id, {}) as Dictionary
		runtime_values_valid = runtime_values_valid and enemy.call("get_enemy_profile") == profile and int(enemy.call("get_hp")) == int(expected.get("hp", -1)) and is_equal_approx(float(enemy.call("get_move_speed_px_s")), float(expected.get("speed", -1.0))) and int(enemy.call("get_kill_reward")) == int(expected.get("reward", -1)) and int(enemy.call("get_base_damage")) == int(expected.get("base_damage", -1))
		visual_ids[profile.enemy_id] = true
		movement_before[enemy.get_instance_id()] = follow.progress
	demo.call("_update_enemy_movement", 0.1)
	var movement_valid: bool = true
	for record_variant: Variant in records:
		var record: Dictionary = record_variant as Dictionary
		var profile: EnemyProfile = record.get("profile") as EnemyProfile
		var enemy: Node2D = record.get("enemy") as Node2D
		var follow: PathFollow2D = record.get("follow") as PathFollow2D
		if profile != null and enemy != null and follow != null:
			movement_valid = movement_valid and absf((follow.progress - float(movement_before.get(enemy.get_instance_id(), 0.0))) - profile.get_effective_move_speed_px_s() * 0.1) <= 0.01
	_assert_result("Runtime instances receive all three profile values / 运行实例注入三类配置值", runtime_values_valid and visual_ids.size() == 3, "profile_ids=%s" % [visual_ids.keys()])
	_assert_result("PathFollow movement consumes per-profile speed / 路径进度使用逐配置速度", movement_valid, "delta=0.1s expected=14/20/10px")
	_assert_result("Three ordinary enemy visuals are distinguishable test visuals / 三类普通敌人测试视觉可区分", _three_visuals_are_distinct(records), "slime existing proxy; swift/dense NON-FINAL GRAYBOX")

	_arrange_records_for_evidence(records)
	await _capture_context(context, SCREENSHOTS[2])
	(context.get("viewport") as SubViewport).size = Vector2i(960, 540)
	demo.call("_refresh_camera_for_viewport")
	await _capture_context(context, SCREENSHOTS[3])

	var dense_record: Dictionary = records[0] as Dictionary
	var dense_enemy: Node2D = dense_record.get("enemy") as Node2D
	var energy_before: int = int(demo.get("_energy"))
	demo.call("_on_enemy_died", dense_enemy)
	var energy_after_first: int = int(demo.get("_energy"))
	demo.call("_on_enemy_died", dense_enemy)
	_assert_result("Death resolves once and rewards from profile / 死亡仅结算一次且奖励读取配置", energy_after_first - energy_before == 10 and int(demo.get("_energy")) == energy_after_first, "energy=%d->%d->%d" % [energy_before, energy_after_first, int(demo.get("_energy"))])
	var generator: WaveSequenceGeneratorType = demo.get("_wave_generator") as WaveSequenceGeneratorType
	_assert_result("Duplicate and unknown resolved keys are rejected / 重复与未知结算键被拒绝", generator != null and not generator.mark_resolved(StringName(dense_record.get("wave_instance_key", &"")), WaveSequenceGeneratorType.RESOLUTION_DEATH) and not generator.mark_resolved(&"unknown_demo_enemy", WaveSequenceGeneratorType.RESOLUTION_LEAKED), "resolved=%d" % (generator.get_resolved_count() if generator != null else -1))
	_destroy_context(context)


func _validate_five_wave_victory() -> void:
	var context: Dictionary = await _create_demo_context(Vector2i(1536, 864))
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		_assert_result("Victory Demo context exists / 胜利Demo上下文存在", false, "Demo context creation failed")
		return
	_add_evidence_overlay(demo, "IMPLEMENTATION SMOKE / 实现侧自检\nWAVE 5 COMPLETE / 第5波已完成\nTEST VISUAL - NON-FINAL / 测试视觉 - 非最终")
	var sequences_valid: bool = true
	var last_spawn_not_complete: bool = true
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	var camera_position: Vector2 = camera.position
	var camera_zoom: Vector2 = camera.zoom
	for wave_index: int in range(5):
		demo.call("_start_next_wave")
		demo.call("_process_wave_spawning", 100.0)
		var records: Array = (demo.get("_enemy_records") as Array).duplicate()
		sequences_valid = sequences_valid and _record_profile_ids(records) == EXPECTED_WAVES[wave_index].get("ids")
		last_spawn_not_complete = last_spawn_not_complete and bool(demo.get("_wave_in_progress")) and not bool((demo.get("_wave_generator") as WaveSequenceGeneratorType).is_complete())
		for record_variant: Variant in records:
			var record: Dictionary = record_variant as Dictionary
			var enemy: Node2D = record.get("enemy") as Node2D
			demo.call("_on_enemy_died", enemy)
			demo.call("_resolve_enemy_record", record)
		demo.call("_check_wave_completion")
		await get_tree().process_frame
	_assert_result("Demo emits Wave 1-5 type order from resources / Demo按资源生成第1至5波类型顺序", sequences_valid, "counts=8/13/13/19/25")
	_assert_result("Each wave waits for explicit resolution after final spawn / 各波最后生成后仍等待明确结算", last_spawn_not_complete, "all five generators incomplete before resolution")
	_assert_result("Wave 5 resolution triggers Victory and 430 profile reward / 第5波结算触发胜利并获得430配置奖励", bool(demo.get("_is_victorious")) and not bool(demo.get("_is_failed")) and int(demo.get("_energy")) == 530, "victory=%s failed=%s energy=%d" % [bool(demo.get("_is_victorious")), bool(demo.get("_is_failed")), int(demo.get("_energy"))])
	_assert_result("Victory keeps fixed camera transform / 胜利流程保持固定相机", camera.position == camera_position and camera.zoom == camera_zoom, "position=%s zoom=%s" % [camera.position, camera.zoom])
	await _capture_context(context, SCREENSHOTS[4], SCREENSHOTS[5])
	_destroy_context(context)


func _validate_defeat_priority() -> void:
	var context: Dictionary = await _create_demo_context(Vector2i(1536, 864))
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	if demo == null:
		_assert_result("Defeat Demo context exists / 失败Demo上下文存在", false, "Demo context creation failed")
		return
	_add_evidence_overlay(demo, "IMPLEMENTATION SMOKE / 实现侧自检\nDEFEAT PRIORITY / 失败优先\nTEST VISUAL - NON-FINAL / 测试视觉 - 非最终")
	demo.set("_current_wave_index", 3)
	demo.call("_start_next_wave")
	demo.call("_process_wave_spawning", 100.0)
	var records: Array = (demo.get("_enemy_records") as Array).duplicate()
	for index: int in range(records.size() - 1):
		var record: Dictionary = records[index] as Dictionary
		demo.call("_on_enemy_died", record.get("enemy") as Node2D)
		demo.call("_resolve_enemy_record", record)
	var final_record: Dictionary = records[-1] as Dictionary
	var final_profile: EnemyProfile = final_record.get("profile") as EnemyProfile
	var hp_before_preparation: int = int(demo.get("_base_hp"))
	var armor_before_preparation: int = demo.get_base_current_armor()
	var final_damage: int = final_profile.base_damage if final_profile != null else 0
	var preparation_damage: int = maxi(hp_before_preparation + armor_before_preparation - final_damage, 0)
	demo.call("_apply_base_damage", preparation_damage)
	var hp_before_leak: int = int(demo.get("_base_hp"))
	var armor_before_leak: int = demo.get_base_current_armor()
	var preparation_is_nonlethal: bool = not bool(demo.get("_is_failed")) and hp_before_leak + armor_before_leak == final_damage
	demo.call("_on_enemy_reached_base", final_record)
	var hp_after_first: int = int(demo.get("_base_hp"))
	var armor_after_first: int = demo.get_base_current_armor()
	demo.call("_on_enemy_reached_base", final_record)
	_assert_result("Leak damage comes from profile and resolves once / 漏怪伤害读取配置且仅结算一次", final_profile != null and preparation_is_nonlethal and hp_before_leak + armor_before_leak - hp_after_first - armor_after_first == final_damage and int(demo.get("_base_hp")) == hp_after_first and demo.get_base_current_armor() == armor_after_first, "profile=%s prep hp=%d armor=%d damage=%d -> hp=%d armor=%d; leak hp=%d armor=%d -> hp=%d armor=%d" % [final_profile.enemy_id if final_profile != null else &"missing", hp_before_preparation, armor_before_preparation, preparation_damage, hp_before_leak, armor_before_leak, hp_before_leak, armor_before_leak, hp_after_first, armor_after_first])
	_assert_result("Base HP zero takes priority over final-wave Victory / 主城归零优先于末波胜利", bool(demo.get("_is_failed")) and not bool(demo.get("_is_victorious")) and int(demo.get("_base_hp")) == 0 and demo.get_base_current_armor() == 0 and not bool(demo.get("_wave_in_progress")), "failed=%s victory=%s hp=%d armor=%d" % [bool(demo.get("_is_failed")), bool(demo.get("_is_victorious")), int(demo.get("_base_hp")), demo.get_base_current_armor()])
	await _capture_context(context, SCREENSHOTS[6], SCREENSHOTS[7])
	_destroy_context(context)


func _record_profile_ids(records: Array) -> Array[StringName]:
	var ids: Array[StringName] = []
	for record_variant: Variant in records:
		var profile: EnemyProfile = (record_variant as Dictionary).get("profile") as EnemyProfile
		ids.append(profile.enemy_id if profile != null else &"missing")
	return ids


func _three_visuals_are_distinct(records: Array) -> bool:
	var colors: Dictionary = {}
	var graybox_labels: int = 0
	for record_variant: Variant in records:
		var record: Dictionary = record_variant as Dictionary
		var profile: EnemyProfile = record.get("profile") as EnemyProfile
		var enemy: Node2D = record.get("enemy") as Node2D
		if profile == null or enemy == null:
			continue
		colors[profile.enemy_id] = profile.visual_tint.to_html()
		if profile.visual_state == "non_final_graybox" and enemy.get_node_or_null("NonFinalGrayboxLabel") != null:
			graybox_labels += 1
	return colors.size() == 3 and graybox_labels >= 2


func _arrange_records_for_evidence(records: Array) -> void:
	var offsets: Array[float] = [1320.0, 1180.0, 1040.0, 900.0, 760.0, 620.0, 480.0, 1460.0, 1600.0, 1740.0, 1880.0, 2020.0, 2160.0]
	for index: int in range(mini(records.size(), offsets.size())):
		var record: Dictionary = records[index] as Dictionary
		var follow: PathFollow2D = record.get("follow") as PathFollow2D
		if follow != null:
			follow.progress = offsets[index]
			record["progress"] = follow.progress


func _create_demo_context(size: Vector2i) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "Batch3ADemoViewport"
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.world_2d = World2D.new()
	add_child(viewport)
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		viewport.queue_free()
		return {}
	viewport.add_child(demo)
	await _wait_frames(5)
	return {"viewport": viewport, "demo": demo}


func _destroy_context(context: Dictionary) -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()


func _add_evidence_overlay(demo: Node, text_value: String) -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "Batch3AEvidenceOverlay"
	layer.layer = 90
	demo.add_child(layer)
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -430.0
	panel.offset_top = 16.0
	panel.offset_right = -16.0
	panel.offset_bottom = 118.0
	layer.add_child(panel)
	var label: Label = Label.new()
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	panel.add_child(label)


func _capture_context(context: Dictionary, filename: String, companion_filename: String = "") -> void:
	var viewport: SubViewport = context.get("viewport") as SubViewport
	var demo: Ch01DemoScene = context.get("demo") as Ch01DemoScene
	var display_name: String = DisplayServer.get_name()
	var adapter_name: String = RenderingServer.get_video_adapter_name()
	if viewport == null or demo == null or OS.has_feature("headless") or display_name.to_lower() == "headless" or adapter_name.to_lower().contains("dummy"):
		_assert_result("Real viewport capture %s / 真实视口截图 %s" % [filename, filename], false, "display=%s adapter=%s" % [display_name, adapter_name])
		return
	demo.call("_refresh_camera_for_viewport")
	demo.call("_refresh_result_label_layout")
	await _wait_frames(8)
	var primary_capture: Dictionary = _capture_viewport_image(viewport, filename)
	var companion_capture: Dictionary = {}
	if not companion_filename.is_empty():
		var primary_size: Vector2i = viewport.size
		viewport.size = Vector2i(960, 540)
		demo.call("_refresh_camera_for_viewport")
		demo.call("_refresh_result_label_layout")
		await _wait_frames(8)
		companion_capture = _capture_viewport_image(viewport, companion_filename)
		viewport.size = primary_size
		demo.call("_refresh_camera_for_viewport")
		await _wait_frames(2)
	var valid: bool = bool(primary_capture.get("valid", false)) and (companion_filename.is_empty() or bool(companion_capture.get("valid", false)))
	_assert_result("Real viewport capture %s / 真实视口截图 %s" % [filename, filename], valid, "primary=%s companion=%s" % [primary_capture, companion_capture])


func _capture_viewport_image(viewport: SubViewport, filename: String) -> Dictionary:
	var texture: ViewportTexture = viewport.get_texture()
	var image: Image = texture.get_image() if texture != null else null
	var path: String = _output_dir.path_join(filename)
	var save_error: Error = image.save_png(path) if image != null and not image.is_empty() else ERR_CANT_CREATE
	var saved: Image = Image.load_from_file(path) if save_error == OK else null
	var valid: bool = saved != null and not saved.is_empty() and saved.get_size() == viewport.size
	if valid:
		_screenshots[filename] = {"path": path, "size": [viewport.size.x, viewport.size.y], "sha256": FileAccess.get_sha256(path)}
	return {"valid": valid, "path": path, "size": [viewport.size.x, viewport.size.y]}


func _get_function_body(source: String, declaration: String) -> String:
	var start: int = source.find(declaration)
	if start < 0:
		return ""
	var next_function: int = source.find("\nfunc ", start + declaration.length())
	return source.substr(start, next_function - start if next_function >= 0 else source.length() - start)


func _assert_result(name: String, passed: bool, evidence: String) -> void:
	var item: Dictionary = {"name": name, "passed": passed, "evidence": evidence}
	_results.append(item)
	if passed:
		_pass_count += 1
		_log_lines.append("PASS | %s | %s" % [name, evidence])
	else:
		_fail_count += 1
		_log_lines.append("FAIL | %s | %s" % [name, evidence])
	print("%s | %s | %s" % ["PASS" if passed else "FAIL", name, evidence])


func _finish() -> void:
	_metrics = {
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"display_server": DisplayServer.get_name(),
		"renderer": RenderingServer.get_video_adapter_name(),
		"tests": _pass_count + _fail_count,
		"pass": _pass_count,
		"fail": _fail_count,
		"implementation_smoke_only": true,
	}
	var evidence_ok: bool = _write_evidence()
	if not evidence_ok:
		_fail_count += 1
	print("CH01_ENEMY_WAVE_DEMO_INTEGRATION_03A tests=%d pass=%d fail=%d evidence=%s" % [_pass_count + _fail_count, _pass_count, _fail_count, evidence_ok])
	get_tree().quit(0 if _fail_count == 0 and evidence_ok else 1)


func _write_evidence() -> bool:
	var expected_screenshots_complete: bool = _screenshots.size() == SCREENSHOTS.size()
	var payload: Dictionary = {
		"task": "CH01-ENEMY-WAVE-DATA-01 Batch 3A",
		"scope": "implementation smoke; not independent acceptance",
		"metrics": _metrics,
		"results": _results,
		"screenshots": _screenshots,
		"boundaries": [
			"Proves the formal Demo consumes five WaveDefinition resources and profile-driven enemy values in this controlled implementation smoke.",
			"Does not prove 5-7 minute human pacing, economy balance, final enemy art, final audio/VFX, or final settlement experience.",
		],
	}
	var json_path: String = _output_dir.path_join("ch01_enemy_wave_demo_integration_03a_results.json")
	var log_path: String = _output_dir.path_join("ch01_enemy_wave_demo_integration_03a.log")
	var review_path: String = _output_dir.path_join("ch01_enemy_wave_demo_integration_03a_review.md")
	var json_ok: bool = _write_text(json_path, JSON.stringify(payload, "  "))
	var log_ok: bool = _write_text(log_path, "\n".join(_log_lines) + "\n")
	var review: String = "# Ch01 Enemy Wave Demo Integration 03A\n\n"
	review += "Status: implementation smoke only / 仅实现侧自检，不是独立验收。\n\n"
	review += "- Tests: %d pass / %d fail.\n" % [_pass_count, _fail_count]
	review += "- Godot: %s; display: %s; renderer: %s.\n" % [_metrics.get("godot_version"), _metrics.get("display_server"), _metrics.get("renderer")]
	review += "- Evidence target -> basis -> output: five-wave/profile runtime -> controlled formal Demo instances plus independent locked tables -> JSON/log/real viewport PNGs.\n"
	review += "- PASS proves runtime wiring in this implementation smoke. It does not prove human pacing, final balance, final art, final audio/VFX, or Batch 3B independent acceptance.\n"
	var review_ok: bool = _write_text(review_path, review)
	return expected_screenshots_complete and json_ok and log_ok and review_ok


func _write_text(path: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) == content


func _read_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARG_PREFIX):
			var raw: String = argument.trim_prefix(OUTPUT_ARG_PREFIX).strip_edges()
			return raw.simplify_path() if raw.is_absolute_path() else ProjectSettings.globalize_path(raw).simplify_path()
	return ""


func _wait_frames(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame

