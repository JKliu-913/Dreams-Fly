extends RefCounted


class DiagnosisContext extends RefCounted:
	var case_id: String = ""
	var results_path: String = ""
	var trace_path: String = ""
	var lifecycle_path: String = ""
	var results: Array[Dictionary] = []
	var trace: Array[Dictionary] = []


static func create_context(case_id: String, arguments: Dictionary) -> DiagnosisContext:
	var context: DiagnosisContext = DiagnosisContext.new()
	context.case_id = case_id
	context.results_path = str(arguments.get("results_path", ""))
	context.trace_path = str(arguments.get("trace_path", ""))
	context.lifecycle_path = str(arguments.get("lifecycle_path", ""))
	return context


static func record_result(
	context: DiagnosisContext,
	result_id: StringName,
	passed: bool,
	actual: Dictionary,
) -> void:
	context.results.append({
		"id": str(result_id),
		"passed": passed,
		"actual": actual.duplicate(true),
	})


static func record_trace(
	context: DiagnosisContext,
	phase: StringName,
	event_name: StringName,
	actual: Dictionary,
) -> void:
	context.trace.append({
		"sequence": context.trace.size(),
		"phase": str(phase),
		"event": str(event_name),
		"process_frame": Engine.get_process_frames(),
		"actual": actual.duplicate(true),
	})


static func all_results_passed(results: Array[Dictionary]) -> bool:
	for result: Dictionary in results:
		if not bool(result.get("passed", false)):
			return false
	return true


static func make_results_payload(
	context: DiagnosisContext,
	tuple_identity: Dictionary,
	lifecycle: Dictionary,
) -> Dictionary:
	return {
		"task_id": "CH01-HERO-SAFE-OVERLAY-LEAK-SOURCE-DIAGNOSIS-01",
		"diagnosis_kind": "objectdb_leak_source_reduced_lifecycle",
		"case_id": context.case_id,
		"process_id": OS.get_process_id(),
		"result_entries": context.results.duplicate(true),
		"assertion_count": context.results.size(),
		"overall_passed": all_results_passed(context.results),
		"tuple_identity": tuple_identity.duplicate(true),
		"lifecycle": lifecycle.duplicate(true),
		"scope": {
			"product_development_round": 0,
			"full_six_case_gui_matrix_round": 0,
			"input_injection_count": 0,
			"screenshot_count": 0,
		},
	}


static func make_trace_payload(context: DiagnosisContext) -> Dictionary:
	return {
		"task_id": "CH01-HERO-SAFE-OVERLAY-LEAK-SOURCE-DIAGNOSIS-01",
		"diagnosis_kind": "objectdb_leak_source_reduced_lifecycle_trace",
		"case_id": context.case_id,
		"process_id": OS.get_process_id(),
		"events": context.trace.duplicate(true),
		"event_count": context.trace.size(),
	}

