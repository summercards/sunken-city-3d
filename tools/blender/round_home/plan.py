"""Freeze the eight tableaux before building meshes. Run from the sea root."""
import hashlib,json
from pathlib import Path
src=Path('art_source/scenes/round_home/v003')
ref=Path('sea-work/ranch_concepts/modern/low/lush/rooted')
def digest(path): return hashlib.sha256(path.read_bytes()).hexdigest()
groups='Storey Drum WindowFrames Sills Piles StairBraces Slab Apron RearPaving Guard Glazing Ironwork Repair RuptureWest RuptureCenter RuptureEast RuptureTower RuptureGreenhouse Wind RainTank Pavilion Dome DomeGlass Deck Trellis Solar SaltGarden GreenRoof Meadow Ivy Flowers Tree Animals'.split()
plan=dict(asset_id='SEA-SCENE-ORF7-ROUND',version='v003',building_class='above_water',
    inputs={p.name:digest(p) for p in [ref/'roots.jpg',*sorted(ref.glob('stage?.jpg'))]},
    stages=['旧楼','缺砖','新芽','扎根','漂流猫','海鸟','雏鸟','归巢'],
    basis='Blender X,-Z,Y from Models local XYZ. metres. front -Y. orientation and scale retained, 8m west translation in Main',
    stylized_form='Full 96-bay R21.30 circular high rise. Old repairs are inset around the central tile. Glazing recessed behind mullions, transoms, steel guards and framed piers. Regional fracture meshes. Weathered salt, algae, boarded glass. No sand.',
    visual_priorities=['roof 10.20, tide 6.862, full rim 21.04, western terrace 10.56','front stair at 33.75 degrees and cat refuge at -37.5','one missing tile over old soil centred on (-1.075, -1.145)','main shells separated from vines, circular rail, glass and services'],
    atlas=dict(model='gemini-nano-banana-3',source='maps/swatch.jpg',hash=digest(src/'maps/swatch.jpg'),grid=4,pad=10,commercial_review='pending',standard='海上整屋制作流程 · 1024 PBR'),
    components=[dict(asset_id='SEA-SCENE-ORF7-ROUND-'+key.upper(),family=key,front_axis='-Y',origin='bottom_center',bevel=dict(segments=1,radius_m=.025),thickness_m=.2 if key in ['Deck','RearPaving'] else .16,building_class='underwater' if key=='Storey' else 'above_water') for key in groups])
(src/'component_plan.json').write_text(json.dumps(plan,ensure_ascii=False,indent=2)+'\n')
