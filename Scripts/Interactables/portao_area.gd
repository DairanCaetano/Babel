extends Node2D
class_name PortaoArea

## Portão grande de mudança de área (usa o sprite do portão de bronze de Tebes).
## Abre com ↑ quando a Tola está perto, mostrando o ícone de "aperte ↑"
## igual ao da porta de madeira.
## "abre_para" escolhe o lado da animação de abrir (via flip_h do sprite).

@export_category("Objects")
@export var texture: AnimatedSprite2D
@export var door_collision: StaticBody2D
@export var interaction_area: Area2D
@export var interaction_prompt: AnimatedSprite2D

@export_category("Direção")
## Lado para onde o portão abre. Se ficar invertido, troque aqui.
@export_enum("Direita", "Esquerda") var abre_para: int = 0:
	set(v):
		abre_para = v
		_aplicar_direcao()

@export_category("Prompt")
@export var mostrar_prompt: bool = true
## Distância lateral do ícone em relação ao centro do portão (px)
@export var prompt_distancia_x: float = 20.0

@export_category("Audio")
@export var open_gate_audio: AudioStreamPlayer2D
@export var hidden_area_audio: AudioStreamPlayer2D

var player_in_range: bool = false
var is_open: bool = false
var _player: Node2D = null


func _ready() -> void:
	_aplicar_direcao()
	if Engine.is_editor_hint():
		return
	interaction_area.body_entered.connect(_on_interaction_area_body_entered)
	interaction_area.body_exited.connect(_on_interaction_area_body_exited)
	texture.play("Closed")
	if interaction_prompt:
		interaction_prompt.visible = false


func _aplicar_direcao() -> void:
	if texture:
		texture.flip_h = abre_para == 1


func _process(_delta: float) -> void:
	if player_in_range and not is_open:
		_posicionar_prompt()
		if Input.is_action_just_pressed("move_up") and not _tola_nadando():
			open_gate()


func _on_interaction_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		_player = body
		if not is_open and mostrar_prompt and interaction_prompt:
			_posicionar_prompt()
			interaction_prompt.visible = true
			interaction_prompt.play("Idle")


func _on_interaction_area_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		_player = null
		if interaction_prompt:
			interaction_prompt.visible = false


## Ícone do lado em que a Tola está (como na porta de madeira)
func _posicionar_prompt() -> void:
	if not interaction_prompt or not _player:
		return
	var tola_a_esquerda: bool = _player.global_position.x < global_position.x
	interaction_prompt.position.x = -prompt_distancia_x if tola_a_esquerda else prompt_distancia_x


func open_gate() -> void:
	if is_open:
		return
	is_open = true
	if interaction_prompt:
		interaction_prompt.visible = false
	_aplicar_direcao()
	texture.play("Open")
	if open_gate_audio:
		open_gate_audio.play()
	if hidden_area_audio:
		hidden_area_audio.play()
	door_collision.set_collision_layer_value(5, false)
	door_collision.set_collision_mask_value(1, false)


## 🌊 Na água a Tola só anda, pula e pausa.
func _tola_nadando() -> bool:
	var p = get_tree().get_first_node_in_group("player")
	return p != null and p.get("_is_swimming") == true
