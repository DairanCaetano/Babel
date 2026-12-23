extends CharacterBody2D
class_name Serpopardo

# =============================================
# VARIÁVEIS DE ESTADO
# =============================================

var _is_alive: bool = true
var _queued_to_die: bool = false
var _is_running_cycle: bool = false
var _is_facing_right: bool = false
var _attack_2_requested: bool = false
var _executing_attack_1: bool = false

# ===== ATAQUE 3 (BOTE DUPLO) =====
# Corpo empina (sprite Serpopardo_Attack_2), o pescoço vai pra trás como no
# Ataque 2, dá o bote, volta, pausa e dá o bote de novo. No fim o corpo roda
# o sprite ao contrário ("Attack_2_End"). Reveza com o Ataque 1 (sorteio sem
# repetir). O Ataque 2 continua com prioridade quando a Tola entra na AttackArea.
const _CORPO_PENDULO: Texture2D = preload("res://sprites/Enemies/Serpopardo/Serpopardo_Attack_2.png")
const _CORPO_QUADRO_LARGURA: int = 200   # cada quadro do sprite tem 200x100
const _CORPO_NORMAL: Texture2D = preload("res://sprites/Enemies/Serpopardo/Serpopardo.png")
var _saco_ataques: Array[int] = []
var _ultimo_ataque: int = -1
var _corpo_textura_original: Texture2D = null
var _corpo_hframes_original: int = 1
var _corpo_trocado: bool = false
# Onde o Neck_1 deve ficar agora: acompanha a pose atual (cada pose diz onde o
# pescoço sai do corpo — no bote duplo o corpo empina e a base sobe)
var _base_neck1: Vector2 = Vector2.ZERO
var _tem_base_neck1: bool = false

var _player_in_range: BaseCharacter = null
var _player_in_attack_range: bool = false
var _attack_damage: int = 10
var _gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

# =============================================
# REFERÊNCIAS AOS NÓS
# =============================================

var _segments: Array = []

@export var _anim: AnimationPlayer
@export var _blood_particles: GPUParticles2D
@export var _collision: CollisionShape2D
@export var _detection_area: Area2D
@export var _hurtbox_body: Area2D
@export var _attack_area: Area2D
@export var _head_hurtbox: Area2D
@export var _head_damage_area: Area2D
@export var _atk2_fx_marker: Marker2D

# =============================================
# MULTIPLICADORES E POSIÇÕES
# =============================================

var _multipliers: Array = [
	1.0,   # Head
	0.02,  # Neck_1 — quase imóvel
	0.15,  # Neck_2
	0.35,  # Neck_3
	0.55,  # Neck_4
	0.75   # Neck_5
]

var _idle_phase_offsets: Array = [
	0.0,   # Head
	2.0,   # Neck_1
	1.6,   # Neck_2
	1.2,   # Neck_3
	0.8,   # Neck_4
	0.4    # Neck_5
]

var _idle_positions: Array = [
	Vector2(-59, -37),  # Head
	Vector2(-31,   0),  # Neck_1
	Vector2(-40,  -9),  # Neck_2
	Vector2(-39, -21),  # Neck_3
	Vector2(-39, -35),  # Neck_4
	Vector2(-42, -40)   # Neck_5
]

# --- ATTACK_ANTICIPATION ---
var _antic_kf1: Array = [
	Vector2(-60, -13),  # Head
	Vector2(-28,   6),  # Neck_1
	Vector2(-29,  -5),  # Neck_2
	Vector2(-26, -17),  # Neck_3
	Vector2(-32, -25),  # Neck_4
	Vector2(-45, -23),  # Neck_5
]
var _antic_kf2: Array = [
	Vector2(-48,  24),  # Head
	Vector2(-31,  17),  # Neck_1
	Vector2(-19,  13),  # Neck_2
	Vector2(-13,  23),  # Neck_3
	Vector2(-23,  28),  # Neck_4
	Vector2(-34,  29),  # Neck_5
]

# --- ATTACK disparo baixo ---
var _atk_low_kf1: Array = [
	Vector2( -81,  32),  # Head
	Vector2( -31,  17),  # Neck_1
	Vector2( -38,  26),  # Neck_2
	Vector2( -46,  31),  # Neck_3
	Vector2( -56,  34),  # Neck_4
	Vector2( -68,  34),  # Neck_5
]
var _atk_low_kf2: Array = [
	Vector2(-165, 35),  # Head
	Vector2(-31, 17),  # Neck_1
	Vector2(-50, 31),  # Neck_2
	Vector2(-80, 37),  # Neck_3
	Vector2(-110, 41),  # Neck_4
	Vector2(-137, 41),  # Neck_5
]
var _atk_low_kf3: Array = [
	Vector2( -67,  -2),  # Head
	Vector2( -31,  17),  # Neck_1
	Vector2( -40,  16),  # Neck_2
	Vector2( -44,   7),  # Neck_3
	Vector2( -43,  -3),  # Neck_4
	Vector2( -54,  -5),  # Neck_5
]

# --- RECUO entre disparo baixo e alto ---
var _atk_recoil: Array = [
	Vector2( -48,  11),  # Head
	Vector2( -31,  17),  # Neck_1
	Vector2( -35,  13),  # Neck_2
	Vector2( -26,   8),  # Neck_3
	Vector2( -28,   1),  # Neck_4
	Vector2( -40,   4),  # Neck_5
]

# --- ATTACK disparo alto ---
var _atk_high_kf1: Array = [
	Vector2(-143,  -7),  # Head
	Vector2( -31,  17),  # Neck_1
	Vector2( -21,  -1),  # Neck_2
	Vector2( -50,  -2),  # Neck_3
	Vector2( -79,  -4),  # Neck_4
	Vector2(-107,  -5),  # Neck_5
]
var _atk_high_kf2: Array = [
	Vector2( -67,  -2),  # Head
	Vector2( -31,  17),  # Neck_1
	Vector2( -40,  16),  # Neck_2
	Vector2( -44,   7),  # Neck_3
	Vector2( -43,  -3),  # Neck_4
	Vector2( -54,  -5),  # Neck_5
]

