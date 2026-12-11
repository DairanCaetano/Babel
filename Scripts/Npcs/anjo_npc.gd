extends Node2D
class_name AnjoNpc

## Anjo NPC — só visual, sem física e sem interação com a Tola.
## Sequência: Stasis (loop) → Wake → Idle (loop) → Gone → some (queue_free).
##
## Uso:
##   - iniciar_sozinho ligado: a sequência começa assim que a fase carrega.
##   - iniciar_sozinho desligado: fica em Stasis até alguém chamar acordar()
##     (ex.: um diálogo, uma cutscene ou uma área de gatilho).
##   - Para ele ir embora antes do tempo, chame sumir().

signal acordou        ## terminou a Wake (está em Idle)
signal sumiu          ## terminou a Gone (vai ser removido)

@export var iniciar_sozinho: bool = true
## Tempo em Stasis antes de acordar (só se iniciar_sozinho)
@export var tempo_stasis: float = 1.0
## Tempo em Idle antes de sumir. 0 = fica em Idle até chamarem sumir()
@export var tempo_idle: float = 3.0
## Fica invisível durante a Stasis e só aparece quando acorda (Wake)
@export var comecar_invisivel: bool = false

@onready var _texture: AnimatedSprite2D = $Texture

var _estado: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_texture.animation_finished.connect(_on_animation_finished)
	if comecar_invisivel:
		visible = false
	_tocar("Stasis")
	if iniciar_sozinho:
		get_tree().create_timer(tempo_stasis, false).timeout.connect(acordar)


## Começa a acordar (Stasis → Wake → Idle)
func acordar() -> void:
	if _estado != "Stasis":
		return
	visible = true
	_tocar("Wake")


## Vai embora (Gone → some). Funciona em qualquer momento depois de acordar.
func sumir() -> void:
	if _estado == "Gone" or _estado == "":
		return
	_tocar("Gone")


# Sempre olhando para a Tola: os sprites olham para a esquerda,
# então liga o flip_h quando ela está à direita
func _process(_delta: float) -> void:
	var tola := global.character as Node2D
	if is_instance_valid(tola):
		_texture.flip_h = tola.global_position.x > global_position.x


func _tocar(anim: String) -> void:
	_estado = anim
	_texture.play(anim)


func _on_animation_finished() -> void:
	match _estado:
		"Wake":
			_tocar("Idle")
			acordou.emit()
			if tempo_idle > 0.0:
				get_tree().create_timer(tempo_idle, false).timeout.connect(sumir)
		"Gone":
			sumiu.emit()
			queue_free()
