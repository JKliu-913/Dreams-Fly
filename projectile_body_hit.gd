class_name ProjectileBodyHit
extends RefCounted

const EPSILON: float = 0.00001


static func target_has_valid_contract(target: Node2D) -> bool:
	if target == null or not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	if not target.has_method("get_projectile_body_hit_shape") or not target.has_method("get_projectile_body_hit_space_node"):
		return false
	var space_node: Node2D = target.call("get_projectile_body_hit_space_node") as Node2D
	var shape: Dictionary = target.call("get_projectile_body_hit_shape") as Dictionary
	return space_node != null and is_instance_valid(space_node) and _shape_is_valid(shape)


static func get_target_visual_origin_world(target: Node2D) -> Vector2:
	if not target_has_valid_contract(target):
		return Vector2.INF
	var space_node: Node2D = target.call("get_projectile_body_hit_space_node") as Node2D
	return space_node.to_global(Vector2.ZERO)


static func get_target_aim_world(target: Node2D) -> Vector2:
	if not target_has_valid_contract(target):
		return Vector2.INF
	var shape: Dictionary = target.call("get_projectile_body_hit_shape") as Dictionary
	var space_node: Node2D = target.call("get_projectile_body_hit_space_node") as Node2D
	return space_node.to_global(_shape_center(shape))


static func get_target_world_shape(target: Node2D) -> Dictionary:
	if not target_has_valid_contract(target):
		return {}
	var shape: Dictionary = target.call("get_projectile_body_hit_shape") as Dictionary
	var space_node: Node2D = target.call("get_projectile_body_hit_space_node") as Node2D
	var result: Dictionary = {
		"type": StringName(shape.get("type", &"")),
		"coordinate_space": &"world_px",
	}
	match StringName(shape.get("type", &"")):
		ProjectileBodyHitProfile.SHAPE_CIRCLE:
			result["center_world"] = space_node.to_global(shape.get("center_px", Vector2.ZERO) as Vector2)
			result["radius_world"] = _world_radius(space_node, float(shape.get("radius_px", 0.0)))
		ProjectileBodyHitProfile.SHAPE_CAPSULE:
			result["segment_start_world"] = space_node.to_global(shape.get("segment_start_px", Vector2.ZERO) as Vector2)
			result["segment_end_world"] = space_node.to_global(shape.get("segment_end_px", Vector2.ZERO) as Vector2)
			result["radius_world"] = _world_radius(space_node, float(shape.get("radius_px", 0.0)))
		ProjectileBodyHitProfile.SHAPE_RECT:
			var center: Vector2 = shape.get("center_px", Vector2.ZERO) as Vector2
			var half_extents: Vector2 = shape.get("half_extents_px", Vector2.ZERO) as Vector2
			result["center_world"] = space_node.to_global(center)
			result["half_extents_world"] = Vector2(
				space_node.to_global(center + Vector2(half_extents.x, 0.0)).distance_to(space_node.to_global(center)),
				space_node.to_global(center + Vector2(0.0, half_extents.y)).distance_to(space_node.to_global(center))
			)
	return result


static func first_contact_world(
	from_world: Vector2,
	to_world: Vector2,
	target: Node2D,
	previous_target_origin_world: Vector2 = Vector2.INF
) -> Dictionary:
	if not target_has_valid_contract(target):
		return {}
	var space_node: Node2D = target.call("get_projectile_body_hit_space_node") as Node2D
	var shape: Dictionary = target.call("get_projectile_body_hit_shape") as Dictionary
	var current_origin_world: Vector2 = space_node.to_global(Vector2.ZERO)
	var adjusted_from_world: Vector2 = from_world
	if previous_target_origin_world.is_finite():
		adjusted_from_world += current_origin_world - previous_target_origin_world
	var from_local: Vector2 = space_node.to_local(adjusted_from_world)
	var to_local: Vector2 = space_node.to_local(to_world)
	var fraction: float = _first_contact_fraction(from_local, to_local, shape)
	if fraction < 0.0:
		return {}
	return {
		"fraction": fraction,
		"position_world": from_world.lerp(to_world, fraction),
		"target_origin_world": current_origin_world,
		"shape": shape,
	}


static func _first_contact_fraction(from_local: Vector2, to_local: Vector2, shape: Dictionary) -> float:
	match StringName(shape.get("type", &"")):
		ProjectileBodyHitProfile.SHAPE_CIRCLE:
			return _segment_circle_entry(
				from_local,
				to_local,
				shape.get("center_px", Vector2.ZERO) as Vector2,
				float(shape.get("radius_px", 0.0))
			)
		ProjectileBodyHitProfile.SHAPE_CAPSULE:
			return _segment_capsule_entry(
				from_local,
				to_local,
				shape.get("segment_start_px", Vector2.ZERO) as Vector2,
				shape.get("segment_end_px", Vector2.ZERO) as Vector2,
				float(shape.get("radius_px", 0.0))
			)
		ProjectileBodyHitProfile.SHAPE_RECT:
			return _segment_rect_entry(
				from_local,
				to_local,
				shape.get("center_px", Vector2.ZERO) as Vector2,
				shape.get("half_extents_px", Vector2.ZERO) as Vector2
			)
	return -1.0


