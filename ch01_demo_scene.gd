class_name Ch01DemoScene
extends Node2D

signal return_to_lobby_cleanup_completed(cleanup_snapshot: Dictionary)
## Public lifecycle boundary for real scene hosts. Node.ready and SceneTree.scene_changed
## establish tree presence only; this signal establishes Ch01 run usability.
signal run_ready(readiness_snapshot: Dictionary)
signal run_failed(failure_code: StringName, readiness_snapshot: Dictionary)
signal enemy_spawned(enemy_snapshot: Dictionary)
signal enemy_death_settled(enemy_snapshot: Dictionary)

const PathGeometry: GDScript = preload("res://ch01_r4_path_geometry.gd")
const PlacementRegionAdapter: GDScript = preload("res://ch01_r4_placement_region_adapter.gd")
const TowerManagerScript: GDScript = preload("res://tower_manager.gd")
const HeroCardDemoControllerScript: GDScript = preload("res://hero_card_demo_controller.gd")
const HeroCardHUDInputControllerScript: GDScript = preload("res://hero_card_hud_input_controller.gd")
const HeroSkillWorkflowFeedbackScript: GDScript = preload("res://hero_skill_workflow_feedback.gd")
const SubsystemDebugOverlayScript: GDScript = preload("res://ch01_subsystem_debug_overlay.gd")
const WorldCombatVisualsScript: Script = preload("res://world_combat_visuals.gd")
const EnemyProfileType: GDScript = preload("res://enemy_profile.gd")
const WaveDefinitionType: GDScript = preload("res://wave_definition.gd")
const WaveSpawnGroupType: GDScript = preload("res://wave_spawn_group.gd")
const WaveSequenceGeneratorType: GDScript = preload("res://wave_sequence_generator.gd")
const GlobalStatusRegistryType: GDScript = preload("res://global_status_registry.gd")
const Ch01VitalBarsScript: GDScript = preload("res://ch01_vital_bars.gd")
const RogueStatusRunDraftCoreScript: GDScript = preload("res://rogue_status_run_draft_core.gd")
const RogueStatusD3ExecutionPortScript: GDScript = preload("res://rogue_status_d3_execution_port.gd")
const CH01_RUN_PROFILE: Ch01RunProfile = preload("res://ch01_run_profile.tres")
const ANTIBODY_NODE_SCENE: PackedScene = preload("res://antibody_emission_node.tscn")
const ANTIBODY_NODE_D8_PREVIEW_SCENE: PackedScene = preload("res://antibody_emission_node_d8_actor.tscn")
const ANTIBODY_NODE_LV1_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv1_profile.tres")
const ANTIBODY_NODE_LV2_PROFILE: AntibodyEmissionNodeProfile = preload("res://antibody_emission_node_lv2_profile.tres")
const ANTIBODY_NODE_PLACEMENT_PROFILE: TowerPlacementProfile = preload("res://antibody_emission_node_placement_profile.tres")
const B3_DEBUG_TOWER_ATTACK_DAMAGE_EFFECT: StatusEffectProfile = preload("res://ch01_b3_debug_tower_attack_damage_status_effect.tres")
const B3_DEBUG_ENEMY_MOVE_SPEED_EFFECT: StatusEffectProfile = preload("res://ch01_b3_debug_enemy_move_speed_status_effect.tres")
const B3_DEBUG_TOWER_ATTACK_INTERVAL_EFFECT: StatusEffectProfile = preload("res://ch01_b3_debug_tower_attack_interval_status_effect.tres")
const B3_DEBUG_HERO_ATTACK_INTERVAL_EFFECT: StatusEffectProfile = preload("res://ch01_b3_debug_hero_attack_interval_status_effect.tres")
const B3_DEBUG_ENEMY_SELF_MOVE_SPEED_EFFECT: StatusEffectProfile = preload("res://ch01_b3_debug_enemy_self_move_speed_status_effect.tres")
const CANVAS_SIZE: Vector2 = Vector2(1920, 1080)
const CANVAS_CENTER: Vector2 = CANVAS_SIZE * 0.5
const GRID_SIZE: Vector2i = Vector2i(20, 12)
const CELL_SIZE: Vector2 = Vector2(CANVAS_SIZE.x / float(GRID_SIZE.x), CANVAS_SIZE.y / float(GRID_SIZE.y))
const DEFAULT_ENEMY_PROFILE: EnemyProfileType = preload("res://enemy_ch01_bilirubin_slime_profile.tres")
const WAVE_DEFINITIONS: Array[WaveDefinitionType] = [
	preload("res://ch01_wave_01.tres"),
	preload("res://ch01_wave_02.tres"),
	preload("res://ch01_wave_03.tres"),
	preload("res://ch01_wave_04.tres"),
	preload("res://ch01_wave_05.tres"),
]
const CAPTURE_ARG_PREFIX: String = "--ch01-capture="
const ENEMY_ACTION_ARG_PREFIX: String = "--ch01-enemy-action="
const BASE_STATE_ARG_PREFIX: String = "--ch01-base-state="
const HERO_ACTION_ARG_PREFIX: String = "--ch01-hero-action="
const PLACE_AT_ARG_PREFIX: String = "--ch01-place-at="
const TEST_PLACE_AT_ARG_PREFIX: String = "--ch01-test-place-at="
const COMBAT_DISTANCE_ARG_PREFIX: String = "--ch01-combat-distance="
const CONFIRM_AT_ARG_PREFIX: String = "--ch01-confirm-at="
const PREVIEW_AT_ARG_PREFIX: String = "--ch01-preview-at="
const BASE_HP_ARG_PREFIX: String = "--ch01-base-hp="
const ENEMY_PROGRESS_RATIO_ARG_PREFIX: String = "--ch01-enemy-progress-ratio="
const CAPTURE_FRAMES_ARG_PREFIX: String = "--ch01-capture-frames="
const START_WAVE_ARG_PREFIX: String = "--ch01-start-wave="
const AUTO_WAVES_ARG: String = "--ch01-auto-waves"
const TIME_SCALE_ARG_PREFIX: String = "--ch01-time-scale="
const QUIT_AFTER_TESTS_ARG: String = "--ch01-quit-after-tests"
const RETURN_EXIT_VALIDATION_CONTRACT_ARG: String = "--ch01-validation-contract=return-exit-v1"
const RESULT_LABEL_SIZE: Vector2 = Vector2(460, 104)
const RESULT_LABEL_OFFSET: Vector2 = Vector2(0, -18)
const RESULT_PANEL_SIZE: Vector2 = Vector2(460, 216)
const RESULT_PANEL_OFFSET: Vector2 = Vector2(0, 72)
const PAUSE_PANEL_SIZE: Vector2 = Vector2(360, 184)
const LOBBY_SCENE_PATH: String = "res://lobby_test_scene.tscn"
const TEST_PRESENTATION_NOTICE: String = "测试呈现，待正式美术替换"
const TEST_LOADING_STAGE_COUNT: int = 6
const TEST_TONE_SAMPLE_RATE: int = 22050
const TEST_TONE_DURATION_S: float = 0.34
const TEST_TONE_VOLUME_DB: float = -4.0
const TEST_TONE_PEAK_SAMPLE: int = 12000
const TEST_MUSIC_SAMPLE_RATE: int = 22050
const TEST_MUSIC_DURATION_S: float = 3.2
const TEST_MUSIC_BEAT_DURATION_S: float = 0.20
const TEST_MUSIC_VOLUME_DB: float = -14.0
const TEST_SFX_KILL_THROTTLE_S: float = 0.20
const TEST_SFX_BASE_HIT_THROTTLE_S: float = 0.12
const PLACEMENT_ALLOWED_COLOR: Color = Color(0.2, 0.95, 0.38, 1.0)
const PLACEMENT_BLOCKED_COLOR: Color = Color(1.0, 0.22, 0.18, 1.0)
const ATTACK_RANGE_FILL_COLOR: Color = Color(0.16, 0.58, 0.96, 0.10)
const ATTACK_RANGE_OUTLINE_COLOR: Color = Color(0.38, 0.78, 1.0, 0.78)
const PATH_DIRECTION_MARKER_COLOR: Color = Color(1.0, 0.92, 0.24, 0.92)
const PATH_DIRECTION_MARKER_PROGRESS_RATIOS: Array[float] = [0.18, 0.36, 0.54, 0.72]
const PREVIEW_ROAD_FALLBACK_DISTANCE_PX: float = 104.0
const PLACEMENT_REGION_SAMPLE_STEP: int = 12
const GOAL_ABSORPTION_PROGRESS_EPSILON_PX: float = 0.01
const CORE_STATUS_TARGET_ID: StringName = &"ch01_lotus_core"
const RUN_READINESS_STAGE_NOT_STARTED: StringName = &"not_started"
const RUN_READINESS_STAGE_INITIALIZING: StringName = &"initializing"
const RUN_READINESS_STAGE_READY: StringName = &"ready"
const RUN_READINESS_STAGE_FAILED: StringName = &"failed"

enum PlacementState {
	IDLE,
	PREVIEW,
}

var _debug_root: Node2D
var _enemy_path_line: Line2D
var _path_direction_markers: Node2D
var _click_markers: Node2D
var _placement_region_sprite: Sprite2D
var _status_label: Label
var _energy_label: Label
var _base_hp_label: Label
var _wave_label: Label
var _failure_label: Label
var _victory_label: Label
var _pause_menu_panel: PanelContainer
var _pause_restart_confirmation: PanelContainer
var _pause_restart_button: Button
var _pause_restart_confirm_button: Button
var _pause_restart_cancel_button: Button
var _pause_return_confirmation: PanelContainer
var _pause_return_button: Button
var _pause_return_confirm_button: Button
var _pause_return_cancel_button: Button
var _victory_result_panel: PanelContainer
var _victory_stars_label: Label
var _victory_retry_button: Button
var _victory_return_button: Button
var _defeat_result_panel: PanelContainer
var _defeat_retry_button: Button
var _defeat_return_button: Button
var _build_button: Button
var _build_buttons: Dictionary[StringName, Button] = {}
var _tower_run_entries: Array[Dictionary] = []
var _selected_build_family_id: StringName
var _wave_button: Button
var _pause_button: Button
var _main_camera: Camera2D
var _scene_runtime: Node2D
var _placement_validator: TowerPlacementValidator
var _placement_adapter: Ch01R4PlacementRegionAdapter
var _probe_enemy: Node2D
var _lotus_core: Node2D
var _tower_manager: Node2D
var _world_combat_visuals: Node2D
var _hero_card_controller: HeroCardDemoController
var _hero_card_hud_input: HeroCardHUDInputController
var _hero_skill_workflow_feedback: HeroSkillWorkflowFeedback
var _hero_overlay_safe_layout_root: HeroOverlaySafeLayoutRoot
var _gameplay_hud: CanvasLayer
var _blocking_modal_hud: CanvasLayer
var _blocking_modal_root: Control
var _top_left_panel: PanelContainer
var _hero_overlay_hud_minimum_report_pending: bool = false
var _last_hero_overlay_hud_minimum_size: Vector2 = Vector2(-1.0, -1.0)
var _subsystem_debug_overlay: CanvasLayer
var _placement_preview_root: Node2D
var _placement_preview_tower: Node2D
var _placement_attack_range_fill: Polygon2D
var _placement_attack_range_outline: Line2D
var _managed_towers: Array[Node2D]:
	get:
		return _get_managed_towers()
var _occupied_tower_footprints: Array[Dictionary]:
	get:
		return _get_managed_footprints()
var _enemies: Array[Node2D] = []
var _enemy_records: Array[Dictionary] = []
var _next_enemy_spawn_order: int = 0
var _debug_enabled: bool = false
var _placement_state: PlacementState = PlacementState.IDLE
var _preview_probe_active: bool = false
var _preview_probe_position: Vector2 = Vector2.ZERO
var _run_profile_override: Ch01RunProfile
var _run_global_status_registry: GlobalStatusRegistry
var _rogue_status_run_draft_core: RogueStatusRunDraftCore
var _rogue_status_d3_execution_port: RogueStatusD3ExecutionPort
## The sole run-scoped Currency owner. It intentionally has no UI or scene reference.
var _economy_service: EconomyService
var _core_profile: CoreProfile
var _hero_run_snapshot: HeroRunSnapshot
var _base_vital_bars: Ch01VitalBars
var _runtime_initialized: bool = false
var _run_readiness_stage: StringName = RUN_READINESS_STAGE_NOT_STARTED
var _run_failure_code: StringName = &""
var _run_ready_emission_count: int = 0
var _run_failed_emission_count: int = 0
var _run_lifecycle_generation: int = 0
var _scene_owned_timers: Array[Timer] = []
## Read-only compatibility projection for existing probes. This is not stored state.
var _energy: int:
	get:
		return get_economy_balance()
var _base_hp: int = 0
var _base_max_hp: int = 0
var _base_current_armor: int = 0
var _current_wave_index: int = -1
var _spawned_enemy_count: int = 0
var _resolved_enemy_count: int = 0
var _wave_in_progress: bool = false
var _wave_elapsed_s: float = 0.0
var _wave_generator: WaveSequenceGeneratorType
var _auto_start_waves: bool = false
var _time_scale: float = 1.0
var _is_game_paused: bool = false
var _is_failed: bool = false
var _is_victorious: bool = false
var _restart_scene_reload_requested: bool = false
var _return_to_lobby_requested: bool = false
var _selected_tower: Node2D
## Assigned only after a real TowerManager creation succeeds; never based on array order.
var _next_economy_tower_serial: int = 0
var _debug_enemy_self_effect_target_id: StringName = &""
## Presentation-only Debug history. Registry time and resolved values remain
## the runtime facts; this only distinguishes untouched and ended controls.
var _debug_status_effect_ever_triggered: Dictionary[StringName, bool] = {}
var _tower_selection_panel: PanelContainer
var _tower_selection_icon: TextureRect
var _tower_selection_title: Label
var _tower_selection_details: Label
var _tower_choice_row: HBoxContainer
var _tower_choice_tooltip_panel: PanelContainer
var _tower_choice_tooltip_title: Label
var _tower_choice_tooltip_details: Label
var _tower_choice_hovered_button: Button
var _tower_choice_focused_button: Button
var _tower_upgrade_button: Button
var _tower_sell_button: Button
## Debug/graybox-only player feedback. This reads settled runtime facts and owns no gameplay state.
var _minimum_feedback_root: Control
var _economy_feedback_label: Label
var _base_damage_feedback_label: Label
var _hero_redeploy_feedback_label: Label
var _minimum_feedback_tweens: Dictionary[StringName, Tween] = {}
var _minimum_feedback_event_history: Array[Dictionary] = []
var _last_economy_feedback_sequence: int = 0
var _last_hero_cooldown_remaining: float = 0.0
var _test_presentation_layer: CanvasLayer
var _test_loading_root: Control
var _test_loading_progress: ProgressBar
var _test_loading_status: Label
var _test_audio_toggle: Button
var _test_audio_status: Label
var _test_audio_muted: bool = false
var _test_loading_stage_history: Array[float] = []
var _test_audio_audible_events: Array[StringName] = []
var _test_audio_suppressed_events: Array[StringName] = []
var _test_audio_event_counts: Dictionary[StringName, int] = {}
var _test_audio_last_play_time_ms: Dictionary[StringName, int] = {}
var _test_audio_event_history: Array[Dictionary] = []
var _test_music_player: AudioStreamPlayer
var _test_music_state: StringName = &"stopped"


func _ready() -> void:
	_run_readiness_stage = RUN_READINESS_STAGE_INITIALIZING
	_setup_test_presentation_layer()
	_setup_test_audio_interface()
	await get_tree().process_frame
	_play_test_feedback(&"loading_start", 440.0)
	if not _initialize_run_profile():
		_publish_run_failed(&"run_profile_initialization_failed")
		return
	await _advance_test_loading_stage(1, "已建立单局运行配置")
	_setup_camera()
	await _advance_test_loading_stage(2, "已锁定固定相机")
	_setup_visuals()
	await _advance_test_loading_stage(3, "已接入场景运行对象")
	if not _setup_base_vital_bars():
		_publish_run_failed(&"base_vital_bars_initialization_failed")
		set_process(false)
		return
	await _advance_test_loading_stage(4, "已建立主城生命与护甲读数")
	if not _register_core_with_global_status_registry():
		_publish_run_failed(&"core_registry_initialization_failed")
		set_process(false)
		return
	await _advance_test_loading_stage(5, "已登记主城运行状态")
	_setup_logic()
	await _advance_test_loading_stage(6, "初始化完成，进入准备阶段")
	_set_debug_visible(OS.get_cmdline_user_args().has("--ch01-debug"))
	await _finish_test_loading_presentation()
	_set_test_music_state(&"prepare")
	if not _publish_run_ready():
		set_process(false)
		return

	if OS.get_cmdline_user_args().has("--ch01-placement-self-test"):
		_run_placement_self_test()
	if OS.get_cmdline_user_args().has("--ch01-combat-self-test"):
		_run_combat_self_test()

	if OS.get_cmdline_user_args().has("--ch01-build-mode"):
		_set_build_mode(true)
	_auto_start_waves = OS.get_cmdline_user_args().has(AUTO_WAVES_ARG)
	_time_scale = _get_time_scale_probe()

	_maybe_apply_base_hp_probe()
	_maybe_start_wave_probe()
	_maybe_apply_enemy_progress_probe()
	_maybe_apply_base_state_probe()
	_maybe_apply_preview_probe()
	await _maybe_run_enemy_action_probe()
	await _maybe_run_hero_action_probe()
	await _maybe_run_place_probe()
	await _maybe_run_test_place_probe()
	_maybe_apply_combat_distance_probe()
	await _maybe_run_confirm_probe()
	await _maybe_capture_screenshot()
	if OS.get_cmdline_user_args().has(QUIT_AFTER_TESTS_ARG):
		get_tree().quit()


func _initialize_run_profile() -> bool:
	var profile: Ch01RunProfile = _get_run_profile()
	if profile == null or not profile.is_valid():
		printerr("Ch01 Demo requires a valid Ch01RunProfile before initializing battle runtime.")
		set_process(false)
		return false
	_core_profile = profile.core_profile
	if _core_profile == null or not _core_profile.is_valid():
		printerr("Ch01 Demo requires a valid CoreProfile before initializing battle runtime.")
		set_process(false)
		return false
	_run_global_status_registry = GlobalStatusRegistryType.new() as GlobalStatusRegistry
	if _run_global_status_registry == null:
		printerr("Ch01 Demo could not create its run-scoped GlobalStatusRegistry.")
		set_process(false)
		return false
	_economy_service = EconomyService.new()
	if _economy_service == null or not _economy_service.begin_run(profile.initial_energy, &"ch01_run_initial_balance"):
		printerr("Ch01 Demo could not initialize its run-scoped EconomyService.")
		set_process(false)
		return false
	_economy_service.balance_changed.connect(_on_economy_balance_changed)
	var profile_service: PlayerProfileService = get_node_or_null("/root/PlayerProfileService") as PlayerProfileService
	_hero_run_snapshot = profile_service.create_hero_run_snapshot(profile) if profile_service != null else null
	if _hero_run_snapshot == null or not _hero_run_snapshot.is_valid():
		printerr("Ch01 Demo requires a valid immutable HeroRunSnapshot before initializing battle runtime.")
		set_process(false)
		return false
	var rogue_status_snapshot: RogueStatusRunSnapshot = profile_service.create_rogue_status_run_snapshot() if profile_service != null else null
	_rogue_status_run_draft_core = RogueStatusRunDraftCoreScript.new(
		rogue_status_snapshot,
		profile.rogue_status_draft_seed,
		profile.rogue_status_willpower_threshold,
		profile.rogue_status_maximum_draft_count,
		profile.rogue_status_minimum_draft_gap_s,
		profile.rogue_status_reroll_count,
	) as RogueStatusRunDraftCore
	if _rogue_status_run_draft_core == null or not _rogue_status_run_draft_core.is_ready():
		printerr("Ch01 Demo requires a valid immutable RogueStatusRunSnapshot before initializing D2 run scope.")
		set_process(false)
		return false
	var rogue_status_catalog: RogueStatusCatalog = profile_service.get_rogue_status_catalog() if profile_service != null else null
	_rogue_status_d3_execution_port = RogueStatusD3ExecutionPortScript.new(
		rogue_status_snapshot,
		rogue_status_catalog,
		_run_global_status_registry,
	) as RogueStatusD3ExecutionPort
	var d3_readiness: RogueStatusD3ExecutionPort.D3ExecutionReadiness = (
		_rogue_status_d3_execution_port.get_readiness()
		if _rogue_status_d3_execution_port != null
		else null
	)
	if d3_readiness == null or not d3_readiness.ready or not _rogue_status_run_draft_core.set_execution_port(_rogue_status_d3_execution_port):
		printerr("Ch01 Demo requires a ready D3 execution port before enabling D2 offers.")
		set_process(false)
		return false
	_base_hp = _core_profile.get_effective_max_health() + _hero_run_snapshot.get_core_max_hp_bonus()
	_base_max_hp = _base_hp
	_base_current_armor = _core_profile.get_effective_armor_max()
	_runtime_initialized = true
	return true


func _get_run_profile() -> Ch01RunProfile:
	return _run_profile_override if _run_profile_override != null else CH01_RUN_PROFILE


func get_economy_balance() -> int:
	return _economy_service.get_balance() if _economy_service != null else 0


func get_economy_available_balance() -> int:
	return _economy_service.get_available_balance() if _economy_service != null else 0


func get_economy_transaction_snapshots() -> Array[EconomyTransaction]:
	return _economy_service.get_transaction_snapshots() if _economy_service != null else []


func get_economy_transaction_count() -> int:
	return _economy_service.get_transaction_count() if _economy_service != null else 0


