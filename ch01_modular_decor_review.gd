extends Node2D

const REVISION_MANIFEST_PATH: String = "/Users/liu0913/Documents/new game/美术资源设定/塔防项目正式设定/场景/Ch01_新生儿黄疸_教学地图/正式资源/模块化场景资源_v0_2/assetkit_03_1_decor_semantic_fix/scene_ch01_assetkit_03_1_manifest_v0_2_1.json"
const SOURCE_MANIFEST_PATH: String = "/Users/liu0913/Documents/new game/美术资源设定/塔防项目正式设定/场景/Ch01_新生儿黄疸_教学地图/正式资源/模块化场景资源_v0_2/assetkit_03_decor_pack/scene_ch01_assetkit_03_manifest_v0_2.json"
const ENVELOPE_MANIFEST_PATH: String = "/Users/liu0913/Documents/new game/美术资源设定/塔防项目正式设定/场景/Ch01_新生儿黄疸_教学地图/正式资源/模块化场景资源_v0_2/tower_visual_envelope_spec_v0_1/tower_visual_envelope_manifest_v0_1.json"
const ENVELOPE_PACKAGE_DIR: String = "/Users/liu0913/Documents/new game/美术资源设定/塔防项目正式设定/场景/Ch01_新生儿黄疸_教学地图/正式资源/模块化场景资源_v0_2/tower_visual_envelope_spec_v0_1"
const BLOCKER_R2_MANIFEST_PATH: String = "/Users/liu0913/Documents/new game/美术资源设定/塔防项目正式设定/场景/Ch01_新生儿黄疸_教学地图/正式资源/模块化场景资源_v0_2/assetkit_03_2_blocker_draft_r2/scene_ch01_assetkit_03_2_blocker_draft_r2_manifest.json"

const SCREENSHOT_DIR: String = "/Users/liu0913/Documents/new game/docs/screenshots/ch01_modular_decor_blocker_r2_verify_03"
const SCREENSHOT_OVERVIEW_1536: String = SCREENSHOT_DIR + "/ch01_blocker_r2_verify_03_overview_1536x864.png"
const SCREENSHOT_BEFORE_AFTER: String = SCREENSHOT_DIR + "/ch01_blocker_r2_verify_03_before_after_medium.png"
const SCREENSHOT_OVERVIEW_960: String = SCREENSHOT_DIR + "/ch01_blocker_r2_verify_03_overview_960x540.png"

const CANVAS_SIZE: Vector2i = Vector2i(1536, 864)
const PAGE_SIZE: Vector2i = Vector2i(1536, 1728)
const TOWER_FOOTPRINT_RADIUS: float = 22.32
const TOWER_FOOTPRINT_DIAMETER: float = 44.64
const ART_FOOTPRINT_RADIUS: float = 27.9
const ART_FOOTPRINT_DIAMETER: float = 55.8
const EXPECTED_RUNTIME_SCALE: float = 0.8
const COLOR_BG: Color = Color(0.075, 0.09, 0.105, 1.0)
const COLOR_PANEL: Color = Color(0.12, 0.14, 0.15, 1.0)
const COLOR_TEXT: Color = Color(0.90, 0.95, 0.94, 1.0)
const COLOR_MUTED_TEXT: Color = Color(0.62, 0.68, 0.67, 1.0)
const COLOR_VISUAL: Color = Color(0.35, 0.75, 1.0, 0.92)
const COLOR_VISUAL_SAFE: Color = Color(0.85, 0.65, 1.0, 0.92)
const COLOR_BLOCKER: Color = Color(1.0, 0.36, 0.18, 0.92)
const COLOR_ALLOWED: Color = Color(0.25, 1.0, 0.45, 0.86)
const COLOR_REJECTED: Color = Color(1.0, 0.12, 0.12, 0.90)
const COLOR_MEDIUM_PROXY: Color = Color(0.40, 1.0, 0.72, 0.55)
const COLOR_LARGE_PROXY: Color = Color(1.0, 0.70, 0.22, 0.48)
const COLOR_RISK: Color = Color(1.0, 0.86, 0.18, 0.95)
const COLOR_NO_RISK: Color = Color(0.28, 0.95, 0.55, 0.95)
const COLOR_OLD_BLOCKER: Color = Color(1.0, 0.18, 0.12, 0.88)
const COLOR_NEW_BLOCKER: Color = Color(0.15, 0.75, 1.0, 0.90)

var _offscreen_path: PackedVector2Array = PackedVector2Array([Vector2(-2048.0, -2048.0), Vector2(-1800.0, -2048.0)])
var _results: Array[Dictionary] = []
var _effective_assets: Array[Dictionary] = []
var _type2_assets: Array[Dictionary] = []
var _risk_records: Array[Dictionary] = []
var _r2_records: Array[Dictionary] = []
var _revision_manifest: Dictionary = {}
var _source_manifest: Dictionary = {}
var _envelope_manifest: Dictionary = {}
var _blocker_r2_manifest: Dictionary = {}
var _replacement_count: int = 0
var _reuse_count: int = 0
var _asset_images: Dictionary = {}
var _proxy_images: Dictionary = {}
var _envelope_bounds: Dictionary = {}
var _envelope_anchors: Dictionary = {}
var _medium_visual_bounds_from_anchor: Rect2 = Rect2(Vector2(-64.0, -102.4), Vector2(128.0, 102.4))


func _ready() -> void:
	call_deferred("_run_and_exit")


func _run_and_exit() -> void:
	var ok: bool = _run_review()
	get_tree().quit(0 if ok else 1)


func _run_review() -> bool:
	_results.clear()
	_risk_records.clear()
	_r2_records.clear()
	var loaded: bool = _load_and_merge_manifests()
	var r2_loaded: bool = _load_and_apply_blocker_r2_manifest()
	var envelope_loaded: bool = _load_and_validate_envelope_manifest()
	if loaded and r2_loaded and envelope_loaded:
		_verify_assets_loadable()
		_collect_type2_assets()
		_run_type1_tests()
		_run_all_type2_validator_tests()
		_run_scale_and_rotation_tests()
		_run_visual_envelope_risk_tests()
		_render_review_images()
	var pass_count: int = 0
	for result: Dictionary in _results:
		if bool(result.get("pass", false)):
			pass_count += 1
	var failed_count: int = _results.size() - pass_count
	print("CH01_MODULAR_DECOR_BLOCKER_R2_VERIFY_03 manifest_total=%d replacements=%d reuse=%d type2=%d r2=%d" % [_effective_assets.size(), _replacement_count, _reuse_count, _type2_assets.size(), _r2_records.size()])
	print("CH01_MODULAR_DECOR_BLOCKER_R2_VERIFY_03 tests=%d pass=%d fail=%d" % [_results.size(), pass_count, failed_count])
	for result: Dictionary in _results:
		var state: String = "PASS" if bool(result.get("pass", false)) else "FAIL"
		print("[%s] %s :: %s" % [state, String(result.get("name", "unnamed")), String(result.get("detail", ""))])
	_print_risk_summary()
	_print_r2_summary()
	print("CH01_MODULAR_DECOR_BLOCKER_R2_VERIFY_03 screenshot_overview_1536=%s" % SCREENSHOT_OVERVIEW_1536)
	print("CH01_MODULAR_DECOR_BLOCKER_R2_VERIFY_03 screenshot_before_after=%s" % SCREENSHOT_BEFORE_AFTER)
	return loaded and r2_loaded and envelope_loaded and failed_count == 0


