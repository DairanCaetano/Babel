extends CanvasLayer
class_name HUD

const _DIALOG_SYSTEM: PackedScene = preload("res://Scenes/Inventory/dialog_system.tscn")

@onready var _objects: Array = [
	$SaveContainer/ButtonsBackground/ButtonsContainer/SaveButton, 
	$SaveContainer/ButtonsBackground/ButtonsContainer/TravelButton, 
	$SaveContainer/ButtonsBackground/ButtonsContainer/TalkButton, 
	$SaveContainer/ButtonsBackground/ButtonsContainer/QuitButton
]

const _DISABLED_BUTTONS: Array[String] = []

# ✈️ Todos os botões do menu de save (o Travel só entra com a viagem rápida liberada)
var _todos_botoes: Array = []

@onready var _save_animation: AnimatedSprite2D = $SaveContainer/Texture

var _just_opened_menu: bool = false
var _objects_index: int = 0
var _is_save_menu_open: bool = false

@export_category("Objects")
@export var _ui_inventory: UIInventory
@export var _bar_container: BarContainer
@export var _equipments: UIEquipments
@export var _interfacebar: TextureRect

@export_category("Inventory Audio")
@export var inventory_open_audio: AudioStreamPlayer
@export var inventory_close_audio: AudioStreamPlayer

@export_category("Save Menu Audio")
@export var save_menu_open_audio: AudioStreamPlayer
@export var save_menu_close_audio: AudioStreamPlayer
@export var save_menu_navigation_audio: AudioStreamPlayer
@export var save_menu_select_audio: AudioStreamPlayer
@export var save_audio: AudioStreamPlayer


@export_category("Variables")
@export var _is_in_cinematic: bool = false

# Referências dinâmicas
var player_character: BaseCharacter = null
var save_area: SaveArea = null

func _ready() -> void:
	add_to_group("hud")
	_hide_unimplemented_buttons()
	_todos_botoes = _objects.duplicate()
	_atualizar_botao_viagem()
	call_deferred("_criar_aberracao")
	call_deferred("_criar_circulo")
	_find_references()
	_update_texts()

func _find_references() -> void:
	"""Encontra player e save_area dinamicamente"""
	
	if not player_character and global.character and is_instance_valid(global.character):
		player_character = global.character
		print("✅ HUD: Player encontrado via global")
	
	save_area = null
	
	var game_main = get_tree().get_first_node_in_group("game_main")
	if not game_main or not is_instance_valid(game_main):
		print("⚠️ HUD: game_main não encontrado ou inválido")
		return
	
	var level_container = game_main.get_node_or_null("LevelContainer")
	if not level_container or not is_instance_valid(level_container):
		print("⚠️ HUD: LevelContainer não encontrado ou inválido")
		return
	
	if level_container.get_child_count() == 0:
		print("⚠️ HUD: LevelContainer ainda não tem levels carregados")
		return
	
	var current_level = level_container.get_child(0)
	if not current_level or not is_instance_valid(current_level):
		print("⚠️ HUD: Level atual é inválido")
		return
	
	save_area = _find_save_area_recursive(current_level)
	
	if save_area:
		print("✅ HUD: SaveArea encontrado em ", save_area.get_path())
	else:
		print("⚠️ HUD: SaveArea não encontrado no level atual")

func _find_save_area_recursive(node: Node) -> SaveArea:
	"""Busca SaveArea recursivamente na árvore"""
	
	if node is SaveArea:
		return node
	
	for child in node.get_children():
		var result = _find_save_area_recursive(child)
		if result:
			return result
	
	return null

func _is_archive_display_open() -> bool:
	var archive_displays = get_tree().get_nodes_in_group("archive_display")
	for display in archive_displays:
		if is_instance_valid(display) and display.visible:
			return true
	return false

