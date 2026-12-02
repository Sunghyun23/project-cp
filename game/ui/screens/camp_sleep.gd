extends Control

signal finished

const Assets = preload("res://ui/components/mvp_assets.gd")
const LAKE_NIGHT = preload("res://assets/pixel/campsite-night-terrain.png")
const ART = "res://assets/pixel/sleep/"
const DURATION := 2.65
const EQUIPMENT := {
	"tent": Vector2(-.50, -.74),
	"lantern": Vector2(.009, -.626),
	"sleeping_bag": Vector2(-.23, -.433),
}
const BAG_COLLAR := [
	Vector2(.50, .34), Vector2(.59, .35), Vector2(.68, .38), Vector2(.78, .45),
	Vector2(.90, .48), Vector2(.90, .62), Vector2(.50, .62),
]
const BASIC_BAG_COLLAR := [
	Vector2(.45, .23), Vector2(.56, .15), Vector2(.66, .17), Vector2(.76, .26),
	Vector2(.86, .32), Vector2(.92, .30), Vector2(.92, .61), Vector2(.45, .61),
]
const EQUIPMENT_WIDTH := {"tent": 1.0, "lantern": .077, "sleeping_bag": .51}
var equipment: Dictionary = {}
var upgraded_tent := false
var upgraded_bag := false
var head: Texture2D
var hat: Texture2D
var glow: GradientTexture2D
var resting_camper: Texture2D
var ground_shadow: GradientTexture2D
var background: Texture2D
var elapsed := 0.0
var sleeping_pet: Control
var pet_id: String=""
var pet_grime:=0.0

func play(state: Dictionary) -> void:
	pet_id=preload("res://ui/components/pet_assets.gd").active(state)
	if not pet_id.is_empty():
		pet_grime=preload("res://ui/components/pet_assets.gd").dirt(state,pet_id)
		sleeping_pet=preload("res://ui/components/pet_view.gd").new()
		add_child(sleeping_pet)
	z_index = 30
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var installed: Dictionary = state.get("field", {})
	var upgrades: Array = state.get("gear_upgrades", [])
	upgraded_tent = "tent" in upgrades
	upgraded_bag = "sleeping_bag" in upgrades
	for id in EQUIPMENT:
		if installed.has(id):
			var suffix := "_upgraded" if id in upgrades else ""
			if id == "lantern" and suffix.is_empty() and not installed.has("tent"):
				suffix = "_ground"
			equipment[id] = load(ART + id + suffix + ".png")
	var character := "male" if state.get("character_id") == "male" else "female"
	head = load(ART + character + ".png")
	hat = load(ART + "hat.png")
	resting_camper = load(ART + character + "_clothing.png")
	ground_shadow = radial_fade(Color("140e1ca6"))
	if equipment.has("lantern"):
		glow = radial_fade(Color("ffd47b58"))
	background = Assets.PINE_NIGHT if state.get("place") == "pine" else LAKE_NIGHT
	queue_redraw()

