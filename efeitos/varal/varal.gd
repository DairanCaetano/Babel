@tool
extends Node2D
class_name Varal

## Varal pixel perfect que balança com vento leve, com bandeirinhas presas.
## Sem texturas definidas, gera bandeirinhas triangulares de teste.

const SHADER_BANDEIRA := preload("res://efeitos/varal/bandeira.gdshader")

@export_group("Fio")
@export var ponto_final: Vector2 = Vector2(120, 0)
@export var flacidez: float = 14.0
@export var cor_fio: Color = Color("2b2b3a")

@export_group("Vento")
@export_range(0.0, 3.0) var vento_forca: float = 1.0
@export_range(0.0, 5.0) var vento_velocidade: float = 1.2

@export_group("Bandeiras")
@export var texturas: Array[Texture2D] = []:
	set(v):
		texturas = v
		if is_inside_tree():
			_criar_bandeiras()
@export_range(0, 40) var quantidade: int = 7:
	set(v):
		quantidade = v
		if is_inside_tree():
			_criar_bandeiras()
@export_range(0.0, 8.0) var amplitude_bandeira: float = 1.5
@export var cores_teste: Array[Color] = [Color("e04b4b"), Color("f2c14e"), Color("4bb3e0"), Color("7bd389")]

var _tempo := 0.0
var _bandeiras: Array[Sprite2D] = []


func _ready() -> void:
	_criar_bandeiras()


func _process(delta: float) -> void:
	_tempo += delta
	_atualizar_bandeiras()
	queue_redraw()


## Posição de um ponto do fio, com t de 0.0 (início) a 1.0 (fim).
func _ponto(t: float) -> Vector2:
	var base := ponto_final * t
	var barriga := 4.0 * t * (1.0 - t)
	var respiro := sin(_tempo * vento_velocidade) * 0.12 * vento_forca
	var balanco := sin(_tempo * vento_velocidade * 0.7 + 1.3) * 1.5 * vento_forca
	return base + Vector2(balanco * barriga, flacidez * barriga * (1.0 + respiro))


## Desenha o fio pixel a pixel, sempre em coordenadas inteiras.
func _draw() -> void:
	var passos := int(ponto_final.length() + flacidez * 2.0) * 3 + 2
	var anterior := Vector2(INF, INF)
	for s in passos + 1:
		var p := _ponto(float(s) / passos).round()
		if p != anterior:
			draw_rect(Rect2(p, Vector2.ONE), cor_fio)
			anterior = p


func _criar_bandeiras() -> void:
	for b in _bandeiras:
		if is_instance_valid(b):
			b.queue_free()
	_bandeiras.clear()

	for i in quantidade:
		var s := Sprite2D.new()
		if not texturas.is_empty():
			s.texture = texturas[i % texturas.size()]
		else:
			var cor := Color.WHITE if cores_teste.is_empty() else cores_teste[i % cores_teste.size()]
			s.texture = _textura_teste(cor)
		s.centered = false
		s.offset = Vector2(-floor(s.texture.get_width() / 2.0), 0)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

		var m := ShaderMaterial.new()
		m.shader = SHADER_BANDEIRA
		m.set_shader_parameter("modo_ancora", 0)
		m.set_shader_parameter("amplitude", amplitude_bandeira)
		m.set_shader_parameter("velocidade", 2.0 + randf_range(-0.4, 0.4))
		m.set_shader_parameter("fase", i * 1.7)
		s.material = m

		add_child(s)
		_bandeiras.append(s)
	_atualizar_bandeiras()


func _atualizar_bandeiras() -> void:
	var n := _bandeiras.size()
	var inclinacao := roundf(sin(_tempo * vento_velocidade * 0.7 + 1.3) * vento_forca)
	for i in n:
		var t := float(i + 1) / float(n + 1)
		var b := _bandeiras[i]
		b.position = _ponto(t).round()
		(b.material as ShaderMaterial).set_shader_parameter("vento", inclinacao)


## Bandeirinha triangular (7x9 px) apontando para baixo, só para teste.
func _textura_teste(cor: Color) -> Texture2D:
	var w := 7
	var h := 9
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var centro := int(floor(w / 2.0))
	for y in h:
		var meia := int(ceil(centro * (1.0 - float(y) / h)))
		for x in w:
			if absi(x - centro) <= meia:
				img.set_pixel(x, y, cor)
	return ImageTexture.create_from_image(img)
