extends BaseEnemy
class_name Snake

var _can_attack: bool = true
var _queued_to_die: bool = false
# ===== ORDEM DOS ATAQUES (sorteio sem repetição) =====
# Cada rodada usa todos os ataques uma vez, em ordem aleatória ("saco" embaralhado).
# Ao começar uma rodada nova, o primeiro ataque nunca repete o último da anterior.
enum SnakeAttack { LINEAR, PENDULUM, SPECIAL }
var _attack_bag: Array[int] = []
var _last_attack: int = -1
var _current_attack: int = -1
## Ataque forçado por condição (ex.: Tola petrificada -> LINEAR). Não gasta o saco.
var _forced_attack: int = -1
var _is_player_on_right: bool = false  # ✅ NOVA VARIÁVEL
var _current_facing_right: bool = false  # ✅ Rastreia direção atual para evitar mudanças bruscas

# =====================================================================
# ESPELHAMENTO (virar para a direita)
# Todas as posições anotadas neste script (idle, ataques, pêndulo) estão
# escritas para o Basilisco OLHANDO PARA A ESQUERDA (padrão dos sprites).
# Ao olhar para a direita:
#   - dentro do HeadNNeck: x -> -x (_get_adjusted_position)
#   - o HeadNNeck e as áreas do corpo espelham em torno do centro do corpo
#     (BODY_PIVOT_X), porque a cena não está centrada em (0, 0)
#   - a DamageArea/Hurtbox da cabeça espelham em torno da própria cabeça
# =====================================================================
## Centro do corpo (Body.position.x): eixo do espelhamento
const BODY_PIVOT_X: float = -30.0
## Duração da troca de lado
const FACING_TWEEN_TIME: float = 0.3
# Posições X originais (lado esquerdo), capturadas da cena no _ready
var _body_mirror_nodes: Dictionary = {}   # nós espelhados em torno do BODY_PIVOT_X
var _head_mirror_nodes: Dictionary = {}   # nós espelhados em torno da cabeça (x -> -x)
var _headnneck_base_x: float = 0.0

@onready var _objects: Array = [
	$HeadNNeck/Head, $HeadNNeck/Neck1, $HeadNNeck/Neck2, $HeadNNeck/Neck3, $HeadNNeck/Neck4, $HeadNNeck/Neck5
]

var _multipliers_data: Array = [
	64, 40, 24, 10, 2, 1 
]

var _attack_multipliers: Array = [
	1.0,    # Head - movimento completo (100%)
	0.786,  # Neck1 - ~78.6% do movimento
	0.572,  # Neck2 - ~57.2% do movimento
	0.358,  # Neck3 - ~35.8% do movimento
	0.144,  # Neck4 - ~14.4% do movimento
	0.02    # Neck5 - APENAS 2% do movimento (quase imóvel)
]

var _idle_positions: Array = [
	Vector2(-45, -2),  # Head
	Vector2(-24, 0),   # Neck1
	Vector2(-12, 0),   # Neck2
	Vector2(-4, 0),    # Neck3
	Vector2(13, 0),    # Neck4
	Vector2(20, 0)     # ✅ Neck5 - mais próximo do corpo
]

var _special_attack_positions: Array = [
	Vector2(15, -90),   # Head
	Vector2(10, -65),   # Neck1
	Vector2(5, -45),    # Neck2
	Vector2(0, -25),    # Neck3
	Vector2(13, -2),    # Neck4
	Vector2(20, -1)     # ✅ Neck5 - movimento mínimo
]

# ✅ POSIÇÕES DO ATAQUE 2 - PÊNDULO CIRCULAR
var _attack_2_positions: Array = [
	Vector2(100, -4),   # Pos 1: Direita baixo
	Vector2(10, -100),  # Pos 2: Centro alto
	Vector2(-100, -4),  # Pos 3: Esquerda baixo
	Vector2(10, -100),  # Pos 4: Centro alto (volta)
	Vector2(100, -4)    # Pos 5: Direita baixo (completa ciclo)
]

var _attack_2_rotations: Array = [0, 90, 180, 270, 360]


@export_category("Snake Audio")
@export var _attack_start_audio: AudioStreamPlayer
@export var _attack_1_audio: AudioStreamPlayer
@export var _attack_2_audio: AudioStreamPlayer
@export var _attack_special_audio: AudioStreamPlayer

@export_category("Stats")
@export var _attack_damage: int = 10
## Knockback dos golpes da cabeça (Linear e Pêndulo) na Tola (x = lado, y = para cima)
@export var _attack_knockback: Vector2 = Vector2(280, 180)
@export var snake_health: int = 30

@export_category("Parry")
## Quanto a cabeça é jogada para trás ao bater na defesa da Tola (px); o pescoço acompanha.
@export var _parry_knockback_dist: float = 48.0
## Duração do recuo da cabeça (s).
@export var _parry_knockback_time: float = 0.2
## Tempo atordoado depois do recuo, antes de voltar ao idle (s).
## Tempo parado depois do parry: é a janela para o Counter acertar (s).
@export var _parry_stun_time: float = 1.0
## Tempo que a cabeça fica recuada depois do knockback, antes de voltar ao idle (s).
@export var _parry_recoil_hold: float = 0.3

