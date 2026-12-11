extends Node

signal shanti_updated(shanti: float, kavacha_integrity: float, kavacha_radius: float)
signal resources_changed()
signal sankalpa_toggled(active: bool)
signal rakta_dosha_changed(cell: Vector2i, added: bool)

const GRID_W := 32
const GRID_H := 32
const CENTER := Vector2i(16, 16)
const TICK_INTERVAL := 0.5
const BASE_KAVACHA_RADIUS := 9.5

var rajas_map := PackedFloat32Array()
var tamas_map := PackedFloat32Array()
var emitters: Dictionary = {} # key -> Dictionary
var bamboo_walls: Dictionary = {} # Vector2i -> bool
var rakta_dosha_tiles: Dictionary = {} # Vector2i -> float

var shanti_global: float = 78.0
var kavacha_integrity: float = 100.0
var kavacha_radius_tiles: float = BASE_KAVACHA_RADIUS
var pillar_radius_bonus: float = 0.0
var sankalpa_active: bool = false

# External rates pushed by active entities each tick
var active_tapas_regen: float = 0.0
var active_homa_regen: float = 0.0
var active_clutter_count: int = 0
var active_sankalpa_disciples: int = 0

var resources: Dictionary = {
	"prana_herbs": 8,
	"kusha_grass": 18,
	"sacred_wood": 24,
	"tapas_pool": 35.0,
	"kashaya": 2
}

var overlay_image: Image
var overlay_texture: ImageTexture
var _tick_accum: float = 0.0

func _ready() -> void:
	reset_grid()

func reset_grid() -> void:
	rajas_map.resize(GRID_W * GRID_H)
	tamas_map.resize(GRID_W * GRID_H)
	rajas_map.fill(0.0)
	tamas_map.fill(0.0)
	emitters.clear()
	bamboo_walls.clear()
	rakta_dosha_tiles.clear()
	shanti_global = 78.0
	kavacha_integrity = 100.0
	kavacha_radius_tiles = BASE_KAVACHA_RADIUS
	pillar_radius_bonus = 0.0
	sankalpa_active = false
	overlay_image = Image.create(GRID_W, GRID_H, false, Image.FORMAT_RGBA8)
	overlay_image.fill(Color(0, 0, 0, 0))
	overlay_texture = ImageTexture.create_from_image(overlay_image)

func _process(delta: float) -> void:
	if TimeManager.is_paused:
		return
	_tick_accum += delta * TimeManager.speed_mult
	while _tick_accum >= TICK_INTERVAL:
		_tick_accum -= TICK_INTERVAL
		step_simulation(TICK_INTERVAL)

func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < GRID_W and cell.y >= 0 and cell.y < GRID_H

func _idx(cell: Vector2i) -> int:
	return cell.y * GRID_W + cell.x

func get_rajas(cell: Vector2i) -> float:
	if not in_bounds(cell):
		return 0.0
	return rajas_map[_idx(cell)]

func get_tamas(cell: Vector2i) -> float:
	if not in_bounds(cell):
		return 0.0
	return tamas_map[_idx(cell)]

func add_pulse(cell: Vector2i, rajas_amt: float, tamas_amt: float, radius: int = 2) -> void:
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var c := cell + Vector2i(dx, dy)
			if not in_bounds(c):
				continue
			var d := Vector2(dx, dy).length()
			if d > float(radius) + 0.2:
				continue
			var falloff := 1.0 - (d / (float(radius) + 1.0))
			var i := _idx(c)
			rajas_map[i] = clampf(rajas_map[i] + rajas_amt * falloff, 0.0, 10.0)
			tamas_map[i] = clampf(tamas_map[i] + tamas_amt * falloff, 0.0, 10.0)

func register_emitter(id: String, cell: Vector2i, rajas_rate: float, tamas_rate: float, radius: int, is_smoke: bool = false) -> void:
	emitters[id] = {
		"cell": cell,
		"rajas": rajas_rate,
		"tamas": tamas_rate,
		"radius": radius,
		"is_smoke": is_smoke
	}

func unregister_emitter(id: String) -> void:
	emitters.erase(id)

func add_rakta_dosha(cell: Vector2i) -> void:
	if not in_bounds(cell):
		return
	rakta_dosha_tiles[cell] = 1.0
	add_pulse(cell, 4.5, 2.5, 3)
	rakta_dosha_changed.emit(cell, true)

func cleanse_rakta_dosha(cell: Vector2i) -> void:
	if rakta_dosha_tiles.has(cell):
		rakta_dosha_tiles.erase(cell)
		rakta_dosha_changed.emit(cell, false)

func get_vastu_zone(cell: Vector2i) -> String:
	var rel := cell - CENTER
	if rel.length() <= 2.5:
		return "BRAHMASTHANA"
	# In 2:1 isometric diamond: +X is South-East, -Y is North-East, -X is North-West, +Y is South-West
	if rel.x >= 0 and rel.y < 0:
		return "ISHANYA"   # NE (Sacred Water / Altar)
	elif rel.x >= 0 and rel.y >= 0:
		return "AGNEYA"    # SE (Fire / Stills)
	elif rel.x < 0 and rel.y >= 0:
		return "NAIRUTYA"  # SW (Dhanush / Heavy / Caves)
	return "VAYAVYA"       # NW (Wind / Guest Quarters)

func set_sankalpa(active: bool) -> void:
	if sankalpa_active == active:
		return
	sankalpa_active = active
	sankalpa_toggled.emit(sankalpa_active)

