extends Node2D

const TILE_W := 128
const TILE_H := 64

var ground_layer: TileMapLayer
var y_sort_world: Node2D
var kavacha_drawer: Node2D
var ambient_modulate: CanvasModulate
var camera: Camera2D
var hud: Control

var _buildings: Array[AshramaBuilding] = []
var _disciples: Array[Disciple] = []
var _asuras: Array[AsuraScout] = []
var _blood_sprites: Dictionary = {}
var _pending_build_kind: String = ""
var _vastu_overlay_visible: bool = false
var _twilight_skirmish_spawned_day: int = 0

func _ready() -> void:
	_setup_layers()
	_build_tileset_and_terrain()
	_spawn_starter_camp()
	_spawn_starter_disciples()
	_connect_signals()

	camera.position = cell_to_world(VastuGrid.CENTER)
	camera.zoom = Vector2(0.85, 0.85)

func _setup_layers() -> void:
	ambient_modulate = CanvasModulate.new()
	add_child(ambient_modulate)

	ground_layer = TileMapLayer.new()
	ground_layer.z_index = -10
	ground_layer.y_sort_enabled = false
	add_child(ground_layer)

	kavacha_drawer = Node2D.new()
	kavacha_drawer.z_index = -5
	kavacha_drawer.draw.connect(_on_draw_kavacha)
	add_child(kavacha_drawer)

	y_sort_world = Node2D.new()
	y_sort_world.y_sort_enabled = true
	add_child(y_sort_world)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	add_child(camera)

	var hud_scene := load("res://scenes/ui/hud.tscn") as PackedScene
	if hud_scene:
		var cl := CanvasLayer.new()
		add_child(cl)
		hud = hud_scene.instantiate()
		cl.add_child(hud)
		if hud.has_method("bind_world"):
			hud.bind_world(self)

func _build_tileset_and_terrain() -> void:
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = Vector2i(TILE_W, TILE_H)

	var tile_paths := [
		"res://assets/tiles/grass.png",       # 0
		"res://assets/tiles/dirt.png",        # 1
		"res://assets/tiles/rangoli.png",     # 2
		"res://assets/tiles/lotus_water.png", # 3
		"res://assets/tiles/stone_steps.png"  # 4
	]
	for i in tile_paths.size():
		var src := TileSetAtlasSource.new()
		src.texture = load(tile_paths[i])
		src.texture_region_size = Vector2i(128, 76)
		src.create_tile(Vector2i(0, 0))
		var td := src.get_tile_data(Vector2i(0, 0), 0)
		td.texture_origin = Vector2i(0, -6)
		ts.add_source(src, i)

	ground_layer.tile_set = ts

	var rng := RandomNumberGenerator.new()
	rng.seed = 108

	for x in VastuGrid.GRID_W:
		for y in VastuGrid.GRID_H:
			var c := Vector2i(x, y)
			var dist := Vector2(c - VastuGrid.CENTER).length()
			var src_id := 0
			if dist <= 1.6:
				src_id = 2 # Rangoli plaza around Homa
			elif dist <= 3.6 and rng.randf() < 0.45:
				src_id = 1 # Packed dirt path
			elif (x >= 20 and x <= 21 and y >= 11 and y <= 12):
				src_id = 3 # Pushkarini lotus water in Ishanya (NE)
			elif rng.randf() < 0.08:
				src_id = 1
			ground_layer.set_cell(c, src_id, Vector2i(0, 0))

func _spawn_starter_camp() -> void:
	# Center: Mula-Homa Pit
	place_building("homa_pit", VastuGrid.CENTER, true)
	# NW (Vayavya): Parna-shala
	place_building("parna_shala", Vector2i(13, 14), true)
	# NE (Ishanya): Kusha Mat & Pushkarini
	place_building("kusha_mat", Vector2i(18, 14), true)
	place_building("pushkarini", Vector2i(20, 12), true)
	# Perimeter Deepam lamps
	place_building("deepam_pillar", Vector2i(13, 19), true)
	place_building("deepam_pillar", Vector2i(19, 18), true)

	# Natural flora around clearing
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for _i in 10:
		var c := Vector2i(rng.randi_range(6, 25), rng.randi_range(6, 25))
		if Vector2(c - VastuGrid.CENTER).length() < 4.5:
			continue
		var r := rng.randf()
		if r < 0.35:
			place_building("prana_herb", c, true)
		elif r < 0.7:
			place_building("kusha_grass", c, true)
		else:
			place_building("ashoka_tree", c, true)

func _spawn_starter_disciples() -> void:
	var defs := [
		["Atreya", "TAPASVI", Vector2i(17, 15)],
		["Arjuna", "DHANURDHARA", Vector2i(14, 17)],
		["Charaka", "VAIDYA", Vector2i(15, 14)]
	]
	for d in defs:
		var disc := Disciple.new()
		y_sort_world.add_child(disc)
		disc.setup(self, d[0], d[1], d[2], cell_to_world(d[2]))
		_disciples.append(disc)

func _connect_signals() -> void:
	TimeManager.phase_changed.connect(_on_phase_changed)
	VastuGrid.rakta_dosha_changed.connect(_on_rakta_dosha_changed)

