extends CharacterBody2D
class_name BaseCharacter

const _AXE_PROJECTILE: PackedScene = preload("res://Scenes/Projectile/projectile_axe.tscn")
const PLATFORM_DESCENT_DURATION: float = 0.4
const COYOTE_TIME_DURATION: float = 0.15  # Tempo em segundos após sair do chão


var _coyote_time_remaining: float = 0.0
var _was_on_floor_last_frame: bool = false

var on_ledge: bool = false
var ledge_direction: float = 0.0

var _on_ladder: bool = false
var _current_ladder: Ladder = null
var _ladder_climb_speed: float = 100.0

var _delta_cache: float = 0.0

var is_pushing_heavy_object: bool = false

var stun_area: StunArea

var is_petrified: bool = false
var is_consuming: bool = false

var action_count: int = 0

var _can_play_dead_animation: bool = true

var _has_axe: bool = false
var _has_map: bool = false

var _on_floor: bool = true
var _on_hook: bool = false

var _is_invincible: bool = false

var _is_descending_platform: bool = false
var _platform_descent_timer: float = 0.0

var _is_starting_run: bool = false
var _was_moving_last_frame: bool = false

var _is_alive: bool = true
var _in_combat_stance: bool = false

var _is_crouching: bool = false

var _attack_index: int = 1
var _attack_air_count: int = 0

var _is_frozen_by_effect: bool = false

signal attack_started

var jump_origin: Vector2 = Vector2.ZERO

# ✅ ÚLTIMO CHÃO SEGURO (usado pelos espinhos / BaseHazard)
# Guarda a posição de alguns frames atrás, enquanto o Tola está em chão firme
# (TileMap/StaticBody). Assim, ao entrar num espinho, a posição salva é de ANTES
# de tocar nele, com uma pequena margem da borda.
const SAFE_GROUND_DELAY_FRAMES: int = 8
var last_safe_position: Vector2 = Vector2.ZERO
var _safe_ground_trail: Array[Vector2] = []

# ✅ VINHETA DE VIDA BAIXA (autoload ScreenVignette)
@export_category("Acerto Crítico")
## Chance inicial de crítico (%). 0 = sistema desligado.
@export var crit_chance_base: float = 2.0
## Quanto a chance sobe a cada golpe sem crítico (%), mesmo errando.
## Volta ao valor inicial depois de um crítico.
@export var crit_chance_step: float = 0.2
## Tremor de tela ao ACERTAR um crítico (força, duração)
@export var crit_shake_strength: float = 3.0
@export var crit_shake_duration: float = 0.25
## Efeito que aparece na Tola no instante do crítico (como o do Parry)
@export_file("*.tscn") var crit_fx_scene: String = "res://Scenes/FX/crit_effect.tscn"
## Deslocamento do efeito em relação à Tola (x espelha com a direção)
@export var crit_fx_offset: Vector2 = Vector2(20, -10)

@export_category("Counter")
## Tremor da câmera quando o Counter acerta um inimigo.
@export var counter_shake_strength: float = 6.0
@export var counter_shake_duration: float = 0.35

var _crit_bonus_chance: float = 0.0   # proteção contra azar (acumula até sair um crítico)

@export_category("Vida Baixa")
## Abaixo (ou igual) deste % da vida máxima, as bordas da tela escurecem.
@export var low_health_threshold_percent: float = 30.0
@export var low_health_vignette_color: Color = Color(0.25, 0.0, 0.0, 1.0)
@export_range(0.0, 1.0) var low_health_vignette_intensity: float = 0.8
var _low_health_vignette_on: bool = false

@export_category("Nado")
## Quantos px o centro da Tola fica abaixo da superfície flutuando (só a cabeça para fora).
@export var _swim_float_offset: float = 8.0
## Quanto ela pode afundar além do ponto de flutuação ao cair na água (px).
@export var _swim_sink_max: float = 10.0
## Rapidez com que volta à tona (quanto maior, mais rápido sobe).
@export var _swim_rise_rate: float = 4.0
## Aceleração máxima ao subir / estabilizar (px/s²).
@export var _swim_rise_accel: float = 600.0
## Velocidade nadando, em relação à corrida.
@export var _swim_speed_mult: float = 0.6
var _is_swimming: bool = false
var _agua_atual: Node2D = null
var _swim_entry_decel: float = 1200.0

var _gravity_multiplier: float = 1.0
# ✅ JumpBoostArea: enquanto true, soltar o pulo não corta a subida (volta a false ao começar a cair)
var _ignore_jump_cut: bool = false

var _direction = Input.get_axis("move_left", "move_right")

var _gravity = ProjectSettings.get_setting("physics/2d/default_gravity")
var _additional_attributes: Dictionary = {
	"move_speed": 0,
	"defense": 0,
	"attack": 0,
	"health": 0,  # ← NOVO: bônus de vida vindo de equipamento
	"echo_hit": 0,  # ✅ Adaga da Águia: ataque corpo a corpo acerta 2x
	"shield_block": 0,  # ✅ Escudo de Bronze
	"counter_blade": 0,  # ✅ Lâmina do Contra-Ataque
	"dash_damage": 0,  # ✅ Investida do Carneiro
	"vengeance": 0,  # ✅ Marca da Vingança
	"attack_speed": 0,  # ✅ Olhos de Falcão (% de velocidade de ataque)
	"raphael_blessing": 0  # ✅ Bênção de Rafa'el (cura fora de combate + vida extra)
}

var _collider

@export_category("variables")
@export var _speed: float = 200.0
@export var _jump_velocity: float = -300.0

@export var _is_in_cinematic: bool = true
## Andar sozinha durante uma cena (-1 = esquerda, 0 = parada, 1 = direita).
## Só funciona com _is_in_cinematic ligado; nenhum botão interfere.
## Ex.: a porta do chefe usa isso para levar a Tola para dentro da sala.
var cinematic_walk_dir: float = 0.0

@export_category("Objects")
@export var _inventory: CharacterInventory
@export var _attack_combo: Timer
@export var _character_texture: CharacterTexture
@export var _stats: Node2D
@export var _particle_2d: GPUParticles2D
@export var _roll_timer: Timer
@export var _roll_cooldown_timer: Timer
@export var _wall_ray: RayCast2D
@export var _combat_stance_timer: Timer
@export var _character_collision: CollisionShape2D
@export var _ladder_ray: RayCast2D
@export var _combo_timer: Timer
@export var _atk_1_timer: Timer
@export var _ground_ray: RayCast2D
@export var _subweapons: CharacterSubweapon
@export var _invencibility_timer: Timer

@export_category("Knockback")
## Tempo (s) em que o knockback trava o controle horizontal da Tola
@export var _knockback_duration: float = 0.3
## Tremida de tela no knockback (mais forte que a do dano comum)
@export var _knockback_shake_force: float = 12.0
@export var _knockback_shake_duration: float = 0.3
var _is_knocked_back: bool = false
## Lado para onde a Tola olha durante o knockback (sempre para o inimigo)
var _knockback_face_right: bool = true
@export var _skills: CharacterSkills
@export var _heal_1: GPUParticles2D
@export var _heal_2: GPUParticles2D
@export var _ledge_grab_hit: RayCast2D
@export var _ledge_grab_miss: RayCast2D
@export var _audio: CharacterAudio  
@export var _parry_voice_timer: Timer
@export var _neck_anchor: Marker2D

# ✅ Efeitos de equipamentos (escudo, lâmina, carneiro, vingança)
@onready var _item_effects: CharacterItemEffects = get_node_or_null("ItemEffects")


