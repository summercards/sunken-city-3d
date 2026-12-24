#!/usr/bin/env python3
"""Build the independent offshore blockouts. Defaults to a read-only comparison.

Run with --write to create missing scenes. To replace an existing generated scene
after reviewing its edits, also pass --replace and select its code explicitly.
All placement is in metres; landmark coordinates are relative to the seabed.
"""
import argparse
import math
import random
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / 'godot/scenes/underwater/offshore'
PLAN = ROOT / 'docs/features/dive/whitebox_routes.md'
REGION = 'res://src/diving/offshore_region.gd'
# Cold shaded stone, porcelain edges and a little warm light for navigation.
PALETTE = dict(abyss='22465f', rock='325b73', shale='457991', sand='6c9ba5',
               ice='b5d6d9', slate='28516b', blue='4682a6', enamel='86b7ce',
               teal='368488', bronze='bd946b', deep='14364e', coral='c08169',
               lamp='ffcf86', glow='6ae4df', violet='716b95')
SIDES = (-1, 1)
ORIGIN = (0, 0, 0)


def number(v):
    return str(round(v, 5)) if abs(v) > 0.000005 else '0'


def vec(x, y, z):
    return 'Vector3(' + ', '.join(map(number, (x, y, z))) + ')'


def color(rgb):
    return 'Color(' + ', '.join(number(v / 255) for v in bytes.fromhex(rgb)) + ', 1)'


def polar(a, radius):
    return math.sin(math.radians(a)) * radius, math.cos(math.radians(a)) * radius


def scene_definitions():
    # The design sheet owns the labels and the depths, not a private data copy.
    result = {}
    for line in PLAN.read_text(encoding='utf8').splitlines():
        if re.match(r'^\| [NSWE]{1,2}[1-4] ', line):
            fields = [x.strip() for x in line.strip('|').split('|')]
            code, title = fields[0].split(' ', 1)
            result[code] = title, int(re.findall(r'\d+', fields[-1])[-1])
    if set(result) != set(BUILDERS):
        raise ValueError('Check the offshore design rows against BUILDERS.')
    return result