func add_resource(res_name: String, amount: float) -> void:
	resources[res_name] = maxf(0.0, float(resources.get(res_name, 0.0)) + amount)
	resources_changed.emit()

func can_afford(cost: Dictionary) -> bool:
	for k in cost:
		if float(resources.get(k, 0.0)) < float(cost[k]):
			return false
	return true

func spend(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for k in cost:
		resources[k] = float(resources.get(k, 0.0)) - float(cost[k])
	resources_changed.emit()
	return true

func step_simulation(dt: float) -> void:
	var phase := TimeManager.current_phase
	var rajas_decay := 0.28 * (2.0 if phase == TimeManager.Phase.BRAHMA_MUHURTA else 1.0)
	var tamas_decay := 0.22
	var wind := TimeManager.get_wind_vector()

	# 1. Decay existing grid
	for i in range(GRID_W * GRID_H):
		rajas_map[i] = maxf(0.0, rajas_map[i] - rajas_decay * dt)
		tamas_map[i] = maxf(0.0, tamas_map[i] - tamas_decay * dt)
		if phase == TimeManager.Phase.RATRI:
			tamas_map[i] = minf(10.0, tamas_map[i] + 0.06 * dt)

	# 2. Apply active emitters (noise, smoke, darkness)
	for id in emitters:
		var e: Dictionary = emitters[id]
		var origin: Vector2i = e["cell"]
		var rad: int = e["radius"]
		var r_rate: float = e["rajas"]
		var t_rate: float = e["tamas"]
		var is_smoke: bool = e["is_smoke"]
		var drift := Vector2i(roundi(wind.x * 2.0), roundi(wind.y * 2.0)) if is_smoke else Vector2i.ZERO
		var center_c := origin + drift

		for dx in range(-rad, rad + 1):
			for dy in range(-rad, rad + 1):
				var c := center_c + Vector2i(dx, dy)
				if not in_bounds(c):
					continue
				var dist := Vector2(dx, dy).length()
				if dist > float(rad) + 0.2:
					continue
				var atten := 1.0 - (dist / (float(rad) + 1.0))
				# Bamboo walls attenuate non-smoke noise
				if not is_smoke and _has_wall_between(origin, c):
					atten *= 0.35
				var idx := _idx(c)
				if r_rate != 0.0:
					rajas_map[idx] = clampf(rajas_map[idx] + r_rate * atten * dt, 0.0, 10.0)
				if t_rate != 0.0:
					tamas_map[idx] = clampf(tamas_map[idx] + t_rate * atten * dt, 0.0, 10.0)

	# 3. Rakta-Dosha tiles radiate continuous Rajas/Tamas
	for cell in rakta_dosha_tiles:
		add_pulse(cell, 0.6 * dt, 0.3 * dt, 2)

	# 4. Aggregate Global Shanti
	var sum_r := 0.0
	var sum_t := 0.0
	var active_count := 0
	for i in range(GRID_W * GRID_H):
		if rajas_map[i] > 0.01 or tamas_map[i] > 0.01:
			sum_r += rajas_map[i]
			sum_t += tamas_map[i]
			active_count += 1

	var mean_r := sum_r / maxf(32.0, float(active_count))
	var mean_t := sum_t / maxf(32.0, float(active_count))

	var phase_regen := 0.25 if phase == TimeManager.Phase.BRAHMA_MUHURTA else 0.05
	var sankalpa_drain := float(active_sankalpa_disciples) * 0.22 if sankalpa_active else 0.0
	var blood_drain := float(rakta_dosha_tiles.size()) * 0.6
	var clutter_drain := float(active_clutter_count) * 0.12

	var d_shanti := (active_tapas_regen + active_homa_regen + phase_regen) - (
		0.38 * mean_r + 0.30 * mean_t + blood_drain + clutter_drain + sankalpa_drain
	)
	shanti_global = clampf(shanti_global + d_shanti * dt, 0.0, 100.0)

	# 5. Update Kavacha Barrier
	kavacha_radius_tiles = BASE_KAVACHA_RADIUS * (0.35 + 0.65 * (shanti_global / 100.0)) + pillar_radius_bonus
	var kav_drain_mult := 1.5 if phase == TimeManager.Phase.SANDHYA else 1.0
	if shanti_global >= 50.0:
		kavacha_integrity = minf(100.0, kavacha_integrity + 1.5 * dt)
	elif shanti_global < 25.0:
		kavacha_integrity = maxf(0.0, kavacha_integrity - 1.0 * kav_drain_mult * dt)

	_update_overlay_texture()
	shanti_updated.emit(shanti_global, kavacha_integrity, kavacha_radius_tiles)

func _has_wall_between(a: Vector2i, b: Vector2i) -> bool:
	if bamboo_walls.is_empty():
		return false
	var mid := Vector2i(roundi((a.x + b.x) * 0.5), roundi((a.y + b.y) * 0.5))
	return bamboo_walls.has(mid) or bamboo_walls.has(b)

func _update_overlay_texture() -> void:
	if overlay_image == null:
		return
	for y in GRID_H:
		for x in GRID_W:
			var i := y * GRID_W + x
			var r := clampf(rajas_map[i] / 6.0, 0.0, 1.0)
			var t := clampf(tamas_map[i] / 6.0, 0.0, 1.0)
			var alpha := clampf(maxf(r, t) * 0.55, 0.0, 0.65)
			overlay_image.set_pixel(x, y, Color(r, 0.15 * (1.0 - t), t, alpha))
	overlay_texture.update(overlay_image)
