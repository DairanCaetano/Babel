@tool
extends Node2D
class_name TecidoFios

## Vários fios finos de tecido (1 px) saindo de um PONTO CENTRAL (o próprio nó).
## Cada fio faz o "U" padrão do projeto (barriga para baixo + vento), igual ao
## Tecido/TecidoCanto, e vai até uma ponta presa no teto ou numa parede vertical.
## As pontas são relativas ao nó: x positivo = direita, y negativo = para cima.
## O desenho segue a curva pixel a pixel, sem cantos em "L" e sem pixel
## repetido (importante com cor semitransparente).

@export_group("Pontas")
## Pontas dos fios que saem para a DIREITA (relativas ao nó)
@export var pontas_direita: PackedVector2Array = PackedVector2Array([
	Vector2(36, -6), Vector2(70, -4), Vector2(104, -2), Vector2(128, 36),
])
## Pontas dos fios que saem para a ESQUERDA (relativas ao nó)
@export var pontas_esquerda: PackedVector2Array = PackedVector2Array([
	Vector2(-30, -6), Vector2(-62, -4), Vector2(-94, -2), Vector2(-120, 24), Vector2(-120, 56),
])

@export_group("Forma")
## Quanto cada fio cai no meio, proporcional ao tamanho dele (0.2 = 20% do comprimento)
@export_range(0.0, 1.0, 0.01) var queda: float = 0.2
## Variação da queda entre os fios, para não ficarem todos iguais (0 = todos iguais)
@export_range(0.0, 1.0, 0.05) var variacao: float = 0.35

@export_group("Cores")
@export var cor_tecido: Color = Color("2b2b3a")

@export_group("Vento")
@export_range(0.0, 3.0) var vento_forca: float = 1.0
@export_range(0.0, 5.0) var vento_velocidade: float = 1.2
## Cada fio balança um pouco fora de tempo dos outros (0 = todos juntos)
@export_range(0.0, 3.0) var defasagem: float = 1.7

var _tempo: float = 0.0


func _process(delta: float) -> void:
	_tempo += delta
	queue_redraw()


## Ponto do fio em t (0.0 = nó central, 1.0 = ponta). Mesmo cálculo do Tecido.
func _ponto(fim: Vector2, t: float, queda_px: float, fase: float) -> Vector2:
	var barriga := 4.0 * t * (1.0 - t)
	var respiro := sin(_tempo * vento_velocidade + fase) * 0.12 * vento_forca
	var balanco := sin(_tempo * vento_velocidade * 0.7 + 1.3 + fase) * 1.5 * vento_forca
	return fim * t + Vector2(balanco * barriga, queda_px * barriga * (1.0 + respiro))


## Número "aleatório" fixo por fio (0..1), para a variação não mudar a cada frame
func _sorteio(i: int) -> float:
	var v := sin(float(i) * 12.9898 + 4.1) * 43758.5453
	return v - floorf(v)


func _draw() -> void:
	var desenhados: Dictionary = {}   # Vector2i -> true: cada pixel só uma vez
	var fios: Array[Vector2] = []
	fios.append_array(Array(pontas_direita))
	fios.append_array(Array(pontas_esquerda))
	for i in fios.size():
		var fim: Vector2 = fios[i]
		if fim.length() < 1.0:
			continue
		var queda_px := fim.length() * queda * (1.0 + variacao * (_sorteio(i) - 0.5) * 2.0)
		for px in _linha(fim, maxf(queda_px, 0.0), float(i) * defasagem):
			if not desenhados.has(px):
				desenhados[px] = true
				draw_rect(Rect2(Vector2(px), Vector2.ONE), cor_tecido)


## Pixels de um fio, em ordem, sem buracos e sem cantos em "L"
func _linha(fim: Vector2, queda_px: float, fase: float) -> Array[Vector2i]:
	var amostras := maxi(int((fim.length() + queda_px * 2.0) * 2.0), 4)
	var pts: Array[Vector2i] = []
	for s in amostras + 1:
		var p := Vector2i(_ponto(fim, float(s) / float(amostras), queda_px, fase).round())
		if pts.is_empty():
			pts.append(p)
			continue
		var a: Vector2i = pts[pts.size() - 1]
		if a == p:
			continue
		# Preenche se pulou mais de 1 pixel
		while maxi(absi(p.x - a.x), absi(p.y - a.y)) > 1:
			a += Vector2i(signi(p.x - a.x), signi(p.y - a.y))
			pts.append(a)
		pts.append(p)

	# Tira os cantos em "L" (pixel que só liga dois vizinhos na diagonal)
	var limpo: Array[Vector2i] = []
	for i in pts.size():
		if not limpo.is_empty() and i + 1 < pts.size():
			var antes: Vector2i = limpo[limpo.size() - 1]
			var depois: Vector2i = pts[i + 1]
			if absi(antes.x - depois.x) == 1 and absi(antes.y - depois.y) == 1:
				continue
		limpo.append(pts[i])
	return limpo