func get_run_readiness_snapshot() -> Dictionary:
	var path: Path2D = _build_enemy_path()
	var profile_service: PlayerProfileService = get_node_or_null("/root/PlayerProfileService") as PlayerProfileService
	var profile_snapshot: Dictionary = profile_service.get_profile_snapshot() if profile_service != null else {}
	var scene_runtime_path: String = str(_scene_runtime.get_path()) if _scene_runtime != null and is_instance_valid(_scene_runtime) and _scene_runtime.is_inside_tree() else ""
	var d3_readiness: RogueStatusD3ExecutionPort.D3ExecutionReadiness = (
		_rogue_status_d3_execution_port.get_readiness()
		if _rogue_status_d3_execution_port != null
		else null
	)
	return {
		"schema_version": 1,
		"stage": _run_readiness_stage,
		"ready": _run_readiness_stage == RUN_READINESS_STAGE_READY and _run_ready_emission_count == 1 and _run_failure_code.is_empty(),
		"failure_code": _run_failure_code,
		"run_ready_emission_count": _run_ready_emission_count,
		"run_failed_emission_count": _run_failed_emission_count,
		"runtime_initialized": _runtime_initialized,
		"scene_runtime_path": scene_runtime_path,
		"r4_path_ready": path != null and path.curve != null and path.curve.get_baked_length() > 0.0,
		"hero_run_snapshot_ready": _hero_run_snapshot != null and _hero_run_snapshot.is_valid(),
		"d1_profile_revision": int(profile_snapshot.get("profile_revision", -1)),
		"rogue_status_snapshot_ready": _rogue_status_run_draft_core != null and _rogue_status_run_draft_core.is_ready(),
		"d2_run_scope_ready": _rogue_status_run_draft_core != null and _rogue_status_run_draft_core.is_ready(),
		"d3_execution_port_ready": d3_readiness != null and d3_readiness.ready,
		"d3_execution_port_reason": d3_readiness.reason if d3_readiness != null else RogueStatusRunDraftCore.EXECUTION_PORT_UNAVAILABLE,
		"registry_ready": _run_global_status_registry != null,
		"economy_ready": _economy_service != null and _economy_service.is_initialized(),
		"hero_ready": _hero_card_controller != null and is_instance_valid(_hero_card_controller),
		"tower_ready": _tower_manager != null and is_instance_valid(_tower_manager),
		"wave_ready": _wave_button != null and is_instance_valid(_wave_button),
		"run_profile_seed": _get_run_profile().rogue_status_draft_seed if _get_run_profile() != null else -1,
		"lifecycle_generation": _run_lifecycle_generation,
	}


func get_run_runtime_snapshot() -> Dictionary:
	var enemy_snapshots: Array[Dictionary] = []
	for record: Dictionary in _enemy_records:
		enemy_snapshots.append(_make_enemy_runtime_snapshot(record))
	return {
		"schema_version": 1,
		"readiness": get_run_readiness_snapshot(),
		"wave_in_progress": _wave_in_progress,
		"current_wave_index": _current_wave_index,
		"spawned_enemy_count": _spawned_enemy_count,
		"resolved_enemy_count": _resolved_enemy_count,
		"enemy_records": enemy_snapshots,
		"economy_balance": get_economy_balance(),
		"economy_transaction_count": get_economy_transaction_count(),
		"d2_runtime": get_rogue_status_run_draft_snapshot(),
	}


func _get_run_readiness_failure_code() -> StringName:
	if not _run_failure_code.is_empty():
		return _run_failure_code
	if not _runtime_initialized:
		return &"runtime_not_initialized"
	var path: Path2D = _build_enemy_path()
	if path == null or path.curve == null or path.curve.get_baked_length() <= 0.0:
		return &"r4_path_unavailable"
	if _hero_run_snapshot == null or not _hero_run_snapshot.is_valid():
		return &"hero_run_snapshot_unavailable"
	if _rogue_status_run_draft_core == null or not _rogue_status_run_draft_core.is_ready():
		return &"rogue_status_snapshot_or_d2_run_scope_unavailable"
	if _rogue_status_d3_execution_port == null or not _rogue_status_d3_execution_port.get_readiness().ready:
		return &"rogue_status_d3_execution_port_unavailable"
	if _run_global_status_registry == null:
		return &"global_status_registry_unavailable"
	if _economy_service == null or not _economy_service.is_initialized():
		return &"economy_service_unavailable"
	if _tower_manager == null or not is_instance_valid(_tower_manager):
		return &"tower_runtime_unavailable"
	if _hero_card_controller == null or not is_instance_valid(_hero_card_controller):
		return &"hero_runtime_unavailable"
	if _wave_button == null or not is_instance_valid(_wave_button):
		return &"wave_entry_unavailable"
	return &""


func _publish_run_ready() -> bool:
	var failure_code: StringName = _get_run_readiness_failure_code()
	if not failure_code.is_empty():
		_publish_run_failed(failure_code)
		return false
	if _run_ready_emission_count != 0:
		_publish_run_failed(&"run_ready_emitted_more_than_once")
		return false
	_run_readiness_stage = RUN_READINESS_STAGE_READY
	_run_ready_emission_count += 1
	run_ready.emit(get_run_readiness_snapshot())
	return true


func _publish_run_failed(failure_code: StringName) -> void:
	if failure_code.is_empty() or _run_readiness_stage == RUN_READINESS_STAGE_READY:
		return
	_run_readiness_stage = RUN_READINESS_STAGE_FAILED
	_run_failure_code = failure_code
	if _run_failed_emission_count == 0:
		_run_failed_emission_count += 1
		run_failed.emit(_run_failure_code, get_run_readiness_snapshot())


func _on_economy_balance_changed(_new_balance: int, _previous_balance: int) -> void:
	_show_settled_economy_feedback()
	_refresh_gameplay_hud()


func _can_spend_energy(amount: int) -> bool:
	return _economy_service != null and _economy_service.is_initialized() and amount > 0 and get_economy_balance() >= amount


func _can_receive_energy(amount: int) -> bool:
	return _economy_service != null and _economy_service.is_initialized() and amount > 0


func _get_tower_economy_id(tower: Node2D) -> StringName:
	return tower.get_meta(&"economy_tower_id", &"") as StringName if tower != null and is_instance_valid(tower) else &""


func _make_tower_transaction_source(tower: Node2D, event_name: StringName) -> StringName:
	var economy_tower_id: StringName = _get_tower_economy_id(tower)
	return StringName("%s_%s" % [economy_tower_id, event_name]) if not economy_tower_id.is_empty() and not event_name.is_empty() else &""


func _make_enemy_kill_transaction_source(record: Dictionary) -> StringName:
	var spawn_order: int = int(record.get("spawn_order", -1))
	return StringName("ch01_run_kill_enemy_%d" % spawn_order) if spawn_order >= 0 else &""


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_refresh_camera_for_viewport()
		_refresh_result_label_layout()


func _process(delta: float) -> void:
	if not _runtime_initialized or _is_game_paused or _return_to_lobby_requested:
		return
	_update_placement_preview()
	if _is_failed or _is_victorious:
		return

	var scaled_delta: float = delta * _time_scale
	if _run_global_status_registry == null or not _run_global_status_registry.advance(scaled_delta):
		push_error("Ch01 Demo requires a valid advancing GlobalStatusRegistry.")
		set_process(false)
		return
	if _debug_enabled:
		_refresh_debug_enemy_status_markers()
	_process_wave_spawning(scaled_delta)
	_update_enemy_movement(scaled_delta)
	_process_antibody_node_attacks(scaled_delta)
	if _hero_card_controller != null:
		_hero_card_controller.call("tick", scaled_delta)
		_observe_hero_redeploy_ready()


func _update_enemy_movement(delta: float) -> void:
	for record: Dictionary in _enemy_records.duplicate():
		if not bool(record.get("active", false)):
			continue
		var follow: PathFollow2D = record.get("follow") as PathFollow2D
		var enemy: Node2D = record.get("enemy") as Node2D
		if follow == null or enemy == null or not is_instance_valid(follow) or not is_instance_valid(enemy):
			continue

		var hero_adapter: HeroCardEnemyAdapter = record.get("hero_card_adapter") as HeroCardEnemyAdapter
		if hero_adapter != null and hero_adapter.is_movement_paused():
			hero_adapter.enforce_movement_pause()
		else:
			var move_speed: float = _resolve_enemy_move_speed(record)
			if not is_finite(move_speed) or move_speed <= 0.0:
				push_error("Ch01 enemy record has an invalid shared move speed; movement is stopped fail-closed.")
				continue
			follow.progress += move_speed * delta
		record["progress"] = follow.progress
		if _has_reached_goal_absorption(follow):
			_on_enemy_reached_base(record)


func _input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo and key_event.keycode == KEY_D:
		_set_debug_visible(not _debug_enabled)
		return
	if key_event != null and key_event.pressed and not key_event.echo and key_event.keycode == KEY_F6:
		_toggle_tower_system_debug()
		return
	if key_event != null and key_event.pressed and not key_event.echo and key_event.keycode == KEY_F7:
		_toggle_hero_card_system_debug()
		return
	if key_event != null and key_event.pressed and not key_event.echo:
		match key_event.keycode:
			KEY_H:
				_trigger_enemy_action(&"hit")
				return
			KEY_J:
				_trigger_enemy_action(&"attack")
				return
			KEY_K:
				_trigger_enemy_action(&"death")
				return
			KEY_1:
				_set_base_state(&"healthy")
				return
			KEY_2:
				_set_base_state(&"hit")
				return
			KEY_3:
				_set_base_state(&"damaged")
				return
			KEY_4:
				_set_base_state(&"critical")
				return
			KEY_5:
				_set_base_state(&"healed")
				return
			KEY_A:
				_trigger_neutral_tower_debug_action()
				return



func _unhandled_input(event: InputEvent) -> void:
	if _is_game_paused:
		return
	var mouse_event: InputEventMouseButton = event as InputEventMouseButton
	if mouse_event == null or not mouse_event.pressed:
		return
	if _is_placement_preview_active():
		if mouse_event.button_index == MOUSE_BUTTON_RIGHT:
			_set_build_mode(false)
			return
		if mouse_event.button_index == MOUSE_BUTTON_LEFT:
			_confirm_antibody_node_placement(get_global_mouse_position())
		return
	if mouse_event.button_index == MOUSE_BUTTON_LEFT:
		_select_tower_at(get_global_mouse_position())


func _confirm_antibody_node_placement(point: Vector2) -> bool:
	if not _is_placement_preview_active():
		return false

	var placed: bool = _try_place_antibody_node(point, true)
	if not placed:
		_print_placement_message(point, false, "preview cancelled")
	_set_build_mode(false)
	return placed


func _confirm_neutral_tower_placement(point: Vector2) -> bool:
	return _confirm_antibody_node_placement(point)


func _setup_test_presentation_layer() -> void:
	_test_presentation_layer = CanvasLayer.new()
	_test_presentation_layer.name = "TestPresentationLayer"
	_test_presentation_layer.layer = 80
	_test_presentation_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_test_presentation_layer)

	_test_loading_root = Control.new()
	_test_loading_root.name = "TestLoadingOverlay"
	_test_loading_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_test_loading_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_test_presentation_layer.add_child(_test_loading_root)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "TestLoadingBackdrop"
	backdrop.color = Color(0.025, 0.055, 0.105, 1.0)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_test_loading_root.add_child(backdrop)
	var accent_top: ColorRect = ColorRect.new()
	accent_top.name = "TestLoadingAccentTop"
	accent_top.color = Color(0.12, 0.72, 0.9, 1.0)
	accent_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	accent_top.offset_bottom = 14.0
	_test_loading_root.add_child(accent_top)
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TestLoadingPanel"
	panel.anchor_left = 0.08
	panel.anchor_top = 0.10
	panel.anchor_right = 0.92
	panel.anchor_bottom = 0.90
	_test_loading_root.add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "TestLoadingResponsiveMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "TestLoadingResponsiveRows"
	rows.add_theme_constant_override("separation", 12)
	margin.add_child(rows)
	var header: HBoxContainer = HBoxContainer.new()
	header.name = "TestLoadingHeader"
	rows.add_child(header)
	var title: Label = Label.new()
	title.name = "TestLoadingTitle"
	title.text = "LOADING / 加载"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_test_audio_toggle = Button.new()
	_test_audio_toggle.name = "TestAudioMuteToggle"
	_test_audio_toggle.toggle_mode = true
	_test_audio_toggle.text = "测试声音：开启（点击静音）"
	_test_audio_toggle.pressed.connect(_on_test_audio_toggle_pressed)
	header.add_child(_test_audio_toggle)
	var badge: Label = Label.new()
	badge.name = "TestPresentationBadge"
	badge.text = TEST_PRESENTATION_NOTICE
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 17)
	badge.add_theme_color_override("font_color", Color(0.74, 0.9, 1.0, 1.0))
	rows.add_child(badge)
	var placeholder: ColorRect = ColorRect.new()
	placeholder.name = "TestLoadingIconPlaceholder"
	placeholder.color = Color(0.16, 0.38, 0.58, 1.0)
	placeholder.custom_minimum_size = Vector2(88.0, 40.0)
	rows.add_child(placeholder)
	_test_loading_status = Label.new()
	_test_loading_status.name = "TestLoadingStatus"
	_test_loading_status.text = "等待真实初始化阶段"
	_test_loading_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_test_loading_status)
	_test_loading_progress = ProgressBar.new()
	_test_loading_progress.name = "TestLoadingProgress"
	_test_loading_progress.min_value = 0.0
	_test_loading_progress.max_value = float(TEST_LOADING_STAGE_COUNT)
	_test_loading_progress.value = 0.0
	_test_loading_progress.show_percentage = true
	_test_loading_stage_history.append(0.0)
	_test_loading_progress.custom_minimum_size = Vector2(0.0, 30.0)
	rows.add_child(_test_loading_progress)
	_test_audio_status = Label.new()
	_test_audio_status.name = "TestAudioStatus"
	_test_audio_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_test_audio_status.text = "测试音效事件：等待加载开始"
	rows.add_child(_test_audio_status)


func _advance_test_loading_stage(completed_stage_count: int, status_text: String) -> void:
	if _test_loading_progress != null:
		_test_loading_progress.value = clampi(completed_stage_count, 0, TEST_LOADING_STAGE_COUNT)
		_test_loading_stage_history.append(_test_loading_progress.value)
	if _test_loading_status != null:
		_test_loading_status.text = status_text
	await get_tree().process_frame


func _finish_test_loading_presentation() -> void:
	_play_test_feedback(&"loading_complete", 660.0)
	if _test_loading_root == null:
		return
	var fade: Tween = create_tween()
	fade.tween_property(_test_loading_root, "modulate:a", 0.0, 0.28)
	await fade.finished
	_test_loading_root.visible = false


func _on_test_audio_toggle_pressed() -> void:
	_set_test_audio_muted(_test_audio_toggle.button_pressed if _test_audio_toggle != null else false)


func _set_test_audio_muted(value: bool) -> void:
	_test_audio_muted = value
	if _test_music_player != null:
		if value:
			_test_music_player.stop()
		elif _test_music_state == &"prepare" or _test_music_state == &"battle":
			_test_music_player.play()
	if _test_audio_toggle != null:
		_test_audio_toggle.button_pressed = value
		_test_audio_toggle.text = "测试声音：静音（点击开启）" if value else "测试声音：开启（点击静音）"
	if _test_audio_status != null:
		_test_audio_status.text = "测试声音已静音" if value else "测试声音已开启"


func _setup_test_audio_interface() -> void:
	_test_music_player = AudioStreamPlayer.new()
	_test_music_player.name = "TestMusicPlayer"
	_test_music_player.bus = &"Master"
	_test_music_player.volume_db = TEST_MUSIC_VOLUME_DB
	_test_music_player.stream = _create_test_music_stream()
	add_child(_test_music_player)


func _connect_test_tower_audio_signals(tower: Node2D) -> void:
	if tower == null or not is_instance_valid(tower):
		return
	if tower.has_signal(&"projectile_fired") and not tower.is_connected(&"projectile_fired", _on_test_tower_projectile_fired):
		tower.connect(&"projectile_fired", _on_test_tower_projectile_fired)
	if tower.has_signal(&"hit_vfx_spawned") and not tower.is_connected(&"hit_vfx_spawned", _on_test_tower_projectile_hit_settled):
		tower.connect(&"hit_vfx_spawned", _on_test_tower_projectile_hit_settled)


func _connect_test_hero_audio_signals() -> void:
	if _hero_card_controller == null or not is_instance_valid(_hero_card_controller):
		return
	var binder: Node = _hero_card_controller.call("get_visual_binder") as Node
	if binder == null or not is_instance_valid(binder):
		return
	if binder.has_signal(&"visual_projectile_aimed") and not binder.is_connected(&"visual_projectile_aimed", _on_test_hero_projectile_fired):
		binder.connect(&"visual_projectile_aimed", _on_test_hero_projectile_fired)
	if binder.has_signal(&"visual_projectile_impacted") and not binder.is_connected(&"visual_projectile_impacted", _on_test_hero_projectile_hit_settled):
		binder.connect(&"visual_projectile_impacted", _on_test_hero_projectile_hit_settled)


func _on_test_tower_projectile_fired(_projectile: Sprite2D, _target: Node2D, _direction: StringName) -> void:
	_play_test_sfx(&"tower_projectile_fired", 520.0, 0.0, &"pulse")


func _on_test_tower_projectile_hit_settled(_position_world: Vector2, _target: Node2D) -> void:
	_play_test_sfx(&"tower_projectile_hit", 230.0, 0.0, &"impact")


func _on_test_hero_projectile_fired(_projectile: Variant, _muzzle_world: Vector2, _target_world: Vector2, _direction_error_degrees: float) -> void:
	_play_test_sfx(&"hero_projectile_fired", 780.0, 0.0, &"pulse")


func _on_test_hero_projectile_hit_settled(_target: Node2D, _position_world: Vector2, _damage: int) -> void:
	_play_test_sfx(&"hero_projectile_hit", 340.0, 0.0, &"impact")


func _set_test_music_state(next_state: StringName) -> void:
	_test_music_state = next_state
	if _test_music_player == null:
		return
	if _test_audio_muted or next_state == &"stopped" or next_state == &"victory" or next_state == &"defeat":
		_test_music_player.stop()
		return
	_test_music_player.pitch_scale = 1.0 if next_state == &"prepare" else 1.10
	if not _test_music_player.playing:
		_test_music_player.play()
	print("Ch01 test music state=%s muted=%s" % [next_state, _test_audio_muted])


func _play_test_feedback(event_name: StringName, frequency_hz: float) -> void:
	_play_test_sfx(event_name, frequency_hz)


func _play_test_sfx(event_name: StringName, frequency_hz: float, throttle_s: float = 0.0, tone_shape: StringName = &"sine") -> void:
	var now_ms: int = Time.get_ticks_msec()
	var previous_ms: int = int(_test_audio_last_play_time_ms.get(event_name, -1000000))
	if throttle_s > 0.0 and now_ms - previous_ms < roundi(throttle_s * 1000.0):
		return
	_test_audio_last_play_time_ms[event_name] = now_ms
	if _test_audio_muted:
		_test_audio_suppressed_events.append(event_name)
		_test_audio_event_counts[event_name] = int(_test_audio_event_counts.get(event_name, 0)) + 1
		_record_test_audio_event(event_name, &"suppressed", now_ms)
		if _test_audio_status != null:
			_test_audio_status.text = "测试音效已静音：%s" % event_name
		print("Ch01 test presentation audio suppressed event=%s" % event_name)
		return
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = "TestPresentationTone_%s" % event_name
	player.stream = _create_test_tone_stream(frequency_hz, tone_shape)
	player.bus = &"Master"
	player.volume_db = TEST_TONE_VOLUME_DB
	add_child(player)
	player.play()
	_test_audio_audible_events.append(event_name)
	_test_audio_event_counts[event_name] = int(_test_audio_event_counts.get(event_name, 0)) + 1
	_record_test_audio_event(event_name, &"played", now_ms)
	if _test_audio_status != null:
		_test_audio_status.text = "测试音效已触发：%s" % event_name
	print("Ch01 test presentation audio played event=%s" % event_name)
	var release_timer: Timer = _schedule_scene_owned_timer(TEST_TONE_DURATION_S + 0.08, player.queue_free)
	if release_timer == null:
		player.queue_free()


func _schedule_scene_owned_timer(wait_time_s: float, timeout_callback: Callable) -> Timer:
	if wait_time_s <= 0.0 or not timeout_callback.is_valid():
		return null
	var timer: Timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = wait_time_s
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_scene_owned_timers.append(timer)
	timer.timeout.connect(timeout_callback, CONNECT_ONE_SHOT)
	timer.timeout.connect(_release_scene_owned_timer.bind(timer), CONNECT_ONE_SHOT)
	add_child(timer)
	timer.start()
	return timer


func _release_scene_owned_timer(timer: Timer) -> void:
	_scene_owned_timers.erase(timer)
	if timer != null and is_instance_valid(timer):
		timer.queue_free()


func _record_test_audio_event(event_name: StringName, delivery: StringName, timestamp_ms: int) -> void:
	_test_audio_event_history.append({
		"event": event_name,
		"delivery": delivery,
		"timestamp_ms": timestamp_ms,
	})


func _create_test_tone_stream(frequency_hz: float, tone_shape: StringName = &"sine") -> AudioStreamWAV:
	var sample_count: int = roundi(TEST_TONE_SAMPLE_RATE * TEST_TONE_DURATION_S)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)
	for index: int in sample_count:
		var normalized_time: float = float(index) / float(maxi(sample_count - 1, 1))
		var envelope: float = sin(normalized_time * PI)
		var phase: float = TAU * frequency_hz * float(index) / float(TEST_TONE_SAMPLE_RATE)
		var signal_value: float = sin(phase)
		if tone_shape == &"pulse":
			signal_value = sin(phase) * 0.72 + sin(phase * 2.0) * 0.28
		elif tone_shape == &"impact":
			signal_value = sin(phase * 0.55) * 0.68 + sin(phase * 1.65) * 0.32
		pcm.encode_s16(index * 2, roundi(signal_value * envelope * TEST_TONE_PEAK_SAMPLE))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = TEST_TONE_SAMPLE_RATE
	stream.stereo = false
	stream.data = pcm
	return stream