func _ready() -> void:
	# ✅ GARANTIR QUE O PLAYER PAUSE QUANDO O JOGO PAUSAR
	process_mode = Node.PROCESS_MODE_PAUSABLE
	
	# ✅ FORÇAR ROTAÇÃO ZERO NOS RAYCASTS DE LEDGE GRAB (PRIMEIRO!)
	if _ledge_grab_hit:
		_ledge_grab_hit.rotation = 0.0
		_ledge_grab_hit.rotation_degrees = 0.0
		print("📍 LedgeGrabHit - Rotação forçada para 0°")
	
	if _ledge_grab_miss:
		_ledge_grab_miss.rotation = 0.0
		_ledge_grab_miss.rotation_degrees = 0.0
		print("📍 LedgeGrabMiss - Rotação forçada para 0°")
	
	# ✅ CRÍTICO: BLOQUEAR SAVES IMEDIATAMENTE SE FOR LOAD
	if serialization.should_apply_save:
		await get_tree().process_frame
		if global.inventory:
			global.inventory._is_loading_save = true
	
	set_physics_process(true)
	global.character = self
	
	if !_combat_stance_timer:
		_combat_stance_timer = Timer.new()
		_combat_stance_timer.one_shot = true
		_combat_stance_timer.wait_time = 1.0
		_combat_stance_timer.connect("timeout", _on_combat_stance_timer_timeout)
		add_child(_combat_stance_timer)
	
	_in_combat_stance = false
	
	# ✅ O save é aplicado APENAS pelo game.gd (_load_initial_level),
	# depois que a fase carrega. Antes rodava aqui também, em paralelo.
	
	await get_tree().process_frame
	jump_origin = global_position

func _physics_process(_delta: float) -> void:
	_delta_cache = _delta
	_update_safe_ground()
	_update_low_health_vignette()

	if _is_frozen_by_effect:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if is_nan(global_position.x) or is_nan(global_position.y):
		print("🚨🚨🚨 POSITION VIROU NaN! 🚨🚨🚨")
		print("  Animação atual: ", _character_texture.animation)
		print("  Velocity: ", velocity)
		print("  On floor: ", is_on_floor())
		print("  Physics enabled: ", is_physics_processing())
		print("  Stack trace:")
		print(get_stack())
		return

	# ✅ KNOCKBACK: sem nenhum controle até o empurrão terminar (só gravidade)
	if _is_knocked_back:
		if not is_on_floor():
			velocity.y += _gravity * _gravity_multiplier * _delta
		move_and_slide()
		return

	# 🌊 NADO: dentro da água, sem gravidade, só frente/trás e pulo
	if _check_swim_state():
		_swim_physics(_delta)
		return

	if is_on_floor() or _platform_descent_timer <= 0:
		_is_descending_platform = false

	if _platform_descent_timer > 0:
		_platform_descent_timer -= _delta

	# 🗺️ MAPA: só no chão; toca GetMap e, quando terminar, abre a tela do mapa
	if Input.is_action_just_pressed("Map") and _pode_abrir_mapa():
		_abrir_mapa()
		return

	if Input.is_action_just_pressed("UseConsumable") and not _is_in_cinematic and is_on_floor():
		if not global.ui_equipments:
			return

		var equipped_consumable = global.ui_equipments._equipments_inventory["consumable"]

		if equipped_consumable.is_empty():
			return

		if equipped_consumable["type"] != "consumable":
			return

		if equipped_consumable.get("key", "") == "ITEM_POTION_EMPTY":
			return

		if equipped_consumable.get("amount", 0) <= 0:
			return

		if equipped_consumable.get("key", "") == "ITEM_POTION_NAME" and _stats.current_health >= _stats.max_health:
			return

		if is_consuming:
			return

		consume(equipped_consumable)
		global.ui_equipments.use_consumable()

	if _on_ladder:
		if not _ladder_ray.is_colliding():
			print("🪜 Raycast perdeu contato com a escada - saindo automaticamente")
			_exit_ladder()
		else:
			if Input.is_action_just_pressed("jump"):
				_exit_ladder()
				velocity.y = _jump_velocity
				global.spawn_effect(
					"res://Scenes/FX/jump_effect.tscn",
					Vector2(0, 0), global_position, _character_texture.flip_h
				)
				apply_push_force()
				move_and_slide()
				return

			_ladder_climb(_delta)
			apply_push_force()
			move_and_slide()
			return

	if not _on_ladder:
		_check_ladder_entry()

	if _skills.is_on_hook_dash():
		if _skills.process_hook_dash(_delta):
			return

	if _skills.handle_enemy_step_logic():
		apply_push_force()
		move_and_slide()
		return

	# ✅ CANCELAMENTO DO DASH — antes do early return do is_rolling
	if _skills.is_rolling() and _skills._dash_cancel_frame_reached:
		if not _is_in_cinematic:
			if Input.is_action_just_pressed("jump"):
				_skills.cancel_dash_with_jump()
				return
			if Input.is_action_just_pressed("attack"):
				_skills.cancel_dash_with_attack()
				return

	if _skills.is_rolling():
		_skills.process_dash_movement(_delta)
		return

	_crouch_handler()

	if on_ledge:
		_character_texture.is_wall_sliding = false
		velocity = Vector2.ZERO
		_handle_ledge_input()

		if _character_texture.animation != "Grab":
			_character_texture.play("Grab")
			_character_texture._is_on_action = true

		return

	_ledge_logic()

	if on_ledge:
		velocity = Vector2.ZERO
		return

	_vertical_movement(_delta)

	if _is_alive == false:
		apply_push_force()
		move_and_slide()
		return

	_skills.process_dash_jump_momentum(_delta)

	if not _is_in_cinematic:
		if _skills.handle_hook_input():
			return

		_horizontal_movement()
		_attack_handler()
		_skills.handle_dash_input()
		_skills.handle_wall_logic(_delta)
	elif cinematic_walk_dir != 0.0:
		velocity.x = signf(cinematic_walk_dir) * _speed   # andando sozinha (cena)
	else:
		velocity.x = move_toward(velocity.x, 0, _speed)

	move_and_slide()
	apply_push_force()
	_character_texture.animate(velocity)

	if _audio:
		_audio.update_run_audio()
		_audio.update_wall_slide_audio()

	var movement_input = Input.get_axis("move_left", "move_right")

	var action_input = (
		Input.is_action_just_pressed("move_left") or
		Input.is_action_just_pressed("move_right") or
		Input.is_action_just_pressed("jump") or
		Input.is_action_just_pressed("attack") or
		Input.is_action_just_pressed("dash") or
		Input.is_action_just_pressed("sub_weapon")
	)

	if _in_combat_stance and movement_input != 0:
		_in_combat_stance = false
		_combat_stance_timer.stop()
	elif action_input and animation_includes_combat():
		_in_combat_stance = true
		_combat_stance_timer.stop()
		_combat_stance_timer.start()

func freeze() -> void:
	_is_frozen_by_effect = true
	velocity = Vector2.ZERO

func unfreeze() -> void:
	_is_frozen_by_effect = false


func apply_dash_impulse(direction_aux: Vector2) -> void:
	_skills.apply_dash_impulse(direction_aux)

func _process(_delta: float) -> void:
	_skills.process_hook_logic(_delta)
	
	if is_petrified:
		if Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right"):
			action_count += 1
			_shake_character()
		
		if action_count >= 10:
			$Texture.offset = Vector2.ZERO
			action_count = 0
			if is_instance_valid(stun_area):
				stun_area.reset()
			
			is_petrified = false
			set_physics_process(true)
			_character_texture._is_on_action = false
			_character_texture.animate(velocity)
	

func _push_towards_wall(wall_position: Vector2) -> void:
	var push_force = 1500.0
	var push_force_y = -500.0
	var push_direction = global_position.direction_to(wall_position)
	
	velocity.x = push_direction.x * push_force
	velocity.y = push_force_y

