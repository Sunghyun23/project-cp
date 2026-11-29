extends Control

signal action_requested(command: String, choice: String, extra: Dictionary)
signal reload_requested

const Surfaces = preload("res://ui/theme/camp_surfaces.gd")
const Action = preload("res://ui/components/action_button.tscn")
const SHAPES := ["circle", "square", "triangle", "star"]
const ROOM = preload("res://assets/pixel/workroom-day.png")
const STAMP_LABELS := ["동그라미", "네모", "세모", "별"]
const INKS := [Color("365943"), Color("805331"), Color("832d30"), Color("816323")]
const CORRECT_INK := Color("29604a")
const WRONG_INK := Color("962c2e")
const PENDING_INK := Color("926029")
const IMPACT_MS := 360.0
const SAVED_ITEM_ART := {"soap": "scissors", "tape": "clipboard"}
const ITEM_COLORS := {
	"book": Color("aa546b"), "mug": Color("81b2c5"), "pencil": Color("efc56b"),
	"scissors": Color("d5654f"), "clipboard": Color("a77a4e"), "sock": Color("ac9ccd"),
}

var state: Dictionary = {}
var mode := "stamp"
var waiting := false
var clock := 0.0
var server_clock := 0.0
var selected := Vector2i(-1, -1)
var next_destination := -1
var moving_from := Vector2i(-1, -1)
var moving_to := -1
var status: Label
var wallet: Label
var stamina: Label
var hint: Label
var pad: HBoxContainer
var pad_frame: Panel
var clip: TextureRect
var footer: PanelContainer
var progress: Label
var belt_y := 0.0
var pause_button: Button
var result: PanelContainer
var summary: Label
var finish_button: Button
var reload_button: Button
var board := Rect2()
var header: PanelContainer
var pressed_parcel := -1
var pressed_shape := -1
var impact_start := -1000
var stamp_sound: AudioStreamPlayer
var resumed := false
var item_sprites: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stamp_sound = AudioStreamPlayer.new()
	stamp_sound.stream = preload("res://assets/audio/office-stamp.wav")
	stamp_sound.volume_db = -14
	add_child(stamp_sound)
	prepare_item_sprites()
	header = PanelContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_stylebox_override("panel", Surfaces.panel(Surfaces.WOOD_HUD, Vector4(14, 8, 12, 8)))
	add_child(header)
	var line := HBoxContainer.new()
	header.add_child(line)
	status = Label.new()
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	status.add_theme_font_size_override("font_size", 15)
	status.add_theme_color_override("font_color", Color("fff2dc"))
	line.add_child(status)
	for texture in [Surfaces.COIN, Surfaces.HEART]:
		line.add_child(Surfaces.icon(texture, Vector2(14, 14)))
		var value := Label.new()
		value.add_theme_color_override("font_color", Color("fff2dc"))
		line.add_child(value)
		if texture == Surfaces.COIN: wallet = value
		else: stamina = value
	hint = Label.new()
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color("402b20"))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	pad_frame = Panel.new()
	pad_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad_frame.add_theme_stylebox_override("panel", Surfaces.panel(Surfaces.CLIPBOARD))
	add_child(pad_frame)
	move_child(pad_frame, hint.get_index())
	clip = Surfaces.icon(Surfaces.CLIP, Vector2(72, 29))
	add_child(clip)
	pad = HBoxContainer.new()
	pad.add_theme_constant_override("separation", 5)
	add_child(pad)
	pad.draw.connect(draw_stamps)
	for i in [0, 1, 3, 2]:
		var stamp := make_button(pad, "", 32)
		stamp.custom_minimum_size.x = 0
		stamp.flat = true
		for style in ["normal", "hover", "pressed", "disabled"]:
			stamp.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		stamp.accessibility_name = STAMP_LABELS[i] + " 도장"
		stamp.set_meta("shape", i)
		stamp.size_flags_horizontal = SIZE_EXPAND_FILL
		stamp.pressed.connect(stamp_parcel.bind(i))
		stamp.mouse_entered.connect(pad.queue_redraw)
		stamp.mouse_exited.connect(pad.queue_redraw)
		stamp.button_down.connect(pad.queue_redraw)
		stamp.button_up.connect(pad.queue_redraw)
	footer = PanelContainer.new()
	footer.add_theme_stylebox_override("panel", Surfaces.panel(Surfaces.WOOD_DOCK, Vector4(12, 4, 12, 4)))
	add_child(footer)
	var footer_line := HBoxContainer.new()
	footer.add_child(footer_line)
	pause_button = make_button(footer_line, "업무 나가기", 32)
	pause_button.custom_minimum_size.x = 102
	pause_button.pressed.connect(func(): send("office_pause"))
	progress = Label.new()
	progress.size_flags_horizontal = SIZE_EXPAND_FILL
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	progress.add_theme_color_override("font_color", Color("fff2dc"))
	footer_line.add_child(progress)
	result = PanelContainer.new()
	result.add_theme_stylebox_override("panel", Surfaces.panel(Surfaces.CLIPBOARD, Vector4(19, 19, 19, 19)))
	add_child(result)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	result.add_child(column)
	summary = Label.new()
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.add_theme_font_size_override("font_size", 20)
	column.add_child(summary)
	finish_button = make_button(column, "퇴근하기", 52)
	finish_button.theme_type_variation = "PrimaryButton"
	finish_button.pressed.connect(func(): send("office_finish"))
	reload_button = make_button(column, "저장 상태 다시 확인", 48)
	reload_button.pressed.connect(func(): reload_requested.emit())
	result.hide()
	result.minimum_size_changed.connect(fit_result, CONNECT_DEFERRED)
	resized.connect(fit)
	fit()

