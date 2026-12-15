extends Node

## Narrow B3.5 armor-only evidence fixture. It intentionally does not cover
## Pause/Resume, cooldowns, projectiles, terminal cleanup, or external regressions.

const TASK_ID: String = "CH01-B3-05A-ARMOR-ROOT-FIXTURE-IMPLEMENTATION-01"
const OUTPUT_ARGUMENT_PREFIX: String = "--ch01-b3-05a-output="
const DEMO_SCENE: PackedScene = preload("res://ch01_demo_scene.tscn")
const SLIME_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const SWIFT_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_swift_droplet_profile.tres")
const DENSE_PROFILE: EnemyProfile = preload("res://enemy_ch01_bilirubin_dense_cluster_profile.tres")
const VIEWPORT_SIZES: Array[Vector2i] = [Vector2i(1536, 864), Vector2i(960, 540)]
const HERO_DEPLOY_PROGRESS_PX: float = 420.0

var _fatal_harness_error: bool = false
var _results: Array[Dictionary] = []
var _output_directory: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_output_directory = _read_output_directory()
	await get_tree().process_frame
	await _run_and_exit()


func _run_and_exit() -> void:
	if _output_directory.is_empty():
		_fail_harness("Missing evidence output directory / 缺少证据输出目录", "The later GUI task must provide an explicit stable output directory.", "argument=%s" % OUTPUT_ARGUMENT_PREFIX)
		_finish()
		return
	for viewport_size: Vector2i in VIEWPORT_SIZES:
		await _validate_armor_case(viewport_size)
		if _fatal_harness_error:
			break
	_finish()


