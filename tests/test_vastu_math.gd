extends SceneTree

func _init() -> void:
	var vastu: Node = load("res://scripts/autoload/vastu_grid.gd").new()
	vastu.reset_grid()

	# 1. Verify Shanti clamping & Rakta-Dosha drain
	var initial_shanti: float = vastu.shanti_global
	vastu.add_rakta_dosha(Vector2i(10, 10))
	assert(vastu.rakta_dosha_tiles.size() == 1, "Rakta-Dosha tile should be registered")
	for _i in 10:
		vastu.step_simulation(0.5)
	assert(vastu.shanti_global < initial_shanti, "Shanti should drop when Rakta-Dosha is active")

	vastu.cleanse_rakta_dosha(Vector2i(10, 10))
	assert(vastu.rakta_dosha_tiles.is_empty(), "Rakta-Dosha tile should be cleansed")

	# 2. Verify Kavacha radius scales with Shanti
	vastu.shanti_global = 100.0
	vastu.step_simulation(0.5)
	var max_rad: float = vastu.kavacha_radius_tiles
	vastu.shanti_global = 0.0
	vastu.step_simulation(0.5)
	var min_rad: float = vastu.kavacha_radius_tiles
	assert(max_rad > min_rad, "Kavacha radius must shrink when Shanti drops")
	assert(vastu.shanti_global >= 0.0 and vastu.shanti_global <= 100.0, "Shanti must remain clamped")

	# 3. Verify Vastu zones
	assert(vastu.get_vastu_zone(Vector2i(16, 16)) == "BRAHMASTHANA")
	assert(vastu.get_vastu_zone(Vector2i(20, 12)) == "ISHANYA")
	assert(vastu.get_vastu_zone(Vector2i(20, 20)) == "AGNEYA")
	assert(vastu.get_vastu_zone(Vector2i(12, 20)) == "NAIRUTYA")

	print("TEST_VASTU_MATH: ALL PASSED")
	vastu.free()
	quit(0)
