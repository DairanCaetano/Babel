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

# ===== CONTAGEM DOS ANJOS (final verdadeiro) =====
## Quantos anjos existem no jogo (por enquanto 1 por área = 8).
## 0 = desliga o diálogo do ÚLTIMO anjo e o todos_os_anjos().
const TOTAL_ANJOS: int = 8
## Lista (no save) com o cristal_id de cada anjo libertado
const SAVE_ANJOS: String = "anjos_encontrados"
const _DIALOG_SCENE: PackedScene = preload("res://Scenes/Inventory/dialog_system.tscn")


## Quantos anjos o jogador já libertou (use em qualquer lugar: CristalAnjo.anjos_encontrados())
static func anjos_encontrados() -> int:
	var lista = serialization.game_data.get(SAVE_ANJOS, [])
	return lista.size() if lista is Array else 0


## Todos os anjos libertados? (para o final verdadeiro)
static func todos_os_anjos() -> bool:
	return TOTAL_ANJOS > 0 and anjos_encontrados() >= TOTAL_ANJOS

const _STAT_BOOST_POPUP: PackedScene = preload("res://Scenes/Inventory/stats_display.tscn")
const _HIT_FX: String = "res://Scenes/FX/hit_effect.tscn"
## Som do aro (o mesmo da tela de aviso dos fragmentos), tocado NA QUEBRA
const _SOM_ARO: String = "res://Sound/SFX/CollectablesSound/Collectable_Stats_Up_Fantasy UI  - Crystal (8).ogg"
## Brilho branco SECO: liga/desliga, sem suavização (mantém o alfa do véu)
const _CODIGO_BRANCO: String = "shader_type canvas_item;\nuniform bool branco = false;\nvoid fragment() {\n\tif (branco) {\n\t\tCOLOR.rgb = vec3(1.0);\n\t}\n}\n"
## Um golpe da espada pode "entrar" mais de uma vez na área (a colisão liga e
## desliga entre quadros): golpes mais próximos que isso contam como um só
const _INTERVALO_GOLPE: float = 0.25

@export var cristal_id: String = ""
## Quantos golpes até quebrar. Cada golpe antes da quebra mostra uma
## rachadura (n1, n2, n3); com 4 golpes: 3 rachaduras e quebra no 4º
@export var golpes_para_quebrar: int = 4
## Se for um arcanjo, o nome (ex.: "michael") marca a flag "arcanjo_<nome>"
## no save — a mesma que os diálogos da Samyaza usam. Vazio = não marca.
@export var arcanjo_nome: String = ""
## (Antigo) cor dos cacos — não é mais usado; as cores ficam no CristalEstilhacos
@export var cor_cacos: Color = Color8(170, 120, 230)

@export_group("Golpe")
## Tremida da tela a cada golpe (força, duração)
@export var tremor_golpe: Vector2 = Vector2(3.0, 0.25)
## Tremida da tela na quebra (força, duração)
@export var tremor_quebra: Vector2 = Vector2(5.0, 0.45)
## Quanto tempo fica branco a cada golpe (s) — liga e desliga seco
@export var brilho_duracao: float = 0.08
## Último quadro antes de sumir: encolhe esses pixels e fica branco
@export var encolher_px: float = 2.0
@export var tempo_ultimo_quadro: float = 0.06

## O objeto pede o som de impacto do Tola um pouco mais baixo (lido pela espada)
var player_hit_sound_offset_db: float = 0.0

@onready var _tras: AnimatedSprite2D = $CristalTras
@onready var _frente: AnimatedSprite2D = $CristalFrente
@onready var _anjo: AnjoNpc = $Anjo
@onready var _hitbox: Area2D = $Hitbox
@onready var _rachadura: AnimatedSprite2D = get_node_or_null("Rachadura")

var _golpes: int = 0
var _quebrado: bool = false
var _ultimo_golpe_ms: int = -100000
var _brilho: ShaderMaterial
var _brilho_gen: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if cristal_id != "" and cristal_id in serialization.game_data.get("collected_items", []):
		queue_free()   # já foi quebrado num save anterior
		return
	if cristal_id == "":
		push_warning("⚠️ CristalAnjo sem cristal_id: " + name)
	_tras.play("Loop")
	_frente.play("Loop")
	if _rachadura:
		_rachadura.visible = false
	# Um material de brilho branco para as camadas do cristal
	var shader := Shader.new()
	shader.code = _CODIGO_BRANCO
	_brilho = ShaderMaterial.new()
	_brilho.shader = shader
	for camada in [_tras, _frente, _rachadura]:
		if camada:
			camada.material = _brilho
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
	var agora := Time.get_ticks_msec()
	if agora - _ultimo_golpe_ms < int(_INTERVALO_GOLPE * 1000.0):
		return
	_ultimo_golpe_ms = agora
	_golpes += 1
	_tremer(tremor_golpe)
	ControllerVibration.vibrate_heavy()
	if _golpes >= golpes_para_quebrar:
		call_deferred("_quebrar")   # estamos dentro de um sinal de física
		return
	_mostrar_rachadura()
	_piscar_branco()


func _tremer(forca: Vector2) -> void:
	var camera = get_tree().get_first_node_in_group("camera")
	if camera and camera.has_method("shake_camera"):
		camera.shake_camera(forca.x, forca.y)


