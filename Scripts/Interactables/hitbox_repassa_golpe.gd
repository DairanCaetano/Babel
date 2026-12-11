extends Area2D
class_name HitboxRepassaGolpe

## Área de acerto que repassa o golpe de sub-arma (lança, machado, adaga) para
## o nó pai. As sub-armas chamam receber_golpe_subarma() na ÁREA que acertam.

## Acertos aqui tocam o som de acerto padrão (Hit Base), não o de objeto
@export var usar_som_hit_base: bool = true

func receber_golpe_subarma(dano: int, origem: Vector2, fonte: Node = null) -> void:
	var pai := get_parent()
	if pai and pai.has_method("receber_golpe_subarma"):
		pai.receber_golpe_subarma(dano, origem, fonte)