## Id do ataque atual: o parry incrementa e as esperas do golpe antigo param.
var _attack_gen: int = 0
var _snake_tweens: Array[Tween] = []
var _pendulum_saved_flips: Array = []
var _is_parry_stunned: bool = false
var _parry_recoiled: bool = false

func _ready() -> void:
	super._ready()
	# ✅ Golpe na cabeça toca o som de acerto novo (Hit Base) na Tola
	var _hurt_cabeca := get_node_or_null("HeadNNeck/Head/Hurtbox")
	if _hurt_cabeca:
		_hurt_cabeca.set_meta("usar_som_hit_base", true)
	
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_enemy_health = snake_health
	
	print("🐍 === SNAKE INICIALIZADA ===")
	
	# ✅ CONECTAR HURTBOX DO CORPO (SnakeHurtbox na raiz)
	print("🐍 === VERIFICANDO HURTBOX DO CORPO ===")
	
	if has_node("SnakeHurtbox"):
		var body_hurtbox = get_node("SnakeHurtbox")
		print("   ✅ CORPO encontrado: SnakeHurtbox")
		print("   - Collision Layer: ", body_hurtbox.collision_layer)
		print("   - Collision Mask: ", body_hurtbox.collision_mask)
		
		# Conectar sinais do corpo
		body_hurtbox.area_entered.connect(_on_snakebody_area_entered)
		body_hurtbox.body_entered.connect(_on_snakebody_body_entered)
		print("✅ Sinais do CORPO conectados!")
	elif _hurtbox_detection:
		print("   ⚠️ Usando _hurtbox_detection como corpo")
		_hurtbox_detection.area_entered.connect(_on_snakebody_area_entered)
		_hurtbox_detection.body_entered.connect(_on_snakebody_body_entered)
		print("✅ Sinais do CORPO conectados via _hurtbox_detection!")
	else:
		print("❌ Hurtbox do corpo NÃO encontrada!")
	
	# ✅ CONECTAR HURTBOX DA CABEÇA
	print("🐍 === VERIFICANDO HURTBOX DA CABEÇA ===")
	
	if $HeadNNeck/Head.has_node("Hurtbox"):
		var head_hurtbox = $HeadNNeck/Head.get_node("Hurtbox")
		print("   ✅ CABEÇA encontrada: HeadNNeck/Head/Hurtbox")
		print("   - Collision Layer: ", head_hurtbox.collision_layer)
		print("   - Collision Mask: ", head_hurtbox.collision_mask)
		
		# Conectar sinais da cabeça
		head_hurtbox.area_entered.connect(_on_snakehead_area_entered)
		head_hurtbox.body_entered.connect(_on_snakehead_body_entered)
		print("✅ Sinais da CABEÇA conectados!")
	else:
		print("❌ Hurtbox da cabeça NÃO encontrada!")
	
	# ✅ DEFINIR POSIÇÕES INICIAIS
	for i in range(_objects.size()):
		_objects[i].position = _idle_positions[i]
	
	_capture_mirror_bases()


# ✅ NOVA FUNÇÃO: Atualiza direção baseada na posição do player (SEM teleporte)
func _update_facing_direction(smooth: bool = true) -> void:
	if not is_instance_valid(_player_in_range):
		return
	
	# Verifica se o player está à direita
	var player_direction = _player_in_range.global_position.x - global_position.x
	_is_player_on_right = player_direction > 0
	
	# ✅ SE A DIREÇÃO MUDOU, faz transição suave
	if _current_facing_right != _is_player_on_right:
		_current_facing_right = _is_player_on_right
		
		# ✅ APLICAR FLIP.H em todos os segmentos (exceto no Attack 2)
		for obj in _objects:
			if obj:
				obj.flip_h = _is_player_on_right
		
		# ✅ Corpo, base do pescoço e áreas trocam de lado
		_apply_facing(smooth)
		
		# ✅ TRANSIÇÃO SUAVE para as novas posições idle
		if smooth:
			for i in range(_objects.size()):
				var target_pos = _get_adjusted_position(_idle_positions[i])
				var tween = get_tree().create_tween()
				tween.tween_property(_objects[i], "position", target_pos, 0.3).set_ease(Tween.EASE_IN_OUT)


# ✅ NOVA FUNÇÃO: Retorna posições ajustadas baseado na direção
func _get_adjusted_position(base_position: Vector2) -> Vector2:
	if _is_player_on_right:
		return Vector2(-base_position.x, base_position.y)
	return base_position


# ✅ Pivô do espelhamento: guarda as posições X originais (lado esquerdo)
func _capture_mirror_bases() -> void:
	_headnneck_base_x = $HeadNNeck.position.x
	for path in ["Collision", "SnakeHurtbox/Collision", "AttackArea/Collision", "DetectionArea/Collision", "EnemyStepAreaBody/CollisionShape2D"]:
		var n := get_node_or_null(path) as Node2D
		if n:
			_body_mirror_nodes[n] = n.position.x
	var head: Node = $HeadNNeck/Head
	for path in ["DamageArea/Collision", "Hurtbox/Collision", "EnemyStepArea/CollisionShape2D2", "AttackTellMarker"]:
		var n := head.get_node_or_null(path) as Node2D
		if n:
			_head_mirror_nodes[n] = n.position.x