func make_button(parent: Control, caption: String, height: float) -> Button:
	var button: Button = Action.instantiate()
	button.text = caption
	button.custom_minimum_size.y = height
	button.add_theme_font_size_override("font_size", 15)
	parent.add_child(button)
	return button

func apply_state(value: Dictionary, saving: bool, message: String, must_check: bool) -> void:
	var next_mode: String = value.get("office_task", {}).get("mode", "stamp")
	server_clock = 20000.0 - float(value.get("office_remaining_ms", 20000))
	var new_shift: bool = state.get("week") != value.get("week") or state.get("day") != value.get("day")
	if not resumed or mode != next_mode or new_shift:
		clock = server_clock
		selected = Vector2i(-1, -1)
		pressed_parcel = -1
		pressed_shape = -1
		impact_start = -1000
		next_destination = -1
	else:
		clock = clampf(clock, server_clock, server_clock + 1250)
	resumed = true
	mode = next_mode
	state = value
	waiting = saving or must_check
	if not waiting or must_check:
		moving_from = Vector2i(-1, -1)
		moving_to = -1
	var done := server_clock >= 20000.0
	var task: Dictionary = state.get("office_task", {})
	var total := int(state.get("office_pay", 0))
	var processed := int(task.get("index", 0))
	var feedback: String = task.get("feedback", "")
	hint.text = message if must_check else "저장 중…" if saving else feedback
	if hint.text.is_empty():
		hint.text = "맞는 모양의 도장을 타이밍에 맞춰 누르세요!" if mode == "stamp" else "같은 소품 3개를 한 상자에 모으세요."
	progress.text = "%d점 · %d / %d건 완료" % [total, processed, state.get("warehouse_parcels", []).size()] if mode == "stamp" else "%d박스 완료 · %d점" % [processed, total]
	pad.visible = mode == "stamp" and not done
	pad_frame.visible = not done
	clip.visible = pad.visible
	hint.visible = not done
	footer.visible = not done
	for button in pad.get_children(): button.disabled = waiting or done
	pause_button.disabled = waiting or done
	summary.autowrap_mode = TextServer.AUTOWRAP_OFF if done else TextServer.AUTOWRAP_WORD_SMART
	summary.text = "업무 시간이 끝났어요\n\n획득 %d점 · %s\n오늘 수입 +%d원" % [total, ("처리 %d건" if mode == "stamp" else "완성 %d박스") % processed, total] if done else message
	finish_button.visible = done
	finish_button.disabled = waiting
	reload_button.visible = must_check
	result.visible = done or must_check
	if mode == "sort" and selected.x >= 0:
		var boxes: Array = state.get("warehouse_boxes", [])
		if selected.x >= boxes.size() or is_sealed(boxes[selected.x]) or boxes[selected.x][selected.y] == "":
			selected = Vector2i(-1, -1)
	if done or must_check:
		next_destination = -1
	elif not waiting and next_destination >= 0:
		flush_sort_move.call_deferred()
	fit()
	queue_redraw()

