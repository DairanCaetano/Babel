extends Node2D
class_name GameMain

@export_category("Objects")
@export var level_container: Node2D 
@export var player_root: Node2D 
@export var character: CharacterBody2D 
@export var camera: Camera2D 
@export var hud: CanvasLayer 

@export_category("Development")
@export_file("*.tscn") var initial_level_override: String = ""
@export var initial_spawn_override: String = "default"

@export_group("Debug: Habilidades (só no editor)")
## Liga a habilidade enquanto o jogo roda PELO EDITOR, sem precisar coletar.
## Não grava no save e não tem efeito no jogo exportado.
@export var debug_dash: bool = false
@export var debug_hook: bool = false
@export var debug_wall_jump: bool = false
@export var debug_enemy_step: bool = false
@export var debug_speed_boost: bool = false
@export_group("")

@export_group("Debug: Sub-armas (só no editor)")
## Entrega a sub-arma enquanto o jogo roda PELO EDITOR (sem pop-up).
## Usa a cena do próprio coletável. Não tem efeito no jogo exportado.
@export var debug_all_subweapons: bool = false
@export var debug_axe: bool = false
@export var debug_great_axe: bool = false
@export var debug_dagger: bool = false
@export var debug_spear: bool = false
@export var debug_chakram: bool = false
@export var debug_whip: bool = false
@export var debug_fire: bool = false
@export_group("")

@export_group("Debug: Equipamentos (só no editor)")
## Entrega o equipamento no inventário (equipe pelo menu de pausa).
## Usa a cena do próprio coletável. Não tem efeito no jogo exportado.
@export var debug_all_equipments: bool = false
@export var debug_ancient_armor: bool = false
@export var debug_bronze_shield: bool = false
@export var debug_counter_blade: bool = false
@export var debug_eagle_dagger: bool = false
@export var debug_hawk_eyes: bool = false
@export var debug_ram_charge: bool = false
@export var debug_sandals: bool = false
@export var debug_raphael_blessing: bool = false
@export var debug_vengeance_mark: bool = false
## Libera o slot sagrado
@export var debug_gabriel_blessing: bool = false
@export_group("")

@export_group("Debug: Consumíveis (só no editor)")
## Pena de Azazel (cura): quantos usos ter. 0 = desligado.
## Entrega penas até o máximo de curas chegar nesse número (recarregam no save).
@export_range(0, 10) var debug_potion_uses: int = 0
@export_group("")

@export_group("Debug: Áudio (só no editor)")
## Silencia a música enquanto o jogo roda PELO EDITOR (bom para testar e gravar
## trailer só com efeitos). Usa o mute do bus "Music": não mexe no volume das
## opções e não tem efeito no jogo exportado.
@export var debug_mute_music: bool = false
## Silencia o som ambiente (bus "Ambience"), também só no editor.
@export var debug_mute_ambience: bool = false
@export_group("")

@export_group("Debug: Viagem rápida (só no editor)")
## Libera a viagem rápida como se tivesse pegado o Sopro de Azazel (sem pop-up)
@export var debug_fast_travel: bool = false
## Todos os save points do mapa viram destino (sem precisar tocar em cada um).
## Usa a posição do save no mapa, então a Tola aparece em cima do save point.
@export var debug_all_save_points: bool = false
@export_group("")

@export_group("Debug: Chefes (só no editor)")
## Mostra o nome do chefe em TODO encontro (normal: só no primeiro).
## Não tem efeito no jogo exportado.
@export var debug_always_show_boss_title: bool = false
@export_group("")

@export_category("Spawn Impulse Settings")
@export var default_impulse_force: float = 420.0  # Tebes 1_3 (SpawnImpulse): sobe ~90 px e passa da plataforma
@export var horizontal_impulse_force: float = 350.0
@export var vertical_impulse_component: float = 0.0

var current_level: BaseLevel = null
var _debug_muted_buses: Dictionary = {}   # bus -> true (mutado por este debug)
var is_loading_level: bool = false

func _ready() -> void:
	add_to_group("game_main")
	global.character = character
	print("Player registrado no Global")
	
	_setup_camera()
	
	await get_tree().process_frame
	_load_initial_level()

# ===== DEBUG: ÁUDIO PELO INSPECTOR =====
# Mute por bus: os efeitos sonoros continuam. Desligar o interruptor desfaz o
# mute (só o que este debug mutou).
func _apply_debug_audio() -> void:
	_set_debug_bus_mute("Music", debug_mute_music)
	_set_debug_bus_mute("Ambience", debug_mute_ambience)

