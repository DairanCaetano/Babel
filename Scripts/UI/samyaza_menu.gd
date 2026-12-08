extends CanvasLayer
class_name SamyazaMenu
## Menu do Samyaza (Falar / Comprar) e a loja, montados por código no mesmo
## estilo do menu do save point (mesmas texturas e fonte).
## Navegação: cima/baixo; confirmar = EquipWeapon; voltar/fechar = close_menu.

signal falar_escolhido
signal item_comprado(item: Dictionary)
signal fechado

const TEX_BARRA := preload("res://sprites/UI/SAVE/Babel_GUI_SAVE_BAR_Pixel Art_v01.png")
const TEX_BOTAO := preload("res://sprites/UI/SAVE/Babel_GUI_SAVE_TEXTE_SPACEPixel Art_v01.png")
const TEX_BOTAO_SEL := preload("res://sprites/UI/SAVE/Babel_GUI_SAVE_SELECT_Pixel Art_v01.png")
const FONTE := preload("res://Fonts/old_style/njo_11.ttf")

## Itens da loja (vêm do NPC). Cada um: id, nome, descricao, preco, cena
var itens: Array = []

var _modo: String = "menu" # "menu" ou "loja"
var _indice: int = 0
var _botoes: Array = []
var _raiz: Control
var _painel_menu: Control
var _painel_loja: Control
var _linhas_loja: Array = []
var _label_fragmentos: Label
var _label_descricao: Label
var _label_aviso: Label
var _entrada_liberada: bool = false

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_montar_menu()
	_montar_loja()
	mostrar_menu()

# ========== MONTAGEM ==========
func _label(texto: String, cor: Color = Color.WHITE) -> Label:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = FONTE
	ls.font_color = cor
	l.label_settings = ls
	l.text = texto
	return l

func _montar_menu() -> void:
	var fundo := TextureRect.new()
	fundo.texture = TEX_BARRA
	fundo.position = Vector2(480 - 118, 135 - 40)
	fundo.size = Vector2(98, 80)
	fundo.clip_contents = true
	_painel_menu = fundo
	_raiz.add_child(_painel_menu)
	var caixa := VBoxContainer.new()
	caixa.position = Vector2(10, 10)
	caixa.add_theme_constant_override("separation", 16)
	_painel_menu.add_child(caixa)
	for texto in [tr("NPC_TALK") if tr("NPC_TALK") != "NPC_TALK" else "Falar",
			tr("NPC_SHOP") if tr("NPC_SHOP") != "NPC_SHOP" else "Comprar"]:
		var b := TextureRect.new()
		b.custom_minimum_size = Vector2(78, 21)
		b.texture = TEX_BOTAO
		caixa.add_child(b)
		var l := _label(texto)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.offset_top = 3.5
		l.offset_bottom = 3.5
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(l)
		_botoes.append(b)

func _montar_loja() -> void:
	var moldura := NinePatchRect.new()
	moldura.texture = TEX_BARRA
	moldura.patch_margin_left = 8
	moldura.patch_margin_right = 8
	moldura.patch_margin_top = 8
	moldura.patch_margin_bottom = 8
	moldura.position = Vector2(60, 40)
	moldura.size = Vector2(360, 190)
	_painel_loja = moldura
	_raiz.add_child(_painel_loja)

	var titulo := _label(tr("NPC_SHOP_TITLE") if tr("NPC_SHOP_TITLE") != "NPC_SHOP_TITLE" else "Loja de Samyaza")
	titulo.position = Vector2(14, 10)
	_painel_loja.add_child(titulo)

	_label_fragmentos = _label("", Color("ffd8a5"))
	_label_fragmentos.position = Vector2(220, 10)
	_label_fragmentos.size = Vector2(126, 14)
	_label_fragmentos.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_painel_loja.add_child(_label_fragmentos)

	var lista := VBoxContainer.new()
	lista.position = Vector2(14, 34)
	lista.size = Vector2(332, 100)
	lista.add_theme_constant_override("separation", 4)
	_painel_loja.add_child(lista)
	for item in itens:
		var linha := HBoxContainer.new()
		linha.custom_minimum_size = Vector2(332, 14)
		var nome := _label("")
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var preco := _label("")
		linha.add_child(nome)
		linha.add_child(preco)
		lista.add_child(linha)
		_linhas_loja.append({"nome": nome, "preco": preco, "item": item})

	_label_descricao = _label("", Color(0.85, 0.85, 0.85))
	_label_descricao.position = Vector2(14, 140)
	_label_descricao.size = Vector2(332, 28)
	_label_descricao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_painel_loja.add_child(_label_descricao)

	_label_aviso = _label("", Color("ff8e8e"))
	_label_aviso.position = Vector2(14, 170)
	_label_aviso.size = Vector2(332, 14)
	_painel_loja.add_child(_label_aviso)