func radial_fade(color: Color) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([color, Color(color, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5, .5)
	texture.fill_to = Vector2(1, .5)
	return texture

func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()
	if elapsed >= DURATION:
		set_process(false)
		finished.emit()

func draw_art(texture: Texture2D, origin: Vector2, width: float) -> void:
	var extent := Vector2(texture.get_size()) * (width / texture.get_width())
	draw_texture_rect(texture, Rect2(origin, extent), false)

func _draw() -> void:
	if background == null: return
	var cover := maxf(size.x / background.get_width(), size.y / background.get_height())
	var backdrop_size := Vector2(background.get_size()) * cover
	draw_texture_rect(background, Rect2((size - backdrop_size) * .5, backdrop_size), false)
	var width := minf(size.x * .97, size.y * 1.24)
	var base := size * Vector2(.5, .76)
	var tent := equipment.has("tent")
	var lantern := equipment.has("lantern")
	var bag := equipment.has("sleeping_bag")
	if tent:
		if upgraded_tent:
			draw_texture_rect(equipment.tent, Rect2(base + Vector2(-.5, -.76) * width, Vector2(1, .76) * width), false)
		else:
			draw_art(equipment.tent, base + EQUIPMENT.tent * width, EQUIPMENT_WIDTH.tent * width)
	var angled_tent := tent and upgraded_tent
	var sleeper_base := base + Vector2(-.085, -.012) * width if angled_tent else base
	var nose := draw_sleeper(sleeper_base, width * .83 if angled_tent else width, bag)
	if lantern:
		var light_texture: Texture2D = equipment.lantern
		var basic_light := light_texture.resource_path != ART + "lantern_upgraded.png"
		var light_width := (.106 if basic_light else EQUIPMENT_WIDTH.lantern) * width
		var light_size := Vector2(light_texture.get_size()) * (light_width / light_texture.get_width())
		var light_at := EQUIPMENT.lantern if tent else Vector2(.265, -.17)
		if angled_tent: light_at = Vector2(-.082, -.56)
		var light_origin := base + light_at * width
		if not tent and basic_light:
			light_origin.y = base.y - .083 * width - light_size.y
			draw_texture_rect(ground_shadow, Rect2(light_origin + Vector2(-.01 * width, light_size.y - .011 * width),
				Vector2(light_width + .02 * width, .032 * width)), false)
		var glow_center := light_origin + light_size * Vector2(.5, .32 if basic_light and not tent else .64)
		var glow_size := Vector2(.52, .48) * width
		draw_texture_rect(glow, Rect2(glow_center - glow_size * .5, glow_size), false)
		draw_texture_rect(light_texture, Rect2(light_origin, light_size), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color("152a5966"))
	if sleeping_pet!=null:
		var pet_assets=preload("res://ui/components/pet_assets.gd")
		var foot: Vector2=base+pet_assets.sleep_anchor(pet_id,tent,upgraded_tent)*width
		sleeping_pet.configure(pet_id,3,pet_grime,foot,width*pet_assets.sleep_width(pet_id))
	draw_sleep_bubble(nose, width / 220.0)

func draw_sleeper(base: Vector2, width: float, bag: bool) -> Vector2:
	var hat_origin := Vector2(-.166, -.328) if bag else Vector2(-.252, -.172)
	draw_texture_rect(ground_shadow, Rect2(base + (hat_origin + Vector2(-.018, .062)) * width,
		Vector2(.169, .048) * width), false)
	draw_art(hat, base + hat_origin * width, .132 * width)
	var nose: Vector2
	if bag:
		var bag_texture: Texture2D = equipment.sleeping_bag
		var bag_position := EQUIPMENT.sleeping_bag if upgraded_bag else Vector2(-.23, -.39)
		var bag_height := .38 if upgraded_bag else .34
		var bag_rect := Rect2(base + bag_position * width, Vector2(EQUIPMENT_WIDTH.sleeping_bag, bag_height) * width)
		draw_texture_rect(bag_texture, bag_rect, false)
		if upgraded_bag:
			draw_art(head, base + Vector2(.073, -.399) * width, .158 * width)
			# Redraw the quilt collar over the lower edge of the face so the head sits in the hood.
			draw_bag_collar(bag_texture, bag_rect, BAG_COLLAR)
			nose = base + Vector2(.137, -.289) * width
		else:
			var head_at := base + Vector2(.106, -.429) * width
			var tilt := .18
			draw_set_transform(head_at, tilt)
			draw_art(head, Vector2.ZERO, .145 * width)
			draw_set_transform(Vector2.ZERO)
			draw_bag_collar(bag_texture, bag_rect, BASIC_BAG_COLLAR)
			nose = head_at + Vector2(.060, .089).rotated(tilt) * width
	else:
		draw_texture_rect(ground_shadow, Rect2(base + Vector2(-.223, -.144) * width,
			Vector2(.47, .105) * width), false)
		draw_art(resting_camper, base + Vector2(-.207, -.258) * width, .435 * width)
		nose = base + Vector2(.151, -.100) * width
	return nose

func draw_bag_collar(texture: Texture2D, rect: Rect2, uvs: Array) -> void:
	var points := PackedVector2Array()
	for uv: Vector2 in uvs:
		points.append(rect.position + uv * rect.size)
	draw_polygon(points, PackedColorArray([Color.WHITE]), PackedVector2Array(uvs), texture)

func draw_sleep_bubble(origin: Vector2, pixel: float) -> void:
	if elapsed < 1.92:
		var swell := lerpf(1.5, 5.8, smoothstep(0.0, 1.92, elapsed))
		var center := origin + Vector2(-.8, -1) * swell * pixel
		draw_circle(center, swell * pixel, Color("c7ecff8c"), true, -1, true)
		draw_arc(center, swell * pixel, 0, TAU, 24, Color("d7f5ff"), maxf(1.0, pixel * .55), true)
		draw_circle(center - Vector2.ONE * swell * pixel * .25, maxf(.5, pixel * .8), Color("f0fbff"), true, -1, true)
	elif elapsed < 2.25:
		var pop := (elapsed - 1.92) / .33
		var center := origin + Vector2(-4, -6) * pixel
		for ray in range(6):
			var outward := Vector2.from_angle(ray * TAU / 6.0)
			draw_line(center + outward * (5 + 4 * pop) * pixel,
				center + outward * (8 + 6 * pop) * pixel, Color(0.82, 0.95, 1, 1 - pop), maxf(1.0, pixel), true)
