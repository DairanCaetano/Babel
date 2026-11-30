@tool
extends Node2D
class_name PanoVaral

## Faixa de pano pendurada entre dois pontos, pixel perfect (efeitos inspirados em Celeste).
## Borda de cima quase reta, borda de baixo mais caída, o meio preenchido de cor.
## O vento faz o pano "respirar" e a borda de baixo ondular.
## O nó marca o início do pano; "ponto_final" (relativo) é o fim.

@export_group("Forma")
@export var ponto_final: Vector2 = Vector2(120, 0)
## Quanto a borda de CIMA cai no meio (px)
@export var flacidez_topo: float = 3.0
## Quanto a borda de BAIXO cai no meio (px). Maior que a de cima = pano mais "gordo"
@export var flacidez_base: float = 16.0

@export_group("Cores")
@export var cor_pano: Color = Color("000000")
## Contorno de 1 px nas bordas (alfa 0 = sem contorno)
@export var cor_borda: Color = Color(0, 0, 0, 0)

@export_group("Vento")
@export_range(0.0, 3.0) var vento_forca: float = 1.0
@export_range(0.0, 5.0) var vento_velocidade: float = 1.2
## Ondinha que corre pela borda de baixo (px)
@export_range(0.0, 4.0) var ondulacao: float = 1.0
## Quantas ondinhas cabem ao longo do pano
@export_range(0.0, 0.5) var ondulacao_frequencia: float = 0.12

var _tempo: float = 0.0


func _process(delta: float) -> void:
	_tempo += delta
	queue_redraw()


## 0 nas pontas, 1 no meio (forma de barriga)
func _barriga(t: float) -> float:
	return 4.0 * t * (1.0 - t)


func _draw() -> void:
	var comprimento := int(round(absf(ponto_final.x)))
	if comprimento <= 0:
		return
	var sentido: float = signf(ponto_final.x)
	var respiro := sin(_tempo * vento_velocidade) * 0.15 * vento_forca
	var balanco := sin(_tempo * vento_velocidade * 0.7 + 1.3) * vento_forca

	for i in comprimento + 1:
		var t := float(i) / float(comprimento)
		var b := _barriga(t)
		var x := int(round(i * sentido + balanco * b))
		var base_y := ponto_final.y * t
		var topo := base_y + flacidez_topo * b * (1.0 + respiro)
		var onda := sin(_tempo * vento_velocidade * 2.0 - i * ondulacao_frequencia) * ondulacao * b
		var fundo := base_y + flacidez_base * b * (1.0 + respiro) + onda
		var y0 := int(round(topo))
		var y1 := int(round(fundo))
		if y1 < y0:
			y1 = y0
		draw_rect(Rect2(x, y0, 1, y1 - y0 + 1), cor_pano)
		if cor_borda.a > 0.0:
			draw_rect(Rect2(x, y0, 1, 1), cor_borda)
			draw_rect(Rect2(x, y1, 1, 1), cor_borda)