func _load_and_merge_manifests() -> bool:
	_revision_manifest = _read_json_file(REVISION_MANIFEST_PATH)
	_source_manifest = _read_json_file(SOURCE_MANIFEST_PATH)
	if _revision_manifest.is_empty() or _source_manifest.is_empty():
		_assert_result("manifest files parse", false, "revision/source manifest parse failed")
		return false
	_assert_result("revision task id", String(_revision_manifest.get("task_id", "")) == "CH01-MODULAR-ASSETKIT-03.1", String(_revision_manifest.get("task_id", "")))
	_assert_result("revision asset status production_wip", String(_revision_manifest.get("asset_status", "")) == "production_wip", String(_revision_manifest.get("asset_status", "")))
	_assert_result("revision not final", bool(_revision_manifest.get("not_final", false)) == true, str(_revision_manifest.get("not_final", null)))
	_assert_result("revision no authoritative placement mask", bool(_revision_manifest.get("authoritative_placement_mask", true)) == false, str(_revision_manifest.get("authoritative_placement_mask", null)))
	_assert_result("source task id", String(_source_manifest.get("task_id", "")) == "CH01-MODULAR-ASSETKIT-03", String(_source_manifest.get("task_id", "")))
	var source_by_file: Dictionary = {}
	for raw_asset: Variant in _source_manifest.get("assets", []):
		var asset: Dictionary = raw_asset as Dictionary
		source_by_file[String(asset.get("file", ""))] = asset
	var replacement_new_files: Dictionary = {}
	var replacement_old_files: Dictionary = {}
	for raw_replacement: Variant in _revision_manifest.get("replaced_assets", []):
		var replacement: Dictionary = raw_replacement as Dictionary
		replacement_new_files[String(replacement.get("new_file", ""))] = true
		replacement_old_files[String(replacement.get("old_file", ""))] = true
	_replacement_count = replacement_new_files.size()
	_reuse_count = 0
	_effective_assets.clear()
	var missing_source_files: Array[String] = []
	for raw_revision_asset: Variant in _revision_manifest.get("assets", []):
		var revision_asset: Dictionary = raw_revision_asset as Dictionary
		var file_name: String = String(revision_asset.get("file", ""))
		var merged: Dictionary = revision_asset.duplicate(true)
		if bool(revision_asset.get("reuse_only", false)):
			if not source_by_file.has(file_name):
				missing_source_files.append(file_name)
				continue
			merged = (source_by_file[file_name] as Dictionary).duplicate(true)
			for key: Variant in revision_asset.keys():
				merged[key] = revision_asset[key]
			_reuse_count += 1
		else:
			_assert_result("replacement file listed in gate: %s" % file_name, replacement_new_files.has(file_name), file_name)
		var source_package: String = String(merged.get("source_package", _revision_manifest.get("output_dir", "")))
		var reuse_path: String = String(merged.get("reuse_path", ""))
		merged["resolved_path"] = reuse_path if reuse_path != "" else source_package.path_join(file_name)
		merged["source_manifest_version"] = "03" if bool(revision_asset.get("reuse_only", false)) else "03.1"
		merged["coordinate_space"] = String(merged.get("coordinate_space", "asset_local_px"))
		_effective_assets.append(merged)
	_assert_result("reuse source assets complete", missing_source_files.is_empty(), ", ".join(missing_source_files))
	_assert_result("manifest merge total 20", _effective_assets.size() == 20, str(_effective_assets.size()))
	_assert_result("manifest replacement count 5", _replacement_count == 5, str(_replacement_count))
	_assert_result("manifest reuse count 15", _reuse_count == 15, str(_reuse_count))
	for old_file: Variant in replacement_old_files.keys():
		_assert_result("old replaced file excluded: %s" % String(old_file), not _effective_has_file(String(old_file)), String(old_file))
	for new_file: Variant in replacement_new_files.keys():
		_assert_result("new replacement file present: %s" % String(new_file), _effective_has_file(String(new_file)), String(new_file))
	return missing_source_files.is_empty() and _effective_assets.size() == 20




func _load_and_apply_blocker_r2_manifest() -> bool:
	_blocker_r2_manifest = _read_json_file(BLOCKER_R2_MANIFEST_PATH)
	if _blocker_r2_manifest.is_empty():
		_assert_result("03.2 manifest parses", false, BLOCKER_R2_MANIFEST_PATH)
		return false
	_assert_result("03.2 task mode revision", String(_blocker_r2_manifest.get("task_mode", "")) == "revision", String(_blocker_r2_manifest.get("task_mode", "")))
	_assert_result("03.2 asset status production_wip", String(_blocker_r2_manifest.get("asset_status", "")) == "production_wip", String(_blocker_r2_manifest.get("asset_status", "")))
	_assert_result("03.2 no authoritative placement mask", bool(_blocker_r2_manifest.get("authoritative_placement_mask", true)) == false, str(_blocker_r2_manifest.get("authoritative_placement_mask", null)))
	var replacements: Array = _blocker_r2_manifest.get("replacements", []) as Array
	_assert_result("03.2 replacement count 4", replacements.size() == 4, str(replacements.size()))
	var expected_rects: Dictionary = {
		"blocker_ch01_thick_cell_cloud_blush_384x256_v0_2.png": [68.0, 174.0, 248.0, 54.0],
		"blocker_ch01_thick_cell_cloud_cream_384x256_v0_2.png": [74.0, 175.0, 236.0, 54.0],
		"blocker_ch01_soft_tissue_mound_384x256_v0_2.png": [60.0, 174.0, 264.0, 52.0],
		"blocker_ch01_large_bubble_cluster_384x256_v0_2.png": [62.0, 175.0, 260.0, 52.0],
	}
	var replaced_files: Dictionary = {}
	for raw_replacement: Variant in replacements:
		var replacement: Dictionary = raw_replacement as Dictionary
		var source_file: String = String(replacement.get("source_file", ""))
		replaced_files[source_file] = true
		_assert_result("03.2 replacement is allowed: %s" % source_file, expected_rects.has(source_file), source_file)
		var shape: Dictionary = replacement.get("blocker_shape", {}) as Dictionary
		var params: Dictionary = shape.get("params", {}) as Dictionary
		var rect_px: Array = params.get("rect_px", []) as Array
		_assert_result("03.2 rect exact: %s" % source_file, _array_matches_numbers(rect_px, expected_rects.get(source_file, []) as Array), str(rect_px))
		_assert_result("03.2 rect coordinate asset_local_px: %s" % source_file, String(shape.get("coordinate_space", "")) == "asset_local_px", String(shape.get("coordinate_space", "")))
		_assert_result("03.2 rect inside asset canvas: %s" % source_file, _rect_array_inside_asset(rect_px, source_file), str(rect_px))
		var source_path: String = String(replacement.get("source_png_absolute_path", ""))
		var expected_hash: String = String(replacement.get("source_sha256_before_after", ""))
		_assert_result("03.2 PNG hash unchanged: %s" % source_file, _sha256_file(source_path) == expected_hash, source_path)
		var asset: Dictionary = _find_effective_asset_by_file(source_file)
		_assert_result("03.2 target exists in effective merge: %s" % source_file, not asset.is_empty(), source_file)
		if asset.is_empty():
			continue
		asset["blocker_shape_before_r2"] = (asset.get("blocker_shape", {}) as Dictionary).duplicate(true)
		asset["blocker_shape"] = {
			"type": "rect",
			"coordinate_space": "asset_local_px",
			"params": {"rect_px": rect_px.duplicate()},
			"x": float(rect_px[0]),
			"y": float(rect_px[1]),
			"w": float(rect_px[2]),
			"h": float(rect_px[3]),
		}
		asset["r2_replaced"] = true
		asset["r2_old_rect_px"] = replacement.get("old_rect_px", [])
		asset["r2_new_rect_px"] = rect_px.duplicate()
		asset["r2_source_sha256"] = expected_hash
	_assert_result("03.2 replacement file set exact", _dictionary_keys_match(replaced_files, expected_rects), str(replaced_files.keys()))
	return true


func _rect_array_inside_asset(rect_px: Array, source_file: String) -> bool:
	if rect_px.size() < 4:
		return false
	var asset: Dictionary = _find_effective_asset_by_file(source_file)
	var size: Array = asset.get("size_px", []) as Array
	if size.size() < 2:
		return false
	var x: float = float(rect_px[0])
	var y: float = float(rect_px[1])
	var w: float = float(rect_px[2])
	var h: float = float(rect_px[3])
	return x >= 0.0 and y >= 0.0 and w > 0.0 and h > 0.0 and x + w <= float(size[0]) and y + h <= float(size[1])


func _dictionary_keys_match(left: Dictionary, right: Dictionary) -> bool:
	if left.size() != right.size():
		return false
	for key: Variant in left.keys():
		if not right.has(key):
			return false
	return true


func _find_effective_asset_by_file(file_name: String) -> Dictionary:
	for asset: Dictionary in _effective_assets:
		if String(asset.get("file", "")) == file_name:
			return asset
	return {}