func _set_debug_bus_mute(bus_name: String, mute: bool) -> void:
	var _idx: int = AudioServer.get_bus_index(bus_name)
	if _idx == -1:
		return
	if mute:
		if not AudioServer.is_bus_mute(_idx):
			AudioServer.set_bus_mute(_idx, true)
			_debug_muted_buses[bus_name] = true
			print("🔇 [DEBUG] Bus '", bus_name, "' mutado")
	elif _debug_muted_buses.has(bus_name):
		AudioServer.set_bus_mute(_idx, false)
		_debug_muted_buses.erase(bus_name)
		print("🔊 [DEBUG] Bus '", bus_name, "' de volta")

# ===== DEBUG: HABILIDADES PELO INSPECTOR =====
# Reaplicado todo frame (barato) porque carregar o save/respawn sobrescreve as
# habilidades. Mexe direto nas variáveis → nada vai para o save.
func _process(_delta: float) -> void:
	if not OS.has_feature("editor"):
		return
	_apply_debug_audio()
	_apply_debug_items(_delta)
	if not (debug_dash or debug_hook or debug_wall_jump or debug_enemy_step or debug_speed_boost):
		return
	if not character or not is_instance_valid(character) or not character._skills:
		return
	var skills = character._skills
	if debug_dash:
		skills._has_dash_skill = true
	if debug_hook:
		skills._has_hook_skill = true
	if debug_wall_jump:
		skills._has_wall_jump_skill = true
	if debug_enemy_step:
		skills._has_enemy_step_skill = true
	if debug_speed_boost:
		skills._has_speed_boost_skill = true

# ===== DEBUG: SUB-ARMAS E EQUIPAMENTOS PELO INSPECTOR =====
# Caixinha → [cena do coletável, chave do item]. Chave vazia = Bênção de Gavri'el
# (não vai para o inventário: confere o slot sagrado liberado).
const _DEBUG_SUBWEAPONS: Dictionary = {
	"debug_axe": ["res://Scenes/Collectables/collectable_axe.tscn", "ITEM_AXE_NAME"],
	"debug_great_axe": ["res://Scenes/Collectables/collectable_great_axe.tscn", "ITEM_GREAT_AXE_NAME"],
	"debug_dagger": ["res://Scenes/Collectables/collectable_dagger.tscn", "ITEM_DAGGER_NAME"],
	"debug_spear": ["res://Scenes/Collectables/collectable_spear.tscn", "ITEM_SPEAR_NAME"],
	"debug_chakram": ["res://Scenes/Collectables/collectable_chakram.tscn", "ITEM_CHAKRAM_NAME"],
	"debug_whip": ["res://Scenes/Collectables/collectable_whip.tscn", "ITEM_WHIP_NAME"],
	"debug_fire": ["res://Scenes/Collectables/collectable_fire.tscn", "ITEM_FIRE_NAME"],
}
const _DEBUG_EQUIPMENTS: Dictionary = {
	"debug_ancient_armor": ["res://Scenes/Collectables/collectable_ancient_armor.tscn", "ITEM_ANCIENT_ARMOR_NAME"],
	"debug_bronze_shield": ["res://Scenes/Collectables/collectable_bronze_shield.tscn", "ITEM_BRONZE_SHIELD_NAME"],
	"debug_counter_blade": ["res://Scenes/Collectables/collectable_counter_blade.tscn", "ITEM_COUNTER_BLADE_NAME"],
	"debug_eagle_dagger": ["res://Scenes/Collectables/collectable_eagle_dagger.tscn", "ITEM_EAGLE_DAGGER_NAME"],
	"debug_hawk_eyes": ["res://Scenes/Collectables/collectable_hawk_eyes.tscn", "ITEM_HAWK_EYES_NAME"],
	"debug_ram_charge": ["res://Scenes/Collectables/collectable_ram_charge.tscn", "ITEM_RAM_CHARGE_NAME"],
	"debug_sandals": ["res://Scenes/Collectables/collectable_sandals.tscn", "ITEM_SANDALS_NAME"],
	"debug_raphael_blessing": ["res://Scenes/Collectables/collectable_raphael_blessing.tscn", "ITEM_RAPHAEL_BLESSING_NAME"],
	"debug_vengeance_mark": ["res://Scenes/Collectables/collectable_vengeance_mark.tscn", "ITEM_VENGEANCE_MARK_NAME"],
	"debug_gabriel_blessing": ["res://Scenes/Collectables/collectable_gabriel_blessing.tscn", ""],
}
# Habilidades: o ícone no menu de pausa só aparece pela coleta, então o debug
# também entrega a cena do coletável (sem pop-up) quando o slot está vazio.
const _DEBUG_SKILLS: Dictionary = {
	"debug_dash": ["res://Scenes/Collectables/collectable_dash.tscn", "dash"],
	"debug_hook": ["res://Scenes/Collectables/collectable_hook.tscn", "hook"],
	"debug_wall_jump": ["res://Scenes/Collectables/collectable_wall_jump.tscn", "wall_jump"],
	"debug_enemy_step": ["res://Scenes/Collectables/collectable_enemy_step.tscn", "enemy_step"],
	"debug_speed_boost": ["res://Scenes/Collectables/collectable_speed_boost.tscn", "speed_boost"],
}
var _debug_items_timer: float = 0.0
var _debug_items_failed: Dictionary = {}   # caixinha -> true (não achou a cena)

