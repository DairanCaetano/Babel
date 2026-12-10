extends Node2D
class_name CristalAnjo

## Cristal com o Anjo dentro. A Tola ataca (espada ou sub-arma), o cristal
## quebra, o Anjo roda Wake e aparece a tela de "Anjo encontrado" (a mesma
## do Fragmento de Força/Vida/Vigor). Depois o Anjo segue sozinho: Idle → Gone.
##
## Ordem dos nós (de trás pra frente): CristalTras → Anjo → CristalFrente.
## ⚠️ Cada cristal colocado numa fase precisa de um cristal_id ÚNICO, senão
##    ele reaparece (ou some) errado ao recarregar.

signal quebrou

const _STAT_BOOST_POPUP: PackedScene = preload("res://Scenes/Inventory/stats_display.tscn")
const _HIT_FX: String = "res://Scenes/FX/hit_effect.tscn"

@export var cristal_id: String = ""
## Quantos golpes até quebrar
@export var golpes_para_quebrar: int = 1
## Se for um arcanjo, o nome (ex.: "michael") marca a flag "arcanjo_<nome>"
## no save — a mesma que os diálogos da Samyaza usam. Vazio = não marca.
@export var arcanjo_nome: String = ""
## Cor dos cacos do cristal
@export var cor_cacos: Color = Color8(170, 120, 230)

## O objeto pede o som de impacto do Tola um pouco mais baixo (lido pela espada)
var player_hit_sound_offset_db: float = 0.0

@onready var _tras: AnimatedSprite2D = $CristalTras
@onready var _frente: AnimatedSprite2D = $CristalFrente
@onready var _anjo: AnjoNpc = $Anjo
@onready var _hitbox: Area2D = $Hitbox

var _golpes: int = 0
var _quebrado: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if cristal_id != "" and cristal_id in serialization.game_data.get("collected_items", []):
		queue_free()   # já foi quebrado num save anterior
		return
	if cristal_id == "":
		push_warning("⚠️ CristalAnjo sem cristal_id: " + name)
	_tras.play("Loop")
	_frente.play("Loop")
	_hitbox.area_entered.connect(_on_hitbox_area_entered)
	_anjo.acordou.connect(_on_anjo_acordou)


# Espada da Tola
func _on_hitbox_area_entered(area: Area2D) -> void:
	if area is CharacterAttackArea:
		_levar_golpe()


# Lança, machado, adaga (mesmo padrão dos quebráveis)
func receber_golpe_subarma(_dano: int, _origem: Vector2, _fonte: Node = null) -> void:
	_levar_golpe()


func _levar_golpe() -> void:
	if _quebrado:
		return
	_golpes += 1
	if _golpes >= golpes_para_quebrar:
		call_deferred("_quebrar")   # estamos dentro de um sinal de física


func _quebrar() -> void:
	if _quebrado:
		return
	_quebrado = true
	_hitbox.set_deferred("monitoring", false)
	_hitbox.set_deferred("monitorable", false)
	_tras.visible = false
	_frente.visible = false
	global.spawn_effect(_HIT_FX, Vector2.ZERO, global_position, false)
	_soltar_cacos()

	var camera = get_tree().get_first_node_in_group("camera")
	if camera and camera.has_method("shake_camera"):
		camera.shake_camera(2, 0.3)
	ControllerVibration.vibrate_light()

	_salvar()
	quebrou.emit()
	_anjo.acordar()


func _salvar() -> void:
	if cristal_id != "":
		if not serialization.game_data.has("collected_items"):
			serialization.game_data["collected_items"] = []
		if not cristal_id in serialization.game_data["collected_items"]:
			serialization.game_data["collected_items"].append(cristal_id)
	if arcanjo_nome != "":
		serialization.game_data["arcanjo_" + arcanjo_nome] = true
	serialization.save_data()


# Cacos de cristal (partículas de 1 px, caem e somem)
func _soltar_cacos() -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = 18
	p.lifetime = 0.8
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(12, 20)
	p.direction = Vector2.UP
	p.spread = 70.0
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 110.0
	p.gravity = Vector2(0, 300)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.color = cor_cacos
	var fade := Gradient.new()
	fade.set_color(0, cor_cacos)
	fade.set_color(1, Color(cor_cacos, 0.0))
	p.color_ramp = fade
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2, false).timeout.connect(p.queue_free)


func _on_anjo_acordou() -> void:
	if global.debug_silent_pickup:
		return
	var game_main = get_tree().get_first_node_in_group("game_main")
	var hud = game_main.get_node_or_null("HUD") if game_main else null
	if hud == null:
		push_warning("⚠️ CristalAnjo: HUD não encontrado, sem a tela de 'Anjo encontrado'")
		return
	var popup = _STAT_BOOST_POPUP.instantiate()
	hud.add_child(popup)
	popup.show_text(tr("ANGEL_FOUND"))