func _process(_delta: float) -> void:
	# 🗺️ Com o mapa aberto, o HUD não abre inventário/menus
	if MapManager.esta_aberto():
		return
	
	if _is_in_cinematic:
		return
	
	if _is_archive_display_open():
		return
	
	if _just_opened_menu:
		_just_opened_menu = false
		return
	
	if Input.is_action_just_pressed("EquipWeapon") and $SaveContainer.visible:
		# ✅ NÃO TOCAR SOM GENÉRICO PARA O SAVE BUTTON (ele tem som próprio)
		if _objects[_objects_index].name != "SaveButton":
			_play_save_menu_select_audio()
		
		match _objects[_objects_index].name:
			"SaveButton":
				_on_save_button_pressed()
			"TravelButton":
				_on_travel_button_pressed()
			"TalkButton":
				_on_talk_button_pressed()
			"QuitButton":
				_on_quit_button_pressed()
				
	if Input.is_action_just_pressed("move_up") and $SaveContainer.visible:
		# ✅ TOCAR SOM DE NAVEGAÇÃO
		_play_save_menu_navigation_audio()
		
		_objects_index -= 1
		if _objects_index < 0:
			_objects_index =  _objects.size() - 1
		toggle_save()
		
	if Input.is_action_just_pressed("move_down") and $SaveContainer.visible:
		# ✅ TOCAR SOM DE NAVEGAÇÃO
		_play_save_menu_navigation_audio()
		
		_objects_index += 1
		if _objects_index >= _objects.size():
			_objects_index = 0
		toggle_save()
		
	if Input.is_action_just_pressed("close_menu") and $SaveContainer.visible:
		_on_quit_button_pressed()
		return
		
	# ✅ ○/B (ou clique direito) também fecha o menu de pausa
	if Input.is_action_just_pressed("close_menu") and _ui_inventory.visible:
		if not _is_archive_display_open() and not (global.ui_equipments and global.ui_equipments.is_choosing()):
			_set_inventory_open(false)
			return
	
	if Input.is_action_just_pressed("Inventory") and not _tola_nadando():
		if _is_archive_display_open():
			return
		# ✨ Não fecha o inventário com a escolha de slot sagrado aberta
		if global.ui_equipments and global.ui_equipments.is_choosing():
			return
		
		_set_inventory_open(not _ui_inventory.visible)

func _set_inventory_open(is_opening: bool) -> void:
	if is_opening:
		_play_inventory_open_audio()
	else:
		_play_inventory_close_audio()
	
	_ui_inventory.visible = is_opening
	
	if _bar_container:
		_bar_container.visible = not is_opening
	
	if _equipments:
		_equipments.visible = not is_opening
	
	if _interfacebar:
		_interfacebar.visible = not is_opening
	
	if is_opening:
		_ui_inventory.hover_slot(0)
		_pause(true)
	else:
		_pause(false)

# ========== FUNÇÕES DE ÁUDIO - INVENTÁRIO ==========
func _play_inventory_open_audio() -> void:
	if inventory_open_audio:
		if inventory_open_audio.playing:
			inventory_open_audio.stop()
		inventory_open_audio.play()

func _play_inventory_close_audio() -> void:
	if inventory_close_audio:
		if inventory_close_audio.playing:
			inventory_close_audio.stop()
		inventory_close_audio.play()

# ========== FUNÇÕES DE ÁUDIO - SAVE MENU ==========
func _play_save_menu_open_audio() -> void:
	if save_menu_open_audio:
		if save_menu_open_audio.playing:
			save_menu_open_audio.stop()
		save_menu_open_audio.play()

func _play_save_menu_close_audio() -> void:
	if save_menu_close_audio:
		if save_menu_close_audio.playing:
			save_menu_close_audio.stop()
		save_menu_close_audio.play()

func _play_save_menu_navigation_audio() -> void:
	if save_menu_navigation_audio and not save_menu_navigation_audio.playing:
		save_menu_navigation_audio.play()

func _play_save_menu_select_audio() -> void:
	if save_menu_select_audio and not save_menu_select_audio.playing:
		save_menu_select_audio.play()

func toggle_save() -> void:
	for _children in _objects:
		_children.texture_normal = load("res://sprites/UI/SAVE/Babel_GUI_SAVE_TEXTE_SPACEPixel Art_v01.png")
		
	_objects[_objects_index].texture_normal = load("res://sprites/UI/SAVE/Babel_GUI_SAVE_SELECT_Pixel Art_v01.png")