func _validate_armor_case(viewport_size: Vector2i) -> void:
	var context: Dictionary = await _create_context(viewport_size)
	if not _is_context_valid(context):
		await _cleanup_context(context)
		return
	var demo: Ch01DemoScene = context["demo"] as Ch01DemoScene
	var path: Path2D = context["path"] as Path2D
	var tower_manager: TowerManager = context["tower_manager"] as TowerManager
	var controller: HeroCardDemoController = context["controller"] as HeroCardDemoController
	if demo == null or path == null or path.curve == null or tower_manager == null or controller == null:
		_fail_harness("Armor case typed context failed / 护甲用例类型上下文失败", "All formal owners must be typed before creating evidence actors.", "size=%s" % viewport_size)
		await _cleanup_context(context)
		return
	var slime: EnemyCh01BilirubinSlime = await _spawn_enemy(demo, SLIME_PROFILE, 760.0, &"b3_05a_slime")
	var swift: EnemyCh01BilirubinSlime = await _spawn_enemy(demo, SWIFT_PROFILE, 840.0, &"b3_05a_swift")
	var dense: EnemyCh01BilirubinSlime = await _spawn_enemy(demo, DENSE_PROFILE, 920.0, &"b3_05a_dense")
	if slime == null or swift == null or dense == null:
		_fail_harness("Armor enemy setup failed / 护甲敌人装配失败", "The real Demo spawn path must create all three formal enemy owners.", "slime=%s swift=%s dense=%s" % [slime != null, swift != null, dense != null])
		await _cleanup_context(context)
		return
	var tower: AntibodyEmissionNode = tower_manager.create_tower(Vector2(620.0, 470.0)) as AntibodyEmissionNode
	if tower == null:
		_fail_harness("Armor tower setup failed / 护甲塔装配失败", "The real TowerManager must create a tower before checking its zero-armor presentation.", "position=(620,470)")
		await _cleanup_context(context)
		return
	var deployed: bool = _deploy_hero(controller, path.curve.sample_baked(HERO_DEPLOY_PROGRESS_PX))
	var hero: HeroCardGrayboxActor = controller.get_manager().get_hero() if controller.get_manager() != null else null
	if not deployed or hero == null:
		_fail_harness("Armor hero setup failed / 护甲英雄装配失败", "The formal successful deployment path must create the real Hero owner.", "deployed=%s hero=%s" % [deployed, hero != null])
		await _cleanup_context(context)
		return
	var core: Node2D = context["core"] as Node2D
	var core_bars: Ch01VitalBars = context["core_bars"] as Ch01VitalBars
	var slime_bars: Ch01VitalBars = slime.get_vital_bars()
	var swift_bars: Ch01VitalBars = swift.get_vital_bars()
	var dense_bars: Ch01VitalBars = dense.get_vital_bars()
	if not _preflight_armor_owners(core, core_bars, slime, slime_bars, swift, swift_bars, dense, dense_bars, tower, hero):
		await _cleanup_context(context)
		return
	var layout_valid: bool = _has_one_visible_armor_bar(core, core_bars) and _has_one_visible_armor_bar(swift, swift_bars) and _has_one_visible_armor_bar(dense, dense_bars) and _has_no_armor_bar(slime, slime_bars) and _count_vital_bars(tower) == 0 and _count_vital_bars(hero) == 0 and _bars_are_text_free(core_bars) and _bars_are_text_free(swift_bars) and _bars_are_text_free(dense_bars)
	_assert_result("Armor owners expose one bar / 护甲拥有者各显示一条护甲条", layout_valid, "Real owners and Ch01VitalBars descendants are sampled; the owner runtime state is independent from the bar node.", "size=%s core=%d slime=%d swift=%d dense=%d tower=%d hero=%d" % [viewport_size, _count_vital_bars(core), _count_vital_bars(slime), _count_vital_bars(swift), _count_vital_bars(dense), _count_vital_bars(tower), _count_vital_bars(hero)], "This does not prove final art quality; the later GUI task must inspect root-window originals.")
	if not layout_valid:
		_fail_harness("Armor layout prerequisite failed / 护甲布局前置失败", "A failed owner or visual-bar contract cannot continue to damage or capture evidence.", "size=%s" % viewport_size)
		await _cleanup_context(context)
		return
	if not await _capture_root_window(viewport_size, "armor_root_%dx%d.png" % [viewport_size.x, viewport_size.y]):
		await _cleanup_context(context)
		return
	var swift_armor_before: int = swift.get_current_armor()
	var swift_hp_before: int = swift.get_hp()
	if swift_armor_before <= 0 or swift_hp_before <= 0:
		_fail_harness("Swift armor prerequisite failed / 疾滴护甲前置失败", "The real Swift profile must begin with positive armor and health.", "armor=%d hp=%d" % [swift_armor_before, swift_hp_before])
		await _cleanup_context(context)
		return
	swift.take_damage(1)
	var swift_armor_only: bool = swift.get_current_armor() == swift_armor_before - 1 and swift.get_hp() == swift_hp_before and is_zero_approx(swift_bars.get_armor_ratio()) and is_equal_approx(swift_bars.get_health_ratio(), 1.0)
	_assert_result("Swift armor absorbs before health / 疾滴护甲先于生命承伤", swift_armor_only, "Live enemy current armor and HP are sampled before the visual ratios.", "armor=%d->%d hp=%d->%d" % [swift_armor_before, swift.get_current_armor(), swift_hp_before, swift.get_hp()], "This does not introduce recovery, mitigation, or damage types.")
	if not swift_armor_only:
		_fail_harness("Swift armor settlement failed / 疾滴护甲结算失败", "The armor-only case stops after a runtime and visual mismatch.", "size=%s" % viewport_size)
		await _cleanup_context(context)
		return
	var core_armor_before: int = demo.get_base_current_armor()
	var core_hp_before: int = _read_base_hp(demo)
	if core_armor_before <= 0 or core_hp_before <= 1:
		_fail_harness("Core overflow prerequisite failed / 主城溢出前置失败", "The real Core must begin with positive armor and enough health for one overflow point.", "armor=%d hp=%d" % [core_armor_before, core_hp_before])
		await _cleanup_context(context)
		return
	demo.call("_apply_base_damage", core_armor_before + 1)
	var core_overflow: bool = demo.get_base_current_armor() == 0 and _read_base_hp(demo) == core_hp_before - 1 and is_zero_approx(core_bars.get_armor_ratio()) and is_equal_approx(core_bars.get_health_ratio(), float(core_hp_before - 1) / float(core_hp_before))
	_assert_result("Core armor overflows into health / 主城护甲耗尽后同击溢出生命", core_overflow, "The real core current armor and Demo HP are sampled independently from the bar ratio.", "armor=%d->%d hp=%d->%d" % [core_armor_before, demo.get_base_current_armor(), core_hp_before, _read_base_hp(demo)], "This does not prove base leak or Victory/Defeat lifecycle behavior.")
	if not core_overflow:
		_fail_harness("Core overflow settlement failed / 主城溢出结算失败", "The armor-only case stops after a runtime and visual mismatch.", "size=%s" % viewport_size)
		await _cleanup_context(context)
		return
	await _cleanup_context(context)


