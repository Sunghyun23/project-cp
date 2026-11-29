extends Control

signal work_requested
signal reload_requested
signal account_requested
signal office_action_requested(command: String, choice: String, extra: Dictionary)

const Surfaces = preload("res://ui/theme/camp_surfaces.gd")
const UiInput = preload("res://ui/ui_input.gd")
const ROOM = preload("res://assets/pixel/workroom-day.png")
const Paper = preload("res://ui/components/paper_panel.tscn")
const Action = preload("res://ui/components/action_button.tscn")
const Chip = preload("res://ui/components/hud_chip.tscn")
const Notice = preload("res://ui/components/notice.tscn")
var scenery: TextureRect
var header: VBoxContainer
var title: Label
var title_sign: PanelContainer
var week_label: Label
var money_chip: PanelContainer
var stamina_chip: PanelContainer
var dock: PanelContainer
var clip: TextureRect
var guide: Label
var result_label: Label
var notice: PanelContainer
var work_button: Button
var reload_button: Button
var account_button: Button
var snapshot: Dictionary = {}
var outcome := ""
var pending := false
var office_button: Button
var warehouse_screen: Control
var warehouse_buttons: Dictionary = {}
var office_screen
var mailbox_button: Button
var mailbox_dialog: AcceptDialog
var mailbox_scroll: ScrollContainer
var mailbox_items: VBoxContainer

func label(value: String, font_size: int = 16, floating: bool = false) -> Label:
	var item := Label.new()
	item.text = value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", font_size)
	if floating:
		item.add_theme_color_override("font_color", Color("fff7df"))
		item.add_theme_color_override("font_shadow_color", Color("25372af0"))
		item.add_theme_constant_override("shadow_offset_x", 2)
		item.add_theme_constant_override("shadow_offset_y", 2)
	return item