func focus_action() -> void:
	if not visible: return
	if reload_button.visible: reload_button.grab_focus()
	elif finish_button.visible: finish_button.grab_focus()
	elif mode == "sort": pause_button.grab_focus()

func send(command: String, choice := "", extra := {}) -> void:
	if waiting: return
	waiting = true
	for button in pad.get_children(): button.disabled = true
	action_requested.emit(command, choice, extra)

func _process(delta: float) -> void:
	if not visible or state.is_empty(): return
	var active := not bool(JavaScriptBridge.eval("document.hidden")) if OS.has_feature("web") else DisplayServer.window_is_focused()
	if active:
		clock = minf(minf(clock + delta * 1000.0, 20000.0), server_clock + 1900.0)
	var day: String = ["월", "화", "수", "목", "금"][clampi(int(state.get("day", 0)), 0, 4)]
	if mode == "stamp" and impact_age() < 1.1: pad.queue_redraw()
	status.text = "%d주 · %s요일 · %d초" % [int(state.get("week", 1)), day, ceili((20000.0 - clock) / 1000.0)]
	wallet.text = "%d원" % int(state.get("money", 0))
	stamina.text = "%d/100" % int(state.get("stamina", 0))
	queue_redraw()

func fit() -> void:
	if header == null: return
	var margin := 14.0 if size.x >= 360 else 9.0
	var lane_width := maxf(1, size.x - margin * 2)
	header.position = Vector2(margin, 12)
	header.size = Vector2(lane_width, 42)
	for label in [status, wallet, stamina]:
		label.add_theme_font_size_override("font_size", 13 if size.x < 370 else 15)
	footer.position = Vector2(margin, size.y - 58)
	footer.size = Vector2(lane_width, 46)
	var panel_width := minf(570, lane_width)
	var panel_height := clampf(size.y * .28, 102, 232) if mode == "stamp" else 32.0
	pad_frame.position = Vector2(floorf((size.x - panel_width) / 2), footer.position.y - panel_height - 9)
	pad_frame.size = Vector2(panel_width, panel_height)
	clip.position = pad_frame.position + Vector2(floorf((panel_width - 72) / 2), -16)
	clip.size = Vector2(72, 29)
	hint.position = pad_frame.position + Vector2(10, 13 if mode == "stamp" else 0)
	hint.size = Vector2(maxf(1, panel_width - 20), 30)
	hint.add_theme_font_size_override("font_size", 13 if size.x < 370 else 15)
	pad.position = pad_frame.position + Vector2(13, 48)
	pad.size = Vector2(maxf(1, panel_width - 26), maxf(32, panel_height - 55))
	pad.queue_redraw()
	belt_y = lerpf(67, pad_frame.position.y - 12, .66)
	board = Rect2(margin, 60, lane_width, maxf(1, pad_frame.position.y - 64))
	fit_result()

func fit_result() -> void:
	if not result.visible: return
	var width := minf(380, size.x - 24)
	summary.custom_minimum_size.x = maxf(1, width - 38)
	result.size = Vector2(width, 0)
	result.position = ((size - result.size) * .5).floor()

func stamp_parcel(shape_index: int) -> void:
	if waiting or clock >= 20000: return
	var parcel := nearest_parcel()
	pressed_shape = shape_index
	impact_start = Time.get_ticks_msec()
	if parcel.is_empty():
		pressed_parcel = -1
		hint.text = "상자가 중앙에 올 때 눌러 주세요."
		return
	pressed_parcel = int(parcel.id)
	stamp_sound.play()
	send("office_stamp", SHAPES[shape_index], {"parcel_id": pressed_parcel})

func impact_age() -> float:
	return (Time.get_ticks_msec() - impact_start) / IMPACT_MS

func nearest_parcel() -> Dictionary:
	var closest := {}
	var distance := 720.0
	var marks: Dictionary = state.get("warehouse_marks", {})
	for parcel: Dictionary in state.get("warehouse_parcels", []):
		var candidate := absf(float(parcel.center_ms) - clock)
		if candidate < distance and not marks.has(str(int(parcel.id))):
			closest = parcel
			distance = candidate
	return closest

