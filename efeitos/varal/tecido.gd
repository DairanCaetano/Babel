@tool
extends Node2D
class_name Tecido

## Faixa de tecido pendurada, pixel perfect (efeitos inspirados em Celeste).
## A borda de cima é a mesma curva do Varal (mesma barriga e mesmo balanço);
## a de baixo acompanha, alguns pixels abaixo, e o meio é preenchido.
## O nó marca o início do tecido; "ponto_final" (relativo) é o fim.

@export_group("Forma")
## Fim do tecido, relativo ao nó. X = comprimento; Y = desnível entre as pontas
@export var ponto_final: Vector2 = Vector2(160, 0)
## Quanto o tecido cai no meio (px), igual à flacidez do Varal
@export var flacidez: float = 14.0
## Espessura do tecido nas pontas (px)
@export var espessura_pontas: float = 2.0
## Espessura do tecido no meio (px). Maior = parte de baixo mais caída
@export var espessura_meio: float = 6.0

@export_group("Cores")
@export var cor_tecido: Color = Color("2b2b3a")
## Contorno de 1 px em cima e embaixo (alfa 0 = sem contorno)
@export var cor_borda: Color = Color(0, 0, 0, 0)

@export_group("Vento")
@export_range(0.0, 3.0) var vento_forca: float = 1.0
@export_range(0.0, 5.0) var vento_velocidade: float = 1.2

var _tempo: float = 0.0


func _process(delta: float) -> void:
	_tempo += delta
	queue_redraw()


## Mesmo cálculo do Varal: ponto da borda de cima, com t de 0.0 a 1.0
func _ponto(t: float) -> Vector2:
	var base := ponto_final * t
	var barriga := 4.0 * t * (1.0 - t)
	var respiro := sin(_tempo * vento_velocidade) * 0.12 * vento_forca
	var balanco := sin(_tempo * vento_velocidade * 0.7 + 1.3) * 1.5 * vento_forca
	return base + Vector2(balanco * barriga, flacidez * barriga * (1.0 + respiro))


func _draw() -> void:
	var comprimento := int(round(absf(ponto_final.x)))
	if comprimento <= 0:
		return
	# Amostra o tecido em meio pixel e guarda UMA coluna por x inteiro:
	# sem frestas (colunas faltando) e sem sobreposição (colunas repetidas),
	# o que importa quando a cor é semitransparente.
	var colunas: Dictionary = {}
	var amostras := comprimento * 2
	for s in amostras + 1:
		var t := float(s) / float(amostras)
		var p := _ponto(t).round()
		var cx := int(p.x)
		if colunas.has(cx):
			continue
		var barriga := 4.0 * t * (1.0 - t)
		var espessura := maxi(int(round(lerpf(espessura_pontas, espessura_meio, barriga))), 1)
		colunas[cx] = Vector2i(int(p.y), espessura)
	if colunas.is_empty():
		return
	var xs: Array = colunas.keys()
	xs.sort()
	var anterior: Vector2i = colunas[xs[0]]
	for cx in range(int(xs[0]), int(xs[xs.size() - 1]) + 1):
		var c: Vector2i = colunas.get(cx, anterior)
		anterior = c
		draw_rect(Rect2(cx, c.x, 1, c.y), cor_tecido)
		if cor_borda.a > 0.0:
			draw_rect(Rect2(cx, c.x, 1, 1), cor_borda)
			if c.y > 1:
				draw_rect(Rect2(cx, c.x + c.y - 1, 1, 1), cor_borda)