func _ready() -> void:
	UiInput.ensure()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scenery = TextureRect.new()
	scenery.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scenery.stretch_mode = TextureRect.STRETCH_SCALE
	scenery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scenery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scenery)
	var shade := ColorRect.new()
	shade.color = Color(0.07, 0.12, 0.08, 0.12)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	header = VBoxContainer.new()
	header.size.x = size.x - 40
	header.add_theme_constant_override("separation", 12)
	add_child(header)
	var status_frame := PanelContainer.new()
	status_frame.add_theme_stylebox_override("panel", Surfaces.panel(Surfaces.WOOD_HUD, Vector4(10, 7, 10, 7)))
	header.add_child(status_frame)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 5)
	status_frame.add_child(top)
	week_label = label("1주 · 월요일", 16, true)
	week_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(week_label)
	money_chip = Chip.instantiate()
	stamina_chip = Chip.instantiate()
	for chip in [money_chip, stamina_chip]:
		chip.custom_minimum_size = Vector2.ZERO
		chip.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var value: Label = chip.get_node("Value")
		value.text = "0원" if chip == money_chip else "0/100"
		value.add_theme_font_size_override("font_size", 16)
		value.add_theme_color_override("font_color", Color("fff2d9"))
		value.set_meta("compact_ui_font", 16)
		top.add_child(Surfaces.icon(Surfaces.COIN if chip == money_chip else Surfaces.HEART, Vector2(16, 16)))
		top.add_child(chip)
	week_label.set_meta("compact_ui_font", 16)
	account_button = Action.instantiate()
	account_button.text = "계정"
	account_button.custom_minimum_size.x = 64
	account_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	account_button.visible = OS.has_feature("web")
	account_button.set_meta("compact_ui_font", 17)
	account_button.pressed.connect(func(): account_requested.emit())
	header.add_child(account_button)
	title_sign = PanelContainer.new()
	title_sign.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	title_sign.add_theme_stylebox_override("panel", Surfaces.panel(Surfaces.WOOD_SIGN, Vector4(13, 10, 14, 10)))
	header.add_child(title_sign)
	title = label("주말을 기다리는 월요일", 27, true)
	title.set_meta("compact_ui_font", 27)
	title_sign.add_child(title)
	dock = Paper.instantiate()
	dock.add_theme_stylebox_override("panel", Surfaces.panel(Surfaces.CLIPBOARD, Vector4(22, 26, 22, 16)))
	dock.custom_minimum_size.x = minf(520, size.x - 40)
	add_child(dock)
	clip = Surfaces.icon(Surfaces.CLIP, Vector2(112, 42))
	add_child(clip)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	dock.add_child(column)
	guide = label("평일에는 일을 마쳐 캠핑 비용을 모아요.")
	column.add_child(guide)
	result_label = label("")
	result_label.visible = false
	column.add_child(result_label)
	notice = Notice.instantiate()
	notice.visible = false
	column.add_child(notice)
	work_button = Action.instantiate()
	work_button.theme_type_variation = "PrimaryButton"
	work_button.text = "오늘 일 마치기  →"
	work_button.pressed.connect(func():
		if not pending:
			work_requested.emit())
	column.add_child(work_button)
	office_button=Action.instantiate()
	office_button.theme_type_variation="PrimaryButton"
	office_button.text="서류 검토 업무 시작"
	office_button.pressed.connect(func():
		if not pending: office_action_requested.emit("office_start","",{}))
	column.add_child(office_button)
	column.move_child(office_button,work_button.get_index())
	var warehouse_choices := HBoxContainer.new()
	warehouse_choices.add_theme_constant_override("separation", 8)
	column.add_child(warehouse_choices)
	column.move_child(warehouse_choices, office_button.get_index() + 1)
	for kind in ["stamp", "sort"]:
		var choice: Button = Action.instantiate()
		choice.text = "도장 찍기 업무 시작" if kind == "stamp" else "박스 정리 업무 시작"
		choice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		choice.size_flags_horizontal = SIZE_EXPAND_FILL
		choice.add_theme_font_size_override("font_size", 17)
		choice.set_meta("compact_ui_font", 17)
		choice.pressed.connect(func():
			if not pending: office_action_requested.emit("office_start", kind, {}))
		warehouse_choices.add_child(choice)
		warehouse_buttons[kind] = choice
	work_button.theme_type_variation=""
	reload_button = Action.instantiate()
	reload_button.text = "저장 상태 다시 확인"
	reload_button.visible = false
	reload_button.pressed.connect(func(): reload_requested.emit())
	column.add_child(reload_button)
	mailbox_button = Action.instantiate()
	mailbox_button.text = "집 택배함"
	mailbox_button.pressed.connect(func():
		mailbox_dialog.popup_centered(Vector2i(mini(390, int(size.x) - 24), 0)))
	mailbox_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	mailbox_button.set_meta("compact_ui_font", 17)
	header.add_child(mailbox_button)
	mailbox_dialog = AcceptDialog.new()
	mailbox_dialog.title = "집 택배함"
	mailbox_dialog.ok_button_text = "닫기"
	mailbox_dialog.exclusive = true
	mailbox_dialog.theme = preload("res://ui/theme/camping.tres")
	add_child(mailbox_dialog)
	mailbox_scroll = ScrollContainer.new()
	mailbox_scroll.custom_minimum_size = Vector2(260, 180)
	mailbox_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mailbox_dialog.add_child(mailbox_scroll)
	mailbox_items = VBoxContainer.new()
	mailbox_items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mailbox_scroll.add_child(mailbox_items)
	office_screen=preload("res://ui/screens/document_work.gd").new()
	office_screen.z_index=30
	add_child(office_screen)
	office_screen.visible=false
	office_screen.action_requested.connect(func(command,choice,extra): office_action_requested.emit(command,choice,extra))
	office_screen.reload_requested.connect(func(): reload_requested.emit())
	warehouse_screen = preload("res://ui/screens/warehouse_work.gd").new()
	warehouse_screen.z_index = 30
	add_child(warehouse_screen)
	warehouse_screen.hide()
	warehouse_screen.action_requested.connect(func(command, choice, extra): office_action_requested.emit(command, choice, extra))
	warehouse_screen.reload_requested.connect(func(): reload_requested.emit())
	resized.connect(fit)
	dock.minimum_size_changed.connect(func(): fit.call_deferred())
	fit()
	focus_initial.call_deferred()
	if "--capture-work" in OS.get_cmdline_user_args():
		capture.call_deferred()