# --- ATTACK disparo alto: movimento em "C" (vai pra frente e volta por cima) ---
var _atk_high_c1: Array = [
	Vector2(-125, -40),  # Head
	Vector2(-31, 17),  # Neck_1
	Vector2(-50, -3),  # Neck_2
	Vector2(-69, -19),  # Neck_3
	Vector2(-87, -31),  # Neck_4
	Vector2(-106, -37),  # Neck_5
]
var _atk_high_c2: Array = [
	Vector2(-75, -48),  # Head
	Vector2(-31, 17),  # Neck_1
	Vector2(-40, -2),  # Neck_2
	Vector2(-49, -19),  # Neck_3
	Vector2(-57, -32),  # Neck_4
	Vector2(-66, -41),  # Neck_5
]

# --- ATTACK_2 ANTICIPATION ---
var _atk2_antic_start: Array = [
	Vector2(-22, -52),  # Head
	Vector2(-27,   0),  # Neck_1
	Vector2(-21, -15),  # Neck_2
	Vector2(-12, -30),  # Neck_3
	Vector2( -6, -42),  # Neck_4
	Vector2( -9, -51),  # Neck_5
]
var _atk2_antic_kf1: Array = [
	Vector2(-21, -38),  # Head
	Vector2(-27,   0),  # Neck_1
	Vector2(-29, -10),  # Neck_2
	Vector2(-16, -18),  # Neck_3
	Vector2( -2, -27),  # Neck_4
	Vector2(  7, -36),  # Neck_5
]

# --- ATTACK_2 strike keyframes ---
var _atk2_strike_kf1: Array = [
	Vector2(-56, -50),  # Head
	Vector2(-27,   0),  # Neck_1
	Vector2(-29, -10),  # Neck_2
	Vector2(-31, -25),  # Neck_3
	Vector2(-35, -41),  # Neck_4
	Vector2(-43, -49),  # Neck_5
]
var _atk2_strike_kf2: Array = [
	Vector2(-60,  -4),  # Head
	Vector2(-27,   0),  # Neck_1
	Vector2(-29, -10),  # Neck_2
	Vector2(-31, -25),  # Neck_3
	Vector2(-46, -37),  # Neck_4
	Vector2(-54, -22),  # Neck_5
]
var _atk2_strike_kf3: Array = [
	Vector2(-66,  37),  # Head
	Vector2(-33,  11),  # Neck_1
	Vector2(-43,  -5),  # Neck_2
	Vector2(-61,  -8),  # Neck_3
	Vector2(-56,   7),  # Neck_4
	Vector2(-61,  22),  # Neck_5
]
var _atk2_strike_kf4: Array = [
	Vector2(-66,  37),  # Head
	Vector2(-33,  11),  # Neck_1
	Vector2(-43,  -5),  # Neck_2
	Vector2(-61,  -8),  # Neck_3
	Vector2(-73,   7),  # Neck_4
	Vector2(-66,  22),  # Neck_5
]


# --- BOTE DUPLO (Ataque 3, corpo empinado): poses próprias, ajustáveis pelo
# EditorDePoses sem mexer no Ataque 2 ---
var _bote_inicio: Array = [
	Vector2(-47, -34),  # Head
	Vector2(-33, 18),  # Neck_1
	Vector2(-46, 15),  # Neck_2
	Vector2(-54, 4),  # Neck_3
	Vector2(-52, -11),  # Neck_4
	Vector2(-43, -23),  # Neck_5
]
var _bote_penultimo: Array = [
	Vector2(9, -52),  # Head
	Vector2(-16, -15),  # Neck_1
	Vector2(-23, -20),  # Neck_2
	Vector2(-22, -33),  # Neck_3
	Vector2(-14, -43),  # Neck_4
	Vector2(-5, -48),  # Neck_5
]
var _bote_antic: Array = [
	Vector2(6, -63),  # Head
	Vector2(-9, -23),  # Neck_1
	Vector2(-15, -31),  # Neck_2
	Vector2(-7, -39),  # Neck_3
	Vector2(8, -40),  # Neck_4
	Vector2(17, -51),  # Neck_5
]
var _bote_strike_kf1: Array = [
	Vector2(0, -65),  # Head
	Vector2(-24, 1),  # Neck_1
	Vector2(-39, -6),  # Neck_2
	Vector2(-41, -20),  # Neck_3
	Vector2(-30, -32),  # Neck_4
	Vector2(-14, -42),  # Neck_5
]
var _bote_strike_kf2: Array = [
	Vector2(-15, -36),  # Head
	Vector2(-36, 21),  # Neck_1
	Vector2(-58, 14),  # Neck_2
	Vector2(-69, -5),  # Neck_3
	Vector2(-61, -26),  # Neck_4
	Vector2(-39, -34),  # Neck_5
]
var _bote_strike_kf3: Array = [
	Vector2(-125, -20),  # Head
	Vector2(-36, 22),  # Neck_1
	Vector2(-57, 24),  # Neck_2
	Vector2(-79, 20),  # Neck_3
	Vector2(-99, 9),  # Neck_4
	Vector2(-113, -5),  # Neck_5
]
var _bote_strike_kf4: Array = [
	Vector2(-165, 45),  # Head
	Vector2(-35, 23),  # Neck_1
	Vector2(-53, 39),  # Neck_2
	Vector2(-79, 45),  # Neck_3
	Vector2(-107, 45),  # Neck_4
	Vector2(-135, 45),  # Neck_5
]

# =============================================
# EXPORTS
# =============================================

@export_category("Pescoço (limites)")
## Ponto inicial de onde o pescoço sai do corpo. Durante os golpes a base passa
## a ser o Neck_1 da pose atual; o Neck_1 nunca se afasta mais que neck1_raio dela
@export var base_pescoco: Vector2 = Vector2(-30, 8)
@export var neck1_raio: float = 10.0
## Neck_1 grudado no ponto do corpo de cada quadro (_ancora_normal / _ancora_bote)
@export var neck1_preso_ao_corpo: bool = true
## Quanto o Neck_1 pode sair do ponto do corpo (px)
@export var neck1_folga: float = 9.0
## Quanto o Neck_1 acompanha o Neck_2 (0 = parado, 1 = vai junto)
@export_range(0.0, 1.0, 0.05) var neck1_seguir: float = 0.35
## Suavidade do Neck_1 (menor = mais "arrastado", maior = mais rápido)
@export_range(0.05, 1.0, 0.05) var neck1_suavidade: float = 0.3
## Distância máxima entre um gomo e o próximo (Neck_1 → … → Neck_5 → Head):
## o pescoço nunca "arrebenta"
@export var distancia_max_gomos: float = 38.0
## Liga/desliga os limites
@export var limitar_pescoco: bool = true