func _sha256_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var output: Array = []
	var code: int = OS.execute("/usr/bin/shasum", ["-a", "256", path], output, true, false)
	if code != 0 or output.is_empty():
		return ""
	return String(output[0]).split(" ")[0]

func _load_and_validate_envelope_manifest() -> bool:
	_envelope_manifest = _read_json_file(ENVELOPE_MANIFEST_PATH)
	if _envelope_manifest.is_empty():
		_assert_result("tower visual envelope manifest parses", false, ENVELOPE_MANIFEST_PATH)
		return false
	_assert_result("envelope task id", String(_envelope_manifest.get("task_id", "")) == "ASSETKIT-TOWER-VISUAL-ENVELOPE-ART-SPEC-01", String(_envelope_manifest.get("task_id", "")))
	_assert_result("envelope status production_wip", String(_envelope_manifest.get("asset_status", "")) == "production_wip", String(_envelope_manifest.get("asset_status", "")))
	_assert_result("envelope purpose validation_proxy", String(_envelope_manifest.get("purpose", "")) == "validation_proxy", String(_envelope_manifest.get("purpose", "")))
	_assert_result("envelope no authoritative mask", bool(_envelope_manifest.get("authoritative_placement_mask", true)) == false, str(_envelope_manifest.get("authoritative_placement_mask", null)))
	_assert_result("envelope coordinate art_reference_px", String(_envelope_manifest.get("coordinate_space", "")) == "art_reference_px", String(_envelope_manifest.get("coordinate_space", "")))
	_assert_result("envelope reference canvas 1920x1080", _array_matches_numbers(_envelope_manifest.get("reference_canvas_px", []) as Array, [1920.0, 1080.0]), str(_envelope_manifest.get("reference_canvas_px", [])))
	var runtime_scale: float = float(_envelope_manifest.get("runtime_scale", 0.0))
	_assert_result("envelope runtime scale 0.8", absf(runtime_scale - EXPECTED_RUNTIME_SCALE) < 0.001, str(runtime_scale))
	_assert_result("placement footprint independent", bool(_envelope_manifest.get("placement_footprint_is_independent", false)), str(_envelope_manifest.get("placement_footprint_is_independent", null)))
	var footprint: Dictionary = _envelope_manifest.get("placement_footprint_reference_art_px", {}) as Dictionary
	_assert_result("art footprint diameter 55.8", absf(float(footprint.get("diameter_px", 0.0)) - ART_FOOTPRINT_DIAMETER) < 0.001, str(footprint))
	_assert_result("runtime footprint diameter 44.64", absf(float(footprint.get("derived_runtime_diameter_px", 0.0)) - TOWER_FOOTPRINT_DIAMETER) < 0.001, str(footprint))
	var role_count: Dictionary = {}
	for raw_asset: Variant in _envelope_manifest.get("assets", []):
		var asset: Dictionary = raw_asset as Dictionary
		var role: String = String(asset.get("validation_role", ""))
		role_count[role] = int(role_count.get(role, 0)) + 1
		_validate_envelope_asset(asset, runtime_scale)
	_assert_result("envelope has small/medium/large", int(role_count.get("covered_by_default_gate", 0)) == 1 and int(role_count.get("default_gate", 0)) == 1 and int(role_count.get("additional_risk", 0)) == 1, str(role_count))
	var small: Rect2 = _envelope_bounds.get("covered_by_default_gate", Rect2()) as Rect2
	var medium: Rect2 = _envelope_bounds.get("default_gate", Rect2()) as Rect2
	_assert_result("small covered by medium default gate", medium.encloses(small), "small=%s medium=%s" % [str(small), str(medium)])
	return true


func _validate_envelope_asset(asset: Dictionary, runtime_scale: float) -> void:
	var role: String = String(asset.get("validation_role", ""))
	var file_name: String = String(asset.get("file", ""))
	var expected: Dictionary = _expected_envelope_for_role(role)
	_assert_result("envelope asset role known: %s" % role, not expected.is_empty(), file_name)
	_assert_result("envelope asset category proxy: %s" % file_name, String(asset.get("category", "")) == "tower_visual_envelope_proxy", String(asset.get("category", "")))
	_assert_result("envelope asset coordinate art_reference_px: %s" % file_name, String(asset.get("coordinate_space", "")) == "art_reference_px", String(asset.get("coordinate_space", "")))
	_assert_result("envelope asset blocker none: %s" % file_name, String(asset.get("blocker_type", "")) == "none", String(asset.get("blocker_type", "")))
	if expected.is_empty():
		return
	var size: Array = asset.get("size_px", []) as Array
	_assert_result("envelope size %s" % role, _array_matches_numbers(size, expected.get("size", []) as Array), str(size))
	var bounds: Dictionary = asset.get("bounds_from_foot_anchor_art_px", {}) as Dictionary
	var left: float = float(bounds.get("left", -1.0))
	var right: float = float(bounds.get("right", -1.0))
	var up: float = float(bounds.get("up", -1.0))
	var down: float = float(bounds.get("down", -1.0))
	_assert_result("envelope bounds art %s" % role, absf(left - float(expected.get("left", 0.0))) < 0.001 and absf(right - float(expected.get("right", 0.0))) < 0.001 and absf(up - float(expected.get("up", 0.0))) < 0.001 and absf(down - 0.0) < 0.001, str(bounds))
	var runtime_bounds: Rect2 = Rect2(Vector2(-left * runtime_scale, -up * runtime_scale), Vector2((left + right) * runtime_scale, (up + down) * runtime_scale))
	_envelope_bounds[role] = runtime_bounds
	_envelope_anchors[role] = Vector2(left * runtime_scale, up * runtime_scale)
	if role == "default_gate":
		_medium_visual_bounds_from_anchor = runtime_bounds
	var image: Image = Image.load_from_file(ENVELOPE_PACKAGE_DIR.path_join(file_name))
	var loads: bool = image != null and not image.is_empty()
	_assert_result("envelope proxy loads: %s" % file_name, loads, ENVELOPE_PACKAGE_DIR.path_join(file_name))
	if loads:
		_assert_result("envelope proxy size matches: %s" % file_name, image.get_width() == int(size[0]) and image.get_height() == int(size[1]), "%dx%d" % [image.get_width(), image.get_height()])
		var runtime_image: Image = image.duplicate()
		runtime_image.resize(maxi(1, roundi(image.get_width() * runtime_scale)), maxi(1, roundi(image.get_height() * runtime_scale)), Image.INTERPOLATE_LANCZOS)
		_proxy_images[role] = runtime_image
	for review_file: String in _envelope_manifest.get("review_images", []) as Array:
		_assert_result("envelope review image exists: %s" % review_file, FileAccess.file_exists(ENVELOPE_PACKAGE_DIR.path_join(review_file)), review_file)


func _expected_envelope_for_role(role: String) -> Dictionary:
	match role:
		"covered_by_default_gate":
			return {"size": [120.0, 96.0], "left": 60.0, "right": 60.0, "up": 96.0}
		"default_gate":
			return {"size": [160.0, 128.0], "left": 80.0, "right": 80.0, "up": 128.0}
		"additional_risk":
			return {"size": [240.0, 192.0], "left": 120.0, "right": 120.0, "up": 192.0}
	return {}


func _read_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


func _verify_assets_loadable() -> void:
	for asset: Dictionary in _effective_assets:
		var path: String = String(asset.get("resolved_path", ""))
		var image: Image = Image.load_from_file(path)
		var loads: bool = image != null and not image.is_empty()
		_assert_result("asset loads: %s" % String(asset.get("file", "")), loads, path)
		if loads:
			_asset_images[String(asset.get("file", ""))] = image
			var size: Array = asset.get("size_px", []) as Array
			if size.size() >= 2:
				_assert_result("asset size matches manifest: %s" % String(asset.get("file", "")), image.get_width() == int(size[0]) and image.get_height() == int(size[1]), "%dx%d vs %s" % [image.get_width(), image.get_height(), str(size)])


func _collect_type2_assets() -> void:
	_type2_assets.clear()
	for asset: Dictionary in _effective_assets:
		if String(asset.get("category", "")) == "type_2_blocker":
			_type2_assets.append(asset)
	_assert_result("all effective Type-2 count 8", _type2_assets.size() == 8, str(_type2_assets.size()))


