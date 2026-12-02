extends Node
const Actor=preload("res://scripts/camp_actor.gd")
const Assets=preload("res://ui/components/pet_assets.gd")
const View=preload("res://ui/components/pet_view.gd")
var follower=Actor.new()
var visual: Control
var trip_key: String=""
var navigation_key: String=""
var repath:=0.0
var clock:=0.0
var sprite: Sprite3D
var resting:=0.0
var care_sequence: int=-1
func _ready() -> void:
	visual=View.new();visual.z_index=4;add_child(visual);visual.hide()
func _process(delta: float) -> void:
	clock+=delta
	var main=get_parent();var world=main.camp_world;var state: Dictionary=main.state
	var pet:=Assets.active(state)
	if pet.is_empty() or world==null or not world.visible or state.get("phase","") not in ["setup","free","cooking","meal_ready","sleep_required"]:
		visual.hide()
		if sprite!=null: sprite.hide()
		return
	if main.actor.grid==null: visual.hide();return
	var asleep: bool=main.mvp_screen!=null and is_instance_valid(main.mvp_screen.sleep_scene)
	visual.visible=not asleep
	if sprite==null:
		sprite=Sprite3D.new();sprite.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		sprite.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST;sprite.shaded=true
		sprite.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		world.world.add_child(sprite)
	sprite.visible=not asleep
	if asleep: return
	follower.grid=main.actor.grid;follower.min_x=main.actor.min_x;follower.min_z=main.actor.min_z
	follower.width=main.actor.width;follower.depth=main.actor.depth;follower.view_right=main.actor.view_right
	var key: String="%s:%s:%s"%[state.get("week",1),state.get("place",""),pet]
	if key!=trip_key:
		trip_key=key;follower.cancel();follower.position=follower.nearest(main.actor.position+Vector3(.9,0,.5));resting=0
	if navigation_key!=main.actor.navigation_key:
		navigation_key=main.actor.navigation_key;follower.cancel();follower.position=follower.nearest(follower.position)
	var action: String=state.get("pet_action","") if int(state.get("pet_action_remaining_ms",0))>0 else ""
	var active: bool=main._camp_is_active() and not main.progress_check_required
	if active:
		if not action.is_empty():
			var sequence:=int(state.get("pet_interaction_seq",0))
			if sequence!=care_sequence:
				care_sequence=sequence
				if main.actor.mode=="sit": main.actor.position=main.actor.nearest(main.actor.position)
				main.actor.cancel()
				follower.move_to(main.actor.position+Vector3(.8,0,.4))
			follower.advance(delta)
		elif state.get("phase")!="free": follower.cancel()
		else:
			repath-=delta
			var distance: float=follower.position.distance_to(main.actor.position)
			if distance>1.65 and repath<=0:
				follower.move_to(main.actor.position+Vector3(.85,0,.4));repath=.65
			elif distance<1.0: follower.cancel()
			follower.advance(delta)
		if follower.path.is_empty(): resting+=delta
		else: resting=0
	var pose:=3 if resting>5.0 else 0
	if not follower.path.is_empty(): pose=1+int(clock*7)%2
	if not action.is_empty() and follower.path.is_empty(): pose=0
	var foot: Vector2=world.screen_point(follower.position-Vector3(world.origin_x,0,world.origin_z))
	var scale: float=world.size.x/world.background_source_rect().size.x*60.0
	var grime:=Assets.dirt(state,pet)
	var width:=Assets.world_width(pet)
	visual.configure(pet,pose,grime,foot,scale*width,follower.facing_left,action)
	visual.effects_only=true
	sprite.texture=Assets.texture(pet,pose,grime>=.66)
	sprite.pixel_size=width/float(sprite.texture.get_width());sprite.flip_h=follower.facing_left
	var height: float=width*sprite.texture.get_height()/sprite.texture.get_width()
	sprite.position=follower.position-Vector3(world.origin_x,0,world.origin_z)+world.camera.global_basis.y*height*.5
	sprite.modulate=Color.WHITE.lerp(Color("b4a18b"),grime/.66*.32) if grime<.66 else Color.WHITE
	sprite.shaded=world.effects.enabled

func hit(at: Vector2) -> bool:
	if not is_instance_valid(visual) or not visual.visible: return false
	var area: Rect2=visual.get_global_rect()
	var padding:=Vector2(maxf(7,(56-area.size.x)*.5),maxf(7,(56-area.size.y)*.5))
	return area.grow_individual(padding.x,padding.y,padding.x,padding.y).has_point(at)