@export_category("Ritmo")
## Pausa parado depois de cada golpe (s). Menor = mais agressivo
@export var pausa_entre_golpes: float = 0.6
## Quanto tempo anda pra frente antes do Ataque 1 (s)
@export var tempo_avanco: float = 0.35

@export_category("Ataque 1")
## Tempo com a cabeça esticada depois do primeiro bote (s)
@export var ataque1_esticado: float = 0.5
## Tempo PARADO na antecipação antes de esticar o pescoço (s)
@export var ataque1_parado: float = 0.5
## Mostra o brilho de aviso (AttackTellFX) na cabeça antes do bote
@export var ataque1_brilho: bool = true
## Posição do brilho em relação à cabeça
@export var brilho_offset: Vector2 = Vector2.ZERO
## Tempo da volta do pescoço depois do primeiro bote (s). Maior = mais devagar
@export var ataque1_retorno: float = 0.9
## Liga o 2º golpe (o "C" por cima). Desligado = só o bote baixo
@export var ataque1_parte2: bool = false

@export_category("Ataque 3 (Bote duplo)")
## Tempo de cada pose da "puxada" (o peso da cabeça ficando pra trás)
@export var chicote_tempo_peso: float = 0.12
## Tempo de cada pose do "estalo" (a cabeça passando e batendo)
@export var chicote_tempo_estalo: float = 0.07
## Tempo com a cabeça no chão depois da batida
@export var chicote_no_chao: float = 0.25
## Gomo que serve de eixo do pêndulo da cabeça (1 = Neck_1, perto do corpo)
@export_range(1, 5) var pivo_pendulo: int = 2
## Atraso entre um gomo e o próximo no chicote (Neck_2 → ... → Head)
@export var chicote_atraso: float = 0.04
## Quantos botes ele dá
@export var botes: int = 2
## Tempo parado no último quadro (pescoço no alto) antes de atacar
@export var parado_antes_do_bote: float = 0.3
## Tempo de cada quadro do corpo na antecipação (s)
@export var tempo_quadro_antecipacao: float = 0.12

@export_category("Stats")
@export var _enemy_health: int = 40
@export var _move_speed: float = 50.0
@export var _knockback_speed: float = 256.0

@export_category("Serpopardo Audio")
@export var _attack_start_audio: AudioStreamPlayer
@export var _attack1_audio: AudioStreamPlayer
@export var _attack2_anticipation_audio: AudioStreamPlayer
@export var _attack2_audio: AudioStreamPlayer
@export var _hit_audio: AudioStreamPlayer
@export var _dead_audio: AudioStreamPlayer

var _knockback_timer: Timer
var _neck_idle_time: float = 0.0

# =============================================
# READY
# =============================================

## Ponto do corpo onde o Neck_1 encosta, por quadro de Serpopardo.png
var _ancora_normal: Array = [Vector2(-31, 0), Vector2(-31, 0), Vector2(-31, 0), Vector2(-31, 0), Vector2(-31, 0), Vector2(-31, 4), Vector2(-30, 9), Vector2(-31, 14), Vector2(-15, 0), Vector2(-11, -1), Vector2(-31, 1), Vector2(-31, 0), Vector2(-31, 0), Vector2(-31, 0), Vector2(-31, 1), Vector2(-31, 1)]
## Ponto do corpo onde o Neck_1 encosta, por quadro de Serpopardo_Attack_2.png
var _ancora_bote: Array = [Vector2(-33, 18), Vector2(-33, 19), Vector2(-18, -11), Vector2(-16, -15), Vector2(-9, -23)]
## Ataque 1: a cabeça volta em LINHA RETA até aqui antes do idle
var _atk_low_retorno: Array = [Vector2(-47, 35), Vector2(-31, 10), Vector2(-34, 15), Vector2(-37, 20), Vector2(-41, 25), Vector2(-44, 30)]
var _tw_rot: Tween
var _n1_desvio: Vector2 = Vector2.ZERO
## 0 = cabeça segue as poses; 1 = cabeça gira como PÊNDULO (aponta pra fora do pescoço)
var _peso_cabeca: float = 0.0
var _tw_peso: Tween


func _ready() -> void:
	add_to_group("enemies")
	process_mode = Node.PROCESS_MODE_PAUSABLE

	# ✅ A Tola NUNCA empurra o Serpopardo: ele só colide com o chão. Antes a
	# máscara incluía a camada da Tola, e no dash ela "entrava" nele e a física
	# o empurrava pra fora.
	set_collision_mask_value(1, false)

	# Limites do pescoço aplicados logo antes de desenhar (depois dos tweens)
	RenderingServer.frame_pre_draw.connect(_restringir_pescoco)

	print("🐆 === SERPOPARDO INICIANDO ===")
	print("🐆 Posição global: ", global_position)

	_segments = [
		$Head,
		$Neck_1,
		$Neck_2,
		$Neck_3,
		$Neck_4,
		$Neck_5
	]

	print("🐆 Segmentos: ", _segments.size(), " | _anim: ", _anim)

	_knockback_timer = Timer.new()
	_knockback_timer.one_shot = true
	add_child(_knockback_timer)

	_detection_area.body_entered.connect(_on_detection_area_body_entered)
	_detection_area.body_exited.connect(_on_detection_area_body_exited)
	_hurtbox_body.body_entered.connect(_on_hurtbox_body_body_entered)
	
	# ✅ HURTBOXES NO PADRÃO DO JOGO: as armas do player procuram o grupo
	# "enemy_hitbox" (camada 4) e aplicam o dano já escalado (força, fogo, itens).
	# A cabeça é filha do sprite Head → a meta aponta o dano para o Serpopardo.
	_hurtbox_body.add_to_group("enemy_hitbox")

	if _attack_area:
		_attack_area.body_entered.connect(_on_attack_area_body_entered)
		_attack_area.body_exited.connect(_on_attack_area_body_exited)

	if _head_hurtbox:
		_head_hurtbox.add_to_group("enemy_hitbox")
		_head_hurtbox.set_meta("damage_target", self)

	# (a cena já conecta body_entered/exited da DamageArea — evitar conexão dupla)
	if _head_damage_area and not _head_damage_area.body_entered.is_connected(_on_damage_area_body_entered):
		_head_damage_area.body_entered.connect(_on_damage_area_body_entered)

	_carregar_poses()
	_garantir_corpo_normal()

	for i in range(_segments.size()):
		_segments[i].position = _idle_positions[i]

	_anim.play("Idle")


# =============================================
# PROCESS
# =============================================