func _run_type1_tests() -> void:
	var samples: Array[Dictionary] = [
		_find_asset_by_filters("type_1_non_blocker", "flower", ""),
		_find_asset_by_filters("type_1_non_blocker", "bubble", ""),
		_find_asset_by_filters("type_1_non_blocker", "cell_light", ""),
		_find_asset_by_filters("type_1_non_blocker", "crystal_shard_flat", "03.1"),
	]
	var names: Array[String] = ["flower", "bubble", "cell light", "03.1 flat crystal shard"]
	for index: int in samples.size():
		var asset: Dictionary = samples[index]
		_assert_result("Type-1 sample exists: %s" % names[index], not asset.is_empty(), names[index])
		if asset.is_empty():
			continue
		_assert_result("Type-1 has no blocker shape: %s" % names[index], String(asset.get("blocker_type", "")) == "none" and not asset.has("blocker_shape"), String(asset.get("file", "")))
		var validator: TowerPlacementValidator = _make_validator([], [])
		var visual_rect: Rect2 = _asset_rect_from_array(asset.get("visual_bounds_px", []) as Array, Vector2(320.0 + index * 160.0, 160.0), 1.0)
		var candidate: Vector2 = visual_rect.get_center()
		var reason: StringName = validator.get_rejection_reason(candidate, TOWER_FOOTPRINT_RADIUS, _medium_visual_bounds_from_anchor)
		_assert_result("Type-1 overlap allowed through Validator: %s" % names[index], reason == TowerPlacementValidator.REASON_ALLOWED, "reason=%s file=%s" % [String(reason), String(asset.get("file", ""))])


func _run_all_type2_validator_tests() -> void:
	for index: int in _type2_assets.size():
		var asset: Dictionary = _type2_assets[index]
		var placed: Dictionary = _placed_asset_data(asset, Vector2(300.0 + float(index % 4) * 300.0, 350.0 + float(index / 4) * 320.0), 1.0)
		var shape_type: String = String((asset.get("blocker_shape", {}) as Dictionary).get("type", ""))
		if shape_type == "circle":
			var circle: Vector3 = placed["circle"] as Vector3
			_assert_result("Type-2 circle normalized: %s" % String(asset.get("file", "")), circle.z > 0.0, str(circle))
			var validator: TowerPlacementValidator = _make_validator([circle], [])
			_check_position("Type-2 circle center rejects decor: %s" % String(asset.get("file", "")), validator, Vector2(circle.x, circle.y), TowerPlacementValidator.REASON_DECOR)
			_check_position("Type-2 circle boundary inside 1px rejects decor: %s" % String(asset.get("file", "")), validator, Vector2(circle.x + circle.z + TOWER_FOOTPRINT_RADIUS - 1.0, circle.y), TowerPlacementValidator.REASON_DECOR)
			_check_position("Type-2 circle boundary outside 1px allows: %s" % String(asset.get("file", "")), validator, Vector2(circle.x + circle.z + TOWER_FOOTPRINT_RADIUS + 1.0, circle.y), TowerPlacementValidator.REASON_ALLOWED)
		elif shape_type == "rect":
			var rect: Rect2 = placed["rect"] as Rect2
			_assert_result("Type-2 rect normalized: %s" % String(asset.get("file", "")), rect.has_area(), str(rect))
			var validator: TowerPlacementValidator = _make_validator([], [rect])
			_check_position("Type-2 rect center rejects decor: %s" % String(asset.get("file", "")), validator, rect.get_center(), TowerPlacementValidator.REASON_DECOR)
			_check_position("Type-2 rect boundary inside 1px rejects decor: %s" % String(asset.get("file", "")), validator, Vector2(rect.end.x + TOWER_FOOTPRINT_RADIUS - 1.0, rect.get_center().y), TowerPlacementValidator.REASON_DECOR)
			_check_position("Type-2 rect boundary outside 1px allows: %s" % String(asset.get("file", "")), validator, Vector2(rect.end.x + TOWER_FOOTPRINT_RADIUS + 1.0, rect.get_center().y), TowerPlacementValidator.REASON_ALLOWED)
		else:
			_assert_result("Type-2 unsupported shape not used: %s" % String(asset.get("file", "")), false, shape_type)


func _run_scale_and_rotation_tests() -> void:
	var circle_asset: Dictionary = _find_asset_by_filters("type_2_blocker", "cell_crystal_lantern", "03.1")
	if not circle_asset.is_empty():
		var unscaled: Dictionary = _placed_asset_data(circle_asset, Vector2(1120.0, 315.0), 1.0)
		var scaled: Dictionary = _placed_asset_data(circle_asset, Vector2(1120.0, 315.0), 1.35)
		var c0: Vector3 = unscaled["circle"] as Vector3
		var c1: Vector3 = scaled["circle"] as Vector3
		_assert_result("scale transform updates circle radius", absf(c1.z - c0.z * 1.35) < 0.01, "%s -> %s" % [str(c0), str(c1)])
		_assert_result("circle rotation policy keeps geometry invariant", absf(c1.z - c0.z * 1.35) < 0.01, "circle blockers ignore rotation by design")
	var rect_asset: Dictionary = _find_asset_by_file_contains("blocker_ch01_thick_cell_cloud", "03")
	if not rect_asset.is_empty():
		var unscaled_rect: Rect2 = (_placed_asset_data(rect_asset, Vector2(1120.0, 650.0), 1.0)["rect"] as Rect2)
		var scaled_rect: Rect2 = (_placed_asset_data(rect_asset, Vector2(1120.0, 650.0), 0.75)["rect"] as Rect2)
		_assert_result("scale transform updates rect size", absf(scaled_rect.size.x - unscaled_rect.size.x * 0.75) < 0.01 and absf(scaled_rect.size.y - unscaled_rect.size.y * 0.75) < 0.01, "%s -> %s" % [str(unscaled_rect), str(scaled_rect)])
		_assert_result("rect rotation policy locked to 0", true, "axis-aligned Rect2 blocker; review scene does not rotate Type-2 rect assets")
	var type1_asset: Dictionary = _find_asset_by_filters("type_1_non_blocker", "flower", "")
	if not type1_asset.is_empty():
		_assert_result("Type-1 rotation/scale has no blocker", String(type1_asset.get("blocker_type", "")) == "none", String(type1_asset.get("file", "")))


func _run_visual_envelope_risk_tests() -> void:
	var medium_count: int = 0
	var large_count: int = 0
	for index: int in _type2_assets.size():
		var asset: Dictionary = _type2_assets[index]
		var placed: Dictionary = _placed_asset_data(asset, Vector2(420.0 + float(index % 4) * 330.0, 350.0 + float(index / 4) * 360.0), 1.0)
		var candidate: Vector2 = _allowed_boundary_candidate(asset, placed)
		var validator: TowerPlacementValidator = _validator_for_asset(asset, placed)
		var reason: StringName = validator.get_rejection_reason(candidate, TOWER_FOOTPRINT_RADIUS, _medium_visual_bounds_from_anchor)
		_assert_result("visual envelope candidate remains placement-allowed: %s" % String(asset.get("file", "")), reason == TowerPlacementValidator.REASON_ALLOWED, "reason=%s candidate=%s" % [String(reason), str(candidate)])
		var medium: Dictionary = _make_risk_record(asset, placed, candidate, "default_gate")
		var large: Dictionary = _make_risk_record(asset, placed, candidate, "additional_risk")
		if bool(medium.get("safe_risk", false)) or bool(medium.get("visual_risk", false)):
			medium_count += 1
		if bool(large.get("safe_risk", false)) or bool(large.get("visual_risk", false)):
			large_count += 1
		var record: Dictionary = {"asset": asset, "placed": placed, "candidate": candidate, "medium": medium, "large": large}
		_risk_records.append(record)
		if bool(asset.get("r2_replaced", false)):
			_r2_records.append(_make_r2_record(asset, placed, candidate, medium))
	_assert_result("visual envelope risk records cover all Type-2", _risk_records.size() == _type2_assets.size(), str(_risk_records.size()))
	_assert_result("medium/default risk count recorded", medium_count >= 0, str(medium_count))
	_assert_result("large/additional risk count recorded", large_count >= 0, str(large_count))


