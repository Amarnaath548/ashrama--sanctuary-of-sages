class_name AsuraScout
extends Node2D

enum State { PROWL, EXTINGUISH, PACIFIED }

signal pacified_cleanly(asura: AsuraScout)
signal killed_with_bloodshed(cell: Vector2i)

var state: State = State.PROWL
var grid_cell: Vector2i = Vector2i.ZERO
var pacify_hp: float = 40.0
var physical_hp: float = 50.0
var move_speed: float = 52.0
var target_building: AshramaBuilding = null

var _world: Node2D
var _sprite: Sprite2D
var _textures: Dictionary = {}
var _action_timer: float = 0.0
var _pacify_fade: float = 2.5

func setup(world_ref: Node2D, start_cell: Vector2i, world_pos: Vector2) -> void:
	_world = world_ref
	grid_cell = start_cell
	position = world_pos

	_textures = {
		"idle": load("res://assets/characters/asura_idle.png"),
		"walk": load("res://assets/characters/asura_walk.png"),
		"extinguish": load("res://assets/characters/asura_extinguish.png"),
		"pacified": load("res://assets/characters/asura_pacified.png")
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

	if state == State.PACIFIED:
		_pacify_fade -= dt
		if _sprite:
			_sprite.modulate.a = clampf(_pacify_fade / 2.5, 0.0, 1.0)
		if _pacify_fade <= 0.0:
			queue_free()
		return

	if target_building == null or not is_instance_valid(target_building) or not target_building.is_lit:
		target_building = _find_nearest_target()

	if target_building == null:
		return

	var dist := position.distance_to(target_building.position)
	if dist > 28.0:
		state = State.PROWL
		_set_pose("walk")
		var dir := (target_building.position - position).normalized()
		position += dir * move_speed * dt
		if _sprite:
			_sprite.flip_h = dir.x < 0.0
		if _world and _world.has_method("world_to_cell"):
			grid_cell = _world.world_to_cell(position)
	else:
		state = State.EXTINGUISH
		_set_pose("extinguish")
		_action_timer += dt
		if _action_timer >= 2.2:
			_action_timer = 0.0
			target_building.extinguish()
			AudioManager.play_chime(180.0, 0.25)
			target_building = null

func take_pacify_damage(amount: float) -> void:
	if state == State.PACIFIED:
		return
	pacify_hp -= amount
	VastuGrid.add_pulse(grid_cell, 0.4, 0.0, 1)
	if pacify_hp <= 0.0:
		state = State.PACIFIED
		_set_pose("pacified")
		AudioManager.play_chime(660.0, 0.35)
		pacified_cleanly.emit(self)

func take_lethal_damage(amount: float) -> void:
	if state == State.PACIFIED:
		return
	physical_hp -= amount
	if physical_hp <= 0.0:
		VastuGrid.add_rakta_dosha(grid_cell)
		killed_with_bloodshed.emit(grid_cell)
		queue_free()

func _find_nearest_target() -> AshramaBuilding:
	if _world == null or not _world.has_method("get_buildings"):
		return null
	var best: AshramaBuilding = null
	var best_d := 999999.0
	for b in _world.get_buildings():
		if not is_instance_valid(b):
			continue
		if b.kind in ["deepam_pillar", "homa_pit"] and b.is_lit:
			var d := position.distance_to(b.position)
			if d < best_d:
				best_d = d
				best = b
	return best

func _set_pose(pose: String) -> void:
	if _sprite and _textures.has(pose) and _sprite.texture != _textures[pose]:
		_sprite.texture = _textures[pose]
		if _sprite.texture:
			_sprite.offset = Vector2(0, -_sprite.texture.get_height() * 0.45)