func _process(delta: float) -> void:
	_handle_camera(delta)
	ambient_modulate.color = TimeManager.get_ambient_color()

	# Push active disciple & homa regen to VastuGrid
	var tapas_sum := 0.0
	var sankalpa_count := 0
	for d in _disciples:
		if is_instance_valid(d):
			tapas_sum += d.get_tapas_output()
			if VastuGrid.sankalpa_active:
				sankalpa_count += 1
	var homa_sum := 0.0
	for b in _buildings:
		if is_instance_valid(b):
			homa_sum += b.get_homa_shanti_output()

	VastuGrid.active_tapas_regen = tapas_sum
	VastuGrid.active_homa_regen = homa_sum
	VastuGrid.active_sankalpa_disciples = sankalpa_count
	kavacha_drawer.queue_redraw()

func _handle_camera(delta: float) -> void:
	var pan := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): pan.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): pan.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): pan.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): pan.x += 1
	if pan != Vector2.ZERO:
		camera.position += pan.normalized() * (420.0 / camera.zoom.x) * delta

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.zoom = (camera.zoom * 1.1).clamp(Vector2(0.45, 0.45), Vector2(1.8, 1.8))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.zoom = (camera.zoom * 0.9).clamp(Vector2(0.45, 0.45), Vector2(1.8, 1.8))
		elif event.button_index == MOUSE_BUTTON_LEFT and _pending_build_kind != "":
			var mouse_world := get_global_mouse_position()
			var cell := world_to_cell(mouse_world)
			if VastuGrid.in_bounds(cell):
				if place_building(_pending_build_kind, cell, false):
					AudioManager.play_chime(528.0, 0.2)
					_pending_build_kind = ""
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_pending_build_kind = ""

func set_pending_build(kind: String) -> void:
	_pending_build_kind = kind

func toggle_vastu_overlay(show_overlay: bool) -> void:
	_vastu_overlay_visible = show_overlay
	kavacha_drawer.queue_redraw()

func place_building(kind: String, cell: Vector2i, free_cost: bool = false) -> bool:
	if not VastuGrid.in_bounds(cell):
		return false
	var def: Dictionary = AshramaBuilding.BUILDING_DEFS.get(kind, {})
	if def.is_empty():
		return false
	if not free_cost:
		if not VastuGrid.spend(def["cost"]):
			return false
	var b := AshramaBuilding.new()
	y_sort_world.add_child(b)
	b.setup(kind, cell, cell_to_world(cell))
	_buildings.append(b)
	return true

func spawn_twilight_skirmish(count: int = 2) -> void:
	var spawn_cells := [Vector2i(5, 16), Vector2i(26, 17), Vector2i(16, 5), Vector2i(16, 27)]
	for i in count:
		var c: Vector2i = spawn_cells[i % spawn_cells.size()]
		var a := AsuraScout.new()
		y_sort_world.add_child(a)
		a.setup(self, c, cell_to_world(c))
		_asuras.append(a)
	AudioManager.play_chime(196.0, 0.4)

func _on_phase_changed(new_phase: TimeManager.Phase) -> void:
	if new_phase == TimeManager.Phase.SANDHYA and _twilight_skirmish_spawned_day < TimeManager.day:
		_twilight_skirmish_spawned_day = TimeManager.day
		spawn_twilight_skirmish(2)

func _on_rakta_dosha_changed(cell: Vector2i, added: bool) -> void:
	if added and not _blood_sprites.has(cell):
		var s := Sprite2D.new()
		s.texture = load("res://assets/props/rakta_dosha.png")
		s.position = cell_to_world(cell)
		s.z_index = -6
		add_child(s)
		_blood_sprites[cell] = s
	elif not added and _blood_sprites.has(cell):
		var s: Sprite2D = _blood_sprites[cell]
		if is_instance_valid(s):
			s.queue_free()
		_blood_sprites.erase(cell)

func _on_draw_kavacha() -> void:
	var center_pos := cell_to_world(VastuGrid.CENTER)
	var r_tiles := VastuGrid.kavacha_radius_tiles
	var rx := r_tiles * (TILE_W * 0.5)
	var ry := r_tiles * (TILE_H * 0.5)
	var pts := PackedVector2Array()
	var segs := 64
	for i in range(segs + 1):
		var ang := (float(i) / float(segs)) * TAU
		pts.append(center_pos + Vector2(cos(ang) * rx, sin(ang) * ry))
	var col := Color(1.0, 0.85, 0.35, 0.55) if VastuGrid.kavacha_integrity > 30.0 else Color(1.0, 0.35, 0.25, 0.65)
	kavacha_drawer.draw_polyline(pts, col, 3.0, true)

	if _vastu_overlay_visible:
		for x in VastuGrid.GRID_W:
			for y in VastuGrid.GRID_H:
				var c := Vector2i(x, y)
				var r := VastuGrid.get_rajas(c)
				var t := VastuGrid.get_tamas(c)
				if r > 0.2 or t > 0.2:
					var wp := cell_to_world(c)
					var poly := PackedVector2Array([
						wp + Vector2(0, -TILE_H * 0.5),
						wp + Vector2(TILE_W * 0.5, 0),
						wp + Vector2(0, TILE_H * 0.5),
						wp + Vector2(-TILE_W * 0.5, 0)
					])
					var vc := Color(clampf(r / 5.0, 0, 1), 0.1, clampf(t / 5.0, 0, 1), 0.35)
					kavacha_drawer.draw_colored_polygon(poly, vc)

func cell_to_world(cell: Vector2i) -> Vector2:
	return ground_layer.map_to_local(cell)

func world_to_cell(world_pos: Vector2) -> Vector2i:
	return ground_layer.local_to_map(ground_layer.to_local(world_pos))

func get_buildings() -> Array[AshramaBuilding]:
	return _buildings

func get_asuras() -> Array[AsuraScout]:
	return _asuras

func get_disciples() -> Array[Disciple]:
	return _disciples