## Fica todo branco por brilho_duracao e volta, seco
func _piscar_branco() -> void:
	_brilho_gen += 1
	var gen := _brilho_gen
	_brilho.set_shader_parameter("branco", true)
	await get_tree().create_timer(brilho_duracao, false).timeout
	if gen == _brilho_gen and not _quebrado:
		_brilho.set_shader_parameter("branco", false)


## Rachadura do golpe atual (n1, n2, n3...). Se houver mais golpes que
## rachaduras, fica na última.
func _mostrar_rachadura() -> void:
	if _rachadura == null or _rachadura.sprite_frames == null:
		return
	var nivel: int = _golpes
	while nivel > 0 and not _rachadura.sprite_frames.has_animation("n%d" % nivel):
		nivel -= 1
	if nivel == 0:
		return
	_rachadura.animation = "n%d" % nivel
	_rachadura.visible = true


# A rachadura gira junto com o cristal: mesmo quadro da camada da frente
func _process(_delta: float) -> void:
	if _rachadura and _rachadura.visible:
		_rachadura.frame = _frente.frame


func _quebrar() -> void:
	if _quebrado:
		return
	_quebrado = true
	_hitbox.set_deferred("monitoring", false)
	_hitbox.set_deferred("monitorable", false)

	# Último quadro: encolhe 2 px e fica todo branco, depois some
	_brilho_gen += 1
	_brilho.set_shader_parameter("branco", true)
	# Aro colorido + som saem JUNTO com a quebra (no quadro branco)
	RainbowPulse.spawn(global_position, get_tree().current_scene, null)
	_tocar_som_aro()
	_travar_tola(true)
	var encolhe := Vector2((40.0 - encolher_px) / 40.0, (54.0 - encolher_px) / 54.0)
	for camada in [_tras, _frente, _rachadura]:
		if camada:
			camada.scale = encolhe
	await get_tree().create_timer(tempo_ultimo_quadro, false).timeout

	_tras.visible = false
	_frente.visible = false
	if _rachadura:
		_rachadura.visible = false
	global.spawn_effect(_HIT_FX, Vector2.ZERO, global_position, false)
	_soltar_cacos()

	_tremer(tremor_quebra)
	ControllerVibration.vibrate_heavy()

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
	# Conta o anjo (uma vez por cristal)
	var lista = serialization.game_data.get(SAVE_ANJOS, [])
	if not lista is Array:
		lista = []
	var id_anjo: String = cristal_id if cristal_id != "" else str(get_path())
	if not id_anjo in lista:
		lista.append(id_anjo)
	serialization.game_data[SAVE_ANJOS] = lista
	serialization.save_data()


# Cacos de cristal (partículas de 1 px, caem e somem)
func _soltar_cacos() -> void:
	var e := CristalEstilhacos.new()
	var destino: Node = get_parent() if get_parent() else self
	destino.add_child(e)
	e.global_position = global_position.round()


## (Antigo) cacos de 1 px com partículas — trocado pelos CristalEstilhacos
func _soltar_cacos_antigo() -> void:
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


## Modo cinemático: sem controle, mas a Tola continua animando e o jogo roda.
## Liga na quebra; a tela de "Anjo encontrado" desliga quando fecha.
func _travar_tola(travar: bool) -> void:
	var tola = global.character
	if not is_instance_valid(tola):
		return
	tola._is_in_cinematic = travar
	if travar:
		tola.velocity.x = 0.0


func _on_anjo_acordou() -> void:
	if global.debug_silent_pickup:
		_travar_tola(false)
		return
	var game_main = get_tree().get_first_node_in_group("game_main")
	var hud = game_main.get_node_or_null("HUD") if game_main else null
	if hud == null:
		push_warning("⚠️ CristalAnjo: HUD não encontrado, sem a tela de 'Anjo encontrado'")
		_travar_tola(false)
		return
	var popup = _STAT_BOOST_POPUP.instantiate()
	hud.add_child(popup)
	popup.display_finished.connect(_depois_do_aviso)
	popup.show_text(tr("ANGEL_FOUND"), false, false)   # sem congelar a Tola e sem repetir o som


## Depois da tela "Anjo encontrado": diálogo do PRIMEIRO anjo e do ÚLTIMO
func _depois_do_aviso() -> void:
	var total_agora: int = anjos_encontrados()
	var linhas: Array = []
	if TOTAL_ANJOS > 0 and total_agora >= TOTAL_ANJOS:
		linhas = [
			{"character": "tola", "text": tr("DIALOG_ANJO_ULTIMO_0_TOLA")},
			{"character": "azazel", "text": tr("DIALOG_ANJO_ULTIMO_1_AZAZEL")},
		]
	elif total_agora == 1:
		linhas = [
			{"character": "tola", "text": tr("DIALOG_ANJO_PRIMEIRO_0_TOLA")},
			{"character": "azazel", "text": tr("DIALOG_ANJO_PRIMEIRO_1_AZAZEL")},
		]
	if linhas.is_empty():
		return
	var hud = get_tree().get_first_node_in_group("hud")
	if hud == null:
		return
	_travar_tola(true)
	var dialogo = _DIALOG_SCENE.instantiate()
	dialogo.dialog_data = {"dialog_type": "anjo", "lines": linhas}
	hud.add_child(dialogo)
	await dialogo.is_finished
	_travar_tola(false)


func _tocar_som_aro() -> void:
	var stream := load(_SOM_ARO) as AudioStream
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	get_tree().current_scene.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
