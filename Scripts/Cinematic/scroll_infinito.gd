extends Node2D
class_name ScrollInfinito
## Move este nó (e os filhos) sem parar para um lado, repetindo a cada `largura`
## px, como os BGs. Use 2 cópias do sprite como filhos: uma na posição normal e
## outra deslocada `largura` px para TRÁS do movimento (à esquerda, se vai para
## a direita). Assim sempre há uma cópia cobrindo a tela.

## Velocidade em px/s (positivo = direita, negativo = esquerda)
@export var velocidade: float = 20.0
## Largura de um "pedaço" que se repete (px)
@export var largura: float = 480.0
## Arredonda a posição para pixels inteiros (a pixel art não treme)
@export var pixel_perfect: bool = true

var _base_x: float = 0.0
var _offset: float = 0.0

func _ready() -> void:
	_base_x = position.x

func _process(delta: float) -> void:
	if largura <= 0.0:
		return
	_offset = fposmod(_offset + velocidade * delta, largura)
	var _x: float = _offset
	if pixel_perfect:
		_x = roundf(_x)
	position.x = _base_x + _x
