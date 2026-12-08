extends Estatuas
class_name EstatuaFarao

# Estátua Faraó (Egito) — mesmo padrão das outras estátuas (Rest / Idle / Dead,
# dano, knockback, morte com pedras e fogo), mas em vez de ir reto na Tola
# ela CIRCULA a Tola num círculo alto: o centro do círculo fica acima dela,
# então a estátua passa por cima e desce raspando na cabeça da Tola.
#
# Ciclo: circula por chase_duration → para tremendo (idle_duration) → volta a circular.

@export_category("Órbita")
## Raio do círculo em volta da Tola (px)
@export var orbit_radius: float = 72.0
## Quanto o CENTRO do círculo fica acima da Tola (px). Maior = círculo mais alto
@export var orbit_height: float = 56.0
## Velocidade da volta (radianos por segundo). 1.6 ≈ uma volta a cada 4 s
@export var orbit_angular_speed: float = 1.6
## Quão rápido ela corrige o caminho para voltar ao círculo
@export var orbit_steer: float = 6.0

var _orbit_angle: float = 0.0
var _orbit_dir: float = 1.0


func _transition_to_chase():
	if current_state != "chase" and _player_in_range and is_instance_valid(_player_in_range):
		# Começa a volta de onde ela está (sem teleporte), subindo por cima da Tola
		_orbit_angle = (global_position - _orbit_center()).angle()
		_orbit_dir = 1.0 if global_position.x < _player_in_range.global_position.x else -1.0
	super._transition_to_chase()


func _orbit_center() -> Vector2:
	return _player_in_range.global_position + Vector2(0, -orbit_height)


func _move_towards_player():
	if not _player_in_range or not is_instance_valid(_player_in_range):
		return

	var delta: float = get_physics_process_delta_time()
	_orbit_angle = wrapf(_orbit_angle + orbit_angular_speed * _orbit_dir * delta, -PI, PI)

	var alvo: Vector2 = _orbit_center() + Vector2(cos(_orbit_angle), sin(_orbit_angle)) * orbit_radius
	velocity = ((alvo - global_position) * orbit_steer).limit_length(move_speed)

	# Sempre olhando para a Tola
	_update_direction(_player_in_range.global_position.x - global_position.x)
