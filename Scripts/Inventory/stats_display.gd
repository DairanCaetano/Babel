extends Control
class_name StatsDisplay

signal display_finished

@export_category("Objects")
@export var _animated_sprite: AnimatedSprite2D
@export var _label: Label
@export var _stats_audio: AudioStreamPlayer

@export_category("Timing")
@export var auto_close_delay: float = 2.0  # ← NOVO: fecha sozinho após esse tempo sem input

var _is_finished: bool = false
var _player: BaseCharacter = null

# ===== CAIXA ESTICÁVEL =====
# A caixa (Babel_GUI_Info_Label_Anim) é desenhada em 3 partes, como a barra de
# vida: as pontas ficam do tamanho original e o meio estica. Assim textos
# maiores que a caixa ("Anjo encontrado") cabem. A animação Text_in/Text_out
# continua tocando no AnimatedSprite2D (só não aparece): cada quadro dela é
# redesenhado esticado.
## Largura das pontas que não esticam (px), medidas no 3º quadro (caixa cheia)
@export var caixa_ponta_esq: int = 10
@export var caixa_ponta_dir: int = 14
## Espaço entre o texto e a borda quando a caixa precisa esticar (px)
@export var caixa_margem: float = 8.0
var _caixa: Node2D
var _congelou: bool = false

func _ready() -> void:
	visible = false
	add_to_group("stat_boost_display")
	_caixa = Node2D.new()
	_caixa.name = "CaixaEsticavel"
	_animated_sprite.add_child(_caixa)
	_animated_sprite.move_child(_caixa, 0)   # desenha ATRÁS do texto
	_caixa.draw.connect(_desenhar_caixa)
	_animated_sprite.self_modulate.a = 0.0   # o original some; o esticado aparece


func _process(_delta: float) -> void:
	if visible and _caixa:
		_caixa.queue_redraw()


func _desenhar_caixa() -> void:
	var frames := _animated_sprite.sprite_frames
	if frames == null or not frames.has_animation(_animated_sprite.animation):
		return
	var tex: Texture2D = frames.get_frame_texture(_animated_sprite.animation, _animated_sprite.frame)
	if tex == null:
		return
	var tam: Vector2 = tex.get_size()
	var pe: float = float(caixa_ponta_esq)
	var pd: float = float(caixa_ponta_dir)
	var largura_texto: float = _label.get_minimum_size().x + caixa_margem * 2.0
	var y0: float = -tam.y / 2.0
	if largura_texto <= tam.x:
		# Cabe: igual ao original
		_caixa.draw_texture(tex, Vector2(-tam.x / 2.0, y0))
		return
	# Não cabe: estica o meio e centraliza a caixa no texto
	var w: float = ceilf(largura_texto)
	var centro_x: float = roundf(_caixa.to_local(_label.get_global_rect().get_center()).x)
	var x0: float = roundf(centro_x - w / 2.0)
	_caixa.draw_texture_rect_region(tex, Rect2(x0, y0, pe, tam.y), Rect2(0, 0, pe, tam.y))
	_caixa.draw_texture_rect_region(tex, Rect2(x0 + pe, y0, w - pe - pd, tam.y), Rect2(pe, 0, tam.x - pe - pd, tam.y))
	_caixa.draw_texture_rect_region(tex, Rect2(x0 + w - pd, y0, pd, tam.y), Rect2(tam.x - pd, 0, pd, tam.y))

## congelar = false: a Tola fica sem controle (modo cinemático), mas continua
## animando e com física — o jogo segue rodando (usado no Cristal do Anjo)
## tocar_som = false: sem o som de "stats up" (quem chamou já tocou antes)
func show_text(text: String, congelar: bool = true, tocar_som: bool = true) -> void:
	_is_finished = false
	_congelou = congelar
	_label.text = text
	_label.modulate.a = 0
	
	_player = get_tree().get_first_node_in_group("player")
	
	if _player:
		_player._is_in_cinematic = true
		if congelar:
			_player.velocity = Vector2.ZERO
			if _player._character_texture:
				_player._character_texture.pause()
	
	visible = true
	
	if _stats_audio and tocar_som:
		_stats_audio.play()
	
	_animated_sprite.play("Text_in")
	await _animated_sprite.animation_finished
	
	var tween = create_tween()
	tween.tween_property(_label, "modulate:a", 1.0, 0.3)
	await tween.finished
	
	_is_finished = true
	
	# ← NOVO: aguarda o tempo de auto-close; se o jogador já fechou manualmente
	# nesse meio tempo (_is_finished virou false em _close_display), não faz nada
	await get_tree().create_timer(auto_close_delay).timeout
	
	if not is_instance_valid(self):
		return
	
	if _is_finished:
		_close_display()

func _input(event: InputEvent) -> void:
	if visible and _is_finished:
		if event.is_action_pressed("EquipWeapon") or event.is_action_pressed("Inventory"):
			_close_display()
			get_viewport().set_input_as_handled()
			return
	
	if visible:
		if event is InputEventKey or event is InputEventJoypadButton:
			get_viewport().set_input_as_handled()

func _close_display() -> void:
	_is_finished = false
	
	if _player and _player.has_method("unfreeze"):
		_player.unfreeze()
	
	_label.modulate.a = 0
	
	_animated_sprite.play("Text_out")
	await _animated_sprite.animation_finished
	
	if _player:
		_player._is_in_cinematic = false
		
		if _congelou and _player._character_texture:
			_player._character_texture.play()
	
	visible = false
	display_finished.emit()
	
	if _stats_audio and _stats_audio.playing:
		await _stats_audio.finished
	
	queue_free()
