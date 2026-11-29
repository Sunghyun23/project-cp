extends SceneTree
const Flow = preload("res://ui/screens/mvp_flow.tscn")
const World = preload("res://ui/components/camp_editor_3d.gd")
var snapshot: Dictionary
var ui
var world
var sent := {}
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	create_timer(20).timeout.connect(func(): printerr("FAIL routed drag timeout"); quit(1))
	Input.use_accumulated_input=false
	root.size = Vector2i(820,920)
	snapshot = JSON.parse_string(FileAccess.get_file_as_string("/tmp/cp-mvp-fixtures.json")).setup.duplicate(true)
	snapshot.field = {}
	world = World.new()
	world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(world)
	ui = Flow.instantiate()
	root.add_child(ui)
	ui.set_process(false)
	ui.use_field_editor(world)
	ui.action_requested.connect(func(command,choice,extra): sent={"command":command,"id":choice,"angle":extra.get("rotation_degrees",0),"point":Vector3(extra.get("x",0),extra.get("z",0),extra.get("y",0))})
	ui.apply_state(snapshot,false,"",false,false)
	for i in range(12): await process_frame
	assert(world.items_root.get_child_count() == 0 and ui.gear_cards.get_child_count() == snapshot.cargo.size()-1)
	assert(not world.gizmo.visible and world.grid_root.visible and not ui.placement_commit.visible and not ui.dock.visible)
	await drag("tent", Vector3(1.5,0,1), false)
	assert(sent.id == "tent" and sent.point.is_equal_approx(Vector3(1.5,0,1)))
	accept_drop()
	await drag("table",Vector3(4.75,0,3.5),true)
	assert(sent.id == "table" and sent.point.is_equal_approx(Vector3(4.75,0,3.5)))
	accept_drop()
	await drag("stove",Vector3(4.75,.9,3.5),true)
	assert(sent.id == "stove" and is_equal_approx(sent.point.y, .9))
	accept_drop()
	var original: Vector3 = sent.point
	await drag("stove",Vector3(1.5,0,1),false)
	ui.apply_state(snapshot,false,"다른 장비와 겹쳐요",false,false)
	assert(world.selected_node.position.is_equal_approx(Vector3(original.x-4,original.y,original.z-3)))
	assert("다른 장비와 겹쳐요" in ui.placement_message.text)
	world.begin_drag(world.screen_point(world.selected_node.position+Vector3(0,.3,0)),-1)
	world.move_drag(world.screen_point(Vector3(0,0,0)))
	world.end_drag(true)
	for angle in [90,180,270,0]:
		var old_texture: Texture2D=world.selected_node.get_child(0).texture
		ui.field_rotate.pressed.emit()
		ui.commit_field();ui.save_installation()
		assert(sent.angle==angle and ui.drop_pending)
		assert(world.selected_node.get_child(0).texture.region != old_texture.region)
		accept_drop()
		assert(ui.field_rotation==angle and not ui.drop_pending)
	# R 및 패드 Y도 같은 회전 저장을 사용한다.
	for pad in [false,true]:
		if pad:
			var event:=InputEventJoypadButton.new(); event.button_index=JOY_BUTTON_Y; event.pressed=true; Input.parse_input_event(event)
		else:
			var event:=InputEventKey.new(); event.physical_keycode=KEY_R; event.pressed=true; Input.parse_input_event(event)
		await process_frame
		ui.commit_field();ui.save_installation()
		assert(ui.drop_pending)
		accept_drop()
	for dimensions_value in [Vector2i(390,844),Vector2i(820,920),Vector2i(1280,900)]:
		root.size=dimensions_value
		for i in range(12): await process_frame
		var button_rect: Rect2=ui.placement_done.get_global_rect()
		assert(button_rect.position.x>=0 and button_rect.end.x<=dimensions_value.x)
		assert(button_rect.position.y>=0 and button_rect.end.y<=dimensions_value.y)
		assert("X " not in ui.placement_message.text and "Y " not in ui.placement_message.text)
	ui.apply_state(JSON.parse_string(FileAccess.get_file_as_string("/tmp/cp-mvp-fixtures.json")).free,false,"",false,false)
	world.readonly=true
	world.configure(ui.state)
	assert(not world.grid_root.visible and not world.gizmo.visible and not world.footprint.visible and not world.support_surfaces.visible and not ui.placement_done.visible)
	print("PASS direct placement: four rotations / button+R+pad / directional sprites / drag / support / save / rollback")
	quit()
func drag(id: String, target: Vector3, touch: bool) -> void:
	var start: Vector2
	var offset := Vector2.ZERO
	if snapshot.field.has(id):
		var node
		for child in world.items_root.get_children():
			if child.get_child(1).get_meta("item") == id: node=child
		start=world.screen_point(node.position+Vector3(0,world.dimensions(id).y*.45,0))
		offset=start-world.screen_point(node.position)
	else:
		ui.gear_tray_open=true;ui.update_placement_visibility();ui.fit()
		for i in range(8): await process_frame
		var card
		for child in ui.gear_cards.get_children():
			if child.item_id==id: card=child
		assert(card!=null)
		start=card.get_global_rect().get_center();offset=Vector2(0,28)
	var end: Vector2 = world.screen_point(Vector3(target.x-world.origin_x,target.y,target.z-world.origin_z))+offset
	if touch:
		var press := InputEventScreenTouch.new(); press.index=0; press.position=start; press.pressed=true; Input.parse_input_event(press); await process_frame
		for at in [start+Vector2(0,-14),end]:
			var motion := InputEventScreenDrag.new(); motion.index=0; motion.position=at; Input.parse_input_event(motion); await process_frame
		var release := InputEventScreenTouch.new(); release.index=0; release.position=end; release.pressed=false; Input.parse_input_event(release); await process_frame
	else:
		var press := InputEventMouseButton.new(); press.button_index=MOUSE_BUTTON_LEFT; press.position=start; press.pressed=true; Input.parse_input_event(press); await process_frame
		for at in [start+Vector2(0,-14),end]:
			var motion := InputEventMouseMotion.new(); motion.position=at; motion.button_mask=MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(motion); await process_frame
		var release := InputEventMouseButton.new(); release.button_index=MOUSE_BUTTON_LEFT; release.position=end; release.pressed=false; Input.parse_input_event(release); await process_frame
	if ui.preview_dirty:
		assert(not ui.drop_pending)
		ui.commit_field();ui.save_installation()
func accept_drop() -> void:
	snapshot.field[sent.id] = {"x":sent.point.x,"y":sent.point.y,"z":sent.point.z,"rotated":sent.angle%180!=0,"rotation_degrees":sent.angle}
	ui.apply_state(snapshot,false,"",false,false)
