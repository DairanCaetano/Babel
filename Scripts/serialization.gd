extends Node
class_name Serialization

var save_path: String = "user://save.dat"
var settings_path: String = "user://settings.dat"
var should_apply_save: bool = false

var settings_data: Dictionary = {
	"music_volume": 1.0,
	"sfx_volume": 1.0,
	"crt_filter_enabled": true,
	"window_mode": true,
	"language": "pt_BR"
}

# ✅ Estado atual do jogo. Sempre nasce dos valores padrão.
var game_data: Dictionary = _default_game_data()

# ✅ ÚNICA fonte dos valores padrão (usada no início, no load e no Novo Jogo)
# Toda chave nova que o jogo salvar deve ser adicionada aqui.
func _default_game_data() -> Dictionary:
	return {
		"intro_played": false,
		"has_axe": false,
		"has_spear": false,
		"has_chakram": false,
		"has_fire": false,
		"has_dagger": false,
		"has_whip": false,
		"has_great_axe": false,
		"has_dash": false,
		"has_hook": false,
		"has_wall_jump": false,
		"has_enemy_step": false,
		"has_speed_boost": false,
		"has_map": false,
		"has_fast_travel": false,   # viagem rápida (item Azazel_Fast_Travel)
		"fast_travel_points": {},   # save points já tocados: "cena|id" -> {cena, id, pos}
		"map_visited": {},   # mapa: salas visitadas por fase
		"map_revealed": {},  # mapa: pixels revelados por fase
		"position": Vector2.ZERO,
		"current_scene": "",
		"save_area_id": "",
		"spawn_point": "default",
		"inventory": [],
		"collected_items": [],
		"collected_archives": [],
		"collected_skills": [],
		"seen_boss_titles": [],   # chefes cujo nome já apareceu (cartão de apresentação)
		"destroyed_walls": [],
		"destroyed_objects": {},
		"defeated_bosses": [],
		"currencies": {"shards": 0},
		"equipments": {
			"weapon": {},
			"armor": {},
			"offhand": {},
			"consumable": {},
			"sacred": {}
		},
		# Bênção de Gavri'el (5º slot, só para sagrados)
		"sacred_slot_unlocked": false,
		"skills": {
			"dash": {},
			"hook": {},
			"wall_jump": {},
			"enemy_step": {},
			"speed_boost": {}
		},
		# Penas de Azazel
		"max_potions": 0,
		"current_potions": 0,
		# Status bônus
		"bonus_health_total": 0,
		"bonus_stamina_total": 0,
		"bonus_attack_total": 0,
		# Progresso de história
		"egito_intro_played": false,
		"samyaza_egito_met": false,
		"has_ceremonial_branch": false,
		"baal_berith_alliance": false,
		"has_joia_do_sol": false,
		"ra_alliance": false,
		# Legado (volume agora fica em settings.dat)
		"music_volume": 1.0,
		"sfx_volume": 1.0
	}

# ✅ Saves antigos: nomes "abilities" → "skills"
func _migrate_legacy_names() -> void:
	if game_data.has("collected_abilities"):
		if game_data["collected_skills"].is_empty() and game_data["collected_abilities"] is Array:
			game_data["collected_skills"] = game_data["collected_abilities"]
		game_data.erase("collected_abilities")
	
	# IDs padrão dos coletáveis de habilidade (ex.: "dash_ability" → "dash_skill")
	var collected: Array = game_data.get("collected_items", [])
	for i in collected.size():
		if collected[i] is String and collected[i].ends_with("_ability"):
			collected[i] = collected[i].trim_suffix("_ability") + "_skill"

# ✅ Lê um arquivo de save. Retorna {} se não existir ou estiver corrompido.
func _read_save_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var _file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if _file == null:
		return {}
	var data = _file.get_var()
	_file.close()
	if data is Dictionary:
		return data
	return {}


