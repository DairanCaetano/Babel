extends Node2D
class_name SamyazaSantuario
## Samyaza fixo no Santuário. Com a Tola na área dele aparece o ícone de
## interação; apertando CIMA (como no save point) abre o menu Falar / Comprar.
##   Falar   → diálogo progressivo (SamyazaDialogos)
##   Comprar → loja paga em fragmentos (SamyazaLoja)

const _DIALOG_SCENE := preload("res://Scenes/Inventory/dialog_system.tscn")

@export var animated_sprite: AnimatedSprite2D
@export var interact_area: Area2D
## Ícone que aparece sobre o Samyaza com a Tola na área
@export var icon_sprite: Sprite2D
## Textura do ícone (Interact_GUI_ICON_v01). Vazio = mantém a do icon_sprite
@export var icon_texture: Texture2D
## Quadros na horizontal do ícone (se o sprite for uma tira de animação)
@export var icon_hframes: int = 1
## O sprite do Samyaza olha para a ESQUERDA quando flip_h = false
@export var sprite_olha_esquerda: bool = true

@export_category("Loja")
## Itens à venda. Campos: id, nome, descricao, preco, cena (e opcionais nome_key, desc_key)
@export var itens_loja: Array[Dictionary] = [
	{"id": "pena_azazel", "nome": "Pena de Azazel", "descricao": "Mais uma cura para recarregar ao descansar.", "preco": 200, "cena": "res://Scenes/Collectables/collectable_potion.tscn"},
	{"id": "fragmento_vida", "nome": "Fragmento de Vida", "descricao": "Aumenta permanentemente a vida máxima.", "preco": 300, "cena": "res://Scenes/Collectables/collectable_life.tscn"},
	{"id": "fragmento_vigor", "nome": "Fragmento de Vigor", "descricao": "Aumenta permanentemente o vigor máximo.", "preco": 300, "cena": "res://Scenes/Collectables/collectable_stamina_max.tscn"},
]

var _jogador: BaseCharacter = null
var _ocupado: bool = false
var _menu: SamyazaMenu = null
var _tween_icone: Tween = null
var _icone_base_y: float = 0.0

func _ready() -> void:
	if animated_sprite and animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("Idle"):
		animated_sprite.play("Idle")
	if icon_sprite:
		if icon_texture:
			icon_sprite.texture = icon_texture
		icon_sprite.hframes = maxi(icon_hframes, 1)
		icon_sprite.visible = false
		_icone_base_y = icon_sprite.position.y
	if interact_area:
		interact_area.body_entered.connect(_on_body_entered)
		interact_area.body_exited.connect(_on_body_exited)
	else:
		push_error("⚠️ [SamyazaSantuario] interact_area não configurada!")

# ========== ÁREA ==========
func _on_body_entered(body: Node2D) -> void:
	if not body is BaseCharacter:
		return
	_jogador = body
	_olhar_para(body)
	_mostrar_icone(true)

func _on_body_exited(body: Node2D) -> void:
	if body != _jogador:
		return
	_jogador = null
	_mostrar_icone(false)

func _mostrar_icone(ligar: bool) -> void:
	if not icon_sprite:
		return
	icon_sprite.visible = ligar and not _ocupado
	if _tween_icone:
		_tween_icone.kill()
		_tween_icone = null
	icon_sprite.position.y = _icone_base_y
	if icon_sprite.visible:
		# Flutua 2 px para cima e para baixo
		_tween_icone = create_tween().set_loops()
		_tween_icone.tween_property(icon_sprite, "position:y", _icone_base_y - 2.0, 0.4).set_trans(Tween.TRANS_SINE)
		_tween_icone.tween_property(icon_sprite, "position:y", _icone_base_y, 0.4).set_trans(Tween.TRANS_SINE)
		if icon_hframes > 1:
			_tween_icone.parallel().tween_property(icon_sprite, "frame", icon_hframes - 1, 0.8).from(0)

func _olhar_para(alvo: Node2D) -> void:
	if not animated_sprite:
		return
	var alvo_esquerda := alvo.global_position.x < global_position.x
	animated_sprite.flip_h = alvo_esquerda != sprite_olha_esquerda

# ========== INTERAÇÃO ==========
func _input(event: InputEvent) -> void:
	if _ocupado or _jogador == null or not is_instance_valid(_jogador):
		return
	if not event.is_action_pressed("move_up"):
		return
	if not _jogador.is_on_floor() or _jogador._is_in_cinematic:
		return
	if "_is_swimming" in _jogador and _jogador._is_swimming:
		return
	get_viewport().set_input_as_handled()
	_abrir_menu()

func _abrir_menu() -> void:
	_ocupado = true
	_mostrar_icone(false)
	_jogador._is_in_cinematic = true
	_jogador.velocity = Vector2.ZERO
	_menu = SamyazaMenu.new()
	_menu.itens = itens_loja
	_menu.falar_escolhido.connect(_on_falar)
	_menu.item_comprado.connect(_on_item_comprado)
	_menu.fechado.connect(_on_menu_fechado)
	get_tree().root.add_child(_menu)

func _on_menu_fechado() -> void:
	_menu = null
	_terminar()

func _terminar() -> void:
	_ocupado = false
	if is_instance_valid(_jogador):
		_jogador._is_in_cinematic = false
		_mostrar_icone(true)

# ========== FALAR ==========
func _on_falar() -> void:
	if _menu:
		_menu.visible = false
	var hud = get_tree().get_first_node_in_group("hud")
	if not hud:
		push_error("⚠️ [SamyazaSantuario] HUD não encontrado!")
		_voltar_ao_menu()
		return
	var dialogo = _DIALOG_SCENE.instantiate()
	dialogo.dialog_data = SamyazaDialogos.proximo_dialogo()
	hud.add_child(dialogo)
	await dialogo.is_finished
	_voltar_ao_menu()

func _voltar_ao_menu() -> void:
	if is_instance_valid(_menu):
		_menu.visible = true
		_menu.mostrar_menu()

# ========== COMPRAR ==========
func _on_item_comprado(item: Dictionary) -> void:
	if not is_instance_valid(_jogador):
		return
	var fase: Node = get_parent()
	while fase and not fase is BaseLevel and fase.get_parent():
		fase = fase.get_parent()
	if SamyazaLoja.comprar(item, _jogador, fase if fase else get_tree().current_scene):
		# Fecha a loja para o popup do item aparecer limpo
		if is_instance_valid(_menu):
			_menu.fechar()