func _create_test_music_stream() -> AudioStreamWAV:
	var sample_count: int = roundi(TEST_MUSIC_SAMPLE_RATE * TEST_MUSIC_DURATION_S)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)
	var melody_hz: PackedFloat32Array = PackedFloat32Array([392.0, 440.0, 523.25, 440.0, 493.88, 440.0, 392.0, 329.63, 392.0, 493.88, 587.33, 493.88, 440.0, 392.0, 329.63, 293.66])
	var bass_hz: PackedFloat32Array = PackedFloat32Array([130.81, 146.83, 164.81, 146.83])
	for index: int in sample_count:
		var time_s: float = float(index) / float(TEST_MUSIC_SAMPLE_RATE)
		var phrase_step: int = mini(int(floor(time_s / TEST_MUSIC_BEAT_DURATION_S)), melody_hz.size() - 1)
		var step_time: float = fmod(time_s, TEST_MUSIC_BEAT_DURATION_S)
		var normalized_step_time: float = step_time / TEST_MUSIC_BEAT_DURATION_S
		var melody_envelope: float = sin(clampf(normalized_step_time, 0.0, 1.0) * PI) * 0.76
		var bass_envelope: float = exp(-normalized_step_time * 3.6)
		var beat_envelope: float = exp(-normalized_step_time * 14.0)
		var melody: float = sin(TAU * melody_hz[phrase_step] * time_s) * melody_envelope
		var bass: float = sin(TAU * bass_hz[phrase_step / 4] * time_s) * bass_envelope
		var beat: float = sin(TAU * 72.0 * time_s) * beat_envelope
		var signal_value: float = melody * 0.54 + bass * 0.28 + beat * 0.18
		pcm.encode_s16(index * 2, roundi(signal_value * 6800.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = TEST_MUSIC_SAMPLE_RATE
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	stream.data = pcm
	return stream


func get_test_presentation_snapshot() -> Dictionary:
	return {
		"loading_visible": _test_loading_root != null and _test_loading_root.visible,
		"loading_progress": _test_loading_progress.value if _test_loading_progress != null else -1.0,
		"loading_history": _test_loading_stage_history.duplicate(),
		"audio_muted": _test_audio_muted,
		"audio_audible_events": _test_audio_audible_events.duplicate(),
		"audio_suppressed_events": _test_audio_suppressed_events.duplicate(),
		"audio_event_counts": _test_audio_event_counts.duplicate(),
		"audio_event_history": _test_audio_event_history.duplicate(true),
		"music_state": _test_music_state,
		"music_playing": _test_music_player != null and _test_music_player.playing,
		"music_loop_duration_s": TEST_MUSIC_DURATION_S,
		"music_phrase_step_count": 16,
		"music_is_test_only": true,
		"music_volume_db": TEST_MUSIC_VOLUME_DB,
		"audio_duration_s": TEST_TONE_DURATION_S,
		"audio_volume_db": TEST_TONE_VOLUME_DB,
		"audio_peak_sample": TEST_TONE_PEAK_SAMPLE,
		"tower_choice_tooltip": _get_tower_choice_tooltip_snapshot(),
		"hero_skill_workflow": _hero_skill_workflow_feedback.call("get_workflow_snapshot") as Dictionary if _hero_skill_workflow_feedback != null else {},
		"hero_overlay_layout": get_hero_overlay_layout_contract_snapshot(),
		"hero_core_appearance_reference": _hero_run_snapshot.get_core_appearance_reference() if _hero_run_snapshot != null else &"",
	}


func get_hero_overlay_layout_contract_snapshot() -> Dictionary:
	return _hero_overlay_safe_layout_root.get_layout_contract_snapshot() if _hero_overlay_safe_layout_root != null and is_instance_valid(_hero_overlay_safe_layout_root) else {}


func _get_tower_choice_tooltip_snapshot() -> Dictionary:
	return {
		"visible": _tower_choice_tooltip_panel != null and _tower_choice_tooltip_panel.visible,
		"title": _tower_choice_tooltip_title.text if _tower_choice_tooltip_title != null else "",
		"details": _tower_choice_tooltip_details.text if _tower_choice_tooltip_details != null else "",
		"option_id": _tower_choice_tooltip_panel.get_meta("tower_choice_option_id", &"") as StringName if _tower_choice_tooltip_panel != null else &"",
		"disabled_reason": _tower_choice_tooltip_panel.get_meta("tower_choice_disabled_reason", &"") as StringName if _tower_choice_tooltip_panel != null else &"",
	}


func get_minimum_visual_feedback_snapshot() -> Dictionary:
	return {
		"events": _minimum_feedback_event_history.duplicate(true),
		"economy_visible": _economy_feedback_label != null and _economy_feedback_label.visible,
		"economy_text": _economy_feedback_label.text if _economy_feedback_label != null else "",
		"base_damage_visible": _base_damage_feedback_label != null and _base_damage_feedback_label.visible,
		"base_damage_text": _base_damage_feedback_label.text if _base_damage_feedback_label != null else "",
		"hero_redeploy_visible": _hero_redeploy_feedback_label != null and _hero_redeploy_feedback_label.visible,
		"hero_redeploy_text": _hero_redeploy_feedback_label.text if _hero_redeploy_feedback_label != null else "",
		"last_economy_sequence": _last_economy_feedback_sequence,
		"last_cooldown_remaining": _last_hero_cooldown_remaining,
	}


func _setup_camera() -> void:
	var camera: Camera2D = get_node_or_null("MainCamera") as Camera2D
	if camera == null:
		camera = Camera2D.new()
		camera.name = "MainCamera"
		add_child(camera)

	_main_camera = camera
	camera.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	camera.position = CANVAS_CENTER
	camera.enabled = true
	_refresh_camera_for_viewport()


func _refresh_camera_for_viewport() -> void:
	if _main_camera == null:
		return

	var viewport_size: Vector2 = get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	var zoom_factor: float = minf(viewport_size.x / CANVAS_SIZE.x, viewport_size.y / CANVAS_SIZE.y)
	_main_camera.position = CANVAS_CENTER
	_main_camera.zoom = Vector2(zoom_factor, zoom_factor)


func _setup_visuals() -> void:
	_scene_runtime = %SceneRuntime as Node2D
	if _scene_runtime == null:
		push_error("Ch01 demo requires the formal Ch01 scene runtime instance.")
		return
	_lotus_core = _scene_runtime.get_node_or_null("BaseState") as Node2D


func _setup_base_vital_bars() -> bool:
	if _lotus_core == null or _core_profile == null:
		push_error("Ch01 Demo requires a core visual and CoreProfile for vital bars.")
		return false
	var armor_max: int = _core_profile.get_effective_armor_max()
	if _base_max_hp <= 0 or armor_max < 0:
		push_error("Ch01 Demo requires valid core HP and armor values for vital bars.")
		return false
	_base_vital_bars = Ch01VitalBarsScript.new() as Ch01VitalBars
	if _base_vital_bars == null or not _base_vital_bars.configure(_base_max_hp, armor_max, 112.0):
		_base_vital_bars = null
		push_error("Ch01 Demo could not configure core vital bars.")
		return false
	_base_vital_bars.name = "CoreVitalBars"
	_base_vital_bars.z_as_relative = false
	_base_vital_bars.z_index = WorldCombatVisualsScript.CORE_STATUS_Z_INDEX
	_lotus_core.add_child(_base_vital_bars)
	_position_base_vital_bars()
	_refresh_base_vital_bars()
	return true


func _position_base_vital_bars() -> void:
	if _base_vital_bars == null or not _lotus_core is Sprite2D:
		return
	var core_sprite: Sprite2D = _lotus_core as Sprite2D
	var texture: Texture2D = core_sprite.texture
	if texture == null:
		return
	_base_vital_bars.position = Vector2(0.0, core_sprite.offset.y - texture.get_size().y * 0.5 - 22.0)


func _refresh_base_vital_bars() -> void:
	if _base_vital_bars != null:
		_base_vital_bars.set_values(_base_hp, _base_current_armor)


func _register_core_with_global_status_registry() -> bool:
	if _lotus_core == null or _core_profile == null or not _core_profile.is_valid() or _run_global_status_registry == null:
		push_error("Ch01 Demo requires a valid core visual, CoreProfile, and run-scoped registry.")
		return false
	if not _run_global_status_registry.register_target(CORE_STATUS_TARGET_ID, StatusEffectProfile.TARGET_CATEGORY_CORE, _core_profile.shared_stat_block):
		push_error("Ch01 Demo could not register the core shared-stat owner.")
		return false
	_lotus_core.tree_exiting.connect(_on_lotus_core_tree_exiting, CONNECT_ONE_SHOT)
	return true


func _setup_logic() -> void:
	_placement_adapter = PlacementRegionAdapter.new()
	if not _placement_adapter.is_valid():
		push_error("Ch01 R4 placement adapter could not load its project-contained contract.")
		return
	_placement_validator = _placement_adapter.create_validator()
	_debug_root = Node2D.new()
	_debug_root.name = "LogicRoot"
	_debug_root.z_as_relative = false
	_debug_root.z_index = WorldCombatVisualsScript.DEBUG_Z_INDEX
	add_child(_debug_root)

	_enemy_path_line = _add_path_line(_debug_root)
	_setup_path_direction_markers()

	_click_markers = Node2D.new()
	_click_markers.name = "TowerPlacementTest"
	_click_markers.z_index = 30
	_debug_root.add_child(_click_markers)

	_placement_region_sprite = Sprite2D.new()
	_placement_region_sprite.name = "DerivedPlacementRegion"
	_placement_region_sprite.centered = false
	_placement_region_sprite.z_as_relative = false
	_placement_region_sprite.z_index = 42
	_placement_region_sprite.visible = false
	add_child(_placement_region_sprite)

	_setup_towers()
	_setup_hero_card_controller()
	_setup_gameplay_hud()
	_setup_hero_card_hud_input()
	_setup_debug_hud()
	_setup_subsystem_debug_overlay()


func _add_path_line(parent: Node) -> Line2D:
	var line: Line2D = Line2D.new()
	line.name = "EnemyPathPreview"
	line.width = 6.0
	line.default_color = Color(1.0, 0.95, 0.18, 0.95)
	line.z_index = 24

	line.points = _placement_adapter.get_centerline()
	parent.add_child(line)
	return line


func _setup_path_direction_markers() -> void:
	var path: Path2D = _build_enemy_path()
	if path == null or path.curve == null:
		push_error("Ch01 Demo requires a Path2D curve for path-direction markers.")
		return
	var baked_length: float = path.curve.get_baked_length()
	if not is_finite(baked_length) or baked_length <= 0.0:
		push_error("Ch01 Demo requires a finite positive Path2D baked length for path-direction markers.")
		return
	_path_direction_markers = Node2D.new()
	_path_direction_markers.name = "PathDirectionMarkers"
	_path_direction_markers.z_as_relative = false
	_path_direction_markers.z_index = WorldCombatVisualsScript.GROUND_COMBAT_VFX_Z_INDEX
	add_child(_path_direction_markers)
	for progress_ratio: float in PATH_DIRECTION_MARKER_PROGRESS_RATIOS:
		var local_marker_transform: Transform2D = path.curve.sample_baked_with_rotation(clampf(progress_ratio, 0.0, 1.0) * baked_length, true)
		var marker_transform: Transform2D = path.global_transform * local_marker_transform
		var marker: Polygon2D = Polygon2D.new()
		marker.name = "DirectionArrow_%03d" % roundi(progress_ratio * 1000.0)
		marker.global_position = marker_transform.origin
		marker.global_rotation = marker_transform.get_rotation()
		marker.polygon = PackedVector2Array([Vector2(-16.0, -10.0), Vector2(16.0, 0.0), Vector2(-16.0, 10.0), Vector2(-7.0, 0.0)])
		marker.color = PATH_DIRECTION_MARKER_COLOR
		_path_direction_markers.add_child(marker)
	_refresh_path_direction_markers_visibility()


func _refresh_path_direction_markers_visibility() -> void:
	if _path_direction_markers != null:
		_path_direction_markers.visible = _runtime_initialized and _current_wave_index < 0 and not _is_failed and not _is_victorious


func get_path_direction_marker_snapshots() -> Array[Dictionary]:
	var snapshots: Array[Dictionary] = []
	if _path_direction_markers == null:
		return snapshots
	for child: Node in _path_direction_markers.get_children():
		var marker: Polygon2D = child as Polygon2D
		if marker != null:
			snapshots.append({"name": marker.name, "position": marker.global_position, "rotation": marker.global_rotation, "visible": marker.visible and _path_direction_markers.visible})
	return snapshots


func _build_enemy_path() -> Path2D:
	if _scene_runtime == null or not _scene_runtime.has_method("get_path_2d"):
		return null
	return _scene_runtime.call("get_path_2d") as Path2D


func _get_goal_absorption_progress() -> float:
	if _scene_runtime == null or not _scene_runtime.has_method("get_goal_absorption_progress"):
		push_error("Ch01 Demo requires the R4 goal absorption contract.")
		return -1.0
	return float(_scene_runtime.call("get_goal_absorption_progress"))


func _has_reached_goal_absorption(follow: PathFollow2D) -> bool:
	if follow == null or not is_instance_valid(follow):
		return false
	var absorption_progress: float = _get_goal_absorption_progress()
	return absorption_progress >= 0.0 and follow.progress + GOAL_ABSORPTION_PROGRESS_EPSILON_PX >= absorption_progress


func _spawn_enemy(
	initial_progress_ratio: float = 0.0,
	profile: EnemyProfileType = DEFAULT_ENEMY_PROFILE,
	wave_instance_key: StringName = &""
) -> Node2D:
	if profile == null or not profile.is_valid():
		push_error("Ch01 enemy spawn requires a valid EnemyProfile.")
		return null
	var enemy_scene: PackedScene = profile.scene
	if enemy_scene == null:
		push_error("Could not load enemy scene for profile: %s" % profile.enemy_id)
		return null

	var path: Path2D = _build_enemy_path()
	if path == null:
		push_error("R4 runtime path is unavailable.")
		return null

	var follow: PathFollow2D = PathFollow2D.new()
	follow.name = "EnemyPathFollow"
	follow.loop = false
	follow.rotates = false
	follow.z_as_relative = false
	follow.z_index = WorldCombatVisualsScript.ACTORS_Z_INDEX
	path.add_child(follow)

	var enemy: Node2D = enemy_scene.instantiate() as Node2D
	if enemy == null:
		push_error("Enemy profile scene root is not Node2D: %s" % profile.enemy_id)
		follow.queue_free()
		return null
	if not enemy.has_method("configure_profile") or not bool(enemy.call("configure_profile", profile)):
		push_error("Enemy runtime rejected profile: %s" % profile.enemy_id)
		enemy.queue_free()
		follow.queue_free()
		return null

	enemy.name = "EnemyPathRunner_%s_%d" % [profile.enemy_id, _next_enemy_spawn_order]
	enemy.z_index = 0
	follow.add_child(enemy)
	if enemy.has_signal(&"died"):
		enemy.connect(&"died", Callable(self, "_on_enemy_died"))
	_enemies.append(enemy)
	if enemy.has_method("set_debug_visuals_visible"):
		enemy.call("set_debug_visuals_visible", _debug_enabled)

	follow.progress_ratio = clampf(initial_progress_ratio, 0.0, 0.998)
	var record: Dictionary = {
		"enemy": enemy,
		"follow": follow,
		"profile": profile,
		"wave_instance_key": wave_instance_key,
		"progress": follow.progress,
		"spawn_order": _next_enemy_spawn_order,
		"active": true,
		"resolved": false,
		"global_status_target_id": _make_enemy_status_target_id(_next_enemy_spawn_order),
	}
	var status_target_id: StringName = record.get("global_status_target_id", &"") as StringName
	if _run_global_status_registry == null or not _run_global_status_registry.register_target(status_target_id, StatusEffectProfile.TARGET_CATEGORY_ENEMY, profile.shared_stat_block):
		push_error("Ch01 Demo could not register an enemy shared-stat owner.")
		enemy.queue_free()
		follow.queue_free()
		return null
	_next_enemy_spawn_order += 1
	_enemy_records.append(record)
	_register_enemy_record_with_hero_card(record)
	_probe_enemy = enemy
	enemy_spawned.emit(_make_enemy_runtime_snapshot(record))
	return enemy


func _make_enemy_status_target_id(spawn_order: int) -> StringName:
	return StringName("ch01_enemy_%d" % spawn_order)


func _make_enemy_runtime_snapshot(record: Dictionary) -> Dictionary:
	var profile: EnemyProfileType = record.get("profile") as EnemyProfileType
	var enemy: Node2D = record.get("enemy") as Node2D
	var status_target_id: StringName = record.get("global_status_target_id", &"") as StringName
	return {
		"schema_version": 1,
		"enemy_id": profile.enemy_id if profile != null else &"",
		"spawn_order": int(record.get("spawn_order", -1)),
		"wave_instance_key": record.get("wave_instance_key", &"") as StringName,
		"status_target_id": status_target_id,
		"active": bool(record.get("active", false)),
		"resolved": bool(record.get("resolved", false)),
		"progress": float(record.get("progress", 0.0)),
		"enemy_instance_valid": enemy != null and is_instance_valid(enemy),
		"registry_available": _run_global_status_registry != null,
		"lifecycle_generation": _run_lifecycle_generation,
	}


func _setup_towers() -> void:
	_tower_manager = %TowerManager as Node2D
	_world_combat_visuals = %WorldCombatVisuals as Node2D
	var path: Path2D = _build_enemy_path()
	var projectiles_root: Node2D = _world_combat_visuals.call("get_projectiles_root") as Node2D if _world_combat_visuals != null else null
	var impact_vfx_root: Node2D = _world_combat_visuals.call("get_impact_vfx_root") as Node2D if _world_combat_visuals != null else null
	if not _initialize_tower_run_entries():
		push_error("Ch01 Demo requires a valid tower run snapshot.")
		return
	var default_entry: Dictionary = _tower_run_entries[0]
	if (
		_tower_manager == null
		or _tower_manager.get_script() != TowerManagerScript
		or _world_combat_visuals == null
		or not bool(_world_combat_visuals.call("has_valid_contract"))
		or not bool(_tower_manager.call("configure", default_entry.get("battle_scene"), default_entry.get("battle_profile"), path, projectiles_root, impact_vfx_root, _run_global_status_registry))
	):
		push_error("Ch01 Demo requires a configured TowerManager.")
		return
	_setup_placement_preview()


func _initialize_tower_run_entries() -> bool:
	var profile_service: Node = get_node_or_null("/root/PlayerProfileService")
	if profile_service == null:
		return false
	var snapshot: Dictionary = profile_service.call("create_run_snapshot") as Dictionary
	_tower_run_entries.clear()
	for entry: Dictionary in snapshot.get("families", []) as Array:
		if entry.get("battle_scene") == null or entry.get("battle_profile") == null or int(entry.get("meta_level_cap", 0)) < 1:
			return false
		_tower_run_entries.append(entry.duplicate(true))
	if _tower_run_entries.is_empty():
		return false
	_selected_build_family_id = _tower_run_entries[0].get("tower_family_id", &"") as StringName
	return not _selected_build_family_id.is_empty()


func _setup_hero_card_controller() -> void:
	_hero_card_controller = %HeroCardDemoController as HeroCardDemoController
	var path: Path2D = _build_enemy_path()
	var projectiles_root: Node2D = _world_combat_visuals.call("get_projectiles_root") as Node2D if _world_combat_visuals != null else null
	var impact_vfx_root: Node2D = _world_combat_visuals.call("get_impact_vfx_root") as Node2D if _world_combat_visuals != null else null
	if (
		_hero_card_controller == null
		or _hero_card_controller.get_script() != HeroCardDemoControllerScript
		or _hero_run_snapshot == null
		or not _hero_card_controller.set_run_snapshot(_hero_run_snapshot)
		or not _hero_card_controller.configure(path, _economy_service)
		or not _hero_card_controller.set_global_status_registry(_run_global_status_registry)
		or not _hero_card_controller.set_world_combat_visual_roots(projectiles_root, impact_vfx_root)
	):
		push_error("Ch01 Demo requires a configured HeroCardDemoController.")
		return
	_connect_test_hero_audio_signals()


func _setup_hero_card_hud_input() -> void:
	_hero_card_hud_input = %HeroCardHUDInput as HeroCardHUDInputController
	if (
		_hero_card_hud_input == null
		or _hero_card_hud_input.get_script() != HeroCardHUDInputControllerScript
		or not _hero_card_hud_input.configure(_hero_card_controller, self)
		or not _hero_card_hud_input.configure_run_selection(get_node_or_null("/root/PlayerProfileService") as PlayerProfileService, Callable(self, "_select_run_hero"), _hero_run_snapshot)
	):
		push_error("Ch01 Demo requires a configured HeroCardHUDInputController.")
		return
	_hero_card_hud_input.deployment_selection_started.connect(_on_hero_card_deployment_started)
	_hero_skill_workflow_feedback = HeroSkillWorkflowFeedbackScript.new() as HeroSkillWorkflowFeedback
	_hero_skill_workflow_feedback.name = "HeroSkillWorkflowFeedback"
	if _hero_skill_workflow_feedback == null or not _hero_skill_workflow_feedback.configure(_hero_card_controller, self):
		push_error("Ch01 Demo requires a configured HeroSkillWorkflowFeedback.")
		return
	var overlay_root: HeroOverlaySafeLayoutRoot = _hero_card_hud_input.get_overlay_safe_layout_root()
	if overlay_root == null:
		push_error("Ch01 Demo requires the HeroOverlaySafeLayoutRoot before adding skill workflow UI.")
		return
	_hero_overlay_safe_layout_root = overlay_root
	overlay_root.get_skill_region().add_child(_hero_skill_workflow_feedback)
	_hero_skill_workflow_feedback.content_minimum_size_changed.connect(overlay_root.report_skill_content_minimum_size)
	_queue_hero_overlay_hud_minimum_size_report()


func _queue_hero_overlay_hud_minimum_size_report() -> void:
	if _hero_overlay_hud_minimum_report_pending:
		return
	_hero_overlay_hud_minimum_report_pending = true
	call_deferred("_report_hero_overlay_hud_minimum_size")


func _report_hero_overlay_hud_minimum_size() -> void:
	_hero_overlay_hud_minimum_report_pending = false
	if _hero_overlay_safe_layout_root == null or _top_left_panel == null:
		return
	if not is_instance_valid(_hero_overlay_safe_layout_root) or not is_instance_valid(_top_left_panel):
		return
	var safe_origin := Vector2(float(_hero_overlay_safe_layout_root.get_outer_margin()), float(_hero_overlay_safe_layout_root.get_outer_margin()))
	var panel_offset_from_safe_origin := _top_left_panel.position - safe_origin
	var relative_safe_inset := Vector2(maxf(panel_offset_from_safe_origin.x, 0.0), maxf(panel_offset_from_safe_origin.y, 0.0))
	var reported_minimum_size := _top_left_panel.get_combined_minimum_size() + relative_safe_inset
	if reported_minimum_size.is_equal_approx(_last_hero_overlay_hud_minimum_size):
		return
	_last_hero_overlay_hud_minimum_size = reported_minimum_size
	_hero_overlay_safe_layout_root.report_hud_content_minimum_size(reported_minimum_size)


func _select_run_hero(hero_id: StringName) -> bool:
	if hero_id.is_empty() or _hero_card_controller == null or not _hero_card_controller.can_select_run_snapshot():
		return false
	var profile_service: PlayerProfileService = get_node_or_null("/root/PlayerProfileService") as PlayerProfileService
	var selected_snapshot: HeroRunSnapshot = profile_service.create_hero_run_snapshot_for_squad_member(hero_id, _get_run_profile()) if profile_service != null else null
	if selected_snapshot == null or not selected_snapshot.is_valid():
		return false
	if not _hero_card_controller.select_pre_dispatch_run_snapshot(selected_snapshot):
		return false
	_hero_run_snapshot = selected_snapshot
	return true


func _setup_placement_preview() -> void:
	_placement_preview_root = Node2D.new()
	_placement_preview_root.name = "AntibodyNodePlacementPreview"
	_placement_preview_root.z_as_relative = false
	_placement_preview_root.z_index = WorldCombatVisualsScript.PLACEMENT_PREVIEW_Z_INDEX
	_placement_preview_root.visible = false
	add_child(_placement_preview_root)

	var attack_range_points: PackedVector2Array = _make_circle_points(_get_build_attack_range(), 96)

	_placement_attack_range_fill = Polygon2D.new()
	_placement_attack_range_fill.name = "AttackRangeFill"
	_placement_attack_range_fill.polygon = attack_range_points
	_placement_attack_range_fill.color = ATTACK_RANGE_FILL_COLOR
	_placement_attack_range_fill.z_index = -2
	_placement_preview_root.add_child(_placement_attack_range_fill)

	_placement_attack_range_outline = Line2D.new()
	_placement_attack_range_outline.name = "AttackRangeOutline"
	_placement_attack_range_outline.width = 3.0
	_placement_attack_range_outline.closed = true
	_placement_attack_range_outline.points = attack_range_points
	_placement_attack_range_outline.default_color = ATTACK_RANGE_OUTLINE_COLOR
	_placement_attack_range_outline.z_index = -1
	_placement_preview_root.add_child(_placement_attack_range_outline)

	_placement_preview_tower = ANTIBODY_NODE_D8_PREVIEW_SCENE.instantiate() as Node2D
	if _placement_preview_tower == null:
		push_error("Antibody node D8 placement preview is invalid.")
		return
	_placement_preview_tower.name = "PreviewVisual"
	_placement_preview_root.add_child(_placement_preview_tower)
	_placement_preview_tower.call("configure_runtime", ANTIBODY_NODE_LV1_PROFILE.level)
	var range_origin_local: Vector2 = _placement_preview_tower.call("get_range_origin_local_position") as Vector2
	_placement_attack_range_fill.position = range_origin_local
	_placement_attack_range_outline.position = range_origin_local


func _place_antibody_emission_node(map_position: Vector2, _play_deploy: bool) -> Node2D:
	if _tower_manager == null:
		return null
	var tower: Node2D = _create_managed_tower(map_position)
	if tower != null:
		tower.set_meta("tower_total_invested", _get_build_profile().build_cost)
	return tower


func _create_managed_tower(map_position: Vector2) -> Node2D:
	var entry: Dictionary = _get_selected_tower_run_entry().duplicate(true)
	entry["battle_profile"] = _get_build_profile()
	var tower: Node2D = _tower_manager.call("create_tower_from_run_entry", map_position, entry) as Node2D if _tower_manager != null and not entry.is_empty() else null
	_connect_test_tower_audio_signals(tower)
	return tower


func _remove_managed_tower(tower: Node2D) -> bool:
	return bool(_tower_manager.call("remove_tower", tower)) if _tower_manager != null else false


func _apply_managed_tower_profile(tower: Node2D, profile: AntibodyEmissionNodeProfile) -> bool:
	return bool(_tower_manager.call("apply_tower_profile_and_sync_global_status", tower, profile)) if _tower_manager != null else false


func _place_neutral_tower(map_position: Vector2, play_deploy: bool) -> Node2D:
	return _place_antibody_emission_node(map_position, play_deploy)


func _get_managed_towers() -> Array[Node2D]:
	if _tower_manager == null:
		return []
	var managed: Array[Node2D] = []
	for tower: Node2D in _tower_manager.call("get_towers") as Array:
		managed.append(tower)
	return managed


func _get_managed_footprints() -> Array[Dictionary]:
	if _tower_manager == null:
		return []
	var footprints: Array[Dictionary] = []
	for footprint: Dictionary in _tower_manager.call("get_occupied_footprints") as Array[Dictionary]:
		footprints.append(footprint)
	return footprints


func _setup_gameplay_hud() -> void:
	var hud: CanvasLayer = CanvasLayer.new()
	hud.name = "Ch01GameplayHUD"
	hud.layer = 10
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	_gameplay_hud = hud
	_setup_blocking_modal_hud()

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TopLeftPanel"
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size = Vector2(292, 188)
	hud.add_child(panel)
	_top_left_panel = panel
	_top_left_panel.minimum_size_changed.connect(_queue_hero_overlay_hud_minimum_size_report)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	margin.add_child(rows)

	_energy_label = Label.new()
	_energy_label.name = "EnergyLabel"
	rows.add_child(_energy_label)

	_base_hp_label = Label.new()
	_base_hp_label.name = "BaseHPLabel"
	rows.add_child(_base_hp_label)

	_wave_label = Label.new()
	_wave_label.name = "WaveLabel"
	rows.add_child(_wave_label)

	for entry_index: int in _tower_run_entries.size():
		var entry: Dictionary = _tower_run_entries[entry_index]
		var family_id: StringName = entry.get("tower_family_id", &"") as StringName
		var profile: AntibodyEmissionNodeProfile = entry.get("battle_profile") as AntibodyEmissionNodeProfile
		var button := Button.new()
		button.name = "BuildAntibodyEmissionNodeButton" if entry_index == 0 else "BuildTowerFamilyButton_%s" % family_id
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(268, 56)
		button.icon = load(profile.icon_path) as Texture2D
		button.expand_icon = true
		button.text = "Place %s / 放置%s (%d)" % [entry.get("display_name", "Tower"), entry.get("display_name", "防御塔"), profile.build_cost]
		button.pressed.connect(_on_tower_family_build_button_pressed.bind(family_id))
		rows.add_child(button)
		_build_buttons[family_id] = button
		if entry_index == 0:
			_build_button = button

	_wave_button = Button.new()
	_wave_button.name = "StartWaveButton"
	_wave_button.text = "Start Wave 1"
	_wave_button.pressed.connect(_on_wave_button_pressed)
	rows.add_child(_wave_button)

	_pause_button = Button.new()
	_pause_button.name = "PauseResumeButton"
	_pause_button.text = "Pause / 暂停"
	_pause_button.pressed.connect(_on_pause_button_pressed)
	rows.add_child(_pause_button)

	_failure_label = Label.new()
	_failure_label.name = "FailureLabel"
	_failure_label.custom_minimum_size = RESULT_LABEL_SIZE
	_failure_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_failure_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_failure_label.text = "DEFEAT"
	_failure_label.visible = false
	_failure_label.add_theme_font_size_override("font_size", 52)
	_failure_label.add_theme_color_override("font_color", Color(1.0, 0.18, 0.16, 1.0))
	_failure_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_failure_label.add_theme_constant_override("shadow_offset_x", 3)
	_failure_label.add_theme_constant_override("shadow_offset_y", 3)
	_blocking_modal_root.add_child(_failure_label)

	_victory_label = Label.new()
	_victory_label.name = "VictoryLabel"
	_victory_label.custom_minimum_size = RESULT_LABEL_SIZE
	_victory_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_victory_label.text = "VICTORY"
	_victory_label.visible = false
	_victory_label.add_theme_font_size_override("font_size", 52)
	_victory_label.add_theme_color_override("font_color", Color(0.15, 0.95, 0.35, 1.0))
	_victory_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_victory_label.add_theme_constant_override("shadow_offset_x", 3)
	_victory_label.add_theme_constant_override("shadow_offset_y", 3)
	_blocking_modal_root.add_child(_victory_label)

	_setup_pause_restart_menu(_blocking_modal_root)
	_setup_result_restart_panels(_blocking_modal_root)
	_refresh_result_label_layout()
	_setup_tower_selection_hud(hud)
	_setup_minimum_visual_feedback(hud)
	_refresh_gameplay_hud()


func _setup_blocking_modal_hud() -> void:
	_blocking_modal_hud = CanvasLayer.new()
	_blocking_modal_hud.name = "Ch01BlockingModalHUD"
	_blocking_modal_hud.layer = 30
	_blocking_modal_hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_blocking_modal_hud)

	_blocking_modal_root = Control.new()
	_blocking_modal_root.name = "RunBlockingModalRoot"
	_blocking_modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blocking_modal_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_blocking_modal_root.visible = false
	_blocking_modal_hud.add_child(_blocking_modal_root)


func _setup_minimum_visual_feedback(hud: CanvasLayer) -> void:
	_minimum_feedback_root = Control.new()
	_minimum_feedback_root.name = "MinimumVisualFeedbackRoot"
	_minimum_feedback_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_minimum_feedback_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_minimum_feedback_root)

	_economy_feedback_label = _create_minimum_feedback_label(
		"EconomyTransactionFeedback",
		Vector2(316.0, 20.0),
		Vector2(286.0, 42.0),
		Color(0.36, 0.94, 0.72, 1.0),
	)
	_base_damage_feedback_label = _create_minimum_feedback_label(
		"BaseDamageFeedback",
		Vector2(0.5, 0.14),
		Vector2(360.0, 46.0),
		Color(1.0, 0.7, 0.28, 1.0),
		true,
	)
	_hero_redeploy_feedback_label = _create_minimum_feedback_label(
		"HeroRedeployReadyFeedback",
		Vector2(1.0, 0.0),
		Vector2(290.0, 42.0),
		Color(0.34, 0.88, 1.0, 1.0),
		true,
	)
	_hero_redeploy_feedback_label.offset_left = -308.0
	_hero_redeploy_feedback_label.offset_right = -18.0


