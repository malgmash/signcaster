extends RefCounted
## Responsive adjustments for the prototype's fixed stage at larger reading sizes.


static func apply(root: Node, factor: float) -> void:
	for child: Node in root.get_children():
		apply(child, factor)
	if not root is Control:
		return
	var control: Control = root as Control
	if control.name == "SettingsMenu":
		var panel: Control = control.get_node("Panel")
		panel.anchor_left = 0.04 if factor > 1.0 else 0.18
		panel.anchor_right = 0.96 if factor > 1.0 else 0.82
	if control.has_method("layout_text"):
		control.layout_text(factor)
	match str(control.name):
		"TitleScreen":
			_title(control, factor)
		"ModesScreen":
			_modes(control, factor)
		"OutcomeView":
			_result(control, factor)
		"HuddleView":
			_huddle(control, factor)
		"Spellbook":
			_spellbook(control, factor)
		"LockerRoom", "WizardShop":
			_store(control, factor)
		"QbMain", "WizardMain":
			_game(control, factor)
		"DebugMain":
			_debug(control, factor)


static func _rect(node: Control, rect: Rect2, factor: float) -> void:
	if factor <= 1.0 and not node.get_meta("large_layout", false):
		return
	if not node.has_meta("original_anchors"):
		node.set_meta(
			"original_anchors",
			[node.anchor_left, node.anchor_top, node.anchor_right, node.anchor_bottom]
		)
	node.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var target: Rect2 = rect if factor > 1.0 else node.get_meta("original_rect", rect)
	if factor <= 1.0:
		var anchors: Array = node.get_meta("original_anchors")
		node.set_anchor(SIDE_LEFT, anchors[0], true)
		node.set_anchor(SIDE_TOP, anchors[1], true)
		node.set_anchor(SIDE_RIGHT, anchors[2], true)
		node.set_anchor(SIDE_BOTTOM, anchors[3], true)
	node.position = target.position
	node.size = target.size
	node.set_meta("large_layout", factor > 1.0)


static func _wrap(node: Control, dimensions: Vector2) -> void:
	var scroll: ScrollContainer
	if node.get_parent() is ScrollContainer:
		scroll = node.get_parent()
	else:
		var parent: Node = node.get_parent()
		var index: int = node.get_index()
		node.set_meta(
			"reading_anchors",
			Vector4(node.anchor_left, node.anchor_top, node.anchor_right, node.anchor_bottom)
		)
		node.set_meta("reading_minimum", node.custom_minimum_size)
		scroll = ScrollContainer.new()
		scroll.name = str(node.name) + "ReadingScroll"
		parent.add_child(scroll)
		parent.move_child(scroll, index)
		scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		scroll.get_v_scroll_bar().focus_mode = Control.FOCUS_ALL
		node.reparent(scroll, false)
		var follow_visibility: Callable = func() -> void: scroll.visible = node.visible
		node.visibility_changed.connect(follow_visibility)
		node.set_meta("reading_visibility", follow_visibility)
		scroll.visible = node.visible
	node.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	node.custom_minimum_size = dimensions
	node.size = dimensions


static func _unwrap(node: Control) -> void:
	if not node.has_meta("reading_visibility"):
		return
	var scroll: ScrollContainer = node.get_parent()
	var parent: Node = scroll.get_parent()
	var index: int = scroll.get_index()
	node.visibility_changed.disconnect(node.get_meta("reading_visibility"))
	node.remove_meta("reading_visibility")
	node.reparent(parent, false)
	parent.move_child(node, index)
	parent.remove_child(scroll)
	scroll.queue_free()
	node.custom_minimum_size = node.get_meta("reading_minimum")
	var anchors: Vector4 = node.get_meta("reading_anchors")
	node.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var original: Rect2 = node.get_meta("original_rect")
	node.position = original.position
	node.size = original.size
	node.set_anchor(SIDE_LEFT, anchors.x, false)
	node.set_anchor(SIDE_TOP, anchors.y, false)
	node.set_anchor(SIDE_RIGHT, anchors.z, false)
	node.set_anchor(SIDE_BOTTOM, anchors.w, false)