func _create_context(viewport_size: Vector2i) -> Dictionary:
	var window: Window = get_window()
	if window == null:
		_fail_harness("Root Window is missing / 根窗口缺失", "This fixture only accepts the actual root Window.", "size=%s" % viewport_size)
		return _invalid_context("missing root Window")
	window.size = viewport_size
	await RenderingServer.frame_post_draw
	var root_size: Vector2i = Vector2i(get_viewport().get_visible_rect().size.round())
	if window.size != viewport_size or root_size != viewport_size:
		_fail_harness("Root Window size mismatch / 根窗口尺寸不匹配", "Each evidence size requires an actual root Window at the requested dimensions.", "window=%s root=%s expected=%s" % [window.size, root_size, viewport_size])
		return _invalid_context("root Window size mismatch")
	var demo: Ch01DemoScene = DEMO_SCENE.instantiate() as Ch01DemoScene
	if demo == null:
		_fail_harness("Demo instantiation failed / Demo实例化失败", "The fixture requires the formal Demo scene.", "scene=res://ch01_demo_scene.tscn")
		return _invalid_context("demo instantiation failed")
	add_child(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	return _preflight_demo_context(demo, viewport_size)


func _preflight_demo_context(demo: Ch01DemoScene, viewport_size: Vector2i) -> Dictionary:
	if demo == null or not is_instance_valid(demo):
		_fail_harness("Demo context is invalid / Demo上下文无效", "The formal Demo must exist before any dynamic access.", "size=%s" % viewport_size)
		return _invalid_context("invalid demo")
	var required_properties: Array[Dictionary] = [
		{"name": &"_runtime_initialized", "type": TYPE_BOOL},
		{"name": &"_tower_manager", "type": TYPE_OBJECT},
		{"name": &"_hero_card_controller", "type": TYPE_OBJECT},
		{"name": &"_lotus_core", "type": TYPE_OBJECT},
		{"name": &"_base_vital_bars", "type": TYPE_OBJECT},
		{"name": &"_main_camera", "type": TYPE_OBJECT},
		{"name": &"_base_hp", "type": TYPE_INT},
	]
	for property_spec: Dictionary in required_properties:
		if not _has_property_type(demo, property_spec["name"], int(property_spec["type"])):
			_fail_harness("Demo property preflight failed / Demo属性预检失败", "Every dynamic property is reflected before it is read.", "property=%s" % property_spec["name"])
			return _invalid_context("missing property")
	var required_methods: Array[Dictionary] = [
		{"name": &"_build_enemy_path", "arguments": 0},
		{"name": &"_spawn_enemy", "arguments": 3},
		{"name": &"_apply_base_damage", "arguments": 1},
		{"name": &"get_base_current_armor", "arguments": 0},
	]
	for method_spec: Dictionary in required_methods:
		if not _has_method_arity(demo, method_spec["name"], int(method_spec["arguments"])):
			_fail_harness("Demo method preflight failed / Demo方法预检失败", "Every string-dispatched Demo method is reflected before invocation.", "method=%s" % method_spec["name"])
			return _invalid_context("missing method")
	if not bool(demo.get("_runtime_initialized")):
		_fail_harness("Demo runtime did not initialize / Demo运行时未初始化", "Armor evidence requires the real configured run owners.", "size=%s" % viewport_size)
		return _invalid_context("runtime not initialized")
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	var tower_manager: TowerManager = demo.get("_tower_manager") as TowerManager
	var controller: HeroCardDemoController = demo.get("_hero_card_controller") as HeroCardDemoController
	var core: Node2D = demo.get("_lotus_core") as Node2D
	var core_bars: Ch01VitalBars = demo.get("_base_vital_bars") as Ch01VitalBars
	var camera: Camera2D = demo.get("_main_camera") as Camera2D
	if path == null or path.curve == null or path.curve.get_baked_length() <= 0.0 or tower_manager == null or controller == null or core == null or core_bars == null or camera == null or not _is_finite_vector2(camera.position) or not _is_finite_vector2(camera.zoom):
		_fail_harness("Demo owner preflight failed / Demo所有者预检失败", "Path, owners, bars, and fixed camera must be concrete before mutations.", "path=%s tower=%s controller=%s core=%s bars=%s camera=%s" % [path != null, tower_manager != null, controller != null, core != null, core_bars != null, camera != null])
		return _invalid_context("typed owner preflight failed")
	return {"valid": true, "error": "", "demo": demo, "path": path, "tower_manager": tower_manager, "controller": controller, "core": core, "core_bars": core_bars, "camera": camera}


func _spawn_enemy(demo: Ch01DemoScene, profile: EnemyProfile, progress_px: float, key: StringName) -> EnemyCh01BilirubinSlime:
	if demo == null or profile == null or not profile.is_valid() or progress_px < 0.0 or key.is_empty():
		_fail_harness("Enemy spawn input failed / 敌人生成输入失败", "Armor owners require valid formal profiles and a non-empty wave key.", "profile=%s progress=%.3f key=%s" % [profile != null, progress_px, key])
		return null
	var path: Path2D = demo.call("_build_enemy_path") as Path2D
	if path == null or path.curve == null or path.curve.get_baked_length() <= progress_px:
		_fail_harness("Enemy spawn path failed / 敌人生成路径失败", "The requested evidence progress must lie on the real ordered path.", "progress=%.3f" % progress_px)
		return null
	var ratio: float = progress_px / path.curve.get_baked_length()
	var enemy: EnemyCh01BilirubinSlime = demo.call("_spawn_enemy", ratio, profile, key) as EnemyCh01BilirubinSlime
	await get_tree().process_frame
	if enemy == null or not is_instance_valid(enemy):
		_fail_harness("Enemy spawn returned invalid owner / 敌人生成返回无效所有者", "The real Demo spawn chain must return a live enemy owner.", "key=%s" % key)
		return null
	return enemy


func _deploy_hero(controller: HeroCardDemoController, anchor: Vector2) -> bool:
	if controller == null or not _is_finite_vector2(anchor):
		_fail_harness("Hero deployment preflight failed / 英雄部署预检失败", "The formal controller and a finite path anchor are required.", "controller=%s anchor=%s" % [controller != null, anchor])
		return false
	var preview: HeroCardPlacementResult = controller.preview_deploy(anchor)
	if preview == null or not preview.allowed:
		_fail_harness("Hero placement was not legal / 英雄部署位置不合法", "The fixture must use the formal placement result, never a forced owner.", "anchor=%s" % anchor)
		return false
	return controller.begin_deploy() and controller.confirm_deploy(preview)


func _preflight_armor_owners(core: Node2D, core_bars: Ch01VitalBars, slime: EnemyCh01BilirubinSlime, slime_bars: Ch01VitalBars, swift: EnemyCh01BilirubinSlime, swift_bars: Ch01VitalBars, dense: EnemyCh01BilirubinSlime, dense_bars: Ch01VitalBars, tower: AntibodyEmissionNode, hero: HeroCardGrayboxActor) -> bool:
	if core == null or core_bars == null or slime == null or slime_bars == null or swift == null or swift_bars == null or dense == null or dense_bars == null or tower == null or hero == null:
		_fail_harness("Armor owner preflight failed / 护甲所有者预检失败", "Every owner and bar reference must be concrete before reading armor state.", "core=%s slime=%s swift=%s dense=%s tower=%s hero=%s" % [core != null, slime != null, swift != null, dense != null, tower != null, hero != null])
		return false
	if not _has_method_arity(swift, &"get_current_armor", 0) or not _has_method_arity(swift, &"get_hp", 0) or not _has_method_arity(swift, &"take_damage", 1) or not _has_method_arity(slime, &"get_vital_bars", 0) or not _has_method_arity(core_bars, &"has_armor_bar", 0) or not _has_method_arity(core_bars, &"get_armor_ratio", 0) or not _has_method_arity(core_bars, &"get_health_ratio", 0):
		_fail_harness("Armor interface preflight failed / 护甲接口预检失败", "Every method used by the armor case is reflected before it is called.", "owner interfaces")
		return false
	return true


func _has_one_visible_armor_bar(owner: Node, bars: Ch01VitalBars) -> bool:
	return owner != null and bars != null and _count_vital_bars(owner) == 1 and bars.visible and bars.has_armor_bar()


func _has_no_armor_bar(owner: Node, bars: Ch01VitalBars) -> bool:
	return owner != null and bars != null and _count_vital_bars(owner) == 1 and bars.visible and not bars.has_armor_bar()


func _bars_are_text_free(bars: Ch01VitalBars) -> bool:
	if bars == null:
		return false
	return _count_label_descendants(bars) == 0


func _count_vital_bars(owner: Node) -> int:
	if owner == null:
		return 0
	var count: int = 0
	for node: Node in owner.find_children("*", "Ch01VitalBars", true, false):
		if node is Ch01VitalBars:
			count += 1
	return count


func _count_label_descendants(owner: Node) -> int:
	if owner == null:
		return 0
	var count: int = 0
	for node: Node in owner.find_children("*", "Label", true, false):
		if node is Label:
			count += 1
	return count


func _read_base_hp(demo: Ch01DemoScene) -> int:
	if demo == null or not _has_property_type(demo, &"_base_hp", TYPE_INT):
		_fail_harness("Core HP property preflight failed / 主城生命属性预检失败", "Core overflow requires the real Demo runtime HP property.", "property=_base_hp")
		return 0
	var hp: Variant = demo.get("_base_hp")
	if typeof(hp) != TYPE_INT or int(hp) <= 0:
		_fail_harness("Core HP sample failed / 主城生命采样失败", "Core overflow accepts only a positive integer runtime HP sample.", "type=%d value=%s" % [typeof(hp), hp])
		return 0
	return int(hp)


func _capture_root_window(viewport_size: Vector2i, filename: String) -> bool:
	var window: Window = get_window()
	if window == null or _output_directory.is_empty() or filename.is_empty():
		_fail_harness("Root capture preflight failed / 根窗口捕获预检失败", "Evidence capture requires a root Window, stable output directory, and filename.", "window=%s output=%s filename=%s" % [window != null, _output_directory, filename])
		return false
	if window.size != viewport_size or Vector2i(get_viewport().get_visible_rect().size.round()) != viewport_size:
		_fail_harness("Root capture size failed / 根窗口捕获尺寸失败", "The actual root Window must retain the requested evidence size.", "window=%s expected=%s" % [window.size, viewport_size])
		return false
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != viewport_size:
		_fail_harness("Root capture image failed / 根窗口捕获图像失败", "Only a non-empty actual root-Window image at the requested size is accepted.", "image=%s size=%s expected=%s" % [image != null, image.get_size() if image != null else Vector2i.ZERO, viewport_size])
		return false
	var output_path: String = _output_directory.path_join(filename)
	if image.save_png(output_path) != OK:
		_fail_harness("Root capture save failed / 根窗口捕获保存失败", "The raw root-Window PNG must be written to the stable evidence directory.", "path=%s" % output_path)
		return false
	var reread: Image = Image.load_from_file(output_path)
	if reread == null or reread.is_empty() or reread.get_size() != viewport_size:
		_fail_harness("Root capture read-back failed / 根窗口捕获回读失败", "The saved original must reopen at the requested size.", "path=%s" % output_path)
		return false
	_assert_result("Root Window image captured / 根窗口原图已捕获", true, "The root Window image is saved and reopened at the requested size.", "path=%s size=%s" % [output_path, viewport_size], "This fixture preparation does not itself run GUI evidence.")
	return true


func _has_property_type(object: Object, property_name: StringName, expected_type: int) -> bool:
	if object == null or property_name.is_empty():
		return false
	for property_spec: Dictionary in object.get_property_list():
		if StringName(property_spec.get("name", "")) == property_name:
			return int(property_spec.get("type", TYPE_NIL)) == expected_type
	return false


func _has_method_arity(object: Object, method_name: StringName, expected_arguments: int) -> bool:
	if object == null or method_name.is_empty():
		return false
	for method_spec: Dictionary in object.get_method_list():
		if StringName(method_spec.get("name", "")) == method_name:
			var arguments: Array = method_spec.get("args", []) as Array
			return arguments.size() == expected_arguments
	return false


func _is_finite_vector2(value: Vector2) -> bool:
	return is_finite(value.x) and is_finite(value.y)


func _is_context_valid(context: Dictionary) -> bool:
	return bool(context.get("valid", false)) and not _fatal_harness_error


func _invalid_context(error_text: String) -> Dictionary:
	return {"valid": false, "error": error_text}


func _cleanup_context(context: Dictionary) -> void:
	var demo: Node = context.get("demo") as Node
	if demo != null and is_instance_valid(demo):
		demo.queue_free()
		await get_tree().process_frame


func _read_output_directory() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARGUMENT_PREFIX):
			var directory: String = argument.trim_prefix(OUTPUT_ARGUMENT_PREFIX)
			if not directory.is_empty() and DirAccess.dir_exists_absolute(directory):
				return directory
	return ""


func _assert_result(title: String, passed: bool, basis: String, detail: String, not_proven: String) -> void:
	_results.append({"title": title, "passed": passed, "basis": basis, "detail": detail, "not_proven": not_proven})
	if not passed:
		_fail_harness(title, basis, detail)


func _fail_harness(title: String, basis: String, detail: String) -> void:
	_fatal_harness_error = true
	push_error("%s | %s | %s" % [title, basis, detail])


func _finish() -> void:
	var failures: int = 0
	for result: Dictionary in _results:
		if not bool(result.get("passed", false)):
			failures += 1
	print("%s results=%d failures=%d fatal=%s" % [TASK_ID, _results.size(), failures, _fatal_harness_error])
	get_tree().quit(1 if _fatal_harness_error or failures > 0 else 0)

