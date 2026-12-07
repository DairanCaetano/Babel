extends Node2D
class_name PilastrasProfundidade
## Desenha as pilastras de TRÁS (Média, Pequena e Fundo) de cada pilastra pintada
## na camada da frente, com parallax em perspectiva (a Tola é o "olho").
## Você só pinta a camada da frente: cada pilastra encontrada ganha a própria
## âncora (o centro dela). Tudo é desenhado por ESTE nó, com uma textura só,
## e só redesenha quando o deslocamento de alguma pilastra muda.
## Coloque este nó logo ANTES da camada da frente na árvore (fica atrás dela).

## Camada com as pilastras grandes (pintadas por você)
@export var camada_frente: TileMapLayer
## CameraZone da sala: só pilastras dentro dela são usadas, e o efeito só roda
## com a Tola dentro dela (+ margem)
@export var room_zone: Node2D

@export_group("Média")
@export var usar_media: bool = true
@export_range(0.0, 1.0, 0.01) var follow_media: float = 0.25
@export var max_media: float = 64.0

@export_group("Pequena")
@export var usar_pequena: bool = true
@export_range(0.0, 1.0, 0.01) var follow_pequena: float = 0.5
@export var max_pequena: float = 128.0

@export_group("Fundo")
@export var usar_fundo: bool = true
@export_range(0.0, 1.0, 0.01) var follow_fundo: float = 0.7
@export var max_fundo: float = 160.0

@export_group("Movimento")
## Tola entre a pilastra e a borda mais próxima da sala: move só esta fração
@export_range(0.0, 1.0, 0.01) var outward_ratio: float = 0.35
## Começo suave do movimento (fração do limite; 0 = desligado)
@export_range(0.0, 2.0, 0.05) var near_softness: float = 0.5
## Margem (px) além da sala em que o efeito ainda é calculado
@export var active_margin: float = 240.0

const TILE: int = 16
## Layout do sprite MAPA_1_EGITO_Decoração_Pilastras_Largas_v01 (em tiles)
## Frente: colunas 4–10, fuste nas colunas 6–9, centro a 27.5 px do início da coluna 6
const FRENTE_COL_MIN: int = 4
const FRENTE_COL_MAX: int = 10
const FRENTE_COL_FUSTE: int = 6
const FRENTE_CENTRO: float = 27.5
const FRENTE_LINHA_CAPITEL: int = 0
const FRENTE_LINHA_BASE: int = 9
## Pilastras de trás: colunas, linhas do capitel, linha do fuste, linhas da base,
## centro (px a partir da primeira coluna)
const PERFIS: Dictionary = {
	"fundo": {"col": [15, 17], "capitel": [4], "fuste": 6, "base": [8, 9], "centro": 24.0},
	"pequena": {"col": [11, 14], "capitel": [2], "fuste": 5, "base": [8, 9], "centro": 30.0},
	"media": {"col": [0, 3], "capitel": [1, 2], "fuste": 5, "base": [8, 9], "centro": 31.5},
}

var _textura: Texture2D
var _room_center: Vector2
var _room_rect: Rect2
var _has_room: bool = false
## Cada item: {"x": centro em px (local), "pecas": {perfil: [[pos local, região], ...]}}
var _pilastras: Array = []
## Deslocamento atual (px inteiros) de cada pilastra por perfil
var _offsets: Array = []

func _ready() -> void:
	_compute_room()
	_textura = _pegar_textura()
	if camada_frente == null or _textura == null:
		push_warning("PilastrasProfundidade: configure camada_frente em " + name)
		return
	_montar_pilastras()
	queue_redraw()

