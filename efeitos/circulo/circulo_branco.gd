extends CanvasLayer
class_name CirculoBranco

## Círculo branco de tela cheia, pixel perfect, que cresce ou encolhe a partir de um ponto do mundo.
## Reutilizável: expandir() para cobrir a tela, encolher() para revelar.
## As duas funções podem ser esperadas com await.
## Uso no teletransporte: cresce do Azazel e, na fase nova, encolhe até a Tola.

## Duração padrão de cada animação (s)
@export var duracao_padrao: float = 0.3
@export var cor: Color = Color.WHITE:
	set(v):
		cor = v
		if _mat:
			_mat.set_shader_parameter("cor", cor)

@onready var _rect: ColorRect = $Circulo

var _mat: ShaderMaterial = null
var _tween: Tween = null
var _raio: float = 0.0


func _ready() -> void:
	add_to_group("circulo_branco")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat = _rect.material as ShaderMaterial
	_mat.set_shader_parameter("cor", cor)
	_set_raio(0.0)
	visible = false


## Cresce de um ponto até cobrir a tela inteira.
func expandir(pos_global: Vector2, duracao: float = -1.0) -> void:
	if duracao < 0.0:
		duracao = duracao_padrao
	var c := _centro_tela(pos_global)
	_mat.set_shader_parameter("centro", c)
	visible = true
	await _animar(0.0, _raio_maximo(c), duracao, Tween.EASE_IN)


## Começa cobrindo a tela e encolhe até sumir no ponto.
func encolher(pos_global: Vector2, duracao: float = -1.0) -> void:
	if duracao < 0.0:
		duracao = duracao_padrao
	var c := _centro_tela(pos_global)
	_mat.set_shader_parameter("centro", c)
	visible = true
	await _animar(_raio_maximo(c), 0.0, duracao, Tween.EASE_OUT)
	visible = false


## Tela toda coberta, sem animação.
func cobrir() -> void:
	_set_raio(10000.0)
	visible = true


func esconder() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_set_raio(0.0)
	visible = false


func _animar(de: float, ate: float, duracao: float, suave: Tween.EaseType) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_set_raio(de)
	_tween = create_tween()
	_tween.tween_method(_set_raio, de, ate, maxf(duracao, 0.01)).set_trans(Tween.TRANS_QUAD).set_ease(suave)
	await _tween.finished


func _set_raio(r: float) -> void:
	_raio = r
	if _mat:
		_mat.set_shader_parameter("raio", r)


## Posição do mundo -> pixel da tela do jogo (480x270), já com a câmera
func _centro_tela(pos_global: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * pos_global


## Distância até o canto mais longe da tela (+ folga): garante cobrir tudo
func _raio_maximo(c: Vector2) -> float:
	var res: Vector2 = _mat.get_shader_parameter("resolucao_jogo")
	var cantos := [Vector2.ZERO, Vector2(res.x, 0), Vector2(0, res.y), res]
	var m := 0.0
	for k in cantos:
		m = maxf(m, c.distance_to(k))
	return m + 2.0
