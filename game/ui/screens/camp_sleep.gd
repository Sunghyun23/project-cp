extends Control

signal finished

const Assets = preload("res://ui/components/mvp_assets.gd")
const LAKE_NIGHT = preload("res://assets/pixel/campsite-night-terrain.png")
const DURATION := 2.65
const Catalog = preload("res://ui/components/character_catalog.gd")
var tent_texture: Texture2D
var bag_texture: Texture2D
var head_texture: Texture2D
var character_id := "female"
var outfit := "basic"
var upgraded_tent := false
var upgraded_bag := false

var background: Texture2D
var props: Array[Dictionary] = []
var tent_anchor := Vector2.ZERO
var tent_width := 1.0
var bag_turn := 0
var elapsed := 0.0

func play(state: Dictionary, editor: Control) -> void:
	z_index = 20
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	character_id=state.get("character_id","female");outfit=state.get("outfit","basic")
	upgraded_tent="tent" in state.get("gear_upgrades",[])
	upgraded_bag="sleeping_bag" in state.get("gear_upgrades",[])
	tent_texture=tight(Assets.field_texture("tent",0,upgraded_tent))
	bag_texture=tight(Assets.field_texture("sleeping_bag",0,upgraded_bag))
	var closed: Texture2D=Catalog.frames(character_id,outfit).get_frame_texture("idle",2)
	head_texture=ImageTexture.create_from_image(closed.get_image().get_region(Rect2i(Vector2(closed.get_size())*Vector2(.16,.025),Vector2(closed.get_size())*Vector2(.72,.435))))
	background = Assets.PINE_NIGHT if state.get("place") == "pine" else LAKE_NIGHT
	for item in editor.items_root.get_children():
		var id: String = item.get_child(1).get_meta("item")
		var sprite: Sprite3D = item.get_child(0)
		var rect: Rect2 = editor.item_screen_rect(item)
		if id == "tent":
			tent_anchor = editor.screen_point(item.global_position)
			tent_width = rect.size.x
		elif id == "sleeping_bag":
			bag_turn = posmod(int(item.get_meta("rotation_degrees")) / 90, 4)
		else:
			props.append({"texture": sprite.texture, "rect": rect,
				"depth": editor.screen_point(item.global_position).y})
	props.sort_custom(func(a: Dictionary, b: Dictionary): return a.depth < b.depth)
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()
	if elapsed >= DURATION:
		set_process(false)
		finished.emit()

func _draw() -> void:
	if background == null: return
	var cover := maxf(size.x / background.get_width(), size.y / background.get_height())
	var backdrop_size := Vector2(background.get_size()) * cover
	draw_texture_rect(background, Rect2((size - backdrop_size) * .5, backdrop_size), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color("10193138"))
	var width := minf(size.x * .88, size.y * .68)
	var tent_size := width * Vector2(1.0, float(tent_texture.get_height()) / tent_texture.get_width())
	var base := size * Vector2(.5, .77)
	var zoom := clampf(width / tent_width, 1.0, 2.15)
	for prop in props:
		var source: Rect2 = prop.rect
		var rect := Rect2(base + (source.position - tent_anchor) * zoom, source.size * zoom)
		draw_texture_rect(prop.texture, rect, false, Color("9ca5bd"))
	var mirrored := bag_turn in [2,3]
	draw_set_transform(base,0,Vector2(-1 if mirrored else 1,1))
	var local:=Rect2(-tent_size*Vector2(.5,1),tent_size)
	draw_texture_rect(tent_texture,local,false)
	# Separate equipment and the selected character; no fixed face or old tent baked into the scene.
	var bag_size:=Vector2(width*.36,width*.36*bag_texture.get_height()/bag_texture.get_width())
	var bag_left:=width*(-.25 if upgraded_tent else -.03)
	var bag_bottom:=-tent_size.y*.10
	var bag_rect:=Rect2(Vector2(bag_left,bag_bottom-bag_size.y),bag_size)
	draw_texture_rect(bag_texture,bag_rect,false)
	var head_width:=width*.12
	var head_size:=Vector2(head_width,head_width*head_texture.get_height()/head_texture.get_width())
	var head_center:=Vector2(bag_left+bag_size.x*.82,bag_bottom-bag_size.y*.80)
	draw_set_transform(base+head_center*Vector2(-1 if mirrored else 1,1),.32*(-1 if mirrored else 1),Vector2(-1 if mirrored else 1,1))
	draw_texture_rect(head_texture,Rect2(-head_size*.5,head_size),false)
	draw_set_transform(Vector2.ZERO)
	var nose:=base+head_center*Vector2(-1 if mirrored else 1,1)+Vector2(0,-head_size.y*.15)
	draw_sleep_bubble(nose,width/170.0,-1.0 if mirrored else 1.0)

static func tight(texture: Texture2D) -> Texture2D:
	var image:=texture.get_image()
	if image.is_compressed(): image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var pixels:=image.get_data();var w:=image.get_width();var h:=image.get_height()
	var left:=w;var top:=h;var right:=0;var bottom:=0
	# Ignore almost-transparent generation residue when fitting the equipment into the tent.
	for y in range(h):
		for x in range(w):
			if pixels[(y*w+x)*4+3]<=32: continue
			left=mini(left,x);top=mini(top,y);right=maxi(right,x+1);bottom=maxi(bottom,y+1)
	return ImageTexture.create_from_image(image.get_region(Rect2i(left,top,right-left,bottom-top)))

func draw_sleep_bubble(bubble_origin: Vector2, pixel: float, facing: float) -> void:
	if elapsed < 1.92:
		var whisper := bubble_origin + Vector2(-22 if facing > 0 else 5, -16 - minf(elapsed, 1.4) * 3) * pixel
		var font := ThemeDB.fallback_font
		var font_size := maxi(12, roundi(pixel * 8))
		draw_string_outline(font, whisper, "Zzz…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color("352538"))
		draw_string(font, whisper, "Zzz…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("fff1d7"))
		var swell := clampf(elapsed / 1.92, 0.0, 1.0) * (5.6 + sin(elapsed * TAU * 1.25))
		var center := bubble_origin + Vector2(-.8 * facing, -1) * swell * pixel
		draw_circle(center, maxf(0.5, swell * pixel), Color("c7ecff8c"), true, -1, true)
		draw_arc(center, maxf(.5, swell * pixel), 0, TAU, 24, Color("d7f5ff"), maxf(1.0, pixel * .55), true)
		draw_circle(center - Vector2.ONE * swell * pixel * .25, maxf(.5, pixel * .8), Color("f0fbff"), true, -1, true)
	elif elapsed < 2.25:
		var pop := (elapsed - 1.92) / .33
		var center := bubble_origin + Vector2(-4 * facing, -6) * pixel
		for ray in range(6):
			var outward := Vector2.from_angle(ray * TAU / 6.0)
			draw_line(center + outward * (5 + 4 * pop) * pixel,
				center + outward * (8 + 6 * pop) * pixel, Color(0.82, 0.95, 1, 1 - pop), maxf(1.0, pixel), true)