static func _title(node: Control, factor: float) -> void:
	for index: int in range(4):
		var button: Control = node.get_node(
			["PlayButton", "LearnButton", "SettingsButton", "QuitButton"][index]
		)
		_rect(button, Rect2(330, 380 + index * 105, 620, 90), factor)
		button.set_meta("layout_origin", button.position)
	_rect(node.get_node("Tiles"), Rect2(512, 20, 256, 80), factor)
	_rect(node.get_node("Logo"), Rect2(320, 170, 640, 105), factor)
	_rect(node.get_node("Tagline"), Rect2(60, 280, 1160, 80), factor)
	_rect(node.get_node("Privacy"), Rect2(50, 820, 1180, 100), factor)
	_rect(node.get_node("Kicker"), Rect2(200, 115, 880, 50), factor)
	var gradient: Control = node.get_node("PlayButton/Gradient")
	_rect(gradient, Rect2(0, 0, 620, 90), factor)
	gradient.material.set_shader_parameter("panel_size", gradient.size)
	if factor > 1.0:
		_wrap(node, Vector2(1260, 950))
	else:
		_unwrap(node)
	var soon: Label = node.get_node("LearnButton/Soon")
	soon.visible = factor <= 1.0
	node.get_node("LearnButton/Badge").visible = factor <= 1.0
	# Keep the unavailable feature's explanation when its tiny badge no longer fits.
	node.get_node("LearnButton").text = "Learn to Sign (soon)" if factor > 1.0 else "Learn to Sign"


static func _modes(node: Control, factor: float) -> void:
	_rect(node.get_node("Heading"), Rect2(300, 12, 620, 80), factor)
	_rect(node.get_node("WalletButton"), Rect2(950, 18, 290, 70), factor)
	for index: int in range(2):
		var card: Control = node.get_node("QbButton" if index == 0 else "WizardButton")
		_rect(card, Rect2(100, 110 + index * 510, 1080, 480), factor)
		card.set_meta("layout_origin", card.position)
		_rect(card.get_node("Backdrop"), Rect2(0, 0, 1080, 480), factor)
		_rect(card.get_node("Characters"), Rect2(630, 0, 450, 480), factor)
		_rect(card.get_node("Title"), Rect2(30, 35, 570, 100), factor)
		_rect(card.get_node("Audience"), Rect2(30, 140, 570, 65), factor)
		_rect(card.get_node("Description"), Rect2(30, 225, 570, 150), factor)
		_rect(card.get_node("Shortcut"), Rect2(30, 390, 1000, 60), factor)
		card.get_node("Description").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rect(node.get_node("StoreButton"), Rect2(425, 1140, 430, 80), factor)
	_rect(node.get_node("QbDailyButton"), Rect2(100, 1250, 1080, 80), factor)
	_rect(node.get_node("WizardDailyButton"), Rect2(100, 1350, 1080, 80), factor)
	_rect(node.get_node("DailyStreak"), Rect2(80, 1460, 1100, 130), factor)
	_rect(node.get_node("KeyHint"), Rect2(80, 1600, 1100, 120), factor)
	node.get_node("KeyHint").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.get_node("DailyStreak").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if factor > 1.0:
		_wrap(node, Vector2(1260, 1750))
	else:
		_unwrap(node)


static func _result(node: Control, factor: float) -> void:
	var box: Control = node.get_node("%Box")
	if factor <= 1.0:
		_unwrap(box)
		return
	_wrap(box, Vector2(1120 if factor > 1.0 else 620, 0))
	var scroll: Control = box.get_parent()
	scroll.custom_minimum_size = Vector2(1160 if factor > 1.0 else 660, 680)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for name: String in ["Detail", "Hint", "StarRule", "NearMiss", "Banner"]:
		node.get_node("%" + name).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static func _huddle(node: Control, factor: float) -> void:
	var card: Control = node.get_node("PlayCard")
	_rect(card, Rect2(65, 90, 1150, 620), factor)
	var rows: Control = card.get_node("Rows")
	_rect(rows, Rect2(30, 20, 1090, 600), factor)
	_rect(rows.get_node("Header"), Rect2(0, 0, 600, 80), factor)
	_rect(rows.get_node("PlayNumber"), Rect2(610, 0, 480, 80), factor)
	_rect(rows.get_node("CallLabel"), Rect2(0, 90, 500, 50), factor)
	_rect(rows.get_node("WordLabel"), Rect2(0, 140, 1090, 110), factor)
	_rect(rows.get_node("Signs"), Rect2(0, 255, 1090, 98), factor)
	_rect(rows.get_node("Instruction"), Rect2(0, 365, 1090, 120), factor)
	_rect(rows.get_node("ReadyButton"), Rect2(300, 500, 790, 80), factor)
	_rect(rows.get_node("StudyRing"), Rect2(0, 500, 64, 64), factor)
	card.get_node("Diagram").visible = factor <= 1.0


