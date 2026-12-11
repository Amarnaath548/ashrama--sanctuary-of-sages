class_name Disciple
extends Node2D

enum Meltdown { NONE, KRODHA, MOHA, SHRAMA }

signal selected(disciple: Disciple)

@export var disciple_name: String = "Atreya"
@export var archetype: String = "TAPASVI" # TAPASVI, DHANURDHARA, VAIDYA

var gunas: Vector3 = Vector3(60, 20, 20) # x=Sattva, y=Rajas, z=Tamas
var nidra: float = 85.0 # 0..100 sleep need
var stress: float = 10.0 # 0..100
var meltdown: Meltdown = Meltdown.NONE
var skill_tier: int = 1

var current_task: DiscipleBrain.TaskType = DiscipleBrain.TaskType.IDLE
var current_task_label: String = "Contemplating"
var grid_cell: Vector2i = Vector2i(15, 16)
var move_speed: float = 68.0

var _world: Node2D
var _sprite: Sprite2D
var _textures: Dictionary = {}
var _target_pos: Vector2 = Vector2.ZERO
var _target_node: Node2D = null
var _target_cell: Vector2i = Vector2i(-1, -1)
var _eval_timer: float = 0.0
var _work_timer: float = 0.0
var _bob_time: float = 0.0
var _meltdown_timer: float = 0.0

func setup(world_ref: Node2D, d_name: String, d_arch: String, start_cell: Vector2i, world_pos: Vector2) -> void:
	_world = world_ref
	disciple_name = d_name
	archetype = d_arch
	grid_cell = start_cell
	position = world_pos
	_target_pos = world_pos

	match archetype:
		"TAPASVI":
			gunas = Vector3(60, 20, 20)
			move_speed = 58.0
			_textures = {
				"idle": load("res://assets/characters/tapasvi_idle.png"),
				"walk": load("res://assets/characters/tapasvi_walk.png"),
				"work": load("res://assets/characters/tapasvi_meditate.png"),
				"ritual": load("res://assets/characters/tapasvi_ritual.png")
			}
		"DHANURDHARA":
			gunas = Vector3(35, 50, 15)
			move_speed = 76.0
			_textures = {
				"idle": load("res://assets/characters/dhanurdhara_idle.png"),
				"walk": load("res://assets/characters/dhanurdhara_walk.png"),
				"work": load("res://assets/characters/dhanurdhara_attack.png"),
				"ritual": load("res://assets/characters/dhanurdhara_kneel.png")
			}
		"VAIDYA":
			gunas = Vector3(45, 25, 30)
			move_speed = 68.0
			_textures = {
				"idle": load("res://assets/characters/vaidya_idle.png"),
				"walk": load("res://assets/characters/vaidya_walk.png"),
				"work": load("res://assets/characters/vaidya_brew.png"),
				"ritual": load("res://assets/characters/vaidya_purify.png")
			}

	_sprite = Sprite2D.new()
	_sprite.texture = _textures["idle"]
	if _sprite.texture:
		_sprite.offset = Vector2(0, -_sprite.texture.get_height() * 0.45)
	add_child(_sprite)

func _process(delta: float) -> void:
	if TimeManager.is_paused:
		return
	var dt := delta * TimeManager.speed_mult

	_update_needs_and_stress(dt)

	if meltdown != Meltdown.NONE:
		_process_meltdown(dt)
		return

	_eval_timer += dt
	if _eval_timer >= 1.0:
		_eval_timer = 0.0
		_evaluate_utility()

	_execute_task(dt)

func _update_needs_and_stress(dt: float) -> void:
	if current_task == DiscipleBrain.TaskType.SLEEP:
		nidra = minf(100.0, nidra + 4.5 * dt)
	else:
		var fatigue_mult := 1.2 if TimeManager.current_phase == TimeManager.Phase.MADHYAHNA else 1.0
		nidra = maxf(0.0, nidra - 0.55 * fatigue_mult * dt)

	var local_r := VastuGrid.get_rajas(grid_cell)
	if local_r > 2.0 and not (archetype == "TAPASVI" and local_r < 3.0):
		stress = minf(100.0, stress + 1.2 * dt)
	elif current_task == DiscipleBrain.TaskType.MEDITATE:
		stress = maxf(0.0, stress - 2.5 * dt)
	else:
		stress = maxf(0.0, stress - 0.35 * dt)

	if VastuGrid.sankalpa_active:
		stress = minf(100.0, stress + 0.4 * dt)

	if stress >= 85.0 and meltdown == Meltdown.NONE:
		_trigger_meltdown()

func _trigger_meltdown() -> void:
	_meltdown_timer = 18.0
	if gunas.y >= gunas.z:
		meltdown = Meltdown.KRODHA
		current_task_label = "KRODHA (Wrath!)"
		if _sprite: _sprite.modulate = Color(1.0, 0.55, 0.5)
	elif nidra < 20.0:
		meltdown = Meltdown.SHRAMA
		current_task_label = "SHRAMA (Burnout)"
		if _sprite: _sprite.modulate = Color(0.7, 0.7, 0.7)
	else:
		meltdown = Meltdown.MOHA
		current_task_label = "MOHA (Delusion)"
		if _sprite: _sprite.modulate = Color(0.65, 0.65, 0.95)