func save_data() -> void:
	"""Salva os dados no arquivo"""
	
	game_data["destroyed_objects"] = global.destroyed_objects
	game_data["defeated_bosses"] = global.defeated_bosses
	
	# ✅ SAVE SEGURO:
	# 1) grava num arquivo temporário
	# 2) confere se ele pode ser lido de volta
	# 3) guarda o save anterior como .bak
	# 4) troca o temporário pelo save principal
	# Se o jogo fechar no meio, o save antigo continua intacto.
	var tmp_path: String = save_path + ".tmp"
	var bak_path: String = save_path + ".bak"
	
	var _file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if _file == null:
		push_error("Falha ao abrir arquivo temporário para salvar: " + tmp_path)
		return
	_file.store_var(game_data)
	var write_error: Error = _file.get_error()
	_file.close()
	
	if write_error != OK or _read_save_file(tmp_path).is_empty():
		push_error("Falha ao gravar o save (erro " + str(write_error) + ") - save anterior mantido")
		return
	
	if FileAccess.file_exists(save_path):
		DirAccess.copy_absolute(save_path, bak_path)
	
	var rename_error: Error = DirAccess.rename_absolute(tmp_path, save_path)
	if rename_error != OK:
		DirAccess.remove_absolute(save_path)
		rename_error = DirAccess.rename_absolute(tmp_path, save_path)
	
	if rename_error == OK:
		print("💾 Dados salvos com sucesso!")
		print("	- Cena atual: ", game_data.get("current_scene", "desconhecida"))
		print("	- Save Area ID: ", game_data.get("save_area_id", "nenhuma"))
		print("	- has_axe: ", game_data["has_axe"])
		print("	- has_spear: ", game_data["has_spear"])
		print("	- has_chakram: ", game_data["has_chakram"])
		print("	- has_fire: ", game_data["has_fire"])
		print("	- has_dash: ", game_data["has_dash"])
		print("	- has_hook: ", game_data["has_hook"])
		print("	- has_wall_jump: ", game_data["has_wall_jump"])
		print("	- has_enemy_step: ", game_data["has_enemy_step"])
		print("	- position: ", game_data["position"])
		print("	- inventory items: ", game_data["inventory"].size())
		print("	- collected_items: ", game_data["collected_items"].size())
		print("	- equipments: ", game_data["equipments"].keys())
		print("	- skills: ", game_data["skills"].keys())
		print("	- destroyed_objects: ", game_data["destroyed_objects"].size(), " levels com objetos destruídos")
		print("	- defeated_bosses: ", game_data["defeated_bosses"].size(), " chefes derrotados")
		print("	- collected_archives: ", game_data["collected_archives"].size(), " arquivos coletados")
		print("	- destroyed_walls: ", game_data["destroyed_walls"].size(), " paredes destruídas")
		print("	- currencies: ", game_data["currencies"])
		print("	- has_dagger: ", game_data["has_dagger"])
		print("	- has_whip: ", game_data.get("has_whip", false))
		print("	- bonus_health_total: ", game_data.get("bonus_health_total", 0))
	else:
		push_error("Falha ao substituir o save (erro " + str(rename_error) + ") - backup em " + bak_path)