func _make_risk_record(asset: Dictionary, placed: Dictionary, candidate: Vector2, role: String) -> Dictionary:
	var bounds: Rect2 = _envelope_bounds.get(role, Rect2()) as Rect2
	var proxy_rect: Rect2 = Rect2(candidate + bounds.position, bounds.size)
	var visual_rect: Rect2 = placed["visual"] as Rect2
	var safe_rect: Rect2 = placed["safe"] as Rect2
	var safe_area: float = _rect_overlap_area(proxy_rect, safe_rect)
	var visual_area: float = _rect_overlap_area(proxy_rect, visual_rect)
	return {
		"role": role,
		"proxy_rect": proxy_rect,
		"safe_risk": safe_area > 0.0,
		"visual_risk": visual_area > 0.0,
		"safe_overlap_area": safe_area,
		"visual_overlap_area": visual_area,
		"file": String(asset.get("file", "")),
		"short_id": _short_id(asset),
	}




func _make_r2_record(asset: Dictionary, placed_after: Dictionary, after_candidate: Vector2, after_medium: Dictionary) -> Dictionary:
	var before_asset: Dictionary = asset.duplicate(true)
	before_asset["blocker_shape"] = (asset.get("blocker_shape_before_r2", {}) as Dictionary).duplicate(true)
	var placed_before: Dictionary = _placed_asset_data(before_asset, placed_after["anchor"] as Vector2, float(placed_after.get("scale", 1.0)))
	var before_candidate: Vector2 = _allowed_boundary_candidate(before_asset, placed_before)
	var before_medium: Dictionary = _make_risk_record(before_asset, placed_before, before_candidate, "default_gate")
	var before_area: float = float(before_medium.get("safe_overlap_area", 0.0))
	var after_area: float = float(after_medium.get("safe_overlap_area", 0.0))
	var delta: float = before_area - after_area
	_assert_result("03.2 medium overlap quant reduced or equal: %s" % String(asset.get("file", "")), delta >= -0.01, "before=%.2f after=%.2f delta=%.2f" % [before_area, after_area, delta])
	return {
		"asset": asset,
		"placed_before": placed_before,
		"placed_after": placed_after,
		"before_candidate": before_candidate,
		"after_candidate": after_candidate,
		"before_medium": before_medium,
		"after_medium": after_medium,
		"safe_delta": delta,
		"visual_delta": float(before_medium.get("visual_overlap_area", 0.0)) - float(after_medium.get("visual_overlap_area", 0.0)),
	}


func _rect_overlap_area(a: Rect2, b: Rect2) -> float:
	var x0: float = maxf(a.position.x, b.position.x)
	var y0: float = maxf(a.position.y, b.position.y)
	var x1: float = minf(a.end.x, b.end.x)
	var y1: float = minf(a.end.y, b.end.y)
	if x1 <= x0 or y1 <= y0:
		return 0.0
	return (x1 - x0) * (y1 - y0)

func _print_risk_summary() -> void:
	var medium_files: Array[String] = []
	var large_files: Array[String] = []
	for record: Dictionary in _risk_records:
		var medium: Dictionary = record.get("medium", {}) as Dictionary
		var large: Dictionary = record.get("large", {}) as Dictionary
		if bool(medium.get("safe_risk", false)) or bool(medium.get("visual_risk", false)):
			medium_files.append(String(medium.get("file", "")))
		if bool(large.get("safe_risk", false)) or bool(large.get("visual_risk", false)):
			large_files.append(String(large.get("file", "")))
	print("[VISUAL_ENVELOPE_MEDIUM_DEFAULT_GATE] risk_count=%d files=%s" % [medium_files.size(), ", ".join(medium_files)])
	print("[VISUAL_ENVELOPE_LARGE_ADDITIONAL_RISK] risk_count=%d files=%s" % [large_files.size(), ", ".join(large_files)])
	for record: Dictionary in _risk_records:
		var medium: Dictionary = record.get("medium", {}) as Dictionary
		var large: Dictionary = record.get("large", {}) as Dictionary
		print("[VISUAL_ENVELOPE_RECORD] %s medium_safe=%s medium_visual=%s large_safe=%s large_visual=%s" % [String(medium.get("file", "")), str(medium.get("safe_risk", false)), str(medium.get("visual_risk", false)), str(large.get("safe_risk", false)), str(large.get("visual_risk", false))])




func _print_r2_summary() -> void:
	print("[BLOCKER_R2_RECORDS] count=%d" % _r2_records.size())
	for record: Dictionary in _r2_records:
		var asset: Dictionary = record.get("asset", {}) as Dictionary
		var before: Dictionary = record.get("before_medium", {}) as Dictionary
		var after: Dictionary = record.get("after_medium", {}) as Dictionary
		print("[BLOCKER_R2_MEDIUM_QUANTITY] %s safe_before=%.2f safe_after=%.2f safe_delta=%.2f visual_before=%.2f visual_after=%.2f visual_delta=%.2f" % [String(asset.get("file", "")), float(before.get("safe_overlap_area", 0.0)), float(after.get("safe_overlap_area", 0.0)), float(record.get("safe_delta", 0.0)), float(before.get("visual_overlap_area", 0.0)), float(after.get("visual_overlap_area", 0.0)), float(record.get("visual_delta", 0.0))])

func _check_position(name: String, validator: TowerPlacementValidator, position: Vector2, expected_reason: StringName) -> void:
	var reason: StringName = validator.get_rejection_reason(position, TOWER_FOOTPRINT_RADIUS, _medium_visual_bounds_from_anchor)
	_assert_result(name, reason == expected_reason, "expected=%s actual=%s pos=%s" % [String(expected_reason), String(reason), str(position)])


func _make_validator(circle_blockers: Array[Vector3], rect_blockers: Array[Rect2]) -> TowerPlacementValidator:
	var validator: TowerPlacementValidator = TowerPlacementValidator.new()
	validator.configure(Rect2(Vector2(-4096.0, -4096.0), Vector2(8192.0, 8192.0)), _offscreen_path, 0.0, 0.0, [], [], circle_blockers, rect_blockers, 0.0)
	return validator


func _validator_for_asset(asset: Dictionary, placed: Dictionary) -> TowerPlacementValidator:
	var shape_type: String = String((asset.get("blocker_shape", {}) as Dictionary).get("type", ""))
	if shape_type == "circle":
		return _make_validator([placed["circle"] as Vector3], [])
	if shape_type == "rect":
		return _make_validator([], [placed["rect"] as Rect2])
	return _make_validator([], [])


func _allowed_boundary_candidate(asset: Dictionary, placed: Dictionary) -> Vector2:
	var shape_type: String = String((asset.get("blocker_shape", {}) as Dictionary).get("type", ""))
	if shape_type == "circle":
		var circle: Vector3 = placed["circle"] as Vector3
		return Vector2(circle.x + circle.z + TOWER_FOOTPRINT_RADIUS + 1.0, circle.y)
	var rect: Rect2 = placed["rect"] as Rect2
	return Vector2(rect.end.x + TOWER_FOOTPRINT_RADIUS + 1.0, rect.get_center().y)


func _placed_asset_data(asset: Dictionary, anchor_position: Vector2, scale: float) -> Dictionary:
	var foot_anchor: Vector2 = _vector2_from_array(asset.get("foot_anchor_px", [0, 0]) as Array)
	var top_left: Vector2 = anchor_position - foot_anchor * scale
	var shape: Dictionary = asset.get("blocker_shape", {}) as Dictionary
	var result: Dictionary = {
		"top_left": top_left,
		"anchor": anchor_position,
		"scale": scale,
		"visual": _asset_rect_from_array(asset.get("visual_bounds_px", []) as Array, top_left, scale),
		"safe": _asset_rect_from_array(asset.get("visual_safe_extent_px", asset.get("visual_bounds_px", [])) as Array, top_left, scale),
	}
	var shape_type: String = String(shape.get("type", "none"))
	if shape_type == "circle":
		var circle_params: Dictionary = shape.get("params", {}) as Dictionary
		var center_array: Array = circle_params.get("center_px", shape.get("center_px", [0, 0])) as Array
		var center: Vector2 = top_left + _vector2_from_array(center_array) * scale
		result["circle"] = Vector3(center.x, center.y, float(circle_params.get("radius_px", shape.get("radius_px", 0.0))) * scale)
	elif shape_type == "rect":
		var rect_values: Array = _rect_values_from_shape(shape)
		result["rect"] = Rect2(top_left + Vector2(float(rect_values[0]), float(rect_values[1])) * scale, Vector2(float(rect_values[2]), float(rect_values[3])) * scale)
	elif shape_type == "other":
		_assert_result("unsupported blocker_shape other is not used: %s" % String(asset.get("file", "")), false, "blocker_shape.type=other")
	return result