func _process_meltdown(dt: float) -> void:
	_meltdown_timer -= dt
	if meltdown == Meltdown.KRODHA:
		VastuGrid.add_pulse(grid_cell, 0.8 * dt, 0.0, 2)
		var asura := _find_nearest_asura()
		if asura != null:
			_move_toward(asura.position, dt)
			if position.distance_to(asura.position) < 42.0:
				_set_pose("work")
				_work_timer += dt
				if _work_timer >= 1.2:
					_work_timer = 0.0
					asura.take_lethal_damage(25.0)
	elif meltdown == Meltdown.MOHA:
		VastuGrid.add_pulse(grid_cell, 0.0, 0.7 * dt, 2)
		_set_pose("ritual")
	else:
		_set_pose("ritual")

	if _meltdown_timer <= 0.0:
		meltdown = Meltdown.NONE
		stress = 45.0
		if _sprite: _sprite.modulate = Color.WHITE

func _evaluate_utility() -> void:
	if _world == null:
		return
	var phase := TimeManager.current_phase
	var best_score := -1.0
	var best_task := DiscipleBrain.TaskType.IDLE
	var best_node: Node2D = null
	var best_cell := Vector2i(-1, -1)

	# 1. Check Asura defense
	var asura := _find_nearest_asura()
	if asura != null:
		var d_tiles := position.distance_to(asura.position) / 64.0
		var s := DiscipleBrain.score_task(DiscipleBrain.TaskType.DEFEND, phase, archetype, gunas, nidra, stress, skill_tier, d_tiles, VastuGrid.sankalpa_active)
		if s > best_score:
			best_score = s
			best_task = DiscipleBrain.TaskType.DEFEND
			best_node = asura

	# 2. Check Rakta-Dosha cleansing
	if not VastuGrid.rakta_dosha_tiles.is_empty():
		var c: Vector2i = VastuGrid.rakta_dosha_tiles.keys()[0]
		var s := DiscipleBrain.score_task(DiscipleBrain.TaskType.CLEANSE_BLOOD, phase, archetype, gunas, nidra, stress, skill_tier, 3.0, VastuGrid.sankalpa_active)
		if s > best_score:
			best_score = s
			best_task = DiscipleBrain.TaskType.CLEANSE_BLOOD
			best_cell = c
			best_node = null

	# 3. Check Buildings (Kusha Mat, Homa Pit, Parna-shala, Dhanush Range, Herbs)
	var candidate_map := {
		DiscipleBrain.TaskType.MEDITATE: _find_nearest_building(["kusha_mat", "maha_yantra"]),
		DiscipleBrain.TaskType.TEND_HOMA: _find_nearest_building(["homa_pit", "deepam_pillar"]),
		DiscipleBrain.TaskType.SLEEP: _find_nearest_building(["parna_shala"]),
		DiscipleBrain.TaskType.FORAGE_HERB: _find_nearest_building(["prana_herb"]),
		DiscipleBrain.TaskType.FORAGE_KUSHA: _find_nearest_building(["kusha_grass"]),
		DiscipleBrain.TaskType.TRAIN_BOW: _find_nearest_building(["dhanush_range"])
	}

	for t in candidate_map:
		var b: AshramaBuilding = candidate_map[t]
		if b == null:
			continue
		if t == DiscipleBrain.TaskType.TEND_HOMA and b.is_lit and b.homa_fuel > 75.0:
			continue
		var d_tiles := position.distance_to(b.position) / 64.0
		var s := DiscipleBrain.score_task(t, phase, archetype, gunas, nidra, stress, skill_tier, d_tiles, VastuGrid.sankalpa_active)
		if s > best_score:
			best_score = s
			best_task = t
			best_node = b

	if best_task != current_task:
		current_task = best_task
		_work_timer = 0.0
	_target_node = best_node
	_target_cell = best_cell
	current_task_label = _task_to_label(current_task)

