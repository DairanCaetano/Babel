extends Node2D
class_name CristalEstilhacos

## Estilhaços de cristal em pixel perfect: pedaços com formas de pixel art,
## paletas sorteadas, queda lenta, "giro" só de 90° ou espelhado (sem deformar)
## e pisca antes de sumir. Se apaga sozinho quando o último pedaço some.
##
## Uso: var e := CristalEstilhacos.new()
##      nivel.add_child(e)
##      e.global_position = global_position.round()

@export_group("Quantidade")
@export var quantidade_grandes: int = 9
@export var quantidade_pequenos: int = 25
@export var quantidade_pontos: int = 16

@export_group("Saída")
## Meia largura e meia altura da área de onde os pedaços saem (o corpo do cristal)
@export var area_saida: Vector2 = Vector2(16, 22)
@export var velocidade_min: float = 18.0
@export var velocidade_max: float = 45.0
## Impulso extra pra cima no momento da quebra
@export var impulso_cima_min: float = 15.0
@export var impulso_cima_max: float = 35.0

@export_group("Queda")
@export var gravidade: float = 40.0
## Quanto da velocidade sobra por segundo (menor = cai mais devagar / freia mais)
@export_range(0.0, 1.0) var resistencia_ar: float = 0.35
@export var vida_min: float = 1.6
@export var vida_max: float = 2.6
@export var tempo_piscando: float = 0.5
@export var giro_min: float = 0.25
@export var giro_max: float = 0.6

@export_group("Cores")
## Cada paleta: [topo, corpo 1, corpo 2, base]
@export var paleta_rosa: PackedColorArray = PackedColorArray([Color8(255, 104, 209), Color8(203, 2, 88), Color8(222, 10, 147), Color8(129, 1, 81)])
@export var paleta_contorno: PackedColorArray = PackedColorArray([Color8(255, 140, 185), Color8(255, 60, 120), Color8(255, 90, 150), Color8(150, 20, 70)])
@export var paleta_azul: PackedColorArray = PackedColorArray([Color8(170, 240, 255), Color8(60, 200, 255), Color8(100, 215, 255), Color8(28, 105, 175)])
@export var peso_rosa: float = 0.45
@export var peso_contorno: float = 0.27
@export var peso_azul: float = 0.28
## Cores dos pixels de brilho e dos pontinhos soltos
@export var cores_brilho: PackedColorArray = PackedColorArray([Color8(255, 236, 246), Color8(255, 240, 140)])
@export_range(0.0, 1.0) var chance_brilho: float = 0.6

const FORMAS_PEQUENAS: Array = [
	[" XX ", "XXXX"],
	[" XX", "XXX"],
	["XX ", "XXX"],
	["X ", "XX"],
	["X"],
	["XX", "XX"],
]
const FORMAS_GRANDES: Array = [
	["XXXX", "XXX ", " XX ", "  X "],
	["  X", " XX", "XXX", "XXX", " XX"],
	["  X  ", "  XX ", " XXX ", " XXXX", "XXXXX"],
	["  X", " XX", "XXX"],
	["X ", "XX", "XX", "X "],
]

var _pedacos: Array[Dictionary] = []
var _pisca := false
var _tempo_pisca := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for i in quantidade_grandes:
		_criar_pedaco(FORMAS_GRANDES.pick_random(), false)
	for i in quantidade_pequenos:
		_criar_pedaco(FORMAS_PEQUENAS.pick_random(), false)
	for i in quantidade_pontos:
		_criar_pedaco(["X"], true)