func load_data() -> void:
	"""Carrega os dados do arquivo"""
	var loaded_data: Dictionary = _read_save_file(save_path)
	
	# ✅ Save principal corrompido? Tenta o backup
	if loaded_data.is_empty() and FileAccess.file_exists(save_path + ".bak"):
		loaded_data = _read_save_file(save_path + ".bak")
		if not loaded_data.is_empty():
			push_warning("⚠️ Save principal ilegível - carregado o backup (.bak)")
	
	if not loaded_data.is_empty():
		# ✅ Começa dos padrões e aplica TUDO que veio do arquivo
		# (antes: chaves fora do padrão, como max_potions, eram descartadas)
		game_data = _default_game_data()
		for key in loaded_data.keys():
			game_data[key] = loaded_data[key]
		
		_migrate_legacy_names()
		
		# Validar inventário
		if game_data["inventory"] == null or not game_data["inventory"] is Array:
			game_data["inventory"] = []
		
		var valid_inventory = []
		for item in game_data["inventory"]:
			if item is Dictionary and item.has("index") and item.has("item"):
				valid_inventory.append(item)
		game_data["inventory"] = valid_inventory
		
		# Validar collected_items
		if game_data["collected_items"] == null or not game_data["collected_items"] is Array:
			game_data["collected_items"] = []
		
		# Validar equipments
		if game_data["equipments"] == null or not game_data["equipments"] is Dictionary:
			game_data["equipments"] = {}
		
		# Validar skills
		if game_data["skills"] == null or not game_data["skills"] is Dictionary:
			game_data["skills"] = {
				"dash": {},
				"hook": {},
				"wall_jump": {},
				"enemy_step": {}
			}
		
		# Validar destroyed_objects (sistema antigo)
		if game_data["destroyed_objects"] == null or not game_data["destroyed_objects"] is Dictionary:
			game_data["destroyed_objects"] = {}
		
		# Validar defeated_bosses
		if game_data["defeated_bosses"] == null or not game_data["defeated_bosses"] is Array:
			game_data["defeated_bosses"] = []
		
		# Validar collected_archives
		if game_data["collected_archives"] == null or not game_data["collected_archives"] is Array:
			game_data["collected_archives"] = []
		
		# Validar destroyed_walls
		if game_data["destroyed_walls"] == null or not game_data["destroyed_walls"] is Array:
			game_data["destroyed_walls"] = []
		
		# Validar save_area_id
		if not game_data.has("save_area_id") or game_data["save_area_id"] == null:
			game_data["save_area_id"] = ""
		
		if game_data["currencies"] == null or not game_data["currencies"] is Dictionary:
			game_data["currencies"] = {"shards": 0}
		
		# ← NOVO: Validar bonus_health_total
		if not game_data.has("bonus_health_total") or game_data["bonus_health_total"] == null or not game_data["bonus_health_total"] is int:
			game_data["bonus_health_total"] = 0
		
		
		# ← NOVO: Validar bonus_stamina_total
		if not game_data.has("bonus_stamina_total") or game_data["bonus_stamina_total"] == null or not game_data["bonus_stamina_total"] is int:
			game_data["bonus_stamina_total"] = 0
		
		
		# ← NOVO: Validar collected_skills
		if not game_data.has("collected_skills") or game_data["collected_skills"] == null or not game_data["collected_skills"] is Array:
			game_data["collected_skills"] = []
		
		print("✅ Dados carregados")
		print("	- Cena salva: ", game_data.get("current_scene", "nenhuma"))
		print("	- Save Area ID: ", game_data.get("save_area_id", "nenhuma"))
		print("	- has_axe: ", game_data["has_axe"])
		print("	- has_spear: ", game_data["has_spear"])
		print("	- has_chakram: ", game_data["has_chakram"])
		print("	- has_fire: ", game_data["has_fire"])
		print("	- has_dash: ", game_data["has_dash"])
		print("	- has_hook: ", game_data["has_hook"])
		print("	- has_wall_jump: ", game_data["has_wall_jump"])
		print("	- has_enemy_step: ", game_data["has_enemy_step"])
		print("	- inventory items: ", game_data["inventory"].size())
		print("	- collected_items: ", game_data["collected_items"].size())
		print("	- destroyed_objects: ", game_data["destroyed_objects"].size(), " levels")
		print("	- defeated_bosses: ", game_data["defeated_bosses"].size(), " chefes")
		print("	- collected_archives: ", game_data["collected_archives"].size(), " arquivos")
		print("	- destroyed_walls: ", game_data["destroyed_walls"].size(), " paredes")
		print("	- currencies: ", game_data["currencies"])
		print("	- has_dagger: ", game_data["has_dagger"])
		print("	- has_whip: ", game_data.get("has_whip", false))
		print("	- bonus_health_total: ", game_data["bonus_health_total"])
	else:
		print("📁 Nenhum save válido encontrado")

