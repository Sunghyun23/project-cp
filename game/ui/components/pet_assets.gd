extends RefCounted
const IDS=["dog","husky"]
const ROOT="res://assets/pixel/pets/"
static var metadata: Dictionary={}
static var textures: Dictionary={}
static func active(state: Dictionary) -> String:
	var id: String=state.get("pet_choice","")
	if id=="cat": id="husky"
	return id if id in IDS and int(state.get("pet_choice_week",0))==int(state.get("week",1)) else ""
static func dirt(state: Dictionary,id: String) -> float:
	var profiles: Dictionary=state.get("pet_dirt_ms",{})
	return clampf(float(profiles.get(id,profiles.get("cat",0) if id=="husky" else 0))/180000.0,0,1)
static func caption(id: String) -> String:
	return "시바견" if id=="dog" else "시베리안 허스키"
static func data(id: String) -> Dictionary:
	if not metadata.has(id): metadata[id]=JSON.parse_string(FileAccess.get_file_as_string(ROOT+id+"/asset.json"))
	return metadata[id]
static func world_width(id: String) -> float:
	return float(data(id).get("visual_world_width",1.45))
static func sleep_width(id: String) -> float:
	return float(data(id).interaction.get("sleep_width_tent_ratio",.18))
static func sleep_anchor(id: String,tent: bool,upgraded: bool) -> Vector2:
	var key: String="upgraded" if tent and upgraded else "starter" if tent else "no_tent"
	var at: Array=data(id).interaction.sleep_anchors[key]
	return Vector2(at[0],at[1])
static func texture(id: String,pose: int=0,dirty: bool=false) -> Texture2D:
	if id not in IDS: return null
	data(id)
	var key: String="%s_%d_%s"%[id,pose,dirty]
	if not textures.has(key):
		var meta: Dictionary=metadata[id]
		var index:=posmod(pose,4)+(4 if dirty else 0)
		var r: Array=meta.frames[index].region_px
		var result:=AtlasTexture.new();result.atlas=load(ROOT+id+"/"+str(meta.get("sheet","sprites.png")))
		result.region=Rect2(r[0],r[1],r[2],r[3]);textures[key]=result
	return textures[key]
