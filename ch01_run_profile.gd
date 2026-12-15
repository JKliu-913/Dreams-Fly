class_name Ch01RunProfile
extends Resource

## Ch01 Demo opening-state data only. This Resource does not own wave,
## unit, visual, placement, or cross-chapter economy data.

@export_enum("test_value", "balance_candidate", "balanced_baseline") var numeric_status: String = "test_value"
@export_range(0, 100000, 1) var initial_energy: int = 100
@export var core_profile: CoreProfile
@export var level_id: StringName = &"ch01"
@export_range(1, 999, 1) var level_sequence_index: int = 1
@export var core_appearance_profile: CoreAppearanceProfile
@export_range(1, 999, 1) var rogue_status_willpower_threshold: int = 3
@export_range(1, 99, 1) var rogue_status_maximum_draft_count: int = 2
@export_range(0.0, 60.0, 0.1) var rogue_status_minimum_draft_gap_s: float = 1.0
@export_range(0, 1, 1) var rogue_status_reroll_count: int = 1
@export var rogue_status_draft_seed: int = 4401


func is_valid() -> bool:
	return numeric_status == "test_value" \
		and initial_energy >= 0 \
		and core_profile != null \
		and core_profile.is_valid() \
		and not level_id.is_empty() \
		and level_sequence_index >= 1 \
		and core_appearance_profile != null \
		and core_appearance_profile.is_valid() \
		and rogue_status_willpower_threshold > 0 \
		and rogue_status_maximum_draft_count > 0 \
		and rogue_status_minimum_draft_gap_s >= 0.0 \
		and rogue_status_reroll_count == 1 \
		and not resolve_core_appearance_reference().is_empty()


func resolve_core_appearance_reference() -> StringName:
	return core_appearance_profile.resolve_for_level_sequence(level_sequence_index) if core_appearance_profile != null else &""

