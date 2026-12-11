class_name AshramaBuilding
extends Node2D

const BUILDING_DEFS := {
	"parna_shala": {
		"name": "Parna-shala", "tex": "res://assets/buildings/parna_shala.png",
		"cost": {"sacred_wood": 15, "kusha_grass": 20},
		"preferred_zone": "VAYAVYA", "rajas": 0.0, "tamas": -0.4, "radius": 2, "smoke": false, "solid": true
	},
	"homa_pit": {
		"name": "Mula-Homa Pit", "tex": "res://assets/buildings/homa_pit.png",
		"cost": {"sacred_wood": 10},
		"preferred_zone": "BRAHMASTHANA", "rajas": 0.1, "tamas": -0.8, "radius": 4, "smoke": false, "solid": true
	},
	"pushkarini": {
		"name": "Pushkarini Tank", "tex": "res://assets/buildings/pushkarini.png",
		"cost": {"sacred_wood": 10, "kusha_grass": 10},
		"preferred_zone": "ISHANYA", "rajas": -0.4, "tamas": -0.4, "radius": 3, "smoke": false, "solid": true
	},
	"vaidya_shala": {
		"name": "Vaidya-Shala", "tex": "res://assets/buildings/vaidya_shala.png",
		"cost": {"sacred_wood": 15, "prana_herbs": 4},
		"preferred_zone": "AGNEYA", "rajas": 1.2, "tamas": 0.0, "radius": 4, "smoke": true, "solid": true
	},
	"kusha_mat": {
		"name": "Kusha Mat", "tex": "res://assets/buildings/kusha_mat.png",
		"cost": {"kusha_grass": 8},
		"preferred_zone": "ISHANYA", "rajas": -0.2, "tamas": 0.0, "radius": 2, "smoke": false, "solid": false
	},
	"dhanush_range": {
		"name": "Dhanush Range", "tex": "res://assets/buildings/dhanush_range.png",
		"cost": {"sacred_wood": 15},
		"preferred_zone": "NAIRUTYA", "rajas": 2.2, "tamas": 0.0, "radius": 4, "smoke": false, "solid": true
	},
	"maha_yantra": {
		"name": "Maha-Yantra", "tex": "res://assets/buildings/maha_yantra.png",
		"cost": {"tapas_pool": 40, "sacred_wood": 10},
		"preferred_zone": "ISHANYA", "rajas": -0.6, "tamas": -0.6, "radius": 5, "smoke": false, "solid": true
	},
	"shankha_pedestal": {
		"name": "Shankha Pedestal", "tex": "res://assets/buildings/shankha_pedestal.png",
		"cost": {"sacred_wood": 8},
		"preferred_zone": "ISHANYA", "rajas": 0.0, "tamas": -0.3, "radius": 3, "smoke": false, "solid": true
	},
	"bamboo_wall": {
		"name": "Bamboo Wall", "tex": "res://assets/buildings/bamboo_wall.png",
		"cost": {"kusha_grass": 5, "sacred_wood": 4},
		"preferred_zone": "ANY", "rajas": 0.0, "tamas": 0.0, "radius": 0, "smoke": false, "solid": true
	},
	"deepam_pillar": {
		"name": "Deepam Pillar", "tex": "res://assets/props/deepam_pillar.png",
		"cost": {"sacred_wood": 4},
		"preferred_zone": "ANY", "rajas": 0.0, "tamas": -0.7, "radius": 3, "smoke": false, "solid": true
	},
	"prana_herb": {
		"name": "Prana Herb", "tex": "res://assets/props/prana_herb.png",
		"cost": {}, "preferred_zone": "ANY", "rajas": -0.1, "tamas": 0.0, "radius": 1, "smoke": false, "solid": false
	},
	"kusha_grass": {
		"name": "Kusha Grass", "tex": "res://assets/props/kusha_grass.png",
		"cost": {}, "preferred_zone": "ANY", "rajas": 0.0, "tamas": 0.0, "radius": 0, "smoke": false, "solid": false
	},
	"ashoka_tree": {
		"name": "Ashoka Tree", "tex": "res://assets/props/ashoka_tree.png",
		"cost": {}, "preferred_zone": "ANY", "rajas": -0.2, "tamas": 0.0, "radius": 2, "smoke": false, "solid": true
	}
}

var kind: String = "kusha_mat"
var grid_cell: Vector2i = Vector2i.ZERO
var is_lit: bool = true
var homa_fuel: float = 100.0
var vastu_bonus_text: String = ""
var _emitter_id: String = ""
var _sprite: Sprite2D

func setup(b_kind: String, cell: Vector2i, world_pos: Vector2) -> void:
	kind = b_kind
	grid_cell = cell
	position = world_pos
	_emitter_id = "bld_%s_%d_%d" % [kind, cell.x, cell.y]

	var def: Dictionary = BUILDING_DEFS.get(kind, BUILDING_DEFS["kusha_mat"])
	_sprite = Sprite2D.new()
	var tex := load(def["tex"]) as Texture2D
	_sprite.texture = tex
	if tex != null:
		# Anchor bottom-center of sprite to tile center for clean Y-sorting
		_sprite.offset = Vector2(0, -tex.get_height() * 0.42)
	add_child(_sprite)

	if kind == "bamboo_wall":
		VastuGrid.bamboo_walls[cell] = true
	if kind == "maha_yantra":
		VastuGrid.pillar_radius_bonus += 3.0

	_register_vastu_emitter(def)

func _register_vastu_emitter(def: Dictionary) -> void:
	var zone := VastuGrid.get_vastu_zone(grid_cell)
	var pref: String = def["preferred_zone"]
	var r_rate: float = def["rajas"]
	var t_rate: float = def["tamas"]
	var rad: int = def["radius"]

	if pref != "ANY":
		if zone == pref:
			vastu_bonus_text = "Vastu Aligned (%s)" % zone
			if r_rate > 0.0:
				r_rate *= 0.7 # 30% less agitation in proper zone
		elif zone == "ISHANYA" and kind == "dhanush_range":
			vastu_bonus_text = "Vastu Disharmony (Noisy in Ishanya!)"
			r_rate *= 2.0

	if rad > 0:
		VastuGrid.register_emitter(_emitter_id, grid_cell, r_rate, t_rate, rad, def["smoke"])

func extinguish() -> void:
	if not is_lit:
		return
	is_lit = false
	if _sprite:
		_sprite.modulate = Color(0.55, 0.55, 0.65)
	VastuGrid.unregister_emitter(_emitter_id)
	VastuGrid.add_pulse(grid_cell, 1.5, 3.0, 2)

func relight() -> void:
	is_lit = true
	homa_fuel = 100.0
	if _sprite:
		_sprite.modulate = Color.WHITE
	var def: Dictionary = BUILDING_DEFS.get(kind, BUILDING_DEFS["kusha_mat"])
	_register_vastu_emitter(def)

func get_homa_shanti_output() -> float:
	if kind != "homa_pit" or not is_lit or homa_fuel <= 0.0:
		return 0.0
	return 0.8

func _exit_tree() -> void:
	if _emitter_id != "":
		VastuGrid.unregister_emitter(_emitter_id)
	if kind == "bamboo_wall":
		VastuGrid.bamboo_walls.erase(grid_cell)