func _mirror_body_x(base_x: float) -> float:
	return 2.0 * BODY_PIVOT_X - base_x if _current_facing_right else base_x


# ✅ Vira corpo, base do pescoço e áreas para o lado atual
func _apply_facing(smooth: bool = true) -> void:
	if has_node("Body"):
		$Body.flip_h = _current_facing_right
	
	var neck_x := _mirror_body_x(_headnneck_base_x)
	if smooth:
		var t := get_tree().create_tween()
		t.tween_property($HeadNNeck, "position:x", neck_x, FACING_TWEEN_TIME).set_ease(Tween.EASE_IN_OUT)
	else:
		$HeadNNeck.position.x = neck_x
	
	for n in _body_mirror_nodes:
		if is_instance_valid(n):
			n.position.x = _mirror_body_x(_body_mirror_nodes[n])
	for n in _head_mirror_nodes:
		if is_instance_valid(n):
			n.position.x = -_head_mirror_nodes[n] if _current_facing_right else _head_mirror_nodes[n]


# ✅ Rotação espelhada (pêndulo): r -> -r ao olhar para a direita
func _get_adjusted_rotation(base_degrees: float) -> float:
	return -base_degrees if _current_facing_right else base_degrees


func _get_limited_neck_position(neck_index: int, target_pos: Vector2) -> Vector2:
	# ✅ APENAS O NECK5 É LIMITADO
	if neck_index == 5:  # Neck5 - movimento mínimo
		# ✅ Limite em torno do idle JÁ CONVERTIDO para o lado atual
		var idle_pos = _get_adjusted_position(_idle_positions[neck_index])
		var delta = target_pos - idle_pos
		delta.x = clamp(delta.x, -2, 2)  # Máximo 2px
		delta.y = clamp(delta.y, -2, 2)
		return idle_pos + delta
	else:
		return target_pos


func _physics_process(_delta: float) -> void:
	pass


func _process(_delta: float) -> void:
	if _queued_to_die or not _is_alive:
		return
	
	# ✅ ATUALIZAR DIREÇÃO CONTINUAMENTE DURANTE IDLE (com transição suave)
	if _can_attack and is_instance_valid(_player_in_range):
		_update_facing_direction(true)
	
	if is_instance_valid(_player_in_range) and _can_attack:
		var _moving_direction: Vector2 = global_position.direction_to(
			_player_in_range.global_position
		)
		
		var _moving_distance: float = global_position.distance_to(
			_player_in_range.global_position
		) * 0.8
		
		# ✅ SOM DE ANTECIPAÇÃO
		if _attack_start_audio:
			_attack_start_audio.play()
		
		# ✅ Sorteia o próximo ataque da rodada
		_current_attack = _pick_next_attack()
		
		$Animation.play("attack_anticipation")
		_can_attack = false
		var gen := _attack_gen
		
		# ✅ Aviso de ataque poderoso na cabeça, na antecipação do ataque especial
		if _current_attack == SnakeAttack.SPECIAL:
			var tell_marker := $HeadNNeck/Head.get_node_or_null("AttackTellMarker") as Marker2D
			if tell_marker:
				AttackTellFX.spawn(tell_marker, true, _current_facing_right)
		
		await $Animation.animation_finished
		if gen != _attack_gen: return
		
		if _queued_to_die or not _is_alive:
			return
		
		# ✅ ATAQUE 1 - Linear com pescoço proporcional
		if _current_attack == SnakeAttack.LINEAR:
			await _execute_attack_1(_moving_direction, _moving_distance)
			if gen != _attack_gen: return
			return
		
		# ✅ ATAQUE 2 - PÊNDULO
		if _current_attack == SnakeAttack.PENDULUM:
			if _attack_2_audio:
				_attack_2_audio.play()
			
			await _perform_pendulum_attack()
			if gen != _attack_gen: return
			return
			
		# ✅ ATAQUE ESPECIAL - Subida com StunArea
		if _current_attack == SnakeAttack.SPECIAL:
			if _attack_special_audio:
				_attack_special_audio.play()
			
			for i in range(_objects.size()):
				var _tween: Tween = _tw()
				var _delay: float = i * 0.05
				
				_tween.tween_property(
					_objects[i], "position", _get_adjusted_position(_special_attack_positions[i]), 0.3 + _delay
				).set_ease(Tween.EASE_OUT)
			
			$Animation.play("special_attack")
			$CooldownTimer.start(3.0)
	
			if is_instance_valid(_player_in_range):
				var target_position: Vector2 = _player_in_range.global_position
				var _stun_area: StunArea = load("res://Scenes/Inimigos/stun_area.tscn").instantiate()
				get_tree().root.call_deferred("add_child", _stun_area)
				_stun_area.global_position = target_position


# ===== DANO DA CABEÇA =====
# Liga no começo do movimento de ataque (bote / balanço) e desliga ao voltar pro idle.
func _set_head_damage(active: bool) -> void:
	var col := $HeadNNeck/Head.get_node_or_null("DamageArea/Collision") as CollisionShape2D
	if col:
		col.set_deferred("disabled", not active)