func _input(event: InputEvent) -> void:
	if not visible or mode != "sort" or result.visible: return
	var touch := event is InputEventScreenTouch
	var mouse: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if not (touch or mouse) or not event.pressed: return
	var point: Vector2 = get_global_transform().affine_inverse() * event.position
	if not board.has_point(point): return
	get_viewport().set_input_as_handled()
	if mouse and event.device == InputEvent.DEVICE_ID_EMULATION: return
	var cell := sort_cell_size()
	var grid := Vector2i((point - board.position) / cell)
	var index := grid.y * 3 + grid.x
	var local_x := point.x - box_rect(index).position.x
	var slot := clampi(int(local_x / (box_rect(index).size.x / 3)), 0, 2)
	tap_box(index, slot)

func tap_box(index: int, slot: int) -> void:
	var boxes: Array = state.get("warehouse_boxes", [])
	if index >= boxes.size() or index == moving_to: return
	var box: Array = boxes[index]
	if is_sealed(box): return
	if selected.x >= 0 and selected.x != index and box.has(""):
		next_destination = index
		flush_sort_move()
	elif not str(box[slot]).is_empty() and Vector2i(index, slot) != moving_from:
		var next := Vector2i(index, slot)
		selected = next if next != selected else Vector2i(-1, -1)
		next_destination = -1
	elif selected.x == index:
		selected = Vector2i(-1, -1)
		next_destination = -1
	queue_redraw()

func flush_sort_move() -> void:
	if waiting or not visible or result.visible or mode != "sort": return
	var target := next_destination
	next_destination = -1
	var boxes: Array = state.get("warehouse_boxes", [])
	if selected.x < 0 or target < 0 or target >= boxes.size() or not boxes[target].has(""): return
	moving_from = selected
	moving_to = target
	selected = Vector2i(-1, -1)
	send("office_sort", str(boxes[moving_from.x][moving_from.y]), {"from": moving_from.x, "slot": moving_from.y, "to": target})

func is_sealed(box: Array) -> bool:
	return box[0] != "" and box[0] == box[1] and box[0] == box[2]

func _draw() -> void:
	var screen := Rect2(Vector2.ZERO, size)
	draw_rect(screen, Color("234833"))
	var interior := screen.grow(-8)
	if mode == "stamp":
		draw_rect(interior, Color("203832"))
		for y in range(12, int(interior.end.y), 32):
			draw_rect(Rect2(interior.position.x, y, interior.size.x, 2), Color("2c4940"))
	else:
		var source_size := interior.size / maxf(interior.size.x / ROOM.get_width(), interior.size.y / ROOM.get_height())
		var source := Rect2((Vector2(ROOM.get_size()) - source_size) * Vector2(.83, .5), source_size)
		draw_texture_rect_region(ROOM, interior, source, Color("776557"))
	draw_rect(interior, Color("2b231c"), false, 3)
	if state.is_empty(): return
	if mode == "stamp": draw_belt()
	else: draw_boxes()
	if result != null and result.visible:
		draw_rect(screen, Color("101c19a8"))

