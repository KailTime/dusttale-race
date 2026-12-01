extends CanvasLayer
class_name BattleTransition

signal transition_completed

const SOUL_HUMAN = "res://sprites/player/Frisk/simple/soul_human.png"
const SOUL_SANS  = "res://sprites/player/Sans/simple/soul_sans.png"
const SOUL_ENEMY_DEFAULT = "res://sprites/enemies/enemy_souls.png"

# extra_enemies: more monsters that join the fight (nodes with enemy_resource) — several at once.
static func start_encounter(player_node: Node2D, enemy_node: Node2D, enemy_data: EnemyData, battle_scene_path: String = "res://scenes/battle/BattleCore.tscn", first_turn_key: String = "", extra_enemies: Array = []) -> void:
	if not is_instance_valid(player_node) or not is_instance_valid(enemy_node):
		return
		
	# Freeze player
	if "velocity" in player_node:
		player_node.velocity = Vector2.ZERO
	player_node.set_physics_process(false)
	
	if is_instance_valid(enemy_node):
		if "velocity" in enemy_node:
			enemy_node.velocity = Vector2.ZERO
		enemy_node.set_physics_process(false)
	
	var transition = BattleTransition.new()
	transition.layer = 95
	player_node.get_tree().root.add_child(transition)
	for e in extra_enemies:
		if "is_in_battle" in e:
			e.is_in_battle = true
	transition._extra = extra_enemies
	transition._run_sequence(player_node, enemy_node, enemy_data, battle_scene_path, first_turn_key)

var _extra: Array = []

func _run_sequence(player_node: Node2D, enemy_node: Node2D, enemy_data: EnemyData, battle_scene_path: String, first_turn_key: String = "") -> void:
	var vp = get_viewport()
	var cam = vp.get_camera_2d()
	
	# Calculate screen positions of player and enemy
	var p_screen_pos = player_node.get_global_transform_with_canvas().origin
	var e_screen_pos = enemy_node.get_global_transform_with_canvas().origin
	
	# Dim overlay
	var dim_rect = ColorRect.new()
	dim_rect.color = Color(0, 0, 0, 0)
	dim_rect.size = Vector2(1920, 1080)
	add_child(dim_rect)
	
	# Create Souls
	var is_human = true
	if is_instance_valid(player_node):
		if player_node.is_in_group("sans") or player_node.name.to_lower().contains("sans"):
			is_human = false
		elif player_node.is_in_group("human") or player_node.name.to_lower().contains("human"):
			is_human = true
		else:
			is_human = (GameManager.controlled_player == GameManager.PlayerType.HUMAN)
	else:
		is_human = (GameManager.controlled_player == GameManager.PlayerType.HUMAN)
	var p_soul_tex = load(SOUL_HUMAN if is_human else SOUL_SANS)
	var e_soul_tex = null
	if enemy_data and enemy_data.has_method("get_soul_texture"):
		e_soul_tex = enemy_data.get_soul_texture()
	elif enemy_data and "soul_texture" in enemy_data and enemy_data.soul_texture != null:
		e_soul_tex = enemy_data.soul_texture
	else:
		e_soul_tex = load(SOUL_ENEMY_DEFAULT)
	
	var p_soul = TextureRect.new()
	if is_human:
		var atlas = AtlasTexture.new()
		atlas.atlas = p_soul_tex
		atlas.region = Rect2(0, 0, 16, 16) # Frame 0: Red Determination Soul
		p_soul.texture = atlas
	else:
		p_soul.texture = p_soul_tex
	var p_pos = p_screen_pos - Vector2(10, 10)
	var e_pos = e_screen_pos - Vector2(10, 10)
	if p_pos.distance_to(e_pos) < 26.0:
		e_pos.y -= 28.0
		
	p_soul.position = p_pos
	p_soul.visible = false
	add_child(p_soul)
	
	var e_soul = TextureRect.new()
	if e_soul_tex and e_soul_tex.get_width() > e_soul_tex.get_height():
		var atlas = AtlasTexture.new()
		atlas.atlas = e_soul_tex
		var sz = e_soul_tex.get_height()
		atlas.region = Rect2(0, 0, sz, sz)
		e_soul.texture = atlas
	else:
		e_soul.texture = e_soul_tex
	e_soul.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	e_soul.size = Vector2(20, 20)
	e_soul.position = e_pos
	e_soul.visible = false
	add_child(e_soul)
	
	# Flash sequence (3 flashes)
	for i in range(3):
		dim_rect.color = Color(0, 0, 0, 0.85)
		p_soul.visible = true
		e_soul.visible = true
		await get_tree().create_timer(0.08).timeout
		
		dim_rect.color = Color(0, 0, 0, 0.2)
		p_soul.visible = false
		e_soul.visible = false
		await get_tree().create_timer(0.08).timeout
		
	# Final fade to full black
	dim_rect.color = Color(0, 0, 0, 1.0)
	p_soul.visible = true
	e_soul.visible = true
	await get_tree().create_timer(0.25).timeout
	
	# Load and instantiate battle scene
	var packed_scene = load(battle_scene_path) as PackedScene
	if not packed_scene:
		push_error("[BattleTransition] Cannot load battle scene: " + battle_scene_path)
		queue_free()
		_restore_overworld(player_node, enemy_node)
		return
		
	var battle_instance = packed_scene.instantiate()
	battle_instance.add_to_group("battle_core")
	
	var battle_layer = CanvasLayer.new()
	battle_layer.layer = 100
	battle_layer.add_to_group("battle_layer")
	battle_layer.add_child(battle_instance)
	get_tree().root.add_child(battle_layer)
	
	# Pass stats to battle instance
	var active_key = "human" if is_human else "sans"
	var p_stats = GameManager.world_state[active_key]
	if battle_instance.has_method("setup_battle"):
		battle_instance.setup_battle(p_stats, enemy_data, is_human, first_turn_key)
	elif battle_instance.has_method("setup"):
		battle_instance.setup(p_stats, enemy_data)
		
	# More monsters in the same fight.
	if battle_instance.has_method("add_foe") and "foes" in battle_instance and not battle_instance.foes.is_empty():
		battle_instance.foes[0]["node"] = enemy_node
		for e in _extra:
			if is_instance_valid(e) and e.get("enemy_resource"):
				battle_instance.add_foe(e.enemy_resource, e)

	# Story monsters may want to hook into their battle (e.g. the Froggit with the phone).
	if is_instance_valid(enemy_node) and enemy_node.has_method("on_battle_started"):
		enemy_node.on_battle_started(battle_instance, player_node)

	# Hide/free transition visual elements while battle runs
	dim_rect.queue_free()
	p_soul.queue_free()
	e_soul.queue_free()

	# Connect to battle finish
	if battle_instance.has_signal("battle_finished"):
		battle_instance.battle_finished.connect(func(outcome: String):
			if "foes" in battle_instance and battle_instance.foes.size() > 1:
				_on_group_battle_finished(battle_instance, player_node, battle_layer)
			else:
				_on_battle_finished(outcome, player_node, enemy_node, enemy_data, battle_layer)
		)
	else:
		battle_layer.tree_exited.connect(func():
			_restore_overworld(player_node, enemy_node)
			queue_free()
		)

