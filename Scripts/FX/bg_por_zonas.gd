extends Sprite2D
class_name BGPorZonas

## Fundo que só aparece em algumas salas (CameraZones) e fica preso à câmera,
## com parallax: quando a câmera sobe/desce, a imagem anda só uma fração
## disso na tela (parece distante). Entra e sai com um fade curto quando a
## câmera passa de uma sala permitida para outra.

## Salas (CameraZones) onde o fundo aparece
@export var zonas: Array[NodePath] = []
## Parallax vertical: quanto a imagem se move NA TELA quando a câmera se move
## (0 = presa na tela, 1 = presa no mundo). Ex.: 0.15
@export_range(0.0, 1.0, 0.01) var parallax_y: float = 0.15
## Parallax horizontal (0 = presa na tela na horizontal)
@export_range(0.0, 1.0, 0.01) var parallax_x: float = 0.0
## Altura do mundo em que a imagem fica na posição base (0 = centro da 1ª sala)
@export var referencia_y: float = 0.0
## Posição do centro da imagem em relação ao centro da tela, na referência
@export var deslocamento: Vector2 = Vector2(0, 128)
## Tempo do fade ao entrar/sair das salas permitidas (s)
@export var tempo_fade: float = 0.4
## Camada do fundo geral a esconder nesta fase (ex.: Egito_BG/Cidade_Distante)
@export var esconder_camada: NodePath

var _salas: Array[Rect2] = []
var _referencia: Vector2 = Vector2.ZERO


func _ready() -> void:
	centered = true
	for caminho in zonas:
		var zona := _achar(caminho)
		if zona == null:
			push_warning("BGPorZonas: sala não encontrada: " + str(caminho))
			continue
		var forma := zona.get_node_or_null("Collision") as CollisionShape2D
		if forma and forma.shape is RectangleShape2D:
			var tam: Vector2 = (forma.shape as RectangleShape2D).size * forma.global_scale.abs()
			_salas.append(Rect2(forma.global_position - tam / 2.0, tam))
	if _salas.size() > 0:
		_referencia = _salas[0].get_center()
	if referencia_y != 0.0:
		_referencia.y = referencia_y
	if not esconder_camada.is_empty():
		var camada := _achar(esconder_camada) as CanvasItem
		if camada:
			camada.visible = false
	modulate.a = 0.0


## Aceita caminhos relativos a este nó OU à raiz da fase
## (ex.: "CameraZones/SuperiorZone17" ou "../CameraZones/SuperiorZone17")
func _achar(caminho: NodePath) -> Node:
	var n := get_node_or_null(caminho)
	if n == null and owner:
		n = owner.get_node_or_null(caminho)
	if n == null and get_parent():
		n = get_parent().get_node_or_null(caminho)
	return n


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var centro: Vector2 = camera.get_screen_center_position()
	var dentro := false
	for sala in _salas:
		if sala.has_point(centro):
			dentro = true
			break
	var alvo: float = 1.0 if dentro else 0.0
	var passo: float = delta / tempo_fade if tempo_fade > 0.0 else 1.0
	modulate.a = move_toward(modulate.a, alvo, passo)
	visible = modulate.a > 0.0
	if not visible:
		return
	var rel: Vector2 = centro - _referencia
	# Pixels inteiros: a pixel art não treme
	global_position = (centro + deslocamento - Vector2(rel.x * parallax_x, rel.y * parallax_y)).round()