func apply_state(value: Dictionary, saving: bool, message: String, check_required: bool) -> void:
	snapshot = value
	pending = saving or check_required
	var day: String = ["월", "화", "수", "목", "금"][clampi(int(value.get("day", 0)), 0, 4)]
	week_label.text = "%d주 · %s요일" % [int(value.get("week", 1)), day]
	money_chip.get_node("Value").text = "%d원" % int(value.get("money", 0))
	stamina_chip.get_node("Value").text = "%d/100" % int(value.get("stamina", 0))
	var task: Dictionary = value.get("office_task", {})
	var kind: String = task.get("mode", "document")
	guide.text = "시작한 업무를 이어서 할 수 있어요." if not task.is_empty() else "20초 동안 일하고 캠핑 비용을 모아요."
	result_label.text = outcome
	result_label.visible = not outcome.is_empty()
	notice.visible = saving or check_required
	notice.severity = 1 if check_required else 0
	notice.message = message
	work_button.disabled = pending or value.has("office_task")
	work_button.text = "저장 중…" if saving else "간단 업무로 마치기  →"
	office_button.disabled = pending or (not task.is_empty() and kind != "document")
	office_button.text = "서류 검토 이어하기" if not task.is_empty() and kind == "document" else "서류 검토 업무 시작"
	for key in warehouse_buttons:
		var button: Button = warehouse_buttons[key]
		button.disabled = pending or (not task.is_empty() and kind != key)
		var name := "도장 찍기" if key == "stamp" else "박스 정리"
		button.text = name + (" 이어하기" if not task.is_empty() and kind == key else " 업무 시작")
	var was_open: bool = office_screen.visible or warehouse_screen.visible
	var active: bool = task.get("active", false)
	office_screen.visible = active and kind == "document"
	warehouse_screen.visible = active and kind != "document"
	for button in [work_button,office_button,reload_button,account_button,mailbox_button] + warehouse_buttons.values():
		button.focus_mode = Control.FOCUS_NONE if active else Control.FOCUS_ALL
	if active:
		mailbox_dialog.hide()
		if office_screen.visible:
			office_screen.apply_state(value,saving,message,check_required)
			if not was_open: office_screen.focus_action.call_deferred()
		else:
			warehouse_screen.apply_state(value,saving,message,check_required)
			if not was_open: warehouse_screen.focus_action.call_deferred()
	elif was_open:
		var resume: Button = warehouse_buttons.get(kind, office_button)
		resume.grab_focus.call_deferred()
	reload_button.visible = check_required
	reload_button.disabled = saving
	account_button.disabled = saving
	refresh_mailbox()
	fit.call_deferred()

func refresh_mailbox() -> void:
	var parcels: Array = snapshot.get("parcel_box", [])
	var fee := int(snapshot.get("parcel_fee", 5))
	mailbox_button.text = "집 택배함 · %d개" % parcels.size()
	mailbox_button.disabled = pending or office_screen.visible or warehouse_screen.visible
	for child in mailbox_items.get_children():
		mailbox_items.remove_child(child)
		child.queue_free()
	if parcels.is_empty():
		mailbox_items.add_child(label("받을 장비가 없어요."))
	for id in parcels:
		var item_name: String = id
		for item in snapshot.get("item_catalog", []):
			if item.id == id: item_name = item.name
		var claim: Button = Action.instantiate()
		claim.text = "%s 받기 · %d원" % [item_name, fee]
		claim.disabled = mailbox_button.disabled or int(snapshot.get("money", 0)) < fee
		claim.focus_mode = Control.FOCUS_NONE if office_screen.visible or warehouse_screen.visible else Control.FOCUS_ALL
		claim.pressed.connect(func(): office_action_requested.emit("claim_parcel", id, {}))
		mailbox_items.add_child(claim)
	if not parcels.is_empty() and int(snapshot.get("money", 0)) < fee:
		mailbox_items.add_child(label("소지금이 부족해요. 장비는 계속 보관돼요."))