func draw_belt() -> void:
	var unit := clampf(size.y / 700, .5, 1.0)
	var belt := Rect2(10, belt_y, size.x - 20, 60 * unit)
	draw_rect(belt.grow(2), Color("1e2229"))
	draw_rect(belt, Color("475562"))
	draw_rect(Rect2(10, belt_y + 3 * unit, belt.size.x, 3 * unit), Color("8696a0"))
	var speed := .09 if clock < 7000 else .13 if clock < 14000 else .19
	for x in range(10, int(size.x) - 28, 20):
		var at := x + fposmod(clock * speed, 20.0)
		draw_line(Vector2(at, belt_y + 7 * unit), Vector2(at - 7, belt_y + 28 * unit), Color("27333e"), 2)
	draw_rect(Rect2(10, belt_y + 30 * unit, belt.size.x, 30 * unit), Color("28333f"))
	draw_rect(Rect2(10, belt_y + 30 * unit, belt.size.x, 4 * unit), Color("a0aab0"))
	draw_rect(Rect2(10, belt.end.y - 4 * unit, belt.size.x, 4 * unit), Color("748491"))
	for x in range(22, int(size.x) - 15, 27):
		var hub := Vector2(x, belt_y + 46 * unit)
		var roller := Rect2(hub - Vector2.ONE * 8 * unit, Vector2.ONE * 16 * unit)
		bevel(roller, Color("758692"), Color("27313a"), unit * 5)
		bevel(Rect2(hub - Vector2.ONE * 3 * unit, Vector2.ONE * 6 * unit), Color("475763"), Color("34434e"), unit * 2)
	var marks: Dictionary = state.get("warehouse_marks", {})
	var stamps: Dictionary = state.get("warehouse_stamps", {})
	var guide := Rect2()
	var guide_distance := INF
	var age := impact_age()
	for parcel: Dictionary in state.get("warehouse_parcels", []):
		var time := float(parcel.center_ms)
		var travel := 2700.0 if time < 7000 else 2030.0 if time < 14000 else 1500.0
		var x := size.x * (.5 + (clock - time) / travel * .53)
		var shape := maxi(0, SHAPES.find(parcel.shape))
		var target := carton_rect(size.x * .5, shape, unit)
		var distance := absf(clock - time)
		if int(parcel.id) < 3 and distance < guide_distance:
			guide = carton_face(target)
			guide_distance = distance
		if x < -60 or x > size.x + 60: continue
		var rect := carton_rect(x, shape, unit)
		var face := carton_face(rect)
		var key := str(int(parcel.id))
		var score := int(marks.get(key, 0))
		var stamped_shape := SHAPES.find(stamps.get(key, ""))
		var impact := int(parcel.id) == pressed_parcel and age < 1.0
		if score == 2: stamped_shape = shape
		if stamped_shape < 0 and impact and waiting:
			stamped_shape = pressed_shape
		draw_carton(rect)
		if stamped_shape < 0:
			draw_symbol(shape, face.get_center(), 25 * unit, INKS[shape])
			continue
		var ink := CORRECT_INK if score == 2 else WRONG_INK if score == 1 else PENDING_INK
		draw_filled_symbol(stamped_shape, face.get_center(), 25 * unit, ink)
		if score > 0:
			var caption := "✓ +2" if score == 2 else "× +1"
			draw_string(ThemeDB.fallback_font, rect.position + Vector2(4, -7), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("c5ffd8") if score == 2 else Color("ffc0b3"))
		if impact:
			draw_stamp_impact(face.get_center(), unit, age, ink)
	if clock < 6660.0 and guide.has_area():
		draw_hit_guide(guide)

func carton_rect(x: float, shape: int, unit: float) -> Rect2:
	var extent := Vector2(60 + shape * 4, 43 + (shape % 2) * 8) * unit
	return Rect2(Vector2(x - extent.x * .41, belt_y + 24 * unit - extent.y), extent)

func carton_face(rect: Rect2) -> Rect2:
	return Rect2(rect.position + Vector2(0, rect.size.y * .32), rect.size * Vector2(.82, .68))

func draw_hit_guide(face: Rect2) -> void:
	for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var corner := (face.get_center() + side * face.size / 2).round()
		var horizontal := corner - Vector2(side.x * 8, 0)
		var vertical := corner - Vector2(0, side.y * 8)
		draw_polyline(PackedVector2Array([horizontal, corner, vertical]), Color("4c321f"), 4)
		draw_polyline(PackedVector2Array([horizontal, corner, vertical]), Color("fff0b4"), 2)

func draw_stamp_impact(center: Vector2, unit: float, age: float, ink: Color) -> void:
	var spark := ink.lightened(.62)
	spark.a = 1.0 - age
	for direction: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var point := (center + direction * (10 + 14 * age) * unit).round()
		draw_rect(Rect2(point, Vector2.ONE * maxf(2, 4 * unit)), spark)


