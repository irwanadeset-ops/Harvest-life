extends Node3D

# Harvest Life 3D - integrated playable prototype for Godot 4.8
# All world art is procedural so the project has no external asset dependencies.

const SAVE_PATH := "user://harvest_life_save.json"
const TILE_SIZE := 1.65
const FARM_COLS := 5
const FARM_ROWS := 4

var player: CharacterBody3D
var camera: Camera3D
var day := 1
var season_index := 0
var minute_of_day := 390
var money := 500
var stamina := 100.0
var inventory: Dictionary = {"Turnip Seed": 12, "Carrot Seed": 0, "Potato Seed": 0, "Strawberry Seed": 0, "Turnip": 0, "Carrot": 0, "Potato": 0, "Strawberry": 0, "Wood": 0, "Stone": 0, "Wild Herb": 0, "Milk": 0, "Egg": 0, "Golden Relic": 0}
var plots: Array = []
var animals: Array = []
var npcs: Array = []
var secrets_found: Array[String] = []
var current_tool := "Hoe"
var selected_seed := "Turnip Seed"
var message := "Welcome to Harvest Life 3D!"
var message_timer := 5.0
var clock_accumulator := 0.0
var autosave_accumulator := 0.0
const AUTOSAVE_INTERVAL := 30.0
var move_vector := Vector2.ZERO
var move_buttons: Dictionary = {}
var hud_label: Label
var inventory_label: Label
var message_label: Label
var tool_label: Label
var touch_controls: Control
var action_buttons: Dictionary = {}
var world_environment: WorldEnvironment
var daylight_light: DirectionalLight3D
var sky_material: ProceduralSkyMaterial
var crop_meshes: Dictionary = {}
var player_visual: Node3D
var event_done_today := false
var festival_unlocked := false
var horse_node: Node3D
var dog_node: Node3D
var mounted := false
var animation_clock := 0.0
var player_body: MeshInstance3D
var player_head: MeshInstance3D
var maya_romance := 0
var dog_follow_distance := 2.2
var mine_unlocked := false
var monster_hp := 3
var monster_node: Node3D
var treasure_claimed := false
var festival_score := 0
var festival_active := false
# V11 dungeon progression and equipment.
var dungeon_floor := 1
var boss_hp := 12
var boss_defeated := false
var weapon_level := 0
var armor_level := 0
var legendary_blade_found := false
var boss_node: Node3D
# V12 combat improvements.
var player_health := 100.0
var enemy_attack_clock := 0.0
var boss_attack_clock := 0.0
var dodge_time_left := 0.0
# V13 village life and relationship progression.
var maya_dating := false
var maya_engaged := false
var maya_married := false
var dates_completed := 0
var village_event_count := 0
var event_journal: Array[String] = []
var npc_schedule_clock := 0.0
var random_event_checked_today := false
var festival_reward_claimed := false
# V14 farming, livestock, processing and homestead progression.
var farm_level := 1
var processing_batches := 0
var breeding_count := 0
var animal_births := 0
var machine_nodes: Array[Node3D] = []
var house_node: Node3D

const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const TOOLS := ["Hoe", "Water", "Seed", "Harvest"]

func _ready() -> void:
	_setup_input()
	_create_world()
	_create_v10_areas()
	_create_v11_boss()
	_create_player()
	_create_farm()
	_create_v14_facilities()
	_create_characters_and_animals()
	_create_ui()
	_load_game()
	_update_hud()
	_show_message("Your new life in Meadowbrook begins!")

func _process(delta: float) -> void:
	clock_accumulator += delta
	autosave_accumulator += delta
	if autosave_accumulator >= AUTOSAVE_INTERVAL:
		autosave_accumulator = 0.0
		_save_game()
	if clock_accumulator >= 2.0:
		clock_accumulator = 0.0
		minute_of_day += 10
		if minute_of_day >= 1440:
			minute_of_day = 360
			day += 1
			_on_new_day()
		_update_hud()
	if message_timer > 0.0:
		message_timer -= delta
		if message_timer <= 0.0 and is_instance_valid(message_label):
			message_label.text = ""
	_move_player(delta)
	_update_camera(delta)
	_update_companions(delta)
	_update_animations(delta)
	_update_combat(delta)
	_update_npc_schedules(delta)
	_update_daylight(delta)

func _update_daylight(delta: float) -> void:
	# Smooth day/night lighting follows the in-game clock without expensive post effects.
	if not daylight_light or not world_environment or not sky_material:
		return
	var hour := float(minute_of_day) / 60.0
	var daylight := clampf(sin((hour - 6.0) / 12.0 * PI), 0.06, 1.0)
	var target_energy := lerpf(0.16, 1.2, daylight)
	daylight_light.light_energy = lerpf(daylight_light.light_energy, target_energy, minf(1.0, delta * 1.8))
	var warm := clampf(1.0 - absf(hour - 7.0) / 5.0, 0.0, 1.0)
	var sun_color := Color(1.0, 0.78, 0.58).lerp(Color(1.0, 0.96, 0.86), 1.0 - warm)
	daylight_light.light_color = sun_color
	var night_top := Color(0.025, 0.045, 0.12)
	var day_top := Color(0.22, 0.48, 0.82)
	var night_horizon := Color(0.10, 0.13, 0.25)
	var day_horizon := Color(0.72, 0.84, 0.96)
	sky_material.sky_top_color = night_top.lerp(day_top, daylight)
	sky_material.sky_horizon_color = night_horizon.lerp(day_horizon, daylight)
	var env := world_environment.environment
	if env:
		env.ambient_light_energy = lerpf(0.22, 0.78, daylight)

func _physics_process(_delta: float) -> void:
	if player:
		player.move_and_slide()

func _setup_input() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right"]:
		if not InputMap.has_action(action): InputMap.add_action(action)
	_bind_key("move_forward", KEY_W)
	_bind_key("move_forward", KEY_UP)
	_bind_key("move_back", KEY_S)
	_bind_key("move_back", KEY_DOWN)
	_bind_key("move_left", KEY_A)
	_bind_key("move_left", KEY_LEFT)
	_bind_key("move_right", KEY_D)
	_bind_key("move_right", KEY_RIGHT)