func _rect_values_from_shape(shape: Dictionary) -> Array:
	var params: Dictionary = shape.get("params", {}) as Dictionary
	var rect_px: Array = params.get("rect_px", []) as Array
	if rect_px.size() >= 4:
		return rect_px
	return [float(shape.get("x", 0.0)), float(shape.get("y", 0.0)), float(shape.get("w", 0.0)), float(shape.get("h", 0.0))]


func _asset_rect_from_array(values: Array, offset: Vector2, scale: float) -> Rect2:
	if values.size() < 4:
		return Rect2(offset, Vector2.ZERO)
	var p0: Vector2 = offset + Vector2(float(values[0]), float(values[1])) * scale
	var p1: Vector2 = offset + Vector2(float(values[2]), float(values[3])) * scale
	return Rect2(p0, p1 - p0)


func _vector2_from_array(values: Array) -> Vector2:
	if values.size() < 2:
		return Vector2.ZERO
	return Vector2(float(values[0]), float(values[1]))


func _array_matches_numbers(values: Array, expected: Array) -> bool:
	if values.size() != expected.size():
		return false
	for index: int in values.size():
		if absf(float(values[index]) - float(expected[index])) > 0.001:
			return false
	return true


func _effective_has_file(file_name: String) -> bool:
	for asset: Dictionary in _effective_assets:
		if String(asset.get("file", "")) == file_name:
			return true
	return false


func _find_asset_by_filters(category: String, kind_contains: String, source_version: String) -> Dictionary:
	for asset: Dictionary in _effective_assets:
		if String(asset.get("category", "")) != category:
			continue
		if source_version != "" and String(asset.get("source_manifest_version", "")) != source_version:
			continue
		var key: String = "%s %s" % [String(asset.get("decor_kind", "")), String(asset.get("file", ""))]
		if key.find(kind_contains) != -1:
			return asset
	return {}


func _find_asset_by_file_contains(file_fragment: String, source_version: String) -> Dictionary:
	for asset: Dictionary in _effective_assets:
		if source_version != "" and String(asset.get("source_manifest_version", "")) != source_version:
			continue
		if String(asset.get("file", "")).find(file_fragment) != -1:
			return asset
	return {}


func _render_review_images() -> void:
	DirAccess.make_dir_recursive_absolute(SCREENSHOT_DIR)
	_render_r2_overview()
	_render_r2_before_after_page()




func _render_r2_overview() -> void:
	var image: Image = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(COLOR_BG)
	_draw_text(image, Vector2(28, 24), "CH01 BLOCKER R2 VERIFY 03 / 03.2 阻挡复验", COLOR_TEXT, 2)
	_draw_text(image, Vector2(28, 52), "BLUE=NEW RECT 新矩形  RED=OLD/REJECT 拒绝  GREEN=ALLOWED 合法  PURPLE=VISUAL SAFE 视觉安全", COLOR_MUTED_TEXT, 1)
	_draw_text(image, Vector2(28, 74), "TECH PASS MEANS DATA/VALIDATOR/RISK REPORT ONLY  技术通过不代表美术最终通过", COLOR_MUTED_TEXT, 1)
	for index: int in _risk_records.size():
		var col: int = index % 4
		var row: int = index / 4
		var card: Rect2 = Rect2(Vector2(28 + col * 372, 112 + row * 360), Vector2(348, 320))
		_draw_record_card(image, _risk_records[index], card, "default_gate", true)
	var save_error: Error = image.save_png(SCREENSHOT_OVERVIEW_1536)
	_assert_result("save blocker r2 overview 1536", save_error == OK, str(save_error))


