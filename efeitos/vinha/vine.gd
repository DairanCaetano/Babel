@tool
extends Node2D
class_name Vine

## Vinha com física Verlet, estilo Animal Well.
## A origem (0, 0) do nó é o canto superior esquerdo da área da vinha (encostar no teto).
## Cada fio é uma corrente de pontos; cada pixel é desenhado por código (Bresenham).

@export_group("Formato")
@export var area_width: int = 32:
	set(value):
		area_width = value
		_rebuild()
@export var area_height: int = 64:
	set(value):
		area_height = value
		_rebuild()
@export_range(1, 16) var strand_count: int = 8:
	set(value):
		strand_count = value
		_rebuild()
@export_range(1.0, 8.0) var segment_length: float = 3.0:
	set(value):
		segment_length = value
		_rebuild()
@export_range(0.1, 1.0) var min_length_ratio: float = 0.55:
	set(value):
		min_length_ratio = value
		_rebuild()
@export var random_seed: int = 1:
	set(value):
		random_seed = value
		_rebuild()
## Modelo da vinha: muda as diferenças de comprimento entre os fios.
## 0 = sorteado (usa min_length_ratio) | 1, 2, 3 = modelos prontos
@export_range(0, 3) var modelo: int = 1:
	set(value):
		modelo = value
		_rebuild()

@export_group("Zigue-zague")
## O fio é feito de trechos retos que alternam entre a coluna de origem e a vizinha:
## desce reto, desloca 1 px para o lado, desce reto, volta 1 px, e assim por diante.
## Deslocamento de cada degrau (px)
@export var zigzag_desvio: int = 1:
	set(value):
		zigzag_desvio = value
		_rebuild()
## Altura mínima e máxima de cada trecho reto (px), sorteada por trecho
@export var zigzag_trecho_min: int = 3:
	set(value):
		zigzag_trecho_min = value
		_rebuild()
@export var zigzag_trecho_max: int = 12:
	set(value):
		zigzag_trecho_max = value
		_rebuild()
## Força que puxa o fio de volta ao formato de zigue-zague (0 = solto, sem formato)
@export_range(0.0, 1.0) var forca_forma: float = 0.06

@export_group("Física")
@export var gravity: float = 450.0
@export_range(0.8, 1.0) var damping: float = 0.94
@export_range(1, 20) var constraint_iterations: int = 6
@export var sway_strength: float = 20.0
@export var sway_speed: float = 1.2

@export_group("Jogador")
@export var push_radius: float = 6.0
@export_range(0.0, 1.0) var push_strength: float = 0.3
@export_range(0.0, 1.0) var drag_strength: float = 0.12
## Quanto da reação vale na vertical (0.2 = pulo de baixo para cima levanta pouco a vinha)
@export_range(0.0, 1.0) var vertical_response: float = 0.2
## Desloca a posição do global.character até o centro do corpo, se a origem dele não for o centro.
@export var player_center_offset: Vector2 = Vector2.ZERO
## Metade da altura do corpo do jogador (ele é tratado como uma cápsula vertical).
@export var player_half_height: float = 15.0

@export_group("Visual")
@export var color_top: Color = Color("005c24"):
	set(value):
		color_top = value
		queue_redraw()
@export var color_bottom: Color = Color("009239"):
	set(value):
		color_bottom = value
		queue_redraw()
@export var dotted: bool = false:
	set(value):
		dotted = value
		queue_redraw()

var _pos: Array[PackedVector2Array] = []
var _prev: Array[PackedVector2Array] = []
var _anchor: Array[Vector2] = []
var _phase: Array[float] = []
var _dot_offset: Array[int] = []
var _rest_x: Array[PackedFloat32Array] = []

## Comprimento de cada fio (fração da altura) em cada modelo
const MODELOS: Array = [
	[],
	[1.0, 0.45, 0.8, 0.3],
	[0.35, 0.95, 0.55, 0.2, 0.75],
	[0.6, 0.25, 1.0, 0.4],
]
var _time: float = 0.0
var _notifier: VisibleOnScreenNotifier2D = null


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	_notifier = VisibleOnScreenNotifier2D.new()
	var margin: float = push_radius + 16.0
	_notifier.rect = Rect2(-margin, 0.0, area_width + margin * 2.0, area_height + margin)
	add_child(_notifier)


