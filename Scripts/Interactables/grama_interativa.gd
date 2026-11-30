extends Area2D
class_name GramaInterativa

## Tufo de grama interativo (16x16, 5 quadros).
## Quadro 0 = parada. Tola entra: interação (0 → 1 → 2) e depois "em cima" (3 ↔ 4)
## enquanto estiver sobre ela. Tola sai: interação de volta e depois a grama fica parada.
## Só percebe a Tola: não bloqueia nada.

enum Estado { PARADA, ENTRANDO, EM_CIMA, SAINDO }

@export_category("Animação")
## Quadros da interação (ao entrar e ao sair)
@export var quadros_interacao: Array[int] = [0, 1, 2]
## Quadros do loop enquanto a Tola está em cima
@export var quadros_em_cima: Array[int] = [3, 4]
## Na saída, toca a interação ao contrário (2 → 1 → 0): a grama "volta de pé"
@export var saida_invertida: bool = true
## Velocidade da interação (quadros por segundo)
@export var fps_interacao: float = 14.0
## Velocidade do loop em cima (quadros por segundo)
@export var fps_em_cima: float = 6.0

@export_category("Direção")
## Espelha a grama conforme o lado em que a Tola entrou
@export var espelhar_pela_direcao: bool = false

@onready var _sprite: Sprite2D = $Sprite

var _estado: Estado = Estado.PARADA
var _tempo: float = 0.0
var _corpos: int = 0


func _ready() -> void:
	body_entered.connect(_ao_entrar)
	body_exited.connect(_ao_sair)
	_sprite.frame = 0
	set_process(false)


func _process(delta: float) -> void:
	_tempo += delta
	match _estado:
		Estado.ENTRANDO:
			var i := int(_tempo * fps_interacao)
			if i >= quadros_interacao.size():
				_mudar(Estado.EM_CIMA)
			else:
				_sprite.frame = quadros_interacao[i]
		Estado.EM_CIMA:
			if quadros_em_cima.is_empty():
				return
			var j := int(_tempo * fps_em_cima) % quadros_em_cima.size()
			_sprite.frame = quadros_em_cima[j]
		Estado.SAINDO:
			var k := int(_tempo * fps_interacao)
			if k >= quadros_interacao.size():
				_mudar(Estado.PARADA)
			else:
				var idx := quadros_interacao.size() - 1 - k if saida_invertida else k
				_sprite.frame = quadros_interacao[idx]


func _ao_entrar(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_corpos += 1
	if _corpos > 1:
		return
	if espelhar_pela_direcao and "velocity" in body:
		var vx: float = body.velocity.x
		if absf(vx) > 1.0:
			_sprite.flip_h = vx < 0.0
	_mudar(Estado.ENTRANDO)


func _ao_sair(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_corpos = maxi(_corpos - 1, 0)
	if _corpos == 0:
		_mudar(Estado.SAINDO)


func _mudar(novo: Estado) -> void:
	_estado = novo
	_tempo = 0.0
	if novo == Estado.PARADA:
		_sprite.frame = 0
		set_process(false)  # parada não gasta processamento
	else:
		set_process(true)