func _bind_key(action: String, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	if not InputMap.action_get_events(action).any(func(e): return e is InputEventKey and e.physical_keycode == keycode):
		InputMap.action_add_event(action, ev)

func _mat(color: Color, roughness := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

func _box(parent: Node3D, name: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = mesh
	node.material_override = _mat(color)
	node.position = pos
	parent.add_child(node)
	return node

func _sphere(parent: Node3D, name: String, pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = mesh
	node.material_override = _mat(color)
	node.position = pos
	parent.add_child(node)
	return node

func _create_world() -> void:
	world_environment = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_material = sky_mat
	sky_mat.sky_top_color = Color(0.22, 0.48, 0.82)
	sky_mat.sky_horizon_color = Color(0.72, 0.84, 0.96)
	sky_mat.ground_bottom_color = Color(0.22, 0.28, 0.19)
	sky_mat.ground_horizon_color = Color(0.55, 0.65, 0.48)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.86)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.73, 0.78)
	env.fog_density = 0.0018
	world_environment.environment = env
	add_child(world_environment)
	daylight_light = DirectionalLight3D.new()
	daylight_light.name = "DaylightSun"
	daylight_light.rotation_degrees = Vector3(-48, -35, 0)
	daylight_light.light_energy = 1.15
	daylight_light.shadow_enabled = true
	daylight_light.directional_shadow_max_distance = 42.0
	daylight_light.shadow_bias = 0.08
	add_child(daylight_light)
	_box(self, "Meadow", Vector3(0, -0.18, 0), Vector3(90, 0.3, 90), Color(0.30, 0.58, 0.27))
	var ground_body := StaticBody3D.new()
	ground_body.position = Vector3(0, -0.16, 0)
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(90, 0.3, 90)
	ground_shape.shape = ground_box
	ground_body.add_child(ground_shape)
	add_child(ground_body)
	# Invisible perimeter walls keep the player inside the playable world.
	_add_world_boundary(Vector3(0, 2.0, -45.0), Vector3(90.0, 4.0, 1.0), "NorthBoundary")
	_add_world_boundary(Vector3(0, 2.0, 45.0), Vector3(90.0, 4.0, 1.0), "SouthBoundary")
	_add_world_boundary(Vector3(-45.0, 2.0, 0), Vector3(1.0, 4.0, 90.0), "WestBoundary")
	_add_world_boundary(Vector3(45.0, 2.0, 0), Vector3(1.0, 4.0, 90.0), "EastBoundary")
	# village path
	_box(self, "VillagePath", Vector3(0, 0.005, -5), Vector3(5.0, 0.035, 38), Color(0.72, 0.61, 0.43))
	_box(self, "FarmPath", Vector3(-7, 0.01, 7), Vector3(15, 0.04, 2.2), Color(0.68, 0.56, 0.39))
	_create_house(Vector3(0, 0, -13), "Your Farmhouse", Color(0.84, 0.72, 0.53))
	_create_house(Vector3(11, 0, -8), "Village Shop", Color(0.78, 0.55, 0.42))
	_create_tree(Vector3(-13, 0, -9))
	_create_tree(Vector3(-17, 0, -2))
	_create_tree(Vector3(16, 0, 2))
	_create_tree(Vector3(19, 0, -13))
	_create_tree(Vector3(-14, 0, 15))
	_create_tree(Vector3(15, 0, 15))
	for i in range(12):
		var x := -22.0 + float(i) * 4.0
		_create_tree(Vector3(x, 0, -24.0 - float(i % 3) * 2.0))
	# pond
	var pond := CylinderMesh.new()
	pond.top_radius = 4.0
	pond.bottom_radius = 4.0
	pond.height = 0.12
	var water := MeshInstance3D.new()
	water.mesh = pond
	water.material_override = _mat(Color(0.20, 0.55, 0.78, 0.88), 0.25)
	water.position = Vector3(13, 0.02, 10)
	add_child(water)
	# hidden shrine and treasure location in the north-east
	_box(self, "AncientShrine", Vector3(22, 0.7, -19), Vector3(2.4, 1.4, 2.4), Color(0.40, 0.38, 0.48))
	_sphere(self, "MoonstoneGlow", Vector3(22, 1.8, -19), 0.42, Color(0.35, 0.85, 1.0))
	# distant hills
	for i in range(8):
		var hill := _sphere(self, "Hill_%d" % i, Vector3(-30 + i * 9, -1.8, -35), 8.0, Color(0.26, 0.48, 0.31))
		hill.scale = Vector3(1.5, 0.55, 0.8)

func _add_world_boundary(pos: Vector3, size: Vector3, boundary_name: String) -> void:
	var body := StaticBody3D.new()
	body.name = boundary_name
	body.position = pos
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(shape_node)
	add_child(body)

func _create_v10_areas() -> void:
	# Festival square and a clearly marked mine entrance.
	_box(self, "FestivalSquare", Vector3(0, 0.025, -25), Vector3(15, 0.08, 8), Color(0.72, 0.57, 0.37))
	_box(self, "FestivalStage", Vector3(0, 0.45, -28), Vector3(7, 0.8, 2.2), Color(0.55, 0.25, 0.23))
	for i in range(5):
		var pennant := _box(self, "FestivalPennant_%d" % i, Vector3(-5.0 + float(i) * 2.5, 2.2, -29.2), Vector3(0.12, 2.4, 0.12), Color(0.35, 0.22, 0.14))
		_box(self, "FestivalFlag_%d" % i, pennant.position + Vector3(0.45, 0.65, 0), Vector3(0.9, 0.55, 0.08), [Color(0.95,0.35,0.35), Color(0.95,0.78,0.25), Color(0.35,0.75,0.45), Color(0.35,0.6,0.9), Color(0.8,0.5,0.9)][i])
	_box(self, "MineRockLeft", Vector3(-25, 1.4, -14), Vector3(2.0, 2.8, 1.2), Color(0.28, 0.29, 0.32))
	_box(self, "MineRockRight", Vector3(-20.5, 1.4, -14), Vector3(2.0, 2.8, 1.2), Color(0.28, 0.29, 0.32))
	_box(self, "MineLintel", Vector3(-22.75, 2.65, -14), Vector3(5.0, 0.65, 1.4), Color(0.24, 0.24, 0.28))
	_box(self, "MineDarkness", Vector3(-22.75, 1.15, -14.05), Vector3(2.8, 2.2, 0.12), Color(0.035, 0.04, 0.06))
	var mine_sign := Label3D.new()
	mine_sign.text = "MOON CAVE"
	mine_sign.position = Vector3(-22.75, 3.35, -14)
	mine_sign.font_size = 42
	add_child(mine_sign)
	# A small mine chamber is built deeper into the map; the player is moved here on entry.
	_box(self, "MineFloor", Vector3(-34, -0.005, -14), Vector3(22, 0.12, 18), Color(0.19, 0.19, 0.22))
	for x in [-44.0, -24.0]:
		_box(self, "MineWall_%s" % str(x), Vector3(x, 2.0, -14), Vector3(1.0, 4.0, 18), Color(0.25, 0.24, 0.27))
	for z in [-23.0, -5.0]:
		_box(self, "MineBackWall_%s" % str(z), Vector3(-34, 2.0, z), Vector3(20, 4.0, 1.0), Color(0.25, 0.24, 0.27))
	monster_node = Node3D.new()
	monster_node.name = "CaveGuardian"
	monster_node.position = Vector3(-34, 0, -14)
	add_child(monster_node)
	_sphere(monster_node, "GuardianBody", Vector3(0, 1.0, 0), 0.85, Color(0.28, 0.16, 0.36))
	_sphere(monster_node, "GuardianEyeL", Vector3(-0.3, 1.2, 0.68), 0.13, Color(1.0, 0.2, 0.15))
	_sphere(monster_node, "GuardianEyeR", Vector3(0.3, 1.2, 0.68), 0.13, Color(1.0, 0.2, 0.15))
	_sphere(self, "CaveTreasureGlow", Vector3(-40, 0.8, -14), 0.65, Color(0.95, 0.78, 0.18))
	_box(self, "CaveTreasureChest", Vector3(-40, 0.35, -14), Vector3(1.2, 0.7, 0.85), Color(0.48, 0.25, 0.09))

func _create_v11_boss() -> void:
	boss_node = Node3D.new()
	boss_node.name = "AncientMoonWarden"
	boss_node.position = Vector3(-39.0, 0.0, -18.0)
	add_child(boss_node)
	_sphere(boss_node, "WardenBody", Vector3(0, 1.15, 0), 1.0, Color(0.12, 0.22, 0.42))
	_sphere(boss_node, "WardenCrown", Vector3(0, 2.05, 0), 0.42, Color(0.28, 0.82, 0.95))
	_sphere(boss_node, "WardenEyeL", Vector3(-0.32, 1.35, 0.82), 0.14, Color(1.0, 0.25, 0.12))
	_sphere(boss_node, "WardenEyeR", Vector3(0.32, 1.35, 0.82), 0.14, Color(1.0, 0.25, 0.12))
	boss_node.visible = false
	_box(self, "DungeonStairMarker", Vector3(-30.0, 0.12, -20.0), Vector3(2.0, 0.18, 1.4), Color(0.25, 0.62, 0.72))
	var stair_label := Label3D.new()
	stair_label.text = "DEEPER LEVELS"
	stair_label.position = Vector3(-30.0, 1.0, -20.0)
	stair_label.font_size = 30
	add_child(stair_label)

func _enter_mine() -> void:
	var inside_mine := player.global_position.x < -23.5 and player.global_position.x > -45.0 and player.global_position.z < -5.0 and player.global_position.z > -23.0
	if inside_mine:
		player.global_position = Vector3(-18, 0.2, -14)
		_show_message("Kamu keluar dari Moon Cave.")
	elif player.global_position.distance_to(Vector3(-22.75, 0, -14)) <= 7.0:
		mine_unlocked = true
		player.global_position = Vector3(-30, 0.2, -14)
		_show_message("Kamu memasuki Moon Cave! Hadapi penjaga gua dan cari peti harta.")
	else:
		_show_message("Cari pintu Moon Cave di sebelah barat laut desa.")
	_update_hud()

func _update_combat(delta: float) -> void:
	if dodge_time_left > 0.0:
		dodge_time_left = maxf(0.0, dodge_time_left - delta)
	var in_mine := mine_unlocked and player.global_position.x < -23.5 and player.global_position.x > -45.0 and player.global_position.z < -5.0 and player.global_position.z > -23.0
	if not in_mine or player_health <= 0.0:
		enemy_attack_clock = 0.0
		boss_attack_clock = 0.0
		return
	if monster_hp > 0 and player.global_position.distance_to(Vector3(-34, 0, -14)) <= 4.5:
		enemy_attack_clock += delta
		if enemy_attack_clock >= 3.0:
			enemy_attack_clock = 0.0
			_apply_enemy_damage(8.0, "Cave Guardian")
	if dungeon_floor >= 3 and not boss_defeated and boss_node.visible and player.global_position.distance_to(boss_node.global_position) <= 5.5:
		boss_attack_clock += delta
		if boss_attack_clock >= 2.5:
			boss_attack_clock = 0.0
			_apply_enemy_damage(12.0, "Ancient Moon Warden")

func _apply_enemy_damage(amount: float, enemy_name: String) -> void:
	if dodge_time_left > 0.0:
		_show_message("Dodge berhasil! Serangan %s dihindari." % enemy_name)
		return
	var reduced := amount * (1.0 - float(armor_level) * 0.15)
	player_health = maxf(0.0, player_health - reduced)
	if player_health <= 0.0:
		player_health = 35.0
		player.global_position = Vector3(-18.0, 0.2, -14.0)
		stamina = maxf(20.0, stamina)
		_show_message("Kamu pingsan dan diselamatkan di pintu gua. HP pulih sebagian.")
	else:
		_show_message("%s menyerang! HP -%d." % [enemy_name, int(reduced)])
	_update_hud()

func _dodge_attack() -> void:
	if stamina < 8.0:
		_show_message("Energi tidak cukup untuk menghindar.")
		return
	stamina -= 8.0
	dodge_time_left = 1.2
	_show_message("Bersiap menghindar! Kebal serangan selama sesaat.")
	_update_hud()

func _use_potion() -> void:
	var count := int(inventory.get("Health Potion", 0))
	if count <= 0:
		_show_message("Tidak ada Health Potion. Potion bisa ditemukan di peti dungeon.")
		return
	if player_health >= 100.0:
		_show_message("HP masih penuh.")
		return
	inventory["Health Potion"] = count - 1
	player_health = minf(100.0, player_health + 40.0)
	_show_message("Health Potion digunakan. HP +40.")
	_update_hud()

func _fight_monster() -> void:
	if not mine_unlocked or player.global_position.distance_to(Vector3(-34, 0, -14)) > 5.0:
		_show_message("Kamu harus berada dekat penjaga di dalam Moon Cave.")
		return
	if monster_hp > 0:
		monster_hp -= 1
		stamina = maxf(0.0, stamina - 5.0)
		if monster_hp <= 0:
			if is_instance_valid(monster_node): monster_node.visible = false
			inventory["Moon Crystal"] = int(inventory.get("Moon Crystal", 0)) + 1
			_show_message("Penjaga gua dikalahkan! Kamu memperoleh Moon Crystal.")
		else:
			_show_message("Serangan mengenai penjaga! Sisa kekuatan: %d. Energi -5." % monster_hp)
	else:
		_show_message("Penjaga sudah dikalahkan. Jalan menuju peti terbuka!")
	_update_hud()

func _dungeon_action() -> void:
	if not mine_unlocked:
		_enter_mine()
		return
	if player.global_position.distance_to(Vector3(-30, 0, -20)) > 5.0 and player.global_position.distance_to(Vector3(-34, 0, -14)) > 12.0:
		_show_message("Pergi ke penanda tangga biru di dalam Moon Cave.")
		return
	if monster_hp > 0:
		_show_message("Kalahkan Cave Guardian di lantai pertama sebelum turun lebih dalam.")
		return
	if dungeon_floor >= 3:
		if boss_defeated:
			_show_message("Kamu telah menaklukkan seluruh Moon Dungeon. Harta legendaris menjadi milikmu!")
		else:
			boss_node.visible = true
			_show_message("Lantai 3 terbuka! Ancient Moon Warden menantimu. Tekan BOSS untuk bertarung.")
		return
	dungeon_floor += 1
	stamina = maxf(0.0, stamina - 8.0)
	var reward := "Moon Ore" if dungeon_floor == 2 else "Star Ore"
	inventory[reward] = int(inventory.get(reward, 0)) + 2
	_show_message("Turun ke Dungeon lantai %d! Menemukan 2 %s. Energi -8." % [dungeon_floor, reward])
	if dungeon_floor == 3:
		boss_node.visible = true
	_update_hud()

func _fight_boss() -> void:
	if boss_defeated:
		_show_message("Ancient Moon Warden telah dikalahkan.")
		return
	if dungeon_floor < 3 or not boss_node.visible:
		_show_message("Buka Dungeon lantai 3 terlebih dahulu.")
		return
	if player.global_position.distance_to(boss_node.global_position) > 6.0:
		_show_message("Dekati Ancient Moon Warden untuk menyerang.")
		return
	var damage := 1 + weapon_level
	boss_hp = maxi(0, boss_hp - damage)
	var stamina_cost := maxi(2, 8 - armor_level * 2)
	stamina = maxf(0.0, stamina - float(stamina_cost))
	if boss_hp <= 0:
		boss_defeated = true
		boss_node.visible = false
		legendary_blade_found = true
		inventory["Moonlight Blade"] = int(inventory.get("Moonlight Blade", 0)) + 1
		inventory["Crystal of Life"] = int(inventory.get("Crystal of Life", 0)) + 1
		money += 500
		_show_message("BOSS DEFEATED! Moonlight Blade, Crystal of Life, and $500 obtained!")
	else:
		_show_message("Boss terkena %d damage. HP boss: %d/12. Energi -%d." % [damage, boss_hp, stamina_cost])
	_update_hud()

func _buy_equipment() -> void:
	if player.global_position.distance_to(Vector3(11, 0, -8)) > 9.0:
		_show_message("Peralatan tempur dijual di toko desa.")
		return
	if weapon_level < 2 and money >= 180:
		money -= 180
		weapon_level += 1
		_show_message("Senjata ditingkatkan ke level %d. Damage +1." % weapon_level)
	elif armor_level < 2 and money >= 150:
		money -= 150
		armor_level += 1
		_show_message("Armor ditingkatkan ke level %d. Biaya energi bertarung berkurang." % armor_level)
	else:
		_show_message("Uang kurang atau semua perlengkapan sudah maksimal. Senjata $180, armor $150.")
	_update_hud()

func _play_festival() -> void:
	if not festival_unlocked:
		_show_message("Festival is held on day 15 of each season. Check the village calendar!")
		return
	if festival_reward_claimed:
		_show_message("You already received today's festival prize. Enjoy the celebration!")
		return
	if player.global_position.distance_to(Vector3(0, 0, -25)) > 12.0:
		_show_message("Come to the decorated village square to join the festival.")
		return
	festival_score += randi_range(1, 3)
	village_event_count += 1
	money += 100 + festival_score * 10
	inventory["Festival Flower"] = int(inventory.get("Festival Flower", 0)) + 1
	festival_reward_claimed = true
	_add_journal_entry("You joined the %s festival and earned a Festival Flower." % SEASONS[season_index])
	_show_message("Festival fun! Score %d. Prize: Festival Flower and festival coins!" % festival_score)
	_update_hud()
	_save_game()

func _create_house(pos: Vector3, label_text: String, wall_color: Color) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	if label_text == "Your Farmhouse":
		house_node = root
	_box(root, "Walls", Vector3(0, 1.35, 0), Vector3(6, 2.7, 5), wall_color)
	var house_body := StaticBody3D.new()
	house_body.position = Vector3(0, 1.35, 0)
	var house_collision := CollisionShape3D.new()
	var house_shape := BoxShape3D.new()
	house_shape.size = Vector3(6.0, 2.7, 5.0)
	house_collision.shape = house_shape
	house_body.add_child(house_collision)
	root.add_child(house_body)
	_box(root, "Roof", Vector3(0, 3.15, 0), Vector3(6.8, 0.45, 5.8), Color(0.48, 0.20, 0.17))
	_box(root, "Door", Vector3(0, 0.9, 2.53), Vector3(1.05, 1.8, 0.12), Color(0.28, 0.16, 0.09))
	_box(root, "WindowL", Vector3(-2.0, 1.65, 2.56), Vector3(0.95, 0.8, 0.12), Color(0.42, 0.75, 0.88))
	_box(root, "WindowR", Vector3(2.0, 1.65, 2.56), Vector3(0.95, 0.8, 0.12), Color(0.42, 0.75, 0.88))
	var label := Label3D.new()
	label.text = label_text
	label.position = Vector3(0, 4.0, 0)
	label.font_size = 48
	label.modulate = Color(1, 1, 1)
	root.add_child(label)

func _create_tree(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	_box(root, "Trunk", Vector3(0, 1.2, 0), Vector3(0.65, 2.4, 0.65), Color(0.34, 0.20, 0.10))
	var trunk_body := StaticBody3D.new()
	trunk_body.position = Vector3(0, 1.2, 0)
	var trunk_collision := CollisionShape3D.new()
	var trunk_shape := BoxShape3D.new()
	trunk_shape.size = Vector3(0.72, 2.4, 0.72)
	trunk_collision.shape = trunk_shape
	trunk_body.add_child(trunk_collision)
	root.add_child(trunk_body)
	_sphere(root, "Leaves", Vector3(0, 3.2, 0), 1.8, Color(0.18, 0.43, 0.20))
	_sphere(root, "LeavesTop", Vector3(0.25, 4.0, 0.05), 1.15, Color(0.25, 0.55, 0.24))

func _create_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Farmer"
	player.position = Vector3(0, 0.15, 4)
	add_child(player)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = 0.9
	player.add_child(collision)
	player_visual = Node3D.new()
	player.add_child(player_visual)
	player_head = _sphere(player_visual, "Head", Vector3(0, 1.55, 0), 0.36, Color(1.0, 0.78, 0.62))
	player_body = _box(player_visual, "Body", Vector3(0, 0.92, 0), Vector3(0.72, 0.85, 0.42), Color(0.25, 0.48, 0.82))
	_box(player_visual, "Hair", Vector3(0, 1.83, -0.03), Vector3(0.68, 0.24, 0.66), Color(0.20, 0.13, 0.09))
	_box(player_visual, "Legs", Vector3(0, 0.32, 0), Vector3(0.58, 0.55, 0.38), Color(0.25, 0.20, 0.16))
	camera = Camera3D.new()
	camera.position = Vector3(0, 5.2, 8.5)
	camera.rotation_degrees = Vector3(-24, 0, 0)
	camera.fov = 68.0
	camera.current = true
	player.add_child(camera)

func _move_player(delta: float) -> void:
	if not player: return
	var v := Vector2.ZERO
	v.x = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	v.y = Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	v += move_vector
	if v.length() > 1.0: v = v.normalized()
	var direction := Vector3(v.x, 0, v.y)
	var move_speed := 8.0 if mounted else 5.0
	player.velocity.x = direction.x * move_speed
	player.velocity.z = direction.z * move_speed
	player.velocity.y = -9.8
	if direction.length() > 0.1:
		player_visual.rotation.y = atan2(direction.x, direction.z)
		stamina = maxf(0.0, stamina - delta * 0.6)
	else:
		stamina = minf(100.0, stamina + delta * 0.8)

func _update_camera(delta: float) -> void:
	if camera and player:
		var target := Vector3(0, 5.2, 8.5)
		camera.position = camera.position.lerp(target, minf(1.0, delta * 4.0))

func _create_farm() -> void:
	var origin := Vector3(-9.0, 0.03, 4.0)
	for z in range(FARM_ROWS):
		for x in range(FARM_COLS):
			var index := z * FARM_COLS + x
			var pos := origin + Vector3(float(x) * TILE_SIZE, 0, float(z) * TILE_SIZE)
			var tile := _box(self, "FarmPlot_%d" % index, pos, Vector3(1.42, 0.12, 1.42), Color(0.39, 0.25, 0.13))
			plots.append({"position": pos, "state": "untilled", "watered": false, "growth": 0, "crop_type": "Turnip", "mesh": tile, "crop": null})
	# fence around garden
	for x in range(6):
		_box(self, "FenceFront", origin + Vector3(-0.8 + x * TILE_SIZE, 0.45, -0.95), Vector3(0.12, 0.9, 0.12), Color(0.48, 0.30, 0.16))
	for z in range(5):
		_box(self, "FenceSide", origin + Vector3(-0.8, 0.45, -0.95 + z * TILE_SIZE), Vector3(0.12, 0.9, 0.12), Color(0.48, 0.30, 0.16))

func _create_characters_and_animals() -> void:
	var npc := _make_person("Maya", Vector3(3, 0, -2), Color(0.88, 0.35, 0.55))
	npcs.append({"name": "Maya", "node": npc, "friendship": 0, "dialogue": "The village is beautiful today!"})
	var npc2 := _make_person("Bram", Vector3(8, 0, -3), Color(0.35, 0.65, 0.38))
	npcs.append({"name": "Bram", "node": npc2, "friendship": 0, "dialogue": "Need seeds? Visit my shop!"})
	var cow := _make_animal("Cow", Vector3(-4, 0, 13), Color(0.88, 0.86, 0.78))
	animals.append({"name": "Cow", "node": cow, "fed": false, "collected_today": false, "product": "Milk"})
	var chicken := _make_animal("Chicken", Vector3(-1, 0, 13), Color(0.96, 0.84, 0.48))
	animals.append({"name": "Chicken", "node": chicken, "fed": false, "collected_today": false, "product": "Egg"})
	var cow_two := _make_animal("Cow", Vector3(-5.8, 0, 13.8), Color(0.82, 0.82, 0.76))
	animals.append({"name": "Cow", "node": cow_two, "fed": false, "collected_today": false, "product": "Milk"})
	var chicken_two := _make_animal("Chicken", Vector3(0.8, 0, 13.8), Color(0.96, 0.78, 0.40))
	animals.append({"name": "Chicken", "node": chicken_two, "fed": false, "collected_today": false, "product": "Egg"})
	var goat := _make_animal("Goat", Vector3(-3.8, 0, 16.0), Color(0.78, 0.72, 0.60))
	animals.append({"name": "Goat", "node": goat, "fed": false, "collected_today": false, "product": "Goat Milk"})
	var sheep := _make_animal("Sheep", Vector3(-1.0, 0, 16.0), Color(0.92, 0.90, 0.82))
	animals.append({"name": "Sheep", "node": sheep, "fed": false, "collected_today": false, "product": "Wool"})
	horse_node = _make_animal("Spirit Horse", Vector3(-7, 0, 15), Color(0.48, 0.34, 0.27))
	horse_node.scale = Vector3(1.35, 1.15, 1.0)
	dog_node = _make_animal("Buddy", Vector3(-9, 0, 14), Color(0.78, 0.58, 0.32))
	dog_node.scale = Vector3(0.62, 0.62, 0.62)

func _create_v14_facilities() -> void:
	# Processing yard: three visible stations beside the farm plots.
	var cheese_station := _box(self, "CheeseMaker", Vector3(-1.8, 0.55, 7.8), Vector3(1.35, 1.1, 1.0), Color(0.70, 0.48, 0.25))
	var egg_station := _box(self, "PreservingTable", Vector3(0.0, 0.45, 7.8), Vector3(1.0, 0.9, 0.9), Color(0.58, 0.34, 0.22))
	var yarn_station := _box(self, "Loom", Vector3(1.7, 0.55, 7.8), Vector3(1.2, 1.1, 0.8), Color(0.48, 0.34, 0.25))
	for station in [cheese_station, egg_station, yarn_station]:
		machine_nodes.append(station)

func _process_goods() -> void:
	if player.global_position.distance_to(Vector3(-0.1, 0, 7.8)) > 7.0:
		_show_message("Go to the processing machines beside your farm.")
		return
	var made := 0
	if int(inventory.get("Milk", 0)) >= 2:
		inventory["Milk"] = int(inventory["Milk"]) - 2
		inventory["Cheese"] = int(inventory.get("Cheese", 0)) + 1
		made += 1
	if int(inventory.get("Goat Milk", 0)) >= 1 and int(inventory.get("Wild Herb", 0)) >= 1:
		inventory["Goat Milk"] = int(inventory["Goat Milk"]) - 1
		inventory["Wild Herb"] = int(inventory["Wild Herb"]) - 1
		inventory["Herb Butter"] = int(inventory.get("Herb Butter", 0)) + 1
		made += 1
	if int(inventory.get("Egg", 0)) >= 2:
		inventory["Egg"] = int(inventory["Egg"]) - 2
		inventory["Preserved Eggs"] = int(inventory.get("Preserved Eggs", 0)) + 1
		made += 1
	if int(inventory.get("Wool", 0)) >= 2:
		inventory["Wool"] = int(inventory["Wool"]) - 2
		inventory["Yarn"] = int(inventory.get("Yarn", 0)) + 1
		made += 1
	if int(inventory.get("Turnip", 0)) >= 3:
		inventory["Turnip"] = int(inventory["Turnip"]) - 3
		inventory["Turnip Jam"] = int(inventory.get("Turnip Jam", 0)) + 1
		made += 1
	if made > 0:
		processing_batches += made
		_show_message("Processing complete: %d product batch(es) created!" % made)
	else:
		_show_message("Recipes: 2 Milk=Cheese; Goat Milk+Herb=Herb Butter; 2 Eggs=Preserved Eggs; 2 Wool=Yarn; 3 Turnips=Turnip Jam.")
	_update_hud()
	_save_game()

func _breed_animals() -> void:
	if player.global_position.distance_to(Vector3(-3.0, 0, 14.5)) > 6.0:
		_show_message("Visit the barn area to breed animals.")
		return
	var counts: Dictionary = {}
	for animal in animals:
		var kind := str(animal.get("name", ""))
		counts[kind] = int(counts.get(kind, 0)) + 1
	var eligible := ""
	for kind in ["Cow", "Chicken", "Goat", "Sheep"]:
		if int(counts.get(kind, 0)) >= 2:
			eligible = kind
			break
	if eligible == "":
		_show_message("You need two animals of the same kind in the barn area.")
		return
	if int(inventory.get("Animal Feed", 0)) < 1:
		_show_message("You need Animal Feed. Buy feed at the village shop.")
		return
	inventory["Animal Feed"] = int(inventory["Animal Feed"]) - 1
	var product := "Milk" if eligible == "Cow" else ("Egg" if eligible == "Chicken" else ("Goat Milk" if eligible == "Goat" else "Wool"))
	var color := Color(0.86, 0.84, 0.78) if eligible == "Cow" else (Color(0.96, 0.82, 0.45) if eligible == "Chicken" else (Color(0.78, 0.72, 0.60) if eligible == "Goat" else Color(0.92, 0.90, 0.82)))
	var baby := _make_animal("Baby " + eligible, Vector3(-3.0 + randf_range(-1.5, 1.5), 0, 15.0 + randf_range(-1.0, 1.0)), color)
	baby.scale = Vector3(0.55, 0.55, 0.55)
	animals.append({"name": eligible, "node": baby, "fed": false, "collected_today": false, "product": product, "baby": true})
	breeding_count += 1
	animal_births += 1
	_add_journal_entry("A baby %s was born on your farm." % eligible)
	_show_message("A baby %s joined your farm!" % eligible)
	_update_hud()
	_save_game()

func _upgrade_homestead() -> void:
	if farm_level >= 3:
		_show_message("Your farmhouse and farmyard are fully upgraded!")
		return
	var wood_cost := 12 * farm_level
	var stone_cost := 8 * farm_level
	if int(inventory.get("Wood", 0)) < wood_cost or int(inventory.get("Stone", 0)) < stone_cost:
		_show_message("Homestead upgrade needs %d Wood and %d Stone. Explore to collect materials." % [wood_cost, stone_cost])
		return
	inventory["Wood"] = int(inventory.get("Wood", 0)) - wood_cost
	inventory["Stone"] = int(inventory.get("Stone", 0)) - stone_cost
	farm_level += 1
	if is_instance_valid(house_node):
		house_node.scale += Vector3(0.08, 0.06, 0.08)
	stamina = minf(100.0, stamina + 15.0)
	_add_journal_entry("Homestead upgraded to level %d." % farm_level)
	_show_message("Homestead upgraded to level %d! Energy +15." % farm_level)
	_update_hud()
	_save_game()

func _make_person(label_text: String, pos: Vector3, color: Color) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	_sphere(root, "Head", Vector3(0, 1.45, 0), 0.32, Color(1, 0.78, 0.63))
	_box(root, "Body", Vector3(0, 0.85, 0), Vector3(0.65, 0.85, 0.4), color)
	var label := Label3D.new()
	label.text = label_text
	label.position.y = 2.05
	label.font_size = 42
	root.add_child(label)
	return root

func _make_animal(label_text: String, pos: Vector3, color: Color) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	_box(root, "Body", Vector3(0, 0.65, 0), Vector3(1.25, 0.85, 0.75), color)
	_sphere(root, "Head", Vector3(0.68, 1.0, 0.12), 0.34, color)
	var label := Label3D.new()
	label.text = label_text
	label.position.y = 1.65
	label.font_size = 36
	root.add_child(label)
	return root

func _create_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(14, 12)
	panel.size = Vector2(410, 104)
	layer.add_child(panel)
	var vbox := VBoxContainer.new()
	panel.add_child(vbox)
	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 20)
	vbox.add_child(hud_label)
	tool_label = Label.new()
	tool_label.add_theme_font_size_override("font_size", 17)
	vbox.add_child(tool_label)
	inventory_label = Label.new()
	inventory_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(inventory_label)
	message_label = Label.new()
	message_label.position = Vector2(440, 20)
	message_label.size = Vector2(390, 60)
	message_label.add_theme_font_size_override("font_size", 20)
	message_label.add_theme_color_override("font_color", Color(1, 1, 0.78))
	layer.add_child(message_label)
	# Touch movement pad
	touch_controls = Control.new()
	touch_controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(touch_controls)
	_make_move_button(touch_controls, "▲", Vector2(90, -155), "move_forward")
	_make_move_button(touch_controls, "▼", Vector2(90, -45), "move_back")
	_make_move_button(touch_controls, "◀", Vector2(30, -100), "move_left")
	_make_move_button(touch_controls, "▶", Vector2(150, -100), "move_right")
	# Scrollable action bar: keeps every control reachable on narrow phone screens.
	var action_panel := PanelContainer.new()
	action_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	action_panel.position = Vector2(-12, -72)
	action_panel.size = Vector2(790, 62)
	action_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	touch_controls.add_child(action_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	action_panel.add_child(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	scroll.add_child(row)
	var actions := ["Hoe", "Water", "Seed", "Harvest", "Use", "Interact", "Gift", "Date", "Propose", "Wedding", "Bag", "Sell", "Explore", "Mine", "Fight", "Dodge", "Potion", "Festival", "Event", "Ring", "Shop", "Ride", "Save", "Load", "Sleep", "Dungeon", "Boss", "Weapon", "Process", "Breed", "Upgrade"]
	for action in actions:
		var b := Button.new()
		b.text = action
		b.custom_minimum_size = Vector2(82, 48)
		b.add_theme_font_size_override("font_size", 14)
		row.add_child(b)
		b.pressed.connect(_on_action_button.bind(action))
		action_buttons[action] = b

func _make_move_button(parent: Control, text_value: String, offset: Vector2, action: String) -> void:
	var b := Button.new()
	b.text = text_value
	b.size = Vector2(54, 54)
	b.position = Vector2(22, -205) + offset
	b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_KEEP_SIZE)
	b.add_theme_font_size_override("font_size", 22)
	parent.add_child(b)
	b.button_down.connect(func(): move_buttons[action] = true)
	b.button_up.connect(func(): move_buttons[action] = false)
	b.button_down.connect(_refresh_touch_vector)
	b.button_up.connect(_refresh_touch_vector)

func _refresh_touch_vector() -> void:
	move_vector = Vector2(float(move_buttons.get("move_right", false)) - float(move_buttons.get("move_left", false)), float(move_buttons.get("move_back", false)) - float(move_buttons.get("move_forward", false)))

func _toggle_horse() -> void:
	if not horse_node:
		_show_message("The horse is not available yet.")
		return
	if mounted:
		mounted = false
		player.position = horse_node.position + Vector3(1.5, 0, 0)
		_show_message("You dismounted the Spirit Horse.")
	else:
		if player.global_position.distance_to(horse_node.global_position) > 4.0:
			_show_message("Come closer to the Spirit Horse, then tap RIDE.")
			return
		mounted = true
		_show_message("Mounted! Use the movement pad to ride across the valley.")

func _update_companions(delta: float) -> void:
	if dog_node and player and not mounted:
		var target := player.global_position + Vector3(-1.35, 0, 1.15)
		var distance := dog_node.global_position.distance_to(target)
		if distance > dog_follow_distance:
			dog_node.global_position = dog_node.global_position.move_toward(target, delta * 3.2)
			dog_node.look_at(Vector3(player.global_position.x, dog_node.global_position.y, player.global_position.z), Vector3.UP)
	if mounted and horse_node:
		var behind := player.global_position + Vector3(0, -0.05, 0.35)
		horse_node.global_position = horse_node.global_position.lerp(behind, minf(1.0, delta * 10.0))
		horse_node.rotation.y = player.rotation.y

func _update_animations(delta: float) -> void:
	animation_clock += delta
	if player_body and player_head:
		var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.25
		player_body.position.y = 0.92 + (sin(animation_clock * 11.0) * 0.055 if moving else sin(animation_clock * 2.0) * 0.012)
		player_head.position.y = 1.55 + sin(animation_clock * 2.0) * 0.018
	if dog_node:
		dog_node.position.y = absf(sin(animation_clock * 8.0)) * 0.07
	if horse_node and not mounted:
		horse_node.position.y = absf(sin(animation_clock * 3.0)) * 0.025

func _update_hud() -> void:
	if not is_instance_valid(hud_label): return
	var hour := int(minute_of_day / 60)
	var minute := minute_of_day % 60
	var time_text := "%02d:%02d" % [hour, minute]
	hud_label.text = "Day %d  |  %s  |  %s  |  $%d  |  Energy %d  |  HP %d" % [day, SEASONS[season_index], time_text, money, int(stamina), int(player_health)]
	tool_label.text = "Tool: %s  •  Seed: %s" % [current_tool, selected_seed]
	var relationship_status := "Married" if maya_married else ("Engaged" if maya_engaged else ("Dating" if maya_dating else "Friends"))
	inventory_label.text = "Seeds %d  Turnips %d  Wood %d  Stone %d  | Farm Lv.%d  Animals %d  | Maya: %s %d/100" % [int(inventory.get("Turnip Seed", 0)), int(inventory.get("Turnip", 0)), int(inventory.get("Wood", 0)), int(inventory.get("Stone", 0)), farm_level, animals.size(), relationship_status, maya_romance]

func _show_message(text_value: String) -> void:
	message = text_value
	message_timer = 4.5
	if is_instance_valid(message_label): message_label.text = message

func _on_action_button(action: String) -> void:
	if action in TOOLS:
		current_tool = action
		if action == "Seed": _cycle_seed_selection()
		_show_message("Selected tool: %s. %s. Press USE near a plot." % [action, selected_seed])
	elif action == "Use": _use_tool()
	elif action == "Interact": _interact()
	elif action == "Gift": _give_maya_gift()
	elif action == "Date": _go_on_date()
	elif action == "Propose": _propose_to_maya()
	elif action == "Wedding": _hold_wedding()
	elif action == "Event": _check_village_event()
	elif action == "Ring": _buy_moonstone_ring()
	elif action == "Bag": _show_inventory()
	elif action == "Sell": _sell_goods()
	elif action == "Explore": _explore()
	elif action == "Mine": _enter_mine()
	elif action == "Fight": _fight_monster()
	elif action == "Dodge": _dodge_attack()
	elif action == "Potion": _use_potion()
	elif action == "Festival": _play_festival()
	elif action == "Dungeon": _dungeon_action()
	elif action == "Boss": _fight_boss()
	elif action == "Weapon": _buy_equipment()
	elif action == "Process": _process_goods()
	elif action == "Breed": _breed_animals()
	elif action == "Upgrade": _upgrade_homestead()
	elif action == "Shop": _visit_shop()
	elif action == "Ride": _toggle_horse()
	elif action == "Save": _save_game(); _show_message("Farm saved safely!")
	elif action == "Load": _load_game()
	elif action == "Sleep": _sleep()
	_update_hud()

func _update_npc_schedules(delta: float) -> void:
	# Simple daily routines: Maya visits the plaza in the morning and pond later;
	# Bram stays near his shop during business hours and rests in the evening.
	npc_schedule_clock += delta
	if npc_schedule_clock < 2.0:
		return
	npc_schedule_clock = 0.0
	var hour := int(minute_of_day / 60)
	for person in npcs:
		var target := Vector3(3, 0, -2)
		if person["name"] == "Maya":
			if hour >= 6 and hour < 11:
				target = Vector3(3, 0, -2)
			elif hour < 17:
				target = Vector3(10, 0, 8)
			else:
				target = Vector3(1, 0, -10)
		else:
			if hour >= 8 and hour < 18:
				target = Vector3(8, 0, -3)
			else:
				target = Vector3(12, 0, -11)
		var node: Node3D = person["node"]
		node.position = node.position.move_toward(target, 1.8)

func _give_maya_gift() -> void:
	var maya: Dictionary = {}
	for person in npcs:
		if person["name"] == "Maya":
			maya = person
			break
	if maya.is_empty() or player.global_position.distance_to(maya["node"].global_position) > 4.0:
		_show_message("Find Maya in the village before giving a gift.")
		return
	var gift_name := ""
	var gift_points := 0
	for candidate in ["Wild Herb", "Turnip", "Flower"]:
		if int(inventory.get(candidate, 0)) > 0:
			gift_name = candidate
			gift_points = 8 if candidate == "Flower" else (5 if candidate == "Wild Herb" else 3)
			break
	if gift_name == "":
		_show_message("Bring Maya a Wild Herb, Turnip, or Flower as a gift.")
		return
	inventory[gift_name] = int(inventory.get(gift_name, 0)) - 1
	maya_romance = mini(100, maya_romance + gift_points)
	for person in npcs:
		if person["name"] == "Maya":
			person["friendship"] = mini(100, int(person["friendship"]) + 3)
	_show_message("Maya loved the %s! Romance %d/100." % [gift_name, maya_romance])
	_update_hud()
	_save_game()

func _go_on_date() -> void:
	if maya_married:
		_show_message("You and Maya already share a home and life together.")
		return
	if maya_romance < 30:
		_show_message("Build your bond with Maya to at least 30/100 first.")
		return
	if money < 30:
		_show_message("A village date costs $30. Save a little more money.")
		return
	if player.global_position.distance_to(Vector3(0, 0, -25)) > 12.0:
		_show_message("Meet Maya at the festival square for your date.")
		return
	money -= 30
	maya_romance = mini(100, maya_romance + 10)
	dates_completed += 1
	maya_dating = true
	_add_journal_entry("A lovely date with Maya at the village square.")
	_show_message("Date complete! Maya's affection is now %d/100." % maya_romance)
	_update_hud()
	_save_game()

func _buy_moonstone_ring() -> void:
	if int(inventory.get("Moonstone Ring", 0)) > 0:
		_show_message("You already have a Moonstone Ring.")
		return
	if money < 300:
		_show_message("The Moonstone Ring costs $300 at the village shop.")
		return
	money -= 300
	inventory["Moonstone Ring"] = 1
	_show_message("Moonstone Ring purchased. Earn Maya's trust before proposing.")
	_update_hud()
	_save_game()

func _propose_to_maya() -> void:
	if maya_married or maya_engaged:
		_show_message("Your relationship has already reached this milestone.")
		return
	if maya_romance < 70 or int(inventory.get("Moonstone Ring", 0)) < 1:
		_show_message("Proposal requires 70/100 affection and a Moonstone Ring.")
		return
	if player.global_position.distance_to(Vector3(13, 0, 10)) > 8.0:
		_show_message("Take Maya to the pond for a heartfelt proposal.")
		return
	inventory["Moonstone Ring"] = 0
	maya_engaged = true
	maya_romance = mini(100, maya_romance + 5)
	_add_journal_entry("Maya accepted your proposal beside the pond.")
	_show_message("Maya said YES! A wedding can be held after more preparation.")
	_update_hud()
	_save_game()

func _hold_wedding() -> void:
	if not maya_engaged:
		_show_message("You need Maya's accepted proposal before the wedding.")
		return
	if maya_romance < 90 or money < 500:
		_show_message("Wedding needs 90/100 affection and $500 for the celebration.")
		return
	if player.global_position.distance_to(Vector3(0, 0, -25)) > 12.0:
		_show_message("The wedding ceremony takes place at the village festival square.")
		return
	money -= 500
	maya_married = true
	_add_journal_entry("You and Maya were married in a village celebration!")
	_show_message("Congratulations! You and Maya are married. Your new chapter begins!")
	_update_hud()
	_save_game()

func _check_village_event() -> void:
	if festival_unlocked and not festival_reward_claimed:
		_play_festival()
		return
	if event_journal.is_empty():
		_show_message("No special event recorded yet. Check the village square on day 15 of each season.")
	else:
		_show_message("Village journal: %s" % event_journal[event_journal.size() - 1])

func _add_journal_entry(entry: String) -> void:
	event_journal.append(entry)
	if event_journal.size() > 20:
		event_journal.pop_front()

func _visit_shop() -> void:
	if player.global_position.distance_to(Vector3(11, 0, -8)) > 7.0:
		_show_message("Visit Bram's village shop near the red-roofed building.")
		return
	if money >= 120:
		money -= 120
		for seed_name in ["Turnip Seed", "Carrot Seed", "Potato Seed", "Strawberry Seed"]:
			inventory[seed_name] = int(inventory.get(seed_name, 0)) + (3 if seed_name != "Strawberry Seed" else 2)
		inventory["Animal Feed"] = int(inventory.get("Animal Feed", 0)) + 4
		_show_message("Seed bundle and 4 Animal Feed purchased for $120!")
	else:
		_show_message("You need $120 for the mixed seed and animal-feed bundle.")
	_update_hud()

func _cycle_seed_selection() -> void:
	var available := ["Turnip Seed", "Carrot Seed", "Potato Seed", "Strawberry Seed"]
	var start_index := available.find(selected_seed)
	for offset in range(1, available.size() + 1):
		var candidate: String = available[(start_index + offset) % available.size()]
		if int(inventory.get(candidate, 0)) > 0:
			selected_seed = candidate
			return
	_show_message("No other seeds available. Visit Bram's shop for a seed pack.")

func _nearest_plot_index() -> int:
	var best := -1
	var best_dist := 2.5
	for i in range(plots.size()):
		var d: float = player.global_position.distance_to(plots[i]["position"])
		if d < best_dist:
			best_dist = d
			best = i
	return best

func _use_tool() -> void:
	var idx := _nearest_plot_index()
	if idx < 0:
		_show_message("Move closer to a farm plot.")
		return
	var plot: Dictionary = plots[idx]
	match current_tool:
		"Hoe":
			if stamina < 3: _show_message("You are too tired."); return
			if plot["state"] == "untilled":
				plot["state"] = "tilled"
				plot["mesh"].material_override = _mat(Color(0.25, 0.14, 0.08))
				stamina -= 3
				_show_message("Soil prepared! Select Seed to plant.")
			else: _show_message("This soil is already prepared.")
		"Seed":
			if plot["state"] == "tilled" and int(inventory.get(selected_seed, 0)) > 0:
				inventory[selected_seed] -= 1
				plot["state"] = "planted"
				plot["growth"] = 0
				plot["crop_type"] = selected_seed.replace(" Seed", "")
				var sprout_color := Color(0.26, 0.68, 0.25) if plot["crop_type"] != "Strawberry" else Color(0.22, 0.62, 0.25)
				plot["crop"] = _sphere(self, str(plot["crop_type"]) + "Sprout", plot["position"] + Vector3(0, 0.35, 0), 0.22, sprout_color)
				_show_message("%s planted. Water it each day to help it grow!" % plot["crop_type"])
			else: _show_message("Till the soil first or get more seeds.")
		"Water":
			if plot["state"] == "planted" or plot["state"] == "growing":
				plot["watered"] = true
				plot["mesh"].material_override = _mat(Color(0.20, 0.16, 0.12))
				stamina = maxf(0, stamina - 1)
				_show_message("Crop watered!")
			else: _show_message("Nothing planted here yet.")
		"Harvest":
			if plot["state"] == "ready":
				var harvested_crop := str(plot.get("crop_type", "Turnip"))
				inventory[harvested_crop] = int(inventory.get(harvested_crop, 0)) + 1
				if is_instance_valid(plot["crop"]): plot["crop"].queue_free()
				plot["crop"] = null
				plot["state"] = "tilled"
				plot["growth"] = 0
				plot["watered"] = false
				plot["mesh"].material_override = _mat(Color(0.25, 0.14, 0.08))
				_show_message("%s harvested! Check your bag." % harvested_crop)
			else: _show_message("This crop is not ready yet.")
	_update_hud()

func _interact() -> void:
	if mine_unlocked and player.global_position.distance_to(Vector3(-40, 0, -14)) < 3.0:
		if monster_hp > 0:
			_show_message("Peti terkunci oleh aura penjaga gua. Kalahkan penjaganya dulu!")
		elif not treasure_claimed:
			treasure_claimed = true
			inventory["Ancient Treasure"] = int(inventory.get("Ancient Treasure", 0)) + 1
			money += 250
			_show_message("Harta kuno ditemukan! +$250 dan Ancient Treasure.")
		else:
			_show_message("Peti harta sudah kosong.")
		_update_hud()
		return
	for person in npcs:
		if player.global_position.distance_to(person["node"].global_position) < 3.0:
			person["friendship"] += 1
			if person["name"] == "Maya":
				maya_romance = mini(100, maya_romance + 2)
				var social_text := "Maya trusts you more. Romance %d/100" % maya_romance if maya_romance >= 20 else "Maya: %s" % person["dialogue"]
				_show_message("%s (Friendship %d)" % [social_text, person["friendship"]])
			else:
				_show_message("%s: %s (Friendship %d)" % [person["name"], person["dialogue"], person["friendship"]])
			return
	for animal in animals:
		if player.global_position.distance_to(animal["node"].global_position) < 3.0:
			if not animal["fed"]:
				animal["fed"] = true
				_show_message("You cared for your %s. It is happy!" % animal["name"])
			elif not bool(animal.get("collected_today", false)):
				inventory[animal["product"]] = int(inventory.get(animal["product"], 0)) + 1
				animal["collected_today"] = true
				_show_message("Collected %s! Come back tomorrow for more." % animal["product"])
			else:
				_show_message("You already collected today's %s." % animal["product"])
			_update_hud()
			return
	if dog_node and player.global_position.distance_to(dog_node.global_position) < 2.5:
		_show_message("Buddy wags his tail and stays by your side!")
		return
	if player.global_position.distance_to(Vector3(13, 0, 10)) < 5.0:
		inventory["Wild Herb"] = int(inventory.get("Wild Herb", 0)) + 1
		_show_message("You gathered a wild herb near the pond.")
		_update_hud()
		return
	_show_message("Nothing nearby to interact with. Visit Maya, Bram, or the animals!")

func _sell_goods() -> void:
	var sold := 0
	for item in ["Turnip", "Carrot", "Potato", "Strawberry", "Milk", "Egg", "Wild Herb", "Goat Milk", "Wool", "Cheese", "Herb Butter", "Preserved Eggs", "Yarn", "Turnip Jam"]:
		var count := int(inventory.get(item, 0))
		var price := 35 if item == "Turnip" else (30 if item == "Carrot" else (40 if item == "Potato" else (65 if item == "Strawberry" else (55 if item in ["Milk", "Goat Milk"] else (25 if item == "Egg" else (30 if item == "Wild Herb" else (90 if item == "Cheese" else (75 if item == "Herb Butter" else (45 if item == "Preserved Eggs" else (65 if item == "Yarn" else (110 if item == "Turnip Jam" else 40)))))))))))
		if count > 0:
			money += count * price
			sold += count
			inventory[item] = 0
	if sold > 0:
		_show_message("Sold %d goods. Your money is now $%d." % [sold, money])
	else:
		_show_message("Your bag has no produce to sell yet.")
	_update_hud()

func _explore() -> void:
	var p := player.global_position
	if p.distance_to(Vector3(22, 0, -19)) < 5.0:
		if not secrets_found.has("Moonstone"):
			secrets_found.append("Moonstone")
			inventory["Golden Relic"] = int(inventory.get("Golden Relic", 0)) + 1
			inventory["Health Potion"] = int(inventory.get("Health Potion", 0)) + 2
			_show_message("SECRET FOUND: Moonstone Relic! A rare treasure for your collection.")
		else:
			_show_message("The old shrine is quiet. You already found its treasure.")
	elif p.distance_to(Vector3(13, 0, 10)) < 6.0:
		inventory["Wild Herb"] = int(inventory.get("Wild Herb", 0)) + 1
		_show_message("Gathered a wild herb by the pond.")
	else:
		var rewards := ["Wood", "Stone"]
		var reward: String = rewards[randi_range(0, rewards.size() - 1)]
		inventory[reward] = int(inventory.get(reward, 0)) + 1
		_show_message("Exploration find: %s! Search the old shrine in the north-east for a rare relic." % reward)
	_update_hud()

func _show_inventory() -> void:
	var parts: Array[String] = []
	for key in inventory.keys(): parts.append("%s: %d" % [key, inventory[key]])
	_show_message("BAG — " + " | ".join(parts))

func _sleep() -> void:
	minute_of_day = 360
	day += 1
	stamina = 100.0
	_on_new_day()
	_show_message("A new day begins. Energy restored!")
	_update_hud()
	_save_game()

func _on_new_day() -> void:
	if day > 28:
		day = 1
		season_index = (season_index + 1) % 4
		_show_message("A new season has arrived: %s!" % SEASONS[season_index])
	for plot in plots:
		if plot["state"] == "planted" or plot["state"] == "growing":
			if plot["watered"]:
				plot["growth"] += 1
				var crop_days := 5 if str(plot.get("crop_type", "Turnip")) == "Strawberry" else (4 if str(plot.get("crop_type", "Turnip")) == "Potato" else 3)
				plot["state"] = "ready" if plot["growth"] >= crop_days else "growing"
				if plot["crop"] and is_instance_valid(plot["crop"]):
					plot["crop"].scale = Vector3.ONE * (0.8 + float(plot["growth"]) * 0.45)
					if plot["state"] == "ready": plot["crop"].material_override = _mat(Color(0.72, 0.25, 0.65))
			plot["watered"] = false
	for animal in animals:
		animal["fed"] = false
		animal["collected_today"] = false
	event_done_today = false
	random_event_checked_today = false
	festival_reward_claimed = false
	if day == 15:
		festival_unlocked = true
		_add_journal_entry("%s Festival day is here! Visit the village square." % SEASONS[season_index])
		_show_message("%s Festival today! Visit the village square." % SEASONS[season_index])
	else:
		festival_unlocked = false
		if randi_range(1, 100) <= 18:
			var event_roll := randi_range(0, 2)
			if event_roll == 0:
				money += 35
				_add_journal_entry("A traveler paid you $35 for helping repair a cart.")
				_show_message("Village event: you helped a traveler and earned $35!")
			elif event_roll == 1:
				inventory["Wild Herb"] = int(inventory.get("Wild Herb", 0)) + 2
				_add_journal_entry("Maya left two Wild Herbs as a thoughtful surprise.")
				_show_message("A surprise from Maya: 2 Wild Herbs!")
			else:
				stamina = minf(100.0, stamina + 25.0)
				_add_journal_entry("A peaceful village morning restored your energy.")
				_show_message("Village event: a peaceful morning restored 25 energy!")
	_save_game()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E: _interact()
		elif event.keycode == KEY_SPACE: _use_tool()
		elif event.keycode == KEY_I: _show_inventory()
		elif event.keycode == KEY_1: current_tool = "Hoe"
		elif event.keycode == KEY_2: current_tool = "Water"
		elif event.keycode == KEY_3: current_tool = "Seed"
		elif event.keycode == KEY_4: current_tool = "Harvest"
		_update_hud()

func _notification(what: int) -> void:
	# Android may suspend or terminate the app without sending a desktop close request.
	# Save immediately when the OS moves the application to the background.
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		# Reset the timer so a resumed app does not immediately perform a duplicate autosave.
		autosave_accumulator = 0.0

func _exit_tree() -> void:
	# Final best-effort save when the main scene is removed.
	if is_instance_valid(player):
		_save_game()

func _save_game() -> void:
	# Periodic autosaves protect progress if Android closes the app unexpectedly.
	var plot_saves: Array = []
	for plot in plots:
		plot_saves.append({"state": plot["state"], "watered": plot["watered"], "growth": plot["growth"], "crop_type": plot.get("crop_type", "Turnip")})
	var animal_saves: Array = []
	for animal in animals:
		animal_saves.append({"fed": animal["fed"], "collected_today": animal.get("collected_today", false), "name": animal.get("name", ""), "baby": animal.get("baby", false)})
	var friendship_saves: Array = []
	for person in npcs:
		friendship_saves.append({"friendship": person["friendship"]})
	var saved_player_position: Array = [0.0, 0.15, 4.0]
	if is_instance_valid(player):
		saved_player_position = [player.global_position.x, player.global_position.y, player.global_position.z]
	var data := {"save_version": 7, "player_position": saved_player_position, "current_tool": current_tool, "selected_seed": selected_seed, "farm_level": farm_level, "processing_batches": processing_batches, "breeding_count": breeding_count, "animal_births": animal_births, "player_health": player_health, "dungeon_floor": dungeon_floor, "boss_hp": boss_hp, "boss_defeated": boss_defeated, "weapon_level": weapon_level, "armor_level": armor_level, "legendary_blade_found": legendary_blade_found, "mine_unlocked": mine_unlocked, "monster_hp": monster_hp, "treasure_claimed": treasure_claimed, "festival_score": festival_score, "maya_romance": maya_romance, "maya_dating": maya_dating, "maya_engaged": maya_engaged, "maya_married": maya_married, "dates_completed": dates_completed, "village_event_count": village_event_count, "event_journal": event_journal, "festival_reward_claimed": festival_reward_claimed, "mounted": mounted, "day": day, "season": season_index, "minute": minute_of_day, "money": money, "stamina": stamina, "inventory": inventory, "secrets": secrets_found, "plots": plot_saves, "animals": animal_saves, "friendships": friendship_saves}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
		file.flush()
		file.close()
	else:
		push_warning("Could not write save file: %s" % SAVE_PATH)

func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		_show_message("No save found yet.")
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		_show_message("Could not open the save file. A fresh game will start.")
		push_warning("Could not read save file: %s" % SAVE_PATH)
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		_show_message("Save data is damaged. A fresh game will start; the old save was not overwritten.")
		push_warning("Invalid save data in %s" % SAVE_PATH)
		return
	if parsed is Dictionary:
		selected_seed = str(parsed.get("selected_seed", "Turnip Seed"))
		if selected_seed not in ["Turnip Seed", "Carrot Seed", "Potato Seed", "Strawberry Seed"]:
			selected_seed = "Turnip Seed"
		current_tool = str(parsed.get("current_tool", "Hoe"))
		if current_tool not in TOOLS:
			current_tool = "Hoe"
		var saved_player_position = parsed.get("player_position", [])
		if saved_player_position is Array and saved_player_position.size() == 3 and is_instance_valid(player):
			var px := clampf(float(saved_player_position[0]), -42.0, 42.0)
			var py := clampf(float(saved_player_position[1]), 0.1, 5.0)
			var pz := clampf(float(saved_player_position[2]), -42.0, 42.0)
			player.global_position = Vector3(px, py, pz)
		farm_level = clampi(int(parsed.get("farm_level", 1)), 1, 3)
		if is_instance_valid(house_node):
			house_node.scale = Vector3.ONE + Vector3(0.08, 0.06, 0.08) * float(farm_level - 1)
		processing_batches = maxi(0, int(parsed.get("processing_batches", 0)))
		breeding_count = maxi(0, int(parsed.get("breeding_count", 0)))
		animal_births = maxi(0, int(parsed.get("animal_births", 0)))
		player_health = clampf(float(parsed.get("player_health", 100.0)), 1.0, 100.0)
		mine_unlocked = bool(parsed.get("mine_unlocked", false))
		dungeon_floor = clampi(int(parsed.get("dungeon_floor", 1)), 1, 3)
		boss_hp = clampi(int(parsed.get("boss_hp", 12)), 0, 12)
		boss_defeated = bool(parsed.get("boss_defeated", false))
		weapon_level = clampi(int(parsed.get("weapon_level", 0)), 0, 2)
		armor_level = clampi(int(parsed.get("armor_level", 0)), 0, 2)
		legendary_blade_found = bool(parsed.get("legendary_blade_found", false))
		if is_instance_valid(boss_node): boss_node.visible = dungeon_floor >= 3 and not boss_defeated
		monster_hp = int(parsed.get("monster_hp", 3))
		treasure_claimed = bool(parsed.get("treasure_claimed", false))
		festival_score = int(parsed.get("festival_score", 0))
		if monster_hp <= 0 and is_instance_valid(monster_node): monster_node.visible = false
		maya_romance = clampi(int(parsed.get("maya_romance", 0)), 0, 100)
		maya_dating = bool(parsed.get("maya_dating", false))
		maya_engaged = bool(parsed.get("maya_engaged", false))
		maya_married = bool(parsed.get("maya_married", false))
		dates_completed = maxi(0, int(parsed.get("dates_completed", 0)))
		village_event_count = maxi(0, int(parsed.get("village_event_count", 0)))
		festival_reward_claimed = bool(parsed.get("festival_reward_claimed", false))
		var loaded_journal = parsed.get("event_journal", [])
		if loaded_journal is Array:
			event_journal.clear()
			for journal_entry in loaded_journal:
				if journal_entry is String:
					event_journal.append(journal_entry)
		festival_score = maxi(0, festival_score)
		monster_hp = clampi(monster_hp, 0, 3)
		mounted = false
		day = int(parsed.get("day", 1))
		season_index = clampi(int(parsed.get("season", 0)), 0, SEASONS.size() - 1)
		minute_of_day = clampi(int(parsed.get("minute", 390)), 360, 1439)
		day = clampi(day, 1, 28)
		festival_unlocked = day == 15
		money = maxi(0, int(parsed.get("money", 500)))
		stamina = clampf(float(parsed.get("stamina", 100)), 0.0, 100.0)
		var loaded_inventory = parsed.get("inventory", inventory)
		if loaded_inventory is Dictionary:
			# Keep only string item names and non-negative numeric quantities.
			var safe_inventory: Dictionary = {}
			for item_key in loaded_inventory.keys():
				var quantity = loaded_inventory[item_key]
				if item_key is String and (quantity is int or quantity is float):
					safe_inventory[item_key] = maxi(0, int(quantity))
			inventory = safe_inventory
		var loaded_secrets = parsed.get("secrets", [])
		if loaded_secrets is Array:
			secrets_found.clear()
			for secret in loaded_secrets:
				if secret is String and not secrets_found.has(secret):
					secrets_found.append(secret)
		var saved_plots = parsed.get("plots", [])
		if not (saved_plots is Array): saved_plots = []
		for i in range(mini(saved_plots.size(), plots.size())):
			if not (saved_plots[i] is Dictionary): continue
			var saved: Dictionary = saved_plots[i]
			var plot: Dictionary = plots[i]
			var saved_state := str(saved.get("state", "untilled"))
			if saved_state not in ["untilled", "tilled", "planted", "growing", "ready"]:
				saved_state = "untilled"
			plot["state"] = saved_state
			plot["watered"] = bool(saved.get("watered", false))
			plot["growth"] = clampi(int(saved.get("growth", 0)), 0, 5)
			var loaded_crop_type := str(saved.get("crop_type", "Turnip"))
			if loaded_crop_type not in ["Turnip", "Carrot", "Potato", "Strawberry"]:
				loaded_crop_type = "Turnip"
			plot["crop_type"] = loaded_crop_type
			if plot["state"] == "untilled":
				plot["mesh"].material_override = _mat(Color(0.39, 0.25, 0.13))
			elif plot["state"] == "tilled":
				plot["mesh"].material_override = _mat(Color(0.25, 0.14, 0.08))
			else:
				plot["mesh"].material_override = _mat(Color(0.20, 0.16, 0.12) if plot["watered"] else Color(0.25, 0.14, 0.08))
				if not is_instance_valid(plot["crop"]):
					plot["crop"] = _sphere(self, "RestoredCrop_%d" % i, plot["position"] + Vector3(0, 0.35, 0), 0.22, Color(0.26, 0.68, 0.25))
				plot["crop"].scale = Vector3.ONE * (0.8 + float(plot["growth"]) * 0.45)
				if plot["state"] == "ready": plot["crop"].material_override = _mat(Color(0.72, 0.25, 0.65))
		var saved_animals = parsed.get("animals", [])
		if saved_animals is Array:
			for i in range(mini(saved_animals.size(), animals.size())):
				if saved_animals[i] is Dictionary:
					animals[i]["fed"] = bool(saved_animals[i].get("fed", false))
					animals[i]["collected_today"] = bool(saved_animals[i].get("collected_today", false))
		if saved_animals is Array and saved_animals.size() > animals.size():
			for animal_index in range(animals.size(), saved_animals.size()):
				var saved_animal = saved_animals[animal_index]
				if not (saved_animal is Dictionary) or not bool(saved_animal.get("baby", false)):
					continue
				var kind := str(saved_animal.get("name", "Cow"))
				var product := "Milk" if kind == "Cow" else ("Egg" if kind == "Chicken" else ("Goat Milk" if kind == "Goat" else "Wool"))
				var animal_color := Color(0.86, 0.84, 0.78) if kind == "Cow" else (Color(0.96, 0.82, 0.45) if kind == "Chicken" else (Color(0.78, 0.72, 0.60) if kind == "Goat" else Color(0.92, 0.90, 0.82)))
				var baby_node := _make_animal("Baby " + kind, Vector3(-3.0 + randf_range(-2.0, 2.0), 0, 15.0 + randf_range(-1.5, 1.5)), animal_color)
				baby_node.scale = Vector3(0.55, 0.55, 0.55)
				animals.append({"name": kind, "node": baby_node, "fed": bool(saved_animal.get("fed", false)), "collected_today": bool(saved_animal.get("collected_today", false)), "product": product, "baby": true})
		var saved_friendships = parsed.get("friendships", [])
		if saved_friendships is Array:
			for i in range(mini(saved_friendships.size(), npcs.size())):
				if saved_friendships[i] is Dictionary:
					npcs[i]["friendship"] = int(saved_friendships[i].get("friendship", 0))
		_update_hud()
		_show_message("Saved farm loaded!")