func _rebuild() -> void:
	_pos.clear()
	_prev.clear()
	_anchor.clear()
	_phase.clear()
	_dot_offset.clear()
	_rest_x.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	for s in strand_count:
		var t: float = (s + 0.5) / float(strand_count)
		var x: float = roundf(t * area_width + rng.randf_range(-1.0, 1.0))
		x = clampf(x, 0.0, area_width - 1.0)
		var ratio: float = rng.randf_range(min_length_ratio, 1.0)
		if modelo > 0 and modelo < MODELOS.size():
			var padrao: Array = MODELOS[modelo]
			ratio = float(padrao[s % padrao.size()]) * rng.randf_range(0.9, 1.0)
		var length: float = area_height * ratio
		var segs: int = maxi(1, int(length / segment_length))
		# Metade dos fios desloca para a esquerda, metade para a direita
		var lado: float = 1.0 if rng.randf() < 0.5 else -1.0
		var degraus: PackedFloat32Array = _sortear_degraus(rng, length)
		var pos := PackedVector2Array()
		var rest := PackedFloat32Array()
		for i in segs + 1:
			var y: float = i * segment_length
			var rx: float = x + _degrau_em(degraus, y) * zigzag_desvio * lado
			rest.append(rx)
			pos.append(Vector2(rx, y))
		_rest_x.append(rest)
		_pos.append(pos)
		_prev.append(pos.duplicate())
		_anchor.append(Vector2(x, 0.0))
		_phase.append(rng.randf() * TAU)
		_dot_offset.append(rng.randi() % 2)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _notifier != null and not _notifier.is_on_screen():
		return
	_time += delta

	# Jogador como cápsula vertical (segmento p_top -> p_bottom com raio push_radius)
	var has_player: bool = false
	var p_top := Vector2.ZERO
	var p_bottom := Vector2.ZERO
	var p_vel := Vector2.ZERO
	var character: Node2D = _get_character()
	if character != null:
		var c: Vector2 = to_local(character.global_position + player_center_offset)
		var margin: float = push_radius + player_half_height
		if c.x > -margin and c.x < area_width + margin and c.y > -margin and c.y < area_height + margin:
			has_player = true
			p_top = c - Vector2(0.0, player_half_height)
			p_bottom = c + Vector2(0.0, player_half_height)
			var v = character.get("velocity")
			if v is Vector2:
				p_vel = v

	var dt2: float = delta * delta
	var r2: float = push_radius * push_radius
	for s in _pos.size():
		var pos: PackedVector2Array = _pos[s]
		var prev: PackedVector2Array = _prev[s]
		var phase: float = _phase[s]
		for i in range(1, pos.size()):
			var p: Vector2 = pos[i]
			var vel: Vector2 = (p - prev[i]) * damping
			prev[i] = p
			var sway: float = sin(_time * sway_speed + phase + i * 0.35) * sway_strength
			p += vel + Vector2(sway, gravity) * dt2
			# Volta devagar ao formato de zigue-zague
			p.x += (_rest_x[s][i] - p.x) * forca_forma
			if has_player:
				var closest := Vector2(p_top.x, clampf(p.y, p_top.y, p_bottom.y))
				var diff: Vector2 = p - closest
				var d2: float = diff.length_squared()
				if d2 < r2:
					var d: float = sqrt(d2)
					var dir: Vector2
					if d > 0.001:
						dir = diff / d
					else:
						dir = Vector2(1.0 if p_vel.x >= 0.0 else -1.0, 0.0)
					# Pesada: empurra menos e quase não sobe quando a Tola pula por baixo
					var push: Vector2 = dir * (push_radius - d) * push_strength
					push.y *= vertical_response
					var drag: Vector2 = p_vel * delta * drag_strength
					drag.y *= vertical_response
					p += push + drag
			pos[i] = p
		pos = _solve_constraints(pos, _anchor[s])
		_pos[s] = pos
		_prev[s] = prev
	queue_redraw()


func _solve_constraints(pos: PackedVector2Array, anchor: Vector2) -> PackedVector2Array:
	var n: int = pos.size()
	for _k in constraint_iterations:
		pos[0] = anchor
		for i in n - 1:
			var a: Vector2 = pos[i]
			var b: Vector2 = pos[i + 1]
			var ab: Vector2 = b - a
			var dist: float = ab.length()
			if dist < 0.0001:
				continue
			var diff: float = (dist - segment_length) / dist
			if i == 0:
				pos[i + 1] = b - ab * diff
			else:
				var corr: Vector2 = ab * diff * 0.5
				pos[i] = a + corr
				pos[i + 1] = b - corr
	pos[0] = anchor
	return pos


func _get_character() -> Node2D:
	var g: Node = get_node_or_null("/root/global")
	if g == null:
		return null
	var c = g.get("character")
	if is_instance_valid(c) and c is Node2D:
		return c
	return null


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(Rect2(0, 0, area_width, area_height), Color(1, 1, 1, 0.15), false)
	for s in _pos.size():
		var pixels: PackedVector2Array = _rasterize(_pos[s])
		for k in pixels.size():
			if dotted and (k + _dot_offset[s]) % 2 == 1:
				continue
			var px: Vector2 = pixels[k]
			var t: float = clampf(px.y / float(area_height), 0.0, 1.0)
			draw_rect(Rect2(px, Vector2.ONE), color_top.lerp(color_bottom, t))


# Converte a corrente de pontos em pixels inteiros (Bresenham), sem pixels repetidos
func _rasterize(pos: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pos.size() - 1:
		var a := Vector2i(pos[i].round())
		var b := Vector2i(pos[i + 1].round())
		var x0: int = a.x
		var y0: int = a.y
		var dx: int = absi(b.x - x0)
		var dy: int = -absi(b.y - y0)
		var sx: int = 1 if x0 < b.x else -1
		var sy: int = 1 if y0 < b.y else -1
		var err: int = dx + dy
		while true:
			var px := Vector2(x0, y0)
			if out.is_empty() or out[out.size() - 1] != px:
				out.append(px)
			if x0 == b.x and y0 == b.y:
				break
			var e2: int = 2 * err
			if e2 >= dy:
				err += dy
				x0 += sx
			if e2 <= dx:
				err += dx
				y0 += sy
	return out


## Alturas (px) onde o fio troca de coluna, sorteadas entre trecho_min e trecho_max.
func _sortear_degraus(rng: RandomNumberGenerator, length: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var lo: int = maxi(zigzag_trecho_min, 1)
	var hi: int = maxi(zigzag_trecho_max, lo)
	var y: float = float(rng.randi_range(lo, hi))
	while y < length:
		out.append(y)
		y += float(rng.randi_range(lo, hi))
	return out


## 0 na coluna de origem, 1 na coluna vizinha (alterna a cada degrau).
func _degrau_em(degraus: PackedFloat32Array, y: float) -> float:
	var n: int = 0
	for d in degraus:
		if y >= d:
			n += 1
		else:
			break
	return float(n % 2)