func _process(delta: float) -> void:
	if _queued_to_die or not _is_alive:
		return

	if not _is_running_cycle:
		_neck_idle_time += delta
		_animate_neck_idle(_neck_idle_time)

	if is_instance_valid(_player_in_range) and not _is_running_cycle:
		_is_running_cycle = true
		_run_combat_cycle()


# =============================================
# PHYSICS PROCESS
# =============================================

func _physics_process(delta: float) -> void:
	if _queued_to_die:
		return

	if not is_on_floor():
		velocity.y += _gravity * delta

	move_and_slide()


# =============================================
# OSCILAÇÃO IDLE
# =============================================

## Pontas do pescoço: Neck_1 preso perto da base e a cabeça na outra ponta.
## Os gomos do meio nunca ficam mais longe que distancia_max_gomos um do outro.
## Poses gravadas pelo EditorDePoses (serpopardo_poses.tres) substituem as
## que estão escritas neste script
func _carregar_poses() -> void:
	var r = load("res://Scripts/Enemies/serpopardo_poses.tres")
	if r == null or not ("poses" in r):
		return
	for nome in r.poses:
		var pts = r.poses[nome]
		if nome in self and pts is Array and (pts.size() >= 6 or str(nome).begins_with("_ancora")):
			set(nome, pts.duplicate())


## Se a cena foi salva com o corpo do bote (pelo EditorDePoses), volta ao normal
func _garantir_corpo_normal() -> void:
	if _segments.size() > 0 and _segments[0]:
		_segments[0].rotation = 0.0
	var corpo := get_node_or_null("Body") as Sprite2D
	if corpo and corpo.texture != _CORPO_NORMAL:
		corpo.texture = _CORPO_NORMAL
		corpo.hframes = 16
		corpo.frame = 0


## Cabeça como peso na ponta do pescoço (igual ao pêndulo do Basilisco):
## o focinho aponta na direção Neck_1 → Head. No alto = 90°, atrás = ~135°,
## na frente embaixo = ~0°. Nunca dá volta completa.
func _aplicar_peso_cabeca() -> void:
	if _peso_cabeca <= 0.0 or _segments.size() < 6:
		return
	var cabeca: Node2D = _segments[0]
	var v: Vector2 = cabeca.position - _segments[pivo_pendulo].position
	if v.length() < 1.0:
		return
	# Sprite olha pra ESQUERDA: rotação 0 = focinho apontando pra esquerda
	var ang: float = wrapf(v.angle() - PI, -PI, PI)
	cabeca.rotation = lerp_angle(0.0, ang, _peso_cabeca)


func _tween_peso(alvo: float, duracao: float) -> void:
	if _tw_peso and _tw_peso.is_valid():
		_tw_peso.kill()
	_tw_peso = get_tree().create_tween()
	_tw_peso.tween_property(self, "_peso_cabeca", alvo, duracao).set_ease(Tween.EASE_IN_OUT)


## Ponto do corpo onde o Neck_1 encosta no quadro ATUAL do Body
func _ancora_atual() -> Variant:
	var corpo := get_node_or_null("Body") as Sprite2D
	if corpo == null:
		return null
	var lista: Array = _ancora_bote if corpo.texture == _CORPO_PENDULO else _ancora_normal
	if corpo.frame < 0 or corpo.frame >= lista.size():
		return null
	return lista[corpo.frame]


## Quadro do corpo do bote cujo ponto do pescoço fica mais perto de "neck1"
func _quadro_bote_por_neck1(neck1: Vector2) -> int:
	var melhor: int = 0
	for q in range(_ancora_bote.size()):
		if neck1.distance_to(_ancora_bote[q]) < neck1.distance_to(_ancora_bote[melhor]):
			melhor = q
	return melhor


func _restringir_pescoco() -> void:
	_aplicar_peso_cabeca()
	if not limitar_pescoco or _segments.size() < 6 or not is_inside_tree():
		return
	var ancora = _ancora_atual() if neck1_preso_ao_corpo else null
	if ancora != null:
		# Neck_1 preso ao ponto do corpo, mas com uma FOLGA: é puxado na
		# direção do Neck_2 (suavizado), até neck1_folga pixels
		var alvo: Vector2 = (_segments[2].position - ancora) * neck1_seguir
		alvo = alvo.limit_length(neck1_folga)
		_n1_desvio = _n1_desvio.lerp(alvo, neck1_suavidade)
		_segments[1].position = ancora + _n1_desvio
	else:
		var base: Vector2 = _base_neck1 if _tem_base_neck1 else base_pescoco
		var n1: Vector2 = _segments[1].position
		if n1.distance_to(base) > neck1_raio:
			_segments[1].position = base + (n1 - base).normalized() * neck1_raio
	# Corrente: Neck_1 → Neck_5 → Head (ordem na lista: 1, 2, 3, 4, 5, 0)
	var ordem: Array[int] = [1, 2, 3, 4, 5, 0]
	# Da cabeça pra trás: os gomos seguem a cabeça
	for k in range(ordem.size() - 2, 0, -1):
		_aproximar(_segments[ordem[k]], _segments[ordem[k + 1]].position)
	# Da base pra frente: nada se solta do Neck_1
	for k in range(1, ordem.size()):
		_aproximar(_segments[ordem[k]], _segments[ordem[k - 1]].position)


func _aproximar(gomo: Node2D, vizinho: Vector2) -> void:
	var d: Vector2 = gomo.position - vizinho
	if d.length() > distancia_max_gomos:
		gomo.position = vizinho + d.normalized() * distancia_max_gomos


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_restringir_pescoco):
		RenderingServer.frame_pre_draw.disconnect(_restringir_pescoco)


func _animate_neck_idle(time: float) -> void:
	for i in range(_segments.size()):
		var phase: float = _idle_phase_offsets[i]
		var amplitude: float = 4.0 * _multipliers[i]
		var freq: float = 1.8
		var offset_y: float = sin(time * freq + phase) * amplitude
		var base: Vector2 = _idle_positions[i]
		_segments[i].position = Vector2(base.x, base.y + offset_y)


# =============================================
# CICLO PRINCIPAL DE COMBATE
# =============================================

