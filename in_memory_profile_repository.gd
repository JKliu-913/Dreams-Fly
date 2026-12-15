class_name InMemoryProfileRepository
extends ProfileRepository

var _profile: PlayerProfile
var _fail_next_commit: bool = false


func _init(initial_profile: PlayerProfile = null) -> void:
	_profile = initial_profile.clone_profile() if initial_profile != null else PlayerProfile.new()


func read_profile() -> PlayerProfile:
	return _profile.clone_profile()


func commit_profile(expected_revision: int, candidate: PlayerProfile) -> bool:
	if _fail_next_commit:
		_fail_next_commit = false
		return false
	if candidate == null or not candidate.has_valid_shape() or _profile.profile_revision != expected_revision:
		return false
	if candidate.profile_revision != expected_revision + 1:
		return false
	_profile = candidate.clone_profile()
	return true


func fail_next_commit_for_test() -> void:
	_fail_next_commit = true

