extends RefCounted
class_name SamyazaLoja
## Regras da loja do Samyaza: preço em fragmentos (shards), item comprado uma
## vez só (salvo em game_data) e entrega usando o próprio coletável do jogo
## (mesmo efeito, popup e som de quando é achado no mapa).
##
## Item (Dictionary):
##   id        → único na loja (vira o collectible_id "loja_samyaza_<id>")
##   nome_key  → chave do texts.csv (opcional); senão usa "nome"
##   nome      → nome em pt_BR (rascunho)
##   desc_key  → chave da descrição (opcional); senão usa "descricao"
##   descricao → descrição em pt_BR (rascunho)
##   preco     → custo em fragmentos
##   cena      → cena do coletável entregue (res://Scenes/Collectables/...)

const CHAVE_COMPRAS := "samyaza_loja_compras"

static func ja_comprado(item: Dictionary) -> bool:
	return item.get("id", "") in serialization.game_data.get(CHAVE_COMPRAS, [])

static func nome(item: Dictionary) -> String:
	return _texto(item.get("nome_key", ""), item.get("nome", "?"))

static func descricao(item: Dictionary) -> String:
	return _texto(item.get("desc_key", ""), item.get("descricao", ""))

static func _texto(chave: String, rascunho: String) -> String:
	if chave != "":
		var t: String = str(TranslationServer.translate(chave))
		if t != chave:
			return t
	return rascunho

## Cobra, registra e entrega o item. Retorna true se deu certo.
static func comprar(item: Dictionary, jogador: Node2D, fase: Node) -> bool:
	if ja_comprado(item):
		return false
	var preco := int(item.get("preco", 0))
	if not global.remove_currency("shards", preco):
		return false
	var compras: Array = serialization.game_data.get(CHAVE_COMPRAS, [])
	compras.append(item.get("id", ""))
	serialization.game_data[CHAVE_COMPRAS] = compras
	serialization.game_data["currencies"] = global.currencies.duplicate()
	serialization.save_data()
	_entregar(item, jogador, fase)
	return true

static func _entregar(item: Dictionary, jogador: Node2D, fase: Node) -> void:
	var caminho: String = item.get("cena", "")
	if caminho == "" or not ResourceLoader.exists(caminho):
		push_warning("SamyazaLoja: cena do item não encontrada: " + caminho)
		return
	var coletavel: Node = load(caminho).instantiate()
	if "collectible_id" in coletavel:
		coletavel.collectible_id = "loja_samyaza_" + str(item.get("id", ""))
	# Sem detecção própria: a entrega é feita só pela chamada abaixo (nunca 2x)
	if coletavel is Area2D:
		(coletavel as Area2D).monitoring = false
	fase.add_child(coletavel)
	if coletavel is Node2D:
		coletavel.global_position = jogador.global_position
	# Entrega na hora (sem depender da colisão no próximo quadro)
	if coletavel.has_method("_on_body_entered"):
		coletavel.call_deferred("_on_body_entered", jogador)