func _create_minimum_feedback_label(
	label_name: StringName,
	anchor_or_offset: Vector2,
	minimum_size: Vector2,
	font_color: Color,
	uses_anchor: bool = false,
) -> Label:
	var label: Label = Label.new()
	label.name = label_name
	label.custom_minimum_size = minimum_size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", font_color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.visible = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if uses_anchor:
		label.anchor_left = anchor_or_offset.x
		label.anchor_right = anchor_or_offset.x
		label.anchor_top = anchor_or_offset.y
		label.anchor_bottom = anchor_or_offset.y
		label.offset_left = -minimum_size.x * 0.5
		label.offset_top = 18.0
		label.offset_right = minimum_size.x * 0.5
		label.offset_bottom = 18.0 + minimum_size.y
	else:
		label.position = anchor_or_offset
	_minimum_feedback_root.add_child(label)
	return label


func _show_settled_economy_feedback() -> void:
	var snapshots: Array[EconomyTransaction] = get_economy_transaction_snapshots()
	if snapshots.is_empty():
		return
	var transaction: EconomyTransaction = snapshots[-1]
	if transaction == null or transaction.sequence <= _last_economy_feedback_sequence:
		return
	_last_economy_feedback_sequence = transaction.sequence
	var transaction_type: StringName = transaction.transaction_type
	if transaction_type == EconomyTransaction.TYPE_INITIAL_BALANCE:
		return
	var label_text: String = ""
	match transaction_type:
		EconomyTransaction.TYPE_BUILD_SPEND:
			label_text = "ENERGY -%d / 建造" % transaction.amount
		EconomyTransaction.TYPE_UPGRADE_SPEND:
			label_text = "ENERGY -%d / 升级" % transaction.amount
		EconomyTransaction.TYPE_SELL_REFUND:
			label_text = "ENERGY +%d / 出售返还" % transaction.amount
		EconomyTransaction.TYPE_KILL_REWARD:
			label_text = "ENERGY +%d / 击杀奖励" % transaction.amount
		_:
			return
	_show_minimum_feedback(&"economy_transaction", _economy_feedback_label, label_text)


func _show_base_damage_feedback(amount: int, armor_absorbed: int, hp_lost: int) -> void:
	_show_minimum_feedback(
		&"base_damage",
		_base_damage_feedback_label,
		"BASE HIT / 主城受击  护甲 -%d  HP -%d" % [armor_absorbed, hp_lost],
		{"amount": amount, "armor_absorbed": armor_absorbed, "hp_lost": hp_lost},
	)


func _observe_hero_redeploy_ready() -> void:
	if _hero_card_controller == null or not is_instance_valid(_hero_card_controller):
		return
	var remaining: float = float(_hero_card_controller.call("get_cooldown_remaining"))
	if remaining > 0.0:
		_last_hero_cooldown_remaining = remaining
		return
	if _last_hero_cooldown_remaining <= 0.0:
		return
	_last_hero_cooldown_remaining = 0.0
	if _hero_card_controller.call("get_manager_state_name") != &"ready":
		return
	_show_minimum_feedback(&"hero_redeploy_ready", _hero_redeploy_feedback_label, "HERO READY / 英雄可重新部署")


func _show_minimum_feedback(event_id: StringName, label: Label, text_value: String, facts: Dictionary = {}) -> void:
	if label == null or not is_instance_valid(label):
		return
	var active_tween: Tween = _minimum_feedback_tweens.get(event_id) as Tween
	if active_tween != null:
		active_tween.kill()
	label.text = text_value
	label.modulate = Color.WHITE
	label.visible = true
	_minimum_feedback_event_history.append({
		"event_id": event_id,
		"text": text_value,
		"facts": facts.duplicate(true),
		"timestamp_ms": Time.get_ticks_msec(),
	})
	var fade: Tween = create_tween()
	_minimum_feedback_tweens[event_id] = fade
	fade.tween_interval(1.15)
	fade.tween_property(label, "modulate:a", 0.0, 0.24)
	fade.tween_callback(func() -> void:
		label.visible = false
	)


func _setup_pause_restart_menu(modal_root: Control) -> void:
	_pause_menu_panel = PanelContainer.new()
	_pause_menu_panel.name = "PauseMenuPanel"
	_pause_menu_panel.custom_minimum_size = PAUSE_PANEL_SIZE
	_pause_menu_panel.visible = false
	modal_root.add_child(_pause_menu_panel)
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	_pause_menu_panel.add_child(margin)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	margin.add_child(rows)
	var title: Label = Label.new()
	title.name = "PauseMenuTitle"
	title.text = "PAUSED / 已暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	rows.add_child(title)
	var resume_button: Button = Button.new()
	resume_button.name = "PauseMenuResumeButton"
	resume_button.text = "继续"
	resume_button.pressed.connect(_on_pause_menu_resume_pressed)
	rows.add_child(resume_button)
	_pause_restart_button = Button.new()
	_pause_restart_button.name = "PauseMenuRestartButton"
	_pause_restart_button.text = "重新开始"
	_pause_restart_button.pressed.connect(_on_pause_menu_restart_pressed)
	rows.add_child(_pause_restart_button)
	_pause_restart_confirmation = PanelContainer.new()
	_pause_restart_confirmation.name = "PauseRestartConfirmation"
	_pause_restart_confirmation.visible = false
	rows.add_child(_pause_restart_confirmation)
	var confirmation_rows: VBoxContainer = VBoxContainer.new()
	confirmation_rows.add_theme_constant_override("separation", 6)
	_pause_restart_confirmation.add_child(confirmation_rows)
	var confirmation_label: Label = Label.new()
	confirmation_label.name = "PauseRestartConfirmationText"
	confirmation_label.text = "确认重新开始本局？当前进度将被清除。"
	confirmation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirmation_rows.add_child(confirmation_label)
	var confirmation_buttons: HBoxContainer = HBoxContainer.new()
	confirmation_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	confirmation_rows.add_child(confirmation_buttons)
	_pause_restart_confirm_button = Button.new()
	_pause_restart_confirm_button.name = "PauseRestartConfirmButton"
	_pause_restart_confirm_button.text = "确认重新开始"
	_pause_restart_confirm_button.pressed.connect(_on_pause_restart_confirmed)
	confirmation_buttons.add_child(_pause_restart_confirm_button)
	_pause_restart_cancel_button = Button.new()
	_pause_restart_cancel_button.name = "PauseRestartCancelButton"
	_pause_restart_cancel_button.text = "取消"
	_pause_restart_cancel_button.pressed.connect(_on_pause_restart_cancelled)
	confirmation_buttons.add_child(_pause_restart_cancel_button)
	_pause_return_button = Button.new()
	_pause_return_button.name = "PauseMenuReturnLobbyButton"
	_pause_return_button.text = "返回大厅"
	_pause_return_button.pressed.connect(_on_pause_menu_return_lobby_pressed)
	rows.add_child(_pause_return_button)
	_pause_return_confirmation = PanelContainer.new()
	_pause_return_confirmation.name = "PauseReturnLobbyConfirmation"
	_pause_return_confirmation.visible = false
	rows.add_child(_pause_return_confirmation)
	var return_rows: VBoxContainer = VBoxContainer.new()
	return_rows.add_theme_constant_override("separation", 6)
	_pause_return_confirmation.add_child(return_rows)
	var return_label: Label = Label.new()
	return_label.name = "PauseReturnLobbyConfirmationText"
	return_label.text = "确认返回大厅？本局进度不会保留。"
	return_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return_rows.add_child(return_label)
	var return_buttons: HBoxContainer = HBoxContainer.new()
	return_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	return_rows.add_child(return_buttons)
	_pause_return_confirm_button = Button.new()
	_pause_return_confirm_button.name = "PauseReturnLobbyConfirmButton"
	_pause_return_confirm_button.text = "确认返回大厅"
	_pause_return_confirm_button.pressed.connect(_on_pause_return_lobby_confirmed)
	return_buttons.add_child(_pause_return_confirm_button)
	_pause_return_cancel_button = Button.new()
	_pause_return_cancel_button.name = "PauseReturnLobbyCancelButton"
	_pause_return_cancel_button.text = "取消"
	_pause_return_cancel_button.pressed.connect(_on_pause_return_lobby_cancelled)
	return_buttons.add_child(_pause_return_cancel_button)


func _setup_result_restart_panels(modal_root: Control) -> void:
	_victory_result_panel = _create_result_panel(modal_root, "VictoryResultPanel")
	var victory_rows: VBoxContainer = _get_result_panel_rows(_victory_result_panel)
	var victory_title: Label = _create_result_title("VICTORY / 胜利")
	victory_rows.add_child(victory_title)
	_victory_stars_label = Label.new()
	_victory_stars_label.name = "VictoryStarsLabel"
	_victory_stars_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_stars_label.add_theme_font_size_override("font_size", 30)
	victory_rows.add_child(_victory_stars_label)
	victory_rows.add_child(_create_test_presentation_notice())
	_victory_retry_button = Button.new()
	_victory_retry_button.name = "VictoryRetryButton"
	_victory_retry_button.text = "重来"
	_victory_retry_button.pressed.connect(_on_result_retry_pressed)
	victory_rows.add_child(_victory_retry_button)
	_victory_return_button = Button.new()
	_victory_return_button.name = "VictoryReturnLobbyButton"
	_victory_return_button.text = "返回大厅"
	_victory_return_button.pressed.connect(_on_result_return_lobby_pressed)
	victory_rows.add_child(_victory_return_button)

	_defeat_result_panel = _create_result_panel(modal_root, "DefeatResultPanel")
	var defeat_rows: VBoxContainer = _get_result_panel_rows(_defeat_result_panel)
	defeat_rows.add_child(_create_result_title("DEFEAT / 失败"))
	var encouragement: Label = Label.new()
	encouragement.name = "DefeatEncouragementLabel"
	encouragement.text = "重来一次！你一定能行的"
	encouragement.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	encouragement.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	defeat_rows.add_child(encouragement)
	defeat_rows.add_child(_create_test_presentation_notice())
	_defeat_retry_button = Button.new()
	_defeat_retry_button.name = "DefeatRetryButton"
	_defeat_retry_button.text = "重来一次"
	_defeat_retry_button.pressed.connect(_on_result_retry_pressed)
	defeat_rows.add_child(_defeat_retry_button)
	_defeat_return_button = Button.new()
	_defeat_return_button.name = "DefeatReturnLobbyButton"
	_defeat_return_button.text = "返回大厅"
	_defeat_return_button.pressed.connect(_on_result_return_lobby_pressed)
	defeat_rows.add_child(_defeat_return_button)


func _create_result_panel(modal_root: Control, panel_name: StringName) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = panel_name
	panel.custom_minimum_size = RESULT_PANEL_SIZE
	panel.visible = false
	modal_root.add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "ResultRows"
	rows.add_theme_constant_override("separation", 8)
	margin.add_child(rows)
	return panel


func _get_result_panel_rows(panel: PanelContainer) -> VBoxContainer:
	var margin: MarginContainer = panel.get_child(0) as MarginContainer if panel != null and panel.get_child_count() > 0 else null
	return margin.get_child(0) as VBoxContainer if margin != null and margin.get_child_count() > 0 else null


func _create_result_title(text_value: String) -> Label:
	var title: Label = Label.new()
	title.text = text_value
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	return title


func _create_test_presentation_notice() -> Label:
	var notice: Label = Label.new()
	notice.name = "TestPresentationNotice"
	notice.text = TEST_PRESENTATION_NOTICE
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.add_theme_font_size_override("font_size", 14)
	notice.add_theme_color_override("font_color", Color(0.78, 0.88, 1.0, 1.0))
	return notice


