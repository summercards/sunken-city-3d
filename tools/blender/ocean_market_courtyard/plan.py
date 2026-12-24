from pathlib import Path
import json, hashlib, math, shutil
R=Path(__file__).resolve().parents[3]; D=R/'art_source/scenes/ocean_market_courtyard/v001'
ref=Path.home()/'.workbuddy/clipboard-images/clipboard-2026-11-27T12-28-03-327Z-91a71051.jpg'
if not (D/'reference.jpg').exists(): shutil.copyfile(ref,D/'reference.jpg')
rows='''pontoon|砌块基座与护板|foundation|underwater
deck|错角临水平台|deck|above_water
dock|登岸木板栈桥|deck|above_water
fender|护舷吊胎|marine|above_water
cleat|系泊桩|marine|above_water
post|方形承重柱|frame|above_water
shop_shell|首层铺面砖壳|floor_shell|above_water
home_shell|二层住宅砖壳|floor_shell|above_water
roof_room|屋顶小屋砖壳|floor_shell|above_water
floor|二层楼板与木地坪|floor|above_water
roof|屋顶露台与铺砖|floor|above_water
red_roof|珊瑚色斜瓦屋顶|pitched_tile|above_water
bay_roof|窗湾斜瓦檐|pitched_tile|above_water
stairs|青绿外楼梯|access|above_water
roof_stairs|后侧上屋顶梯|access|above_water
rail|屋顶格栅栏杆|guard|above_water
landing|二层侧廊平台|guard|above_water
window|百叶木窗|window|above_water
small_window|小方窗|window|above_water
bay|出挑木框窗湾|window|above_water
door|木框开扇门|door|above_water
awning|珊瑚米白店棚|awning|above_water
side_awning|青绿米白门棚|awning|above_water
sail|曲面布帆及方杆|shade|above_water
umbrella|露台圆伞|shade|null
tank|架高储水罐与管道|utilities|above_water
ac|室外空调|utilities|above_water
laundry|晾衣绳与布片|laundry|null
counter|商铺木柜台|retail|null
shelf|货架及商品|retail|null
stall|临街陈列柜|retail|null
table|布桌|furniture|null
chair|方木椅|furniture|null
bed|床铺与织物|bedroom|null
nightstand|床头矮柜|bedroom|null
rug|织纹地毯|bedroom|null
partition|盥洗间隔断|interior_fixed|above_water
bath|盥洗间家具|interior_fixed|above_water
crate|木板箱|vessel|null
planter|方形花箱|vessel|null
pot|陶盆|vessel|null
foliage|宽叶盆植|foliage|null
vine|垂挂藤蔓|foliage|null
flowers|花束|foliage|null'''
parts=[]
for line in rows.splitlines():
 k,n,f,w=line.split('|'); parts.append(dict(component_id='SEA-SCENE-OMC-'+k.upper().replace('_','-'),slug=k,name=n,component_family=f,category='flora' if f=='foliage' else 'building' if w!='null' else 'fixture',building_class=None if w=='null' else w,origin='measured_bottom_xy_center',front_axis='-Y',allowed_rotations_z_deg=[0,90,180,270],scope='scene_local',collision='none_visual_only' if w in ('underwater','null') else 'runtime_facility_projection_pending'))
# Points picked on the 1080-wide display of the 1672-wide source, top-left origin; original-image coordinates are stored as well.
marks=[('front_deck',(492,127),(622,127),'platform_x'),('front_body',(507,119),(612,119),'building_x'),('front_lower',(608,120),(608,87),'story_pitch'),('front_upper',(608,87),(608,55),'story_pitch'),('side_deck',(653,126),(769,126),'platform_y'),('side_body',(672,119),(750,119),'building_y'),('front_red_awning',(546,89),(613,89),'awning_span'),('roof_tank_diameter',(583,31),(604,31),'tank_diameter'),('roof_room_axo_width',(137,122),(201,105),'shape_only'),('roof_side_stair',(80,554),(111,522),'shape_only'),('bed_plan',(725,212),(749,227),'shape_only')]
measure=[]
for n,a,b,use in marks:
 p=[[(round(x*1672/1080,1)),(round(y*941/608,1))] for x,y in (a,b)];measure.append(dict(feature=n,display_xy=[a,b],source_image_xy=p,display_length_px=round(math.dist(a,b),2),use=use))
plan=dict(schema='sea.scene.component_plan',version='v001',status='frozen_before_production_geometry',frozen_date='2026-11-27',feature_id='SEA-ASSET',reference='reference.jpg',reference_sha256=hashlib.sha256((D/'reference.jpg').read_bytes()).hexdigest(),reference_license='pending_user_reference_rights_review',building_class='above_water',standard='.agents/skills/sea-scene-component-authoring/SKILL.md',reference_measurements=dict(source_px=[1672,941],display_px=[1080,608],points=measure,reading_error_display_px=3,method='Approximate edge picks. Compare ratios within each panel; independent drawings and foreshortening prevent a single global scale. Set meter scale by 5.1m floor pitch.'),dimensions_assumption=dict(platform_xy_m=[19.2,14.4],main_shell_xy_nominal_m=[15.6,9.8],deck_top_z_m=.3,deck_bottom_z_m=.1,waterline_z_m=0,level2_z_m=5.4,terrace_z_m=10.5,story_pitch_m=5.1,net_height_m=4.9,slab_thickness_m=.2,main_post_xy_m=[.5,.5],roof_room_clear_m=3.1,door_frame_h_w_m=[3.1,1.8],stair_clear_width_m=1.5,red_awning_span_m=9.8,tank_diameter_m=2.9),component_budget=dict(limit=50,planned=len(parts)),components=parts,animation=dict(name='Component Drop In',frame_range=[1,150],fps=30),exclusions=['grass','water_mesh','interior_light_fixture','interior_light_object','people','animals'])
(D/'component_plan.json').write_text(json.dumps(plan,ensure_ascii=False,indent=2)+'\n')