func _run_combat_cycle() -> void:
	# Golpes em ordem aleatória (1, 2 e 3), sem repetir o mesmo duas vezes seguidas
	while is_instance_valid(_player_in_range) and _is_alive and not _queued_to_die:
		await _check_and_turn()
		if not is_instance_valid(_player_in_range) or not _vivo():
			break

		var golpe: int = _sortear_ataque()
		_attack_2_requested = false
		_executing_attack_1 = true
		match golpe:
			1:
				# O Ataque 1 tem alcance: avança um pouco antes
				_walk_forward()
				await get_tree().create_timer(tempo_avanco).timeout
				velocity.x = 0.0
				await _execute_attack_1()
			2:
				await _execute_attack_2()
			_:
				await _execute_attack_3()
		_executing_attack_1 = false

		if not is_instance_valid(_player_in_range) or not _vivo():
			break
		_anim.play("Idle")
		await get_tree().create_timer(pausa_entre_golpes).timeout

	_is_running_cycle = false
	_executing_attack_1 = false
	velocity.x = 0.0
	if _vivo():
		_anim.play("Idle")
		_return_neck_to_idle()


# =============================================
# TURN
# =============================================

func _check_and_turn() -> void:
	if not is_instance_valid(_player_in_range):
		return

	var player_is_right: bool = _player_in_range.global_position.x > global_position.x

	if player_is_right == _is_facing_right:
		return

	velocity.x = 0.0
	_is_facing_right = player_is_right
	_apply_flip()

	_anim.play("Turn")
	await _anim.animation_finished


func _apply_flip() -> void:
	for seg in _segments:
		if seg:
			seg.flip_h = _is_facing_right


# =============================================
# MOVIMENTO
# =============================================

func _walk_forward() -> void:
	_anim.play("Walk")
	velocity.x = (_move_speed if _is_facing_right else -_move_speed)


func _walk_back() -> void:
	_anim.play("Walk_Back")
	velocity.x = (-_move_speed if _is_facing_right else _move_speed)


# =============================================
# ATAQUE 1
# =============================================

func _execute_attack_1() -> void:
	if not _vivo():
		return

	if _attack_start_audio:
		_attack_start_audio.play()

	# Antecipação curta
	_anim.play("Attack_Anticipation")
	_move_to_keyframe(_antic_kf1, 0.1)
	await get_tree().create_timer(0.12).timeout
	_move_to_keyframe(_antic_kf2, 0.1)
	await get_tree().create_timer(0.15).timeout
	if not _vivo():
		return
	# Parado na antecipação com o BRILHO de aviso na cabeça
	if ataque1_brilho:
		var fx := AttackTellFX.spawn(_segments[0], true, _is_facing_right)
		if fx:
			fx.position = brilho_offset
	await get_tree().create_timer(ataque1_parado).timeout
	if not _vivo():
		return

	# Disparo baixo: bote RÁPIDO e longe, a cabeça fica ESTICADA um tempo e
	# volta BEM devagar (janela pra Tola reagir: ela não colide com o pescoço)
	if _attack1_audio:
		_attack1_audio.play()
	_anim.play("Attack")
	_move_to_keyframe(_atk_low_kf1, 0.15)
	await get_tree().create_timer(0.12).timeout
	_move_to_keyframe(_atk_low_kf2, 0.13)
	await get_tree().create_timer(0.13 + 0.25 + ataque1_esticado).timeout
	# Volta: a cabeça vem em LINHA RETA até o ponto de retorno (pescoço reto
	# atrás dela) e só depois tudo volta pro idle
	await _recolher_em_linha(_atk_low_retorno, ataque1_retorno)
	if not _vivo():
		return
	await get_tree().create_timer(0.15).timeout

	if not ataque1_parte2:
		_return_neck_to_idle()
		return

	# Recuo
	_move_to_keyframe(_atk_recoil, 0.2)
	await get_tree().create_timer(0.25).timeout
	if not _vivo():
		return

	# Disparo alto: mais LENTO, a cabeça faz um "C" — vai pra frente numa
	# altura e volta por cima
	if _attack1_audio:
		_attack1_audio.play()
	_anim.play("Attack")
	_move_to_keyframe(_atk_high_kf1, 0.45)
	await get_tree().create_timer(0.55).timeout
	_move_to_keyframe(_atk_high_c1, 0.35)
	await get_tree().create_timer(0.4).timeout
	_move_to_keyframe(_atk_high_c2, 0.35)
	await get_tree().create_timer(0.4).timeout

	_return_neck_to_idle()


# =============================================
# ATAQUE 2
# =============================================

func _execute_attack_2() -> void:
	if not _is_alive or _queued_to_die:
		return

	if _attack_start_audio:
		_attack_start_audio.play()

	# Antecipação — parte do idle suavemente
	if _attack2_anticipation_audio:
		_attack2_anticipation_audio.play()
	_anim.play("Attack_2_Anticipation")
	_move_to_keyframe(_atk2_antic_start, 0.4)
	await get_tree().create_timer(0.4).timeout
	_move_to_keyframe(_atk2_antic_kf1, 0.6)
	await _anim.animation_finished

	# Strike
	if _attack2_audio:
		_attack2_audio.play()

	_anim.play("Attack_2")

	# Instancia FX após 0.3s sem bloquear o fluxo
	get_tree().create_timer(0.3).timeout.connect(func():
		var fx_scene = load("res://Scenes/FX/dust_explosion_fx.tscn")
		if fx_scene:
			var fx = fx_scene.instantiate()
			get_tree().current_scene.add_child(fx)
			fx.global_position = _atk2_fx_marker.global_position if _atk2_fx_marker else global_position
	)
	_move_to_keyframe(_atk2_strike_kf1, 0.15)
	await get_tree().create_timer(0.1).timeout
	_move_to_keyframe(_atk2_strike_kf2, 0.1)
	await get_tree().create_timer(0.1).timeout
	_move_to_keyframe(_atk2_strike_kf3, 0.1)
	await get_tree().create_timer(0.2).timeout
	var camera = get_tree().get_first_node_in_group("camera")
	if camera:
		camera.shake_camera(1.5, 0.3)
	_move_to_keyframe(_atk2_strike_kf4, 0.1)
	await _anim.animation_finished

	# Finalização — retorna ao idle começando pelo Neck_1
	_anim.play("Attack_2_End")
	_return_neck_to_idle_from_neck1()
	await _anim.animation_finished


# =============================================
# ATAQUE 3 — PÊNDULO
# =============================================

## Saco com os ataques principais: cada rodada usa todos uma vez, em ordem
## aleatória, e a rodada nova nunca começa repetindo o último
func _sortear_ataque() -> int:
	if _saco_ataques.is_empty():
		_saco_ataques = [1, 2, 3]
		_saco_ataques.shuffle()
		if _saco_ataques[0] == _ultimo_ataque:
			_saco_ataques.reverse()
	_ultimo_ataque = _saco_ataques.pop_front()
	return _ultimo_ataque