func bevel(rect: Rect2, color: Color, outline: Color, step: float, canvas: CanvasItem = self) -> void:
	var points := PackedVector2Array([
		rect.position + Vector2(step, 0), Vector2(rect.end.x - step, rect.position.y),
		Vector2(rect.end.x, rect.position.y + step), Vector2(rect.end.x, rect.end.y - step),
		rect.end - Vector2(step, 0), Vector2(rect.position.x + step, rect.end.y),
		Vector2(rect.position.x, rect.end.y - step), rect.position + Vector2(0, step),
	])
	canvas.draw_colored_polygon(points, color)
	points.append(points[0])
	canvas.draw_polyline(points, outline, maxf(1, step * .72))

func draw_carton(rect: Rect2) -> void:
	var origin := rect.position
	var w := rect.size.x
	var h := rect.size.y
	var a := origin + Vector2(0, h * .32)
	var b := origin + Vector2(w * .82, h * .32)
	var c := origin + Vector2(w, 0)
	var d := origin + Vector2(w * .18, 0)
	var side_bottom := origin + Vector2(w, h * .75)
	var front_corner := origin + Vector2(w * .82, h)
	var edge := Color("63402e")
	draw_colored_polygon(PackedVector2Array([a,b,c,d]), Color("ecc38a"))
	draw_colored_polygon(PackedVector2Array([b,c,side_bottom,front_corner]), Color("a46d49"))
	draw_rect(Rect2(a, Vector2(w * .82, h * .68)), Color("cb9868"))
	draw_polyline(PackedVector2Array([a,d,c,side_bottom,front_corner,origin + Vector2(0,h),a,b,c]), edge, 2)
	draw_line(b, front_corner, edge, 2)
	draw_line(a + Vector2(2, 2), b + Vector2(-2, 2), Color("efbd83"), 2)
	draw_colored_polygon(PackedVector2Array([a + Vector2(w*.34, 4), a + Vector2(w*.48, 4), d + Vector2(w*.48, 0), d + Vector2(w*.34, 0)]), Color("f7e3b3"))
	draw_rect(Rect2(origin + Vector2(w*.08,h*.79), Vector2(w*.18,h*.13)), Color("f7e7c5"))
	draw_line(origin + Vector2(w*.10,h*.84), origin + Vector2(w*.23,h*.84), Color("95694c"), 1)

func draw_symbol(shape: int, center: Vector2, extent: float, color: Color, canvas: CanvasItem = self) -> void:
	var points := symbol_points(shape, center, extent)
	points.append(points[0])
	canvas.draw_polyline(points, color, maxf(2, floorf(extent / 8)))

func draw_filled_symbol(shape: int, center: Vector2, extent: float, color: Color) -> void:
	var points := symbol_points(shape, center, extent)
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, color.darkened(.25), 2)

func symbol_points(shape: int, center: Vector2, extent: float) -> PackedVector2Array:
	var vertices: int = [12, 4, 3, 10][shape]
	var radius := extent * .5 * (1.27 if shape == 1 else 1.0)
	var start := -PI / 2 + (PI / 4 if shape == 1 else 0.0)
	var points := PackedVector2Array()
	for vertex in range(vertices):
		var angle := start + TAU * vertex / vertices
		var length := radius * (.47 if shape == 3 and vertex % 2 == 1 else 1.0)
		points.append((center + Vector2.from_angle(angle) * length).round())
	return points

func sort_cell_size() -> Vector2:
	var boxes: Array = state.get("warehouse_boxes", [])
	var rows := ceili(boxes.size() / 3.0) if not boxes.is_empty() else 6
	return board.size / Vector2(3, rows)

func box_rect(index: int) -> Rect2:
	var cell := sort_cell_size()
	return Rect2(board.position + Vector2(index % 3, index / 3) * cell, cell).grow(-3)

