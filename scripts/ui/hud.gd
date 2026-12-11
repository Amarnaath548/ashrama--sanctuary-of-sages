extends Control

var _world: Node2D

var _clock_lbl: Label
var _shanti_lbl: Label
var _kavacha_lbl: Label
var _res_lbl: Label
var _roster_box: VBoxContainer
var _sankalpa_btn: Button
var _vastu_btn: Button

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()

func bind_world(world: Node2D) -> void:
	_world = world

func _build_ui() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.11, 0.09, 0.07, 0.86)
	panel_style.border_color = Color(0.75, 0.58, 0.30, 0.8)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(6)
	panel_style.set_content_margin_all(8)

	# TOP BAR
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", panel_style)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 12
	top.offset_top = 10
	top.offset_right = -12
	top.offset_bottom = 56
	add_child(top)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 18)
	top.add_child(top_hbox)

	_clock_lbl = Label.new()
	_clock_lbl.text = "Day 1  05:30 | Brahma Muhurta"
	top_hbox.add_child(_clock_lbl)

	_shanti_lbl = Label.new()
	_shanti_lbl.text = "Shanti: 78"
	_shanti_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.45))
	top_hbox.add_child(_shanti_lbl)

	_kavacha_lbl = Label.new()
	_kavacha_lbl.text = "Kavacha: 100%"
	_kavacha_lbl.add_theme_color_override("font_color", Color(0.55, 0.90, 0.95))
	top_hbox.add_child(_kavacha_lbl)

	_res_lbl = Label.new()
	_res_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(_res_lbl)

	for spd in [["||", 0.0], ["1x", 1.0], ["2x", 2.0], ["3x", 3.0]]:
		var b := Button.new()
		b.text = spd[0]
		b.pressed.connect(func(): TimeManager.set_speed(spd[1]))
		top_hbox.add_child(b)

	# RIGHT ROSTER PANEL
	var roster_panel := PanelContainer.new()
	roster_panel.add_theme_stylebox_override("panel", panel_style)
	roster_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	roster_panel.offset_left = -290
	roster_panel.offset_top = 68
	roster_panel.offset_right = -12
	roster_panel.offset_bottom = 320
	add_child(roster_panel)

	_roster_box = VBoxContainer.new()
	_roster_box.add_theme_constant_override("separation", 6)
	roster_panel.add_child(_roster_box)

	# BOTTOM BUILD & ACTION BAR
	var bot := PanelContainer.new()
	bot.add_theme_stylebox_override("panel", panel_style)
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_left = 12
	bot.offset_top = -64
	bot.offset_right = -12
	bot.offset_bottom = -10
	add_child(bot)

	var bot_hbox := HBoxContainer.new()
	bot_hbox.add_theme_constant_override("separation", 8)
	bot.add_child(bot_hbox)

	var build_items := [
		["Kusha Mat", "kusha_mat"],
		["Dhanush", "dhanush_range"],
		["Deepam", "deepam_pillar"],
		["Bamboo Wall", "bamboo_wall"],
		["Parna-shala", "parna_shala"],
		["Vaidya-Shala", "vaidya_shala"],
		["Maha-Yantra", "maha_yantra"]
	]
	for item in build_items:
		var btn := Button.new()
		btn.text = item[0]
		var kind: String = item[1]
		btn.pressed.connect(func():
			if _world: _world.set_pending_build(kind)
		)
		bot_hbox.add_child(btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_hbox.add_child(spacer)

	var skirmish_btn := Button.new()
	skirmish_btn.text = "Test Skirmish"
	skirmish_btn.pressed.connect(func():
		if _world: _world.spawn_twilight_skirmish(2)
	)
	bot_hbox.add_child(skirmish_btn)

	_vastu_btn = Button.new()
	_vastu_btn.text = "Vastu Aura"
	_vastu_btn.toggle_mode = true
	_vastu_btn.toggled.connect(func(on: bool):
		if _world: _world.toggle_vastu_overlay(on)
	)
	bot_hbox.add_child(_vastu_btn)

	_sankalpa_btn = Button.new()
	_sankalpa_btn.text = "Sankalpa (Rally)"
	_sankalpa_btn.toggle_mode = true
	_sankalpa_btn.toggled.connect(func(on: bool):
		VastuGrid.set_sankalpa(on)
	)
	bot_hbox.add_child(_sankalpa_btn)

func _process(_delta: float) -> void:
	_clock_lbl.text = "%s | %s" % [TimeManager.get_formatted_clock(), TimeManager.get_phase_name()]
	_shanti_lbl.text = "Shanti: %d" % roundi(VastuGrid.shanti_global)
	_kavacha_lbl.text = "Kavacha: %d%%" % roundi(VastuGrid.kavacha_integrity)

	var r := VastuGrid.resources
	_res_lbl.text = "Tapas: %d  |  Herbs: %d  |  Kusha: %d  |  Wood: %d" % [
		int(r["tapas_pool"]), int(r["prana_herbs"]), int(r["kusha_grass"]), int(r["sacred_wood"])
	]

	if _world and _world.has_method("get_disciples"):
		var discs: Array[Disciple] = _world.get_disciples()
		while _roster_box.get_child_count() < discs.size():
			var l := Label.new()
			l.add_theme_font_size_override("font_size", 13)
			_roster_box.add_child(l)
		for i in discs.size():
			var d := discs[i]
			var lbl := _roster_box.get_child(i) as Label
			if lbl and is_instance_valid(d):
				lbl.text = "%s (%s)\n  %s | Nidra:%d Stress:%d" % [
					d.disciple_name, d.archetype.substr(0, 3), d.current_task_label, roundi(d.nidra), roundi(d.stress)
				]