func _execute_task(dt: float) -> void:
	if current_task == DiscipleBrain.TaskType.IDLE:
		_set_pose("idle")
		return

	var dest := _target_pos
	if _target_node != null and is_instance_valid(_target_node):
		dest = _target_node.position
	elif _target_cell != Vector2i(-1, -1) and _world.has_method("cell_to_world"):
		dest = _world.cell_to_world(_target_cell)
	else:
		_set_pose("idle")
		return

	var range_px := 115.0 if (current_task == DiscipleBrain.TaskType.DEFEND and archetype == "DHANURDHARA") else 26.0
	if position.distance_to(dest) > range_px:
		_move_toward(dest, dt)
		return

	# Perform task at destination
	_bob_time = 0.0
	if _sprite:
		_sprite.position.y = 0.0

	match current_task:
		DiscipleBrain.TaskType.MEDITATE:
			_set_pose("work" if archetype == "TAPASVI" else "ritual")
			var tapas_gain := (0.55 if archetype == "TAPASVI" else 0.35) * dt
			if TimeManager.current_phase == TimeManager.Phase.BRAHMA_MUHURTA:
				tapas_gain *= 1.5
			VastuGrid.add_resource("tapas_pool", tapas_gain)
		DiscipleBrain.TaskType.TEND_HOMA:
			_set_pose("ritual")
			_work_timer += dt
			if _work_timer >= 2.0 and _target_node is AshramaBuilding:
				_work_timer = 0.0
				var b := _target_node as AshramaBuilding
				if not b.is_lit:
					b.relight()
				else:
					b.homa_fuel = 100.0
		DiscipleBrain.TaskType.SLEEP:
			_set_pose("ritual")
		DiscipleBrain.TaskType.FORAGE_HERB:
			_set_pose("work")
			_work_timer += dt
			if _work_timer >= 3.0:
				_work_timer = 0.0
				var amt := 2 if TimeManager.current_phase == TimeManager.Phase.BRAHMA_MUHURTA else 1
				VastuGrid.add_resource("prana_herbs", amt)
		DiscipleBrain.TaskType.FORAGE_KUSHA:
			_set_pose("work")
			_work_timer += dt
			if _work_timer >= 2.5:
				_work_timer = 0.0
				VastuGrid.add_resource("kusha_grass", 2)
		DiscipleBrain.TaskType.TRAIN_BOW:
			_set_pose("work")
			VastuGrid.add_pulse(grid_cell, 0.35 * dt, 0.0, 2)
		DiscipleBrain.TaskType.DEFEND:
			_set_pose("work" if archetype == "DHANURDHARA" else "ritual")
			_work_timer += dt
			var cd := 1.1 if archetype == "DHANURDHARA" else 1.6
			if _work_timer >= cd and _target_node is AsuraScout:
				_work_timer = 0.0
				var dmg := 16.0 if archetype == "DHANURDHARA" else 10.0
				(_target_node as AsuraScout).take_pacify_damage(dmg)
				AudioManager.play_chime(440.0, 0.15)
		DiscipleBrain.TaskType.CLEANSE_BLOOD:
			_set_pose("ritual")
			_work_timer += dt
			if _work_timer >= 3.0 and _target_cell != Vector2i(-1, -1):
				_work_timer = 0.0
				VastuGrid.cleanse_rakta_dosha(_target_cell)

func _move_toward(dest: Vector2, dt: float) -> void:
	_set_pose("walk")
	var dir := (dest - position).normalized()
	position += dir * move_speed * dt
	_bob_time += dt * 10.0
	if _sprite:
		_sprite.flip_h = dir.x < 0.0
		_sprite.position.y = -absf(sin(_bob_time)) * 4.0
	if _world and _world.has_method("world_to_cell"):
		grid_cell = _world.world_to_cell(position)

func _set_pose(pose: String) -> void:
	if _sprite and _textures.has(pose) and _sprite.texture != _textures[pose]:
		_sprite.texture = _textures[pose]
		if _sprite.texture:
			_sprite.offset = Vector2(0, -_sprite.texture.get_height() * 0.45)

func _find_nearest_building(kinds: Array[String]) -> AshramaBuilding:
	if _world == null or not _world.has_method("get_buildings"):
		return null
	var best: AshramaBuilding = null
	var best_d := 999999.0
	for b in _world.get_buildings():
		if not is_instance_valid(b):
			continue
		if b.kind in kinds:
			var d := position.distance_to(b.position)
			if d < best_d:
				best_d = d
				best = b
	return best

func _find_nearest_asura() -> AsuraScout:
	if _world == null or not _world.has_method("get_asuras"):
		return null
	var best: AsuraScout = null
	var best_d := 999999.0
	for a in _world.get_asuras():
		if not is_instance_valid(a) or a.state == AsuraScout.State.PACIFIED:
			continue
		var d := position.distance_to(a.position)
		if d < best_d:
			best_d = d
			best = a
	return best

func is_meditating() -> bool:
	return current_task == DiscipleBrain.TaskType.MEDITATE and meltdown == Meltdown.NONE

func get_tapas_output() -> float:
	if not is_meditating():
		return 0.0
	return 0.5 if archetype == "TAPASVI" else 0.35

func _task_to_label(t: DiscipleBrain.TaskType) -> String:
	match t:
		DiscipleBrain.TaskType.MEDITATE: return "Tapas Meditation"
		DiscipleBrain.TaskType.TEND_HOMA: return "Tending Homa"
		DiscipleBrain.TaskType.FORAGE_HERB: return "Foraging Herbs"
		DiscipleBrain.TaskType.FORAGE_KUSHA: return "Gathering Kusha"
		DiscipleBrain.TaskType.SLEEP: return "Resting (Nidra)"
		DiscipleBrain.TaskType.DEFEND: return "Pacifying Asura"
		DiscipleBrain.TaskType.CLEANSE_BLOOD: return "Purifying Rakta-Dosha"
		DiscipleBrain.TaskType.TRAIN_BOW: return "Dhanurveda Drill"
		_: return "Contemplating"
