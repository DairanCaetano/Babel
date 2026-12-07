@tool
extends Node2D
class_name TecidoCanto

## Variação do Tecido para CANTOS: uma ponta presa numa parede vertical e a outra no teto.
## O nó marca a ponta da PAREDE; "ponto_teto" (relativo ao nó) é a ponta do TETO.
## A curva é a mesma do Tecido/Varal (barriga para baixo + vento), mas o desenho
## segue a curva pixel a pixel em qualquer inclinação: sem frestas nos trechos
## quase verticais e sem pixel repetido (importante com cor semitransparente).

@export_group("Forma")
## Ponta presa no teto, relativa ao nó (que fica na parede). Ex.: (64, -96)
@export var ponto_teto: Vector2 = Vector2(64, -96)
## Quanto o tecido cai no meio (px)
@export var flacidez: float = 28.0
## Espessura do tecido nas pontas (px)
@export var espessura_pontas: float = 2.0
## Espessura do tecido no meio (px)
@export var espessura_meio: float = 6.0

@export_group("Cores")
@export var cor_tecido: Color = Color("2b2b3a")
## Contorno de 1 px na borda de cima e na de baixo (alfa 0 = sem contorno)
@export var cor_borda: Color = Color(0, 0, 0, 0)

@export_group("Vento")
@export_range(0.0, 3.0) var vento_forca: float = 1.0
@export_range(0.0, 5.0) var vento_velocidade: float = 1.2

var _tempo: float = 0.0


func _process(delta: float) -> void:
	_tempo += delta
	queue_redraw()


## Mesmo cálculo do Tecido/Varal: ponto da borda de cima, com t de 0.0 a 1.0
func _ponto(t: float) -> Vector2:
	var base := ponto_teto * t
	var barriga := 4.0 * t * (1.0 - t)
	var respiro := sin(_tempo * vento_velocidade) * 0.12 * vento_forca
	var balanco := sin(_tempo * vento_velocidade * 0.7 + 1.3) * 1.5 * vento_forca
	return base + Vector2(balanco * barriga, flacidez * barriga * (1.0 + respiro))


func _draw() -> void:
	if ponto_teto.length() < 1.0:
		return
	# Lado para onde o tecido "cai" (a barriga): a espessura cresce para esse lado
	var corda_meio := ponto_teto * 0.5
	var barriga_dir := (_ponto(0.5) - corda_meio)
	if barriga_dir.length() < 0.001:
		barriga_dir = Vector2.DOWN
	barriga_dir = barriga_dir.normalized()

	var comprimento := ponto_teto.length() + flacidez * 2.0
	var amostras := maxi(int(comprimento * 2.0), 8)   # meio pixel de passo na curva
	var corpo: Dictionary = {}    # Vector2i -> true (pixels do tecido, cada um uma vez)
	var bordas: Dictionary = {}   # Vector2i -> true (contorno)
	for s in amostras + 1:
		var t := float(s) / float(amostras)
		var p := _ponto(t)
		# Tangente da curva -> normal apontando para o lado da barriga
		var t2 := clampf(t + 0.5 / float(amostras), 0.0, 1.0)
		var t1 := clampf(t - 0.5 / float(amostras), 0.0, 1.0)
		var tangente := _ponto(t2) - _ponto(t1)
		if tangente.length() < 0.0001:
			tangente = ponto_teto
		var normal := Vector2(-tangente.y, tangente.x).normalized()
		if normal.dot(barriga_dir) < 0.0:
			normal = -normal
		var barriga := 4.0 * t * (1.0 - t)
		var espessura := maxf(lerpf(espessura_pontas, espessura_meio, barriga), 1.0)
		var k := 0.0
		while k <= espessura - 1.0:
			corpo[Vector2i((p + normal * k).round())] = true
			k += 0.5
		if cor_borda.a > 0.0:
			bordas[Vector2i(p.round())] = true
			bordas[Vector2i((p + normal * (espessura - 1.0)).round())] = true
	for px in corpo:
		if not bordas.has(px):
			draw_rect(Rect2(Vector2(px), Vector2.ONE), cor_tecido)
	for px in bordas:
		draw_rect(Rect2(Vector2(px), Vector2.ONE), cor_borda)