func draw_boxes() -> void:
	var boxes: Array = state.get("warehouse_boxes", [])
	draw_rect(board.grow(2), Color("302016"))
	draw_rect(board, Color("563725"))
	for i in range(boxes.size()):
		var box: Array = boxes[i]
		var outer := box_rect(i)
		var lip := clampf(outer.size.y * .14, 2, 8)
		draw_rect(Rect2(outer.position + Vector2(-2, -1), Vector2(outer.size.x + 4, 2)), Color("93633f"))
		draw_rect(Rect2(outer.position + Vector2(-2, outer.size.y - 1), Vector2(outer.size.x + 4, 4)), Color("2b1c15"))
		bevel(outer, Color("b68455"), Color("39271e"), 3)
		if is_sealed(box):
			draw_rect(outer.grow(-3), Color("c59360"))
			draw_rect(Rect2(outer.position + Vector2(3, 3), Vector2(outer.size.x - 6, lip)), Color("dfb27b"))
			draw_rect(Rect2(outer.get_center().x - 7, outer.position.y + 2, 14, outer.size.y - 4), Color("ecd4a0"))
			draw_rect(Rect2(outer.position + Vector2(7, outer.size.y - lip - 4), Vector2(12, lip)), Color("f3ddab"))
			continue
		var slot_width := outer.size.x / 3.0
		for slot in range(3):
			var area := Rect2(outer.position + Vector2(slot * slot_width + 3, lip), Vector2(slot_width - 6, outer.size.y - lip * 2))
			draw_rect(area, Color("503321") if box[slot] != "" else Color("6c4a31"))
			var floor_y := area.position.y + area.size.y * .65
			draw_colored_polygon(PackedVector2Array([
				Vector2(area.position.x + 5, floor_y), Vector2(area.end.x - 5, floor_y),
				area.end, Vector2(area.position.x, area.end.y),
			]), Color("99704b"))
			draw_line(area.position, Vector2(area.position.x + 5, floor_y), Color("9b744e"), 2)
			draw_line(Vector2(area.end.x, area.position.y), Vector2(area.end.x - 5, floor_y), Color("422b20"), 2)
			if box[slot] != "": draw_item(str(box[slot]), area.get_center(), minf(area.size.x, area.size.y))
			if selected == Vector2i(i, slot):
				draw_rect(area.grow(1), Color("ffe3a0"), false, 2)
		draw_rect(Rect2(outer.position + Vector2(3, outer.size.y - lip), Vector2(outer.size.x - 6, lip - 2)), Color("d9a570"))

func draw_item(id: String, center: Vector2, extent: float) -> void:
	var sprite: Texture2D = item_sprites.get(SAVED_ITEM_ART.get(id, id))
	if sprite == null: return
	var dimensions := (Vector2(sprite.get_size()) * maxf(1.0, extent / 16.0)).floor()
	var origin := (center - dimensions / 2).floor()
	draw_rect(Rect2(center.x - dimensions.x * .34, center.y + dimensions.y * .33, dimensions.x * .68, 3), Color("33271e68"))
	draw_texture_rect(sprite, Rect2(origin, dimensions), false)

func prepare_item_sprites() -> void:
	for id: String in ITEM_PIXELS:
		var pixels: Array = ITEM_PIXELS[id]
		var sprite := Image.create_empty(16, pixels.size(), false, Image.FORMAT_RGBA8)
		var color: Color = ITEM_COLORS[id]
		var palette := {"x": Color("322721"), "d": color.darkened(.36), "c": color, "h": color.lightened(.31), "p": Color("f7e5bc"), "s": Color("b6a796"), "l": color.lightened(.63), "m": color.darkened(.17),
			"e": Color("ed8f99"), "g": Color("f4bc60"), "b": Color("738c9a"), "w": Color("ffefd5")}
		for y in range(pixels.size()):
			for x in range(pixels[y].length()):
				var key: String = pixels[y][x]
				if key != ".":
					sprite.set_pixel(x, y, palette[key])
		item_sprites[id] = ImageTexture.create_from_image(sprite)