func _setup_tower_selection_hud(hud: CanvasLayer) -> void:
	_tower_selection_panel = PanelContainer.new()
	_tower_selection_panel.name = "AntibodyNodeSelectionPanel"
	_tower_selection_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_tower_selection_panel.offset_left = -332.0
	_tower_selection_panel.offset_top = 184.0
	_tower_selection_panel.offset_right = -16.0
	_tower_selection_panel.offset_bottom = 458.0
	_tower_selection_panel.visible = false
	hud.add_child(_tower_selection_panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	_tower_selection_panel.add_child(margin)

	var content: VBoxContainer = VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)

	var heading: Label = Label.new()
	heading.text = "TOWER SELECTED / 已选防御塔"
	heading.add_theme_font_size_override("font_size", 15)
	content.add_child(heading)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	content.add_child(header)

	_tower_selection_icon = TextureRect.new()
	_tower_selection_icon.custom_minimum_size = Vector2(72, 72)
	_tower_selection_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tower_selection_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(_tower_selection_icon)

	var labels: VBoxContainer = VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(labels)

	_tower_selection_title = Label.new()
	_tower_selection_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tower_selection_title.add_theme_font_size_override("font_size", 16)
	labels.add_child(_tower_selection_title)

	_tower_selection_details = Label.new()
	_tower_selection_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	labels.add_child(_tower_selection_details)

	_tower_choice_row = HBoxContainer.new()
	_tower_choice_row.name = "TowerRouteChoiceRow"
	_tower_choice_row.add_theme_constant_override("separation", 6)
	content.add_child(_tower_choice_row)

	_tower_choice_tooltip_panel = PanelContainer.new()
	_tower_choice_tooltip_panel.name = "TowerChoiceTooltip"
	_tower_choice_tooltip_panel.visible = false
	content.add_child(_tower_choice_tooltip_panel)

	var tooltip_margin := MarginContainer.new()
	tooltip_margin.add_theme_constant_override("margin_left", 8)
	tooltip_margin.add_theme_constant_override("margin_top", 6)
	tooltip_margin.add_theme_constant_override("margin_right", 8)
	tooltip_margin.add_theme_constant_override("margin_bottom", 6)
	_tower_choice_tooltip_panel.add_child(tooltip_margin)

	var tooltip_content := VBoxContainer.new()
	tooltip_content.add_theme_constant_override("separation", 3)
	tooltip_margin.add_child(tooltip_content)

	_tower_choice_tooltip_title = Label.new()
	_tower_choice_tooltip_title.name = "TowerChoiceTooltipTitle"
	_tower_choice_tooltip_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tower_choice_tooltip_title.add_theme_font_size_override("font_size", 14)
	tooltip_content.add_child(_tower_choice_tooltip_title)

	_tower_choice_tooltip_details = Label.new()
	_tower_choice_tooltip_details.name = "TowerChoiceTooltipDetails"
	_tower_choice_tooltip_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tooltip_content.add_child(_tower_choice_tooltip_details)

	_tower_upgrade_button = Button.new()
	_tower_upgrade_button.name = "UpgradeAntibodyNodeButton"
	_tower_upgrade_button.text = "UPGRADE / 升级"
	_tower_upgrade_button.pressed.connect(_on_tower_upgrade_pressed)
	content.add_child(_tower_upgrade_button)

	_tower_sell_button = Button.new()
	_tower_sell_button.name = "SellAntibodyNodeButton"
	_tower_sell_button.text = "SELL / 出售"
	_tower_sell_button.pressed.connect(_on_tower_sell_pressed)
	content.add_child(_tower_sell_button)


func _select_tower_at(world_position: Vector2) -> void:
	if _is_placement_preview_active():
		return
	var selected: Node2D
	var nearest_distance: float = INF
	for tower: Node2D in _managed_towers:
		if tower == null or not is_instance_valid(tower):
			continue
		if not TowerPlacementValidator.shape_contains_point(tower.global_position, _get_tower_footprint_shape(tower), world_position):
			continue
		var distance: float = tower.global_position.distance_to(world_position)
		if distance < nearest_distance:
			selected = tower
			nearest_distance = distance
	_selected_tower = selected
	_refresh_tower_selection_hud()


func _get_tower_footprint_radius(tower: Node2D) -> float:
	if tower != null and tower.has_method(&"get_footprint_radius"):
		return float(tower.call("get_footprint_radius"))
	var profile: Resource = tower.get("runtime_profile") as Resource if tower != null else null
	return float(profile.get(&"footprint_radius_px")) if profile != null else 0.0


func _get_tower_footprint_shape(tower: Node2D) -> Dictionary:
	if tower != null and tower.has_method(&"get_footprint_shape"):
		return tower.call("get_footprint_shape") as Dictionary
	return TowerPlacementValidator.make_circle_shape(_get_tower_footprint_radius(tower))


func _get_build_profile() -> AntibodyEmissionNodeProfile:
	var entry: Dictionary = _get_selected_tower_run_entry()
	return entry.get("battle_profile") as AntibodyEmissionNodeProfile if not entry.is_empty() else ANTIBODY_NODE_LV1_PROFILE


func _get_selected_tower_run_entry() -> Dictionary:
	var entry: Dictionary = _get_tower_run_entry(_selected_build_family_id)
	if not entry.is_empty():
		return entry
	return _tower_run_entries[0] if not _tower_run_entries.is_empty() else {}


func _get_tower_run_entry(family_id: StringName) -> Dictionary:
	for entry: Dictionary in _tower_run_entries:
		if entry.get("tower_family_id") == family_id:
			return entry
	return {}


func _get_tower_runtime_profile(tower: Node2D) -> AntibodyEmissionNodeProfile:
	return tower.get("runtime_profile") as AntibodyEmissionNodeProfile if tower != null and is_instance_valid(tower) else null


func _get_upgrade_target_profile(profile: AntibodyEmissionNodeProfile) -> AntibodyEmissionNodeProfile:
	var definition: UpgradeDefinition = _get_upgrade_definition(profile)
	return definition.target_profile as AntibodyEmissionNodeProfile if definition != null else null


func _get_upgrade_definition(profile: AntibodyEmissionNodeProfile) -> UpgradeDefinition:
	if profile == null:
		return null
	return profile.get_upgrade_definition()


func _get_tower_total_invested(tower: Node2D) -> int:
	var profile: AntibodyEmissionNodeProfile = _get_tower_runtime_profile(tower)
	var fallback_cost: int = profile.build_cost if profile != null else _get_build_profile().build_cost
	return int(tower.get_meta("tower_total_invested", fallback_cost)) if tower != null else 0


func _get_sell_refund_amount(tower: Node2D) -> int:
	var total_investment: int = _get_tower_total_invested(tower)
	var profile: AntibodyEmissionNodeProfile = _get_tower_runtime_profile(tower)
	var refund_ratio: float = profile.get_sell_refund_ratio(_current_wave_index >= 0) if profile != null else 0.0
	return floori(float(total_investment) * refund_ratio + 0.0001)


func _can_manage_selected_tower() -> bool:
	return not _is_game_paused and not _is_failed and not _is_victorious and _selected_tower != null and is_instance_valid(_selected_tower) and _managed_towers.has(_selected_tower)


func _refresh_tower_selection_hud() -> void:
	if _tower_selection_panel == null:
		return
	if _selected_tower == null or not is_instance_valid(_selected_tower) or not _managed_towers.has(_selected_tower):
		_selected_tower = null
		_hide_tower_choice_tooltip()
		if _tower_upgrade_button != null:
			_tower_upgrade_button.disabled = true
		if _tower_sell_button != null:
			_tower_sell_button.disabled = true
		_tower_selection_panel.visible = false
		return

	var profile: AntibodyEmissionNodeProfile = _get_tower_runtime_profile(_selected_tower)
	if profile == null:
		_tower_selection_panel.visible = false
		return
	var progression: TowerInstanceProgression = _tower_manager.call("get_tower_progression", _selected_tower) as TowerInstanceProgression if _tower_manager != null else null
	var level: int = progression.battle_level if progression != null else profile.level
	var level_cap: int = progression.meta_level_cap if progression != null else profile.level
	var next_definition: Dictionary = progression.get_next_level_definition() if progression != null else {}
	var upgrade_definition: UpgradeDefinition = _get_upgrade_definition(profile)
	var upgrade_profile: AntibodyEmissionNodeProfile = _get_upgrade_target_profile(profile)
	var upgrade_cost: int = int(next_definition.get("battle_immunity_cost", upgrade_definition.upgrade_cost if upgrade_definition != null else 0))
	var attack_profile: AttackProfile = profile.attack_profile
	if attack_profile == null or not attack_profile.is_valid():
		_tower_selection_panel.visible = false
		return
	var can_upgrade: bool = level < level_cap and (progression != null or upgrade_profile != null)
	var can_manage: bool = _can_manage_selected_tower()
	var refund: int = _get_sell_refund_amount(_selected_tower)
	var family_id: StringName = _selected_tower.get_meta("tower_family_id", &"") as StringName
	var run_entry: Dictionary = _get_tower_run_entry(family_id)
	var family_name: String = str(run_entry.get("display_name", "Antibody Emission Node / 抗体发射节点"))
	var form_id: StringName = _selected_tower.get_meta("tower_form_id", &"base") as StringName
	var route_id: StringName = progression.combat_route_id if progression != null else &""

	_tower_selection_panel.visible = true
	_tower_selection_icon.texture = load(profile.icon_path) as Texture2D
	_tower_selection_title.text = "%s｜%s\nLv%d / %d%s" % [family_name, form_id, level, level_cap, "｜路线 %s" % route_id if not route_id.is_empty() else ""]
	var cooldown: float = float(_selected_tower.call("get_effective_attack_interval_seconds")) if _selected_tower.has_method(&"get_effective_attack_interval_seconds") else NAN
	if not is_finite(cooldown) or cooldown <= 0.0:
		_tower_selection_panel.visible = false
		return
	var damage: int = int(_selected_tower.call("get_effective_attack_damage")) if _selected_tower.has_method(&"get_effective_attack_damage") else attack_profile.damage
	var effective_range: float = float(_selected_tower.call("get_effective_attack_range_px")) if _selected_tower.has_method(&"get_effective_attack_range_px") else attack_profile.attack_range_px
	if not is_finite(effective_range) or effective_range <= 0.0:
		_tower_selection_panel.visible = false
		return
	_tower_selection_details.text = "Range %.0f / 射程%.0f\nDamage %d / 伤害%d\nCooldown %.1fs / 冷却 %.1f秒\n%s" % [effective_range, effective_range, damage, damage, cooldown, cooldown, "WORKFLOW TEST / 流程测试，正式技能内容待设计"]
	_hide_tower_choice_tooltip()
	for child: Node in _tower_choice_row.get_children():
		child.queue_free()
	var choice_options: Array[Dictionary] = progression.get_valid_choice_options() if progression != null else []
	for option: Dictionary in choice_options:
		var choice_button := Button.new()
		choice_button.set_meta("tower_choice_option_id", option.get("option_id", &"") as StringName)
		choice_button.set_meta("tower_choice_tooltip_option", option.duplicate(true))
		var disabled_reason: StringName = _get_tower_choice_disabled_reason(can_manage, upgrade_cost)
		choice_button.set_meta("tower_choice_disabled_reason", disabled_reason)
		choice_button.text = str(option.get("display_name", option.get("option_id", "选择")))
		choice_button.disabled = not disabled_reason.is_empty()
		choice_button.pressed.connect(_on_tower_choice_pressed.bind(option.get("option_id", &"") as StringName))
		choice_button.mouse_entered.connect(_on_tower_choice_mouse_entered.bind(choice_button))
		choice_button.mouse_exited.connect(_on_tower_choice_mouse_exited.bind(choice_button))
		choice_button.focus_entered.connect(_on_tower_choice_focus_entered.bind(choice_button))
		choice_button.focus_exited.connect(_on_tower_choice_focus_exited.bind(choice_button))
		_tower_choice_row.add_child(choice_button)
	_tower_choice_row.visible = not choice_options.is_empty()
	_tower_upgrade_button.disabled = not can_manage or not can_upgrade or get_economy_balance() < upgrade_cost
	_tower_upgrade_button.visible = can_upgrade and choice_options.is_empty()
	_tower_upgrade_button.text = "UPGRADE %d / 升级 %d" % [upgrade_cost, upgrade_cost]
	_tower_sell_button.disabled = not can_manage
	_tower_sell_button.text = "SELL +%d / 出售 +%d" % [refund, refund]
	if not can_manage:
		_tower_selection_details.text += "\nGAME PAUSED / 游戏已暂停：操作已冻结" if _is_game_paused else "\nBATTLE ENDED / 战斗已结束：操作已禁用"


func _get_tower_choice_disabled_reason(can_manage: bool, upgrade_cost: int) -> StringName:
	if not can_manage:
		return &"tower_unavailable"
	if get_economy_balance() < upgrade_cost:
		return &"insufficient_battle_immunity"
	return &""


func _on_tower_choice_mouse_entered(choice_button: Button) -> void:
	_tower_choice_hovered_button = choice_button
	_refresh_tower_choice_tooltip()


func _on_tower_choice_mouse_exited(choice_button: Button) -> void:
	if _tower_choice_hovered_button == choice_button:
		_tower_choice_hovered_button = null
	_refresh_tower_choice_tooltip()


func _on_tower_choice_focus_entered(choice_button: Button) -> void:
	_tower_choice_focused_button = choice_button
	_refresh_tower_choice_tooltip()


func _on_tower_choice_focus_exited(choice_button: Button) -> void:
	if _tower_choice_focused_button == choice_button:
		_tower_choice_focused_button = null
	_refresh_tower_choice_tooltip()


func _refresh_tower_choice_tooltip() -> void:
	var source: Button = _tower_choice_hovered_button
	if source == null or not is_instance_valid(source):
		source = _tower_choice_focused_button
	if source == null or not is_instance_valid(source):
		_hide_tower_choice_tooltip()
		return
	var option: Dictionary = source.get_meta("tower_choice_tooltip_option", {}) as Dictionary
	if option.is_empty():
		_hide_tower_choice_tooltip()
		return
	_show_tower_choice_tooltip(option, source.get_meta("tower_choice_disabled_reason", &"") as StringName)


func _show_tower_choice_tooltip(option: Dictionary, disabled_reason: StringName) -> void:
	if _tower_choice_tooltip_panel == null or _tower_choice_tooltip_title == null or _tower_choice_tooltip_details == null:
		return
	var effect_lines: Array[String] = []
	for effect: Dictionary in option.get("choice_effects", []) as Array:
		var effect_description: String = str(effect.get("display_name", ""))
		effect_lines.append("• %s" % (effect_description if not effect_description.is_empty() else "测试效果说明缺失"))
	var assigned_route: StringName = option.get("assigned_route_id", &"") as StringName
	var route_line: String = "ROUTE / 路线：锁定本实例主路线" if not assigned_route.is_empty() else "ROUTE / 路线：仅属于当前主路线的路线内选择"
	var disabled_line: String = _format_tower_choice_disabled_reason(disabled_reason)
	_tower_choice_tooltip_title.text = str(option.get("display_name", "测试选择说明缺失"))
	_tower_choice_tooltip_details.text = "%s\n%s%s" % ["\n".join(effect_lines) if not effect_lines.is_empty() else "• 测试效果说明缺失", route_line, "\n%s" % disabled_line if not disabled_line.is_empty() else ""]
	_tower_choice_tooltip_panel.set_meta("tower_choice_option_id", option.get("option_id", &"") as StringName)
	_tower_choice_tooltip_panel.set_meta("tower_choice_disabled_reason", disabled_reason)
	_tower_choice_tooltip_panel.visible = true


func _format_tower_choice_disabled_reason(reason: StringName) -> String:
	match reason:
		&"insufficient_battle_immunity":
			return "UNAVAILABLE / 当前不可用：局内免疫不足"
		&"tower_unavailable":
			return "UNAVAILABLE / 当前不可用：塔当前不可操作"
		_:
			return ""


func _hide_tower_choice_tooltip() -> void:
	_tower_choice_hovered_button = null
	_tower_choice_focused_button = null
	if _tower_choice_tooltip_panel != null:
		_tower_choice_tooltip_panel.visible = false
		_tower_choice_tooltip_panel.set_meta("tower_choice_option_id", &"")
		_tower_choice_tooltip_panel.set_meta("tower_choice_disabled_reason", &"")


func _on_tower_upgrade_pressed() -> void:
	if not _can_manage_selected_tower():
		return
	var progression: TowerInstanceProgression = _tower_manager.call("get_tower_progression", _selected_tower) as TowerInstanceProgression if _tower_manager != null else null
	if progression != null:
		_perform_tower_progression_upgrade(&"")
		return
	var profile: AntibodyEmissionNodeProfile = _get_tower_runtime_profile(_selected_tower)
	var upgrade_profile: AntibodyEmissionNodeProfile = _get_upgrade_target_profile(profile)
	if upgrade_profile == null:
		return
	var upgrade_definition: UpgradeDefinition = _get_upgrade_definition(profile)
	if upgrade_definition == null:
		return
	var upgrade_cost: int = upgrade_definition.upgrade_cost
	var source_id: StringName = _make_tower_transaction_source(_selected_tower, &"upgrade")
	var reservation: EconomyReservation = _economy_service.prepare_transaction(EconomyTransaction.TYPE_UPGRADE_SPEND, upgrade_cost, source_id) if _economy_service != null else null
	if reservation == null:
		return
	if not _apply_managed_tower_profile(_selected_tower, upgrade_profile):
		_economy_service.cancel_prepared_transaction(reservation)
		return
	var upgraded_profile: AntibodyEmissionNodeProfile = _get_tower_runtime_profile(_selected_tower)
	if upgraded_profile == null or upgraded_profile.level != upgrade_profile.level:
		push_error("Antibody Emission Node upgrade configuration failed.")
		_economy_service.cancel_prepared_transaction(reservation)
		return
	if not _economy_service.commit_prepared_transaction(reservation):
		push_error("Prepared tower upgrade transaction violated its deterministic commit contract.")
		return
	_selected_tower.set_meta("tower_total_invested", _get_tower_total_invested(_selected_tower) + upgrade_cost)
	_refresh_gameplay_hud()


func _on_tower_choice_pressed(option_id: StringName) -> void:
	if _can_manage_selected_tower():
		_perform_tower_progression_upgrade(option_id)


func _perform_tower_progression_upgrade(option_id: StringName) -> void:
	var tower: Node2D = _selected_tower
	var progression: TowerInstanceProgression = _tower_manager.call("get_tower_progression", tower) as TowerInstanceProgression if _tower_manager != null else null
	if progression == null:
		return
	var plan: Dictionary = progression.plan_next_upgrade(option_id)
	if not bool(plan.get("success", false)):
		return
	var upgrade_cost: int = int(plan.get("battle_immunity_cost", 0))
	if upgrade_cost <= 0:
		push_error("Tower progression requires a positive workflow-test immunity cost beyond Battle Lv1.")
		return
	var target_level: int = int(plan.get("target_level", 0))
	var event_name: StringName = &"upgrade" if target_level == 2 else StringName("upgrade_%d" % target_level)
	var source_id: StringName = _make_tower_transaction_source(tower, event_name)
	var reservation: EconomyReservation = _economy_service.prepare_transaction(EconomyTransaction.TYPE_UPGRADE_SPEND, upgrade_cost, source_id) if _economy_service != null else null
	if reservation == null:
		return
	var previous_state: Dictionary = progression.get_snapshot()
	var previous_profile: AntibodyEmissionNodeProfile = _get_tower_runtime_profile(tower)
	var previous_effect_state: Dictionary = _tower_manager.call("get_tower_meta_effect_snapshot", tower) as Dictionary if _tower_manager != null else {}
	if previous_profile == null or previous_effect_state.is_empty():
		_economy_service.cancel_prepared_transaction(reservation)
		return
	var base_profile_override: AntibodyEmissionNodeProfile = null
	if target_level == 2:
		var target_profile: AntibodyEmissionNodeProfile = _get_upgrade_target_profile(previous_profile)
		if target_profile == null:
			_economy_service.cancel_prepared_transaction(reservation)
			return
		base_profile_override = target_profile
	var effects: Array[Dictionary] = plan.get("effects", []) as Array[Dictionary]
	if not bool(_tower_manager.call("apply_tower_meta_effects", tower, effects, base_profile_override)):
		_economy_service.cancel_prepared_transaction(reservation)
		return
	if not progression.apply_upgrade_plan(plan):
		_tower_manager.call("restore_tower_meta_effect_snapshot", tower, previous_effect_state, previous_profile)
		_economy_service.cancel_prepared_transaction(reservation)
		return
	if not _economy_service.commit_prepared_transaction(reservation):
		progression.restore_snapshot(previous_state)
		_tower_manager.call("restore_tower_meta_effect_snapshot", tower, previous_effect_state, previous_profile)
		push_error("Tower progression upgrade transaction violated its deterministic commit contract.")
		return
	tower.set_meta("tower_total_invested", _get_tower_total_invested(tower) + upgrade_cost)
	_refresh_tower_route_marker(tower, progression)
	_refresh_gameplay_hud()


func _refresh_tower_route_marker(tower: Node2D, progression: TowerInstanceProgression) -> void:
	var existing: Node = tower.get_node_or_null("TowerRouteWorkflowMarker") if tower != null else null
	if existing != null:
		existing.queue_free()
	if tower == null or progression == null or progression.combat_route_id.is_empty():
		return
	var marker := Polygon2D.new()
	marker.name = "TowerRouteWorkflowMarker"
	marker.polygon = PackedVector2Array([Vector2(-18, -78), Vector2(18, -78), Vector2(18, -70), Vector2(-18, -70)])
	marker.color = Color(0.25, 0.95, 0.42, 0.94) if progression.combat_route_id == &"route_fast" else Color(1.0, 0.55, 0.16, 0.94)
	tower.add_child(marker)


func _on_tower_sell_pressed() -> void:
	if not _can_manage_selected_tower() or _tower_manager == null:
		return
	var tower_to_sell: Node2D = _selected_tower
	var refund: int = _get_sell_refund_amount(tower_to_sell)
	var source_id: StringName = _make_tower_transaction_source(tower_to_sell, &"sell")
	var reservation: EconomyReservation = _economy_service.prepare_transaction(EconomyTransaction.TYPE_SELL_REFUND, refund, source_id) if _economy_service != null else null
	if reservation == null:
		return
	if not _remove_managed_tower(tower_to_sell):
		_economy_service.cancel_prepared_transaction(reservation)
		return
	if not _economy_service.commit_prepared_transaction(reservation):
		push_error("Prepared tower sell transaction violated its deterministic commit contract.")
		return
	_selected_tower = null


