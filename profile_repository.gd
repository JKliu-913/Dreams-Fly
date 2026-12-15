class_name ProfileRepository
extends RefCounted


func read_profile() -> PlayerProfile:
	return null


func commit_profile(_expected_revision: int, _candidate: PlayerProfile) -> bool:
	return false