func _crouch_handler() -> void:
	# Em cena (diálogo, cutscene, porta do chefe) o ↓ não agacha;
	# se ela já estava agachada quando a cena começou, levanta.
	if _is_in_cinematic:
		if _is_crouching:
			_is_crouching = false
			_character_texture._is_on_action = false
			_character_texture._update_collision_size()
		return

	if not is_on_floor() or _character_texture._is_on_action:
		if _is_crouching:
			_is_crouching = false
			_character_texture._is_on_action = false
			_character_texture._update_collision_size()
		return
	
	var action_pressed = (
		Input.is_action_just_pressed("jump") or
		Input.is_action_just_pressed("dash") or
		Input.is_action_just_pressed("parry") or
		Input.is_action_just_pressed("hook")
	)
	
	if action_pressed and _is_crouching:
		_is_crouching = false
		_character_texture._is_on_action = false
		return
	
	if Input.is_action_pressed("move_down") and not _is_crouching:
		_is_crouching = true
		_character_texture.action_animation("Crounch")
		_character_texture._update_collision_size()
		velocity.x = 0
	
	elif not Input.is_action_pressed("move_down") and _is_crouching:
		_is_crouching = false
		_character_texture._is_on_action = false
		_character_texture._update_collision_size()

func _ledge_logic() -> void:
	if on_ledge or is_on_floor():
		return
	
	if velocity.y < 0:
		return
	
	var current_direction = Input.get_axis("move_left", "move_right")
	
	if current_direction == 0:
		return
	
	if not _ledge_grab_hit or not _ledge_grab_miss:
		return
	
	var hit_colliding = _ledge_grab_hit.is_colliding()
	var miss_colliding = _ledge_grab_miss.is_colliding()
	
	if !hit_colliding or miss_colliding:
		return
	
	# ✅ Plataforma de mão única (one way) não é quina: não agarra
	if _ray_bateu_em_one_way(_ledge_grab_hit):
		return
	
	print("🎯 LEDGE GRAB ATIVADO!")
	
	ledge_direction = sign(current_direction)
	velocity = Vector2.ZERO
	_character_texture.play("Grab")
	_character_texture._is_on_action = true
	on_ledge = true
	_skills.cancel_dash_jump_momentum()   # ✅ NOVO: mata o momentum do dash-jump ao agarrar

## true se o raio bateu numa colisão "one way" (tile de plataforma com One Way
## ligado, ou CollisionShape/Polygon com one_way_collision)
func _ray_bateu_em_one_way(ray: RayCast2D) -> bool:
	var col: Object = ray.get_collider()
	if col == null:
		return false
	if col is TileMapLayer:
		var tm := col as TileMapLayer
		if tm.tile_set == null:
			return false
		# Um pouquinho pra dentro do tile atingido
		var dir: Vector2 = (ray.to_global(ray.target_position) - ray.global_position).normalized()
		var ponto: Vector2 = ray.get_collision_point() + dir * 1.0
		var td: TileData = tm.get_cell_tile_data(tm.local_to_map(tm.to_local(ponto)))
		if td == null:
			return false
		for camada in range(tm.tile_set.get_physics_layers_count()):
			for i in range(td.get_collision_polygons_count(camada)):
				if td.is_collision_polygon_one_way(camada, i):
					return true
		return false
	if col is CollisionObject2D:
		var co := col as CollisionObject2D
		var dono: Object = co.shape_owner_get_owner(co.shape_find_owner(ray.get_collider_shape()))
		if dono is CollisionShape2D:
			return (dono as CollisionShape2D).one_way_collision
		if dono is CollisionPolygon2D:
			return (dono as CollisionPolygon2D).one_way_collision
	return false


func _handle_ledge_input() -> void:
	# ✅ APENAS PULAR - Subir na plataforma
	if Input.is_action_just_pressed("jump"):
		velocity.y = _jump_velocity
		on_ledge = false
		_character_texture._is_on_action = false
		print("⬆️ Pulando da borda (subindo)")
		return
	
	# ✅ NENHUMA OUTRA AÇÃO PERMITIDA
	# O personagem fica pendurado até apertar pulo

func _ladder_climb(delta: float) -> void:
	# Movimento vertical (cima/baixo)
	var vertical_input = Input.get_axis("move_up", "move_down")
	
	if vertical_input != 0:
		velocity.y = vertical_input * _ladder_climb_speed
		
		# ✅ SE NÃO ESTÁ TOCANDO A ANIMAÇÃO, INICIA
		if _character_texture.animation != "Climb" or _character_texture.get_speed_scale() == 0.0:
			_character_texture.play("Climb")
			_character_texture.unfreeze_animation()
	else:
		velocity.y = 0
		
		# ✅ CONGELA NO FRAME ATUAL
		if _character_texture.animation == "Climb":
			_character_texture.freeze_animation()
	
	# Bloquear movimento horizontal completamente
	velocity.x = 0

func _check_ladder_entry() -> void:
	# ✅ ENTRAR NA ESCADA COM "move_up" (aceita input diagonal)
	if Input.is_action_pressed("move_up") and _current_ladder:
		if _current_ladder.is_player_inside():
			_enter_ladder()

func _enter_ladder() -> void:
	print("🪜 Entrando no modo escalada")
	
	_on_ladder = true
	_character_texture._is_on_action = true
	
	# ✅ ALINHAR PERSONAGEM COM A ESCADA
	if _current_ladder:
		# Usar interpolação suave para não ser brusco
		var target_x = _current_ladder.get_ladder_x_position()
		var tween = create_tween()
		tween.set_ease(Tween.EASE_OUT)
		tween.set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(self, "global_position:x", target_x, 0.15)
		
		# Definir velocidade de escalada
		_ladder_climb_speed = _speed * _current_ladder.get_climb_speed()
	
	# Zerar velocidade
	velocity = Vector2.ZERO
	
	# Iniciar animação
	_character_texture.play("Climb")

func _exit_ladder() -> void:
	print("🪜 Saindo do modo escalada")
	
	_on_ladder = false
	_character_texture._is_on_action = false
	
	# ✅ CRÍTICO: Garantir que speed_scale volte ao normal
	_character_texture.set_speed_scale(1.0)
	
	# ✅ NÃO PRECISA REABILITAR - nunca desabilitamos!
	
	# Limpar referência
	_current_ladder = null

func _shake_character() -> void:
	var _shake_length: float = 0.2
	while _shake_length > 0:
		$Texture.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1))
		_shake_length -= get_process_delta_time()
		await get_tree().physics_frame
	
	$Texture.offset = Vector2.ZERO

func play_cinematic_animation(_anim_name: String) -> void:
	_character_texture.play(_anim_name)

func _reset_bonus_attributes() -> void:
	_additional_attributes = {
		"move_speed": 0,
		"defense": 0,
		"attack": 0,
		"health": 0,  # ← NOVO
		"echo_hit": 0,
		"shield_block": 0,
		"counter_blade": 0,
		"dash_damage": 0,
		"vengeance": 0,
		"attack_speed": 0,
		"raphael_blessing": 0
	}

func _increase_bonus_attributes(_attributes: Dictionary) -> void:
	for _type in _attributes:
		for _attribute in _attributes[_type]:
			_additional_attributes[_attribute] = _additional_attributes.get(_attribute, 0) + _attributes[_type][_attribute]
	
	print("🎒 Atributos de equipamento agora: ", _additional_attributes)
	
	if _item_effects:
		_item_effects.on_attributes_changed()

func _check_platform_descent(old_position: float) -> void:
	if abs(position.y - old_position) < 1.0:
		if is_on_floor():
			_attack_index = 1
			velocity.y = _jump_velocity
			
			global.spawn_effect(
				"res://Scenes/FX/jump_effect.tscn", 
				Vector2(0, 0), global_position, _character_texture.flip_h
			)
	else:
		_is_descending_platform = true
		_platform_descent_timer = PLATFORM_DESCENT_DURATION

