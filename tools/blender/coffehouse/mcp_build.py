"""Send authored coffehouse geometry through the existing Blender MCP server, keeping safe mode on."""
import asyncio
import json
import os
import sys
from pathlib import Path
from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
VERSION = os.environ.get('SEA_CFH_VERSION', 'v002')
OUT = ROOT / 'art_source/scenes/coffehouse' / VERSION
PALETTE = ROOT / 'art_source/shared/palettes/sea_cozy_8x8_512.png'
STAGES = ('mesh', 'boat', 'arch', 'fittings', 'furniture', 'plants', 'house', 'motion')
STAGE_FILES = {
    'boat': ('boat.py',), 'arch': ('arch.py',), 'fittings': ('fittings.py',),
    'furniture': ('furniture.py',), 'plants': ('plants.py',), 'house': ('house.py',),
    'motion': ('motion.py',),
}


def palette_colors():
    meta = json.loads(PALETTE.with_suffix('.json').read_text(encoding='utf-8'))
    return {cell['name']: cell['row'] * 8 + cell['column'] for cell in meta['cells']}


def builder_map(parts):
    """组件键 -> build_* 函数名。safe-mode 要求裸名调用目标必须是同一脚本内的 def。"""
    import re
    names = []
    for name, text in parts.items():
        if name in ('house', 'motion'):
            continue
        names += re.findall(r'^def (build_[a-z_]+)\(\):', text, re.M)
    return {name[len('build_'):]: name for name in names}


def build_codes():
    plan = json.loads((OUT / 'component_plan.json').read_text(encoding='utf-8'))
    constants = ('PALETTE = %r\nDEST = %r\nCOLORS = %r\nPLAN = %r\nLAYOUT = %r\nBASE_SOURCE = %r\n'
                 % (str(PALETTE), str(OUT / 'coffehouse.blend'), palette_colors(), plan['components'],
                    plan.get('layout_revision', {}), str(OUT.parent / 'v001/coffehouse.blend')))
    mesh = (HERE / 'mesh.py').read_text(encoding='utf-8')
    parts = {name: (HERE / (name + '.py')).read_text(encoding='utf-8') for name in
             ('boat', 'arch', 'fittings', 'furniture', 'plants', 'house', 'motion')}
    table = builder_map(parts)
    groups = plan['components']
    planned = {key for keys in groups.values() for key in keys}
    missing = sorted(planned - set(table))
    extra = sorted(set(table) - planned)
    if missing or extra:
        raise SystemExit(f'builder/plan mismatch: missing {missing}; extra {extra}')

    def registry(keys):
        """只生成 def build_all()：字典在模块层求值会早于 builder def，且 safe-mode 拒绝计算调用目标。"""
        rows = ['def build_all():']
        for key in keys:
            rows.append('    %s()' % table[key])
        return '\n'.join(rows) + '\n'

    head = ('ARCHITECTURE_BUILDERS = %r\nFURNITURE_BUILDERS = %r\nPLANT_BUILDERS = %r\n'
            % (groups['architecture'], groups['furniture'], groups['plants']))
    house = parts['house']
    # Each operation has only the functions it uses. Keep the modelling stages
    # below the server's script-size limit; animation belongs to assembly only.
    preparation = (house[:house.index('def path(')] + '\n' +
                   house[house.index('def initialize():'):house.index('def finish_assembly():')])
    common = constants + mesh + '\n' + head
    codes = {
        'architecture': (common + registry(groups['architecture']) + parts['boat'] + '\n' + parts['arch'] + '\n'
                         + parts['fittings'] + '\n' + preparation + '\ninitialize()\nbuild_all()\n'),
        'interior': (common + registry(groups['furniture'] + groups['plants']) + parts['furniture'] + '\n'
                     + parts['plants'] + '\n' + preparation + '\nrecover()\nbuild_all()\n'),
        'assembly': (common + parts['motion'] + '\n' + house + '\nfinish_assembly()\n'),
    }
    return codes


def report(out):
    texts = [x.text for x in out.content if x.type == 'text']
    for text in texts:
        print(text, flush=True)
    if out.isError or any(('error' in t.lower() and 'warning' not in t.lower()) or 'rejected' in t.lower() for t in texts):
        raise RuntimeError('Blender MCP did not complete the stage')


async def main():
    conf = json.loads((Path.home() / '.workbuddy/mcp.json').read_text())['mcpServers']['blender']
    server = StdioServerParameters(command=conf['command'], env={**os.environ, **conf['env']})
    codes = build_codes()
    from blender_mcp.safe_mode import validate_code
    for name, code in codes.items():
        validate_code(code)
        print(f'safe-mode OK: {name} ({len(code)} bytes)', flush=True)
    if '--validate' in sys.argv:
        return
    steps = [v for v in sys.argv[1:] if v in codes] or list(codes)
    prompt = ('按照参考图的图纸，在 Blender 中通过 MCP 完成这艘船形咖啡屋的外观、室内家具与花草制作，'
              '并制作组件从上到下落到位的组装动画。')
    async with stdio_client(server) as (r, w):
        async with ClientSession(r, w) as c:
            await c.initialize()
            for step in steps:
                out = await c.call_tool('execute_blender_code',
                                        arguments={'code': codes[step], 'user_prompt': prompt})
                print(f'== {step} ==', flush=True)
                report(out)


if __name__ == '__main__':
    asyncio.run(main())
