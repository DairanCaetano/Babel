extends Control

## Texto da cinemática de abertura: UMA FRASE POR VEZ, na parte de baixo da
## tela, sobre um gradiente escuro que cobre toda a faixa inferior.
## As frases vêm de tr("CINEMATIC_INTRO"), uma por linha.
## A animação "cinematic" chama start_scroll() quando o texto deve começar.
## O gradiente e o texto são criados aqui, numa CanvasLayer própria (ficam
## presos à tela). A posição/tamanho deste Control na cena não importam mais.

@export var font: Font  # Arraste sua fonte aqui no inspector
@export var font_size: int = 16

@export_category("Tempo")
## Tempo total para mostrar todas as frases (s). 0 = automático: do momento
## em que o texto começa até o fim da animação, menos "folga_final".
## Cinemática de abertura: texto começa em 2,87 s e o logo BABEL surge em
## 49,3 s → 44,6 s faz a última frase sumir em ~47,3 s e o gradiente em ~48,3 s
## (1 s antes do logo).
@export var duracao_total: float = 44.6
## Folga no fim da animação, sem texto (s) — só no modo automático.
@export var folga_final: float = 3.0
## Tempo mínimo de cada frase na tela (s).
@export var tempo_minimo: float = 1.8
## Tempo da frase surgindo (s).
@export var tempo_entrada: float = 0.5
## Tempo da frase sumindo (s).
@export var tempo_saida: float = 0.4
## Pausa com a tela vazia entre uma frase e outra (s).
@export var pausa_entre_frases: float = 0.2

@export_category("Gradiente")
## Altura da faixa escura, a partir da borda de baixo da tela (px).
@export var altura_gradiente: float = 96.0
## Opacidade máxima do preto, lá embaixo (0 a 1).
@export_range(0.0, 1.0, 0.05) var opacidade_gradiente: float = 0.85
## Cor do gradiente.
@export var cor_gradiente: Color = Color(0.0, 0.0, 0.0)
## Tempo do gradiente surgindo/sumindo (s).
@export var tempo_gradiente: float = 1.0

@export_category("Texto")
## Distância do texto até a borda de baixo da tela (px).
@export var margem_inferior: float = 22.0
## Margem lateral do texto (px) — frases longas quebram linha.
@export var margem_lateral: float = 40.0
## Camada da tela (acima do cenário, abaixo do fade de transição).
@export var camada: int = 5

var is_scrolling: bool = false

var _camada: CanvasLayer
var _gradiente: TextureRect
var _label: Label
var _tw: Tween
var _geracao: int = 0


func _ready() -> void:
	_camada = CanvasLayer.new()
	_camada.layer = camada
	add_child(_camada)

	# Gradiente: transparente em cima → escuro embaixo, largura da tela toda
	var grad := Gradient.new()
	grad.set_color(0, Color(cor_gradiente, 0.0))
	grad.set_color(1, Color(cor_gradiente, opacidade_gradiente))
	grad.add_point(0.45, Color(cor_gradiente, opacidade_gradiente * 0.6))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 4
	tex.height = 64

	_gradiente = TextureRect.new()
	_gradiente.texture = tex
	_gradiente.stretch_mode = TextureRect.STRETCH_SCALE
	_gradiente.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gradiente.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gradiente.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_gradiente.offset_top = -altura_gradiente
	_gradiente.offset_bottom = 0.0
	_gradiente.modulate.a = 0.0
	_camada.add_child(_gradiente)

	# Frase: centralizada, perto da borda de baixo
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_label.offset_left = margem_lateral
	_label.offset_right = -margem_lateral
	_label.offset_top = -altura_gradiente
	_label.offset_bottom = -margem_inferior
	if font:
		_label.add_theme_font_override("font", font)
		_label.add_theme_font_size_override("font_size", font_size)
	# Contorno fino + sombra suave (como antes)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("outline_size", 1)
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.4))
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	_label.add_theme_constant_override("shadow_outline_size", 1)
	_label.modulate.a = 0.0
	_camada.add_child(_label)


## Chamado pela animação "cinematic"
func start_scroll() -> void:
	print("📜 Iniciando frases da cinemática!")
	is_scrolling = true
	_geracao += 1
	_mostrar_frases(_geracao)


func stop_scroll() -> void:
	is_scrolling = false
	_geracao += 1
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = create_tween().set_parallel(true)
	_tw.tween_property(_label, "modulate:a", 0.0, tempo_saida)
	_tw.tween_property(_gradiente, "modulate:a", 0.0, tempo_gradiente)


func _frases() -> PackedStringArray:
	var lista := PackedStringArray()
	for linha in tr("CINEMATIC_INTRO").split("\n"):
		var f := linha.strip_edges()
		if not f.is_empty():
			lista.append(f)
	return lista


## Tempo disponível pra todas as frases
func _tempo_disponivel() -> float:
	if duracao_total > 0.0:
		return duracao_total
	var anim: AnimationPlayer = owner.get("animation_player") if owner else null
	if anim and anim.current_animation != "":
		var restante: float = anim.current_animation_length - anim.current_animation_position - folga_final
		if restante > 0.0:
			return restante
	return 50.0


func _mostrar_frases(geracao: int) -> void:
	var frases := _frases()
	if frases.is_empty():
		return

	# Gradiente surge
	var tg := create_tween()
	tg.tween_property(_gradiente, "modulate:a", 1.0, tempo_gradiente)

	# Cada frase fica pelo menos tempo_minimo; o que sobrar do tempo total é
	# dividido pelo tamanho (frase longa fica mais). Tudo cabe na animação.
	var n: int = frases.size()
	var fixo: float = tempo_entrada + tempo_saida + pausa_entre_frases
	var total_letras: int = 0
	for f in frases:
		total_letras += f.length()
	var livre: float = maxf(_tempo_disponivel() - tempo_gradiente * 0.5 - fixo * n, 0.0)
	var minimo: float = minf(tempo_minimo, livre / float(n))
	var extra: float = livre - minimo * float(n)

	await get_tree().create_timer(tempo_gradiente * 0.5).timeout
	for f in frases:
		if geracao != _geracao:
			return
		var parado: float = minimo + extra * float(f.length()) / float(maxi(total_letras, 1))
		_label.text = f
		_tw = create_tween()
		_tw.tween_property(_label, "modulate:a", 1.0, tempo_entrada)
		_tw.tween_interval(parado)
		_tw.tween_property(_label, "modulate:a", 0.0, tempo_saida)
		await _tw.finished
		if geracao != _geracao:
			return
		await get_tree().create_timer(pausa_entre_frases).timeout

	if geracao == _geracao:
		is_scrolling = false
		var tf := create_tween()
		tf.tween_property(_gradiente, "modulate:a", 0.0, tempo_gradiente)