# Confere a cada meio segundo: o que estiver marcado e faltando é entregue.
# (Se morrer e o save recarregar sem o item, ele volta sozinho.)
func _apply_debug_items(delta: float) -> void:
	_debug_items_timer -= delta
	if _debug_items_timer > 0.0:
		return
	_debug_items_timer = 0.5
	if not character or not is_instance_valid(character) or not global.ui_equipments:
		return
	if not character.get("_inventory"):
		return
	for _flag in _DEBUG_SUBWEAPONS:
		if debug_all_subweapons or bool(get(_flag)):
			_debug_try_give(_flag, _DEBUG_SUBWEAPONS[_flag])
	for _flag in _DEBUG_EQUIPMENTS:
		if debug_all_equipments or bool(get(_flag)):
			_debug_try_give(_flag, _DEBUG_EQUIPMENTS[_flag])
	# Habilidades marcadas: coloca o ícone na página de skills (se ainda não estiver)
	if global.ui_skills:
		for _flag in _DEBUG_SKILLS:
			if bool(get(_flag)) and global.ui_skills._skills_inventory.get(_DEBUG_SKILLS[_flag][1], {}).is_empty():
				_debug_give_scene(_flag, _DEBUG_SKILLS[_flag][0])
	# ✈️ Viagem rápida liberada sem pegar o item
	if debug_fast_travel and not serialization.game_data.get("has_fast_travel", false):
		serialization.game_data["has_fast_travel"] = true
		print("🧪 Debug: viagem rápida liberada")
	# Pena de Azazel: cada pena entregue soma +1 ao máximo de curas
	if debug_potion_uses > 0 and int(serialization.game_data.get("max_potions", 0)) < debug_potion_uses:
		_debug_give_scene("debug_potion_uses", "res://Scenes/Collectables/collectable_potion.tscn")

func _debug_try_give(flag: String, entry: Array) -> void:
	if _debug_items_failed.has(flag) or _debug_has_item(entry[1]):
		return
	_debug_give_scene(flag, entry[0])

func _debug_give_scene(flag: String, _path: String) -> void:
	if _debug_items_failed.has(flag):
		return
	if not ResourceLoader.exists(_path):
		_debug_items_failed[flag] = true
		push_warning("⚠️ Debug itens: cena não encontrada para " + flag + ": " + _path)
		return
	var _collectable: Node = (load(_path) as PackedScene).instantiate()
	if _collectable is Area2D:
		(_collectable as Area2D).monitoring = false
		(_collectable as Area2D).monitorable = false
	if _collectable is CanvasItem:
		(_collectable as CanvasItem).visible = false
	add_child(_collectable)
	if _collectable.has_method("_consume"):
		global.debug_silent_pickup = true
		_collectable._consume(character)
		global.debug_silent_pickup = false
		print("🧪 Debug: entregue ", flag)
	_collectable.queue_free()

func _debug_has_item(key: String) -> bool:
	if key == "":
		return global.ui_equipments.sacred_slot_unlocked
	for _item in global.ui_equipments._equipments_inventory.values():
		if _item is Dictionary and _item.get("key", "") == key:
			return true
	var _inv = character.get("_inventory")
	if _inv and _inv.get("_inventory_data") is Dictionary:
		for _item in _inv._inventory_data.values():
			if _item is Dictionary and _item.get("key", "") == key:
				return true
	return false