func _compute_room() -> void:
	if room_zone == null:
		push_warning("PilastrasProfundidade: configure a room_zone em " + name)
		return
	var _shape_node: CollisionShape2D = room_zone.get_node_or_null("Collision") as CollisionShape2D
	if _shape_node and _shape_node.shape is RectangleShape2D:
		var _size: Vector2 = (_shape_node.shape as RectangleShape2D).size * _shape_node.global_scale.abs()
		_room_center = _shape_node.global_position
		_room_rect = Rect2(_room_center - _size / 2.0, _size)
	else:
		_room_center = room_zone.global_position
		_room_rect = Rect2(_room_center, Vector2.ZERO)
	_has_room = true

func _pegar_textura() -> Texture2D:
	if camada_frente == null or camada_frente.tile_set == null:
		return null
	var _ts: TileSet = camada_frente.tile_set
	if _ts.get_source_count() == 0:
		return null
	var _src: TileSetAtlasSource = _ts.get_source(_ts.get_source_id(0)) as TileSetAtlasSource
	return _src.texture if _src else null

## Lê a camada da frente e separa cada pilastra (coluna do fuste + linhas seguidas)
func _montar_pilastras() -> void:
	var _colunas: Dictionary = {}
	for _cell: Vector2i in camada_frente.get_used_cells():
		var _atlas: Vector2i = camada_frente.get_cell_atlas_coords(_cell)
		if _atlas.x < FRENTE_COL_MIN or _atlas.x > FRENTE_COL_MAX:
			continue
		var _x_fuste: int = _cell.x - (_atlas.x - FRENTE_COL_FUSTE)
		if not _colunas.has(_x_fuste):
			_colunas[_x_fuste] = {}
		var _linhas: Dictionary = _colunas[_x_fuste]
		# Guarda a linha do sprite usada nessa linha do mapa (a do fuste tem prioridade)
		if not _linhas.has(_cell.y) or (_atlas.x >= 6 and _atlas.x <= 9):
			_linhas[_cell.y] = _atlas.y
	var _origem: Vector2 = camada_frente.position - position
	for _x_fuste: int in _colunas:
		var _linhas: Dictionary = _colunas[_x_fuste]
		var _ys: Array = _linhas.keys()
		_ys.sort()
		var _inicio: int = 0
		for _i: int in range(1, _ys.size() + 1):
			if _i == _ys.size() or _ys[_i] != _ys[_i - 1] + 1:
				var _trecho: Array = _ys.slice(_inicio, _i)
				_adicionar_pilastra(_x_fuste, _trecho, _linhas, _origem)
				_inicio = _i
	_offsets.resize(_pilastras.size())
	for _i: int in _pilastras.size():
		_offsets[_i] = {"fundo": 0, "pequena": 0, "media": 0}

func _adicionar_pilastra(_x_fuste: int, _trecho: Array, _linhas: Dictionary, _origem: Vector2) -> void:
	var _topo: int = _trecho[0]
	var _altura: int = _trecho.size()
	var _centro_x: float = _origem.x + _x_fuste * TILE + FRENTE_CENTRO
	# Só as pilastras da sala
	if _has_room:
		var _centro_global: Vector2 = global_position + Vector2(_centro_x, _origem.y + (_topo + _altura * 0.5) * TILE)
		if not _room_rect.grow(TILE * 2).has_point(_centro_global):
			return
	var _tem_capitel: bool = _linhas[_trecho[0]] == FRENTE_LINHA_CAPITEL
	var _tem_base: bool = _linhas[_trecho[_trecho.size() - 1]] == FRENTE_LINHA_BASE
	var _pecas: Dictionary = {}
	for _perfil: String in PERFIS:
		var _p: Dictionary = PERFIS[_perfil]
		var _rows: Array = _linhas_do_perfil(_p, _altura, _tem_capitel, _tem_base)
		var _x0: float = roundf(_centro_x - _p["centro"])
		var _lista: Array = []
		for _r: int in _rows.size():
			var _y: float = _origem.y + (_topo + _r) * TILE
			for _col: int in range(_p["col"][0], _p["col"][1] + 1):
				var _pos: Vector2 = Vector2(_x0 + (_col - _p["col"][0]) * TILE, _y)
				var _regiao: Rect2 = Rect2(_col * TILE, _rows[_r] * TILE, TILE, TILE)
				_lista.append([_pos, _regiao])
		_pecas[_perfil] = _lista
	_pilastras.append({"x": _centro_x + global_position.x, "pecas": _pecas})