func apply_loaded_data() -> void:
	"""Aplica os dados carregados aos sistemas do jogo"""
	
	if global.inventory:
		global.inventory._is_loading_save = true
		print("🔒 Sistema de save bloqueado durante load")
	
	await get_tree().process_frame
	await get_tree().process_frame
	
	print("🔄 ========== APLICANDO SAVE ==========")
	print("  📍 Posição salva: ", game_data["position"])
	print("  🏷️ Save Area ID: ", game_data.get("save_area_id", "nenhuma"))
	print("  🪓 Machado: ", game_data["has_axe"])
	print("  🔱 Lança: ", game_data["has_spear"])
	print("  ⭕ Chakram: ", game_data["has_chakram"])
	print("  🔥 Fire Power: ", game_data["has_fire"])
	print("  🏃 Dash: ", game_data["has_dash"])
	print("  🪝 Hook: ", game_data["has_hook"])
	print("  🧗 Wall Jump: ", game_data["has_wall_jump"])
	print("  👟 Enemy Step: ", game_data["has_enemy_step"])
	print("  ⚡ Speed Boost: ", game_data.get("has_speed_boost", false))
	print("  🗺️ Mapa: ", game_data.get("has_map", false))
	print("  📦 Inventário: ", game_data["inventory"].size(), " itens")
	print("  🗑️ Coletáveis pegos: ", game_data["collected_items"].size())
	print("  🔨 Objetos destruídos: ", game_data["destroyed_objects"].size(), " levels")
	print("  👑 Chefes derrotados: ", game_data["defeated_bosses"].size())
	print("  🧱 Paredes destruídas: ", game_data["destroyed_walls"].size())
	print("	- has_dagger: ", game_data["has_dagger"])
	print("	- has_whip: ", game_data.get("has_whip", false))
	print("  💗 Bônus de vida total: ", game_data.get("bonus_health_total", 0))
	
	var current_scene = get_tree().current_scene
	if not current_scene:
		print("  ❌ Cena atual não encontrada")
		if global.inventory:
			global.inventory._is_loading_save = false
		return
	
	@warning_ignore("shadowed_global_identifier")
	var player = current_scene.get_node_or_null("Player/Character")
	if not player:
		print("  ❌ Player não encontrado")
		if global.inventory:
			global.inventory._is_loading_save = false
		return

	print("  ✓ Restaurando posição: ", game_data["position"])
	player.global_position = game_data["position"]

	await get_tree().process_frame

	if global.inventory != null and global.ui_inventory != null:
		print("  ✓ Restaurando inventário...")
		
		for slot_idx in range(global.inventory._INVENTORY_SIZE):
			global.inventory._inventory_data[slot_idx] = {}
			global.ui_inventory.update_slot(slot_idx, {})
		
		print("    - Inventário limpo")
		print("    - Restaurando ", game_data["inventory"].size(), " itens...")
		
		for item_entry in game_data["inventory"]:
			if not item_entry is Dictionary:
				continue
			if not item_entry.has("index") or not item_entry.has("item"):
				continue
			
			var slot_index = item_entry["index"]
			var item_data = item_entry["item"]
			
			if item_data.is_empty() or not item_data.has("name"):
				continue
			
			print("      → Slot ", slot_index, ": ", item_data["name"])
			# ✅ Saves antigos (Águas de Cura) → Pena de Azazel
			if CollectablePotion.is_feather(item_data):
				item_data = CollectablePotion.migrate(item_data)
			global.inventory._inventory_data[slot_index] = item_data.duplicate()
			global.ui_inventory.initialize_slot(slot_index, item_data)
		
		print("  ✓ Inventário restaurado!")
	else:
		print("  ❌ global.inventory ou global.ui_inventory é NULL!")
	
	await get_tree().process_frame

	if global.ui_equipments != null:
		print("  ✓ Restaurando equipamentos na UI...")
		var eq_data: Dictionary = game_data.get("equipments", {})
		
		global.ui_equipments.set_sacred_slot_unlocked(bool(game_data.get("sacred_slot_unlocked", false)))
		
		for slot in ["weapon", "armor", "offhand", "consumable", "sacred"]:
			global.ui_equipments._equipments_inventory[slot] = {}
			
			if eq_data.has(slot) and not eq_data[slot].is_empty():
				var item = eq_data[slot]
				# ✅ Saves antigos (Águas de Cura) → Pena de Azazel
				if CollectablePotion.is_feather(item):
					item = CollectablePotion.migrate(item)
				print("    - Restaurando ", slot, ": ", item.get("name", "sem nome"))
				
				global.ui_equipments._equipments_inventory[slot] = item.duplicate()
				
				if item.has("attributes"):
					global.ui_equipments._atributes_increased[slot] = item["attributes"].duplicate()
				
				var path = item.get("path", "")
				if path != "":
					var target_button = null
					match slot:
						"weapon":
							target_button = global.ui_equipments._weapon_slot
						"armor":
							target_button = global.ui_equipments._armor_slot
						"offhand":
							target_button = global.ui_equipments._offhand_slot
						"consumable":
							target_button = global.ui_equipments._consumable_slot
						"sacred":
							target_button = global.ui_equipments._sacred_slot
					
					if target_button:
						var tex = load(path)
						target_button.get_node("SlotTexture/ItemTexture").texture = tex
						
						if slot == "consumable" and item.has("amount"):
							var amount_label = target_button.get_node_or_null("Amount")
							if amount_label:
								if CollectablePotion.is_empty_feather(item):
									amount_label.text = ""
								else:
									amount_label.text = str(item["amount"])
									global.ui_equipments._has_consumable = true
						
						print("      ✓ Textura carregada")
		
		if global.character and is_instance_valid(global.character):
			global.character._reset_bonus_attributes()
			global.character._increase_bonus_attributes(global.ui_equipments._atributes_increased)
			print("  ✓ Atributos de equipamentos aplicados ao character")
			
			# ← NOVO: recalcula o bônus de vida de equipamento após restaurar do save
			# (esse fluxo não passa por equip_item()/emit do sinal equipment_changed)
			if player.has_node("Stats"):
				player.get_node("Stats").recalculate_equipment_health_bonus()
				print("  ✓ Bônus de vida de equipamento recalculado após load")
		
		# ✅ Saves antigos: Escudo de Bronze passou de offhand para armadura
		if global.inventory and global.inventory.has_method("migrate_bronze_shield"):
			global.inventory.migrate_bronze_shield()
		
		# ✅ Saves antigos: item equipado volta para a grade (moldura de equipado)
		if global.inventory and global.inventory.has_method("ensure_equipped_in_inventory"):
			global.inventory.ensure_equipped_in_inventory()
		
		print("  ✓ Equipamentos restaurados")
	else:
		print("  ❌ global.ui_equipments é NULL!")
	
	var subweapon = player.get_node_or_null("CharacterSubweapon")
	if subweapon:
		print("  ✓ Restaurando flags das sub-armas no CharacterSubweapon...")
		
		if game_data["has_axe"]:
			subweapon._has_axe = true
			if player.has_method("update_axe_state"):
				player.update_axe_state(true)
			print("      ✓ Machado ativado")
		else:
			subweapon._has_axe = false
		
		if game_data["has_spear"]:
			subweapon._has_spear = true
			if player.has_method("update_spear_state"):
				player.update_spear_state(true)
			print("      ✓ Lança ativada")
		else:
			subweapon._has_spear = false
		
		if game_data["has_chakram"]:
			subweapon._has_chakram = true
			if player.has_method("update_chakram_state"):
				player.update_chakram_state(true)
			print("      ✓ Chakram ativado")
		else:
			subweapon._has_chakram = false
		
		if game_data["has_dagger"]:
			subweapon._has_dagger = true
			if player.has_method("update_dagger_state"):
				player.update_dagger_state(true)
			print("      ✓ Adaga ativada")
		else:
			subweapon._has_dagger = false
		
		if game_data.get("has_whip", false):
			print("      ✓ Chicote ativado")
		
		print("  ✓ Flags das sub-armas restauradas!")

	if game_data.get("has_map", false):
		if player.has_method("update_map_state"):
			player.update_map_state(true)
		print("      ✓ Mapa ativado")
	
	var char_skills = player.get_node_or_null("CharacterSkills")
	if char_skills:
		print("  ✓ Restaurando flags das skills no CharacterSkills...")
		
		if game_data["has_dash"]:
			char_skills._has_dash_skill = true
			print("      ✓ Dash ativado")
		else:
			char_skills._has_dash_skill = false
		
		if game_data["has_hook"]:
			char_skills._has_hook_skill = true
			print("      ✓ Hook ativado")
		else:
			char_skills._has_hook_skill = false
		
		if game_data["has_wall_jump"]:
			char_skills._has_wall_jump_skill = true
			print("      ✓ Wall Jump ativado")
		else:
			char_skills._has_wall_jump_skill = false
		
		if game_data["has_enemy_step"]:
			char_skills._has_enemy_step_skill = true
			print("      ✓ Enemy Step ativado")
		else:
			char_skills._has_enemy_step_skill = false
		
		if game_data.get("has_speed_boost", false):
			char_skills._has_speed_boost_skill = true
			print("      ✓ Speed Boost ativado")
		else:
			char_skills._has_speed_boost_skill = false
		
		print("  ✓ Flags das skills restauradas!")
	else:
		print("  ❌ CharacterSkills não encontrado!")
	
	await get_tree().process_frame
	
	if global.ui_skills != null:
		print("  ✓ Restaurando skills na UI...")
		global.ui_skills.restore_skills_from_save()
	else:
		print("  ❌ global.ui_skills é NULL!")
	
	if game_data.has("collected_items"):
		var collected = game_data["collected_items"]
		print("  ✓ Sistema de coletáveis: ", collected.size(), " itens já foram coletados")
		print("    (Remoção automática pelo _ready() dos coletáveis)")
	
	await get_tree().process_frame
	
	if game_data.has("destroyed_objects"):
		global.destroyed_objects = game_data["destroyed_objects"]
		print("  ✓ Objetos destruídos restaurados: ", global.destroyed_objects.size(), " levels")
	
	if game_data.has("defeated_bosses"):
		global.defeated_bosses = game_data["defeated_bosses"]
		print("  ✓ Chefes derrotados restaurados: ", global.defeated_bosses.size())
	
	if game_data.has("destroyed_walls"):
		print("  ✓ Sistema de paredes: ", game_data["destroyed_walls"].size(), " paredes já foram destruídas")
		print("    (Remoção automática pelo _ready() das paredes)")
	
	await get_tree().process_frame

	if game_data.has("currencies"):
		global.currencies = game_data["currencies"].duplicate()
		print("  ✓ Moedas restauradas:")
		for currency_type in global.currencies.keys():
			var amount = global.currencies[currency_type]
			print("    - ", currency_type, ": ", amount)
			global.currency_changed.emit(currency_type, amount)
	
	if global.inventory:
		global.inventory._is_loading_save = false
		print("  🔓 Sistema de save desbloqueado")
	
	# ✅ Restaurar vida do player (já reflete max_health atualizado, pois PlayerStats._ready()
	# já leu bonus_health_total antes desse ponto do fluxo)
	restore_player_health()
	
	await get_tree().process_frame
	TransitionScreen.fade_out_after_load()
	
	print("✅ ========== SAVE APLICADO COM SUCESSO ==========")