func focus_initial() -> void:
	if office_screen.visible: office_screen.focus_action()
	elif warehouse_screen.visible: warehouse_screen.focus_action()
	else: work_button.grab_focus()

func show_result(before: Dictionary, after: Dictionary) -> void:
	office_screen.visible=false
	warehouse_screen.hide()
	office_button.disabled=true
	for button in warehouse_buttons.values(): button.disabled = true
	var day: String = ["월", "화", "수", "목", "금"][clampi(int(before.get("day", 0)), 0, 4)]
	var earned := int(after.get("money", 0)) - int(before.get("money", 0))
	var spent := int(before.get("stamina", 0)) - int(after.get("stamina", 0))
	guide.text = "오늘도 수고했어요."
	money_chip.get_node("Value").text = "%d원" % int(after.get("money", 0))
	stamina_chip.get_node("Value").text = "%d/100" % int(after.get("stamina", 0))
	outcome = "%s요일 수입  %+d원 · 체력  -%d" % [day, earned, spent]
	result_label.text = outcome
	result_label.visible = true
	work_button.disabled = true
	work_button.text = "오늘도 수고했어요"
	fit.call_deferred()

func fit() -> void:
	if dock == null:
		return
	var metrics = preload("res://ui/ui_metrics.gd")
	metrics.apply(header, size.x <= 960)
	metrics.apply(dock, size.x <= 960)
	var narrow := size.x < 760
	var short_landscape := size.y < 520 and size.x >= 650
	var margin := 20.0 if narrow else 36.0
	var day: String = ["월", "화", "수", "목", "금"][clampi(int(snapshot.get("day", 0)), 0, 4)]
	title.text = "주말을 기다리는\n%s요일" % day if narrow else "주말을 기다리는 %s요일" % day
	header.position = Vector2(margin, margin)
	var header_width := size.x * .43 - margin if short_landscape else size.x - margin * 2
	title_sign.custom_minimum_size.x = minf(270, header_width)
	header.size = Vector2(header_width, 0)
	var width := minf(520, size.x * .54 - margin if short_landscape else size.x - margin * 2)
	dock.custom_minimum_size.x = width
	dock.size = Vector2(width, 0)
	dock.position = Vector2(floorf((size.x - width) / 2), maxf(header.position.y + header.size.y + 24, size.y - dock.size.y - margin))
	if short_landscape:
		dock.position = Vector2(size.x - width - margin, maxf(margin + 21, size.y - dock.size.y - margin))
	clip.size = Vector2(112, 42)
	clip.position = dock.position + Vector2((width - clip.size.x) * .5, -24)
	var factor := maxf(size.x / ROOM.get_width(), size.y / ROOM.get_height())
	var source_size := size / factor
	var crop := AtlasTexture.new()
	crop.atlas = ROOM
	crop.region = Rect2((Vector2(ROOM.get_size()) - source_size) * Vector2(0.78 if narrow else 0.5, 0.5), source_size)
	scenery.texture = crop

func capture() -> void:
	apply_state({"week": 1, "day": 0, "money": 80, "stamina": 80, "character_id": "male"}, false, "", false)
	for frame in range(16):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var target := "/tmp/cp-first-week.png"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-output="):
			target = argument.trim_prefix("--capture-output=")
	get_viewport().get_texture().get_image().save_png(target)
	print("Work screen capture: ", size)
	get_tree().quit()