func _vertical_movement(_delta: float) -> void:
	if is_on_floor():
		if _is_alive == false:
			if _can_play_dead_animation:
				_character_texture.action_animation("Dead_Hit")
				_can_play_dead_animation = false
				
				set_collision_layer_value(1, false)
				set_collision_mask_value(4, false)
				set_collision_layer_value(9, true)
				set_collision_mask_value(9, true)
			
			velocity.x = 0
			return
	
	# ✅ COYOTE TIME - Atualizar timer
	if is_on_floor():
		_coyote_time_remaining = COYOTE_TIME_DURATION
		_was_on_floor_last_frame = true
	else:
		if _was_on_floor_last_frame and velocity.y >= 0:
			_coyote_time_remaining = COYOTE_TIME_DURATION
			_was_on_floor_last_frame = false
		elif _coyote_time_remaining > 0.0:
			_coyote_time_remaining -= _delta
			if _coyote_time_remaining < 0.0:
				_coyote_time_remaining = 0.0
		
		if _was_on_floor_last_frame and velocity.y < 0:
			_coyote_time_remaining = 0.0
			_was_on_floor_last_frame = false
	
	if is_on_floor():
		_attack_air_count = 0
		if _on_floor == false:
			var has_movement_input = (
				Input.is_action_pressed("move_left") or 
				Input.is_action_pressed("move_right")
			)
			
			var has_action_input = (
				Input.is_action_just_pressed("jump") or
				Input.is_action_just_pressed("attack") or
				Input.is_action_just_pressed("dash") or
				Input.is_action_just_pressed("sub_weapon") or
				Input.is_action_just_pressed("parry") or
				Input.is_action_just_pressed("hook") or
				Input.is_action_pressed("move_down")
			)
			
			var just_finished_back_dash = (_character_texture.animation == "Back_Dash")
			
			global.spawn_effect(
				"res://Scenes/FX/fall_effect.tscn", 
				Vector2(0, 0), global_position, false
			)
			
			if _audio:
				_audio.play_land()
			
			ControllerVibration.vibrate_on_land()
			
			if (not has_movement_input and not has_action_input and not _character_texture._is_on_action) or just_finished_back_dash:
				_character_texture.action_animation("Land")
			
			_on_floor = true
	
	if not is_on_floor():
		velocity.y += _gravity * _gravity_multiplier * _delta
		_on_floor = false
	
	# Impulso da JumpBoostArea termina quando ele começa a cair ou pousa
	if _ignore_jump_cut and (velocity.y >= 0 or is_on_floor()):
		_ignore_jump_cut = false
	
	# ✅ BLOQUEAR SOLTAR PULO DURANTE CINEMÁTICA
	if not _is_in_cinematic:
		if Input.is_action_just_released("jump") and velocity.y < 0 and not _ignore_jump_cut:
			velocity.y = _jump_velocity/4
	
	# ✅ BLOQUEAR DESCIDA DE PLATAFORMA DURANTE CINEMÁTICA
	if not _is_in_cinematic:
		if Input.is_action_pressed("move_down") and Input.is_action_pressed("jump") and is_on_floor():
			if _ground_ray.is_colliding():
				var collider = _ground_ray.get_collider()
				if collider is TileMapLayer:
					var old_position = position.y
					position.y += 5
					call_deferred("_check_platform_descent", old_position)
					return
	
	# ✅ COYOTE TIME - Verificar se pode pular
	var can_jump = is_on_floor() or (_coyote_time_remaining > 0.0)
	
	# ✅ BLOQUEAR PULO DURANTE CINEMÁTICA
	if not _is_in_cinematic:
		if Input.is_action_just_pressed("jump") and (can_jump or _ground_ray.is_colliding()):
			if _is_crouching:
				_is_crouching = false
				_character_texture._is_on_action = false
			
			jump_origin = global_position 
			_attack_index = 1
			velocity.y = _jump_velocity
			
			# ✅ COYOTE TIME - Consumir o tempo ao pular
			_coyote_time_remaining = 0.0
			_was_on_floor_last_frame = false
			
			if _audio:
				_audio.play_jump()
			
			global.spawn_effect(
				"res://Scenes/FX/jump_effect.tscn", 
				Vector2(0, 0), global_position, _character_texture.flip_h
			)
	
	if is_on_floor() and _on_floor:
		_character_texture._update_collision_size()
	
	_character_texture._update_collision_size()

func _horizontal_movement() -> void:
	# ✅ Durante o knockback o empurrão manda no eixo X
	if _is_knocked_back:
		return
	
	if _is_crouching:
		velocity.x = 0
		return
	
	if _skills.is_wall_jumping():
		return
	
	if _skills.is_enemy_stepping():
		return
	
	# ✅ NOVO: preservar momentum do dash-jump
	if _skills.is_dash_jumping():
		return
	
	
	# ✅ SEMPRE processar o boost (precisa rodar mesmo parado para o reset funcionar)
	var speed_bonus: float = _skills.process_speed_boost(_delta_cache)
	
	var _direction_aux = Input.get_axis("move_left", "move_right")
	if _direction_aux != 0:
		var target_speed = _speed + _additional_attributes["move_speed"] + speed_bonus
		
		if is_pushing_heavy_object:
			target_speed *= 0.25
		
		velocity.x = _direction_aux * target_speed
		_was_moving_last_frame = true
		return
	
	velocity.x = move_toward(velocity.x, 0, _speed)

func apply_push_force():
	is_pushing_heavy_object = false
	
	for objects in get_slide_collision_count():
		var collision = get_slide_collision(objects)
		var collider = collision.get_collider()
		
		
		if collider is Pushables or collider is PushableObjects:
			var normal = collision.get_normal()
			
			if abs(normal.x) > 0.7:
				is_pushing_heavy_object = true
				collider.slide_object(-normal)

func update_axe_state(_state: bool) -> void:
	_has_axe = _state

# ✅ ADICIONAR ESTAS FUNÇÕES:
func update_spear_state(_state: bool) -> void:
	if _subweapons:
		_subweapons.update_spear_state(_state)

func update_chakram_state(_state: bool) -> void:
	if _subweapons:
		_subweapons.update_chakram_state(_state)

func _attack_handler() -> void:
	if Input.is_action_just_pressed("attack"):
		attack_started.emit()
	
	if Input.is_action_just_pressed("sub_weapon"):
		print("🔘 SUB_WEAPON PRESSIONADO | _is_on_action: ", _character_texture._is_on_action, " | physics_processing: ", is_physics_processing())
	
	if Input.is_action_just_pressed("parry"):
		_character_texture.action_animation("Parry")
		
		# ✅ SOM MECÂNICO DO PARRY (imediato)
		if _audio:
			_audio.play_parry()
		
		set_physics_process(false)
		return
	
	if Input.is_action_just_pressed("sub_weapon") and not _character_texture._is_on_action:
		var used_subweapon = _subweapons.handle_sub_weapon_input()
		if used_subweapon:
			set_physics_process(false)
			return
	
	# ✅ ATAQUE NA PAREDE
	if Input.is_action_just_pressed("attack") and _skills.is_wall_sliding():
		var _wall_anim: String = _pick_attack_animation("Attack_wall", "Attack_Wall_Crit")
		_character_texture.action_animation(_wall_anim)
		
		if _audio:
			if not is_crit_animation(_wall_anim):
				_audio.play_attack_voice()  # ✅ Grito (no crítico a voz é a do crítico)
			_audio.play_attack_light()
		
		set_physics_process(false)
		_attack_combo.start()
		
		_in_combat_stance = true
		_combat_stance_timer.stop()
		_combat_stance_timer.start()
		return
	
	# ✅ ATAQUE AGACHADO
	if Input.is_action_just_pressed("attack") and is_on_floor():
		if _is_crouching:
			var _crouch_anim: String = _pick_attack_animation("AttackCrounch", "Attack_Crounch_Crit")
			_character_texture.action_animation(_crouch_anim)
			
			if _audio:
				if not is_crit_animation(_crouch_anim):
					_audio.play_attack_voice()  # ✅ Grito (no crítico a voz é a do crítico)
				_audio.play_attack_light()
			
			set_physics_process(false)
			_attack_combo.start()
			
			_in_combat_stance = true
			_combat_stance_timer.stop()
			_combat_stance_timer.start()
			return
		else:
			_attack_animation_handler("Attack_", 3)
			return
	
	# ✅ ATAQUE AÉREO
	if (
		Input.is_action_just_pressed("attack") and 
		not is_on_floor() and 
		not _skills.is_wall_sliding() and
		_attack_air_count < 2
	):
		_attack_animation_handler("Attack_Air_", 2, true)