## Monta a coluna de linhas do sprite para a pilastra de trás com a mesma altura
func _linhas_do_perfil(_p: Dictionary, _altura: int, _tem_capitel: bool, _tem_base: bool) -> Array:
	var _rows: Array = []
	for _i: int in _altura:
		_rows.append(_p["fuste"])
	var _base: Array = _p["base"]
	var _capitel: Array = _p["capitel"]
	if _tem_base:
		var _n: int = mini(_base.size(), _altura)
		for _i: int in _n:
			_rows[_altura - _n + _i] = _base[_base.size() - _n + _i]
	if _tem_capitel:
		var _livre: int = _altura - (mini(_base.size(), _altura) if _tem_base else 0)
		var _n: int = mini(_capitel.size(), _livre)
		for _i: int in _n:
			_rows[_i] = _capitel[_i]
	return _rows

func _get_eye() -> Variant:
	if global.character and is_instance_valid(global.character):
		return global.character.global_position
	var _camera: Camera2D = get_viewport().get_camera_2d()
	if _camera:
		return _camera.get_screen_center_position()
	return null

func _process(_delta: float) -> void:
	if not _has_room or _pilastras.is_empty():
		return
	var _eye = _get_eye()
	if _eye == null:
		return
	if not _room_rect.grow(active_margin).has_point(_eye):
		return
	var _mudou: bool = false
	for _i: int in _pilastras.size():
		var _anchor: float = _pilastras[_i]["x"]
		var _dist: float = _eye.x - _anchor
		var _outward: float = signf(_anchor - _room_center.x)
		if _outward != 0.0 and signf(_dist) == _outward:
			_dist *= outward_ratio
		var _o: Dictionary = _offsets[_i]
		var _novo_fundo: int = _calc(_dist, follow_fundo, max_fundo)
		var _novo_pequena: int = _calc(_dist, follow_pequena, max_pequena)
		var _novo_media: int = _calc(_dist, follow_media, max_media)
		if _novo_fundo != _o["fundo"] or _novo_pequena != _o["pequena"] or _novo_media != _o["media"]:
			_o["fundo"] = _novo_fundo
			_o["pequena"] = _novo_pequena
			_o["media"] = _novo_media
			_mudou = true
	if _mudou:
		queue_redraw()

func _calc(_dist: float, _follow: float, _max: float) -> int:
	return int(roundf(_soft_limit(_ease_in(_dist * _follow, _max * near_softness), _max)))

func _draw() -> void:
	if _textura == null:
		return
	# Do mais fundo para o mais perto
	var _ordem: Array = []
	if usar_fundo:
		_ordem.append("fundo")
	if usar_pequena:
		_ordem.append("pequena")
	if usar_media:
		_ordem.append("media")
	for _perfil: String in _ordem:
		for _i: int in _pilastras.size():
			var _pil: Dictionary = _pilastras[_i]
			var _dx: float = float(_offsets[_i][_perfil])
			for _peca: Array in _pil["pecas"][_perfil]:
				var _pos: Vector2 = _peca[0]
				draw_texture_rect_region(_textura, Rect2(_pos.x + _dx, _pos.y, TILE, TILE), _peca[1])

## Limite suave: quase linear no começo, desacelera perto do limite (tanh)
func _soft_limit(value: float, limit: float) -> float:
	if limit <= 0.0:
		return 0.0
	return limit * tanh(value / limit)

## Começo suave: perto de zero cresce devagar; longe, quase linear
func _ease_in(value: float, softness: float) -> float:
	if softness <= 0.0:
		return value
	var _abs: float = absf(value)
	return value * _abs / (_abs + softness)
