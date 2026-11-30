extends Collectables
class_name CollectableFastTravel

## ✈️ Sopro de Azazel: libera a viagem rápida entre save points (botão Travel no menu de save).
## Os save points tocados antes de pegar o item já ficam disponíveis.

@export_group("Skill Display")
@export var skill_icon_path: String = "res://sprites/Items/Azazel_Fast_Travel.png"

func _ready() -> void:
	if collectible_id != "" and _is_already_collected():
		queue_free()
		return

	add_to_group("collectible")

func _consume(_body: BaseCharacter) -> void:
	if collectible_id == "":
		collectible_id = "fast_travel_1"

	serialization.game_data["has_fast_travel"] = true

	var skill_display_data = {
		"id": collectible_id,
		"title": tr("ITEM_FAST_TRAVEL_NAME"),
		"description": tr("ITEM_FAST_TRAVEL_DESC"),
		"icon_path": skill_icon_path
	}

	if not serialization.game_data.has("collected_skills"):
		serialization.game_data["collected_skills"] = []

	serialization.game_data["collected_skills"].append(skill_display_data)
	serialization.save_data()

	post_dialog_data = {
		"dialog_type": "skill_followup",
		"lines": [
			{"character": "azazel", "text": tr("DIALOG_FAST_TRAVEL_0_AZAZEL")},
			{"character": "tola", "text": tr("DIALOG_FAST_TRAVEL_1_TOLA")},
			{"character": "azazel", "text": tr("DIALOG_FAST_TRAVEL_2_AZAZEL")},
			{"character": "tola", "text": tr("DIALOG_FAST_TRAVEL_3_TOLA")},
			{"character": "azazel", "text": tr("DIALOG_FAST_TRAVEL_4_AZAZEL")},
			{"character": "tola", "text": tr("DIALOG_FAST_TRAVEL_5_TOLA")},
			{"character": "azazel", "text": tr("DIALOG_FAST_TRAVEL_6_AZAZEL")},
			{"character": "tola", "text": tr("DIALOG_FAST_TRAVEL_7_TOLA")}
		]
	}

	print("✈️ Viagem rápida desbloqueada!")
	_show_skill_display(skill_display_data)
