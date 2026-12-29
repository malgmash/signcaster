extends RefCounted
## Applies supplied presentation preferences without reading any engine state.

const GOOD: Color = Color("72c8ff")
const BAD: Color = Color("ffbf69")


static func apply_tree(root: Node, settings: Dictionary) -> void:
	apply_node(root, settings)
	for child: Node in root.get_children():
		apply_tree(child, settings)


static func apply_node(node: Node, settings: Dictionary) -> void:
	if node is Control and not node.has_meta("original_rect"):
		node.set_meta("original_rect", Rect2(node.position, node.size))
	node.set_meta("reduce_motion", settings.get("reduce_motion", false))
	node.set_meta("colorblind_palette", settings.get("colorblind_palette", false))
	node.set_meta("text_scale", float(settings.get("text_scale", 1.0)))
	if node.has_method("set_accessibility"):
		node.set_accessibility(settings)
	if node is RichTextLabel:
		for key: String in [
			"normal_font_size", "bold_font_size", "italics_font_size", "mono_font_size"
		]:
			var stored: String = "original_" + key
			if not node.has_meta(stored):
				node.set_meta(stored, node.get_theme_font_size(key))
			node.add_theme_font_size_override(
				key,
				maxi(
					8, roundi(float(node.get_meta(stored)) * float(settings.get("text_scale", 1.0)))
				)
			)
	if not (node is Label or node is Button or node is LineEdit):
		return
	var control: Control = node as Control
	if not control.has_meta("original_font_size"):
		control.set_meta("original_font_size", control.get_theme_font_size("font_size"))
	var original: int = control.get_meta("original_font_size")
	if control.get_parent().get_script() == preload("res://ui/sign_card.gd"):
		return
	if control.get_parent().name in [&"TileS", &"TileI", &"TileG", &"TileN"]:
		return
	# The title logo and large word/art lettering are already display-sized.
	var display: bool = (
		original >= 48
		or (
			control.theme_type_variation
			in [&"WizardHeading", &"QbHeading", &"StoreTitle", &"PreviewTitle", &"TileLetter"]
		)
	)
	var factor: float = 1.0 if display else float(settings.get("text_scale", 1.0))
	control.add_theme_font_size_override("font_size", maxi(8, roundi(original * factor)))


static func good(node: Node, normal: Color) -> Color:
	return GOOD if node.get_meta("colorblind_palette", false) else normal


static func bad(node: Node, normal: Color) -> Color:
	return BAD if node.get_meta("colorblind_palette", false) else normal