class Scene:
    """A self-contained scene with instanced primitive resources, editable bodies."""

    def __init__(self, code, title, depth):
        self.code, self.depth = code, depth
        self.rng = random.Random(code)
        self.resources, self.nodes = {}, []
        self.counts = Counter()
        self.group = '.'
        self.eye, self.target = (25, 26, 58), (0, 10, 0)
        # 2026-12-21：外海各环外沿 1500→2200 m 后，海底白盒水平尺寸同步 22/15 倍（水深与家园不变）。
        self.scale = 22 / 15
        self.nodes.append(f'[node name="Offshore{code}" type="Node3D"]\n'
                          f'script = ExtResource("1_map")\nmap_id = "dive_offshore_{code.lower()}"\n'
                          f'label = "{title}"\nmax_depth_m = {depth}.0')
        fog = 0.0036 if code.endswith('4') else 0.005
        env = self.resource('Environment', f'''background_mode = 1
background_color = Color(0.046, 0.167, 0.255, 1)
ambient_light_source = 2
ambient_light_color = Color(0.61, 0.78, 0.95, 1)
ambient_light_energy = 1.05
fog_enabled = true
fog_light_color = Color(0.11, 0.32, 0.44, 1)
fog_light_energy = 0.85
fog_density = {fog}
fog_sky_affect = 0.72''')
        self.node('WorldEnvironment', 'WorldEnvironment', fields='environment = ' + env)
        self.node('Camera', 'Camera3D', (0, -3, 12), (-12, 0, 0),
                  'fov = 66.0\nnear = 0.06\nfar = 1600.0')
        self.node('DiverVisual', 'Node3D')
        self.node('Sun', 'DirectionalLight3D', angles=(-49, -33, 0),
                  fields='light_color = Color(0.93, 0.98, 1, 1)\nlight_energy = 1.48')
        self.node('Rim', 'DirectionalLight3D', angles=(-21, 149, 0),
                  fields='light_color = Color(0.49, 0.83, 1, 1)\nlight_energy = 0.67')
        surface = self.resource('StandardMaterial3D', 'cull_mode = 2\nshading_mode = 0\n'
                                'albedo_color = Color(0.23, 0.55, 0.66, 1)')
        plane = self.resource('PlaneMesh', f'material = {surface}\nsize = Vector2(860, 860)')
        self.node('Water', 'MeshInstance3D', fields=f'mesh = {plane}\ncast_shadow = 0')

    def resource(self, kind, fields):
        key = kind, fields
        if key not in self.resources:
            self.resources[key] = f'{kind}_{len(self.resources)+1}'
        return f'SubResource("{self.resources[key]}")'

    def node(self, name, kind, pos=ORIGIN, angles=ORIGIN, fields='', parent='.'):
        line = f'[node name="{name}" type="{kind}" parent="{parent}"]'
        if pos != ORIGIN:
            line += '\nposition = ' + vec(*pos)
        if angles != ORIGIN:
            line += '\nrotation = ' + vec(*map(math.radians, angles))
        if fields:
            line += '\n' + fields
        self.nodes.append(line)

    def section(self, name, x=0, y=0, z=0, turn=ORIGIN):
        # Main landmark datum, 60 m north of the surface origin.
        self.group = name
        s = self.scale
        self.node(name, 'Node3D', (x * s, y - self.depth, (z - 60) * s), turn)

    def solid(self, name, pos, dims, tone, turn=ORIGIN, sides=0):
        assert min(dims) > 0
        s = self.scale
        pos = (pos[0] * s, pos[1], pos[2] * s)
        props = 'albedo_color = ' + color(PALETTE[tone]) + '\nroughness = 0.84'
        if tone in ('glow', 'lamp'):
            props += '\nemission_enabled = true\nemission = ' + color(PALETTE[tone])
        mat = self.resource('StandardMaterial3D', props)
        if sides:
            radius, height = dims
            radius = radius * s
            form = f'radius = {number(radius)}\nheight = {number(height)}'
            body = self.resource('CylinderShape3D', form)
            form = (f'top_radius = {number(radius)}\nbottom_{form}\n'
                    f'radial_segments = {sides}\nrings = 1')
            kind = 'CylinderMesh'
        else:
            w, h, d = dims
            form = 'size = ' + vec(w * s, h, d * s)
            body = self.resource('BoxShape3D', form)
            kind = 'BoxMesh'
        mesh = self.resource(kind, f'material = {mat}\n{form}')
        self.counts[name] += 1
        name = f'{name}_{self.counts[name]:03}'
        self.node(name, 'StaticBody3D', pos, turn, 'collision_layer = 1', self.group)
        path = self.group + '/' + name
        self.node('Mesh', 'MeshInstance3D', fields='mesh = ' + mesh, parent=path)
        self.node('Collision', 'CollisionShape3D', fields='shape = ' + body, parent=path)

    def box(self, name, x, y, z, w, h, d, tone='shale', turn=ORIGIN):
        self.solid(name, (x, y, z), (w, h, d), tone, turn)

    def drum(self, name, x, y, z, r, h, tone='shale', sides=16, turn=ORIGIN):
        self.solid(name, (x, y, z), (r, h), tone, turn, sides)

    def beam(self, name, start, end, size, tone):
        s = self.scale
        start = (start[0] * s, start[1], start[2] * s)
        end = (end[0] * s, end[1], end[2] * s)
        size = size * s
        dx, dy, dz = (b - a for a, b in zip(start, end))
        mid = [(a + b) / 2 for a, b in zip(start, end)]
        length = math.hypot(dx, dy, dz)
        angles = (math.degrees(math.acos(dy / length)), math.degrees(math.atan2(dx, dz)), 0)
        self.box(name, *mid, size, length, size, tone, angles)

    def arc(self, name, y, radius, width, height, tone, count=20, span=360, start=0, z=0):
        step = span / count
        length = 2 * (radius + width / 2) * math.tan(math.radians(step / 2))
        for i in range(count):
            a = start + step * (i + .5)
            px, pz = polar(a, radius)
            self.box(name, px, y + .012 * (i % 2), pz + z, length, height, width, tone, (0, a, 0))

    def gate(self, x, y, z, width, height, tone='blue'):
        for side in SIDES:
            self.box('Post', x + side * width / 2, y + height / 2, z, 2, height, 2, tone)
            self.box('Plinth', x + side * width / 2, y + 1, z, 3.4, 2, 3.4, 'rock')
        self.box('Lintel', x, y + height, z, width + 4, 2, 3, tone)
        self.box('Waymark', x, y + height, z + 1.55, width * .45, .6, .28, 'lamp')

    def light(self, x, y, z, h=5, tone='lamp'):
        self.drum('LanternPole', x, y + h / 2, z, .36, h, 'deep', 8)
        self.drum('Lantern', x, y + h, z, .83, 1.8, tone, 8)
        self.drum('Cap', x, y + h + 1, z, 1, .34, 'bronze', 8)

    def finish(self):
        s = self.scale
        for key, (x, y, z) in [('ReviewEye', self.eye), ('ReviewTarget', self.target)]:
            self.node(key, 'Marker3D', (x * s, y - self.depth, (z - 60) * s))
        head = [f'[gd_scene load_steps={len(self.resources)+2} format=3]',
                f'[ext_resource type="Script" path="{REGION}" id="1_map"]']
        resources = [f'[sub_resource type="{kind}" id="{name}"]\n{fields}'
                     for (kind, fields), name in self.resources.items()]
        return '\n\n'.join(head + resources + self.nodes) + '\n'