func _setup_debug_hud() -> void:
	var hud: CanvasLayer = CanvasLayer.new()
	hud.name = "Ch01DebugHUD"
	hud.layer = 20
	add_child(hud)

	_status_label = Label.new()
	_status_label.name = "Status"
	_status_label.position = Vector2(16, 16)
	_status_label.text = "Ch01 WIP v0.2"
	_status_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_status_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_status_label.add_theme_constant_override("shadow_offset_x", 2)
	_status_label.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(_status_label)


func _setup_subsystem_debug_overlay() -> void:
	_subsystem_debug_overlay = SubsystemDebugOverlayScript.new() as CanvasLayer
	if _subsystem_debug_overlay == null or not bool(_subsystem_debug_overlay.call("configure", _tower_manager, _hero_card_controller, self)):
		push_error("Ch01 Demo requires a configured subsystem DebugOverlay.")
		return
	_subsystem_debug_overlay.name = "Ch01SubsystemDebugOverlay"
	add_child(_subsystem_debug_overlay)
	_subsystem_debug_overlay.call("set_debug_visible", _debug_enabled)


func _set_debug_visible(is_visible: bool) -> void:
	_debug_enabled = is_visible
	if _debug_enabled and _is_placement_preview_active():
		_refresh_derived_placement_region()
	_refresh_logic_overlay_visibility()
	for enemy: Node2D in _enemies:
		if enemy != null and is_instance_valid(enemy) and enemy.has_method("set_debug_visuals_visible"):
			enemy.call("set_debug_visuals_visible", is_visible)
		if enemy != null and is_instance_valid(enemy) and enemy.has_method("set_debug_status_effect_marker"):
			enemy.call("set_debug_status_effect_marker", "", Color.TRANSPARENT, false)
	if _tower_manager != null:
		_tower_manager.call("set_debug_ranges_visible", is_visible)
	if _status_label != null:
		_status_label.visible = is_visible
		_status_label.text = "Ch01 R4 debug: ordered path / blocker placement"
	if _subsystem_debug_overlay != null:
		_subsystem_debug_overlay.call("set_debug_visible", is_visible)
	if is_visible:
		_refresh_debug_enemy_status_markers()


func _toggle_tower_system_debug() -> void:
	if _tower_manager == null:
		return
	_tower_manager.call("set_enabled", not bool(_tower_manager.call("is_enabled")))
	if _status_label != null:
		_status_label.text = "Tower System / 塔系统: %s" % ("ON / 开" if bool(_tower_manager.call("is_enabled")) else "OFF / 关")


func _toggle_hero_card_system_debug() -> void:
	if _hero_card_controller == null:
		return
	var was_enabled: bool = bool(_hero_card_controller.call("is_enabled"))
	_hero_card_controller.call("set_enabled", not was_enabled)
	if _status_label != null:
		_status_label.text = "Hero Card / 英雄卡: %s" % ("ON / 开" if bool(_hero_card_controller.call("is_enabled")) else "OFF / 关")


func _trigger_enemy_action(action_name: StringName) -> void:
	var enemy: Node2D = _probe_enemy
	if enemy == null or not is_instance_valid(enemy):
		enemy = _enemies[0] if not _enemies.is_empty() else null
	if enemy == null:
		return

	match action_name:
		&"hit":
			enemy.call("play_hit")
		&"attack":
			enemy.call("play_attack")
			_trigger_base_hit_feedback()
		&"death":
			enemy.call("play_death")
		_:
			enemy.call("play_move")

	var message: String = "Ch01 enemy action: %s" % action_name
	print(message)
	if _status_label != null:
		_status_label.text = message


func _set_base_state(state_name: StringName) -> void:
	if _lotus_core == null or not _lotus_core.has_method("set_healthy"):
		return

	match state_name:
		&"healthy":
			_lotus_core.call("set_healthy")
		&"hit":
			_lotus_core.call("set_hit")
		&"damaged":
			_lotus_core.call("set_damaged")
		&"critical":
			_lotus_core.call("set_critical")
		&"healed":
			_lotus_core.call("set_healed")
		_:
			_lotus_core.call("set_healthy")

	var message: String = "Ch01 base state: %s" % state_name
	print(message)
	if _status_label != null:
		_status_label.text = message


func _trigger_base_hit_feedback() -> void:
	if _lotus_core == null or not _lotus_core.has_method("play_hit_feedback"):
		return
	_lotus_core.call("play_hit_feedback")


func _trigger_antibody_node_debug_action() -> void:
	var message := "Antibody Emission Node / 抗体发射节点 uses automatic FIRST projectile combat / 自动最前目标投射物战斗。"
	print(message)
	if _status_label != null:
		_status_label.text = message


func _trigger_neutral_tower_debug_action() -> void:
	_trigger_antibody_node_debug_action()


func _on_build_button_pressed() -> void:
	_on_tower_family_build_button_pressed(_tower_run_entries[0].get("tower_family_id", &"") as StringName if not _tower_run_entries.is_empty() else &"")


func _on_tower_family_build_button_pressed(family_id: StringName) -> void:
	if _is_game_paused or not _build_buttons.has(family_id):
		return
	var pressed_button: Button = _build_buttons[family_id]
	if pressed_button.button_pressed:
		_selected_build_family_id = family_id
		for other_family_id: StringName in _build_buttons:
			if other_family_id != family_id:
				(_build_buttons[other_family_id] as Button).button_pressed = false
		if _hero_card_hud_input != null:
			_hero_card_hud_input.cancel_pending()
	_set_build_mode(pressed_button.button_pressed)


func _on_hero_card_deployment_started() -> void:
	if _is_placement_preview_active():
		_set_build_mode(false)


func _on_wave_button_pressed() -> void:
	request_start_next_wave()


func request_start_next_wave() -> bool:
	return _start_next_wave()


func _on_pause_button_pressed() -> void:
	_set_game_paused(not _is_game_paused)


func _on_pause_menu_resume_pressed() -> void:
	_set_game_paused(false)


func _on_pause_menu_restart_pressed() -> void:
	if _is_game_paused and _pause_restart_confirmation != null:
		if _pause_return_confirmation != null:
			_pause_return_confirmation.visible = false
		_pause_restart_confirmation.visible = true


func _on_pause_restart_cancelled() -> void:
	if _pause_restart_confirmation != null:
		_pause_restart_confirmation.visible = false


func _on_pause_restart_confirmed() -> void:
	if _is_game_paused:
		_request_run_rebuild()


func _on_pause_menu_return_lobby_pressed() -> void:
	if _is_game_paused and not _return_to_lobby_requested and _pause_return_confirmation != null:
		if _pause_restart_confirmation != null:
			_pause_restart_confirmation.visible = false
		_pause_return_confirmation.visible = true
		_refresh_result_label_layout()


func _on_pause_return_lobby_cancelled() -> void:
	if _pause_return_confirmation != null:
		_pause_return_confirmation.visible = false
	_refresh_result_label_layout()


func _on_pause_return_lobby_confirmed() -> void:
	if _is_game_paused:
		_request_return_to_lobby()


func _on_result_retry_pressed() -> void:
	if _is_failed or _is_victorious:
		_request_run_rebuild()


func _on_result_return_lobby_pressed() -> void:
	if (_is_failed or _is_victorious) and not _return_to_lobby_requested:
		_request_return_to_lobby()


func _request_run_rebuild() -> bool:
	if _restart_scene_reload_requested or not _runtime_initialized or get_tree() == null:
		return false
	_restart_scene_reload_requested = true
	if not clear_runtime_state_for_restart():
		_restart_scene_reload_requested = false
		return false
	get_tree().paused = false
	call_deferred("_reload_current_run_scene")
	return true


func _request_return_to_lobby() -> bool:
	if _return_to_lobby_requested or not _runtime_initialized or get_tree() == null:
		return false
	_return_to_lobby_requested = true
	if not clear_runtime_state_for_lobby_return():
		_return_to_lobby_requested = false
		return false
	_set_test_music_state(&"stopped")
	get_tree().paused = false
	call_deferred("_change_to_lobby_after_run_cleanup")
	return true


func _change_to_lobby_after_run_cleanup() -> void:
	if get_tree() == null:
		_return_to_lobby_requested = false
		return
	await get_tree().process_frame
	return_to_lobby_cleanup_completed.emit(get_run_cleanup_snapshot())
	var change_error: Error = get_tree().change_scene_to_file(LOBBY_SCENE_PATH)
	if change_error != OK:
		_return_to_lobby_requested = false
		push_error("Ch01 Demo could not return to the lobby: %s" % change_error)


func _reload_current_run_scene() -> void:
	if get_tree() == null:
		_restart_scene_reload_requested = false
		return
	var reload_error: Error = get_tree().reload_current_scene()
	if reload_error != OK:
		_restart_scene_reload_requested = false
		push_error("Ch01 Demo could not reload the current scene for run restart: %s" % reload_error)


func _set_game_paused(value: bool) -> void:
	if _is_game_paused == value:
		return
	if value and (_is_failed or _is_victorious):
		return
	_is_game_paused = value
	if _hero_card_hud_input != null and _hero_card_hud_input.has_method("set_gameplay_paused"):
		_hero_card_hud_input.call("set_gameplay_paused", _is_game_paused)
	if get_tree() != null:
		get_tree().paused = _is_game_paused
	_refresh_gameplay_hud()


func is_game_paused() -> bool:
	return _is_game_paused


## R53 independent-validation seam. This is deliberately a narrow public
## boundary: every rejection is decided before the existing terminal flow is
## invoked, and ordinary launches cannot enable it accidentally.
func request_validation_result_for_test(outcome: StringName) -> bool:
	if not _has_exact_return_exit_validation_contract_token():
		return false
	if outcome != &"victory" and outcome != &"defeat":
		return false
	if not _is_clean_validation_prepare_phase():
		return false
	if outcome == &"victory":
		_trigger_victory()
	else:
		_trigger_defeat()
	return true


func _has_exact_return_exit_validation_contract_token() -> bool:
	var matching_token_count: int = 0
	for argument: String in OS.get_cmdline_user_args():
		if argument == RETURN_EXIT_VALIDATION_CONTRACT_ARG:
			matching_token_count += 1
	return matching_token_count == 1


func _is_clean_validation_prepare_phase() -> bool:
	if not _runtime_initialized or _run_readiness_stage != RUN_READINESS_STAGE_READY:
		return false
	if _is_game_paused or _is_failed or _is_victorious:
		return false
	if _wave_in_progress or _current_wave_index != -1:
		return false
	if _return_to_lobby_requested or _restart_scene_reload_requested:
		return false
	if _is_placement_preview_active():
		return false
	if _hero_card_hud_input != null and _hero_card_hud_input.is_deploying():
		return false
	return true


func _cancel_pending_deployments_for_wave_start() -> void:
	if _is_placement_preview_active():
		_set_build_mode(false)
	if _hero_card_hud_input != null:
		_hero_card_hud_input.cancel_pending()


func _start_next_wave() -> bool:
	if not _runtime_initialized:
		return false
	if _is_game_paused or _return_to_lobby_requested or _wave_in_progress or _is_failed or _is_victorious:
		return false
	if _current_wave_index + 1 >= WAVE_DEFINITIONS.size():
		return false

	var next_wave_index: int = _current_wave_index + 1
	var definition: WaveDefinitionType = WAVE_DEFINITIONS[next_wave_index]
	var generator: WaveSequenceGeneratorType = WaveSequenceGeneratorType.new() as WaveSequenceGeneratorType
	if generator == null or not generator.configure(definition):
		push_error("Ch01 wave definition could not configure runtime generator: %d" % (next_wave_index + 1))
		return false

	_cancel_pending_deployments_for_wave_start()
	_current_wave_index = next_wave_index
	_wave_generator = generator
	_spawned_enemy_count = 0
	_resolved_enemy_count = 0
	_wave_in_progress = true
	_wave_elapsed_s = 0.0
	_set_test_music_state(&"battle")
	_play_test_sfx(&"wave_start", 520.0)
	_emit_due_wave_events()
	_refresh_gameplay_hud()
	print("Ch01 wave %d begin" % (_current_wave_index + 1))
	return true


func _process_wave_spawning(delta: float) -> void:
	if not _wave_in_progress or _current_wave_index < 0 or _wave_generator == null:
		return
	_wave_elapsed_s += maxf(delta, 0.0)
	_emit_due_wave_events()


func _emit_due_wave_events() -> void:
	if _wave_generator == null or _current_wave_index < 0:
		return
	var definition: WaveDefinitionType = WAVE_DEFINITIONS[_current_wave_index]
	var emitted_events: Array[Dictionary] = _wave_generator.poll(_wave_elapsed_s)
	for event: Dictionary in emitted_events:
		var profile: EnemyProfileType = _get_profile_for_wave_event(definition, event)
		var instance_key: StringName = event.get("instance_key", &"") as StringName
		if profile == null or _spawn_enemy(0.0, profile, instance_key) == null:
			push_error("Ch01 wave spawn failed for event: %s" % event)
			_wave_in_progress = false
			return
	_spawned_enemy_count = _wave_generator.get_emitted_count()
	if not emitted_events.is_empty():
		print("Ch01 wave %d spawned=%d/%d elapsed=%.3f" % [
			_current_wave_index + 1,
			_spawned_enemy_count,
			_wave_generator.get_total_event_count(),
			_wave_elapsed_s,
		])
	_refresh_gameplay_hud()


func _get_profile_for_wave_event(definition: WaveDefinitionType, event: Dictionary) -> EnemyProfileType:
	if definition == null:
		return null
	var group_index: int = int(event.get("group_index", -1))
	if group_index < 0 or group_index >= definition.spawn_groups.size():
		return null
	var group: WaveSpawnGroupType = definition.spawn_groups[group_index]
	if group == null or group.enemy_profile == null:
		return null
	if group.enemy_profile.enemy_id != StringName(event.get("enemy_id", &"")):
		return null
	return group.enemy_profile


func _set_build_mode(is_enabled: bool) -> void:
	_placement_state = PlacementState.PREVIEW if is_enabled else PlacementState.IDLE
	if _placement_preview_root != null:
		_placement_preview_root.visible = is_enabled
	if is_enabled and _debug_enabled:
		_refresh_derived_placement_region()
	_refresh_logic_overlay_visibility()
	_refresh_gameplay_hud()


func _is_placement_preview_active() -> bool:
	return _placement_state == PlacementState.PREVIEW


func _update_placement_preview() -> void:
	if _placement_preview_root == null or not _is_placement_preview_active():
		return

	var preview_position: Vector2 = _preview_probe_position if _preview_probe_active else get_global_mouse_position()
	_placement_preview_root.position = preview_position
	var is_allowed: bool = _is_neutral_tower_placement_allowed(preview_position)
	var state_color: Color = PLACEMENT_ALLOWED_COLOR if is_allowed else PLACEMENT_BLOCKED_COLOR
	if _placement_preview_tower != null:
		_placement_preview_tower.modulate = Color(state_color.r, state_color.g, state_color.b, 0.58)
		_orient_preview_toward_road()


func _orient_preview_toward_road() -> void:
	var path: Path2D = _build_enemy_path()
	if path == null or path.curve == null or _placement_preview_tower == null:
		return
	var range_origin: Vector2 = _placement_preview_tower.call("get_range_origin_world_position") as Vector2
	if not range_origin.is_finite():
		return
	var closest_offset: float = path.curve.get_closest_offset(path.to_local(range_origin))
	var road_world: Vector2 = path.to_global(path.curve.sample_baked(closest_offset))
	if road_world.distance_to(range_origin) <= 0.001:
		var curve_length: float = path.curve.get_baked_length()
		road_world = path.to_global(path.curve.sample_baked(clampf(closest_offset + PREVIEW_ROAD_FALLBACK_DISTANCE_PX, 0.0, curve_length)))
	_placement_preview_tower.call("set_target_world_position", road_world, true)


func _refresh_gameplay_hud() -> void:
	_refresh_path_direction_markers_visibility()
	_refresh_base_vital_bars()
	var blocking_pause_visible: bool = _is_game_paused and not _is_failed and not _is_victorious
	var blocking_victory_visible: bool = _is_victorious and not _is_failed
	var blocking_defeat_visible: bool = _is_failed
	var loading_visible: bool = _test_loading_root != null and _test_loading_root.visible
	if _energy_label != null:
		_energy_label.text = "Energy %d" % get_economy_balance()
	if _base_hp_label != null:
		_base_hp_label.text = "Base HP %d/%d" % [_base_hp, _base_max_hp]
	if _wave_label != null:
		_wave_label.text = _get_wave_status_text()
	if not _build_buttons.is_empty():
		var selected_cost: int = _get_build_profile().build_cost
		var selected_can_build: bool = get_economy_balance() >= selected_cost and not _is_failed and not _is_victorious and not _is_game_paused
		if not selected_can_build and not _is_game_paused and _is_placement_preview_active():
			_placement_state = PlacementState.IDLE
			if _placement_preview_root != null:
				_placement_preview_root.visible = false
			_refresh_logic_overlay_visibility()
		for family_id: StringName in _build_buttons:
			var button: Button = _build_buttons[family_id]
			var entry: Dictionary = _get_tower_run_entry(family_id)
			var profile: AntibodyEmissionNodeProfile = entry.get("battle_profile") as AntibodyEmissionNodeProfile
			var build_cost: int = profile.build_cost if profile != null else 0
			var display_name: String = str(entry.get("display_name", family_id))
			var can_build: bool = get_economy_balance() >= build_cost and not _is_failed and not _is_victorious and not _is_game_paused
			button.disabled = not can_build
			button.button_pressed = _is_placement_preview_active() and family_id == _selected_build_family_id
			if button.button_pressed:
				button.text = "Placing %s / 正在放置%s" % [display_name, display_name]
			elif get_economy_balance() < build_cost and not _is_failed and not _is_victorious:
				button.text = "Need Energy / 需要能量 %d" % build_cost
			else:
				button.text = "Place %s / 放置%s (%d)" % [display_name, display_name, build_cost]
	if _wave_button != null:
		var next_wave_index: int = _current_wave_index + 1
		_wave_button.disabled = _is_game_paused or _wave_in_progress or _is_failed or _is_victorious or next_wave_index >= WAVE_DEFINITIONS.size()
		if _is_failed:
			_wave_button.text = "Battle Failed"
		elif _is_victorious or next_wave_index >= WAVE_DEFINITIONS.size():
			_wave_button.text = "All Waves Clear"
		elif _wave_in_progress:
			_wave_button.text = "Wave In Progress"
		else:
			_wave_button.text = "Start Wave %d" % (next_wave_index + 1)
	if _pause_button != null:
		_pause_button.disabled = _is_failed or _is_victorious
		_pause_button.text = "Resume / 继续" if _is_game_paused else "Pause / 暂停"
	if _failure_label != null:
		_failure_label.visible = blocking_defeat_visible
	if _victory_label != null:
		_victory_label.visible = blocking_victory_visible
	if _blocking_modal_root != null:
		_blocking_modal_root.visible = _runtime_initialized and not loading_visible and (blocking_pause_visible or blocking_victory_visible or blocking_defeat_visible)
	if _pause_menu_panel != null:
		_pause_menu_panel.visible = blocking_pause_visible
	if _pause_restart_confirmation != null and not _is_game_paused:
		_pause_restart_confirmation.visible = false
	if _pause_return_confirmation != null and not _is_game_paused:
		_pause_return_confirmation.visible = false
	if _victory_result_panel != null:
		_victory_result_panel.visible = blocking_victory_visible
	if _defeat_result_panel != null:
		_defeat_result_panel.visible = blocking_defeat_visible
	if _victory_stars_label != null:
		_victory_stars_label.text = "%s  %d / 3 星" % ["★".repeat(_get_victory_star_count()), _get_victory_star_count()]
	_refresh_tower_selection_hud()


func _get_wave_status_text() -> String:
	if _is_failed:
		return "Battle Failed"
	if _is_victorious:
		var final_total: int = WAVE_DEFINITIONS[-1].get_total_enemy_count()
		return "Wave 5/5 - Spawned %d/%d - Resolved %d/%d" % [
			final_total,
			final_total,
			final_total,
			final_total,
		]
	if _current_wave_index < 0:
		return "Wave: Ready"
	var wave_number: int = _current_wave_index + 1
	var wave_total: int = WAVE_DEFINITIONS.size()
	var enemy_total: int = WAVE_DEFINITIONS[_current_wave_index].get_total_enemy_count()
	return "Wave %d/%d - Spawned %d/%d - Resolved %d/%d" % [
		wave_number,
		wave_total,
		_spawned_enemy_count,
		enemy_total,
		_resolved_enemy_count,
		enemy_total,
	]


func _refresh_result_label_layout() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	var result_position: Vector2 = ((viewport_size - RESULT_LABEL_SIZE) * 0.5) + RESULT_LABEL_OFFSET
	if _failure_label != null:
		_failure_label.position = result_position
	if _victory_label != null:
		_victory_label.position = result_position
	var result_panel_position: Vector2 = ((viewport_size - RESULT_PANEL_SIZE) * 0.5) + RESULT_PANEL_OFFSET
	if _victory_result_panel != null:
		_victory_result_panel.position = result_panel_position
	if _defeat_result_panel != null:
		_defeat_result_panel.position = result_panel_position
	if _pause_menu_panel != null:
		var pause_size: Vector2 = _pause_menu_panel.get_combined_minimum_size()
		pause_size.x = maxf(pause_size.x, PAUSE_PANEL_SIZE.x)
		pause_size.y = maxf(pause_size.y, PAUSE_PANEL_SIZE.y)
		_pause_menu_panel.size = pause_size
		_pause_menu_panel.position = (viewport_size - pause_size) * 0.5


func _get_victory_star_count() -> int:
	if _base_max_hp <= 0:
		return 1
	if _base_hp >= _base_max_hp:
		return 3
	if _base_hp * 2 >= _base_max_hp:
		return 2
	return 1


func _refresh_logic_overlay_visibility() -> void:
	if _debug_root != null:
		_debug_root.visible = _debug_enabled
	if _placement_region_sprite != null:
		_placement_region_sprite.visible = _debug_enabled and _is_placement_preview_active()
	if _enemy_path_line != null:
		_enemy_path_line.visible = _debug_enabled
	if _click_markers != null:
		_click_markers.visible = _debug_enabled