func toggle_save_container() -> void:
	_find_references()
	
	if not player_character:
		push_error("HUD: Player não encontrado!")
		return
	
	# ✅ DETERMINAR SE ESTÁ ABRINDO OU FECHANDO
	var is_opening = not $SaveContainer.visible
	
	# ✅ TOCAR ÁUDIO APROPRIADO
	if is_opening:
		_play_save_menu_open_audio()
	else:
		_play_save_menu_close_audio()
	
	$SaveContainer.visible = is_opening
	
	if is_opening:
		# ========== ABRIR MENU ==========
		_just_opened_menu = true
		_is_save_menu_open = true
		_objects_index = 0
		_atualizar_botao_viagem()
		toggle_save()
		
		# ✅ REGENERAR VIDA E STAMINA
		if player_character.has_node("Stats"):
			var stats = player_character.get_node("Stats")
			
			var stamina_to_restore = stats.max_stamina - stats.current_stamina
			if stamina_to_restore > 0:
				stats.update_stamina("increase", stamina_to_restore)
			
			var health_to_restore = stats.max_health - stats.current_health
			if health_to_restore > 0:
				stats.update_health("increase", health_to_restore)
		
		# ✅ DESCANSO: recarrega o Escudo de Bronze e limpa bônus temporários
		if player_character.has_method("on_save_rest"):
			player_character.on_save_rest()
		
		# ✅ RESTAURAR POÇÕES (CÓDIGO NOVO - SIMPLIFICADO)
		if global.inventory and global.inventory.has_method("refill_max_potions"):
			global.inventory.refill_max_potions()
			print("🪶 Penas de Azazel recarregadas via CharacterInventory")
		
		player_character._is_in_cinematic = true
		_pause(true)
		
		var char_texture = null
		if player_character.has_node("Texture"):
			char_texture = player_character.get_node("Texture")
		
		var azazel_animating = false
		
		if save_area and is_instance_valid(save_area) and save_area._azazel_texture:
			save_area._azazel_texture.play("Arrive")
			azazel_animating = true
		
		if char_texture:
			char_texture.action_animation("Rest")
			print("🎬 Tocando animação Rest")
		
		if azazel_animating and char_texture:
			if is_instance_valid(save_area) and save_area._azazel_texture:
				await save_area._azazel_texture.animation_finished
				print("✅ Azazel Arrive finalizado")
				
				if _is_save_menu_open and is_instance_valid(save_area):
					save_area._azazel_texture.play("Idle")
					print("🎬 Azazel agora em Idle")
			
			await char_texture.animation_finished
			print("✅ Player Rest finalizado")
			
			if _is_save_menu_open:
				char_texture.play("Resting")
				print("🎬 Player agora em Resting")
		
		elif char_texture:
			await char_texture.animation_finished
			print("✅ Player Rest finalizado (sem Azazel)")
			
			if _is_save_menu_open:
				char_texture.play("Resting")
				print("🎬 Player agora em Resting")
		
		# ✅ DIÁLOGO AUTOMÁTICO NO PRIMEIRO SAVE (só fases que pedem, ex.: Tebes 1-1)
		# Usa o mesmo caminho do botão Conversar: ao fim do diálogo o menu reabre.
		if _is_save_menu_open:
			var level = _get_current_base_level()
			if level and level.has_method("should_auto_start_save_dialog") and level.should_auto_start_save_dialog():
				level.mark_auto_save_dialog_done()
				print("💬 Primeiro save desta fase: iniciando diálogo automaticamente")
				_on_talk_button_pressed()
	
	else:
		# ========== FECHAR MENU ==========
		_is_save_menu_open = false
		
		var char_texture = null
		if player_character and player_character.has_node("Texture"):
			char_texture = player_character.get_node("Texture")
		
		if char_texture and char_texture._is_in_rest_state:
			char_texture.action_animation("Rise")
			print("🎬 Tocando animação Rise")
			
			await char_texture.animation_finished
			print("✅ Rise finalizado")
			
			if is_instance_valid(player_character):
				player_character._is_in_cinematic = false
				print("✅ Player liberado")
		else:
			if is_instance_valid(player_character):
				player_character._is_in_cinematic = false
				print("✅ Player liberado (não estava em rest)")
		
		_pause(false)

func spawn_dialog(_dialog_info: Dictionary) -> void:
	var _ds: DialogSystem = _DIALOG_SYSTEM.instantiate()
	_ds.dialog_data = _dialog_info
	add_child(_ds)
	
	_disable_player_control()
	_ds.is_finished.connect(_on_dialog_finished)

