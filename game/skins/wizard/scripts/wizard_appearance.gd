extends RefCounted
## Prototype looks mapped to existing cosmetic IDs. No prices, unlocks or game rules.

const BODY: Texture2D = preload("res://skins/wizard/art/wizard_body.svg")
const GALAXY: Texture2D = preload("res://skins/wizard/art/wizard_galaxy.svg")
const HAT: Texture2D = preload("res://skins/menu/art/wizard_hat.svg")
const MOON: Texture2D = preload("res://skins/wizard/art/hat_moon.svg")
const WAND: Texture2D = preload("res://skins/wizard/art/wand_oak.svg")
const CRYSTAL: Texture2D = preload("res://skins/wizard/art/wand_crystal.svg")
const TIP: Texture2D = preload("res://skins/menu/art/wizard_wand_tip.svg")
const CRYSTAL_TIP: Texture2D = preload("res://skins/wizard/art/wand_tip_crystal.svg")
const BOOTS: Texture2D = preload("res://skins/wizard/art/boots_placeholder.svg")
const SPARKLE_BOOTS: Texture2D = preload("res://skins/wizard/art/boots_sparkle_placeholder.svg")
const PET: Texture2D = preload("res://skins/wizard/art/pet_placeholder.svg")
const SKY: Color = Color("7ec8ff")
const RAINBOW: PackedColorArray = [
	Color("fff27a"), Color("ff5fa2"), Color("5ad1ff"), Color("7ed957")
]


static func spell_colors(equipped: Dictionary) -> PackedColorArray:
	if equipped.get("spell_color") == "wizard.spell_color.rainbow":
		return RAINBOW.duplicate()
	return PackedColorArray([SKY, Color("c07bff")])


static func placeholder_note(equipped: Dictionary) -> String:
	var notes: PackedStringArray = []
	if equipped.has("boots"):
		notes.append("Boot art is a placeholder.")
	if equipped.get("pet") == "wizard.pet.baby_dragon":
		notes.append("Dragon art pending; preview uses the prototype buddy.")
	return " ".join(notes)