def basin(s):
    """The complete entrance column remains clear above the continuous sand bed."""
    s.section('Basin')
    s.box('Bed', 0, -2, 60, 400, 4, 400, 'sand')
    # Keep the front of the basin open for entry and manoeuvring.
    major = s.code.endswith('4')
    for i in range(19):
        a = 53 + 14 * i
        radius = s.rng.uniform(78, 107) if not major else s.rng.uniform(107, 122)
        x, z = polar(a, radius)
        if 0 < z and abs(x) < 57:
            continue
        h = s.rng.randint(19, min(87, s.depth - 6))
        w = s.rng.randint(13, 22)
        if s.code == 'N4' and abs(z) < 48:
            x *= 1.32
        s.drum('ColumnarReef', x, h / 2, z, w, h, s.rng.choice(['rock', 'abyss', 'shale']), 8)
        s.drum('Terrace', x * .83, h * .18, z * .83, w * .73, h * .36, 'rock', 9)
    for i in range(20):
        x = s.rng.choice(SIDES) * s.rng.randint(30, 72)
        z = s.rng.randint(-49, 56)
        r = s.rng.randint(2, 6)
        s.drum('Shingle', x, .35, z, r, s.rng.uniform(1, 2.2), 'shale', 7)
    # Two asymmetric, lit moorings give a visual bearing even at the shallowest entry.
    s.section('Descent', y=s.depth, z=60)
    side = -1 if s.code.startswith(('S', 'W')) else 1
    for sign in SIDES:
        x = sign * (15 if sign == side else 22)
        z = 3 if sign == side else -10
        s.drum('Float', x, -3.2, z, 2.1, 5, 'teal' if sign < 0 else 'blue', 12)
        s.drum('Stripe', x, -3.3, z, 2.19, 1.1, 'lamp' if sign == side else 'glow')
        s.drum('Mooring', x, -11, z, .23, 12, 'ice', 8)
        s.box('Fin', x, -16, z, 4, 1.5, 1.2, 'bronze', (0, 0, sign * 32))
    # Offset cable, not a second controller or an interaction.
    x = side * 32
    s.drum('Cable', x, -s.depth / 2, 9, .34, s.depth, 'ice', 8)
    for y in range(7, s.depth, 26 if not major else 38):
        s.drum('CableLight', x, -y, 9, 1.1, 2, 'glow', 10)
    s.drum('Foot', x, -s.depth + 1, 9, 4, 2, 'slate')
    s.section('Landmark')


def arcade(s, x, z, width, h):
    s.box('Townhouse', x, h / 2, z, width, h, 11, 'blue' if x > 0 else 'shale')
    s.box('Roof', x, h, z, width + 2, 1.4, 13, 'slate')
    for i in range(4, h, 7):
        s.box('Cornice', x, i, z + 5.65, width + 1, .55, .75, 'enamel')
        for side in SIDES:
            s.box('Window', x + side * width / 4, i - 1.5, z + 5.53, width * .29,
                  1.8, .3, 'glow' if i == 4 else 'deep')


def lattice(s, x, z, height, bays):
    span = height / bays
    for side in SIDES:
        for dz in SIDES:
            s.box('SteelLeg', x + side * 5, height / 2, z + dz * 5, 1, height, 1, 'slate')
    for i in range(bays):
        y = span * i
        s.box('Landing', x, y + span, z, 14, 1.1, 14, 'teal' if i % 2 else 'enamel')
        s.beam('Lattice', (x - 5, y, z + 5), (x + 5, y + span, z + 5), .6, 'bronze')
        s.beam('Lattice', (x + 5, y, z + 5), (x - 5, y + span, z + 5), .6, 'ice')
        s.beam('Lattice', (x + 5, y, z - 5), (x + 5, y + span, z + 5), .7, 'blue')
        s.box('Beacon', x, y + span + .8, z + 6, 4, .6, .8, 'lamp')


def library(s):
    s.eye, s.target = (30, 55, 95), (0, 23, 0)
    s.section('RadioTower')
    lattice(s, -45, 60, 302, 17)
    s.box('Antenna', -45, 307, 60, 1, 12, 1, 'bronze')
    for i in range(5):
        s.section(f'Gallery{i+1}', y=9*i)
        s.arc('RingFloor', .18, 33.5, 31, .7, ['blue', 'shale', 'teal', 'blue', 'enamel'][i])
        s.arc('ReadingLight', .58, 18.2, .72, .26, 'lamp' if i % 2 == 0 else 'glow')
        for j in range(16):
            angle = j * 22.5 + 11.25
            x, z = polar(angle, 47)
            s.drum('Colonnade', x, 4.5, z, 1.2, 9, 'ice', 10)
            if j not in (0, 7, 8, 15):
                x, z = polar(angle, 35)
                s.box('Stack', x, 3, z, 8.4, 5, 2.4, 'slate', (0, angle, 0))
                s.box('BookEdge', x, 5.5, z, 8.6, .55, 2.7, 'bronze', (0, angle, 0))
    s.section('Atrium')
    s.gate(0, 0, 51, 15, 8, 'enamel')
    s.box('ReadingBridge', 0, 18.3, -5, 42, .55, 5, 'bronze')
    s.drum('TideDial', 0, 1, 0, 8, 2, 'slate', 32)
    for n in range(5):
        s.drum('Ephemeris', 0, 26 + n * 2, 0, 5 - n * .6, .45, 'lamp' if n % 2 else 'teal', 24)
    s.drum('Pendulum', 0, 43, 0, .35, 34, 'bronze')
    s.section('Dome')
    s.arc('OuterRim', 45, 46.5, 5, 1.4, 'ice', 24)
    for radius, y in [(36, 51), (24, 56), (12, 59)]:
        s.arc('LanternBand', y, radius, .9, .85, 'teal', 16)
    for i in range(16):
        path = []
        for radius, y in [(47, 45), (36, 51), (24, 56), (12, 59), (3, 60)]:
            x, z = polar(i * 22.5, radius)
            path.append((x, y, z))
        for a, b in zip(path, path[1:]):
            s.beam('CopperRib', a, b, 1.2, 'bronze' if i % 2 else 'enamel')
    s.drum('Oculus', 0, 60, 0, 4, 2, 'lamp', 20)
    s.section('City')
    for sign in SIDES:
        for i in range(5):
            arcade(s, sign * 68, -62 + i * 24, 18, 14 + 5 * ((i + sign) % 4))
        for i in range(5):
            s.light(sign * 8, 0, 53 + i * 4)
    s.box('Approach', 0, .08, 60, 16, .2, 29, 'shale')