# ===== SORTEIO DOS ATAQUES =====
func _pick_next_attack() -> int:
	# Ataque forçado por condição tem prioridade e não gasta o saco
	if _forced_attack != -1:
		var forced := _forced_attack
		_forced_attack = -1
		return forced
	
	var starting_round := _attack_bag.is_empty()
	if starting_round:
		_attack_bag = [SnakeAttack.LINEAR, SnakeAttack.PENDULUM, SnakeAttack.SPECIAL]
	
	# Só os ataques possíveis agora (condições de cada golpe)
	var options: Array[int] = []
	for a in _attack_bag:
		if _is_attack_allowed(a):
			options.append(a)
	
	# Início de rodada: não repetir o último ataque da rodada anterior
	if starting_round and options.size() > 1:
		options.erase(_last_attack)
	
	# Nenhum possível agora: usa o Linear sem gastar o saco
	if options.is_empty():
		return SnakeAttack.LINEAR
	
	var chosen: int = options.pick_random()
	_attack_bag.erase(chosen)
	_last_attack = chosen
	return chosen


func _is_attack_allowed(attack: int) -> bool:
	match attack:
		SnakeAttack.SPECIAL:
			# Não petrifica quem já está petrificado
			return not _is_player_petrified()
	return true


func _is_player_petrified() -> bool:
	if not is_instance_valid(_player_in_range):
		return false
	if "is_petrified" in _player_in_range:
		return bool(_player_in_range.get("is_petrified"))
	return false


