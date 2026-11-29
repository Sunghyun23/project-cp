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
const EQUIPMENT_WIDTH := {"tent": 1.0, "lantern": .077, "sleeping_bag": .51}
var equipment: Dictionary = {}
var head: Texture2D
var hat: Texture2D
var glow: GradientTexture2D
var resting_camper: Texture2D
var ground_shadow: GradientTexture2D
var background: Texture2D
var elapsed := 0.0

func play(state: Dictionary) -> void:
	z_index = 30
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var cargo: Dictionary = state.get("cargo", {})
	var upgrades: Array = state.get("gear_upgrades", [])
	for id in EQUIPMENT:
		if cargo.has(id):
			equipment[id] = load(ART + id + ("_upgraded" if id in upgrades else "") + ".png")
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
		draw_art(equipment.tent, base + EQUIPMENT.tent * width, EQUIPMENT_WIDTH.tent * width)
	var hat_origin := Vector2(-.166, -.328) if bag else Vector2(-.252, -.172)
	draw_texture_rect(ground_shadow, Rect2(base + (hat_origin + Vector2(-.018, .062)) * width,
		Vector2(.169, .048) * width), false)
	draw_art(hat, base + hat_origin * width, .132 * width)
	var nose: Vector2
	if bag:
		var bag_texture: Texture2D = equipment.sleeping_bag
		var bag_rect := Rect2(base + EQUIPMENT.sleeping_bag * width, Vector2(EQUIPMENT_WIDTH.sleeping_bag, .38) * width)
		draw_texture_rect(bag_texture, bag_rect, false)
		draw_art(head, base + Vector2(.073, -.399) * width, .158 * width)
		# Redraw the quilt collar over the lower edge of the face so the head sits in the hood.
		var collar := PackedVector2Array()
		for point in BAG_COLLAR:
			collar.append(bag_rect.position + point * bag_rect.size)
		draw_polygon(collar, PackedColorArray([Color.WHITE]), PackedVector2Array(BAG_COLLAR), bag_texture)
		nose = base + Vector2(.137, -.289) * width
	else:
		draw_texture_rect(ground_shadow, Rect2(base + Vector2(-.223, -.144) * width,
			Vector2(.47, .105) * width), false)
		draw_art(resting_camper, base + Vector2(-.207, -.258) * width, .435 * width)
		nose = base + Vector2(.151, -.100) * width
	if lantern:
		var light_at := EQUIPMENT.lantern if tent else Vector2(.265, -.17)
		var light_origin := base + light_at * width
		draw_texture_rect(glow, Rect2(light_origin + Vector2(-.225, -.08) * width, Vector2(.52, .48) * width), false)
		draw_art(equipment.lantern, light_origin, EQUIPMENT_WIDTH.lantern * width)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color("152a5966"))
	draw_sleep_bubble(nose, width / 220.0)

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
