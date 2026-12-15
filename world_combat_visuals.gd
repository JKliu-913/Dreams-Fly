class_name WorldCombatVisuals
extends Node2D

## Shared absolute world-space draw contract for combat visuals.
## HUD remains in CanvasLayer and is intentionally outside this hierarchy.

const GROUND_COMBAT_VFX_Z_INDEX: int = 44
const ACTORS_Z_INDEX: int = 45
const UNIT_STATUS_Z_INDEX: int = 46
const PLACEMENT_PREVIEW_Z_INDEX: int = 46
const PROJECTILES_Z_INDEX: int = 47
const IMPACT_VFX_Z_INDEX: int = 48
const ENTRANCE_BASE_Z_INDEX: int = 50
const CORE_STATUS_Z_INDEX: int = 51
const FOREGROUND_Z_INDEX: int = 60
const DEBUG_Z_INDEX: int = 70

@onready var _projectiles: Node2D = %Projectiles
@onready var _impact_vfx: Node2D = %ImpactVFX


func _ready() -> void:
	z_as_relative = false
	z_index = 0
	_configure_absolute_layer(_projectiles, PROJECTILES_Z_INDEX)
	_configure_absolute_layer(_impact_vfx, IMPACT_VFX_Z_INDEX)


func get_projectiles_root() -> Node2D:
	return _projectiles


func get_impact_vfx_root() -> Node2D:
	return _impact_vfx


func clear_runtime_effects() -> void:
	_clear_layer_children(_projectiles)
	_clear_layer_children(_impact_vfx)


func has_valid_contract() -> bool:
	return (
		_projectiles != null
		and _impact_vfx != null
		and not _projectiles.z_as_relative
		and not _impact_vfx.z_as_relative
		and _projectiles.z_index == PROJECTILES_Z_INDEX
		and _impact_vfx.z_index == IMPACT_VFX_Z_INDEX
	)


func _configure_absolute_layer(layer: Node2D, layer_z_index: int) -> void:
	if layer == null:
		return
	layer.z_as_relative = false
	layer.z_index = layer_z_index


func _clear_layer_children(layer: Node2D) -> void:
	if layer == null or not is_instance_valid(layer):
		return
	for child: Node in layer.get_children():
		child.queue_free()