# ========== ACERTO CRÍTICO ==========
# Sorteado no INÍCIO do golpe (pode errar). Se sair, toca a animação crítica
# no lugar do golpe normal; o combo continua normalmente depois.
# O dano dobrado é aplicado na área de ataque (só na base; bônus % por cima).
func _roll_crit(crit_animation: String) -> bool:
	if crit_chance_base <= 0.0:
		return false
	# Sem a animação crítica (ex.: parede ainda sem arte) = sem crítico
	if not _character_texture.sprite_frames or not _character_texture.sprite_frames.has_animation(crit_animation):
		return false
	var _chance: float = crit_chance_base + _crit_bonus_chance
	if randf() * 100.0 < _chance:
		print("💥 CRÍTICO! (chance era ", snappedf(_chance, 0.1), "%)")
		_crit_bonus_chance = 0.0
		return true
	_crit_bonus_chance += crit_chance_step
	return false

func _pick_attack_animation(normal_animation: String, crit_animation: String) -> String:
	if _roll_crit(crit_animation):
		_spawn_crit_fx()
		if _audio:
			_audio.play_crit_voice()   # o impacto toca no frame 1 (character_texture)
		return crit_animation
	return normal_animation

func _spawn_crit_fx() -> void:
	if crit_fx_scene == "" or not ResourceLoader.exists(crit_fx_scene):
		return
	global.spawn_effect(crit_fx_scene, crit_fx_offset, global_position, _character_texture.flip_h)

func is_crit_animation(anim_name: String) -> bool:
	return anim_name.ends_with("_Crit")

func _attack_animation_handler(_prefix: String, index_limit: int, _on_air: bool = false) -> void:
	var _crit_name: String = "Attack_Air_Crit" if _on_air else "Attack_Crit"
	var _anim: String = _pick_attack_animation(_prefix + str(_attack_index), _crit_name)
	_character_texture.action_animation(_anim)
	
	if _audio:
		# ✅ GRITO DO PERSONAGEM (40% de chance) — no crítico a voz é a do crítico
		if not is_crit_animation(_anim):
			_audio.play_attack_voice()
		
		# Som do swing do ataque
		if _on_air:
			_audio.play_attack_air()
		elif _attack_index == 3:
			_audio.play_attack_heavy()
		else:
			_audio.play_attack_light()
	
	_attack_index += 1
	if _attack_index == index_limit:
		_attack_index = 1
	
	set_physics_process(false)
	if _on_air:
		set_physics_process(true)
		_attack_air_count += 1
	_attack_combo.start()
	
	_in_combat_stance = true
	_combat_stance_timer.stop()
	_combat_stance_timer.start()

func play_animation(_anim_name: String) -> void:
	$Texture.action_animation(_anim_name)

func throw_axe(_is_flipped: bool) -> void:
	var _axe: ProjectileAxe = _AXE_PROJECTILE.instantiate()
	get_tree().root.call_deferred("add_child", _axe)
	_axe.global_position = global_position
	
	if _is_flipped:
		_axe.direction = Vector2(-1, 0)
		return
	
	_axe.direction = Vector2(1, 0)

# ✅ FRAGMENTO ATUALIZADO PARA Character.gd
# Cole este código substituindo as funções update_health, _handle_death e _respawn_at_save_point

# ✅ FRAGMENTO ATUALIZADO PARA Character.gd
# Cole este código substituindo as funções update_health, _handle_death e _respawn_at_save_point

## _knockback: força do empurrão (x = para o lado, y = para cima). Zero = sem knockback.
## Só alguns golpes passam esse valor; o empurrão só acontece se o dano entrar.
## true durante o rolamento/dash: projéteis passam direto (não explodem nela)
func is_dodging() -> bool:
	return _skills != null and _skills.is_rolling()

func update_health(_value: int, _entity, _knockback: Vector2 = Vector2.ZERO) -> void:
	# ✅ Enemy Step: logo após pisar, o inimigo pisado não causa dano de contato
	if _skills and _skills.is_step_protected_from(_entity):
		return
	
	# ✅ Ser atacado = entrar em combate (Bênção de Rafa'el)
	if _item_effects:
		_item_effects.mark_combat()
	
	# ✅ VERIFICAR INVENCIBILIDADE PRIMEIRO
	# (sem efeito: antes mostrava o efeito de PARRY aqui, e parecia que a Tola
	# tinha defendido um golpe que só bateu durante a invencibilidade pós-dano)
	if _is_invincible:
		return
	
	# ✅ PARRY BEM-SUCEDIDO (momento exato do bloqueio)
	if _character_texture.on_parry:
		HitStopManager.hit_stop_short()
		
		var camera = get_tree().get_first_node_in_group("camera")
		camera.shake_camera(1, 0.5)
		
		if _audio:
			_audio.play_parry_success()
		
		global.spawn_effect(
			"res://Scenes/FX/parry_effect.tscn", 
			Vector2(0, 0), global_position, _character_texture.flip_h
		)
		
		if _entity.has_method("apply_parry_effect"):
			_entity.apply_parry_effect()
		
		if _parry_voice_timer:
			_parry_voice_timer.start(0.3)
		
		# ✅ LÂMINA DO CONTRA-ATAQUE
		if _item_effects:
			_item_effects.on_parry_success()
		
		_character_texture.action_animation("Counter")
		return
	
	# ✅ ROLLING EVITA DANO
	if _skills.is_rolling():
		return
	
	# ✅ ESCUDO DE BRONZE: anula 1 dano por descanso
	if _item_effects and _item_effects.try_block_damage():
		return
	
# ✅ SOM E EFEITOS DE HIT
	if _audio:
		_audio.play_hit()
	
	_particle_2d.restart()
	_particle_2d.emitting = true
	
	var camera = get_tree().get_first_node_in_group("camera")
	
	# ✅ SHAKE MENOR QUANDO NO AR (evita bug de zona)
	if not is_on_floor():
		camera.shake_camera(2, 0.15)  # ← REDUZIDO (era 5, 0.2)
	else:
		camera.shake_camera(5, 0.2)   # ← NORMAL NO CHÃO
	
	HitStopManager.hit_stop_medium()
	
	# ✅ VIBRAÇÃO DO CONTROLE AO RECEBER DANO
	ControllerVibration.vibrate_on_damage(_value, true)
	
	# Defesa = % de redução do dano (ex.: 10 = -10%). Dano mínimo 1 (nunca cura)
	var _defense_pct: float = clampf(float(_additional_attributes.get("defense", 0)), 0.0, 90.0)
	var _new_value: int = 0
	if _value > 0:
		_new_value = maxi(1, roundi(_value * (1.0 - _defense_pct / 100.0)))
	# ✅ Vida extra (reserva azul da Bênção de Rafa'el) absorve primeiro
	if _item_effects:
		_new_value = _item_effects.absorb_overheal(_new_value)
	_stats.current_health -= _new_value
	
	get_tree().call_group("bar_container", "update_bar", "HealthBar", _stats.current_health)
	
	# ✅ VERIFICAR SE A VIDA CHEGOU A ZERO
	if _stats.current_health <= 0:
		_is_alive = false
		_handle_death()
		return
	
	# ✅ INVENCIBILIDADE TEMPORÁRIA APÓS LEVAR DANO (evita múltiplos hits da mesma fonte)
	_activate_invincibility(0.6)
	
	# ✅ KNOCKBACK (só golpes que pedem)
	if _knockback != Vector2.ZERO:
		_apply_knockback(_entity, _knockback)
	
	print("🔍 ANTES DE TOCAR HIT:")
	print("  Position: ", global_position)
	print("  Velocity: ", velocity)
	
	# ✅ CRÍTICO: INVERTER A ORDEM - FÍSICA PRIMEIRO!
	var was_in_air = not is_on_floor()
	
	# ✅ SE ESTAVA NO AR, ATIVAR FÍSICA **ANTES** DA ANIMAÇÃO
	if was_in_air:
		set_physics_process(true)
		print("🔧 Hit no ar detectado - forçando física ativa ANTES da animação")
	
	# Tocar animação de hit (ou Knockback, se o golpe empurrou)
	if _knockback != Vector2.ZERO and _character_texture.sprite_frames.has_animation("Knockback"):
		_character_texture.action_animation("Knockback")
	else:
		_character_texture.action_animation("Hit")
	print("🔍 DEPOIS DE TOCAR HIT:")
	print("  Position: ", global_position)
	print("  Velocity: ", velocity)


