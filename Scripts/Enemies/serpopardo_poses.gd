@tool
extends Resource
class_name SerpopardoPoses

## Poses do pescoço do Serpopardo, gravadas pelo "EditorDePoses" da cena.
## Chave = nome da pose no serpopardo.gd; valor = [Head, Neck_1 ... Neck_5]
## (posições com ele olhando para a esquerda).
@export var poses: Dictionary = {}