# ✅ FUNÇÃO: Executa o Ataque 1
func _execute_attack_1(_moving_direction: Vector2, _moving_distance: float) -> void:
	var gen := _attack_gen
	# ===== ANTECIPAÇÃO DO ATAQUE 1 =====
	# Movimento em cascata: Neck5 → Neck4 → Neck3 → Neck2 → Neck1 → Head
	for neck_index in range(_objects.size() - 1, 0, -1):
		var neck = _objects[neck_index]
		var proportion = _attack_multipliers[neck_index]
		var neck_target = _get_adjusted_position(Vector2(-9, -10)) * proportion
		
		# ✅ APLICAR LIMITAÇÃO NO NECK5
		neck_target = _get_limited_neck_position(neck_index, neck_target)
		
		var neck_tween = _tw()
		neck_tween.tween_property(neck, "position", neck_target, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		
		await get_tree().create_timer(0.05).timeout
		if gen != _attack_gen: return
	
	# Cabeça vai para posição de antecipação
	var head = _objects[0]
	var anticipation_tween = _tw()
	anticipation_tween.tween_property(head, "position", _get_adjusted_position(Vector2(-9, -10)), 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	
	await anticipation_tween.finished
	if gen != _attack_gen: return
	await get_tree().create_timer(0.1).timeout  # Pequena pausa
	if gen != _attack_gen: return
	
	# ===== ATAQUE LINEAR =====
	_set_head_damage(true)  # dano ligado durante todo o bote
	if _attack_1_audio:
		_attack_1_audio.play()
	
	for i in range(_objects.size()):
		var _tween: Tween = _tw()
		var _segment_distance: float = _moving_distance * _attack_multipliers[i]
		var target = _moving_direction * _segment_distance
		
		# ✅ APLICAR LIMITAÇÃO NO NECK5
		if i == 5:
			target = _get_limited_neck_position(i, target)
		
		_tween.parallel().tween_property(
			_objects[i], "position", target, 0.4
		).set_ease(Tween.EASE_IN_OUT)
		
		await get_tree().create_timer(0.0825).timeout
		if gen != _attack_gen: return
		
	$Animation.play("attack")


func _perform_pendulum_attack() -> void:
	var gen := _attack_gen
	var head = _objects[0]
	
	$Animation.play("attack_anticipation")
	
	# ✅ DESABILITAR FLIP.H DURANTE O ATAQUE 2
	_pendulum_saved_flips = []
	for obj in _objects:
		_pendulum_saved_flips.append(obj.flip_h)
		# ✅ Flip do lado atual; o espelho da rotação é feito por _get_adjusted_rotation
		obj.flip_h = _current_facing_right
	
	# ===== ANTECIPAÇÃO DO ATAQUE 2 =====
	for neck_index in range(_objects.size() - 1, 0, -1):
		var neck = _objects[neck_index]
		var proportion = _attack_multipliers[neck_index]
		var neck_target = _get_adjusted_position(Vector2(-9, -40)) * proportion
		neck_target = _get_limited_neck_position(neck_index, neck_target)
		
		var neck_tween = _tw()
		neck_tween.tween_property(neck, "position", neck_target, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		await get_tree().create_timer(0.05).timeout
		if gen != _attack_gen: return
	
	var anticipation_tween = _tw()
	anticipation_tween.set_parallel(true)
	anticipation_tween.tween_property(head, "position", _get_adjusted_position(Vector2(-9, -40)), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	anticipation_tween.tween_property(head, "rotation_degrees", _get_adjusted_rotation(0), 0.3).set_ease(Tween.EASE_OUT)
	await anticipation_tween.finished
	if gen != _attack_gen: return
	await get_tree().create_timer(0.1).timeout
	if gen != _attack_gen: return
	
	# Movimento 2: posição inicial do pêndulo
	for neck_index in range(_objects.size() - 1, 0, -1):
		var neck = _objects[neck_index]
		var proportion = _attack_multipliers[neck_index]
		var neck_target = _get_adjusted_position(Vector2(-100, 5)) * proportion
		neck_target = _get_limited_neck_position(neck_index, neck_target)
		
		var neck_tween = _tw()
		neck_tween.tween_property(neck, "position", neck_target, 0.4).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
		await get_tree().create_timer(0.05).timeout
		if gen != _attack_gen: return
	
	var start_tween = _tw()
	start_tween.set_parallel(true)
	start_tween.tween_property(head, "position", _get_adjusted_position(Vector2(-100, 5)), 0.4).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	start_tween.tween_property(head, "rotation_degrees", _get_adjusted_rotation(0), 0.4).set_ease(Tween.EASE_IN_OUT)
	await start_tween.finished
	if gen != _attack_gen: return
	
	var speed_normal = 0.3
	var speed_fast = 0.15
	
	if _attack_2_audio:
		_attack_2_audio.play()
	
	_set_head_damage(true)  # dano ligado durante todo o balanço
	for cycle in range(2):
		# ===== IDA: Esquerda → Centro → Direita =====
		for neck_index in range(_objects.size() - 1, 0, -1):
			var neck = _objects[neck_index]
			var proportion = _attack_multipliers[neck_index]
			var mid_pos = _get_adjusted_position(Vector2(10, -100)) * proportion
			mid_pos = _get_limited_neck_position(neck_index, mid_pos)
			
			var tween_neck_1 = _tw()
			tween_neck_1.tween_property(neck, "position", mid_pos, speed_normal).set_trans(Tween.TRANS_LINEAR)
			await get_tree().create_timer(0.05).timeout
			if gen != _attack_gen: return
		
		var tween_head_1 = _tw()
		tween_head_1.set_parallel(true)
		tween_head_1.tween_property(head, "position", _get_adjusted_position(Vector2(10, -100)), speed_normal).set_trans(Tween.TRANS_LINEAR)
		tween_head_1.tween_property(head, "rotation_degrees", _get_adjusted_rotation(90), speed_normal).set_trans(Tween.TRANS_LINEAR)
		await tween_head_1.finished
		if gen != _attack_gen: return
		
		for neck_index in range(_objects.size() - 1, 0, -1):
			var neck = _objects[neck_index]
			var proportion = _attack_multipliers[neck_index]
			var end_pos = _get_adjusted_position(Vector2(100, 5)) * proportion
			end_pos = _get_limited_neck_position(neck_index, end_pos)
			
			var tween_neck_2 = _tw()
			tween_neck_2.tween_property(neck, "position", end_pos, speed_fast).set_trans(Tween.TRANS_LINEAR)
			await get_tree().create_timer(0.05).timeout
			if gen != _attack_gen: return
		
		var tween_head_2 = _tw()
		tween_head_2.set_parallel(true)
		tween_head_2.tween_property(head, "position", _get_adjusted_position(Vector2(100, 5)), speed_fast).set_trans(Tween.TRANS_LINEAR)
		tween_head_2.tween_property(head, "rotation_degrees", _get_adjusted_rotation(180), speed_fast).set_trans(Tween.TRANS_LINEAR)
		await tween_head_2.finished
		if gen != _attack_gen: return
		
		if _attack_2_audio:
			_attack_2_audio.play()
		
		var camera = get_tree().get_first_node_in_group("camera")
		if camera:
			camera.shake_camera(0.5, 0.15)
		await get_tree().create_timer(0.1).timeout
		if gen != _attack_gen: return
		
		# ===== VOLTA: Direita → Centro → Esquerda =====
		for neck_index in range(_objects.size() - 1, 0, -1):
			var neck = _objects[neck_index]
			var proportion = _attack_multipliers[neck_index]
			var mid_pos = _get_adjusted_position(Vector2(10, -100)) * proportion
			mid_pos = _get_limited_neck_position(neck_index, mid_pos)
			
			var tween_neck_1 = _tw()
			tween_neck_1.tween_property(neck, "position", mid_pos, speed_fast).set_trans(Tween.TRANS_LINEAR)
			await get_tree().create_timer(0.05).timeout
			if gen != _attack_gen: return
		
		var tween_head_volta_1 = _tw()
		tween_head_volta_1.set_parallel(true)
		tween_head_volta_1.tween_property(head, "position", _get_adjusted_position(Vector2(10, -100)), speed_fast).set_trans(Tween.TRANS_LINEAR)
		tween_head_volta_1.tween_property(head, "rotation_degrees", _get_adjusted_rotation(90), speed_fast).set_trans(Tween.TRANS_LINEAR)
		await tween_head_volta_1.finished
		if gen != _attack_gen: return
		
		for neck_index in range(_objects.size() - 1, 0, -1):
			var neck = _objects[neck_index]
			var proportion = _attack_multipliers[neck_index]
			var end_pos = _get_adjusted_position(Vector2(-100, 5)) * proportion
			end_pos = _get_limited_neck_position(neck_index, end_pos)
			
			var tween_neck_2 = _tw()
			tween_neck_2.tween_property(neck, "position", end_pos, speed_normal).set_trans(Tween.TRANS_LINEAR)
			await get_tree().create_timer(0.05).timeout
			if gen != _attack_gen: return
		
		var tween_head_volta_2 = _tw()
		tween_head_volta_2.set_parallel(true)
		tween_head_volta_2.tween_property(head, "position", _get_adjusted_position(Vector2(-100, 5)), speed_normal).set_trans(Tween.TRANS_LINEAR)
		tween_head_volta_2.tween_property(head, "rotation_degrees", _get_adjusted_rotation(0), speed_normal).set_trans(Tween.TRANS_LINEAR)
		await tween_head_volta_2.finished
		if gen != _attack_gen: return
		
		if _attack_2_audio:
			_attack_2_audio.play()
		
		if camera:
			camera.shake_camera(0.5, 0.15)
		await get_tree().create_timer(0.1).timeout
		if gen != _attack_gen: return
	
	# ✅ RESTAURAR FLIP.H APÓS ATTACK 2
	for i in range(_objects.size()):
		_objects[i].flip_h = _pendulum_saved_flips[i]
	_pendulum_saved_flips = []
	
	$Animation.play("attack")


# ✅ NOVA FUNÇÃO: Detecta quando a espada atinge a hurtbox
func _on_hurtbox_area_entered(area: Area2D) -> void:
	print("🎯 Snake detectou área: ", area.name, " | Grupos: ", area.get_groups())
	
	if _queued_to_die or not _is_alive:
		return
	
	# Verificar se é ataque do player
	if area.is_in_group("player_attack") or "Attack" in area.name:
		var damage = area.get("damage")
		if damage == null:
			damage = 10
		
		print("💥 Snake recebeu ", damage, " de dano!")
		
		# ✅ Usar a função update_health customizada do Snake
		var player = get_tree().get_first_node_in_group("player")
		if player:
			update_health(damage, player)


func update_health(_damage: int, _entity) -> void:
	if not _is_alive or _queued_to_die:
		return
		
	_enemy_health -= _damage
	
	if _enemy_health <= 0:
		_die()
		return
	
	if _hit_audio:
		_hit_audio.play()
		
	var tween = get_tree().create_tween()
	tween.tween_method(_set_shader_blink_intensity, 1.0, 0.0, 0.4)
	
	# ⚔️ Counter acertou com ele atordoado pelo parry: agora sim a cabeça recua
	if _is_parry_stunned and not _parry_recoiled:
		_parry_recoil()
	
	var camera = get_tree().get_first_node_in_group("camera")
	if camera:
		camera.shake_camera(1, 0.1)
	
	_particle_2d.restart()
	_particle_2d.emitting = true


func _die() -> void:
	if _queued_to_die:
		return
		
	_queued_to_die = true
	_is_alive = false
	_can_attack = false
	
	# ✅ Cancelar tweens e resetar posições
	for obj in _objects:
		if obj:
			var tweens = get_tree().get_processed_tweens()
			for tween in tweens:
				if tween.is_valid():
					tween.kill()
	
	if $Animation.is_playing():
		$Animation.stop()
	
	var head = _objects[0]
	head.rotation_degrees = 0
	for i in range(_objects.size()):
		_objects[i].position = _get_adjusted_position(_idle_positions[i])
	
	# ✅ Desabilitar colisões da cabeça
	if $HeadNNeck/Head.has_node("DamageArea"):
		var head_damage_area = $HeadNNeck/Head.get_node("DamageArea")
		if head_damage_area.has_node("Collision"):
			head_damage_area.get_node("Collision").set_deferred("disabled", true)
	
	# ✅ USAR _hurtbox_detection (não _hurtbox)
	if _hurtbox_detection and _hurtbox_detection.has_node("Collision"):
		_hurtbox_detection.get_node("Collision").set_deferred("disabled", true)
	
	# ✅ ADICIONAR ISSO AQUI:
	if has_node("SnakeHurtbox"):
		var snake_hurtbox = get_node("SnakeHurtbox")
		if snake_hurtbox.has_node("Collision"):
			snake_hurtbox.get_node("Collision").set_deferred("disabled", true)
	
	
	if has_node("AttackArea"):
		var attack_area = get_node("AttackArea")
		if attack_area.has_node("Collision"):
			attack_area.get_node("Collision").set_deferred("disabled", true)
	
	if has_node("DetectionArea"):
		var detection_area = get_node("DetectionArea")
		if detection_area.has_node("Collision"):
			detection_area.get_node("Collision").set_deferred("disabled", true)
	
	set_collision_layer_value(4, false)
	set_collision_mask_value(1, false)
	
	var camera = get_tree().get_first_node_in_group("camera")
	if camera:
		camera.shake_camera(1, 0.1)
	
	# ✅ Ativar partículas
	if _particle_2d:
		_particle_2d.visible = true
		_particle_2d.restart()
		_particle_2d.emitting = true
	
	_drop_items()
	
	$Animation.play("death")
	
	# ✅ Áudio de morte
	if _dead_audio:
		_dead_audio.play()
		await _dead_audio.finished
	
	queue_free()


func _set_shader_blink_intensity(newValue: float) -> void:
	if $Body and $Body.material:
		if $Body.material.shader:
			$Body.material.set_shader_parameter("blink_active", newValue > 0.0)
			$Body.material.set_shader_parameter("blink_intensity", newValue)
	
	for _object in _objects:
		if not _object:
			continue
			
		if not _object.material:
			continue
			
		if not _object.material.shader:
			continue
		
		_object.material.set_shader_parameter("blink_active", newValue > 0.0)
		_object.material.set_shader_parameter("blink_intensity", newValue)
		
		
func _on_cooldown_timer_timeout() -> void:
	if _queued_to_die or not _is_alive:
		return
	
	# ✅ VERIFICAÇÃO APÓS ATAQUE ESPECIAL
	if _current_attack == SnakeAttack.SPECIAL:
		_current_attack = -1
		# ✅ VERIFICAR SE O PLAYER ESTÁ PETRIFICADO
		var is_player_petrified = false
		
		if is_instance_valid(_player_in_range):
			var player = _player_in_range as BaseCharacter
			if player and "is_petrified" in player:
				is_player_petrified = player.is_petrified
		
		# ✅ SE ESTÁ PETRIFICADO, FORÇA ATAQUE 1 IMEDIATO
		if is_player_petrified:
			print("🐍 Player petrificado detectado após Special Attack! Forçando Ataque 1...")
			_forced_attack = SnakeAttack.LINEAR  # Punição: Ataque 1 (fora do sorteio)
			_return_to_idle()
			$Animation.play("idle")
			
			# ✅ AGUARDAR UM MOMENTO CURTO E ATACAR
			await get_tree().create_timer(0.3).timeout
			_can_attack = true  # Libera para atacar imediatamente
			return
		
		# ✅ SE NÃO ESTÁ PETRIFICADO, CONTINUA CICLO NORMAL
		_return_to_idle()
		$Animation.play("idle")
		$CooldownTimer.start(2.0)
		return
		
	_can_attack = true


func _return_to_idle() -> void:
	var head = _objects[0]
	
	# ✅ RESETAR ROTAÇÃO DA CABEÇA
	var tween = _tw()
	tween.set_parallel(true)
	tween.tween_property(head, "rotation_degrees", 0, 0.5).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(head, "position", _get_adjusted_position(_idle_positions[0]), 0.5).set_ease(Tween.EASE_IN_OUT)
	
	# Retornar demais segmentos
	for i in range(1, _objects.size()):
		var _segment_tween: Tween = _tw()
		_segment_tween.tween_property(
			_objects[i], "position", _get_adjusted_position(_idle_positions[i]), 0.5
		).set_ease(Tween.EASE_IN_OUT)
	
	
func _on_animation_finished(_anim_name: StringName) -> void:
	if _anim_name == "death":
		return
		
	if _queued_to_die or not _is_alive:
		return
		
	if _anim_name == "attack":
		var gen := _attack_gen
		$Animation.play("idle")
		_set_head_damage(false)  # golpe acabou: cabeça volta a ser inofensiva
		
		# ✅ RESETAR ROTAÇÃO DA CABEÇA E VOLTAR PARA IDLE AJUSTADO
		var head = _objects[0]
		var head_tween = _tw()
		head_tween.set_parallel(true)
		head_tween.tween_property(head, "rotation_degrees", 0, 1.0).set_ease(Tween.EASE_IN_OUT)
		head_tween.tween_property(head, "position", _get_adjusted_position(_idle_positions[0]), 1.0).set_ease(Tween.EASE_IN_OUT)
		
		for i in range(1, _objects.size()):
			var _tween: Tween = _tw()
			_tween.parallel().tween_property(
				_objects[i], "position", _get_adjusted_position(_idle_positions[i]), 1.0
			).set_ease(Tween.EASE_IN_OUT)
			
			await get_tree().create_timer(0.0825).timeout
			if gen != _attack_gen: return
			
		await get_tree().create_timer(1.0).timeout
		if gen != _attack_gen: return
		_can_attack = true


func _on_damage_area_body_entered(_body: Node2D) -> void:
	if _queued_to_die or not _is_alive:
		return
		
	if _body is BaseCharacter:
		_body.update_health(_attack_damage, self, _attack_knockback)


func _drop_items() -> void:
	"""Dropa itens quando o inimigo morre"""
	var drop_data = _get_drop_items()
	
	for item_key in drop_data:
		var item = drop_data[item_key]
		var rand_value = randf()
		
		# Verifica probabilidade de spawn
		if rand_value < item["spawn_probability"]:
			var amount_range = item["amount_to_drop"]
			var amount = randi_range(amount_range[0], amount_range[1])
			
			# Spawna cada fragmento
			for i in range(amount):
				var collectable_item = load("res://Scenes/Collectables/collectable_item.tscn").instantiate()
				collectable_item.item_texture = item["path"]
				collectable_item.item_data = {
					"name": item["name"],
					"type": item["type"],
					"description": item["description"],
					"value": item["value"],
					"amount": 1  # Cada instância vale 1
				}
				collectable_item.global_position = global_position
				
				get_tree().current_scene.call_deferred("add_child", collectable_item)


func _get_drop_items() -> Dictionary:
	return {
		"small_shards": {
			"name": "Small Shards",
			"path": "res://sprites/Items/small_fragment.png",
			"type": "resource",
			"description": "A small shard, sells for money",
			"value": 1,
			"spawn_probability": 0.80,
			"amount_to_drop": [3, 7]
		},
		
		"medium_shards": {
			"name": "Medium Shards",
			"path": "res://sprites/Items/medium_fragment.png",
			"type": "resource",
			"description": "A shard, sells for money",
			"value": 10,
			"spawn_probability": 0.20,
			"amount_to_drop": [1, 2]
		}
	}





# ===== HURTBOX DO CORPO (SnakeHurtbox na raiz) =====
func _on_snakebody_area_entered(area: Area2D) -> void:
	print("🎯 CORPO detectou área: ", area.name, " | Grupos: ", area.get_groups())
	
	if _queued_to_die or not _is_alive:
		return
	
	if area.is_in_group("player_attack") or "Attack" in area.name:
		var damage = area.get("damage")
		if damage == null:
			damage = 10
		
		print("💥 CORPO recebeu ", damage, " de dano!")
		
		var player = get_tree().get_first_node_in_group("player")
		if player:
			update_health(damage, player)


func _on_snakebody_body_entered(body: Node2D) -> void:
	print("🎯 CORPO detectou body: ", body.name, " | Classe: ", body.get_class())
	
	if _queued_to_die or not _is_alive:
		return
	
	if body is ProjectileSpear:
		var spear := body as ProjectileSpear
		var damage := spear._attack_damage
		
		print("💥 CORPO recebeu ", damage, " de dano da lança!")
		
		var player = get_tree().get_first_node_in_group("player")
		if player:
			update_health(damage, player)


# ===== HURTBOX DA CABEÇA (Head/Hurtbox) =====
func _on_snakehead_area_entered(area: Area2D) -> void:
	print("🎯 CABEÇA detectou área: ", area.name, " | Grupos: ", area.get_groups())
	
	if _queued_to_die or not _is_alive:
		return
	
	if area.is_in_group("player_attack") or "Attack" in area.name:
		var damage = area.get("damage")
		if damage == null:
			damage = 10
		
		print("💥 CABEÇA recebeu ", damage, " de dano!")
		
		var player = get_tree().get_first_node_in_group("player")
		if player:
			update_health(damage, player)


func _on_snakehead_body_entered(body: Node2D) -> void:
	print("🎯 CABEÇA detectou body: ", body.name, " | Classe: ", body.get_class())
	
	if _queued_to_die or not _is_alive:
		return
	
	if body is ProjectileSpear:
		var spear := body as ProjectileSpear
		var damage := spear._attack_damage
		
		print("💥 CABEÇA recebeu ", damage, " de dano da lança!")
		
		var player = get_tree().get_first_node_in_group("player")
		if player:
			update_health(damage, player)


# ===== PARRY =====
## Cria um tween do ataque e guarda, para o parry poder cortar o golpe.
func _tw() -> Tween:
	var t := get_tree().create_tween()
	_snake_tweens = _snake_tweens.filter(func(x): return x.is_valid())
	_snake_tweens.append(t)
	return t


func _kill_snake_tweens() -> void:
	for t in _snake_tweens:
		if t.is_valid():
			t.kill()
	_snake_tweens.clear()


## Chamado pela Tola no parry: a cabeça PARA no toque e fica atordoada.
## O recuo (knockback) só acontece se o Counter acertar durante o atordoamento.
func apply_parry_effect() -> void:
	if _queued_to_die or not _is_alive or _is_parry_stunned:
		return
	_is_parry_stunned = true
	_parry_recoiled = false
	_attack_gen += 1
	var gen := _attack_gen
	_kill_snake_tweens()
	$Animation.stop()
	_set_head_damage(false)
	if not _pendulum_saved_flips.is_empty():
		for i in range(_objects.size()):
			_objects[i].flip_h = _pendulum_saved_flips[i]
		_pendulum_saved_flips = []

	# Janela do Counter: parado onde tocou a defesa
	await get_tree().create_timer(_parry_stun_time).timeout
	if gen != _attack_gen or _queued_to_die or not _is_alive:
		return
	# Se levou o Counter, espera o recuo terminar e segura um instante
	if _parry_recoiled:
		await get_tree().create_timer(_parry_knockback_time + _parry_recoil_hold).timeout
		if gen != _attack_gen or _queued_to_die or not _is_alive:
			return
	_return_to_idle()
	$Animation.play("idle")
	_is_parry_stunned = false
	await get_tree().create_timer(1.0).timeout
	if gen != _attack_gen or _queued_to_die or not _is_alive:
		return
	_can_attack = true


## Recuo da cabeça (pescoço acompanha) ao levar o Counter atordoado.
func _parry_recoil() -> void:
	_parry_recoiled = true
	var head = _objects[0]
	# Para trás (lado oposto à Tola) e um pouco para cima, em direção ao corpo
	var side: float = -1.0 if _current_facing_right else 1.0
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and absf(head.global_position.x - player.global_position.x) > 0.5:
		side = signf(head.global_position.x - player.global_position.x)
	var away := Vector2(side, -0.35).normalized()
	var t := _tw()
	t.set_parallel(true)
	for i in range(_objects.size()):
		var target: Vector2 = _objects[i].position + away * _parry_knockback_dist * _attack_multipliers[i]
		if i == 5:
			target = _get_limited_neck_position(i, target)
		t.tween_property(_objects[i], "position", target, _parry_knockback_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
