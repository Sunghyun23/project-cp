extends RefCounted
const ROOT="res://assets/pixel/pets/"
static var metadata: Dictionary={}
static var textures: Dictionary={}
static func active(state: Dictionary) -> String:
	var id: String=state.get("pet_choice","")
	return id if id in ["dog","cat"] and int(state.get("pet_choice_week",0))==int(state.get("week",1)) else ""
static func dirt(state: Dictionary,id: String) -> float:
	return clampf(float(state.get("pet_dirt_ms",{}).get(id,0))/180000.0,0,1)
static func caption(id: String) -> String:
	return "복실 강아지" if id=="dog" else "복실 고양이"
static func texture(id: String,pose: int=0,dirty: bool=false) -> Texture2D:
	if id not in ["dog","cat"]: return null
	if not metadata.has(id): metadata[id]=JSON.parse_string(FileAccess.get_file_as_string(ROOT+id+"/asset.json"))
	var key: String="%s_%d_%s"%[id,pose,dirty]
	if not textures.has(key):
		var meta: Dictionary=metadata[id]
		var index:=posmod(pose,4)+(4 if dirty else 0)
		var r: Array=meta.frames[index].region_px
		var result:=AtlasTexture.new();result.atlas=load(ROOT+id+"/sprites.png")
		result.region=Rect2(r[0],r[1],r[2],r[3]);textures[key]=result
	return textures[key]