func _disable_player_control() -> void:
	if not player_character:
		_find_references()
	
	if player_character:
		player_character._is_in_cinematic = true

func _enable_player_control() -> void:
	if not player_character:
		_find_references()
	
	if player_character:
		player_character._is_in_cinematic = false

func _on_dialog_finished(_dialog_info: String) -> void:
	match _dialog_info:
		"save_point_dialog", "save_point":
			_reopen_save_menu()
		
		"cinematic_2":
			var game_main = get_tree().get_first_node_in_group("game_main")
			if game_main and game_main.has_method("load_level"):
				game_main.load_level("res://Scenes/Fases/tebes_t1.tscn", "default")
			
		_:
			if "save_point" in _dialog_info or "save" in _dialog_info:
				_reopen_save_menu()
			else:
				if save_area and is_instance_valid(save_area) and save_area._azazel_texture:
					save_area._azazel_texture.play("Gone")
					await save_area._azazel_texture.animation_finished
					save_area._azazel_texture.play("Await")
				
				_enable_player_control()

func _reopen_save_menu() -> void:
	# ✅ TOCAR SOM DE REABRIR MENU
	_play_save_menu_open_audio()
	
	$SaveContainer.visible = true
	_is_save_menu_open = true
	_atualizar_botao_viagem()
	toggle_save()
	
	if player_character:
		player_character._is_in_cinematic = true
	
	if save_area and is_instance_valid(save_area) and save_area._azazel_texture:
		if save_area._azazel_texture.animation != "Idle":
			save_area._azazel_texture.play("Idle")
	
	if player_character and player_character.has_node("Texture"):
		var char_texture = player_character.get_node("Texture")
		if char_texture.animation != "Resting":
			char_texture.play("Resting")
		char_texture._is_in_rest_state = true

func _pause(should_be_paused: bool):
	get_tree().paused = should_be_paused

func _on_quit_button_pressed() -> void:
	# ✅ TOCAR SOM DE FECHAR MENU
	_play_save_menu_close_audio()
	
	_is_save_menu_open = false
	
	_find_references()
	
	if save_area and is_instance_valid(save_area) and save_area._azazel_texture:
		save_area._azazel_texture.play("Gone")
		await save_area._azazel_texture.animation_finished
		
		if is_instance_valid(save_area):
			save_area._azazel_texture.play("Await")
			save_area.is_save_visible = false
	
	$SaveContainer.visible = false
	
	if player_character and player_character.has_node("Texture"):
		var char_texture = player_character.get_node("Texture")
		if char_texture._is_in_rest_state:
			char_texture.action_animation("Rise")
			await char_texture.animation_finished
			
			if is_instance_valid(player_character):
				player_character._is_in_cinematic = false
		else:
			if is_instance_valid(player_character):
				player_character._is_in_cinematic = false
	
	_pause(false)

func _on_save_button_pressed() -> void:
	# ✅ TOCAR SOM DE SAVE (ESTAVA FALTANDO!)
	if save_audio:
		if save_audio.playing:
			save_audio.stop()
		save_audio.play()
	
	if _save_animation:
		_save_animation.play_save_sequence()
	
	if save_area and is_instance_valid(save_area) and save_area._save_fx:
		save_area._save_fx.emitting = true
	
	if not player_character:
		_find_references()
	
	if not player_character:
		push_error("HUD: Player não encontrado ao salvar!")
		return
	
	
	if global.inventory and is_instance_valid(global.inventory):
		global.inventory.serialize_inventory()
		print("  💾 Inventário serializado via CharacterInventory")
	else:
		push_error("HUD: global.inventory é nulo ou inválido!")
	
	if global.ui_equipments:
		serialization.game_data["equipments"] = {
			"weapon": global.ui_equipments._equipments_inventory.get("weapon", {}),
			"armor": global.ui_equipments._equipments_inventory.get("armor", {}),
			"offhand": global.ui_equipments._equipments_inventory.get("offhand", {}),
			"consumable": global.ui_equipments._equipments_inventory.get("consumable", {}),
			"sacred": global.ui_equipments._equipments_inventory.get("sacred", {})
		}
		
		var consumable = serialization.game_data["equipments"].get("consumable", {})
		if not consumable.is_empty():
			if CollectablePotion.is_feather(consumable):
				var current_amount = consumable.get("amount", 0)
				if current_amount > serialization.game_data.get("max_potions", 0):
					serialization.game_data["max_potions"] = current_amount
	
	# ✅ Flags de sub-armas calculadas pela "key" do item (ver CharacterInventory)
	if global.inventory and is_instance_valid(global.inventory):
		global.inventory._update_subweapon_flags()
	
	serialization.save_data()
	
	# ✅ Recarrega o level para respawnar inimigos (exceto bosses — não estão aqui)
	var game_main = get_tree().get_first_node_in_group("game_main")
	if game_main and game_main.has_method("reload_current_level"):
		await game_main.reload_current_level()
		# ✅ O reload recria a fase inteira (inclusive o SaveArea e o Azazel),
		# e o Azazel novo nasce em "Await". Se o menu ainda está aberto, volta pra Idle.
		_restore_save_point_after_reload()
	
	print("✅ Save concluído com sucesso!")

