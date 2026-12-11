extends Node

var _failures := 0

func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		_failures += 1

func _ready() -> void:
	_run_vastu_tests()
	_run_utility_ai_tests()
	if _failures > 0:
		print("TESTS FAILED: ", _failures)
		get_tree().quit(1)
		return
	print("ALL HEADLESS TESTS PASSED")
	get_tree().quit(0)

func _run_vastu_tests() -> void:
	VastuGrid.reset_grid()
	var initial_shanti: float = VastuGrid.shanti_global
	VastuGrid.add_rakta_dosha(Vector2i(10, 10))
	assert(VastuGrid.rakta_dosha_tiles.size() == 1, "Rakta-Dosha tile should be registered")
	for _i in 10:
		VastuGrid.step_simulation(0.5)
	assert(VastuGrid.shanti_global < initial_shanti, "Shanti should drop when Rakta-Dosha is active")

	VastuGrid.cleanse_rakta_dosha(Vector2i(10, 10))
	assert(VastuGrid.rakta_dosha_tiles.is_empty(), "Rakta-Dosha tile should be cleansed")

	VastuGrid.shanti_global = 100.0
	VastuGrid.step_simulation(0.5)
	var max_rad: float = VastuGrid.kavacha_radius_tiles
	VastuGrid.shanti_global = 0.0
	VastuGrid.step_simulation(0.5)
	var min_rad: float = VastuGrid.kavacha_radius_tiles
	assert(max_rad > min_rad, "Kavacha radius must shrink when Shanti drops")
	assert(VastuGrid.shanti_global >= 0.0 and VastuGrid.shanti_global <= 100.0, "Shanti must remain clamped")

	assert(VastuGrid.get_vastu_zone(Vector2i(16, 16)) == "BRAHMASTHANA")
	assert(VastuGrid.get_vastu_zone(Vector2i(20, 12)) == "ISHANYA")
	assert(VastuGrid.get_vastu_zone(Vector2i(20, 20)) == "AGNEYA")
	assert(VastuGrid.get_vastu_zone(Vector2i(12, 20)) == "NAIRUTYA")
	print("TEST_VASTU_MATH: PASSED")

func _run_utility_ai_tests() -> void:
	var med_score := DiscipleBrain.score_task(
		DiscipleBrain.TaskType.MEDITATE,
		TimeManager.Phase.BRAHMA_MUHURTA,
		"TAPASVI", Vector3(60, 20, 20), 90.0, 10.0, 1, 2.0, false
	)
	var bow_score := DiscipleBrain.score_task(
		DiscipleBrain.TaskType.TRAIN_BOW,
		TimeManager.Phase.BRAHMA_MUHURTA,
		"TAPASVI", Vector3(60, 20, 20), 90.0, 10.0, 1, 2.0, false
	)
	assert(med_score > bow_score, "Tapasvi should prioritize Meditation during Brahma Muhurta")

	var def_score := DiscipleBrain.score_task(
		DiscipleBrain.TaskType.DEFEND,
		TimeManager.Phase.MADHYAHNA,
		"DHANURDHARA", Vector3(35, 50, 15), 80.0, 20.0, 1, 4.0, true
	)
	var forage_score := DiscipleBrain.score_task(
		DiscipleBrain.TaskType.FORAGE_HERB,
		TimeManager.Phase.MADHYAHNA,
		"DHANURDHARA", Vector3(35, 50, 15), 80.0, 20.0, 1, 4.0, true
	)
	assert(def_score > forage_score, "Sankalpa should override into Defend")

	var sleep_score := DiscipleBrain.score_task(
		DiscipleBrain.TaskType.SLEEP,
		TimeManager.Phase.MADHYAHNA,
		"VAIDYA", Vector3(45, 25, 30), 5.0, 10.0, 1, 2.0, false
	)
	var work_score := DiscipleBrain.score_task(
		DiscipleBrain.TaskType.FORAGE_HERB,
		TimeManager.Phase.MADHYAHNA,
		"VAIDYA", Vector3(45, 25, 30), 5.0, 10.0, 1, 2.0, false
	)
	_check(sleep_score > work_score, "Critical Nidra need must beat daytime foraging (sleep=%f vs work=%f)" % [sleep_score, work_score])
	print("TEST_UTILITY_AI: PASSED")