static func _spellbook(node: Control, factor: float) -> void:
	var book: Control = node.get_node("%Book")
	_rect(book, Rect2(40, 125, 1200, 580), factor)
	_rect(book.get_node("WaveLabel"), Rect2(40, 75, 510, 80), factor)
	_rect(book.get_node("WordLabel"), Rect2(40, 160, 510, 110), factor)
	_rect(book.get_node("Note"), Rect2(40, 300, 510, 190), factor)
	_rect(book.get_node("Signs"), Rect2(650, 55, 500, 145), factor)
	_rect(book.get_node("Instruction"), Rect2(650, 210, 500, 240), factor)
	_rect(book.get_node("ReadyButton"), Rect2(600, 460, 570, 90), factor)


static func _store(node: Control, factor: float) -> void:
	var stage: Control = node.get_node("%Stage")
	var body: Control = stage.get_node("Body")
	_rect(stage.get_node("Tabs"), Rect2(32, 110, 1216, 90), factor)
	_rect(body, Rect2(32, 220, 1216, 478), factor)
	node.get_node("%Grid").columns = 1 if factor > 2.0 else (2 if factor > 1.0 else 4)
	var grid_scroll: Node = node.get_node("%Grid").get_parent()
	while grid_scroll != null and not grid_scroll is ScrollContainer:
		grid_scroll = grid_scroll.get_parent()
	if grid_scroll is ScrollContainer:
		grid_scroll.follow_focus = true
	var preview: Control = node.get_node("%Preview").get_parent().get_parent()
	if factor > 1.0:
		_wrap(preview, Vector2(380, 0))
		preview.get_parent().custom_minimum_size.x = 400
		preview.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
		node.get_node("%ItemName").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		_unwrap(preview)
	for card: Node in node.get_node("%Grid").get_children():
		if card.has_method("layout_text"):
			card.layout_text(factor)


static func _game(node: Control, factor: float) -> void:
	var stage: Control = node.get_node("%Stage")
	var hud: Control = node.get_node("%Hud")
	_rect(hud.get_node("LeftPanel"), Rect2(15, 10, 730, 180), factor)
	_rect(hud.get_node("ModeLabel"), Rect2(30, 16, 700, 48), factor)
	var drive: Control = hud.get_node("DriveLabel" if hud.has_node("DriveLabel") else "PathLabel")
	_rect(drive, Rect2(30, 60, 700, 100), factor)
	_rect(hud.get_node("Dots"), Rect2(35, 158, 700, 40), factor)
	_rect(hud.get_node("PointsLabel"), Rect2(760, 0, 190, 80), factor)
	_rect(hud.get_node("ComboLabel"), Rect2(770, 65, 410, 50), factor)
	_rect(node.get_node("%CoinCounter"), Rect2(980, 10, 230, 65), factor)
	_rect(node.get_node("%PauseButton"), Rect2(1218, 10, 56, 70), factor)
	_rect(hud.get_node("TimerPanel"), Rect2(760, 110, 500, 115), factor)
	_rect(hud.get_node("TimerPanel/PocketLabel"), Rect2(15, 0, 260, 60), factor)
	_rect(hud.get_node("TimerPanel/SecondsLabel"), Rect2(280, 0, 210, 60), factor)
	_rect(
		node.get_node("%PocketTimer" if node.name == "QbMain" else "%WaveTimer"),
		Rect2(16, 64, 468, 12),
		factor
	)
	_rect(node.get_node("%FastMarker"), Rect2(250, 60, 2, 20), factor)
	_rect(hud.get_node("TimerPanel/FastLabel"), Rect2(15, 80, 470, 32), factor)
	_rect(stage.get_node("InputPanel"), Rect2(30, 400, 1220, 265), factor)
	_rect(node.get_node("%LetterSlots"), Rect2(20, 50, 1180, 145), factor)
	_rect(node.get_node("%InputHint"), Rect2(20, 200, 1180, 65), factor)
	_rect(node.get_node("%DirectionLabel"), Rect2(20, 0, 1180, 50), factor)
	_rect(node.get_node("%TrackerStatus"), Rect2(50, 670, 1150, 45), factor)
	_rect(node.get_node("%FallbackBanner"), Rect2(760, 230, 480, 170), factor)
	node.get_node("%FallbackBanner").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static func _debug(node: Control, factor: float) -> void:
	var rows: Control = (
		node.get_node("Margin")
		if node.has_node("Margin")
		else node.get_node("MarginReadingScroll/Margin")
	)
	if factor > 1.0:
		_wrap(rows, Vector2(1260, 0))
		rows.get_parent().horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	else:
		_unwrap(rows)
