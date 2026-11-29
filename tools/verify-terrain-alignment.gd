extends SceneTree

class OfflineMain extends "res://scripts/main.gd":
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);super._ready()
	func _load_state() -> void: pass

var game
func _initialize() -> void: run.call_deferred()
func frames() -> void:
	game.queue_redraw()
	for i in range(8): await process_frame
	RenderingServer.force_draw()

func fixture(place: String) -> Dictionary:
	return {"mvp_version":1,"phase":"setup","place":place,"week":1,"day":5,"money":200,"stamina":100,"character_id":"male","outfit":"basic","camp_day":0,"camp_minute":900,"owned":[],"cargo":{},"field":{},"item_catalog":[],"weather":[],"meal_owned":false,"cooked":false,"rested":true}

func aligned() -> void:
	var world=game.camp_world
	var source: Rect2=game._source_rect()
	assert(game.scenery.size.is_equal_approx(game._scene_rect().size),"Initial asynchronous state must fill the same area as the grid")
	for pixel in [Vector2(820,560),Vector2(900,700),Vector2(1100,800)]:
		var at: Vector2=world.image_to_world(pixel)
		var screen: Vector2=world.screen_point(Vector3(at.x-world.origin_x,0,at.y-world.origin_z))
		var actual: Vector2=source.position+screen/world.size*source.size
		assert(actual.distance_to(pixel)<.5,"Background and grid must share an image pixel: "+str(actual))

func run() -> void:
	create_timer(90).timeout.connect(func(): printerr("FAIL terrain alignment timeout");quit(1))
	root.size=Vector2i(390,844)
	game=OfflineMain.new();game.session_save_path="/tmp/cp-terrain-no-session.cfg";root.add_child(game);game.set_process(false)
	for place in ["lake","pine"]:
		for extent in [Vector2i(390,844),Vector2i(820,920),Vector2i(1280,900)]:
			root.size=extent;game.state=fixture(place);game._render();game.mvp_screen.set_process(false);await frames()
			aligned()
			var world=game.camp_world
			var at: Vector2=world.image_to_world(Vector2(900,700))
			assert(world.Terrain.reason(world.placement,at,Vector2.ONE*.2).is_empty())
			var water: Vector2=world.image_to_world(Vector2(400,400))
			assert(not world.Terrain.reason(world.placement,water,Vector2.ONE*.2).is_empty())
			for obstacle in world.placement.obstacles:
				var center:=Vector2.ZERO
				for p in obstacle.polygon: center+=Vector2(p[0],p[1])
				center/=obstacle.polygon.size()
				assert(not world.Terrain.reason(world.placement,center,Vector2.ONE*.1).is_empty())
			root.get_texture().get_image().save_png("/tmp/cp-terrain-%s-%dx%d.png"%[place,extent.x,extent.y])
			world.pan_canvas(Vector2(170,-90));await frames();aligned()
			world.keep_actor_visible(world.waiting_position(),.5);await frames();aligned()
			assert(game.state.field.is_empty(),"Camera movement must not save or move equipment")
			print("PASS art ground alignment / exclusions / pan: ",place," ",extent)
	# Installed campfire: true local light and deterministic sprite-frame motion.
	root.size=Vector2i(820,920);game.state=fixture("lake")
	game.state.phase="free";game.state.camp_minute=1200
	game.state.cargo={"campfire":{},"chair":{}}
	game.state.field={"campfire":{"x":4,"y":0,"z":3},"chair":{"x":2,"y":0,"z":3}}
	game._render();game.mvp_screen.set_process(false);await frames()
	game.camp_world.set_process(false)
	var effects=game.camp_world.effects;effects.active=true;effects.frozen=true;effects.clock=0;effects.fire_frame=-1;effects._process(0)
	assert(effects.has_campfire and effects.campfire.visible and effects.campfire.light_energy>0)
	assert(effects.campfire.omni_range==6.5 and effects.campfire.shadow_enabled)
	assert(effects.embers.size()==32 and effects.smoke.size()==8)
	var sprite: Sprite3D
	for item in game.camp_world.items_root.get_children():
		if item.get_child(1).get_meta("item")=="campfire": sprite=item.get_child(0)
	var fire_mesh: MeshInstance3D=sprite.get_parent().get_node("FlameComposite")
	var first=fire_mesh.material_override.get_shader_parameter("frame")
	effects.clock=.25;effects._process(0)
	assert(fire_mesh.material_override.get_shader_parameter("frame")!=first,"Flame frames must animate")
	assert(sprite.texture.region==Rect2(0,0,627,627),"Base texture and pivot must remain fixed")
	await frames();root.get_texture().get_image().save_png("/tmp/cp-campfire-night.png")
	game.state.field={};game._render();await frames();effects.active=true;effects._process(0)
	assert(not effects.has_campfire and not effects.campfire.visible)
	for node in effects.embers: assert(not node.visible)
	print("PASS campfire animation / moving light / shadow / local glow / embers / removal cleanup")
	quit()
