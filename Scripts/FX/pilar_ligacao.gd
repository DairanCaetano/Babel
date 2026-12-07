@tool
extends Node2D
class_name PilarLigacao

## Liga o topo da pilastra MAIOR ao topo da MENOR com uma faixa sólida (pixel perfect),
## formando um quadrilátero: borda de cima da grande -> borda de cima da pequena.
## Acompanha o parallax: a cada quadro lê onde as duas camadas estão.
## O topo de cada pilastra é calculado sozinho pelos tiles pintados na camada
## (linha mais alta e largura total da pilastra).

## Camada da pilastra maior (a da frente)
@export var pilastra_grande: TileMapLayer
## Camada da pilastra menor (a do fundo)
@export var pilastra_pequena: TileMapLayer
## Camada da pilastra do meio (opcional): passa a andar EXATAMENTE entre a grande e a
## pequena, na proporção da altura do topo dela, para encaixar certinho na faixa
@export var pilastra_media: TileMapLayer
## Cor do plano de baixo
@export var cor: Color = Color("433a11")
## Desce a ligação alguns px a partir do topo de cada pilastra (0 = rente ao topo)
@export var recuo_topo: float = 0.0
## Altura da "caixa": a faixa sobe esse tanto e fecha um bloco (0 = só o plano)
@export var altura_caixa: float = 10.0
## Cor das laterais da caixa (alfa 0 = usa a cor principal escurecida)
@export var cor_lateral: Color = Color("ad8f26")
## Usa as pontas do DESENHO do capitel (pixels opacos), e não a borda dos tiles
@export var pontas_pelo_desenho: bool = true

var _topo_grande: Rect2 = Rect2()
var _topo_pequena: Rect2 = Rect2()
var _topo_media: Rect2 = Rect2()
var _base_g: Vector2
var _base_p: Vector2
var _base_m: Vector2
var _peso_media: float = 0.5


func _ready() -> void:
	# Roda depois das camadas de parallax: a faixa não fica 1 quadro atrasada
	process_priority = 10
	_calcular_topos()
	if pilastra_grande:
		_base_g = pilastra_grande.position
	if pilastra_pequena:
		_base_p = pilastra_pequena.position
	if pilastra_media:
		_base_m = pilastra_media.position
		_topo_media = _topo_da_camada(pilastra_media)
		# Onde o topo da média fica entre o da grande (0) e o da pequena (1)
		var dy := _topo_pequena.position.y - _topo_grande.position.y
		if absf(dy) > 0.01:
			_peso_media = clampf((_topo_media.position.y - _topo_grande.position.y) / dy, 0.0, 1.0)


func _process(_delta: float) -> void:
	# A pilastra do meio anda na proporção certa entre a grande e a pequena
	if not Engine.is_editor_hint() and pilastra_media and pilastra_grande and pilastra_pequena:
		var off_g := pilastra_grande.position - _base_g
		var off_p := pilastra_pequena.position - _base_p
		pilastra_media.position = (_base_m + off_g.lerp(off_p, _peso_media)).round()
	queue_redraw()


## Topo de cada pilastra no espaço da própria camada: x de ponta a ponta, y da linha mais alta
func _calcular_topos() -> void:
	_topo_grande = _topo_da_camada(pilastra_grande)
	_topo_pequena = _topo_da_camada(pilastra_pequena)


func _topo_da_camada(camada: TileMapLayer) -> Rect2:
	if camada == null:
		return Rect2()
	var celulas := camada.get_used_cells()
	if celulas.is_empty():
		return Rect2()
	# Topo = a linha MAIS ALTA entre as mais largas (o capitel), ignorando
	# enfeites soltos de 1 tile acima dele
	var linhas: Dictionary = {}   # y -> [min_x, max_x]
	for c in celulas:
		if linhas.has(c.y):
			var r: Array = linhas[c.y]
			linhas[c.y] = [mini(r[0], c.x), maxi(r[1], c.x)]
		else:
			linhas[c.y] = [c.x, c.x]
	var maior := 0
	for y in linhas:
		maior = maxi(maior, linhas[y][1] - linhas[y][0])
	var min_y := 1000000
	for y in linhas:
		if linhas[y][1] - linhas[y][0] == maior:
			min_y = mini(min_y, y)
	var min_x: int = linhas[min_y][0]
	var max_x: int = linhas[min_y][1]
	var tam: Vector2 = Vector2(camada.tile_set.tile_size) if camada.tile_set else Vector2(16, 16)
	var esquerda := camada.map_to_local(Vector2i(min_x, min_y)) - tam * 0.5
	var direita := camada.map_to_local(Vector2i(max_x, min_y)) + Vector2(tam.x * 0.5, -tam.y * 0.5)
	var topo := Rect2(esquerda, Vector2(direita.x - esquerda.x, 0.0))
	if pontas_pelo_desenho:
		var r = _pontas_do_desenho(camada, min_y, min_x, max_x, tam)
		if r != null:
			topo = r
	return topo