func _restore_save_point_after_reload() -> void:
	"""Reconecta o HUD ao SaveArea novo e mantém o Azazel presente enquanto o menu está aberto"""
	_find_references()
	
	if not _is_save_menu_open:
		return
	
	if save_area and is_instance_valid(save_area):
		if save_area._azazel_texture:
			save_area._azazel_texture.play("Idle")
		if save_area._interaction_icon:
			save_area._interaction_icon.visible = false
		save_area.is_save_visible = true
		print("🎬 Azazel mantido em Idle após o reload do save")


# ===== ✈️ VIAGEM RÁPIDA =====

## Liberada com o item (has_fast_travel) e com pelo menos outro save point já tocado.
func _viagem_disponivel() -> bool:
	if not serialization.game_data.get("has_fast_travel", false):
		return false
	return MapManager.pontos_viagem().size() >= 2


func _atualizar_botao_viagem() -> void:
	var travel = get_node_or_null("SaveContainer/ButtonsBackground/ButtonsContainer/TravelButton")
	if travel == null or _todos_botoes.is_empty():
		return
	var ok := _viagem_disponivel()
	travel.visible = ok
	_objects = _todos_botoes.filter(func(b): return b != travel or ok)
	_objects_index = clampi(_objects_index, 0, _objects.size() - 1)


func _on_travel_button_pressed() -> void:
	if not _viagem_disponivel():
		return
	var atual := ""
	if save_area and is_instance_valid(save_area):
		var cena: String = global.current_scene_path
		if cena.begins_with("uid://"):
			cena = ResourceUID.uid_to_path(cena)
		atual = cena.to_lower() + "|" + save_area.save_area_id
	if not MapManager.viagem_escolhida.is_connected(_on_viagem_escolhida):
		MapManager.viagem_escolhida.connect(_on_viagem_escolhida)
	if not MapManager.viagem_cancelada.is_connected(_on_viagem_cancelada):
		MapManager.viagem_cancelada.connect(_on_viagem_cancelada)
	$SaveContainer.visible = false
	if not MapManager.abrir_viagem(atual):
		_reopen_save_menu()


## Voltou do mapa sem escolher: o menu de save reaparece
func _on_viagem_cancelada() -> void:
	_reopen_save_menu()