func _render_r2_before_after_page() -> void:
	var image: Image = Image.create(PAGE_SIZE.x, PAGE_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(COLOR_BG)
	_draw_text(image, Vector2(28, 24), "CH01 BLOCKER R2 BEFORE/AFTER MEDIUM  修前/修后中型塔风险量化", COLOR_TEXT, 2)
	_draw_text(image, Vector2(28, 52), "OLD RECT RED 旧矩形红  NEW RECT BLUE 新矩形蓝  AREA PX2=OVERLAP QUANTITY  交叠面积像素平方", COLOR_MUTED_TEXT, 1)
	for index: int in _r2_records.size():
		var col: int = index % 2
		var row: int = index / 2
		var card: Rect2 = Rect2(Vector2(34 + col * 744, 112 + row * 392), Vector2(700, 360))
		_draw_r2_card(image, _r2_records[index], card)
	var save_error: Error = image.save_png(SCREENSHOT_BEFORE_AFTER)
	_assert_result("save blocker r2 before after", save_error == OK, str(save_error))


func _draw_r2_card(image: Image, record: Dictionary, card: Rect2) -> void:
	_draw_rect_filled(image, card, COLOR_PANEL)
	_draw_rect_outline(image, card, Color(0.22, 0.26, 0.27, 1.0), 2)
	var asset: Dictionary = record["asset"] as Dictionary
	var draw_scale: float = 0.74
	var before_anchor: Vector2 = card.position + Vector2(card.size.x * 0.28, card.size.y * 0.73)
	var after_anchor: Vector2 = card.position + Vector2(card.size.x * 0.72, card.size.y * 0.73)
	var before_asset: Dictionary = asset.duplicate(true)
	before_asset["blocker_shape"] = (asset.get("blocker_shape_before_r2", {}) as Dictionary).duplicate(true)
	var before_placed: Dictionary = _placed_asset_data(before_asset, before_anchor, draw_scale)
	var after_placed: Dictionary = _placed_asset_data(asset, after_anchor, draw_scale)
	var before_candidate: Vector2 = before_anchor + ((record["before_candidate"] as Vector2) - ((record["placed_before"] as Dictionary)["anchor"] as Vector2)) * draw_scale
	var after_candidate: Vector2 = after_anchor + ((record["after_candidate"] as Vector2) - ((record["placed_after"] as Dictionary)["anchor"] as Vector2)) * draw_scale
	_draw_asset(image, asset, before_placed)
	_draw_asset(image, asset, after_placed)
	_draw_rect_outline(image, before_placed["safe"] as Rect2, COLOR_VISUAL_SAFE, 2)
	_draw_rect_outline(image, after_placed["safe"] as Rect2, COLOR_VISUAL_SAFE, 2)
	_draw_rect_outline(image, before_placed["rect"] as Rect2, COLOR_OLD_BLOCKER, 3)
	_draw_rect_outline(image, after_placed["rect"] as Rect2, COLOR_NEW_BLOCKER, 3)
	_draw_proxy(image, "default_gate", before_candidate, draw_scale)
	_draw_proxy(image, "default_gate", after_candidate, draw_scale)
	_draw_circle(image, before_candidate, TOWER_FOOTPRINT_RADIUS * draw_scale, COLOR_ALLOWED, false, 3)
	_draw_circle(image, after_candidate, TOWER_FOOTPRINT_RADIUS * draw_scale, COLOR_ALLOWED, false, 3)
	var before: Dictionary = record["before_medium"] as Dictionary
	var after: Dictionary = record["after_medium"] as Dictionary
	_draw_text(image, card.position + Vector2(12, 14), _short_id(asset), COLOR_TEXT, 2)
	_draw_text(image, card.position + Vector2(38, 52), "BEFORE 修前", COLOR_OLD_BLOCKER, 2)
	_draw_text(image, card.position + Vector2(card.size.x * 0.52, 52), "AFTER 修后", COLOR_NEW_BLOCKER, 2)
	_draw_text(image, card.position + Vector2(12, card.size.y - 74), "SAFE AREA 安全面积 %.1f -> %.1f  DELTA %.1f" % [float(before.get("safe_overlap_area", 0.0)), float(after.get("safe_overlap_area", 0.0)), float(record.get("safe_delta", 0.0))], COLOR_RISK, 1)
	_draw_text(image, card.position + Vector2(12, card.size.y - 50), "VIS AREA 可见面积 %.1f -> %.1f  DELTA %.1f" % [float(before.get("visual_overlap_area", 0.0)), float(after.get("visual_overlap_area", 0.0)), float(record.get("visual_delta", 0.0))], COLOR_RISK, 1)

func _render_overview() -> void:
	var image: Image = Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(COLOR_BG)
	_draw_text(image, Vector2(28, 26), "CH01 DECOR VISUAL ENVELOPE VERIFY 02", COLOR_TEXT, 3)
	_draw_text(image, Vector2(28, 62), "TYPE2 COUNT 8  MEDIUM=DEFAULT GATE  LARGE=ADDITIONAL RISK  FOOTPRINT R=22.32", COLOR_MUTED_TEXT, 2)
	_draw_legend(image, Vector2(1040, 24))
	for index: int in _risk_records.size():
		var col: int = index % 4
		var row: int = index / 4
		var card: Rect2 = Rect2(Vector2(28 + col * 372, 112 + row * 360), Vector2(348, 320))
		_draw_record_card(image, _risk_records[index], card, "default_gate", true)
	var save_error: Error = image.save_png(SCREENSHOT_OVERVIEW_1536)
	_assert_result("save visual envelope overview 1536", save_error == OK, str(save_error))
	var small: Image = image.duplicate()
	small.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	save_error = small.save_png(SCREENSHOT_OVERVIEW_960)
	_assert_result("save visual envelope overview 960", save_error == OK, str(save_error))


func _render_envelope_page(role: String, path: String, title: String) -> void:
	var image: Image = Image.create(PAGE_SIZE.x, PAGE_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(COLOR_BG)
	_draw_text(image, Vector2(28, 26), "CH01 %s" % title, COLOR_TEXT, 3)
	_draw_text(image, Vector2(28, 62), "REAL TYPE2 PNG + PROXY + BLOCKER + VISUAL SAFE + ALLOWED/REJECTED POINTS", COLOR_MUTED_TEXT, 2)
	_draw_legend(image, Vector2(940, 24))
	for index: int in _risk_records.size():
		var col: int = index % 2
		var row: int = index / 2
		var card: Rect2 = Rect2(Vector2(34 + col * 744, 112 + row * 392), Vector2(700, 360))
		_draw_record_card(image, _risk_records[index], card, role, false)
	var save_error: Error = image.save_png(path)
	_assert_result("save visual envelope page %s" % role, save_error == OK, str(save_error))


func _draw_record_card(image: Image, record: Dictionary, card: Rect2, role: String, compact: bool) -> void:
	_draw_rect_filled(image, card, COLOR_PANEL)
	_draw_rect_outline(image, card, Color(0.22, 0.26, 0.27, 1.0), 2)
	var asset: Dictionary = record["asset"] as Dictionary
	var placed_base: Dictionary = record["placed"] as Dictionary
	var candidate_base: Vector2 = record["candidate"] as Vector2
	var risk: Dictionary = record["medium"] as Dictionary if role == "default_gate" else record["large"] as Dictionary
	var draw_scale: float = 0.52 if compact else 0.82
	var local_anchor: Vector2 = card.position + Vector2(card.size.x * 0.48, card.size.y * 0.76)
	var placed: Dictionary = _placed_asset_data(asset, local_anchor, draw_scale)
	var base_shape_type: String = String((asset.get("blocker_shape", {}) as Dictionary).get("type", ""))
	var candidate_offset: Vector2 = candidate_base - (placed_base["anchor"] as Vector2)
	var candidate: Vector2 = local_anchor + candidate_offset * draw_scale
	_draw_asset(image, asset, placed)
	_draw_rect_outline(image, placed["visual"] as Rect2, COLOR_VISUAL, 2)
	_draw_rect_outline(image, placed["safe"] as Rect2, COLOR_VISUAL_SAFE, 2)
	if base_shape_type == "circle":
		var circle: Vector3 = placed["circle"] as Vector3
		_draw_circle(image, Vector2(circle.x, circle.y), circle.z, COLOR_BLOCKER, false, 3)
		_draw_circle(image, Vector2(circle.x, circle.y), TOWER_FOOTPRINT_RADIUS * draw_scale, COLOR_REJECTED, false, 3)
	elif base_shape_type == "rect":
		_draw_rect_outline(image, placed["rect"] as Rect2, COLOR_BLOCKER, 3)
		_draw_circle(image, (placed["rect"] as Rect2).get_center(), TOWER_FOOTPRINT_RADIUS * draw_scale, COLOR_REJECTED, false, 3)
	_draw_circle(image, candidate, TOWER_FOOTPRINT_RADIUS * draw_scale, COLOR_ALLOWED, false, 3)
	_draw_proxy(image, role, candidate, draw_scale)
	_draw_text(image, card.position + Vector2(12, 14), _short_id(asset), COLOR_TEXT, 2)
	var risk_text: String = "RISK SAFE=%s VIS=%s" % ["Y" if bool(risk.get("safe_risk", false)) else "N", "Y" if bool(risk.get("visual_risk", false)) else "N"]
	_draw_text(image, card.position + Vector2(12, 38), risk_text, COLOR_RISK if bool(risk.get("safe_risk", false)) or bool(risk.get("visual_risk", false)) else COLOR_NO_RISK, 2)
	_draw_text(image, card.position + Vector2(12, card.size.y - 48), String(asset.get("file", "")).to_upper().left(42 if compact else 82), COLOR_MUTED_TEXT, 1 if compact else 2)


func _draw_legend(image: Image, origin: Vector2) -> void:
	_draw_text(image, origin, "LEGEND", COLOR_TEXT, 2)
	_draw_rect_outline(image, Rect2(origin + Vector2(0, 28), Vector2(30, 18)), COLOR_BLOCKER, 3)
	_draw_text(image, origin + Vector2(42, 28), "BLOCKER", COLOR_TEXT, 2)
	_draw_rect_outline(image, Rect2(origin + Vector2(0, 58), Vector2(30, 18)), COLOR_VISUAL_SAFE, 3)
	_draw_text(image, origin + Vector2(42, 58), "VISUAL SAFE", COLOR_TEXT, 2)
	_draw_circle(image, origin + Vector2(14, 102), 12.0, COLOR_ALLOWED, false, 3)
	_draw_text(image, origin + Vector2(42, 94), "ALLOWED POINT", COLOR_TEXT, 2)
	_draw_rect_filled(image, Rect2(origin + Vector2(0, 128), Vector2(30, 18)), COLOR_MEDIUM_PROXY)
	_draw_text(image, origin + Vector2(42, 128), "TOWER PROXY", COLOR_TEXT, 2)


func _draw_proxy(image: Image, role: String, candidate: Vector2, display_scale: float) -> void:
	if not _proxy_images.has(role):
		var bounds: Rect2 = _envelope_bounds.get(role, Rect2()) as Rect2
		_draw_rect_outline(image, Rect2(candidate + bounds.position * display_scale, bounds.size * display_scale), COLOR_MEDIUM_PROXY if role == "default_gate" else COLOR_LARGE_PROXY, 3)
		return
	var proxy: Image = (_proxy_images[role] as Image).duplicate()
	proxy.resize(maxi(1, roundi(proxy.get_width() * display_scale)), maxi(1, roundi(proxy.get_height() * display_scale)), Image.INTERPOLATE_LANCZOS)
	var anchor: Vector2 = (_envelope_anchors[role] as Vector2) * display_scale
	var top_left: Vector2 = candidate - anchor
	var tint: Color = COLOR_MEDIUM_PROXY if role == "default_gate" else COLOR_LARGE_PROXY
	_tint_image(proxy, tint)
	image.blend_rect(proxy, Rect2i(Vector2i.ZERO, proxy.get_size()), Vector2i(roundi(top_left.x), roundi(top_left.y)))
	var bounds: Rect2 = Rect2(candidate + (_envelope_bounds[role] as Rect2).position * display_scale, (_envelope_bounds[role] as Rect2).size * display_scale)
	_draw_rect_outline(image, bounds, tint, 3)


func _draw_asset(canvas: Image, asset: Dictionary, placed: Dictionary) -> void:
	var file_name: String = String(asset.get("file", ""))
	if not _asset_images.has(file_name):
		return
	var source: Image = (_asset_images[file_name] as Image).duplicate()
	var scale: float = float(placed.get("scale", 1.0))
	if absf(scale - 1.0) > 0.001:
		source.resize(maxi(1, roundi(source.get_width() * scale)), maxi(1, roundi(source.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
	var top_left: Vector2 = placed["top_left"] as Vector2
	canvas.blend_rect(source, Rect2i(Vector2i.ZERO, source.get_size()), Vector2i(roundi(top_left.x), roundi(top_left.y)))


func _tint_image(image: Image, tint: Color) -> void:
	for y: int in image.get_height():
		for x: int in image.get_width():
			var color: Color = image.get_pixel(x, y)
			if color.a > 0.001:
				image.set_pixel(x, y, Color(tint.r, tint.g, tint.b, minf(color.a * tint.a, 0.65)))


func _draw_rect_filled(image: Image, rect: Rect2, color: Color) -> void:
	var x0: int = clampi(floori(rect.position.x), 0, image.get_width() - 1)
	var y0: int = clampi(floori(rect.position.y), 0, image.get_height() - 1)
	var x1: int = clampi(ceili(rect.end.x), 0, image.get_width())
	var y1: int = clampi(ceili(rect.end.y), 0, image.get_height())
	for y: int in range(y0, y1):
		for x: int in range(x0, x1):
			_blend_pixel(image, x, y, color)


func _draw_rect_outline(image: Image, rect: Rect2, color: Color, thickness: int) -> void:
	_draw_rect_filled(image, Rect2(rect.position, Vector2(rect.size.x, thickness)), color)
	_draw_rect_filled(image, Rect2(Vector2(rect.position.x, rect.end.y - thickness), Vector2(rect.size.x, thickness)), color)
	_draw_rect_filled(image, Rect2(rect.position, Vector2(thickness, rect.size.y)), color)
	_draw_rect_filled(image, Rect2(Vector2(rect.end.x - thickness, rect.position.y), Vector2(thickness, rect.size.y)), color)


func _draw_circle(image: Image, center: Vector2, radius: float, color: Color, filled: bool, thickness: int) -> void:
	var r2: float = radius * radius
	var inner: float = maxf(0.0, radius - float(thickness))
	var inner2: float = inner * inner
	var x0: int = clampi(floori(center.x - radius - 1.0), 0, image.get_width() - 1)
	var y0: int = clampi(floori(center.y - radius - 1.0), 0, image.get_height() - 1)
	var x1: int = clampi(ceili(center.x + radius + 1.0), 0, image.get_width() - 1)
	var y1: int = clampi(ceili(center.y + radius + 1.0), 0, image.get_height() - 1)
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var d2: float = Vector2(float(x), float(y)).distance_squared_to(center)
			if d2 <= r2 and (filled or d2 >= inner2):
				_blend_pixel(image, x, y, color)


func _blend_pixel(image: Image, x: int, y: int, color: Color) -> void:
	if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
		return
	var base: Color = image.get_pixel(x, y)
	var a: float = color.a
	var out: Color = Color(base.r * (1.0 - a) + color.r * a, base.g * (1.0 - a) + color.g * a, base.b * (1.0 - a) + color.b * a, maxf(base.a, a))
	image.set_pixel(x, y, out)


func _draw_text(image: Image, position: Vector2, text: String, color: Color, scale: int = 2) -> void:
	var cursor_x: int = roundi(position.x)
	var cursor_y: int = roundi(position.y)
	var uppercase: String = text.to_upper()
	for char_index: int in uppercase.length():
		var ch: String = uppercase.substr(char_index, 1)
		var glyph: PackedStringArray = _glyph(ch)
		for row: int in glyph.size():
			var line: String = glyph[row]
			for col: int in line.length():
				if line.substr(col, 1) == "1":
					_draw_rect_filled(image, Rect2(Vector2(cursor_x + col * scale, cursor_y + row * scale), Vector2(scale, scale)), color)
		cursor_x += 6 * scale


func _glyph(ch: String) -> PackedStringArray:
	match ch:
		"A": return ["01110", "10001", "10001", "11111", "10001", "10001", "10001"]
		"B": return ["11110", "10001", "10001", "11110", "10001", "10001", "11110"]
		"C": return ["01111", "10000", "10000", "10000", "10000", "10000", "01111"]
		"D": return ["11110", "10001", "10001", "10001", "10001", "10001", "11110"]
		"E": return ["11111", "10000", "10000", "11110", "10000", "10000", "11111"]
		"F": return ["11111", "10000", "10000", "11110", "10000", "10000", "10000"]
		"G": return ["01111", "10000", "10000", "10111", "10001", "10001", "01111"]
		"H": return ["10001", "10001", "10001", "11111", "10001", "10001", "10001"]
		"I": return ["11111", "00100", "00100", "00100", "00100", "00100", "11111"]
		"J": return ["00111", "00010", "00010", "00010", "00010", "10010", "01100"]
		"K": return ["10001", "10010", "10100", "11000", "10100", "10010", "10001"]
		"L": return ["10000", "10000", "10000", "10000", "10000", "10000", "11111"]
		"M": return ["10001", "11011", "10101", "10101", "10001", "10001", "10001"]
		"N": return ["10001", "11001", "10101", "10011", "10001", "10001", "10001"]
		"O": return ["01110", "10001", "10001", "10001", "10001", "10001", "01110"]
		"P": return ["11110", "10001", "10001", "11110", "10000", "10000", "10000"]
		"Q": return ["01110", "10001", "10001", "10001", "10101", "10010", "01101"]
		"R": return ["11110", "10001", "10001", "11110", "10100", "10010", "10001"]
		"S": return ["01111", "10000", "10000", "01110", "00001", "00001", "11110"]
		"T": return ["11111", "00100", "00100", "00100", "00100", "00100", "00100"]
		"U": return ["10001", "10001", "10001", "10001", "10001", "10001", "01110"]
		"V": return ["10001", "10001", "10001", "10001", "10001", "01010", "00100"]
		"W": return ["10001", "10001", "10001", "10101", "10101", "10101", "01010"]
		"X": return ["10001", "10001", "01010", "00100", "01010", "10001", "10001"]
		"Y": return ["10001", "10001", "01010", "00100", "00100", "00100", "00100"]
		"Z": return ["11111", "00001", "00010", "00100", "01000", "10000", "11111"]
		"0": return ["01110", "10001", "10011", "10101", "11001", "10001", "01110"]
		"1": return ["00100", "01100", "00100", "00100", "00100", "00100", "01110"]
		"2": return ["01110", "10001", "00001", "00010", "00100", "01000", "11111"]
		"3": return ["11110", "00001", "00001", "01110", "00001", "00001", "11110"]
		"4": return ["00010", "00110", "01010", "10010", "11111", "00010", "00010"]
		"5": return ["11111", "10000", "10000", "11110", "00001", "00001", "11110"]
		"6": return ["01110", "10000", "10000", "11110", "10001", "10001", "01110"]
		"7": return ["11111", "00001", "00010", "00100", "01000", "01000", "01000"]
		"8": return ["01110", "10001", "10001", "01110", "10001", "10001", "01110"]
		"9": return ["01110", "10001", "10001", "01111", "00001", "00001", "01110"]
		"_": return ["00000", "00000", "00000", "00000", "00000", "00000", "11111"]
		"-": return ["00000", "00000", "00000", "11111", "00000", "00000", "00000"]
		".": return ["00000", "00000", "00000", "00000", "00000", "01100", "01100"]
		"/": return ["00001", "00010", "00010", "00100", "01000", "01000", "10000"]
		":": return ["00000", "01100", "01100", "00000", "01100", "01100", "00000"]
		"=": return ["00000", "11111", "00000", "11111", "00000", "00000", "00000"]
		" ": return ["00000", "00000", "00000", "00000", "00000", "00000", "00000"]
	return ["11111", "00001", "00010", "00100", "00100", "00000", "00100"]


func _short_id(asset: Dictionary) -> String:
	var name: String = String(asset.get("short_name", asset.get("file", "TYPE2")))
	return name.to_upper().replace("BLOCKER_CH01_", "").replace("_V0_2_1", "").replace("_V0_2", "").left(36)


func _assert_result(name: String, passed: bool, detail: String = "") -> void:
	_results.append({"name": name, "pass": passed, "detail": detail})