func _try_place_antibody_node(point: Vector2, add_marker: bool) -> bool:
	var allowed: bool = _run_antibody_node_footprint_placement_check(point, add_marker)
	if not allowed:
		_play_test_sfx(&"tower_place_rejected", 180.0)
		return false
	var build_cost: int = _get_build_profile().build_cost
	var tower_serial: int = _next_economy_tower_serial
	var economy_tower_id: StringName = StringName("ch01_run_tower_%d" % tower_serial)
	var source_id: StringName = StringName("%s_build" % economy_tower_id)
	var reservation: EconomyReservation = _economy_service.prepare_transaction(EconomyTransaction.TYPE_BUILD_SPEND, build_cost, source_id) if _economy_service != null else null
	if reservation == null:
		_print_placement_message(point, false, "not enough energy")
		_play_test_sfx(&"tower_place_rejected", 180.0)
		return false

	var tower: Node2D = _place_antibody_emission_node(point, true)
	if tower == null:
		_economy_service.cancel_prepared_transaction(reservation)
		_play_test_sfx(&"tower_place_rejected", 180.0)
		return false
	tower.set_meta("economy_tower_id", economy_tower_id)
	if not _economy_service.commit_prepared_transaction(reservation):
		push_error("Prepared tower build transaction violated its deterministic commit contract.")
		return false
	_next_economy_tower_serial += 1
	_print_placement_message(point, true, "energy=%d" % get_economy_balance())
	_play_test_sfx(&"tower_place_success", 720.0)
	return true


func _try_place_neutral_tower(point: Vector2, add_marker: bool) -> bool:
	return _try_place_antibody_node(point, add_marker)


func _run_antibody_node_footprint_placement_check(point: Vector2, add_marker: bool) -> bool:
	var footprint_allowed: bool = _is_antibody_node_placement_allowed(point)

	if add_marker:
		_add_click_marker(point, footprint_allowed)

	var reason: StringName = _get_antibody_node_placement_rejection_reason(point)
	var message: String = "Ch01 antibody node footprint check at %s shape=%s allowed=%s reason=%s" % [
		Vector2i(point.round()),
		_get_footprint_shape(),
		footprint_allowed,
		reason,
	]
	print(message)
	if _status_label != null:
		_status_label.text = message
	return footprint_allowed


func _run_footprint_placement_check(point: Vector2, add_marker: bool) -> bool:
	return _run_antibody_node_footprint_placement_check(point, add_marker)


func _is_antibody_node_placement_allowed(point: Vector2) -> bool:
	return _get_antibody_node_placement_rejection_reason(point) == TowerPlacementValidator.REASON_ALLOWED


func _is_neutral_tower_placement_allowed(point: Vector2) -> bool:
	return _is_antibody_node_placement_allowed(point)


func _get_antibody_node_placement_rejection_reason(point: Vector2) -> StringName:
	return _placement_validator.get_shape_rejection_reason(
		point,
		_get_footprint_shape(),
		ANTIBODY_NODE_PLACEMENT_PROFILE.get_visual_bounds_from_anchor(),
		ANTIBODY_NODE_PLACEMENT_PROFILE.get_occlusion_bounds_from_anchor(),
		_occupied_tower_footprints
	)


func _get_neutral_tower_placement_rejection_reason(point: Vector2) -> StringName:
	return _get_antibody_node_placement_rejection_reason(point)


func _get_footprint_radius() -> float:
	return _get_build_profile().footprint_radius_px


func _get_footprint_shape() -> Dictionary:
	var profile: AntibodyEmissionNodeProfile = _get_build_profile()
	if profile.has_method("get_footprint_shape"):
		return profile.get_footprint_shape()
	return TowerPlacementValidator.make_circle_shape(_get_footprint_radius())


func _get_build_attack_range() -> float:
	var attack_profile: AttackProfile = _get_build_profile().attack_profile
	return attack_profile.attack_range_px if attack_profile != null and attack_profile.is_valid() else 0.0


