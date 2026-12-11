class_name DiscipleBrain
extends RefCounted

enum TaskType {
	IDLE,
	MEDITATE,
	TEND_HOMA,
	FORAGE_HERB,
	FORAGE_KUSHA,
	SLEEP,
	DEFEND,
	CLEANSE_BLOOD,
	TRAIN_BOW
}

static func get_schedule_weight(task: TaskType, phase: TimeManager.Phase) -> float:
	match phase:
		TimeManager.Phase.BRAHMA_MUHURTA:
			match task:
				TaskType.MEDITATE: return 2.0
				TaskType.TEND_HOMA: return 1.6
				TaskType.FORAGE_HERB: return 1.4 # Dawn dew bonus
				TaskType.SLEEP: return 0.3
				_: return 0.8
		TimeManager.Phase.MADHYAHNA:
			match task:
				TaskType.FORAGE_HERB, TaskType.FORAGE_KUSHA: return 1.5
				TaskType.TRAIN_BOW: return 1.4
				TaskType.MEDITATE: return 0.6
				TaskType.SLEEP: return 0.25
				_: return 1.0
		TimeManager.Phase.SANDHYA:
			match task:
				TaskType.TEND_HOMA: return 1.9
				TaskType.DEFEND: return 1.6
				TaskType.MEDITATE: return 1.2
				_: return 0.9
		TimeManager.Phase.RATRI:
			match task:
				TaskType.SLEEP: return 1.9
				TaskType.DEFEND: return 1.5
				TaskType.TEND_HOMA: return 1.1
				_: return 0.4
	return 1.0

static func score_task(
	task: TaskType,
	phase: TimeManager.Phase,
	archetype: String,
	gunas: Vector3, # x=Sattva, y=Rajas, z=Tamas (0..100)
	nidra_need: float, # 0..100 (100 = rested)
	stress: float, # 0..100
	skill_tier: int,
	tiles_away: float,
	sankalpa_active: bool,
	jitter: float = 1.0
) -> float:
	var w_sched := get_schedule_weight(task, phase)

	# Need urgency (quadratic curve for sleep or stress relief)
	var w_need := 1.0
	if task == TaskType.SLEEP:
		var deficit := clampf(1.0 - (nidra_need / 100.0), 0.0, 1.0)
		w_need = 1.0 + 12.0 * deficit * deficit
	elif task == TaskType.MEDITATE and stress > 40.0:
		var s_ratio := clampf(stress / 100.0, 0.0, 1.0)
		w_need = 1.0 + 1.8 * s_ratio * s_ratio

	# Guna & Archetype affinity
	var w_guna := 1.0
	var s_norm := gunas.x / 100.0
	var r_norm := gunas.y / 100.0
	var t_norm := gunas.z / 100.0

	match task:
		TaskType.MEDITATE, TaskType.TEND_HOMA:
			w_guna = 0.8 + 0.8 * s_norm
			if archetype == "TAPASVI": w_guna *= 1.35
		TaskType.DEFEND, TaskType.TRAIN_BOW:
			w_guna = 0.75 + 0.9 * r_norm
			if archetype == "DHANURDHARA": w_guna *= 1.4
		TaskType.FORAGE_HERB, TaskType.CLEANSE_BLOOD:
			w_guna = 0.85 + 0.5 * s_norm
			if archetype == "VAIDYA": w_guna *= 1.4
		TaskType.SLEEP:
			w_guna = 0.85 + 0.6 * t_norm

	var w_skill := 1.0 + 0.15 * float(skill_tier)
	var d_dist := 1.0 / (1.0 + 0.08 * maxf(0.0, tiles_away))

	var raw := w_sched * w_need * w_guna * w_skill * d_dist * jitter * 0.35
	if sankalpa_active and task == TaskType.DEFEND:
		raw *= 3.5
	return clampf(raw, 0.0, 1.0)