@export_category("Viagem rápida")
## Tempo total da cena de teletransporte antes do fade (s)
@export var teleporte_duracao: float = 9.0
## Quando o feixe da Tola começa, contando do início do loop do Azazel (s)
@export var teleporte_tola_inicio: float = 8.2
## Cor das partículas (o verde do contorno do Azazel)
@export var teleporte_cor_particulas: Color = Color("1ce9ac")
## Som do teletransporte (fica no HUD: continua tocando durante o fade e a troca de fase)
@export var teleporte_audio: AudioStreamPlayer
## Quanto tempo as partículas vivem (s): maior = vão mais longe na tela
@export var teleporte_particulas_vida: float = 3.0
## Tremor da tela no fim do teletransporte (cresce do zero até esse valor)
@export var teleporte_tremor_max: float = 4.0
## Vibração do controle no fim do teletransporte (0..1, cresce do zero até esse valor)
@export_range(0.0, 1.0) var teleporte_vibracao_max: float = 1.0
## Aberração cromática crescendo durante o teletransporte (0 = desliga)
@export_range(0.0, 1.0) var teleporte_aberracao_max: float = 1.0
## Em quantos segundos a aberração chega ao máximo (e fica no máximo até o fade)
@export var teleporte_aberracao_tempo: float = 8.0
## Círculo branco: quanto tempo antes do fim ele começa a crescer do Azazel (s)
@export var teleporte_circulo_duracao: float = 0.3
## Cores das partículas (cada uma nasce com uma delas, sorteada)
@export var teleporte_cores_particulas: PackedColorArray = PackedColorArray([
	Color("d8fff3"), Color("1ce9ac"), Color("12a37a"), Color("0a5c45")
])
## Opacidades possíveis das partículas (sorteadas junto com a cor)
@export var teleporte_opacidades_particulas: PackedFloat32Array = PackedFloat32Array([0.6, 0.8, 1.0])
## Tamanhos das partículas (px)
@export var teleporte_tamanhos_particulas: PackedFloat32Array = PackedFloat32Array([1.0, 3.0, 6.0])
## Em quantas ondas a quantidade de partículas aumenta ao longo do teletransporte
@export var teleporte_ondas_particulas: int = 3
## Partículas de 1 px por onda (os tamanhos maiores usam proporcionalmente menos)
@export var teleporte_particulas_por_onda: float = 60.0

const _CIRCULO_CENA := "res://efeitos/circulo/circulo_branco.tscn"
var _circulo: Node = null
var _teleporte_rodando: bool = false


## Chamado pelo Game na chegada: para o tremor e a aberração crescente
func parar_efeitos_teleporte() -> void:
	_teleporte_rodando = false

const _ABERRACAO_CENA := "res://efeitos/aberracao/aberracao_cromatica.tscn"
var _aberracao: Node = null

## Escolheu o destino: Azazel conjura, a Tola vira um feixe de luz e então fade + troca de fase
func _on_viagem_escolhida(ponto: Dictionary) -> void:
	_is_save_menu_open = false
	$SaveContainer.visible = false
	_pause(false)
	if player_character:
		player_character._is_in_cinematic = true

	# 1) Azazel entra no loop de teletransporte, com partículas verdes saindo dele
	var azazel: AnimatedSprite2D = null
	if save_area and is_instance_valid(save_area) and save_area._azazel_texture:
		azazel = save_area._azazel_texture
		if azazel.sprite_frames and azazel.sprite_frames.has_animation("Teleport"):
			azazel.play("Teleport")
	if teleporte_audio:
		teleporte_audio.play()
	var origem: Vector2 = azazel.global_position if azazel else (player_character.global_position if player_character else Vector2.ZERO)
	_spawn_particulas_teleporte(origem, teleporte_duracao, azazel)
	_teleporte_rodando = true
	_tremor_crescente(teleporte_duracao)

	# 2) Depois de um tempo, a Tola vira o feixe de luz
	await get_tree().create_timer(teleporte_tola_inicio).timeout
	if player_character and player_character.has_node("Texture"):
		var char_texture = player_character.get_node("Texture")
		char_texture._is_in_rest_state = false
		char_texture._is_on_action = true
		if char_texture.sprite_frames.has_animation("Teleport"):
			char_texture.play("Teleport")
	# 3) Círculo branco cresce do Azazel e toma a tela no fim do áudio
	var inicio_circulo: float = maxf(teleporte_duracao - teleporte_circulo_duracao, teleporte_tola_inicio)
	await get_tree().create_timer(maxf(inicio_circulo - teleporte_tola_inicio, 0.0)).timeout
	var com_circulo: bool = _circulo != null and is_instance_valid(_circulo)
	if com_circulo:
		await _circulo.expandir(origem, teleporte_circulo_duracao)
	else:
		await get_tree().create_timer(teleporte_circulo_duracao).timeout

	# 4) A viagem acontece por trás do branco (o Azazel continua no loop até a fase trocar)
	if save_area and is_instance_valid(save_area):
		save_area.is_save_visible = false
	var game_main = get_tree().get_first_node_in_group("game_main")
	if game_main and game_main.has_method("fast_travel_to"):
		game_main.fast_travel_to(ponto["cena"], ponto["pos"], com_circulo)
	elif player_character:
		player_character._is_in_cinematic = false