func _setup_camera() -> void:
	camera.enabled = true
	print("Camera configurada")

func _load_initial_level() -> void:
	var initial_level_path: String
	var initial_spawn: String = ""
	
	if global.should_load_save:
		print("💾 Continue: carregando save (ignorando Dev Override)")
		serialization.load_data()
		
		initial_level_path = serialization.game_data.get("current_scene", "res://Scenes/Fases/Tebes/tebes_1_1.tscn")
		
		load_level(initial_level_path, "continue")
		
		await get_tree().create_timer(0.2).timeout
		await serialization.apply_loaded_data()
		global.should_load_save = false
		serialization.should_apply_save = false
		return
	
	# ✅ Só no editor: no jogo exportado sempre começa pela fase 1 (ou pelo save)
	if initial_level_override != "" and OS.has_feature("editor"):
		print("🔧 Dev: ", initial_level_override)
		load_level(initial_level_override, initial_spawn_override)
		return
	
	print("🆕 Após cinemática")
	initial_level_path = serialization.game_data.get("current_scene", "")
	if initial_level_path == "":
		initial_level_path = "res://Scenes/Fases/Tebes/tebes_1_1.tscn"
	initial_spawn = serialization.game_data.get("spawn_point", "default")
	
	load_level(initial_level_path, initial_spawn)

func load_level(level_path: String, spawn_point: String = "", skip_fade: bool = false) -> void:
	if is_loading_level:
		return
	
	# Godot 4.4+: @export_file pode salvar "uid://"; normaliza para "res://" (save e IDs de level)
	if level_path.begins_with("uid://"):
		level_path = ResourceUID.uid_to_path(level_path)
	# ✅ Saves antigos guardaram "egito_1_x" (e minúsculo). No jogo exportado
	# o caminho diferencia maiúsculas: corrige para o nome real do arquivo.
	if not ResourceLoader.exists(level_path) and "/Egito/egito_" in level_path:
		level_path = level_path.replace("/Egito/egito_", "/Egito/Egito_")
	
	is_loading_level = true
	
	if current_level:
		current_level.queue_free()
		await current_level.tree_exited
	
	_reset_camera_limits()
	
	var level_scene = load(level_path)
	if not level_scene:
		push_error("Falha ao carregar level: ", level_path)
		is_loading_level = false
		return
	
	current_level = level_scene.instantiate()
	level_container.add_child(current_level)
	
	await get_tree().process_frame
	await get_tree().process_frame
	
	global.current_scene_path = level_path
	print("📍 Cena atual atualizada: ", level_path)
	
	if hud and hud.has_method("_find_references"):
		hud.call_deferred("_find_references")
	
	if spawn_point == "fast_travel":
		# Chega um pouco acima do save e fica parada (invisível) até o fade terminar
		character.global_position = _fast_travel_pos + Vector2(0, -fast_travel_drop)
		character.velocity = Vector2.ZERO
		character.set_physics_process(false)
	elif spawn_point == "continue":
		_position_at_continue()
	elif spawn_point != "":
		_position_player_at_spawn(spawn_point)
	elif serialization.game_data["position"] != Vector2.ZERO:
		character.global_position = serialization.game_data["position"]
	else:
		if not _try_spawn_default():
			character.global_position = Vector2(480, 270)
	
	# ✅ Ponto de entrada na fase = último chão seguro inicial (espinhos)
	if character.has_method("reset_safe_ground"):
		character.reset_safe_ground()
	
	_snap_camera_to_player()
	_remove_collected_items()
	
	if current_level.has_method("on_level_loaded"):
		current_level.on_level_loaded()
	
	# ✅ FADE IN COM FALLBACK DE SEGURANÇA (a viagem rápida usa o círculo branco no lugar)
	if not skip_fade:
		await _fade_in_with_fallback()
	
	is_loading_level = false

# ✅ NOVO - Fade in com timeout de segurança contra tela preta na build exportada
func _fade_in_with_fallback() -> void:
	TransitionScreen.reset()
	
	await get_tree().process_frame
	await get_tree().process_frame
	
	TransitionScreen.fade_in_level()
	
	var timer = get_tree().create_timer(2.0)
	
	while TransitionScreen.is_transitioning():
		if timer.time_left <= 0.0:
			print("⚠️ TIMEOUT no fade_in — forçando abertura")
			TransitionScreen.force_show()
			break
		await get_tree().process_frame