## Quantos quadros o sprite do corpo tem (lê da largura da imagem)
func _quadros_pendulo() -> int:
	return maxi(int(_CORPO_PENDULO.get_width() / _CORPO_QUADRO_LARGURA), 1)


func _trocar_corpo(pendulo: bool) -> void:
	var corpo := get_node_or_null("Body") as Sprite2D
	if corpo == null:
		return
	if pendulo and not _corpo_trocado:
		_corpo_textura_original = corpo.texture
		_corpo_hframes_original = corpo.hframes
		corpo.texture = _CORPO_PENDULO
		corpo.hframes = _quadros_pendulo()
		corpo.frame = 0
		_corpo_trocado = true
	elif not pendulo and _corpo_trocado:
		corpo.texture = _corpo_textura_original
		corpo.hframes = _corpo_hframes_original
		corpo.frame = 0
		_corpo_trocado = false


func _quadro_corpo(quadro: int) -> void:
	var corpo := get_node_or_null("Body") as Sprite2D
	if corpo and _corpo_trocado:
		corpo.frame = clampi(quadro, 0, _quadros_pendulo() - 1)


## Batida no chão: tremor, poeira e som
func _batida_pendulo() -> void:
	if _attack2_audio:
		_attack2_audio.play()
	var camera = get_tree().get_first_node_in_group("camera")
	if camera and camera.has_method("shake_camera"):
		camera.shake_camera(1.2, 0.2)
	var fx_scene = load("res://Scenes/FX/dust_explosion_fx.tscn")
	if fx_scene:
		var fx = fx_scene.instantiate()
		get_tree().current_scene.add_child(fx)
		fx.global_position = _segments[0].global_position + Vector2(0, 10)   # onde a cabeça bateu


func _vivo() -> bool:
	return _is_alive and not _queued_to_die


# ATAQUE 3 — fluxo (repete `botes` vezes):
#   ANTECIPAÇÃO: o sprite do corpo roda pra frente (quadro 1 → último) e o
#     pescoço sobe junto, de pose em pose, como serpente:
#       1º quadro  = _bote_inicio
#       quadros do meio = caminho suave entre _bote_inicio e _bote_penultimo
#       penúltimo  = _bote_penultimo
#       último     = _bote_antic (pescoço no alto, em 2 patas)
#     No último quadro fica PARADO `parado_antes_do_bote` segundos.
#   ATAQUE: o sprite do corpo roda AO CONTRÁRIO (último → 1º) enquanto a
#     cabeça dá o bote (_bote_strike_kf1 → kf4, o kf3 bate no chão).
func _execute_attack_3() -> void:
	if not _vivo():
		return
	var cabeca: Sprite2D = _segments[0]
	var n: int = _quadros_pendulo()

	# O AnimationPlayer mexe no quadro do corpo: para enquanto o corpo novo aparece
	_anim.stop()
	_trocar_corpo(true)
	if _attack_start_audio:
		_attack_start_audio.play()

	for _i in range(maxi(botes, 1)):
		if not _vivo():
			break
		await _antecipacao_bote(n)
		if not _vivo():
			break
		await _ataque_bote(n)

	cabeca.frame = 0
	_trocar_corpo(false)
	if not _vivo():
		return
	_anim.play("Idle")
	_return_neck_to_idle_from_neck1()
	await get_tree().create_timer(0.3).timeout


## Pose do pescoço pra cada quadro do corpo na antecipação
func _pose_antecipacao(quadro: int, n: int) -> Array:
	if quadro >= n - 1:
		return _bote_antic
	if quadro >= n - 2:
		return _bote_penultimo
	# Quadros do meio: mistura suave entre o 1º e o penúltimo
	var t: float = float(quadro) / float(maxi(n - 2, 1))
	var pose: Array = []
	for k in range(6):
		pose.append((_bote_inicio[k] as Vector2).lerp(_bote_penultimo[k], t).round())
	return pose


func _antecipacao_bote(n: int) -> void:
	var cabeca: Sprite2D = _segments[0]
	cabeca.frame = 2
	if _attack2_anticipation_audio:
		_attack2_anticipation_audio.play()
	for q in range(n):
		if not _vivo():
			return
		_quadro_corpo(q)
		_move_to_keyframe(_pose_antecipacao(q, n), tempo_quadro_antecipacao + 0.05)
		await get_tree().create_timer(tempo_quadro_antecipacao).timeout
	# Último quadro: espera o pescoço chegar e fica parado antes de atacar
	await get_tree().create_timer(0.25 + parado_antes_do_bote).timeout


func _ataque_bote(n: int) -> void:
	var cabeca: Sprite2D = _segments[0]
	if _attack2_audio:
		_attack2_audio.play()
	# CHICOTADA: o pescoço vai na frente e a cabeça vem atrás como um PESO
	# (kf1 atrasa, kf2 vira de cabeça pra baixo, kf3 passa pelo alto, kf4 bate)
	var golpe: Array = [_bote_strike_kf1, _bote_strike_kf2, _bote_strike_kf3, _bote_strike_kf4]
	var tempos: Array = [chicote_tempo_peso, chicote_tempo_peso, chicote_tempo_estalo, chicote_tempo_estalo]
	# Corpo ao contrário (último → 1º) distribuído pelas poses do bote
	# A cabeça vai "virando peso" no começo da descida
	_tween_peso(1.0, chicote_tempo_peso * 2.0)
	for passo in range(golpe.size()):
		if not _vivo():
			return
		# Corpo desce junto: quadro cujo ponto do pescoço bate com a pose
		_quadro_corpo(_quadro_bote_por_neck1(golpe[passo][1]))
		cabeca.frame = 1
		_mover_chicote(golpe[passo], tempos[passo], passo >= 2)
		await get_tree().create_timer(tempos[passo]).timeout
	# Espera o peso (a cabeça) chegar, que vem atrás do pescoço
	await get_tree().create_timer(chicote_atraso * 4.0).timeout
	cabeca.frame = 2
	_batida_pendulo()
	await get_tree().create_timer(0.1).timeout
	cabeca.frame = 3
	# Bateu: a cabeça assenta de volta na posição normal
	_tween_peso(0.0, 0.2)
	await get_tree().create_timer(chicote_no_chao).timeout


# =============================================
# HELPER — cascata Head → Neck_5 → ... → Neck_1
# =============================================