const ITEM_PIXELS := {
	"book": [
		"................", "....xxxxxxxx....", "...xhhhhhhhxdx..", "..xlhccccccxddx.",
		"..xlhcgggccxddx.", "..xlhcgwgccxddx.", "..xlhcgggccxddx.", "..xlhccccccxddx.",
		"..xlhccccccxddx.", "..xlhccccccxddx.", "..xlhcccccwxddx.", "..xhhcccccwxddx.",
		"...xxhhwwpsxdx..", "....xxppsxxx....", "......xggx......", ".......xx.......",
	],
	"mug": [
		"................", "....xxxxxxx.....", "..xxhhhhhhcxx...", ".xlhccmmmcdhx...",
		".xhdxxxxxxdhx...", ".xhcccccccddxxx.", ".xhlhcccccddxhcx", ".xhlhcccccddx.cx",
		".xhlhcccccddx.dx", ".xhlccccccddxdcx", ".xhccccccmddxdx.", ".xhcccccmmddxx..",
		"..xdmmmmdddx....", "...xxddddxx.....", ".....xxxx.......", "................",
	],
	"pencil": [
		".......xxxx.....", "......xeeedx....", "......xweedx....", "......xsbssx....",
		"......xbbbsx....", "......xgggdx....", "......xlgcdx....", "......xlgcdx....",
		"......xlgcdx....", "......xlgcdx....", "......xlgcdx....", "......xlgcdx....",
		"......xppsdx....", ".......xpsx.....", ".......xxx......", "........x.......",
	],
	"scissors": [
		"................", "....xx....xx....", "....xwx..xwx....", "....xsb..bsx....",
		".....xsbbsx.....", ".....xsbbsx.....", "......xssx......", "......xwx.......",
		".....xhcchx.....", "..xxxhxxxxhxxx..", ".xhccxd..dxcccx.", ".xh..cx..xc..dx.",
		".xc..cx..xc..dx.", "..xhhx....xddx..", "...xx......xx...", "................",
	],
	"clipboard": [
		"................", "......xxxx......", ".....xbssbx.....", "..xxxbswwsbxxx..",
		"..xhxxbbbbxxdx..", "..xhwwwwwwwwdx..", "..xhwwsswwwwdx..", "..xhwswwsswwdx..",
		"..xhwwwwwwwwdx..", "..xhwspssswwdx..", "..xhwwwwwwwwdx..", "..xhwspsswwwdx..",
		"..xhwwwwwwwwdx..", "..xhcccccccddx..", "...xxxxxxxxxx...", "................",
	],
	"sock": [
		"................", "....xxxxxxxx....", "....xlhhhhcx....", "....xpppppsx....",
		"....xhccccdx....", "....xhlcccdx....", "....xhlcccdx....", "....xhcccmdx....",
		"...xxhcccmdx....", "..xlhhcccmddx...", ".xlhhccccmddx...", ".xhhccccmmddx...",
		".xmdcmmmddddx...", "..xxxxxxxxxx....", "................", "................",
	],
}

func draw_stamps() -> void:
	for button: Button in pad.get_children():
		var shape: int = button.get_meta("shape")
		var extent := minf(button.size.x - 6, button.size.y * .74)
		var unit := maxf(.94, floorf(extent / 21 * 2) / 2)
		var center := (button.position + Vector2(button.size.x * .5, button.size.y * .5 + unit)).floor()
		if button.button_pressed: center.y += 2 * unit
		elif shape == pressed_shape:
			center.y += roundf(maxf(0.0, 1.0 - impact_age() * 3.0) * 4 * unit)
		var base := Rect2(center + Vector2(-10, -1) * unit, Vector2(20, 11) * unit)
		var ink: Color = INKS[shape]
		if button.is_hovered() and not button.disabled: ink = ink.lightened(.12)
		bevel(Rect2(base.position + Vector2(0, 2 * unit), base.size), ink.darkened(.45), Color("2b201b"), unit * 2, pad)
		bevel(base, ink, Color("2b201b"), unit * 2, pad)
		bevel(base.grow(-unit * 1.1), ink, ink.lightened(.34), unit, pad)
		draw_symbol(shape, base.get_center() + Vector2(0, unit), 6 * unit, Color("ffdfa0"), pad)
		var collar := Rect2(center + Vector2(-3.5, -3) * unit, Vector2(7, 4) * unit)
		bevel(collar, Color("925a38"), Color("3e271e"), unit, pad)
		var handle := Rect2(center + Vector2(-2.4, -11) * unit, Vector2(4.8, 11.5) * unit)
		bevel(handle, Color("af754d"), Color("40271e"), unit, pad)
		pad.draw_rect(Rect2(handle.position + Vector2(1,3) * unit, Vector2(unit, 7 * unit)), Color("c98c59"))
		bevel(Rect2(center + Vector2(-4, -13) * unit, Vector2(8, 7) * unit), Color("a76c45"), Color("40271e"), unit * 2, pad)
		bevel(Rect2(center + Vector2(-2.8, -12) * unit, Vector2(5.6, 3) * unit), Color("bc8256"), Color("dfac76"), unit, pad)