func _get_current_base_level() -> Node:
	var game_main = get_tree().get_first_node_in_group("game_main")
	if not game_main:
		return null
	var level_container = game_main.get_node_or_null("LevelContainer")
	if level_container and level_container.get_child_count() > 0:
		return level_container.get_child(0)
	return null

func _on_talk_button_pressed() -> void:
	$SaveContainer.visible = false
	
	if player_character:
		if player_character.has_node("Texture"):
			var char_texture = player_character.get_node("Texture")
			char_texture._is_in_rest_state = true
			char_texture.play("Resting")
		
		player_character._is_in_cinematic = true
		
		if "is_consuming" in player_character:
			player_character.is_consuming = true
	
	var game_main = get_tree().get_first_node_in_group("game_main")
	if game_main:
		var level_container = game_main.get_node_or_null("LevelContainer")
		if level_container and level_container.get_child_count() > 0:
			var base_level = level_container.get_child(0)
			
			if base_level and base_level.has_method("load_save_point_dialog"):
				base_level.load_save_point_dialog()
			else:
				_reopen_save_menu()
		else:
			_reopen_save_menu()
	else:
		_reopen_save_menu()

func _hide_unimplemented_buttons() -> void:
	"""Remove botões não implementados do menu de save"""
	var buttons_to_remove: Array = []
	
	for button in _objects:
		if button.name in _DISABLED_BUTTONS:
			button.visible = false
			buttons_to_remove.append(button)
	
	for button in buttons_to_remove:
		_objects.erase(button)
	
	print("🔒 Botões ocultos (não implementados): ", _DISABLED_BUTTONS)

func _update_texts() -> void:
	var buttons = {
		"SaveButton": "HUD_SAVE",
		"TravelButton": "HUD_TRAVEL",
		"TalkButton": "HUD_TALK",
		"QuitButton": "HUD_QUIT"
	}
	
	for button_name in buttons:
		var label = get_node_or_null("SaveContainer/ButtonsBackground/ButtonsContainer/" + button_name + "/Label")
		if label:
			label.text = tr(buttons[button_name])

## 🌊 Na água a Tola só anda, pula e pausa.
func _tola_nadando() -> bool:
	var p = get_tree().get_first_node_in_group("player")
	return p != null and p.get("_is_swimming") == true


## Partículas na cor do contorno do Azazel, saindo dele para todos os lados.
## Tamanhos 1, 3 e 6 px; metade escurece ao longo da vida; a quantidade cresce em ondas.
func _spawn_particulas_teleporte(pos: Vector2, duracao: float, atras_de: CanvasItem = null) -> void:
	var ondas: int = maxi(teleporte_ondas_particulas, 1)
	var intervalo: float = duracao / float(ondas)
	var emissores: Array = []
	for onda in ondas:
		for i in teleporte_tamanhos_particulas.size():
			var tam: float = teleporte_tamanhos_particulas[i]
			# Quanto maior, menos partículas (os de 6 px são raros)
			var qtd: int = maxi(int(round(teleporte_particulas_por_onda / (tam * 1.5))), 2)
			for escurece in [false, true]:
				var e := _criar_emissor_teleporte(pos, atras_de, tam, maxi(qtd / 2, 1), escurece)
				if e:
					emissores.append(e)
		# Próxima onda soma mais partículas (as anteriores continuam)
		if onda < ondas - 1:
			await get_tree().create_timer(intervalo).timeout
	await get_tree().create_timer(intervalo).timeout
	for e in emissores:
		if is_instance_valid(e):
			e.emitting = false
	await get_tree().create_timer(teleporte_particulas_vida + 0.1).timeout
	for e in emissores:
		if is_instance_valid(e):
			e.queue_free()