## Pontas reais do capitel: pixel opaco mais à esquerda, mais à direita e mais alto
## nos tiles da linha do topo (lido da textura do tileset)
func _pontas_do_desenho(camada: TileMapLayer, y: int, x0: int, x1: int, tam: Vector2) -> Variant:
	var esq := INF
	var dir := -INF
	var cima := INF
	for x in range(x0, x1 + 1):
		var cel := Vector2i(x, y)
		var fonte_id := camada.get_cell_source_id(cel)
		if fonte_id < 0:
			continue
		var fonte = camada.tile_set.get_source(fonte_id)
		if not (fonte is TileSetAtlasSource) or fonte.texture == null:
			continue
		var img: Image = fonte.texture.get_image()
		if img == null:
			continue
		var regiao: Rect2i = fonte.get_tile_texture_region(camada.get_cell_atlas_coords(cel))
		var canto := camada.map_to_local(cel) - tam * 0.5
		for py in regiao.size.y:
			for px in regiao.size.x:
				if img.get_pixel(regiao.position.x + px, regiao.position.y + py).a > 0.5:
					esq = minf(esq, canto.x + px)
					dir = maxf(dir, canto.x + px + 1)
					cima = minf(cima, canto.y + py)
	if esq == INF:
		return null
	return Rect2(Vector2(esq, cima), Vector2(dir - esq, 0.0))


## Cantos do topo (esquerdo e direito) no espaço deste nó, já com o parallax atual
func _cantos(camada: TileMapLayer, topo: Rect2) -> PackedVector2Array:
	var a := to_local(camada.to_global(topo.position + Vector2(0, recuo_topo)))
	var b := to_local(camada.to_global(topo.position + Vector2(topo.size.x, recuo_topo)))
	return PackedVector2Array([a.round(), b.round()])


func _draw() -> void:
	if pilastra_grande == null or pilastra_pequena == null:
		return
	if Engine.is_editor_hint():
		_calcular_topos()
	if _topo_grande.size.x <= 0.0 or _topo_pequena.size.x <= 0.0:
		return
	var g := _cantos(pilastra_grande, _topo_grande)
	var p := _cantos(pilastra_pequena, _topo_pequena)
	# Plano de baixo: esquerda da grande -> direita da grande -> direita da pequena -> esquerda da pequena
	var base := PackedVector2Array([g[0], g[1], p[1], p[0]])
	# Caixa: cada aresta do plano sobe "altura_caixa" (laterais), e o plano fica na frente
	if altura_caixa > 0.0:
		var lateral := cor_lateral if cor_lateral.a > 0.0 else cor.darkened(0.3)
		var sobe := Vector2(0, -roundf(altura_caixa))
		for i in base.size():
			var a := base[i]
			var b := base[(i + 1) % base.size()]
			_preencher(PackedVector2Array([a, b, b + sobe, a + sobe]), lateral)
	_preencher(base, cor)


## Preenchimento pixel perfect: varre linha a linha e pinta só pixels inteiros cujo
## centro cai dentro do polígono (sem anti-alias, sem pixel repetido)
func _preencher(poli: PackedVector2Array, cor_fill: Color) -> void:
	var min_y := poli[0].y
	var max_y := poli[0].y
	for v in poli:
		min_y = minf(min_y, v.y)
		max_y = maxf(max_y, v.y)
	for y in range(int(floor(min_y)), int(ceil(max_y)) + 1):
		var cy := float(y) + 0.5
		var cruzamentos: Array = []
		for i in poli.size():
			var a := poli[i]
			var b := poli[(i + 1) % poli.size()]
			if (a.y <= cy and b.y > cy) or (b.y <= cy and a.y > cy):
				cruzamentos.append(a.x + (cy - a.y) / (b.y - a.y) * (b.x - a.x))
		cruzamentos.sort()
		var k := 0
		while k + 1 < cruzamentos.size():
			var x0 := int(round(cruzamentos[k]))
			var x1 := int(round(cruzamentos[k + 1]))
			if x1 > x0:
				draw_rect(Rect2(x0, y, x1 - x0, 1), cor_fill)
			k += 2
