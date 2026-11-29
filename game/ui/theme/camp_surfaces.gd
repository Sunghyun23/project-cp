extends RefCounted

const WOOD_HUD = preload("res://assets/ui/wood-hud.png")
const WOOD_SIGN = preload("res://assets/ui/wood-sign.png")
const WOOD_DOCK = preload("res://assets/ui/wood-dock.png")
const PLACE_FRAME = preload("res://assets/ui/place-frame.png")
const PLACE_PAPER = preload("res://assets/ui/place-paper.png")
const CLIPBOARD = preload("res://assets/ui/clipboard-paper.png")
const CLIP = preload("res://assets/ui/clipboard-clip.png")
const COIN = preload("res://assets/ui/coin.png")
const HEART = preload("res://assets/ui/heart.png")

static func panel(texture: Texture2D, inset: Vector4 = Vector4(10, 8, 10, 8)) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	var has_vines := texture in [WOOD_HUD, WOOD_SIGN, WOOD_DOCK]
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, (31 if side in [SIDE_LEFT, SIDE_RIGHT] else 24) if has_vines else 13)
		if has_vines: style.set_expand_margin(side, 4)
		style.set_content_margin(side, inset[side])
	return style

static func icon(texture: Texture2D, extent: Vector2) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.custom_minimum_size = extent
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node
