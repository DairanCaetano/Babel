extends CharacterBody2D
class_name FrogEgito

## Sapo decorativo do Egito (remanescente das pragas).
## Fica em idle (quadros 0 e 1). Quando a Tola passa por ele, pula para frente
## (quadro 2) e, ao pousar, vira para o outro lado. De vez em quando também
## dá um pulo sozinho para frente e volta ao idle.
## Só colide com o chão: não bloqueia a Tola.

@export_category("Direção")
## Ligado = começa olhando para a direita
@export var facing_right: bool = false
## Para que lado o desenho do sprite olha (o sapo 16x16 foi desenhado olhando para a direita)
@export var sprite_faces_right: bool = true

@export_category("Pulo")
## Velocidade do pulo: x = para frente, y = para cima (negativo)
@export var jump_velocity: Vector2 = Vector2(70, -156)
## Multiplicador da gravidade do projeto
@export var gravity_scale: float = 1.0
## Intervalo (s) sorteado entre pulos espontâneos: mínimo e máximo
@export var random_jump_interval: Vector2 = Vector2(4, 9)
## Tempo (s) sem reagir de novo à Tola depois de pular
@export var player_jump_cooldown: float = 0.6
## Máximo de pulos para um mesmo lado a partir do ponto inicial (área segura).
## Com 2: pode ir até 2 pulos à direita ou 2 à esquerda do centro.
@export var max_jumps_from_center: int = 2

@export_category("Animação")
## Velocidade do idle (quadros 0 e 1), em quadros por segundo
@export var idle_fps: float = 3.0
## Quadro do pulo
@export var jump_frame: int = 2

@onready var _sprite: Sprite2D = $Sprite
@onready var _detection: Area2D = $Detection

var _gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var _jumping: bool = false
var _turn_on_land: bool = false
var _air_time: float = 0.0
var _idle_time: float = 0.0
var _next_jump: float = 0.0
var _cooldown: float = 0.0
## Pulos de distância do ponto inicial: positivo = à direita, negativo = à esquerda
var _offset: int = 0


func _ready() -> void:
	_detection.body_entered.connect(_on_detection_body_entered)
	_idle_time = randf() * 2.0  # sapos lado a lado não piscam juntos
	_apply_facing()
	_schedule_random_jump()


func _physics_process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta

	if not is_on_floor():
		velocity.y += _gravity * gravity_scale * delta

	if _jumping:
		_air_time += delta
		move_and_slide()
		if _air_time > 0.05 and is_on_floor():
			_land()
		return

	velocity.x = 0.0
	move_and_slide()

	# Idle: alterna os quadros 0 e 1
	_idle_time += delta
	_sprite.frame = int(_idle_time * idle_fps) % 2

	# Pulo espontâneo
	_next_jump -= delta
	if _next_jump <= 0.0 and is_on_floor():
		_jump(false)


func _on_detection_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if _jumping or _cooldown > 0.0 or not is_on_floor():
		return
	_jump(true)
	_cooldown = player_jump_cooldown


## Pula para frente. Se foi a Tola que assustou, vira para o outro lado ao pousar.
func _jump(from_player: bool) -> void:
	# Área segura: no limite, vira para o outro lado antes de pular
	var passo: int = 1 if facing_right else -1
	if absi(_offset + passo) > max_jumps_from_center:
		facing_right = not facing_right
		_apply_facing()
		passo = -passo
	_offset += passo
	_jumping = true
	_turn_on_land = from_player
	_air_time = 0.0
	var dir: float = 1.0 if facing_right else -1.0
	velocity = Vector2(dir * jump_velocity.x, jump_velocity.y)
	_sprite.frame = jump_frame


func _land() -> void:
	_jumping = false
	velocity.x = 0.0
	if _turn_on_land:
		facing_right = not facing_right
		_apply_facing()
	_turn_on_land = false
	_idle_time = 0.0
	_sprite.frame = 0
	_schedule_random_jump()


func _schedule_random_jump() -> void:
	_next_jump = randf_range(random_jump_interval.x, maxf(random_jump_interval.y, random_jump_interval.x))


func _apply_facing() -> void:
	# Espelha quando o lado desejado é diferente do lado do desenho
	_sprite.flip_h = facing_right != sprite_faces_right