func _make_circle_points(radius: float, segment_count: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in segment_count:
		var angle: float = TAU * float(index) / float(segment_count)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


func _refresh_derived_placement_region() -> void:
	if _placement_region_sprite == null:
		return
	var image_size: Vector2i = Vector2i(
		ceili(CANVAS_SIZE.x / float(PLACEMENT_REGION_SAMPLE_STEP)),
		ceili(CANVAS_SIZE.y / float(PLACEMENT_REGION_SAMPLE_STEP))
	)
	var image: Image = Image.create_empty(image_size.x, image_size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y: int in image_size.y:
		for x: int in image_size.x:
			var sample_point: Vector2 = Vector2(
				(float(x) + 0.5) * PLACEMENT_REGION_SAMPLE_STEP,
				(float(y) + 0.5) * PLACEMENT_REGION_SAMPLE_STEP
			)
			if _is_antibody_node_placement_allowed(sample_point):
				image.set_pixel(x, y, Color(0.18, 0.95, 0.42, 0.22))
	_placement_region_sprite.texture = ImageTexture.create_from_image(image)
	_placement_region_sprite.scale = Vector2.ONE * PLACEMENT_REGION_SAMPLE_STEP
	_placement_region_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _print_placement_message(point: Vector2, is_success: bool, reason: String) -> void:
	var message: String = "Ch01 place antibody emission node at %s success=%s %s" % [
		Vector2i(point.round()),
		is_success,
		reason,
	]
	print(message)
	if _status_label != null:
		_status_label.text = message


func _on_enemy_reached_base(record: Dictionary) -> void:
	if _is_failed or bool(record.get("resolved", false)):
		return

	record["resolved"] = true
	record["active"] = false
	_unregister_enemy_record_from_global_status_registry(record)
	_unregister_enemy_record_from_hero_card(record)
	var enemy: Node2D = record.get("enemy") as Node2D
	if enemy != null:
		_enemies.erase(enemy)
	_mark_wave_enemy_resolved(record, WaveSequenceGeneratorType.RESOLUTION_LEAKED)
	var profile: EnemyProfileType = record.get("profile") as EnemyProfileType
	if profile == null:
		push_error("Leaked enemy has no EnemyProfile; base damage is not guessed.")
	else:
		_apply_base_damage(profile.base_damage)
	_resolve_enemy_record(record)
	_check_wave_completion()


func _on_enemy_died(enemy: Node2D) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	if not _enemies.has(enemy):
		return

	var record: Dictionary = _find_enemy_record(enemy)
	if record.is_empty() or bool(record.get("resolved", false)):
		return
	var profile: EnemyProfileType = record.get("profile") as EnemyProfileType
	var reward: int = profile.kill_reward if profile != null else 0
	var reward_source_id: StringName = _make_enemy_kill_transaction_source(record)
	if profile == null:
		push_error("Defeated enemy has no EnemyProfile; kill reward is not guessed.")
		return
	if reward < 0 or reward_source_id.is_empty():
		push_error("Defeated enemy could not settle its unique kill reward transaction.")
		return
	var reward_reservation: EconomyReservation
	if reward > 0:
		reward_reservation = _economy_service.prepare_transaction(EconomyTransaction.TYPE_KILL_REWARD, reward, reward_source_id) if _economy_service != null else null
		if reward_reservation == null:
			return
	_enemies.erase(enemy)
	record["resolved"] = true
	record["active"] = false
	_unregister_enemy_record_from_global_status_registry(record)
	_mark_wave_enemy_resolved(record, WaveSequenceGeneratorType.RESOLUTION_DEATH)
	if reward_reservation != null and not _economy_service.commit_prepared_transaction(reward_reservation):
		push_error("Prepared kill reward transaction violated its deterministic commit contract.")
		return
	var d2_death_context: Dictionary = {
		"event_id": record.get("global_status_target_id", &"") as StringName,
		"transaction_source_id": reward_source_id,
		"willpower_reward": profile.willpower_reward,
		"resolved_as_death": true,
	}
	var willpower_result: StringName = &"not_attempted"
	if _rogue_status_run_draft_core != null:
		willpower_result = _rogue_status_run_draft_core.record_settled_enemy_kill(
			d2_death_context["event_id"] as StringName,
			d2_death_context["transaction_source_id"] as StringName,
			int(d2_death_context["willpower_reward"]),
			bool(d2_death_context["resolved_as_death"]),
		)
		if willpower_result != RogueStatusRunDraftCore.OK:
			print("Ch01 D2 deferred kill settlement result=%s" % willpower_result)
	var death_snapshot: Dictionary = _make_enemy_runtime_snapshot(record)
	death_snapshot["settlement_result"] = willpower_result
	death_snapshot["economy_transaction_count"] = get_economy_transaction_count()
	enemy_death_settled.emit(death_snapshot)
	var lifecycle_generation: int = _run_lifecycle_generation
	call_deferred("_unregister_enemy_record_from_hero_card_if_current", record, lifecycle_generation)
	_play_test_sfx(&"enemy_kill_reward", 760.0, TEST_SFX_KILL_THROTTLE_S)
	print("Ch01 enemy killed profile=%s reward=%d energy=%d" % [profile.enemy_id if profile != null else &"missing", reward, get_economy_balance()])
	if _status_label != null:
		_status_label.text = "Enemy defeated: +%d energy" % reward
	var remove_callback: Callable = func() -> void:
		if lifecycle_generation != _run_lifecycle_generation:
			return
		_resolve_enemy_record(record)
		_check_wave_completion()
	var remove_timer: Timer = _schedule_scene_owned_timer(0.9, remove_callback)
	if remove_timer != null:
		remove_timer.name = "EnemyDeathRemoveTimer"


func _find_enemy_record(enemy: Node2D) -> Dictionary:
	for record: Dictionary in _enemy_records:
		if record.get("enemy") == enemy:
			return record
	return {}


func _unregister_enemy_record_from_hero_card_if_current(record: Dictionary, lifecycle_generation: int) -> void:
	if lifecycle_generation != _run_lifecycle_generation:
		return
	_unregister_enemy_record_from_hero_card(record)


func _resolve_enemy_record(record: Dictionary) -> void:
	if record.is_empty():
		return
	_unregister_enemy_record_from_hero_card(record)
	_unregister_enemy_record_from_global_status_registry(record)
	if _enemy_records.has(record):
		_enemy_records.erase(record)
	var follow_variant: Variant = record.get("follow")
	if is_instance_valid(follow_variant) and follow_variant is PathFollow2D:
		var follow: PathFollow2D = follow_variant as PathFollow2D
		follow.queue_free()


func _check_wave_completion() -> void:
	if not _wave_in_progress or _current_wave_index < 0 or _wave_generator == null or _is_failed:
		return
	if not _wave_generator.is_complete():
		_refresh_gameplay_hud()
		return

	_wave_in_progress = false
	print("Ch01 wave %d complete" % (_current_wave_index + 1))
	if _current_wave_index == WAVE_DEFINITIONS.size() - 1:
		_trigger_victory()
	else:
		_refresh_gameplay_hud()
		if _auto_start_waves:
			_start_next_wave()


func _mark_wave_enemy_resolved(record: Dictionary, resolution_kind: StringName) -> bool:
	if record.is_empty() or _wave_generator == null:
		return false
	var instance_key: StringName = record.get("wave_instance_key", &"") as StringName
	if instance_key.is_empty() or not _wave_generator.mark_resolved(instance_key, resolution_kind):
		return false
	_resolved_enemy_count = _wave_generator.get_resolved_count()
	return true


func _process_antibody_node_attacks(delta: float) -> void:
	if _tower_manager == null:
		return

	var candidates: Array[Dictionary] = []
	for record: Dictionary in _enemy_records:
		if not bool(record.get("active", false)):
			continue
		var enemy: Node2D = record.get("enemy") as Node2D
		if enemy == null or not is_instance_valid(enemy) or bool(enemy.call("is_dead")):
			continue
		candidates.append({
			"node": enemy,
			"path_progress": float(record.get("progress", 0.0)),
			"spawn_order": int(record.get("spawn_order", 0)),
		})

	_tower_manager.call("update_combat", delta, candidates)


func _process_neutral_tower_attacks(delta: float) -> void:
	_process_antibody_node_attacks(delta)


func _register_enemy_record_with_hero_card(record: Dictionary) -> void:
	if _hero_card_controller == null or record.is_empty():
		return
	var enemy: Node2D = record.get("enemy") as Node2D
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	var spawn_order: int = int(record.get("spawn_order", -1))
	var adapter: HeroCardEnemyAdapter = _hero_card_controller.call("register_enemy", enemy, follow, spawn_order) as HeroCardEnemyAdapter
	if adapter == null:
		push_error("Ch01 Demo could not register enemy with HeroCardDemoController.")
		return
	record["hero_card_adapter"] = adapter


func _unregister_enemy_record_from_hero_card(record: Dictionary) -> void:
	if record.is_empty():
		return
	var adapter: HeroCardEnemyAdapter = record.get("hero_card_adapter") as HeroCardEnemyAdapter
	if _hero_card_controller != null and adapter != null:
		_hero_card_controller.call("unregister_enemy_adapter", adapter)
	record["hero_card_adapter"] = null


func _unregister_enemy_record_from_global_status_registry(record: Dictionary) -> void:
	if record.is_empty() or _run_global_status_registry == null:
		return
	var target_id: StringName = record.get("global_status_target_id", &"") as StringName
	if not target_id.is_empty():
		_run_global_status_registry.unregister_target(target_id)


func _resolve_enemy_move_speed(record: Dictionary) -> float:
	if _run_global_status_registry == null:
		return NAN
	var target_id: StringName = record.get("global_status_target_id", &"") as StringName
	if target_id.is_empty() or not _run_global_status_registry.has_registered_target(target_id):
		return NAN
	return _run_global_status_registry.resolve_target_value(target_id, SharedStatDefinition.STAT_MOVE_SPEED)


func apply_debug_tower_attack_damage_effect() -> bool:
	return _run_global_status_registry != null and _run_global_status_registry.apply_effect(B3_DEBUG_TOWER_ATTACK_DAMAGE_EFFECT)


func apply_debug_enemy_move_speed_effect() -> bool:
	return _run_global_status_registry != null and _run_global_status_registry.apply_effect(B3_DEBUG_ENEMY_MOVE_SPEED_EFFECT)


func apply_debug_tower_attack_interval_effect() -> bool:
	return _run_global_status_registry != null and _run_global_status_registry.apply_effect(B3_DEBUG_TOWER_ATTACK_INTERVAL_EFFECT)


func apply_debug_hero_attack_interval_effect() -> bool:
	return _run_global_status_registry != null and _run_global_status_registry.apply_effect(B3_DEBUG_HERO_ATTACK_INTERVAL_EFFECT)


func apply_debug_enemy_self_move_speed_effect(enemy: Node2D) -> bool:
	if _run_global_status_registry == null or enemy == null or not is_instance_valid(enemy):
		return false
	var target_id: StringName = get_enemy_global_status_target_id(enemy)
	return not target_id.is_empty() and _run_global_status_registry.apply_unit_local_effect(target_id, B3_DEBUG_ENEMY_SELF_MOVE_SPEED_EFFECT)


func trigger_debug_status_effect(effect_id: StringName) -> bool:
	var applied: bool = false
	match effect_id:
		B3_DEBUG_TOWER_ATTACK_DAMAGE_EFFECT.effect_id:
			applied = apply_debug_tower_attack_damage_effect()
		B3_DEBUG_TOWER_ATTACK_INTERVAL_EFFECT.effect_id:
			applied = apply_debug_tower_attack_interval_effect()
		B3_DEBUG_ENEMY_MOVE_SPEED_EFFECT.effect_id:
			applied = apply_debug_enemy_move_speed_effect()
		B3_DEBUG_HERO_ATTACK_INTERVAL_EFFECT.effect_id:
			applied = apply_debug_hero_attack_interval_effect()
		B3_DEBUG_ENEMY_SELF_MOVE_SPEED_EFFECT.effect_id:
			var front_enemy: Node2D = _get_frontmost_active_enemy()
			if front_enemy == null:
				return false
			applied = apply_debug_enemy_self_move_speed_effect(front_enemy)
			if applied:
				_debug_enemy_self_effect_target_id = get_enemy_global_status_target_id(front_enemy)
		_:
			return false
	if applied:
		_debug_status_effect_ever_triggered[effect_id] = true
	return applied


func clear_debug_status_effects_from_debug_panel() -> bool:
	if _run_global_status_registry == null:
		return false
	_run_global_status_registry.clear_all_effects()
	_debug_enemy_self_effect_target_id = &""
	_refresh_debug_enemy_status_markers()
	return true


func get_debug_status_effect_panel_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for profile: StatusEffectProfile in [
		B3_DEBUG_TOWER_ATTACK_DAMAGE_EFFECT,
		B3_DEBUG_TOWER_ATTACK_INTERVAL_EFFECT,
		B3_DEBUG_ENEMY_MOVE_SPEED_EFFECT,
		B3_DEBUG_HERO_ATTACK_INTERVAL_EFFECT,
		B3_DEBUG_ENEMY_SELF_MOVE_SPEED_EFFECT,
	]:
		rows.append(_make_debug_status_effect_panel_row(profile))
	return rows


func _make_debug_status_effect_panel_row(profile: StatusEffectProfile) -> Dictionary:
	var effect_id: StringName = profile.effect_id
	var state: GlobalStatusRegistry.EffectState = GlobalStatusRegistry.EffectState.NONE
	var remaining_seconds: float = 0.0
	var affected_count: int = 0
	var target_id: StringName = &""
	if _run_global_status_registry != null:
		if StringName(profile.target_scope) == StatusEffectProfile.TARGET_SCOPE_RUN_GLOBAL:
			state = _run_global_status_registry.get_global_effect_state(effect_id)
			remaining_seconds = _run_global_status_registry.get_global_effect_remaining_seconds(effect_id)
			affected_count = _get_debug_status_effect_affected_count(profile)
		else:
			state = _run_global_status_registry.get_target_effect_state(_debug_enemy_self_effect_target_id, effect_id)
			remaining_seconds = _run_global_status_registry.get_target_effect_remaining_seconds(_debug_enemy_self_effect_target_id, effect_id)
			affected_count = 1 if state != GlobalStatusRegistry.EffectState.NONE else 0
			if state != GlobalStatusRegistry.EffectState.NONE and _run_global_status_registry.has_registered_target(_debug_enemy_self_effect_target_id):
				target_id = _debug_enemy_self_effect_target_id
	var state_text: String = "未触发"
	if state == GlobalStatusRegistry.EffectState.NONE:
		if _debug_status_effect_ever_triggered.get(effect_id, false):
			state_text = "结束"
		elif StringName(profile.target_scope) == StatusEffectProfile.TARGET_SCOPE_UNIT_LOCAL and _get_frontmost_active_enemy() == null:
			state_text = "场上无可用敌人"
	elif state == GlobalStatusRegistry.EffectState.PENDING:
		state_text = "等待生效"
	elif state == GlobalStatusRegistry.EffectState.ACTIVE:
		state_text = "等待目标" if affected_count == 0 and StringName(profile.target_scope) == StatusEffectProfile.TARGET_SCOPE_RUN_GLOBAL else "生效"
	return {
		"effect_id": effect_id,
		"state": state_text,
		"remaining_seconds": remaining_seconds,
		"affected_count": affected_count,
		"target_id": target_id,
	}


func _get_debug_status_effect_affected_count(profile: StatusEffectProfile) -> int:
	if _run_global_status_registry == null or _run_global_status_registry.get_global_effect_state(profile.effect_id) == GlobalStatusRegistry.EffectState.NONE:
		return 0
	var category: StringName = profile.target_categories[0] if profile.target_categories.size() == 1 else &""
	match category:
		StatusEffectProfile.TARGET_CATEGORY_TOWER:
			return (_tower_manager.call("get_towers") as Array).size() if _tower_manager != null else 0
		StatusEffectProfile.TARGET_CATEGORY_HERO:
			var hero_target_id: StringName = _hero_card_controller.call("get_global_status_target_id") as StringName if _hero_card_controller != null else &""
			return 1 if not hero_target_id.is_empty() and _run_global_status_registry.has_registered_target(hero_target_id) else 0
		StatusEffectProfile.TARGET_CATEGORY_ENEMY:
			var count: int = 0
			for record: Dictionary in _enemy_records:
				if bool(record.get("active", false)) and not bool(record.get("resolved", false)):
					count += 1
			return count
		_:
			return 0


func _get_frontmost_active_enemy() -> Node2D:
	var selected_enemy: Node2D
	var selected_progress: float = -INF
	var selected_spawn_order: int = 2147483647
	for record: Dictionary in _enemy_records:
		var enemy: Node2D = record.get("enemy") as Node2D
		if enemy == null or not is_instance_valid(enemy) or not bool(record.get("active", false)) or bool(record.get("resolved", false)):
			continue
		var follow: PathFollow2D = record.get("follow") as PathFollow2D
		if follow == null or not is_instance_valid(follow):
			continue
		var progress: float = follow.progress
		var spawn_order: int = int(record.get("spawn_order", 2147483647))
		if progress > selected_progress or (is_equal_approx(progress, selected_progress) and spawn_order < selected_spawn_order):
			selected_enemy = enemy
			selected_progress = progress
			selected_spawn_order = spawn_order
	return selected_enemy


func _refresh_debug_enemy_status_markers() -> void:
	if _run_global_status_registry == null:
		return
	for record: Dictionary in _enemy_records:
		var enemy: Node2D = record.get("enemy") as Node2D
		if enemy == null or not is_instance_valid(enemy) or not enemy.has_method("set_debug_status_effect_marker"):
			continue
		var target_id: StringName = record.get("global_status_target_id", &"") as StringName
		var has_slow: bool = _run_global_status_registry.get_target_effect_state(target_id, B3_DEBUG_ENEMY_MOVE_SPEED_EFFECT.effect_id) == GlobalStatusRegistry.EffectState.ACTIVE
		var has_haste: bool = _run_global_status_registry.get_target_effect_state(target_id, B3_DEBUG_ENEMY_SELF_MOVE_SPEED_EFFECT.effect_id) == GlobalStatusRegistry.EffectState.ACTIVE
		if not _debug_enabled or (not has_slow and not has_haste):
			enemy.call("set_debug_status_effect_marker", "", Color.TRANSPARENT, false)
			continue
		var resolved_speed: float = _run_global_status_registry.resolve_target_value(target_id, SharedStatDefinition.STAT_MOVE_SPEED)
		var base_speed: float = float(enemy.call("get_move_speed_px_s"))
		var multiplier: float = resolved_speed / base_speed if is_finite(resolved_speed) and base_speed > 0.0 else NAN
		var marker: String = ("↓ " if has_slow else "") + ("↑ " if has_haste else "") + "移速 ×%.2f" % multiplier
		var color: Color = Color(0.55, 0.82, 1.0, 1.0) if has_slow and not has_haste else Color(1.0, 0.67, 0.28, 1.0)
		enemy.call("set_debug_status_effect_marker", marker, color, true)


func clear_debug_status_effects_for_lifecycle(clear_reason: StringName) -> bool:
	if not clear_reason in TemporaryStatModifier.SUPPORTED_CLEAR_REASONS or _run_global_status_registry == null:
		return false
	_run_global_status_registry.clear_all_effects()
	_debug_enemy_self_effect_target_id = &""
	_refresh_debug_enemy_status_markers()
	return true


func clear_runtime_state_for_restart() -> bool:
	var cleanup_snapshot: Dictionary = request_terminal_quiescence(TemporaryStatModifier.CLEAR_REASON_RUN_RESTART)
	return bool(cleanup_snapshot.get("cleared", false))


func clear_runtime_state_for_lobby_return() -> bool:
	var cleanup_snapshot: Dictionary = request_terminal_quiescence(TemporaryStatModifier.CLEAR_REASON_SCENE_UNLOAD)
	if not bool(cleanup_snapshot.get("cleared", false)):
		return false
	_clear_managed_towers_for_lobby_return()
	_clear_deployed_hero_for_lobby_return()
	_wave_generator = null
	_current_wave_index = -1
	_spawned_enemy_count = 0
	_resolved_enemy_count = 0
	_wave_elapsed_s = 0.0
	if _economy_service != null and _economy_service.balance_changed.is_connected(_on_economy_balance_changed):
		_economy_service.balance_changed.disconnect(_on_economy_balance_changed)
	_economy_service = null
	_hero_run_snapshot = null
	_rogue_status_d3_execution_port = null
	_run_global_status_registry = null
	_runtime_initialized = false
	return true


func request_terminal_quiescence(clear_reason: StringName) -> Dictionary:
	if not clear_reason in TemporaryStatModifier.SUPPORTED_CLEAR_REASONS:
		var rejected_snapshot: Dictionary = get_run_cleanup_snapshot()
		rejected_snapshot["clear_reason"] = clear_reason
		rejected_snapshot["cleared"] = false
		rejected_snapshot["rejected"] = true
		return rejected_snapshot
	_run_lifecycle_generation += 1
	var cleared: bool = _clear_terminal_runtime_state(clear_reason)
	_cancel_scene_owned_async_work()
	var cleanup_snapshot: Dictionary = get_run_cleanup_snapshot()
	cleanup_snapshot["clear_reason"] = clear_reason
	cleanup_snapshot["cleared"] = cleared
	cleanup_snapshot["quiescent"] = cleared and int(cleanup_snapshot.get("scene_owned_timer_count", -1)) == 0 and int(cleanup_snapshot.get("minimum_feedback_tween_count", -1)) == 0 and int(cleanup_snapshot.get("active_dynamic_audio_player_count", -1)) == 0
	return cleanup_snapshot


func get_run_cleanup_snapshot() -> Dictionary:
	var active_hero_count: int = 0
	if _hero_card_controller != null and _hero_card_controller.has_method(&"get_active_hero"):
		var hero: HeroCardGrayboxActor = _hero_card_controller.call("get_active_hero") as HeroCardGrayboxActor
		active_hero_count = 1 if hero != null and is_instance_valid(hero) else 0
	var active_timer_count: int = 0
	for timer: Timer in _scene_owned_timers:
		if timer != null and is_instance_valid(timer):
			active_timer_count += 1
	var active_tween_count: int = 0
	for tween: Tween in _minimum_feedback_tweens.values():
		if tween != null and is_instance_valid(tween):
			active_tween_count += 1
	var active_dynamic_audio_player_count: int = 0
	for child: Node in get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player != null and is_instance_valid(player) and player != _test_music_player and player.playing:
			active_dynamic_audio_player_count += 1
	var projectile_count: int = 0
	var impact_vfx_count: int = 0
	if _world_combat_visuals != null and is_instance_valid(_world_combat_visuals):
		var projectiles_root: Node = _world_combat_visuals.call("get_projectiles_root") as Node
		var impact_vfx_root: Node = _world_combat_visuals.call("get_impact_vfx_root") as Node
		projectile_count = _active_child_count(projectiles_root)
		impact_vfx_count = _active_child_count(impact_vfx_root)
	return {
		"return_to_lobby_requested": _return_to_lobby_requested,
		"runtime_initialized": _runtime_initialized,
		"wave_in_progress": _wave_in_progress,
		"current_wave_index": _current_wave_index,
		"enemy_count": _enemies.size(),
		"tower_count": _get_managed_towers().size(),
		"active_hero_count": active_hero_count,
		"economy_balance": get_economy_balance(),
		"economy_transaction_count": get_economy_transaction_count(),
		"game_paused": _is_game_paused,
		"lifecycle_generation": _run_lifecycle_generation,
		"scene_owned_timer_count": active_timer_count,
		"minimum_feedback_tween_count": active_tween_count,
		"active_dynamic_audio_player_count": active_dynamic_audio_player_count,
		"test_music_playing": _test_music_player != null and is_instance_valid(_test_music_player) and _test_music_player.playing,
		"projectile_count": projectile_count,
		"impact_vfx_count": impact_vfx_count,
		"registered_status_target_count": _run_global_status_registry.get_registered_target_count() if _run_global_status_registry != null else 0,
		"registered_status_effect_count": _run_global_status_registry.get_registered_effect_count() if _run_global_status_registry != null else 0,
	}


func _active_child_count(parent: Node) -> int:
	if parent == null or not is_instance_valid(parent):
		return 0
	var count: int = 0
	for child: Node in parent.get_children():
		if child != null and is_instance_valid(child) and not child.is_queued_for_deletion():
			count += 1
	return count


func _clear_terminal_runtime_state(clear_reason: StringName) -> bool:
	if not clear_reason in TemporaryStatModifier.SUPPORTED_CLEAR_REASONS:
		push_error("Ch01 Demo rejected an unknown terminal cleanup reason.")
		return false
	_set_game_paused(false)
	if _rogue_status_run_draft_core != null:
		_rogue_status_run_draft_core.clear_for_terminal(clear_reason)
	_wave_in_progress = false
	_set_build_mode(false)
	_preview_probe_active = false
	if _hero_card_hud_input != null:
		_hero_card_hud_input.call("clear_preview_probe_world_position")
	if _tower_manager != null:
		_tower_manager.call("stop_combat")
	_end_hero_card_battle(clear_reason)
	_clear_active_enemy_runtime()
	if _world_combat_visuals != null and _world_combat_visuals.has_method(&"clear_runtime_effects"):
		_world_combat_visuals.call("clear_runtime_effects")
	_selected_tower = null
	return clear_debug_status_effects_for_lifecycle(clear_reason)


func _cancel_scene_owned_async_work() -> void:
	for timer: Timer in _scene_owned_timers.duplicate():
		if timer != null and is_instance_valid(timer):
			timer.stop()
			timer.queue_free()
	_scene_owned_timers.clear()
	for tween: Tween in _minimum_feedback_tweens.values():
		if tween != null and is_instance_valid(tween):
			tween.kill()
	_minimum_feedback_tweens.clear()
	for child: Node in get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player == null or not is_instance_valid(player) or player == _test_music_player:
			continue
		player.stop()
		player.queue_free()


func _clear_active_enemy_runtime() -> void:
	for record: Dictionary in _enemy_records.duplicate():
		record["active"] = false
		_unregister_enemy_record_from_hero_card(record)
		_unregister_enemy_record_from_global_status_registry(record)
		var follow: PathFollow2D = record.get("follow") as PathFollow2D
		if follow != null and is_instance_valid(follow):
			follow.queue_free()
	_enemy_records.clear()
	_enemies.clear()


func _clear_managed_towers_for_lobby_return() -> void:
	if _tower_manager == null or not _tower_manager.has_method(&"get_towers") or not _tower_manager.has_method(&"remove_tower"):
		return
	for tower: Node2D in _tower_manager.call("get_towers") as Array[Node2D]:
		if tower != null and is_instance_valid(tower):
			_tower_manager.call("remove_tower", tower)


func _clear_deployed_hero_for_lobby_return() -> void:
	if _hero_card_controller == null or not _hero_card_controller.has_method(&"get_active_hero"):
		return
	var hero: HeroCardGrayboxActor = _hero_card_controller.call("get_active_hero") as HeroCardGrayboxActor
	if hero != null and is_instance_valid(hero):
		hero.queue_free()


func get_run_global_status_registry() -> GlobalStatusRegistry:
	return _run_global_status_registry


func get_rogue_status_run_draft_snapshot() -> Dictionary:
	return _rogue_status_run_draft_core.get_runtime_snapshot() if _rogue_status_run_draft_core != null else {}


func get_base_current_armor() -> int:
	return _base_current_armor


func get_enemy_global_status_target_id(enemy: Node2D) -> StringName:
	var record: Dictionary = _find_enemy_record(enemy)
	return record.get("global_status_target_id", &"") as StringName


func _end_hero_card_battle(result: StringName) -> void:
	if _hero_card_controller != null:
		_hero_card_controller.call("end_battle", result)
	for record: Dictionary in _enemy_records:
		record["hero_card_adapter"] = null


func _apply_base_damage(amount: int) -> void:
	if not _runtime_initialized or _is_failed:
		return

	var hp_before: int = _base_hp
	var remaining_damage: int = maxi(amount, 0)
	var armor_absorbed: int = mini(_base_current_armor, remaining_damage)
	_base_current_armor -= armor_absorbed
	remaining_damage -= armor_absorbed
	_base_hp = maxi(_base_hp - remaining_damage, 0)
	_show_base_damage_feedback(amount, armor_absorbed, hp_before - _base_hp)
	_play_test_sfx(&"base_hit", 250.0, TEST_SFX_BASE_HIT_THROTTLE_S)
	_refresh_base_vital_bars()
	if _base_hp <= _base_max_hp / 2 and _base_hp > 0:
		_set_base_state(&"damaged")
	_trigger_base_hit_feedback()
	_refresh_gameplay_hud()

	var message: String = "Ch01 base damaged amount=%d hp=%d/%d" % [amount, _base_hp, _base_max_hp]
	print(message)
	if _status_label != null:
		_status_label.text = message

	if _base_hp <= 0:
		_trigger_defeat()


func _trigger_defeat() -> void:
	if _is_failed:
		return

	_is_failed = true
	_clear_terminal_runtime_state(TemporaryStatModifier.CLEAR_REASON_DEFEAT)
	_refresh_gameplay_hud()
	_set_test_music_state(&"defeat")
	_play_test_feedback(&"defeat", 220.0)
	print("Ch01 defeat triggered")
	if _status_label != null:
		_status_label.text = "Ch01 defeat: base HP reached 0"


func _trigger_victory() -> void:
	if _is_victorious or _is_failed:
		return

	_is_victorious = true
	_clear_terminal_runtime_state(TemporaryStatModifier.CLEAR_REASON_VICTORY)
	_refresh_gameplay_hud()
	_set_test_music_state(&"victory")
	_play_test_feedback(&"victory", 880.0)
	print("Ch01 victory triggered")
	if _status_label != null:
		_status_label.text = "Ch01 victory: all waves cleared"


func _maybe_run_enemy_action_probe() -> void:
	var action_name: String = _get_user_arg_value(ENEMY_ACTION_ARG_PREFIX)
	if action_name.is_empty():
		return

	_set_debug_visible(true)
	_trigger_enemy_action(StringName(action_name))
	await get_tree().process_frame


func _maybe_apply_base_state_probe() -> void:
	var state_name: String = _get_user_arg_value(BASE_STATE_ARG_PREFIX)
	if state_name.is_empty():
		return

	_set_debug_visible(true)
	_set_base_state(StringName(state_name))


func _maybe_apply_base_hp_probe() -> void:
	var hp_text: String = _get_user_arg_value(BASE_HP_ARG_PREFIX)
	if hp_text.is_empty():
		return

	_base_hp = clampi(hp_text.to_int(), 0, _base_max_hp)
	if _base_hp <= _base_max_hp / 2:
		_set_base_state(&"damaged")
	_refresh_gameplay_hud()


func _maybe_apply_preview_probe() -> void:
	var point_text: String = _get_user_arg_value(PREVIEW_AT_ARG_PREFIX)
	if point_text.is_empty():
		return

	_preview_probe_active = true
	_preview_probe_position = _parse_vector2_arg(point_text)
	_set_build_mode(true)
	_update_placement_preview()


func _maybe_start_wave_probe() -> void:
	var wave_text: String = _get_user_arg_value(START_WAVE_ARG_PREFIX)
	if wave_text.is_empty():
		return

	var target_wave_number: int = clampi(wave_text.to_int(), 1, WAVE_DEFINITIONS.size())
	while _current_wave_index + 1 < target_wave_number:
		_start_next_wave()
		return


func _maybe_apply_enemy_progress_probe() -> void:
	var ratio_text: String = _get_user_arg_value(ENEMY_PROGRESS_RATIO_ARG_PREFIX)
	if ratio_text.is_empty():
		return

	var ratio: float = clampf(ratio_text.to_float(), 0.0, 0.998)
	var enemy: Node2D = _spawn_enemy(ratio)
	_probe_enemy = enemy


func _maybe_run_hero_action_probe() -> void:
	var action_name: String = _get_user_arg_value(HERO_ACTION_ARG_PREFIX)
	if action_name.is_empty():
		return

	push_warning("Legacy hero-action probe is retained as a compatibility alias and is skipped after the neutral tower migration: %s" % action_name)
	await get_tree().process_frame


func _maybe_run_place_probe() -> void:
	var point_values: Array[String] = _get_user_arg_values(PLACE_AT_ARG_PREFIX)
	if point_values.is_empty():
		return

	_set_build_mode(true)
	for point_text: String in point_values:
		var point: Vector2 = _parse_vector2_arg(point_text)
		_try_place_antibody_node(point, true)
	await get_tree().process_frame


func _maybe_run_test_place_probe() -> void:
	var point_values: Array[String] = _get_user_arg_values(TEST_PLACE_AT_ARG_PREFIX)
	for point_text: String in point_values:
		var point: Vector2 = _parse_vector2_arg(point_text)
		if not _run_antibody_node_footprint_placement_check(point, true):
			push_error("Ch01 test tower rejected by placement validator at %s" % point)
			continue
		_place_antibody_emission_node(point, false)
		print("Ch01 validated test tower placed at %s" % Vector2i(point.round()))
	if not point_values.is_empty():
		await get_tree().process_frame


func _maybe_apply_combat_distance_probe() -> void:
	var distance_text: String = _get_user_arg_value(COMBAT_DISTANCE_ARG_PREFIX)
	if distance_text.is_empty() or _managed_towers.is_empty():
		return
	var requested_distance: float = maxf(distance_text.to_float(), 70.0)
	var tower: Node2D = _managed_towers[0]
	var range_origin: Vector2 = tower.call("get_range_origin_world_position") as Vector2
	var enemy: Node2D = _spawn_enemy()
	var record: Dictionary = _find_enemy_record(enemy)
	var follow: PathFollow2D = record.get("follow") as PathFollow2D
	var path: Path2D = _build_enemy_path()
	var offset: float = _find_curve_offset_near_distance(path.curve, range_origin, requested_distance)
	follow.progress = offset
	record["progress"] = offset
	print("Ch01 combat distance probe requested=%.2f actual=%.3f attackable=%s" % [
		requested_distance,
		range_origin.distance_to(follow.global_position),
		range_origin.distance_to(follow.global_position) <= ANTIBODY_NODE_LV1_PROFILE.attack_profile.attack_range_px,
	])


func _maybe_run_confirm_probe() -> void:
	var point_text: String = _get_user_arg_value(CONFIRM_AT_ARG_PREFIX)
	if point_text.is_empty():
		return

	if not _is_placement_preview_active():
		_set_build_mode(true)
		_confirm_neutral_tower_placement(_parse_vector2_arg(point_text))
	await get_tree().process_frame


func _run_placement_check(point: Vector2, add_marker: bool) -> bool:
	var reason: StringName = _get_neutral_tower_placement_rejection_reason(point)
	var allowed: bool = reason == TowerPlacementValidator.REASON_ALLOWED

	if add_marker:
		_add_click_marker(point, allowed)

	var message: String = "Ch01 placement check at %s allowed=%s reason=%s" % [
		Vector2i(point.round()),
		allowed,
		reason,
	]
	print(message)
	if _status_label != null:
		_status_label.text = message
	return allowed


func _add_click_marker(point: Vector2, allowed: bool) -> void:
	if _click_markers == null:
		return

	var marker: Sprite2D = Sprite2D.new()
	marker.name = "AllowedMarker" if allowed else "BlockedMarker"
	marker.texture = _make_circle_texture(
		16,
		Color(0.05, 0.95, 0.2, 0.9) if allowed else Color(1.0, 0.1, 0.1, 0.9),
		Color(0, 0, 0, 0.7)
	)
	marker.position = point
	_click_markers.add_child(marker)


func _run_placement_self_test() -> void:
	push_warning("Ch01 legacy v3 placement self-test is retained as a CLI compatibility probe and is skipped after the R4 neutral-tower migration. Use the next independent R4 validation batch for acceptance.")
	print("Ch01 placement self-test: SKIPPED (legacy v3 probe; no R4 PASS claimed)")


func _run_combat_self_test() -> void:
	push_warning("Ch01 legacy warrior combat self-test is retained as a CLI compatibility probe and is skipped after the neutral-tower migration. Use the neutral tower and upcoming Demo integration validation for acceptance.")
	print("Ch01 combat self-test: SKIPPED (legacy warrior probe; no R4 PASS claimed)")


func _find_curve_offset_near_distance(curve: Curve2D, origin: Vector2, requested_distance: float) -> float:
	var best_offset: float = 0.0
	var best_error: float = INF
	var length: float = curve.get_baked_length()
	var sample_step: float = 2.0
	var sample_count: int = ceili(length / sample_step)
	for index: int in range(sample_count + 1):
		var offset: float = minf(length, float(index) * sample_step)
		var sample: Vector2 = curve.sample_baked(offset, true)
		var error: float = absf(origin.distance_to(sample) - requested_distance)
		if error < best_error:
			best_error = error
			best_offset = offset
	return best_offset


func _load_texture(path: String) -> Texture2D:
	var texture: Texture2D = ResourceLoader.load(path, "Texture2D") as Texture2D
	if texture == null:
		push_error("Could not load texture: %s" % path)
		return null
	return texture


func _make_circle_texture(radius: int, fill_color: Color, outline_color: Color) -> Texture2D:
	var size: int = radius * 2
	var image: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))

	var center: Vector2 = Vector2(radius - 0.5, radius - 0.5)
	for y: int in size:
		for x: int in size:
			var distance: float = Vector2(x, y).distance_to(center)
			if distance <= radius - 1:
				image.set_pixel(x, y, fill_color)
			if distance > radius - 4 and distance <= radius - 1:
				image.set_pixel(x, y, outline_color)

	return ImageTexture.create_from_image(image)


func _maybe_capture_screenshot() -> void:
	var capture_path: String = _get_user_arg_value(CAPTURE_ARG_PREFIX)
	if capture_path.is_empty():
		return

	if OS.get_cmdline_user_args().has("--ch01-capture-on-result"):
		var result_wait_frames: int = 0
		while not _is_victorious and not _is_failed and result_wait_frames < 20000:
			await get_tree().process_frame
			result_wait_frames += 1
	var capture_frames: int = _get_capture_frame_count()
	for _frame_index: int in capture_frames:
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		print("SKIP Ch01 screenshot capture in headless display server")
		if OS.get_cmdline_user_args().has("--ch01-quit-after-capture"):
			get_tree().quit()
		return

	var viewport_texture: ViewportTexture = get_viewport().get_texture()
	if viewport_texture == null:
		push_error("Ch01 screenshot save failed: viewport texture is unavailable.")
		if OS.get_cmdline_user_args().has("--ch01-quit-after-capture"):
			get_tree().quit()
		return

	var image: Image = viewport_texture.get_image()
	if image == null or image.is_empty():
		push_error("Ch01 screenshot save failed: captured image is empty.")
		if OS.get_cmdline_user_args().has("--ch01-quit-after-capture"):
			get_tree().quit()
		return

	var error: Error = image.save_png(capture_path)
	if error == OK:
		print("Ch01 screenshot saved: %s" % capture_path)
	else:
		push_error("Ch01 screenshot save failed: %s error=%s" % [capture_path, error])

	if OS.get_cmdline_user_args().has("--ch01-quit-after-capture"):
		get_tree().quit()


func _get_user_arg_value(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""


func _get_user_arg_values(prefix: String) -> Array[String]:
	var values: Array[String] = []
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			values.append(argument.trim_prefix(prefix))
	return values


func _parse_vector2_arg(value: String) -> Vector2:
	var parts: PackedStringArray = value.split(",", false)
	if parts.size() != 2:
		push_warning("Invalid Vector2 argument: %s" % value)
		return CANVAS_CENTER
	return Vector2(parts[0].to_float(), parts[1].to_float())


func _get_capture_frame_count() -> int:
	var frame_text: String = _get_user_arg_value(CAPTURE_FRAMES_ARG_PREFIX)
	if frame_text.is_empty():
		return 8
	return clampi(frame_text.to_int(), 1, 600)


func _get_time_scale_probe() -> float:
	var scale_text: String = _get_user_arg_value(TIME_SCALE_ARG_PREFIX)
	if scale_text.is_empty():
		return 1.0
	return clampf(scale_text.to_float(), 0.1, 12.0)


func _on_lotus_core_tree_exiting() -> void:
	if _run_global_status_registry != null:
		_run_global_status_registry.unregister_target(CORE_STATUS_TARGET_ID)


func _exit_tree() -> void:
	request_terminal_quiescence(TemporaryStatModifier.CLEAR_REASON_SCENE_UNLOAD)
	if _run_global_status_registry != null:
		_run_global_status_registry.unregister_target(CORE_STATUS_TARGET_ID)