func reset_to_new_game() -> void:
	"""Reseta todos os dados para um novo jogo"""
	game_data = _default_game_data()
	should_apply_save = false
	
	# ✅ Limpa também o que fica guardado no global
	# (antes: jarros quebrados e chefes derrotados vazavam para o jogo novo)
	global.reset_all_persistence()
	global.should_load_save = false
	
	global.currencies = {"shards": 0}
	global.currency_changed.emit("shards", 0)
	
	print("🔄 Game data resetado para novo jogo")

func _save_currencies() -> void:
	"""Salva moedas no save (chamada pela SaveArea)"""
	game_data["currencies"] = global.currencies.duplicate()
	print("💰 Moedas salvas: ", game_data["currencies"])

func restore_player_health() -> void:
	"""Restaura a vida do player para o máximo ao carregar o save"""
	var current_scene = get_tree().current_scene
	if not current_scene:
		return
	
	var player = current_scene.get_node_or_null("Player/Character")
	if not player:
		return
	
	var stats = player.get_node_or_null("Stats")
	if not stats:
		return
	
	stats.current_health = stats.max_health
	
	if global.ui_bars:
		global.ui_bars.update_bar("HealthBar", stats.max_health)
	
	print("  ✓ Vida restaurada para o máximo: ", stats.max_health)

func save_settings() -> void:
	var file = FileAccess.open(settings_path, FileAccess.WRITE)
	if file:
		file.store_var(settings_data)
		file.close()

func load_settings() -> void:
	if FileAccess.file_exists(settings_path):
		var file = FileAccess.open(settings_path, FileAccess.READ)
		var data = file.get_var()
		file.close()
		if data is Dictionary:
			for key in data.keys():
				settings_data[key] = data[key]