def liner(s):
    s.eye, s.target = (44, 65, 144), (0, 23, 0)
    # Elevated cutaway side, 30-degree list about the longitudinal axis.
    s.section('Liner', y=15, turn=(-30, 0, 2))
    for j in range(4):
        y = j * 8
        # Staggered service wells alternate between port and starboard.
        for x, width in [(-66, 56), (0, 52), (66, 56)]:
            s.box('Deck', x, y, 0, width, .8, 35, 'blue' if j % 2 else 'teal')
        for x in (-32, 32):
            s.box('WellBridge', x, y, (-1)**j * 9, 12, .8, 17, 'enamel')
        s.box('HullBack', 0, y + 4, -17, 187, 8, 1, 'slate')
        for x in (-68, -40, 41, 68):
            for sign in SIDES:
                s.box('Bulkhead', x, y + 4, sign * 11, 1, 8, 12, 'shale')
        for x in range(-84, 85, 14):
            if abs(x) > 17:
                s.box('Gunwale', x, y + 1.3, 17, 14, 2.2, 1, 'coral' if not j else 'slate')
                s.box('Pillar', x, y + 4, 17, 1, 8, 1, 'ice')
                s.box('RouteLine', x, y + 2.5, 17.2, 12, .5, .6, 'enamel')
        for sign in SIDES:
            s.box('Bow', 99, y + 4, sign * 8, 24, 8, 1.3, 'blue', (0, sign * 46, 0))
    s.box('Lido', 0, 32, 0, 185, 1, 35, 'ice')
    s.box('Transom', -93, 16, 0, 1.6, 32, 34, 'slate')
    for x in (-54, -20, 14):
        s.drum('Funnel', x, 43, -6, 5, 22, 'coral')
        s.drum('FunnelCap', x, 53, -6, 5.15, 3, 'deep')
        s.drum('FunnelBand', x, 49, -6, 5.11, 1, 'ice')
    s.box('Bridge', 62, 37, 0, 32, 10, 30, 'enamel')
    s.box('Windshield', 62, 39, 15, 30, 3, 1, 'deep')
    s.box('BridgeRoof', 62, 43, 0, 36, 2, 34, 'teal')
    s.box('Mast', 62, 50, 0, 1, 18, 1, 'bronze')
    for x in (-81, -72, -63):
        s.drum('Boiler', x, 4, 0, 3, 6, 'bronze')
    for y in (6, 14, 22):
        s.drum('Chandelier', 0, y, 7, 3.8, 1.1, 'lamp')
    s.section('Anchor')
    for i in range(21):
        y = 25 + 23*i
        s.drum('Link', -54, y, 32, .8, 22, 'bronze', 10)
        s.box('LinkHead', -54, y + 10, 32, 3.4, 1.2, 3.4, 'glow' if i % 3 == 0 else 'ice')


def obelisk(s, x, z, h, y=0):
    s.drum('Pedestal', x, y+1, z, 3.1, 2, 'blue', 8)
    s.drum('Shaft', x, y+h/2, z, 2, h, 'enamel', 10)
    s.drum('Capital', x, y+h, z, 2.9, 1.3, 'bronze', 10)
    s.drum('Seal', x, y+h-2, z, 2.07, .55, 'glow', 10)