func _on_battle_finished(outcome: String, player_node: Node2D, enemy_node: Node2D, enemy_data: EnemyData, battle_layer: CanvasLayer) -> void:
	var is_human = true
	if is_instance_valid(player_node):
		if player_node.is_in_group("sans") or player_node.name.to_lower().contains("sans"):
			is_human = false
		elif player_node.is_in_group("human") or player_node.name.to_lower().contains("human"):
			is_human = true
		else:
			is_human = (GameManager.controlled_player == GameManager.PlayerType.HUMAN)
	else:
		is_human = (GameManager.controlled_player == GameManager.PlayerType.HUMAN)
	var active_key = "human" if is_human else "sans"
	var world = player_node.get_tree().root.get_node_or_null("World") if is_instance_valid(player_node) else null
	
	match outcome:
		"win":
			# EXP and Gold are awarded and displayed directly in battle_core._win_battle
			if is_instance_valid(enemy_node):
				if enemy_node.is_in_group("players"):
					var def_key = "human" if enemy_node.is_in_group("human") else "sans"
					if world and world.has_method("respawn_player_at_start"):
						world.respawn_player_at_start(def_key)
				elif world and world.has_method("on_monster_defeated"):
					# Killed for good: becomes dust for both players.
					world.on_monster_defeated(enemy_node, active_key)
				elif enemy_node.has_method("on_defeated"):
					enemy_node.on_defeated()
				else:
					enemy_node.queue_free()
			if world and world.has_method("on_pvp_ended"):
				world.on_pvp_ended()
		"spare":
			if is_instance_valid(enemy_node):
				if enemy_node.has_method("on_spared"):
					enemy_node.on_spared()
			if world and world.has_method("on_pvp_ended"):
				world.on_pvp_ended()
		"flee":
			if world and world.has_method("on_pvp_fled"):
				world.on_pvp_fled()
			
	if is_instance_valid(battle_layer):
		battle_layer.queue_free()
		
	_restore_overworld(player_node, enemy_node)
	# The other player may have dusted this monster while we were fighting it.
	if world and world.has_method("refresh_monsters"):
		world.refresh_monsters()
	queue_free()

# Several monsters: each one gets its own end — dust, spared, or still standing (fled / lost).
func _on_group_battle_finished(battle: Node, player_node: Node2D, battle_layer: CanvasLayer) -> void:
	var key := "sans" if (is_instance_valid(player_node) and player_node.is_in_group("sans")) else "human"
	var world = get_tree().root.get_node_or_null("World")
	for f in battle.foes:
		var node = f.get("node")
		if not is_instance_valid(node):
			continue
		match f["state"]:
			"dead":
				if world and world.has_method("on_monster_defeated"):
					world.on_monster_defeated(node, key)
				else:
					node.queue_free()
			"spared":
				if node.has_method("on_spared"):
					node.on_spared()
	if is_instance_valid(battle_layer):
		battle_layer.queue_free()
	for f in battle.foes:
		var node = f.get("node")
		if is_instance_valid(node) and f["state"] == "in":
			_restore_overworld(player_node, node)
	_restore_overworld(player_node)
	if world and world.has_method("refresh_monsters"):
		world.refresh_monsters()
	queue_free()


func _restore_overworld(player_node: Node2D, enemy_node: Node2D = null) -> void:
	if is_instance_valid(player_node):
		player_node.set_physics_process(true)
	if is_instance_valid(enemy_node):
		enemy_node.set_physics_process(true)
		# Fled or interrupted: the monster must be fightable again.
		if "is_in_battle" in enemy_node:
			enemy_node.is_in_battle = false
		# A moment before it can start another fight (or come after the Human again).
		if "interaction_cooldown" in enemy_node:
			enemy_node.interaction_cooldown = maxf(enemy_node.interaction_cooldown, 3.0)
	var world = get_tree().root.get_node_or_null("World")
	if world and "pvp_battle_in_progress" in world:
		world.pvp_battle_in_progress = false