static func _segment_circle_entry(from: Vector2, to: Vector2, center: Vector2, radius: float) -> float:
	var relative: Vector2 = from - center
	if relative.length_squared() <= radius * radius + EPSILON:
		return 0.0
	var delta: Vector2 = to - from
	var a: float = delta.length_squared()
	if a <= EPSILON:
		return -1.0
	var b: float = 2.0 * relative.dot(delta)
	var c: float = relative.length_squared() - radius * radius
	var discriminant: float = b * b - 4.0 * a * c
	if discriminant < 0.0:
		return -1.0
	var root: float = sqrt(maxf(discriminant, 0.0))
	var first: float = (-b - root) / (2.0 * a)
	if first >= -EPSILON and first <= 1.0 + EPSILON:
		return clampf(first, 0.0, 1.0)
	return -1.0


static func _segment_capsule_entry(from: Vector2, to: Vector2, start: Vector2, end: Vector2, radius: float) -> float:
	if _distance_squared_to_segment(from, start, end) <= radius * radius + EPSILON:
		return 0.0
	var candidates: Array[float] = []
	var start_circle: float = _segment_circle_entry(from, to, start, radius)
	if start_circle >= 0.0:
		candidates.append(start_circle)
	var end_circle: float = _segment_circle_entry(from, to, end, radius)
	if end_circle >= 0.0:
		candidates.append(end_circle)
	var axis: Vector2 = end - start
	var axis_length: float = axis.length()
	if axis_length > EPSILON:
		var tangent: Vector2 = axis / axis_length
		var normal: Vector2 = Vector2(-tangent.y, tangent.x)
		var local_from: Vector2 = from - start
		var local_delta: Vector2 = to - from
		var normal_start: float = local_from.dot(normal)
		var normal_delta: float = local_delta.dot(normal)
		if absf(normal_delta) > EPSILON:
			for side: float in [-radius, radius]:
				var fraction: float = (side - normal_start) / normal_delta
				if fraction < -EPSILON or fraction > 1.0 + EPSILON:
					continue
				var axial: float = (local_from + local_delta * fraction).dot(tangent)
				if axial >= -EPSILON and axial <= axis_length + EPSILON:
					candidates.append(clampf(fraction, 0.0, 1.0))
	if candidates.is_empty():
		return -1.0
	var earliest: float = candidates[0]
	for candidate: float in candidates:
		earliest = minf(earliest, candidate)
	return earliest


static func _segment_rect_entry(from: Vector2, to: Vector2, center: Vector2, half_extents: Vector2) -> float:
	var minimum: Vector2 = center - half_extents
	var maximum: Vector2 = center + half_extents
	if Rect2(minimum, half_extents * 2.0).has_point(from):
		return 0.0
	var delta: Vector2 = to - from
	var entry: float = 0.0
	var exit: float = 1.0
	for axis: int in 2:
		var origin: float = from[axis]
		var movement: float = delta[axis]
		if absf(movement) <= EPSILON:
			if origin < minimum[axis] or origin > maximum[axis]:
				return -1.0
			continue
		var first: float = (minimum[axis] - origin) / movement
		var second: float = (maximum[axis] - origin) / movement
		if first > second:
			var swap: float = first
			first = second
			second = swap
		entry = maxf(entry, first)
		exit = minf(exit, second)
		if entry > exit:
			return -1.0
	return entry if entry >= -EPSILON and entry <= 1.0 + EPSILON else -1.0


static func _distance_squared_to_segment(point: Vector2, start: Vector2, end: Vector2) -> float:
	var segment: Vector2 = end - start
	var length_squared: float = segment.length_squared()
	if length_squared <= EPSILON:
		return point.distance_squared_to(start)
	var fraction: float = clampf((point - start).dot(segment) / length_squared, 0.0, 1.0)
	return point.distance_squared_to(start + segment * fraction)


static func _shape_center(shape: Dictionary) -> Vector2:
	match StringName(shape.get("type", &"")):
		ProjectileBodyHitProfile.SHAPE_CIRCLE, ProjectileBodyHitProfile.SHAPE_RECT:
			return shape.get("center_px", Vector2.ZERO) as Vector2
		ProjectileBodyHitProfile.SHAPE_CAPSULE:
			return ((shape.get("segment_start_px", Vector2.ZERO) as Vector2) + (shape.get("segment_end_px", Vector2.ZERO) as Vector2)) * 0.5
	return Vector2.ZERO


static func _shape_is_valid(shape: Dictionary) -> bool:
	if StringName(shape.get("coordinate_space", &"")) != ProjectileBodyHitProfile.COORDINATE_SPACE_ANIMATED_SPRITE_LOCAL_PX:
		return false
	match StringName(shape.get("type", &"")):
		ProjectileBodyHitProfile.SHAPE_CIRCLE:
			return float(shape.get("radius_px", 0.0)) > 0.0
		ProjectileBodyHitProfile.SHAPE_CAPSULE:
			return float(shape.get("radius_px", 0.0)) > 0.0 \
				and (shape.get("segment_start_px", Vector2.ZERO) as Vector2).distance_to(shape.get("segment_end_px", Vector2.ZERO) as Vector2) > EPSILON
		ProjectileBodyHitProfile.SHAPE_RECT:
			var half_extents: Vector2 = shape.get("half_extents_px", Vector2.ZERO) as Vector2
			return half_extents.x > 0.0 and half_extents.y > 0.0
	return false


static func _world_radius(space_node: Node2D, radius_px: float) -> float:
	var origin: Vector2 = space_node.to_global(Vector2.ZERO)
	var x_radius: float = origin.distance_to(space_node.to_global(Vector2(radius_px, 0.0)))
	var y_radius: float = origin.distance_to(space_node.to_global(Vector2(0.0, radius_px)))
	return minf(x_radius, y_radius)

