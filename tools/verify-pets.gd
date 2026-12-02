extends SceneTree
const PetAssets=preload("res://ui/components/pet_assets.gd")
const Sleep=preload("res://ui/screens/camp_sleep.gd")
class OfflineMain extends "res://scripts/main.gd":
	var requests: Array=[]
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);super._ready()
	func _load_state() -> void: pass
	func _camp_is_active() -> bool: return true
	func _send(_endpoint: String,body: Variant=null) -> void:
		if body is Dictionary: requests.append(body)
var game
func _initialize() -> void: run.call_deferred()
func frames() -> void:
	game.queue_redraw()
	for i in range(8): await process_frame
	RenderingServer.force_draw()
func fixture() -> Dictionary:
	return {"mvp_version":1,"phase":"free","place":"lake","week":1,"day":5,"money":200,"stamina":100,"character_id":"female","outfit":"basic","camp_day":0,"camp_minute":1200,"owned":["pet_wash_kit","pet_food"],"cargo":{"pet_wash_kit":{},"pet_food":{}},"field":{"tent":{"x":4,"y":0,"z":3},"sleeping_bag":{"x":4,"y":0,"z":3}},"gear_upgrades":["tent","sleeping_bag"],"item_catalog":[{"id":"pet_wash_kit","name":"반려동물 목욕용품","price":12,"cells":[[0,0],[1,0]]},{"id":"pet_food","name":"반려동물 사료","price":5,"cells":[[0,0]]}],"weather":[{"date":1,"weather":"sun"},{"date":2,"weather":"sun"},{"date":3,"weather":"sun"},{"date":4,"weather":"sun"},{"date":5,"weather":"sun"},{"date":6,"weather":"cloud"},{"date":7,"weather":"cloud"}],"meal_owned":false,"cooked":false,"rested":true,"pet_choice":"dog","pet_choice_week":1,"pet_dirt_ms":{"dog":0,"husky":0},"pet_action":"","pet_action_remaining_ms":0}
func run() -> void:
	create_timer(90).timeout.connect(func():printerr("FAIL pets timeout");quit(1))
	root.size=Vector2i(820,920)
	game=OfflineMain.new();game.session_save_path="/tmp/cp-pets-no-session.cfg";root.add_child(game);game.set_process(false)
	game.state=fixture();game._render();game.mvp_screen.set_process(false);await frames()
	var pet=game.pet_companion;pet.set_process(false)
	for id in ["dog","husky"]:
		game.state.pet_choice=id;game._render();game.actor.position=game.actor.nearest(Vector3(3,0,6));await frames();pet._process(.1)
		assert(pet.visual.visible and pet.sprite.visible)
		assert(is_equal_approx(pet.sprite.pixel_size*pet.sprite.texture.get_width(),PetAssets.world_width(id)))
		if id=="dog":
			assert(is_equal_approx(PetAssets.world_width(id),.9),"Shiba must be larger than the previous 0.55 width")
			assert(PetAssets.caption(id)=="시바견")
		assert(pet.hit(pet.visual.get_global_rect().get_center()))
		for dirty in [false,true]:
			game.state.pet_dirt_ms[id]=180000 if dirty else 0
			pet._process(.1)
			for pose in range(4):
				var texture: Texture2D=PetAssets.texture(id,pose,dirty)
				assert(texture!=null and not texture.get_image().is_invisible())
			await frames();root.get_texture().get_image().save_png("/tmp/cp-pet-%s-%s.png"%[id,dirty])
		# Follow paths are constrained by the same actual terrain/gear navigation as the player.
		pet._process(.1);var before: Vector3=pet.follower.position
		game.actor.position=game.actor.nearest(Vector3(8,0,5))
		for i in range(220): pet._process(1.0/60)
		assert(pet.follower.position.distance_to(before)>.4)
		assert(not pet.follower.grid.is_point_solid(pet.follower.cell(pet.follower.position)))
		game.mvp_screen.open_details("pet");await frames()
		var wash_button: Button
		for child in game.mvp_screen.details.get_children():
			if child is Button and child.text=="씻겨 주기": wash_button=child
		assert(wash_button!=null and not wash_button.disabled)
		game.state.cargo={};game._render();await frames()
		for child in game.mvp_screen.details.get_children():
			if child is Button and child.text.contains("목욕용품"): assert(child.disabled)
		game.state.cargo={"pet_wash_kit":{},"pet_food":{}}
		game.state.pet_action="wash";game.state.pet_action_remaining_ms=4000;game.state.pet_interaction_seq=2
		game._render();pet._process(.2);await frames()
		assert(pet.visual.caring=="wash")
		root.get_texture().get_image().save_png("/tmp/cp-pet-wash-%s.png"%id)
		game.state.pet_action="";game.state.pet_action_remaining_ms=0;game.mvp_screen.details_dialog.hide()
		var field: Dictionary=game.state.field.duplicate(true)
		for extent in [Vector2i(390,844),Vector2i(820,920),Vector2i(1280,900)]:
			root.size=extent;await frames()
			for tier in ["upgraded","starter","no_tent"]:
				game.state.field=field if tier!="no_tent" else {}
				game.state.gear_upgrades=["tent","sleeping_bag"] if tier=="upgraded" else []
				var sleep=Sleep.new();game.add_child(sleep);sleep.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);sleep.play(game.state);sleep.set_process(false);await frames()
				assert(sleep.pet_id==id and sleep.sleeping_pet.pose==3)
				var width: float=minf(extent.x*.97,extent.y*1.24)
				var base:=Vector2(extent)*Vector2(.5,.76)
				var pet_rect: Rect2=sleep.sleeping_pet.get_rect()
				var safe_floor:=Rect2(base+Vector2(.02,-.22)*width,Vector2(.24,.22)*width) if tier!="no_tent" else Rect2(base+Vector2(.1,-.3)*width,Vector2(.3,.3)*width)
				assert(safe_floor.encloses(pet_rect),"Pet must lie inside the authored floor area, away from curtain: "+tier)
				assert(is_equal_approx(pet_rect.size.x,width*PetAssets.sleep_width(id)))
				root.get_texture().get_image().save_png("/tmp/cp-pet-sleep-%s-%s-%dx%d.png"%[id,tier,extent.x,extent.y])
				sleep.queue_free();await process_frame
		game.state.field=field
		print("PASS pet ",id," clean/filthy, shared ground path, wash kit gating, together sleep phone/fold/PC")
	var legacy={"pet_choice":"cat","pet_choice_week":1,"week":1,"pet_dirt_ms":{"cat":73000}}
	assert(PetAssets.active(legacy)=="husky" and is_equal_approx(PetAssets.dirt(legacy,"husky"),73000.0/180000.0))
	assert(PetAssets.texture("cat")==null)
	game.state.phase="prepare";game._render();await frames()
	var choice_card: Button
	for candidate in game.mvp_screen.action_buttons:
		if is_instance_valid(candidate) and candidate.get_meta("pet_choice","")=="husky": choice_card=candidate
	assert(choice_card!=null)
	choice_card.pressed.emit()
	assert(game.requests.back().command=="choose_pet" and game.requests.back().choice=="husky")
	assert(PetAssets.IDS==["dog","husky"])
	game.state.phase="setup";game._render();await frames()
	for card in game.mvp_screen.gear_cards.get_children(): assert(card.item_id not in ["pet_wash_kit","pet_food"])
	game.state.pet_choice_week=0;pet._process(.1);assert(not pet.visual.visible and not pet.sprite.visible)
	print("PASS weekly choice, packing-only supplies, legacy no-pet compatibility")
	quit()