func _reset_camera_limits() -> void:
	"""Ao trocar de fase: limites 'infinitos' → a primeira camera zone da fase nova
	aplica os limites na hora (sem a câmera deslizar durante o fade)."""
	if not camera:
		return
	camera.limit_left = -10000000
	camera.limit_top = -10000000
	camera.limit_right = 10000000
	camera.limit_bottom = 10000000

func _snap_camera_to_player() -> void:
	if not camera or not character:
		return
	
	var original_smoothness = camera.follow_smoothness
	camera.follow_smoothness = 0.0
	
	if camera.has_method("snap_to_subject"):
		camera.snap_to_subject()
	else:
		camera.global_position = character.global_position + camera.base_offset
	
	await get_tree().process_frame
	
	camera.follow_smoothness = original_smoothness

func _try_spawn_default() -> bool:
	if not current_level:
		return false
	
	var spawn_container = current_level.get_node_or_null("SpawnPoints")
	if not spawn_container:
		return false
	
	for marker in spawn_container.get_children():
		if marker is Marker2D:
			var marker_name = marker.name.to_lower()
			
			if "respawn" in marker_name:
				continue
			
			if marker_name == "spawndefault" or marker_name == "default":
				character.global_position = marker.global_position
				return true
			
			if marker_name == "spawnstart" or marker_name == "start":
				character.global_position = marker.global_position
				return true
	
	return false

func _position_player_at_spawn(spawn_name: String) -> void:
	if not current_level:
		return
	
	if spawn_name == "continue":
		_position_at_continue()
		return
	
	var spawn_container = current_level.get_node_or_null("SpawnPoints")
	if not spawn_container:
		return
	
	var search_lower = spawn_name.to_lower()
	var exact_match: Marker2D = null
	var partial_match: Marker2D = null
	
	for marker in spawn_container.get_children():
		if marker is Marker2D:
			var marker_lower = marker.name.to_lower()
			
			if "respawn" in marker_lower:
				continue
			
			if marker_lower == "spawn" + search_lower or marker_lower == search_lower:
				exact_match = marker
				break
	
	if not exact_match:
		for marker in spawn_container.get_children():
			if marker is Marker2D:
				var marker_lower = marker.name.to_lower()
				if "respawn" in marker_lower:
					continue
				if search_lower in marker_lower:
					partial_match = marker
					break
	
	var selected_spawn = exact_match if exact_match else partial_match
	
	if selected_spawn:
		character.global_position = selected_spawn.global_position
		
		await get_tree().process_frame
		await get_tree().process_frame
		
		if selected_spawn is ImpulseSpawn:
			selected_spawn.apply_impulse(character)
		else:
			_check_and_apply_impulse_by_name(selected_spawn)
	else:
		character.global_position = Vector2(480, 270)

func _position_at_continue() -> void:
	print("🔄 Continue: Posicionando player...")
	
	if serialization.game_data.has("position") and serialization.game_data["position"] != Vector2.ZERO:
		var saved_position = serialization.game_data["position"]
		character.global_position = saved_position
		print("✅ Continue: Player posicionado em: ", saved_position)
		print("  📍 Cena: ", serialization.game_data.get("current_scene", "desconhecida"))
		print("  🏷️ Save Area ID: ", serialization.game_data.get("save_area_id", "nenhuma"))
	else:
		print("⚠️ Nenhuma posição salva encontrada, usando spawn default")
		_try_spawn_default()

func _check_and_apply_impulse_by_name(spawn: Marker2D) -> void:
	var spawn_name_lower = spawn.name.to_lower()
	var impulse: Vector2 = Vector2.ZERO
	var should_apply = false
	
	if "impulse" in spawn_name_lower:
		if "right" in spawn_name_lower:
			impulse = Vector2(horizontal_impulse_force, vertical_impulse_component)
			should_apply = true
		elif "left" in spawn_name_lower:
			impulse = Vector2(-horizontal_impulse_force, vertical_impulse_component)
			should_apply = true
		else:
			impulse = Vector2(0, -default_impulse_force)
			should_apply = true
	
	if should_apply:
		_apply_impulse_to_character(impulse)

