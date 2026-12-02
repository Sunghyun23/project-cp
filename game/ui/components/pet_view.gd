extends Control
const Assets=preload("res://ui/components/pet_assets.gd")
var id: String="dog"
var pose: int=0
var grime: float=0.0
var flipped: bool=false
var caring: String=""
var clock:=0.0
var effects_only:=false
func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
func _process(delta: float) -> void:
	clock+=delta;queue_redraw()
func configure(pet: String,frame: int,dirt: float,foot: Vector2,width: float,flip: bool=false,action: String="") -> void:
	id=pet;pose=frame;grime=dirt;flipped=flip;caring=action
	var texture:=Assets.texture(id,pose,grime>=.66)
	size=Vector2(width,width*texture.get_height()/texture.get_width())
	position=foot-Vector2(size.x*.5,size.y)
	queue_redraw()
func _draw() -> void:
	var texture:=Assets.texture(id,pose,grime>=.66)
	if texture==null: return
	if not effects_only: draw_ellipse_shadow()
	var extent:=size
	if flipped:
		draw_set_transform(Vector2(size.x,0),0,Vector2(-1,1))
	# Before the caked-mud variant, the white fur visibly picks up dust.
	var dust:=clampf(grime/.66,0,1)*.32 if grime<.66 else 0.0
	if not effects_only: draw_texture_rect(texture,Rect2(Vector2.ZERO,extent),false,Color.WHITE.lerp(Color("b4a18b"),dust))
	draw_set_transform(Vector2.ZERO)
	if caring=="wash":
		for i in range(9):
			var phase:=fmod(clock*.55+i*.127,1.0)
			var center:=Vector2(size.x*(.2+fmod(i*.37,.6)),size.y*(.8-phase*.8))
			var radius:=size.x*(.025+.012*sin(i*4.1))
			draw_circle(center,radius,Color(.85,.96,1,.65))
			draw_arc(center,radius,0,TAU,12,Color.WHITE,1.0)
	elif caring=="pet":
		var center:=Vector2(size.x*.5,-8-fmod(clock,1.0)*10)
		draw_circle(center-Vector2(3,0),4,Color("ef96ae"));draw_circle(center+Vector2(3,0),4,Color("ef96ae"))
		draw_colored_polygon(PackedVector2Array([center+Vector2(-7,1),center+Vector2(7,1),center+Vector2(0,9)]),Color("ef96ae"))
func draw_ellipse_shadow() -> void:
	draw_set_transform(Vector2(size.x*.5,size.y-2),0,Vector2(1,.24))
	draw_circle(Vector2.ZERO,size.x*.32,Color(0.08,.12,.09,.22))
	draw_set_transform(Vector2.ZERO)
