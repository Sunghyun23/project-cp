extends RefCounted

static func polygon(value: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in value: out.append(Vector2(float(p[0]),float(p[1])))
	return out

static func cross(a: Vector2,b: Vector2,c: Vector2) -> float:
	return (b-a).cross(c-a)

static func crosses(a: Vector2,b: Vector2,c: Vector2,d: Vector2) -> bool:
	return cross(a,b,c)*cross(a,b,d)<-.000001 and cross(c,d,a)*cross(c,d,b)<-.000001

static func inside(p: Vector2,points: PackedVector2Array) -> bool:
	return Geometry2D.is_point_in_polygon(p,points)

static func reason(area: Dictionary,center: Vector2,extent: Vector2) -> String:
	if not area.has("ground_polygon"): return ""
	var ground := polygon(area.ground_polygon)
	var corners := PackedVector2Array([center-extent,center+Vector2(extent.x,-extent.y),center+extent,center+Vector2(-extent.x,extent.y)])
	for p in corners:
		if not inside(p,ground): return "잔디·흙바닥 안으로 옮겨 주세요"
	for i in range(ground.size()):
		var p := ground[i]
		if absf(p.x-center.x)<extent.x-.00001 and absf(p.y-center.y)<extent.y-.00001: return "지면 경계에 걸려요"
		for j in range(4):
			if crosses(p,ground[(i+1)%ground.size()],corners[j],corners[(j+1)%4]): return "지면 경계에 걸려요"
	for obstacle in area.get("obstacles",[]):
		var shape := polygon(obstacle.polygon)
		for p in corners:
			if inside(p,shape): return str(obstacle.name)+"에는 놓을 수 없어요"
		for i in range(shape.size()):
			var p := shape[i]
			if absf(p.x-center.x)<=extent.x and absf(p.y-center.y)<=extent.y: return str(obstacle.name)+"에는 놓을 수 없어요"
			for j in range(4):
				if crosses(p,shape[(i+1)%shape.size()],corners[j],corners[(j+1)%4]): return str(obstacle.name)+"에는 놓을 수 없어요"
	return ""