func _criar_emissor_teleporte(pos: Vector2, atras_de: CanvasItem, tamanho: float, quantidade: int, escurece: bool) -> CPUParticles2D:
	var nivel: Node = _get_current_base_level()
	if nivel == null:
		nivel = get_tree().current_scene
	var p := CPUParticles2D.new()
	p.amount = quantidade
	p.lifetime = teleporte_particulas_vida
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 50.0
	p.initial_velocity_max = 140.0
	p.damping_min = 5.0
	p.damping_max = 15.0
	p.scale_amount_min = tamanho
	p.scale_amount_max = tamanho
	p.color = Color.WHITE
	# Cor e opacidade sorteadas por partícula (gradiente "constante": sem misturar tons)
	var sorteio := Gradient.new()
	sorteio.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var cores: Array = []
	for c in teleporte_cores_particulas:
		for a in teleporte_opacidades_particulas:
			cores.append(Color(c.r, c.g, c.b, a))
	if cores.is_empty():
		cores.append(teleporte_cor_particulas)
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in cores.size():
		offs.append(float(i) / float(cores.size()))
		cols.append(cores[i])
	sorteio.offsets = offs
	sorteio.colors = cols
	p.color_initial_ramp = sorteio
	# Ao longo da vida: some no fim; as que "escurecem" vão do claro ao escuro
	var vida := Gradient.new()
	if escurece:
		vida.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
		vida.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(0.4, 0.4, 0.4, 1.0), Color(0.25, 0.25, 0.25, 0.0)])
	else:
		vida.offsets = PackedFloat32Array([0.0, 1.0])
		vida.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = vida
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if atras_de and is_instance_valid(atras_de) and atras_de.get_parent():
		# Mesma camada do Azazel e antes dele na árvore: desenhada atrás do sprite
		var pai: Node = atras_de.get_parent()
		pai.add_child(p)
		pai.move_child(p, atras_de.get_index())
		p.z_index = atras_de.z_index
		p.z_as_relative = atras_de.z_as_relative
	else:
		p.z_index = 30
		nivel.add_child(p)
	p.global_position = pos
	p.emitting = true
	return p


## Tela e controle tremem cada vez mais forte ao longo do teletransporte.
func _tremor_crescente(duracao: float) -> void:
	var camera = get_tree().get_first_node_in_group("camera")
	var passo: float = 0.1
	var t: float = 0.0
	while t < duracao and _teleporte_rodando:
		var k: float = clampf(t / maxf(duracao, 0.01), 0.0, 1.0)
		k = k * k   # começa suave e acelera no fim
		if camera and is_instance_valid(camera) and camera.has_method("shake_camera"):
			camera.shake_camera(teleporte_tremor_max * k, passo + 0.05)
		if _aberracao and is_instance_valid(_aberracao):
			var ka: float = clampf(t / maxf(teleporte_aberracao_tempo, 0.01), 0.0, 1.0)
			_aberracao.set_intensidade(teleporte_aberracao_max * ka * ka)
		var vib: float = teleporte_vibracao_max * k
		if vib > 0.01:
			ControllerVibration.vibrate_custom(vib * 0.6, vib, passo + 0.05)
		await get_tree().create_timer(passo).timeout
		t += passo


## Cria a camada de aberração cromática uma vez só, direto na raiz e ANTES do
## CRTScreen (mesma camada de desenho): o filtro CRT continua sendo aplicado por cima.
func _criar_aberracao() -> void:
	var existente := get_tree().get_first_node_in_group("aberracao_cromatica")
	if existente:
		_aberracao = existente
		return
	if not ResourceLoader.exists(_ABERRACAO_CENA):
		return
	_aberracao = (load(_ABERRACAO_CENA) as PackedScene).instantiate()
	var raiz := get_tree().root
	raiz.add_child(_aberracao)
	var crt := raiz.get_node_or_null("CRTScreen")
	if crt:
		raiz.move_child(_aberracao, crt.get_index())


## Cria a camada do círculo branco uma vez só, antes do CRTScreen (o CRT continua por cima).
func _criar_circulo() -> void:
	var existente := get_tree().get_first_node_in_group("circulo_branco")
	if existente:
		_circulo = existente
		return
	if not ResourceLoader.exists(_CIRCULO_CENA):
		return
	_circulo = (load(_CIRCULO_CENA) as PackedScene).instantiate()
	var raiz := get_tree().root
	raiz.add_child(_circulo)
	var crt := raiz.get_node_or_null("CRTScreen")
	if crt:
		raiz.move_child(_circulo, crt.get_index())