## Gira a cabeça até "alvo" pelo caminho mais curto. Se der meia-volta exata,
## gira no sentido horário — assim o chicote dá a volta completa (peso)
func _girar_cabeca(alvo: float, duration: float) -> void:
	var cabeca: Node2D = _segments[0]
	if _tw_rot and _tw_rot.is_valid():
		_tw_rot.kill()
	var atual: float = wrapf(cabeca.rotation, -PI, PI)
	cabeca.rotation = atual
	var dif: float = angle_difference(atual, alvo)
	if absf(absf(dif) - PI) < 0.05:
		dif = PI
	if absf(dif) < 0.001:
		return
	_tw_rot = get_tree().create_tween()
	_tw_rot.tween_property(cabeca, "rotation", atual + dif, duration).set_ease(Tween.EASE_IN_OUT)


## Todos os gomos vão juntos, em linha reta, até a pose (sem cascata)
func _recolher_em_linha(pose: Array, duration: float) -> void:
	_base_neck1 = pose[1]
	_tem_base_neck1 = true
	var tw := get_tree().create_tween().set_parallel(true)
	for i in range(_segments.size()):
		tw.tween_property(_segments[i], "position", pose[i], duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


## Chicote: o Neck_2 puxa primeiro, cada gomo vem um pouco depois e a
## cabeça (o PESO) chega por último
func _mover_chicote(positions: Array, duration: float, cabeca_acelera: bool) -> void:
	_base_neck1 = positions[1]
	_tem_base_neck1 = true
	_girar_cabeca(0.0, duration)
	var ordem: Array[int] = [1, 2, 3, 4, 5, 0]
	for k in range(ordem.size()):
		var i: int = ordem[k]
		if k >= 2:
			await get_tree().create_timer(chicote_atraso).timeout
		var tw := get_tree().create_tween()
		var tr := tw.tween_property(_segments[i], "position", positions[i], duration).set_trans(Tween.TRANS_SINE)
		tr.set_ease(Tween.EASE_IN if (i == 0 and cabeca_acelera) else Tween.EASE_IN_OUT)


func _move_to_keyframe(positions: Array, duration: float) -> void:
	_base_neck1 = positions[1]
	_tem_base_neck1 = true
	_girar_cabeca(float(positions[6]) if positions.size() > 6 else 0.0, duration)
	var tw0 := get_tree().create_tween()
	tw0.tween_property(_segments[0], "position", positions[0], duration).set_ease(Tween.EASE_IN_OUT)

	for i in range(_segments.size() - 1, 0, -1):
		await get_tree().create_timer(0.05).timeout
		var tw := get_tree().create_tween()
		tw.tween_property(_segments[i], "position", positions[i], duration).set_ease(Tween.EASE_IN_OUT)


func _return_neck_to_idle() -> void:
	_base_neck1 = _idle_positions[1]
	_girar_cabeca(0.0, 0.5)
	_tem_base_neck1 = true
	var tw0 := get_tree().create_tween()
	tw0.tween_property(_segments[0], "position", _idle_positions[0], 0.5).set_ease(Tween.EASE_IN_OUT)

	for i in range(_segments.size() - 1, 0, -1):
		await get_tree().create_timer(0.05).timeout
		var tw := get_tree().create_tween()
		tw.tween_property(_segments[i], "position", _idle_positions[i], 0.5).set_ease(Tween.EASE_IN_OUT)


# Move segmentos em cascata reversa: Neck_1 → Neck_2 → ... → Neck_5 → Head
func _move_to_keyframe_reverse(positions: Array, duration: float) -> void:
	_base_neck1 = positions[1]
	_tem_base_neck1 = true
	_girar_cabeca(float(positions[6]) if positions.size() > 6 else 0.0, duration)
	var tw1 := get_tree().create_tween()
	tw1.tween_property(_segments[1], "position", positions[1], duration).set_ease(Tween.EASE_IN_OUT)
	for i in range(2, _segments.size()):
		await get_tree().create_timer(0.05).timeout
		var tw := get_tree().create_tween()
		tw.tween_property(_segments[i], "position", positions[i], duration).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(0.05).timeout
	var tw0 := get_tree().create_tween()
	tw0.tween_property(_segments[0], "position", positions[0], duration).set_ease(Tween.EASE_IN_OUT)


# Retorno ao idle começando pelo Neck_1 (mais próximo do corpo)
func _return_neck_to_idle_from_neck1() -> void:
	_base_neck1 = _idle_positions[1]
	_girar_cabeca(0.0, 0.5)
	_tem_base_neck1 = true
	# Neck_1 primeiro, depois Neck_2 → Neck_5 → Head
	var tw1 := get_tree().create_tween()
	tw1.tween_property(_segments[1], "position", _idle_positions[1], 0.5).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(0.05).timeout
	for i in range(2, _segments.size()):
		await get_tree().create_timer(0.05).timeout
		var tw := get_tree().create_tween()
		tw.tween_property(_segments[i], "position", _idle_positions[i], 0.5).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(0.05).timeout
	var tw0 := get_tree().create_tween()
	tw0.tween_property(_segments[0], "position", _idle_positions[0], 0.5).set_ease(Tween.EASE_IN_OUT)


func _get_adjusted(base_pos: Vector2) -> Vector2:
	return base_pos


# =============================================
# DANO E MORTE
# =============================================

func update_health(_damage: int, _entity) -> void:
	if not _is_alive or _queued_to_die:
		return

	_enemy_health -= _damage

	if _enemy_health <= 0:
		_die()
		return

	if _hit_audio:
		_hit_audio.play()

	var tween := get_tree().create_tween()
	tween.tween_method(_set_shader_blink_intensity, 1.0, 0.0, 0.4)

	var camera = get_tree().get_first_node_in_group("camera")
	if camera:
		camera.shake_camera(1, 0.1)

	_blood_particles.restart()
	_blood_particles.emitting = true


func _die() -> void:
	if _queued_to_die:
		return

	_queued_to_die = true
	_is_alive = false
	_is_running_cycle = false
	_executing_attack_1 = false
	velocity = Vector2.ZERO
	_trocar_corpo(false)   # morreu no meio do pêndulo: volta o corpo normal

	for tw in get_tree().get_processed_tweens():
		if tw.is_valid():
			tw.kill()

	_collision.set_deferred("disabled", true)
	set_collision_layer_value(4, false)
	set_collision_mask_value(1, false)

	if _hurtbox_body:
		_hurtbox_body.set_deferred("monitoring", false)
		_hurtbox_body.set_deferred("monitorable", false)

	if _detection_area:
		_detection_area.set_deferred("monitoring", false)
		_detection_area.set_deferred("monitorable", false)

	if _head_hurtbox:
		_head_hurtbox.set_deferred("monitoring", false)
		_head_hurtbox.set_deferred("monitorable", false)

	if _head_damage_area:
		_head_damage_area.set_deferred("monitoring", false)
		_head_damage_area.set_deferred("monitorable", false)

	if _attack_area:
		_attack_area.set_deferred("monitoring", false)
		_attack_area.set_deferred("monitorable", false)

	_blood_particles.visible = true
	_blood_particles.restart()
	_blood_particles.emitting = true

	_drop_items()

	if _dead_audio:
		_dead_audio.play()

	_anim.play("Dead")

	# Posições iniciais do Dead
	var dead_pos_a: Array = [
		Vector2(-73, -44),  # Head
		Vector2(-33,  11),  # Neck_1
		Vector2(-40,   6),  # Neck_2 — proporcional
		Vector2(-50,  -5),  # Neck_3
		Vector2(-58, -16),  # Neck_4
		Vector2(-65, -27),  # Neck_5
	]
	var dead_pos_b: Array = [
		Vector2( -5, -46),  # Head
		Vector2(-33,  11),  # Neck_1 — quase imóvel
		Vector2(-25,   4),  # Neck_2
		Vector2(-10,  -5),  # Neck_3
		Vector2(  5, -14),  # Neck_4
		Vector2( 19, -23),  # Neck_5
	]

	# Move para posição inicial do Dead
	_move_to_keyframe(dead_pos_a, 0.3)
	await get_tree().create_timer(0.5).timeout

	# Balanceio entre pos_a e pos_b por 2 segundos
	var elapsed: float = 0.0
	var on_pos_a: bool = false
	while elapsed < 2.0 and not is_queued_for_deletion():
		if on_pos_a:
			_move_to_keyframe_reverse(dead_pos_a, 0.5)
		else:
			_move_to_keyframe_reverse(dead_pos_b, 0.5)
		on_pos_a = not on_pos_a
		await get_tree().create_timer(0.5).timeout
		elapsed += 0.5

	# Fade out opacidade + escala X → 0 em 1 segundo
	var fade_tween := get_tree().create_tween()
	fade_tween.set_parallel(true)

	var all_nodes: Array = _segments.duplicate()
	if has_node("Body"):
		all_nodes.append($Body)

	for node in all_nodes:
		if node and node is CanvasItem:
			fade_tween.tween_property(node, "modulate:a", 0.0, 1.0)
			fade_tween.tween_property(node, "scale:x", 0.0, 1.0)

	await fade_tween.finished
	queue_free()


# =============================================
# SHADER BLINK
# =============================================

func _set_shader_blink_intensity(new_value: float) -> void:
	# Corpo + pescoço + cabeça (o corpo não está em _segments)
	var _sprites: Array = _segments.duplicate()
	var _body_sprite: Node = get_node_or_null("Body")
	if _body_sprite and not _sprites.has(_body_sprite):
		_sprites.append(_body_sprite)
	for seg in _sprites:
		if not seg or not seg.material:
			continue
		if not seg.material.shader:
			continue
		seg.material.set_shader_parameter("blink_active", new_value > 0.0)
		seg.material.set_shader_parameter("blink_intensity", new_value)


# =============================================
# SINAIS — DETECÇÃO
# =============================================

func _on_detection_area_body_entered(body: Node2D) -> void:
	if body is BaseCharacter:
		_player_in_range = body
		print("🐆 Player detectado!")


func _on_detection_area_body_exited(body: Node2D) -> void:
	if body is BaseCharacter:
		_player_in_range = null
		print("🐆 Player saiu do range")


# AttackArea — dispara Ataque 2 com prioridade
func _on_attack_area_body_entered(body: Node2D) -> void:
	if not (body is BaseCharacter):
		return
	_player_in_attack_range = true
	print("🐆 Player entrou na AttackArea")

	# Só solicita Ataque 2 se o ciclo já está rodando e não está no Ataque 1
	if _is_running_cycle and not _executing_attack_1:
		_attack_2_requested = true
		print("🐆 Ataque 2 solicitado!")


func _on_attack_area_body_exited(body: Node2D) -> void:
	if body is BaseCharacter:
		_player_in_attack_range = false
		print("🐆 Player saiu da AttackArea")


# =============================================
# SINAIS — HURTBOX DO CORPO
# =============================================

func _on_hurtbox_body_area_entered(area: Area2D) -> void:
	if _queued_to_die or not _is_alive:
		return
	if area.get_parent() == self or area.owner == self:
		return
	if area.is_in_group("player_attack"):
		var damage = area.get("damage")
		if damage == null:
			damage = 10
		var player = get_tree().get_first_node_in_group("player")
		if player:
			update_health(damage, player)


func _on_hurtbox_body_body_entered(body: Node2D) -> void:
	if _queued_to_die or not _is_alive:
		return
	if body is BaseCharacter and body.is_in_group("player"):
		body.update_health(_attack_damage, self)


# =============================================
# SINAIS — CABEÇA
# =============================================

func _on_head_hurtbox_area_entered(area: Area2D) -> void:
	if _queued_to_die or not _is_alive:
		return
	if area.get_parent() == self or area.owner == self:
		return
	if area.is_in_group("player_attack"):
		var damage = area.get("damage")
		if damage == null:
			damage = 10
		var player = get_tree().get_first_node_in_group("player")
		if player:
			update_health(damage, player)


func _on_damage_area_body_entered(body: Node2D) -> void:
	if _queued_to_die or not _is_alive:
		return
	if body is BaseCharacter and body.is_in_group("player"):
		body.update_health(_attack_damage, self)


# =============================================
# DROP DE ITENS
# =============================================

func _drop_items() -> void:
	var drop_data := _get_drop_items()
	for item_key in drop_data:
		var item = drop_data[item_key]
		if randf() < item["spawn_probability"]:
			var amount := randi_range(item["amount_to_drop"][0], item["amount_to_drop"][1])
			for i in range(amount):
				var col = load("res://Scenes/Collectables/collectable_item.tscn").instantiate()
				col.item_texture = item["path"]
				col.item_data = {
					"name": item["name"],
					"type": item["type"],
					"description": item["description"],
					"value": item["value"],
					"amount": 1
				}
				col.global_position = global_position
				get_tree().current_scene.call_deferred("add_child", col)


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