def shrine(s):
    s.eye, s.target = (28, 61, 95), (0, 24, -4)
    s.section('BookTower')
    s.box('Archive', -52, 209, 33, 17, 418, 17, 'shale')
    for y in range(25,420,26):
        s.box('Cornice', -52, y, 33, 21, 2.3, 21, 'enamel')
        s.box('Tablet', -52, y-8, 42, 6, 11, 1, 'teal')
    for i in SIDES:
        s.box('StonePage', -52+i*6, 420, 33, 13, 2, 19, 'ice', (0, 0, i*18))
    s.section('BellCourt', y=20)
    s.drum('Square', 0, -11, 0, 47, 22, 'shale', 32)
    s.drum('Mosaic', 0, .1, 0, 32, .3, 'blue', 24)
    s.arc('Inlay', .29, 25, .8, .12, 'bronze')
    for a in range(30, 340, 30):
        x, z = polar(a, 38)
        obelisk(s, x, z, (23, 16, 19)[(a//30) % 3])
    for angle in (60, 180, 300):
        x, z = polar(angle, 17)
        s.drum('Altar', x, 1.8, z, 4, 3.6, 'teal', 8)
        s.drum('Crest', x, 3.7, z, 2.5, .45, 'glow', 8)
    s.gate(0, 0, -3, 15, 18, 'bronze')
    for r, h in [(2.5,14),(3.5,11),(4.5,8)]:
        s.drum('Bell', 0, h, -3, r, 3.1, 'bronze')
    for j in range(10):
        s.box('Stair', 0, -1-j*2, 47+j*2, 18, 2, 2.05, 'enamel')
    s.gate(0, 0, 40, 20, 15, 'ice')


def rift(s):
    s.eye, s.target = (13, 54, 105), (0, 24, -12)
    s.section('UpperRift', y=500)
    for sign in SIDES:
        s.box('Shelf', 74*sign, -18, 0, 100, 36, 140, 'shale')
        for i in range(6):
            s.drum('Cliff', (49+6*(i%2))*sign, -235, i*27-70, 21, 533, 'rock', 9)
            s.light(26*sign, 0, i*21-46, 7)
        for i in range(7):
            s.box('SurveyLevel', sign*31, -60-i*58, 9, 18, 3, 15, 'blue')
            s.light(sign*24, -58-i*58, 11, 4, 'glow')
    # A continuous 42 m descent window remains between the ledges.
    for z in (-44, -15, 14):
        for sign in SIDES:
            s.beam('Whalebone', (sign*28, 0, z), (sign*14, 24, z), 3, 'ice')
            s.beam('Vault', (sign*14, 24, z), (0, 29, z), 3, 'ice')
    s.drum('Sounder', -35, 6, 21, 6, 12, 'bronze')
    s.section('FerryCity')
    for i in range(7):
        x = (i-3)*18
        h = [47,68,28,41,75,39,58][i]
        s.box('Tower', x, h/2, -45, 14, h, 17, 'blue' if i%2 else 'teal')
        for y in range(9,h,7):
            s.box('Arcade', x, y, -36, 11, 1.6, 1, 'glow' if y%3 else 'ice')
        s.box('Crown', x, h+2, -45, 10, 4, 12, 'enamel')
    for i in range(-3,4):
        x = i*18
        s.gate(x, 0, -6, 15, 18)
        s.light(x+6, 19, -6, 4)
    s.box('Causeway', 0, 19, -6, 137, 1.5, 10, 'teal')
    s.box('Landing', 0, 1, 20, 30, 2, 19, 'blue')
    s.gate(-4, 2, 20, 14, 8, 'bronze')
    s.box('FerryRoof', -4, 11, 20, 22, 1, 12, 'enamel')


def crates(s):
    for i in range(11):
        x, z = polar(i*49, 18+i)
        y = 5 + i*3.6
        s.drum('Tether', x, y/2, z, .15, y, 'ice', 8)
        s.box('FloatCrate', x, y, z, 8, 5, 6, ['blue','coral','teal'][i%3])
        for dx in (-2.6,2.6):
            s.box('Belt', x+dx, y, z, .6, 5.3, 6.2, 'bronze')
        for n in range(i%3+1):
            s.box('Number', x+n-1, y, z+3, .5, 2, .4, 'lamp')
    s.gate(0,0,0,14,13)
    s.eye, s.target = (27, 35, 69), (0, 20, 0)


def dock(s):
    s.section('CapsizedHold', y=12, turn=(0, -13, 58))
    for x in (-8,8):
        s.box('Hull', x, 0, 0, 1, 20, 57, 'blue')
    for z in (-24,-12,0,12,24):
        s.gate(0,-9,z,13,15,'enamel')
    s.box('Keel', 0, -10, 0, 16, 1, 58, 'coral')
    s.box('Stripe', 7, 8, 0, .8, .8, 52, 'glow')
    s.section('DryDock')
    for sign in SIDES:
        s.box('Jetty', sign*22, 6, 0, 10, 12, 64)
        for i in range(5):
            s.light(sign*19, 12, i*13-25)


def anchor(s):
    for i in range(11):
        s.box('Ramp', 0, i*3, -i*5, 33, 3, 6, 'blue' if i%2 else 'shale')
    for i in range(9):
        if i == 4:
            continue
        x, y, z = -17+i*4.5, 8+i*4, 8-i*6
        for side in SIDES:
            s.box('LinkSide', x+3*side, y, z, 1, 1, 8, 'bronze', (33,0,0))
            s.box('LinkEnd', x, y+side*2, z-side*3, 7, 1.2, 1.2, 'ice')
    s.beam('Shank', (-23,0,12), (-23,28,12), 2.6, 'slate')
    for side in SIDES:
        s.beam('Fluke', (-23,1,12), (-23+side*11,11,12), 2.7, 'enamel')
    s.eye, s.target = (34, 43, 50), (0,18,-12)


def pipes(s):
    for sign in SIDES:
        for j in range(6):
            x, z = sign*(12+4*(j%2)), j*10-24
            h = 15 + 8*((j+(sign+1)//2)%3)
            s.drum('Tube', x, h/2, z, 3.7, h, 'blue' if sign < 0 else 'teal', 12)
            s.drum('Lip', x, h, z, 4, 1.5, 'ice')
            s.drum('Opening', x, h+.85, z, 3.2, .3, 'deep')
            for n in range(1 if sign<0 else 2):
                s.drum('Echo', x, h-3-3*n, z, 3.8, 1, 'glow')
    s.eye, s.target = (21, 42, 62), (0, 15, 0)


def stair(s):
    for i in range(9):
        x = -27+i*6
        s.box('StepCliff', x, 1.8*(i+1), -7, 6, 3.6*(i+1), 29)
        s.box('Overhang', x, 3.6*(i+1), -2, 6, 1, 30, 'ice')
        s.box('Underside', x, 3.6*(i+1)-2, 11, 4, 4, 3, 'blue')
    s.light(11, 0, 10, 13)
    for i in range(10):
        s.box('BrokenStair', 5, 2+i*1.55, 32-i*2.3, 9, 1.3, 2.5, 'bronze')


def meter(s):
    s.gate(0, 0, -5, 36, 31)
    for x in (-9,9):
        s.drum('Gauge', x, 19, -3, 8, 3, 'ice', 24, (90,0,0))
        s.drum('Face', x, 19, -1.4, 7, .5, 'slate', 24, (90,0,0))
        for i in range(9):
            dx, dy = polar(-120+i*30, 5.8)
            s.box('Scale', x+dx, 19+dy, -.9, .5, 1.3, .4, 'lamp', (0,0,120-i*30))
        s.beam('Needle', (x,19,0), (x+math.copysign(4,x),22,0), .9, 'coral')
    s.drum('RecordingDrum', 0, 3, -5, 5, 6, 'teal')
    s.box('Platform', 0, 8, -4, 48, 1.5, 14, 'blue')


def clock(s):
    s.box('Belfry', 0, 15, -11, 15, 30, 15, 'blue')
    s.box('Cornice', 0, 31, -11, 19, 2, 19, 'enamel')
    s.drum('Cupola', 0, 34, -11, 7, 5, 'teal', 8)
    s.drum('ClockFace', 0, 22, -3, 6, 1, 'ice', 24, (90,0,0))
    for a in range(0,360,30):
        x, y = polar(a, 4.8)
        s.box('Hour', x, 22+y, -2.3, .55, 1, .3, 'deep', (0,0,-a))
    s.beam('HourHand', (0,22,-2), (-3,23,-2), .53, 'bronze')
    s.beam('MinuteHand', (0,22,-2), (3,25,-2), .5, 'deep')
    for side in SIDES:
        for i in range(3):
            arcade(s, side*22, i*16-14, 14, 11+i*3)
    s.gate(0,0,0,11,10,'bronze')
    s.eye, s.target = (12, 28, 53), (0, 16, -7)


def gallery(s):
    for side in SIDES:
        for z in (-11, 12):
            arcade(s, side*25, z, 14, 25)
    for j, (z,y) in enumerate([(-11, 18),(12, 8)]):
        s.box('Skywalk', 0, y, z, 54, 1.5, 9, 'teal')
        for x in range(-18,19,6):
            if x == (-6 if j else 6):
                continue
            s.box('Bookcase', x, y+4, z-3, 5.8, 7.8, 2, 'slate')
            for h in range(2,8,2):
                s.box('Shelf', x, y+h, z-2, 5.9, .3, .8, 'bronze')
        s.box('Balcony', 0, y+1, z+4.5, 51, .65, .5, 'glow')


def lookout(s):
    lattice(s,-9,-8,53,4)
    for x in (-15,15):
        s.beam('SightLine', (x,0,12), (-x,31,12), 1.7, 'enamel')
    s.box('Belvedere', 0,14,14,39,1,11,'teal')
    s.light(16,15,15,8)
    s.eye, s.target = (42, 39, 59), (-6,23,-4)


def tablets(s):
    for j in range(3):
        x, z = (j-1)*18, -8+abs(j-1)*11
        h = 18+7*(j%2)
        s.drum('StoneBase', x, 1, z, 8, 2, 'rock', 8)
        s.box('Tablet', x, h/2, z, 13, h, 3, 'enamel')
        for i in range(3):
            s.box('Carving', x, h-4-i*3.5, z+1.6, 9-i*1.5, .8, .5,
                  'bronze' if not i else 'deep', (0,0,25*(j-1)))
    for j in range(7):
        s.box('StonePath', (j%2)*2, .3, 5+j*5, 8, .6, 4, 'shale')


def pillars(s):
    for i in range(5):
        for j in range(4):
            if i == 2 and j in (1,2):
                continue
            obelisk(s, (i-2)*12, j*13-20, 29 if (i+j)%4 else 10)
    s.box('Pediment', 0, 30, -7, 40, 2, 6, 'slate')
    s.box('Monument', 0, 6, -6, 9, 12, 2, 'teal')
    s.eye, s.target = (32,43,49), (0, 11, 0)


def sanctuary(s):
    for i in range(3):
        s.gate(0,0,21-i*18,22+i*6,19+i*7,['enamel','teal','blue'][i])
        s.drum('OfferingStone', (-1+i)*10, 1.8, -25, 4, 3.6, 'bronze', 6)
        s.arc('Ripple', .36, 6+i*4, .6, .7, 'glow', 16, 180,-90,z=14)
    s.eye, s.target = (21,20,56), (0,12,0)


def organ(s):
    for sign in SIDES:
        for i in range(10):
            x,z = polar(18+i*15,33)
            h = 8+4*i
            s.drum('Basalt', sign*x,h/2,z,4,h,'shale' if i%2 else 'blue',6)
            s.drum('AirChamber',sign*x,h,z,3.3,1,'deep',6)
            s.drum('Reed',sign*x,h-3,z,4.18,.65,'glow',6)
        for z in (12,-3,-18):
            s.gate(sign*12,0,z,10,11,'teal')
    s.eye, s.target = (18,35,66), (0,19,0)


def windows(s):
    for i in SIDES:
        x = i*19
        s.gate(x,0,-4,34,42,'shale')
        for sign in SIDES:
            s.box('Buttress',x+sign*15,18,-4,5,36,10,'rock')
            s.beam('Arch', (x+sign*14,28,-4), (x,41,-4), 4, 'blue')
        s.box('Observatory',x,8,0,30,3,15,'enamel')
        for j in range(5):
            h = (j+1)*3
            s.drum('HangingFin',x+i*(j*4-8),41-h/2,-11,1.4,h,'teal',8)
    s.eye, s.target = (10,28,69), (0,18,-5)


def glasshouse(s):
    for i in (-1,0,1):
        x = 25*i
        for z in (-18,14):
            s.gate(x,0,z,19,10,'enamel')
        for sign in SIDES:
            s.box('Skylight', x+sign*5,13,-2,12, .75, 36, 'teal' if sign>0 else 'blue',
                  (0,0,-sign*31))
            for j in range(5):
                s.beam('Glazing', (x,16.4, j*8-18),(x+sign*10,10.6,j*8-18),.7,'ice')
    s.eye, s.target = (31,28,56), (0,8,0)


def gardens(s):
    for i in range(3):
        for side in SIDES:
            x,z = side*(17+6*(i%2)), i*21-18
            h = 30-i*6
            s.drum('SuspendedBasket',x,h,z,10,3,'teal',10)
            for j in range(7):
                dx,dz = polar(j*51,7)
                length = 4+2*(j%5)
                s.drum('Tendril', x+dx,h-length/2,z+dz,.65,length,'blue',8)
                s.drum('Bud', x+dx,h-length,z+dz,1.15,2,'glow' if j%3==0 else 'violet',8)
            s.beam('Stay', (x,h,z),(side*47,46,z),1.2,'ice')
        if i != 2:
            s.box('AirBridge',0,h,z,37,1.3,5,'bronze')
    s.eye, s.target = (20,33,72),(0,17,0)


def orchard(s):
    for i in range(3):
        for j in range(4):
            x,z = -24+j*16,-17+i*16
            h = 9+2*((i+j)%3)
            s.drum('Trunk', x,h/2,z,1.3,h,'bronze',8)
            for side in SIDES:
                s.beam('Branch',(x,h-5,z),(x+side*5,h,z),1,'slate')
                s.drum('Canopy',x+side*4,h,z,4.8,3,'teal' if side*i<=0 else 'blue',8)
                s.drum('Shell',x+side*6,h-3,z,1.4,2.5,'enamel',8)
    s.box('OrchardPath',0,.1,0,6,.3,52,'shale')


def theatre(s):
    for i in range(8):
        s.arc('Tier',i*1.8,14+i*3,3.1,1.85,'shale' if i%2 else 'blue',18,210,75)
    for i in range(11):
        x,z = polar(90+i*18,36)
        obelisk(s,x,z,27 if i%3 else 18)
    s.drum('Stage',0,1,0,12,2,'enamel',24)
    s.gate(0,0,-10,16,14,'bronze')
    s.eye, s.target = (20,40,59),(0,10,-10)


def rope_forest(s):
    for i in range(15):
        x,z = polar((i+1)*53, 14+i*1.8)
        s.drum('SunkenAnchor',x,2,z,4,4,'slate',8)
        s.drum('Warp',x,21,z,.49,38,'ice',8)
        s.drum('Buoy',x,40,z,2,4,'coral',10)
        for j in range(1+i%2):
            s.drum('Knot',x,11+j*4,z,1.36,2.3,'bronze',8)
    s.eye, s.target = (20,30,69),(0,19,0)


def scales(s):
    for i in range(4):
        x,y,z = (-1)**i*7,29+i*4,20-i*16
        for side in SIDES:
            s.box('Outcrop',x+side*28,y/2,z,17,y,14,'rock' if i%2 else 'blue')
            s.beam('StoneArch',(x+side*26,y-2,z),(x,y+9,z),5,'shale')
    for i in range(22):
        t = i*.43
        x, y, z = 21*math.sin(t),12+7*math.cos(t),30-i*3
        s.drum('Moult',x,y,z,4,1,'ice' if i%2 else 'enamel',8,(15,0,25*math.sin(t)))
    s.eye, s.target = (17,34,72),(0,20,0)


def flute_corridor(s):
    """NE2 石笛回廊：两侧石笛柱与短帘组成的过渡回廊。"""
    for side in SIDES:
        for i in range(7):
            x, z = side * (13 + (i % 2) * 5), -34 + i * 11
            h = 13 + 4 * ((i + (side < 0)) % 3)
            s.drum('FluteBasalt', x, h / 2, z, 3.4, h, 'shale' if i % 2 else 'blue', 8)
            s.drum('FluteReed', x, h + 1.2, z, 3.8, 2.2, 'glow' if i % 3 == 0 else 'ice', 10)
            s.drum('FluteMouth', x, h + 2.6, z, 2.4, .6, 'deep', 8)
            if i < 6:
                s.box('ShortCurtain', x - side * 2.2, h - 2.5, z + 5.5, 1.2, 5.0, 1.6, 'teal', (0, 0, side * 12))
    for i in range(6):
        x = (i - 2.5) * 9.5
        s.gate(x, 0, -8, 12, 12, 'teal' if i % 2 else 'blue')
        s.light(x + 4, 12, -8, 4, 'glow' if i % 2 else 'lamp')
    s.drum('WarMark', 0, 1, 16, 3.2, 2, 'bronze', 12)
    s.box('ResonanceRamp', 0, .18, 4, 8, .36, 33, 'shale')
    s.eye, s.target = (19, 31, 74), (0, 17, -14)


def glass_corridor(s):
    """SE2 折光长廊：玻璃柱与斜向光带组成的过渡长廊。"""
    for i in range(4):
        for side in SIDES:
            x, z = side * (10 + 4 * (i % 2)), -32 + i * 13
            s.drum('GlassPillar', x, 9, z, 2.8, 18, 'ice' if i % 2 else 'enamel', 10)
            s.drum('PrismBand', x, 18.4, z, 3.05, 1.2, 'glow' if i % 2 == 0 else 'teal', 10)
            s.beam('LightBlade', (x, 17, z), (x - side * 7, 27, z + 4), .8, 'ice')
            s.beam('LightBlade', (x, 13, z), (x + side * 5, 22, z - 3), .65, 'blue')
    for sign in SIDES:
        s.box('GlassRail', sign * 23, 2.2, -8, .9, 1.2, 62, 'teal')
    s.box('MirrorPath', 0, .12, -2, 10, .24, 66, 'enamel')
    s.eye, s.target = (21, 29, 72), (0, 14, -8)


def sandbar_bay(s):
    """SW2 沙堤浅湾：沙堤、贝壳堆与浅沟标记的过渡浅湾。"""
    for i in range(5):
        x = (i - 2) * 13
        s.drum('SandBar', x, 1.2, -20 + (i % 2) * 10, 8, 2.4, 'sand', 12)
        s.drum('ShellMound', x + 4, 2.8, -16 + (i % 2) * 10, 2.6, 1.8, 'enamel', 8)
        s.drum('TideStake', x - 4, 7, -8 + (i % 2) * 8, .55, 12, 'bronze', 8)
        s.drum('TideCap', x - 4, 13.3, -8 + (i % 2) * 8, 1, 1.2, 'coral', 8)
    s.box('TideChannel', 0, .1, 4, 7, .2, 54, 'shale')
    for sign in SIDES:
        s.light(sign * 15, 0, -6, 5)
    s.eye, s.target = (22, 25, 68), (0, 8, -10)


def anchor_pass(s):
    """NW2 锚影峡口：雾中锚索与峡口影壁的过渡航段。"""
    for side in SIDES:
        for i in range(4):
            x, z = side * (12 + (i % 2) * 4), -34 + i * 16
            s.box('PassWall', x, 11, z, 5, 22, 9, 'shale')
            s.drum('ShadowLantern', x - side * 3, 23, z, .75, 2.4, 'lamp', 8)
        for i in range(6):
            x, z = side * (5 + (i % 2) * 2), -30 + i * 10
            s.drum('AnchorRope', x, 13, z, .34, 26, 'ice', 8)
            s.drum('RopeKnot', x, 8 + (i % 2) * 4, z, 1.1, 2, 'bronze', 8)
    s.drum('PassMarker', 0, 1.4, 12, 3.5, 2.8, 'bronze', 12)
    s.beam('GateBeam', (-17, 20, -12), (17, 20, -12), 1.5, 'bronze')
    s.eye, s.target = (18, 29, 71), (0, 13, -8)


BUILDERS = {'N1': crates, 'N2': dock, 'N3': anchor, 'N4': liner,
            'S1': clock, 'S2': gallery, 'S3': lookout, 'S4': library,
            'E1': pipes, 'E2': stair, 'E3': meter, 'E4': rift,
            'W1': tablets, 'W2': pillars, 'W3': sanctuary, 'W4': shrine,
            'NE1': organ, 'NE2': flute_corridor, 'NE3': windows,
            'SE1': glasshouse, 'SE2': glass_corridor, 'SE3': gardens,
            'SW1': orchard, 'SW2': sandbar_bay, 'SW3': theatre,
            'NW1': rope_forest, 'NW2': anchor_pass, 'NW3': scales}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('codes', nargs='*', type=str.upper)
    parser.add_argument('--write', action='store_true')
    parser.add_argument('--replace', action='store_true')
    args = parser.parse_args()
    if args.replace and not (args.write and args.codes):
        parser.error('--replace requires --write and explicit scene codes')
    specs = scene_definitions()
    if set(args.codes)-set(specs):
        parser.error('Unknown chart code')
    if args.write:
        TARGET.mkdir(parents=True, exist_ok=True)
    differences = []
    for code in args.codes or specs:
        scene = Scene(code, *specs[code])
        basin(scene)
        BUILDERS[code](scene)
        content = scene.finish()
        path = TARGET / f'{code.lower()}.tscn'
        exists = path.exists()
        if not exists or path.read_text(encoding='utf8') != content:
            if args.write and (not exists or args.replace):
                path.write_text(content, encoding='utf8')
            else:
                differences.append(code)
        print(f'{code:3} {scene.depth:4}m  {sum(scene.counts.values()):4} solids')
    if differences:
        raise SystemExit(f'Different or absent scenes: {differences}')


if __name__ == '__main__':
    main()
