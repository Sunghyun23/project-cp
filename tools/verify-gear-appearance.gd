extends SceneTree
const Assets=preload("res://ui/components/mvp_assets.gd")
const Sleep=preload("res://ui/screens/camp_sleep.gd")
class OfflineMain extends "res://scripts/main.gd":
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);super._ready()
	func _load_state() -> void: pass
var game
func _initialize() -> void: run.call_deferred()
func frames() -> void:
	for i in range(5): await process_frame
	RenderingServer.force_draw()
func run() -> void:
	create_timer(90).timeout.connect(func():printerr("FAIL gear appearance timeout");quit(1))
	root.size=Vector2i(820,920)
	game=OfflineMain.new();game.session_save_path="/tmp/cp-appearance-no-session.cfg";root.add_child(game);game.set_process(false)
	game.state={"mvp_version":1,"phase":"free","place":"lake","week":1,"day":5,"money":200,"stamina":100,"character_id":"female","outfit":"basic","camp_day":0,"camp_minute":1200,"owned":[],"cargo":{},"field":{"tent":{"x":4,"y":0,"z":3},"sleeping_bag":{"x":4,"y":0,"z":3},"chair":{"x":1,"y":0,"z":4},"table":{"x":2,"y":0,"z":6},"campfire":{"x":6,"y":0,"z":5}},"gear_upgrades":["tent","sleeping_bag","chair","table"],"item_catalog":[],"weather":[],"meal_owned":false,"rested":true}
	game._render();game.mvp_screen.set_process(false);await frames()
	for id in ["tent","chair","table","stove","lantern","rug"]:
		assert(Assets.item_texture(id,true).get_image().get_data()==Assets.field_texture(id,0,true).get_image().get_data(),"Inventory and installed appearance must match: "+id)
	for angle in [0,90,180,270]:
		game.state.field.chair.rotation_degrees=angle;game._render()
		game.actor.mode="sit";game.actor.seat_angle=angle;game.actor.position=Vector3(1,0,4)
		game.camp_world.update_camper(preload("res://ui/components/character_catalog.gd").frames("female"),Vector2(410,650),false,false,Assets.seated_animation(angle),.1,angle)
		await frames();root.get_texture().get_image().save_png("/tmp/cp-upgraded-chair-%d.png"%angle)
	game.actor.cancel()
	print("PASS upgrade appearance shared across inventory / field / four chair directions")
	for upgraded in [false,true]:
		game.state.gear_upgrades=["tent","sleeping_bag","chair","table"] if upgraded else []
		for id in ["female","male"]:
			for outfit in ["basic","rain"]:
				game.state.character_id=id;game.state.outfit=outfit;game._render();await frames()
				var sleep=Sleep.new();game.add_child(sleep);sleep.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);sleep.play(game.state,game.camp_world);sleep.set_process(false);sleep.elapsed=1.0
				assert(sleep.character_id==id and sleep.outfit==outfit and sleep.upgraded_tent==upgraded and sleep.upgraded_bag==upgraded)
				assert(sleep.tent_texture.get_image().get_data()==Sleep.tight(Assets.field_texture("tent",0,upgraded)).get_image().get_data())
				await frames();root.get_texture().get_image().save_png("/tmp/cp-sleep-%s-%s-%s.png"%[id,outfit,upgraded])
				sleep.queue_free();await process_frame
	print("PASS sleep uses both tent tiers / both bag tiers / selected female-male / basic-rain")
	# Render the composite in isolation. Lower stone/log pixels must be byte-identical across frames.
	game.state.field={"campfire":{"x":4,"y":0,"z":3}};game._render();await frames()
	var world=game.camp_world;world.set_process(false);world.effects.enabled=false;world.effects._process(0);world.effects.set_process(false);world.camper_3d.visible=false
	var node=world.items_root.get_child(0);var ink=node.get_node("FlameComposite").material_override
	var rect: Rect2=world.item_screen_rect(node)
	ink.set_shader_parameter("frame",0);await frames()
	var first: Image=world.viewport_3d.get_texture().get_image()
	var lower:=Rect2i(rect.position+Vector2(0,rect.size.y*.64),rect.size*Vector2(1,.36))
	var base=first.get_region(lower).get_data()
	for frame in [1,2,3]:
		ink.set_shader_parameter("frame",frame);await frames()
		var next: Image=world.viewport_3d.get_texture().get_image()
		assert(next.get_region(lower).get_data()==base,"Stone ring and logs moved in frame "+str(frame))
		assert(next.get_data()!=first.get_data(),"Flame did not move")
	print("PASS fixed stone/log pixels across all four animated flame frames")
	quit()
