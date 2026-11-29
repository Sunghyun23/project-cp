extends Control

signal activated
signal drag_requested(id: String, point: Vector2, pointer: int, grab_cell: Vector2i)

const Assets=preload("res://ui/components/mvp_assets.gd")
var item_id := ""
var item_rotated := false
var packing_angle := 0
var can_drag := true
var footprint_cells: Array = []
var caption := ""
var packed := false
var upgraded := false
var disabled := false
var pointer := -2
var press_at := Vector2.ZERO
var dragging := false

func _ready() -> void:
	focus_mode=Control.FOCUS_ALL
	mouse_filter=Control.MOUSE_FILTER_STOP
	var title:=Label.new()
	title.text=caption.replace("라면 재료","라면").replace("방수 겉옷","우비")
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.position=Vector2(0,78)
	title.size=Vector2(custom_minimum_size.x,26)
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(title)

func _draw() -> void:
	draw_style_box(get_theme_stylebox("disabled" if disabled else "normal","Button"),Rect2(Vector2.ZERO,size))
	if has_focus(): draw_style_box(get_theme_stylebox("focus","Button"),Rect2(Vector2.ZERO,size))
	var ink := Assets.cargo_color(item_id)
	var border := Rect2(Vector2(2, 2), size - Vector2(4, 4))
	draw_rect(border, ink, false, 3)
	if packed:
		draw_rect(Rect2(Vector2(4, 4), Vector2(28, 22)), ink.darkened(.30))
		draw_string(get_theme_default_font(),Vector2(6,20),"✓",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("fff7df"))
	var texture:=Assets.item_texture(item_id, upgraded)
	if texture: draw_texture_rect(texture,Rect2(Vector2((size.x-44)/2,2),Vector2(44,44)),false)
	else: draw_string(get_theme_default_font(),Vector2(20,36),"우비" if item_id == "rainwear" else "음식",HORIZONTAL_ALIGNMENT_LEFT,-1,18)
	var shape: Array=[]
	for cell in footprint_cells:
		shape.append(Vector2i(cell[0],cell[1]))
	for turn in range(packing_angle/90):
		var height:=0
		for cell in shape: height=maxi(height,cell.y+1)
		shape=shape.map(func(cell): return Vector2i(height-1-cell.y,cell.x))
	var extent:=Vector2i.ONE
	for cell in shape: extent=extent.max(cell+Vector2i.ONE)
	var origin:=Vector2((size.x-extent.x*12)/2,44)
	for point in shape:
		draw_rect(Rect2(origin+Vector2(point)*12,Vector2(11,11)),ink if packed else ink.lightened(.35))
		draw_rect(Rect2(origin+Vector2(point)*12,Vector2(11,11)),ink.darkened(.48),false,2)

func _can_drop_data(at: Vector2, data: Variant) -> bool:
	return get_parent()._can_drop_data(position+at,data)

func _drop_data(at: Vector2, data: Variant) -> void:
	get_parent()._drop_data(position+at,data)

func _gui_input(event: InputEvent) -> void:
	if disabled or not can_drag: return
	if event is InputEventMouse and event.device==InputEvent.DEVICE_ID_EMULATION: accept_event();return
	if (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		if pointer!=-2: accept_event();return
		pointer=event.index if event is InputEventScreenTouch else -1
		press_at=get_global_transform()*event.position
		dragging=false
		grab_focus();queue_redraw();accept_event()
	elif (event is InputEventMouseMotion and pointer==-1) or (event is InputEventScreenDrag and pointer==event.index):
		var point: Vector2=get_global_transform()*event.position
		if not dragging and point.distance_to(press_at)>6:
			dragging=true
			drag_requested.emit(item_id,point,pointer,Vector2i.ZERO)
		accept_event()
	elif (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and pointer==-1) or (event is InputEventScreenTouch and not event.pressed and pointer==event.index):
		pointer=-2;dragging=false;accept_event()
	elif event.is_action_pressed("ui_accept"):
		activated.emit();accept_event()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT: pointer=-2;dragging=false
	if what in [NOTIFICATION_FOCUS_ENTER,NOTIFICATION_FOCUS_EXIT]: queue_redraw()
