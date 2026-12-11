extends SceneTree

func _init() -> void:
	# 1. Brahma Muhurta favors Meditation over Bow Training for Tapasvi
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

	# 2. Sankalpa boosts Defend over Foraging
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

	# 3. Critical Nidra need boosts Sleep above normal chores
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
	assert(sleep_score > work_score, "Critical Nidra need must beat daytime foraging")

	print("TEST_UTILITY_AI: ALL PASSED")
	quit(0)
