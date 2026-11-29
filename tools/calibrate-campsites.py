"""실제 원화에서 분석한 지면·바위를 고정 대각선 게임 좌표로 등록한다."""
from pathlib import Path
import json, math

root=Path('server/src/main/resources/gameplay/campsites.json')
data=json.loads(root.read_text())
shapes={
 'lake': {
  'ground': [[340,575],[690,535],[1035,500],[1390,496],[1645,540],[1668,580],[1668,690],[1620,738],[1505,755],[1430,810],[1348,835],[1300,925],[1080,938],[490,938],[430,900],[310,840],[250,790],[230,715],[205,655],[220,610]],
  'rocks': [
   [[1460,691],[1503,682],[1547,701],[1532,719],[1471,724]],
   [[1224,823],[1287,812],[1339,833],[1317,853],[1244,855]],
   [[1584,594],[1635,580],[1671,597],[1671,647],[1605,649],[1567,626]],
   [[241,722],[306,710],[357,731],[354,758],[266,762],[241,747]]
  ],'wait':[440,650]
 },
 'pine': {
  'ground': [[220,530],[360,510],[555,484],[690,480],[785,535],[1100,525],[1320,518],[1540,515],[1660,540],[1668,620],[1575,665],[1475,732],[1420,800],[1330,850],[1270,925],[1050,938],[480,938],[400,880],[280,840],[230,760],[190,690],[105,660],[105,600],[160,565]],
  'rocks': [[[62,607],[122,596],[159,625],[122,650],[65,650]]],
  'wait':[430,650]
 }
}
ppu=60.0
def world(p):
 dx=(p[0]-820)/(ppu/math.sqrt(2));dy=(p[1]-560)/(ppu/(2*math.sqrt(2)))
 return [round((dx+dy)/2,5),round((dy-dx)/2,5)]
def area(points):
 return abs(sum(p[0]*points[(i+1)%len(points)][1]-points[(i+1)%len(points)][0]*p[1] for i,p in enumerate(points)))/2
for name,shape in shapes.items():
 site=data['sites'][name];site['revision']=3
 ground=[world(p) for p in shape['ground']]
 site['placement'].update({
  'min':[math.floor(min(p[0] for p in ground)*4)/4,math.floor(min(p[1] for p in ground)*4)/4,0],
  'max':[math.ceil(max(p[0] for p in ground)*4)/4,math.ceil(max(p[1] for p in ground)*4)/4,0],
  'blocked':[], 'ground_polygon':ground,
  'obstacles':[{'id':f'rock_{i+1}','name':'바위','polygon':[world(p) for p in poly]} for i,poly in enumerate(shape['rocks'])]
 })
 site['view'].update({'yaw_degrees':45,'elevation_degrees':30,'art_projection':{
  'canvas_px':[1672,941],'world_zero_px':[820,560],'pixels_per_unit':ppu,
  'focus_px':[890,710], 'actor_wait_world':[round(v*4)/4 for v in world(shape['wait'])],
  'ground_polygon_px':shape['ground'],'obstacle_polygons_px':shape['rocks'],
  'source_image':f'game/assets/pixel/campsite-{ "day" if name=="lake" else "pine" }-terrain.png',
  'analysis':'원화의 잔디·흙바닥 경계와 바위를 수동 분석. 꽃·짧은 풀은 장식이며 통행/배치 장애물로 제외하지 않음.',
  'usable_area_units2':round(area(ground)-sum(area(o['polygon']) for o in site['placement']['obstacles']),2)
 }})
 print(name,site['placement']['min'],site['placement']['max'],site['view']['art_projection']['usable_area_units2'])
root.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')
Path('game/data/campsites.json').write_bytes(root.read_bytes())
