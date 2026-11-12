extends RefCounted

## Plain data for one case. No rules and no generation: F3 only pins the typed
## container so the app and the tests can pass it around.

const CaseTypesScript = preload("res://src/core/case_types.gd")

var case_id: int = 0
var case_seed: int = 0
var city_id: StringName = &""
var suspect_index: int = 0
var suspect_attributes: PackedInt32Array = PackedInt32Array()
var warrant_fields: PackedInt32Array = PackedInt32Array()
var status: CaseTypesScript.CaseStatus = CaseTypesScript.CaseStatus.UNSOLVED


func _init(p_case_id: int = 0, p_case_seed: int = 0, p_city_id: StringName = &"") -> void:
	case_id = p_case_id
	case_seed = p_case_seed
	city_id = p_city_id
	suspect_attributes.resize(CaseTypesScript.ATTRIBUTE_COUNT)
	warrant_fields.resize(CaseTypesScript.WARRANT_FIELD_COUNT)


func is_structurally_valid() -> bool:
	return (
		suspect_attributes.size() == CaseTypesScript.ATTRIBUTE_COUNT
		and warrant_fields.size() == CaseTypesScript.WARRANT_FIELD_COUNT
		and suspect_index >= 0
		and suspect_index < CaseTypesScript.SUSPECT_COUNT
	)
