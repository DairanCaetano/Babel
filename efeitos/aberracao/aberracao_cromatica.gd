extends CanvasLayer
class_name AberracaoCromatica

## Aberração cromática de tela cheia (teletransporte do Azazel).
## Fica invisível com intensidade 0. Quem controla é o HUD (viagem rápida).
## Precisa ficar ANTES do CRTScreen na árvore para o filtro CRT continuar por cima.

@onready var _rect: ColorRect = $Efeito

var _mat: ShaderMaterial = null
var _tween: Tween = null
var _esvaindo: bool = false


func _ready() -> void:
	add_to_group("aberracao_cromatica")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat = _rect.material as ShaderMaterial
	set_intensidade(0.0)


## 0 = desligado, 1 = máximo (tela toda). Ignorado enquanto está esvaindo.
func set_intensidade(valor: float) -> void:
	if _esvaindo:
		return
	_aplicar(valor)


func _aplicar(valor: float) -> void:
	if _mat == null:
		return
	valor = clampf(valor, 0.0, 1.0)
	_mat.set_shader_parameter("intensidade", valor)
	visible = valor > 0.001


func get_intensidade() -> float:
	if _mat == null:
		return 0.0
	return float(_mat.get_shader_parameter("intensidade"))


## Volta suavemente ao zero (usado na chegada do teletransporte)
func esvair(duracao: float = 0.6) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_esvaindo = true
	_tween = create_tween()
	_tween.tween_method(_aplicar, get_intensidade(), 0.0, duracao)
	await _tween.finished
	_esvaindo = false