# ✅ VERSÃO ATUALIZADA: Compatível com sistema Game.tscn
func _handle_death() -> void:
	# ✅ Morte: a vida extra some
	if _item_effects:
		_item_effects.clear_overheal()
	
	if _audio:
		_audio.play_death()
	
	# ✅ CRÍTICO: Armazenar referência da árvore ANTES dos await
	var tree = get_tree()
	if not tree:
		return
	
	# ✅ NOVO: RESETAR MOEDAS PARA O VALOR DO ÚLTIMO SAVE
	if serialization.game_data.has("currencies"):
		# Restaurar para o valor que estava no último save
		global.currencies = serialization.game_data["currencies"].duplicate()
		global.currency_changed.emit("shards", global.currencies.get("shards", 0))
		print("💀 Morte: Moedas resetadas para último save: ", global.currencies)
	else:
		# Se não tem save, zerar
		global.currencies = {"shards": 0}
		global.currency_changed.emit("shards", 0)
		print("💀 Morte: Moedas zeradas (sem save)")
	
	# Desabilitar input do player
	set_physics_process(false)
	set_process_input(false)
	
	# Aguardar a animação de morte terminar
	await tree.create_timer(1.5).timeout
	
	# ✅ Verificar se ainda está válido após await
	if not is_instance_valid(self) or not tree:
		return
	
	# ✅ FADE IN (tela escurece)
	TransitionScreen.fade_out()
	await TransitionScreen.transition_finished
	
	# ✅ Verificar novamente após segundo await
	if not is_instance_valid(self) or not tree:
		return
	
	# Verificar se existe um save
	if not FileAccess.file_exists(serialization.save_path):
		_restart_from_beginning()
		return
	
	# Carregar os dados do save
	serialization.load_data()
	
	# ✅ NOVO: Verificar se a cena salva existe
	var saved_scene = serialization.game_data.get("current_scene", "")
	if saved_scene == "" or not ResourceLoader.exists(saved_scene):
		print("⚠️ Cena salva inválida ou inexistente: ", saved_scene)
		_restart_from_beginning()
		return
	
	print("🔄 Respawnando no save:")
	print("  - Cena: ", saved_scene)
	print("  - Save Area ID: ", serialization.game_data.get("save_area_id", "nenhuma"))
	print("  - Posição: ", serialization.game_data.get("position", Vector2.ZERO))
	
	# ✅ DESTRUIR MINIONS DO BAAL BERITH AO MORRER
	get_tree().call_group("berith_minions", "queue_free")
	
	# ✅ NOVO: Usar sistema Game.tscn em vez de trocar cena completa
	_respawn_at_save_point(saved_scene)

func _respawn_at_save_point(saved_level_path: String) -> void:
	"""Respawna o player no último save point com cena e posição corretas"""
	
	print("🔄 ========== INICIANDO RESPAWN ==========")
	
	# Pega referência ao Game.tscn
	var game_main = get_tree().get_first_node_in_group("game_main")
	if not game_main:
		push_error("❌ Game main não encontrado!")
		_restart_from_beginning()
		return
	
	# ✅ 1. RESTAURAR VIDA E ESTADO DO PLAYER
	_stats.current_health = _stats.max_health
	_is_alive = true
	_can_play_dead_animation = true
	
	# Atualizar UI da barra de vida
	if global.ui_bars:
		global.ui_bars.update_bar("HealthBar", _stats.max_health)
	
	print("  ✓ Vida restaurada: ", _stats.max_health)
	
	# ✅ Respawn no save conta como descanso (recarrega o Escudo de Bronze)
	on_save_rest()
	
	# ✅ 2. REABILITAR COLISÕES E FÍSICA
	set_collision_layer_value(1, true)
	set_collision_mask_value(4, true)
	set_collision_layer_value(9, false)
	set_collision_mask_value(9, false)
	
	set_physics_process(true)
	set_process_input(true)
	
	print("  ✓ Física e input reabilitados")
	
	# ✅ 3. CARREGAR A CENA SALVA
	print("  🗺️ Carregando cena: ", saved_level_path)
	
	if game_main.has_method("load_level"):
		game_main.load_level(saved_level_path, "")
	else:
		push_error("❌ Game main não possui método load_level!")
		_restart_from_beginning()
		return
	
	# ✅ 4. AGUARDAR CENA CARREGAR
	await get_tree().create_timer(0.3).timeout
	
	# ✅ 5. VERIFICAR SE A CENA FOI CARREGADA CORRETAMENTE
	if global.current_scene_path != saved_level_path:
		push_error("❌ Falha ao carregar cena salva!")
		print("  - Esperado: ", saved_level_path)
		print("  - Atual: ", global.current_scene_path)
		_restart_from_beginning()
		return
	
	print("  ✓ Cena carregada com sucesso: ", global.current_scene_path)
	
	# ✅ 6. POSICIONAR PLAYER NA POSIÇÃO SALVA
	if serialization.game_data.has("position"):
		var saved_position = serialization.game_data["position"]
		global_position = saved_position
		print("  ✓ Player posicionado em: ", saved_position)
	else:
		push_warning("⚠️ Nenhuma posição salva encontrada")
	
	# ✅ 7. APLICAR TODOS OS DADOS DO SAVE (inventário, equipamentos, habilidades, etc)
	print("  🔄 Aplicando dados do save...")
	serialization.apply_loaded_data()
	
	# ✅ 8. FADE IN (tela clareia)
	await get_tree().create_timer(0.2).timeout
	TransitionScreen.fade_in_level()
	await TransitionScreen.transition_finished
	
	print("✅ ========== RESPAWN COMPLETO ==========")

func _restart_from_beginning() -> void:
	"""Reinicia o jogo do zero quando não há save válido"""
	
	print("🔄 ========== REINICIANDO DO INÍCIO ==========")
	
	var game_main = get_tree().get_first_node_in_group("game_main")
	if not game_main:
		# Fallback: recarregar cena completa
		get_tree().reload_current_scene()
		return
	
	# Limpa dados do save
	serialization.reset_to_new_game()
	
	# Restaura vida
	_stats.current_health = _stats.max_health
	_is_alive = true
	_can_play_dead_animation = true
	
	# Atualizar UI
	if global.ui_bars:
		global.ui_bars.update_bar("HealthBar", _stats.max_health)
	
	# Reabilitar física
	set_physics_process(true)
	set_process_input(true)
	
	# Reabilitar colisões
	set_collision_layer_value(1, true)
	set_collision_mask_value(4, true)
	set_collision_layer_value(9, false)
	set_collision_mask_value(9, false)
	
	# ✅ CARREGAR PRIMEIRA FASE
	var initial_level = "res://Scenes/Fases/Tebes/tebes_1_1.tscn"
	print("  🗺️ Carregando fase inicial: ", initial_level)
	
	if game_main.has_method("load_level"):
		game_main.load_level(initial_level, "")
	
	# Fade in
	await get_tree().create_timer(0.3).timeout
	TransitionScreen.fade_in_level()
	
	print("✅ ========== JOGO REINICIADO ==========")

func _activate_invincibility(duration: float) -> void:
	if _is_invincible:
		return
	
	_is_invincible = true
	set_collision_mask_value(4, false)
	# layer 7 (Enemy Body) permanece ativa — bloqueia HazardBlocker
	
	if not _character_texture or not _character_texture.material:
		_invencibility_timer.wait_time = duration
		_invencibility_timer.start()
		return
	
	_character_texture.modulate.a = 0.7
	_start_blink_effect(duration)
	_invencibility_timer.wait_time = duration
	_invencibility_timer.start()