func _apply_impulse_to_character(impulse: Vector2) -> void:
	if not character:
		return
	
	character.velocity = impulse
	print("🚀 Impulso de entrada aplicado: ", impulse)
	# ✅ Soltar o botão de pulo NÃO corta o impulso (antes, quem vinha
	# pulando de Tebes 1_2 e soltava o botão perdia 3/4 da subida)
	if "_ignore_jump_cut" in character and impulse.y < 0.0:
		character._ignore_jump_cut = true
	
	if character.has_method("set_animation"):
		character.set_animation("jump")
	
	if character.has_method("set_can_move"):
		character.set_can_move(false)
		await get_tree().create_timer(0.15).timeout
		character.set_can_move(true)

func _remove_collected_items() -> void:
	if not serialization.game_data.has("collected_items"):
		return
	
	var collected_ids = serialization.game_data["collected_items"]
	if collected_ids.is_empty():
		return
	
	var collectibles = get_tree().get_nodes_in_group("collectibles")
	for node in collectibles:
		if "collectible_id" in node:
			if node.collectible_id in collected_ids:
				node.queue_free()

func transition_to_level(target_level_path: String, spawn_point: String) -> void:
	if character:
		character._is_in_cinematic = true
	
	TransitionScreen.fade_out()
	await TransitionScreen.transition_finished
	
	await load_level(target_level_path, spawn_point)  # ← só adiciona o await aqui
	
	if character:
		character._is_in_cinematic = false

# ===== ✈️ VIAGEM RÁPIDA =====
var _fast_travel_pos: Vector2 = Vector2.ZERO
## Altura (px) acima do save de onde a Tola cai ao chegar
@export var fast_travel_drop: float = 32.0

## Fade, carrega a fase do save escolhido e põe a Tola no spawn dele.
func fast_travel_to(level_path: String, pos: Vector2, com_circulo: bool = false) -> void:
	if is_loading_level:
		return
	if character:
		character._is_in_cinematic = true
		character.velocity = Vector2.ZERO
	var circulo = get_tree().get_first_node_in_group("circulo_branco") if com_circulo else null
	if circulo:
		# Branco cobrindo a tela; o fade preto padrão de transição entra por cima
		circulo.cobrir()
	TransitionScreen.fade_out()
	await TransitionScreen.transition_finished
	# Tela preta: para tremor e aberração crescente
	var hud_node = get_tree().get_first_node_in_group("hud")
	if hud_node and hud_node.has_method("parar_efeitos_teleporte"):
		hud_node.parar_efeitos_teleporte()
	_fast_travel_pos = pos
	# Fade de entrada normal: revela o branco, que depois encolhe até a Tola
	await load_level(level_path, "fast_travel")
	if character:
		# Aberração cromática volta ao zero enquanto a Tola se forma
		var ab = get_tree().get_first_node_in_group("aberracao_cromatica")
		if ab and ab.has_method("esvair"):
			ab.esvair(0.6)
		# Chegada: o branco encolhe até a Tola e revela a fase nova
		if circulo:
			await circulo.encolher(character.global_position)
		# Depois o feixe de luz ao contrário (a Tola se forma) enquanto ela cai
		var tex = character.get_node_or_null("Texture")
		character.set_physics_process(true)
		if tex:
			tex.visible = true
			tex._is_in_rest_state = false
			if tex.sprite_frames and tex.sprite_frames.has_animation("Teleport"):
				tex._is_on_action = true
				tex.play_backwards("Teleport")
				await tex.animation_finished
			tex._is_on_action = false
			tex.play("Idle")
		character._is_in_cinematic = false

func reload_current_level() -> void:
	if is_loading_level:
		return

	is_loading_level = true

	var level_path = global.current_scene_path
	var player_position = character.global_position
 
	if current_level:
		current_level.queue_free()
		await current_level.tree_exited

	_reset_camera_limits()

	var level_scene = load(level_path)
	if not level_scene:
		push_error("reload_current_level: Falha ao carregar ", level_path)
		is_loading_level = false
		return

	current_level = level_scene.instantiate()
	level_container.add_child(current_level)

	await get_tree().process_frame
	await get_tree().process_frame

	character.global_position = player_position

	if hud and hud.has_method("_find_references"):
		hud.call_deferred("_find_references")

	_remove_collected_items()

	if current_level.has_method("on_level_loaded"):
		current_level.on_level_loaded()
	
	# ✅ MESMO FALLBACK DO load_level
	await _fade_in_with_fallback()
	
	is_loading_level = false