# ========== ESTADOS ==========
func mostrar_menu() -> void:
	_modo = "menu"
	_indice = 0
	_painel_menu.visible = true
	_painel_loja.visible = false
	_atualizar()
	_liberar_entrada()

func _mostrar_loja() -> void:
	_modo = "loja"
	_indice = 0
	_painel_menu.visible = false
	_painel_loja.visible = true
	_label_aviso.text = ""
	_atualizar()
	_liberar_entrada()

## Ignora o aperto que abriu o menu (senão ele já escolheria uma opção)
func _liberar_entrada() -> void:
	_entrada_liberada = false
	await get_tree().process_frame
	_entrada_liberada = true

func _atualizar() -> void:
	if _modo == "menu":
		for i in _botoes.size():
			_botoes[i].texture = TEX_BOTAO_SEL if i == _indice else TEX_BOTAO
		return
	_label_fragmentos.text = "%s: %d" % [
		tr("CURRENCY_SHARDS") if tr("CURRENCY_SHARDS") != "CURRENCY_SHARDS" else "Fragmentos",
		global.currencies.get("shards", 0)]
	for i in _linhas_loja.size():
		var l: Dictionary = _linhas_loja[i]
		var item: Dictionary = l["item"]
		var comprado := SamyazaLoja.ja_comprado(item)
		var marca := "> " if i == _indice else "  "
		l["nome"].text = marca + SamyazaLoja.nome(item)
		l["preco"].text = "--" if comprado else str(item.get("preco", 0))
		var cor := Color("ffd8a5") if i == _indice else Color.WHITE
		if comprado:
			cor = Color(0.5, 0.5, 0.5)
		l["nome"].label_settings.font_color = cor
		l["preco"].label_settings.font_color = cor
	if _linhas_loja.is_empty():
		_label_descricao.text = ""
	else:
		_label_descricao.text = SamyazaLoja.descricao(_linhas_loja[_indice]["item"])

# ========== ENTRADA ==========
func _input(event: InputEvent) -> void:
	if not _entrada_liberada or not visible:
		return
	if event.is_action_pressed("move_up"):
		_mover(-1)
	elif event.is_action_pressed("move_down"):
		_mover(1)
	elif event.is_action_pressed("EquipWeapon"):
		_confirmar()
	elif event.is_action_pressed("close_menu"):
		if _modo == "loja":
			mostrar_menu()
		else:
			fechar()
	else:
		return
	get_viewport().set_input_as_handled()

func _mover(passo: int) -> void:
	var total: int = _botoes.size() if _modo == "menu" else _linhas_loja.size()
	if total == 0:
		return
	_indice = wrapi(_indice + passo, 0, total)
	_atualizar()

func _confirmar() -> void:
	if _modo == "menu":
		if _indice == 0:
			falar_escolhido.emit()
		else:
			_mostrar_loja()
		return
	if _linhas_loja.is_empty():
		return
	var item: Dictionary = _linhas_loja[_indice]["item"]
	if SamyazaLoja.ja_comprado(item):
		_label_aviso.text = tr("SHOP_ALREADY_BOUGHT") if tr("SHOP_ALREADY_BOUGHT") != "SHOP_ALREADY_BOUGHT" else "Você já tem este item."
		return
	if global.currencies.get("shards", 0) < int(item.get("preco", 0)):
		_label_aviso.text = tr("SHOP_NOT_ENOUGH") if tr("SHOP_NOT_ENOUGH") != "SHOP_NOT_ENOUGH" else "Fragmentos insuficientes."
		return
	item_comprado.emit(item)

func fechar() -> void:
	fechado.emit()
	queue_free()