func _start_blink_effect(duration: float) -> void:
	var blink_interval = 0.1
	var elapsed_time = 0.0
	
	while elapsed_time < duration:
		if not _is_invincible:
			_set_shader_blink_intensity(0.0)
			return
		
		# Piscar ON
		_set_shader_blink_intensity(1.0)
		await get_tree().create_timer(blink_interval).timeout
		elapsed_time += blink_interval
		
		if not _is_invincible or elapsed_time >= duration:
			_set_shader_blink_intensity(0.0)
			return
		
		# Piscar OFF
		_set_shader_blink_intensity(0.0)
		await get_tree().create_timer(blink_interval).timeout
		elapsed_time += blink_interval
	
	# Garantir que volta ao normal
	_set_shader_blink_intensity(0.0)

func _set_shader_blink_intensity(new_value: float) -> void:
	if not _character_texture:
		return
	
	if not _character_texture.material:
		return
	
	if not _character_texture.material.shader:
		return
	
	# Ativar/desativar blink + definir intensidade
	_character_texture.material.set_shader_parameter("blink_active", new_value > 0.0)
	_character_texture.material.set_shader_parameter("blink_intensity", new_value)

func _on_invencibility_timer_timeout() -> void:
	_is_invincible = false
	set_collision_mask_value(4, true)
	# layer 7 já estava ativa, não precisa reativar
	
	if _character_texture:
		_character_texture.modulate.a = 1.0


func petrify(_area) -> void:
	_character_texture.action_animation("Petrificado")
	set_physics_process(false)
	is_petrified = true
	stun_area = _area

func consume(_item_data: Dictionary) -> void:
	if is_consuming:
		return
	
	is_consuming = true
	
	# ✅ ATIVAR PARTÍCULAS DE CURA
	if _heal_1:
		_heal_1.emitting = true
	if _heal_2:
		_heal_2.emitting = true
	
	_character_texture.action_animation("Heal")
	set_physics_process(false)
	
	# ✅ AGUARDAR ANIMAÇÃO HEAL TERMINAR
	await _character_texture.animation_finished
	
	# ✅ CURAR APÓS A ANIMAÇÃO
	if _item_data.has("value"):
		_stats.update_health("increase", _item_data["value"])
	
	# ✅ DESATIVAR PARTÍCULAS APÓS CURA
	if _heal_1:
		_heal_1.emitting = false
	if _heal_2:
		_heal_2.emitting = false
	
	is_consuming = false
	set_physics_process(true)

func collect_item(_item: Dictionary, _equip_directly: bool = false) -> void:
	_inventory.add_item(_item, _equip_directly)
	

func get_additional_attack() -> int:
	return _additional_attributes["attack"]

# ========== FORÇA DO TOLA / CÁLCULO DE DANO ==========
# O dano de cada arma (no Inspector) é o dano com o ataque base 5.
# Quando a força do Tola sobe, TODAS as armas sobem na mesma proporção:
#   dano final = dano da arma × (força ÷ 5) × fogo
const ATTACK_REFERENCE: float = 5.0

func get_attack_power() -> int:
	"""Força total: base + Fragmentos de Força + equipamentos"""
	var power: int = _additional_attributes["attack"]
	if _stats:
		power += _stats.base_attack_damage + _stats.bonus_attack
	else:
		power += int(ATTACK_REFERENCE)
	return power

func scale_damage(weapon_damage: float, is_crit: bool = false) -> int:
	"""Escala o dano de uma arma pela força atual do Tola (fogo e itens incluídos).
	Crítico: dobra só a base (arma × força); o bônus % entra por cima, sem dobrar."""
	var multiplier: float = float(get_attack_power()) / ATTACK_REFERENCE
	
	# ✅ Causar dano = entrar em combate (todas as armas passam por aqui)
	if _item_effects:
		_item_effects.mark_combat()
	
	# ✅ Bônus em % SOMADOS: fogo + Lâmina do Contra-Ataque + Marca da Vingança
	var bonus_percent: float = 0.0
	if _subweapons and _subweapons.is_fire_active():
		bonus_percent += _subweapons.get_fire_damage_percent()
	if _item_effects:
		bonus_percent += _item_effects.get_damage_bonus_percent()
		# Teto total (padrão 60%)
		bonus_percent = min(bonus_percent, _item_effects.max_total_damage_bonus_percent)
	var _base_factor: float = 2.0 if is_crit else 1.0
	multiplier *= _base_factor + bonus_percent / 100.0
	return max(1, roundi(weapon_damage * multiplier))

# ========== VINHETA DE VIDA BAIXA ==========
func _update_low_health_vignette() -> void:
	var should_show: bool = false
	if _is_alive and _stats and _stats.max_health > 0:
		should_show = _stats.current_health <= _stats.max_health * low_health_threshold_percent / 100.0
	if should_show == _low_health_vignette_on:
		return
	_low_health_vignette_on = should_show
	# ❤️ Batimento cardíaco junto com a vinheta
	if _audio and _audio.has_method("set_low_health_heartbeat"):
		_audio.set_low_health_heartbeat(should_show)
	var vignette = get_node_or_null("/root/ScreenVignette")
	if not vignette:
		return
	if should_show:
		vignette.request("low_health", low_health_vignette_color, low_health_vignette_intensity, 0)
	else:
		vignette.release("low_health")

# ========== ÚLTIMO CHÃO SEGURO ==========
func _update_safe_ground() -> void:
	if _is_in_cinematic or not _is_alive or _on_ladder or not _is_on_stable_ground():
		_safe_ground_trail.clear()
		return
	_safe_ground_trail.append(global_position)
	if _safe_ground_trail.size() > SAFE_GROUND_DELAY_FRAMES:
		# Todos os frames da trilha foram em chão firme → o mais antigo é seguro
		last_safe_position = _safe_ground_trail.pop_front()

func _is_on_stable_ground() -> bool:
	"""Chão firme = TileMap ou StaticBody parado (não plataforma móvel, inimigo ou objeto empurrável)."""
	if not is_on_floor():
		return false
	for i in get_slide_collision_count():
		var col: KinematicCollision2D = get_slide_collision(i)
		if col.get_normal().y > -0.7:
			continue
		var body = col.get_collider()
		if body is TileMapLayer or body is TileMap:
			return true
		if body is StaticBody2D and not body is AnimatableBody2D:
			return true
	return false

func reset_safe_ground() -> void:
	"""Chamado ao posicionar o Tola numa fase (spawn/continue): o ponto de entrada vale como seguro."""
	_safe_ground_trail.clear()
	last_safe_position = global_position

func get_attack_speed_multiplier() -> float:
	"""Olhos de Falcão: velocidade das animações de ataque (1.25 = 25% mais rápido)"""
	return 1.0 + _additional_attributes.get("attack_speed", 0) / 100.0

func on_save_rest() -> void:
	"""Chamado ao descansar no save (HUD) e no respawn"""
	if _item_effects:
		_item_effects.on_rest()

func _on_attack_combo_timeout():
	_attack_index = 1

func is_player_alive() -> bool:
	return _is_alive


func _on_throw_cooldown_timeout() -> void:
	_has_axe = true

func animation_includes_combat() -> bool:
	var anim = _character_texture.animation
	return (anim.begins_with("Attack_") or 
			anim.begins_with("Throw_") or 
			anim == "Rolling" or 
			anim == "Back_Dash" or 
			anim == "AttackCrounch")

func _on_combat_stance_timer_timeout() -> void:
	# ✅ VERIFICAR INPUT DE MOVIMENTO (mais confiável que velocity.x)
	var movement_input = Input.get_axis("move_left", "move_right")
	
	var any_input = (
		Input.is_action_pressed("move_left") or 
		Input.is_action_pressed("move_right") or
		Input.is_action_pressed("jump") or
		Input.is_action_pressed("attack") or
		Input.is_action_pressed("dash") or
		Input.is_action_pressed("sub_weapon")
	)
	
	# ✅ SAIR DO COMBAT STANCE apenas se:
	# - NÃO tem input nenhum
	# - NÃO está se movendo (velocity.x)
	# - NÃO tem input de movimento (mais importante)
	# - Está no chão
	if not any_input and velocity.x == 0 and movement_input == 0 and is_on_floor():
		_in_combat_stance = false
	else:
		_combat_stance_timer.start()

