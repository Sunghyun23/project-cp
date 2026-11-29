extends SceneTree

const Flow=preload("res://ui/screens/mvp_flow.tscn")
const PackingItem=preload("res://ui/components/packing_item.gd")
var ui
var sent: Array=[]
var state: Dictionary

func _initialize() -> void: run.call_deferred()

func frames() -> void:
	for i in range(8): await process_frame

func apply() -> void:
	ui.apply_state(state.duplicate(true),false,"",false,false)
	await frames()

func card(id: String):
	for node in ui.action_buttons:
		if node is PackingItem and node.item_id==id: return node
	return null

func pointer(at: Vector2, touch: bool, pressed: bool, cancelled: bool=false, index: int=0) -> void:
	var event: InputEvent
	if touch:
		event=InputEventScreenTouch.new();event.index=index;event.canceled=cancelled
	else:
		event=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT
	event.position=at;event.pressed=pressed
	Input.parse_input_event(event)
	await process_frame

func move(at: Vector2, touch: bool) -> void:
	var event: InputEvent
	if touch:
		event=InputEventScreenDrag.new();event.index=0
	else:
		event=InputEventMouseMotion.new();event.button_mask=MOUSE_BUTTON_MASK_LEFT
	event.position=at
	Input.parse_input_event(event)
	await process_frame

func drag(start: Vector2, finish: Vector2, touch: bool, cancelled: bool=false) -> void:
	await pointer(start,touch,true)
	await move(start+Vector2(0,12),touch)
	assert(not ui.packing_drag.is_empty(),"Dragging must start during the first held press")
	assert(is_instance_valid(ui.packing_drag_preview))
	await move(finish,touch)
	assert(ui.packing_pointer_at.is_equal_approx(finish),"Preview must follow the held pointer")
	await pointer(finish,touch,false,cancelled)
	assert(ui.packing_drag.is_empty())

func run() -> void:
	create_timer(60).timeout.connect(func(): printerr("FAIL pointer drag timeout");quit(1))
	Input.use_accumulated_input=false
	Input.emulate_mouse_from_touch=true
	root.size=Vector2i(820,920)
	ui=Flow.instantiate();root.add_child(ui)
	ui.action_requested.connect(func(command,id,extra):
		if command!="tick": sent.append({"command":command,"id":id,"extra":extra}))
	state={"mvp_version":1,"phase":"packing","week":1,"money":200,"stamina":100,"owned":["tent","stove"],"cargo":{},"meal_owned":false,"pack_started":true,"pack_remaining_ms":30000,"field":{},"gear_upgrades":[],"item_catalog":[{"id":"tent","name":"텐트","cells":[[0,0],[1,0],[2,0],[0,1],[1,1]]},{"id":"stove","name":"버너","cells":[[0,0]]}]}
	await apply()
	var source: Vector2=card("tent").get_global_rect().get_center()
	var board_at: Vector2=ui.board.global_position
	var browser_fixture := {"state":state,"source":[source.x,source.y],"board":[board_at.x,board_at.y]}
	FileAccess.open("/tmp/cp-pointer-browser-fixture.json",FileAccess.WRITE).store_string(JSON.stringify(browser_fixture))
	for touch in [false,true]:
		state.cargo={};await apply();sent.clear()
		var start: Vector2=card("tent").get_global_rect().get_center()
		var target: Vector2=ui.board.global_position+Vector2(12,12)
		await pointer(start,touch,true);await pointer(start,touch,false)
		await pointer(target,touch,true);await pointer(target,touch,false)
		assert(sent.is_empty(),"Tap then empty cell must never place cargo")
		await drag(start,target,touch)
		assert(sent.size()==1 and sent[0].command=="place_item" and sent[0].id=="tent","Expected one drop: "+str(sent))
		assert(sent[0].extra.x==0 and sent[0].extra.y==0)
		state.cargo={"tent":{"x":0,"y":0,"rotation_degrees":0}};await apply();sent.clear()
		# Start directly on an occupied cell and preserve the grabbed cell offset.
		await drag(ui.board.global_position+Vector2(60,12),ui.board.global_position+Vector2(204,12),touch)
		assert(sent.size()==1 and sent[0].extra.x==3 and sent[0].extra.y==0)
		sent.clear()
		await drag(ui.board.global_position+Vector2(12,12),card("tent").get_global_rect().get_center(),touch)
		assert(sent.size()==1 and sent[0].command=="remove_item")
		sent.clear()
		await drag(card("stove").get_global_rect().get_center(),Vector2(2,2),touch)
		assert(sent.is_empty(),"Outside release must not save")
		await drag(card("stove").get_global_rect().get_center(),ui.board.global_position+Vector2(12,12),touch)
		assert(sent.is_empty(),"Overlap must not save")
		if touch:
			await drag(card("stove").get_global_rect().get_center(),ui.board.global_position+Vector2(156,156),true,true)
			assert(sent.is_empty(),"Cancelled touch must not save")
		print("PASS held pointer cargo list -> grid / grid move / remove / invalid / tap rejection: ","touch" if touch else "mouse")
	# Return packing uses the same actual held drag, including rotation.
	state.phase="return_pack";state.return_candidates=["tent","stove"];state.cargo={};await apply();sent.clear()
	ui.selected_item="stove";ui.rotate_packing_item()
	await drag(card("stove").get_global_rect().get_center(),ui.board.global_position+Vector2(156,156),true)
	assert(sent.size()==1 and sent[0].extra.rotation_degrees==90)
	# Keyboard/gamepad accessibility still uses an explicit confirm key.
	ui.board.grab_focus()
	var key:=InputEventKey.new();key.keycode=KEY_ENTER;key.pressed=true;Input.parse_input_event(key);await process_frame
	assert(sent.size()==2)
	state.phase="teardown";state.field={"tent":{},"stove":{}};await apply()
	assert(ui.action_buttons.is_empty(),"Older teardown saves must not show per-item teardown buttons")
	state.phase="packing";state.pack_started=false;await apply()
	for action in ui.action_buttons:
		assert(not action is Button or not "시작" in action.text,"Packing must not require a second start button")
	root.get_texture().get_image().save_png("/tmp/cp-held-packing.png")
	print("PASS return packing, rotation, keyboard fallback")
	quit()