func _criar_pedaco(forma: Array, ponto: bool) -> void:
	# Ponto de saída dentro de uma elipse do tamanho do cristal
	var a := randf() * TAU
	var r := sqrt(randf())
	var saida := Vector2(cos(a) * area_saida.x, sin(a) * area_saida.y) * r
	var direcao := saida.normalized() if saida.length() > 0.5 else Vector2.UP
	var v := randf_range(velocidade_min, velocidade_max)
	var vel := Vector2(direcao.x * v, direcao.y * v * 0.6 - randf_range(impulso_cima_min, impulso_cima_max))

	var celulas: Array = []
	if ponto:
		celulas.append([Vector2i.ZERO, cores_brilho[randi() % cores_brilho.size()]])
	else:
		celulas = _colorir(forma, _sortear_paleta())
	var largura := 1
	var altura := 1
	for c in celulas:
		largura = maxi(largura, c[0].x + 1)
		altura = maxi(altura, c[0].y + 1)

	_pedacos.append({
		"pos": saida,
		"vel": vel,
		"celulas": celulas,
		"tam": Vector2i(largura, altura),
		"vida": randf_range(vida_min, vida_max) * (0.8 if ponto else 1.0),
		"t": 0.0,
		"giro": INF if ponto else randf_range(giro_min, giro_max),
		"tg": 0.0,
		"ponto": ponto,
	})


func _sortear_paleta() -> PackedColorArray:
	var total := peso_rosa + peso_contorno + peso_azul
	var s := randf() * total
	if s < peso_rosa:
		return paleta_rosa
	if s < peso_rosa + peso_contorno:
		return paleta_contorno
	return paleta_azul


## Topo claro, corpo alternado, base escura e às vezes 1 pixel de brilho
func _colorir(forma: Array, paleta: PackedColorArray) -> Array:
	var cheio := {}
	for y in forma.size():
		var linha: String = forma[y]
		for x in linha.length():
			if linha[x] == "X":
				cheio[Vector2i(x, y)] = true
	if randf() < 0.5:
		var espelhado := {}
		var w := 0
		for p in cheio:
			w = maxi(w, p.x + 1)
		for p in cheio:
			espelhado[Vector2i(w - 1 - p.x, p.y)] = true
		cheio = espelhado

	var celulas: Array = []
	for p in cheio:
		var cor: Color
		if not cheio.has(p + Vector2i.UP):
			cor = paleta[0]
		elif not cheio.has(p + Vector2i.DOWN):
			cor = paleta[3]
		elif (p.x + p.y) % 3 != 0:
			cor = paleta[1]
		else:
			cor = paleta[2]
		celulas.append([p, cor])
	if celulas.size() > 2 and randf() < chance_brilho:
		celulas[randi() % celulas.size()][1] = cores_brilho[randi() % cores_brilho.size()]
	return celulas


func _process(delta: float) -> void:
	_tempo_pisca += delta
	if _tempo_pisca >= 0.09:
		_tempo_pisca = 0.0
		_pisca = not _pisca

	var freio := pow(resistencia_ar, delta)
	var vivos := 0
	for p in _pedacos:
		p.t += delta
		if p.t >= p.vida:
			continue
		vivos += 1
		p.vel.y += gravidade * delta
		p.vel *= freio
		p.pos += p.vel * delta
		p.tg += delta
		if p.tg >= p.giro:
			p.tg = 0.0
			if randf() < 0.5:
				_girar_90(p)
			else:
				_espelhar(p)

	if vivos == 0:
		queue_free()
		return
	queue_redraw()


func _girar_90(p: Dictionary) -> void:
	var h: int = p.tam.y
	for c in p.celulas:
		var q: Vector2i = c[0]
		c[0] = Vector2i(h - 1 - q.y, q.x)
	p.tam = Vector2i(p.tam.y, p.tam.x)


func _espelhar(p: Dictionary) -> void:
	var w: int = p.tam.x
	for c in p.celulas:
		var q: Vector2i = c[0]
		c[0] = Vector2i(w - 1 - q.x, q.y)


func _draw() -> void:
	for p in _pedacos:
		if p.t >= p.vida:
			continue
		# Pisca antes de sumir; os pontinhos também cintilam o tempo todo
		if p.vida - p.t < tempo_piscando and _pisca:
			continue
		if p.ponto and randf() < 0.3:
			continue
		var base: Vector2 = p.pos.round()
		for c in p.celulas:
			draw_rect(Rect2(base + Vector2(c[0]), Vector2.ONE), c[1])