func _on_hook_timer_timeout() -> void:
	_on_hook = false

func _on_combo_timer_timeout() -> void:
	pass

func _on_attack_1_timer_timeout() -> void:
	pass
	
	
func update_fire_state(state: bool) -> void:
	# O fogo não tem flag própria no CharacterSubweapon (é liberado pela arma equipada)
	if _subweapons and _subweapons.has_method("update_fire_state"):
		_subweapons.update_fire_state(state)


func _on_parry_voice_timer_timeout() -> void:
	"""Toca a voz do counter após 0.3 segundos do parry bem-sucedido"""
	if _audio:
		_audio.play_counter_voice()  # ✅ Novo nome

func update_map_state(state: bool) -> void:
	_has_map = state

# ========== MAPA ==========
var _pedido_mapa: int = 0

func _pode_abrir_mapa() -> bool:
	if not (_has_map or MapManager.debug_dar_mapa):
		return false
	if not MapManager.pode_abrir():
		return false
	if _is_in_cinematic or not _is_alive or is_consuming or is_petrified:
		return false
	if _on_ladder or on_ledge or _is_crouching or _is_frozen_by_effect:
		return false
	if not is_on_floor():
		return false
	if _skills and (_skills.is_on_hook() or _skills.is_on_hook_dash()):
		return false
	if _character_texture._is_on_action or _character_texture._is_in_rest_state:
		return false
	return true

func _abrir_mapa() -> void:
	_pedido_mapa += 1
	var pedido := _pedido_mapa
	velocity = Vector2.ZERO
	_in_combat_stance = false
	set_physics_process(false)
	_character_texture.action_animation("GetMap")
	await _character_texture.animation_finished
	# Cancelado: levou dano (a animação mudou) ou houve outro pedido depois
	if pedido != _pedido_mapa or _character_texture.animation != "GetMap":
		return
	if not _is_alive:
		return
	MapManager.abrir_tela()

## Chamado pelo MapManager quando o mapa fecha (o jogo já voltou a rodar)
func fechar_mapa_animacao() -> void:
	if not _is_alive:
		return
	if _character_texture.sprite_frames == null or not _character_texture.sprite_frames.has_animation("CloseMap"):
		return
	velocity = Vector2.ZERO
	set_physics_process(false)
	_character_texture.action_animation("CloseMap")

func update_dagger_state(_state: bool) -> void:
	if _subweapons:
		_subweapons.update_dagger_state(_state)

func trigger_rainbow_shine(duration: float = 1.0) -> void:
	_activate_rainbow_shine(duration)
	RainbowEcho.spawn(_character_texture, get_tree().current_scene)

func _activate_rainbow_shine(duration: float) -> void:
	if not _character_texture or not _character_texture.material:
		return
	
	if not _character_texture.material.shader:
		return
	
	_character_texture.material.set_shader_parameter("rainbow_active", true)
	
	var tween := create_tween()
	tween.tween_interval(duration)
	tween.tween_callback(_end_rainbow_shine)

func _end_rainbow_shine() -> void:
	if not is_instance_valid(self):
		return
	
	if _character_texture and _character_texture.material:
		_character_texture.material.set_shader_parameter("rainbow_active", false)


# ===== KNOCKBACK =====
func _apply_knockback(_entity, force: Vector2) -> void:
	"""Empurra a Tola para o lado oposto ao inimigo, com um impulso para cima."""
	var from_x: float = global_position.x
	if _entity is Node2D and is_instance_valid(_entity):
		from_x = _entity.global_position.x
	var dir: float = 1.0 if global_position.x >= from_x else -1.0
	
	# ✅ Olha para o inimigo durante todo o knockback (é empurrada de costas)
	_knockback_face_right = dir < 0.0
	_character_texture.apply_facing(_knockback_face_right)
	
	velocity.x = dir * force.x
	velocity.y = -force.y
	_is_knocked_back = true
	set_physics_process(true)
	
	# ✅ Impacto: tremida forte de tela e de controle (só no impacto)
	var camera = get_tree().get_first_node_in_group("camera")
	if camera and camera.has_method("shake_camera"):
		camera.shake_camera(_knockback_shake_force, _knockback_shake_duration)
	ControllerVibration.vibrate_custom(1.0, 1.0, 0.25)
	
	var timer := get_node_or_null("KnockbackTimer") as Timer
	if timer:
		timer.start(_knockback_duration)
	else:
		_is_knocked_back = false


func _on_knockback_timer_timeout() -> void:
	_is_knocked_back = false


# ==================== 🌊 NADO ====================

## Chamado pela AguaDinamica quando a Tola entra na área da água.
func entrar_agua(agua: Node2D) -> void:
	_agua_atual = agua


## Chamado pela AguaDinamica quando a Tola sai da área da água.
func sair_agua(agua: Node2D) -> void:
	if _agua_atual == agua:
		_agua_atual = null
		_is_swimming = false


func _get_swim_target_y() -> float:
	return _agua_atual.get_superficie_global() + _swim_float_offset


## Decide se está nadando neste frame. Entra no nado quando, descendo,
## alcança a altura de flutuação; acima da superfície (pulo) a física normal segue.
func _check_swim_state() -> bool:
	if _agua_atual == null or not is_instance_valid(_agua_atual):
		_agua_atual = null
		_is_swimming = false
		return false
	if not _is_alive or _on_ladder or on_ledge:
		_is_swimming = false
		return false
	if _is_swimming:
		return true
	if _skills.is_rolling() or _skills.is_on_hook_dash():
		return false
	if velocity.y >= 0.0 and global_position.y >= _get_swim_target_y() - 2.0:
		_start_swimming()
		return true
	return false


func _start_swimming() -> void:
	_is_swimming = true
	_is_crouching = false
	_attack_air_count = 0
	_on_floor = false
	# Freia a queda para parar em no máximo _swim_sink_max px abaixo da flutuação
	var vy: float = maxf(velocity.y, 0.0)
	_swim_entry_decel = maxf((vy * vy) / (2.0 * maxf(_swim_sink_max, 1.0)), _swim_rise_accel)
	if _character_texture:
		_character_texture._is_on_action = false
		_character_texture.play("Swim")


func _swim_physics(delta: float) -> void:
	var alvo := _get_swim_target_y()
	var desvio := global_position.y - alvo

	# Vertical: freia a queda (afunda um pouco) e depois volta suave à tona
	if velocity.y > 0.0 and desvio < _swim_sink_max:
		velocity.y = move_toward(velocity.y, 0.0, _swim_entry_decel * delta)
	else:
		if desvio >= _swim_sink_max and velocity.y > 0.0:
			velocity.y = 0.0
		velocity.y = move_toward(velocity.y, -desvio * _swim_rise_rate, _swim_rise_accel * delta)

	if not _is_in_cinematic:
		# Horizontal: só frente e trás
		var dir := Input.get_axis("move_left", "move_right")
		if dir != 0.0:
			velocity.x = dir * (_speed + _additional_attributes["move_speed"]) * _swim_speed_mult
		else:
			velocity.x = move_toward(velocity.x, 0.0, _speed)

		# Pulo: sai do nado; a gravidade volta até ela cair de novo na água
		if Input.is_action_just_pressed("jump"):
			_is_swimming = false
			jump_origin = global_position
			velocity.y = _jump_velocity
			if _agua_atual and _agua_atual.has_method("splash_em"):
				_agua_atual.splash_em(global_position.x)
			if _audio:
				_audio.play_jump()
	else:
		velocity.x = move_toward(velocity.x, 0.0, _speed)

	move_and_slide()
	_character_texture.animate(velocity)
