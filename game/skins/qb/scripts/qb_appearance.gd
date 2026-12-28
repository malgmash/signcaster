extends RefCounted
## Temporary cosmetic colors shared by the field, huddle and locker-room previews.

const Palette = preload("res://skins/qb/scripts/qb_palette.gd")
const GOLD: Color = Color("f3cd6b")
const CREAM: Color = Color("e8ede3")
const RETRO: Color = Color("dd713e")
const LIGHTNING: Color = Color("70dfee")
const DARK: Color = Color("15252d")
const GLOW: Color = Color("83f3bd")
const LEATHER: Color = Color("915437")
const DAY: Color = Color("296b33")
const NIGHT: Color = Color("102937")


static func jersey_color(item_id: String) -> Color:
	return RETRO if item_id == "qb.jersey.retro" else Palette.OFFENSE_COLOR


static func helmet_color(item_id: String) -> Color:
	return GOLD if item_id == "qb.helmet.gold" else CREAM


static func cleats_color(item_id: String) -> Color:
	return LIGHTNING if item_id == "qb.cleats.lightning" else DARK


static func football_color(item_id: String) -> Color:
	return GLOW if item_id == "qb.football.glow" else LEATHER


static func stadium_color(item_id: String) -> Color:
	return NIGHT if item_id == "qb.stadium.night" else DAY
