"""Compose the four authored city maps. Positions are metres above sand, Godot Y up."""
from collections import defaultdict
import json
from math import radians
from pathlib import Path
import re

from mathutils import Euler

GODOT = Path(__file__).resolve().parents[4] / 'godot'
MATERIALS = 'res://assets/models/submerged_city'
PREFABS = 'res://scenes/underwater/submerged_city'


def _numbers(values):
    def number(v):
        if abs(v) < 0.0000005:
            return '0'
        return f'{v:.7f}'.rstrip('0').rstrip('.')
    return ', '.join(map(number, values))


def _pose(loc, rot, depth):
    x, y, z = loc
    basis = Euler(tuple(map(radians, rot)), 'XYZ').to_matrix()
    # Godot writes Basis rows to the text resource, followed by the origin.
    entries = [v for row in basis for v in row] + [x, y-depth, z]
    return 'Transform3D(' + _numbers(entries) + ')'


def _group(key, loc, zone):
    if key in ('kelp', 'meadow', 'garden'):
        return 'Reef' if max(abs(loc[0]), abs(loc[2])) < 90 else 'OuterReef'
    if key.startswith(zone + '_'):
        return 'Landmarks'
    if key in ('street', 'lamp', 'car'):
        return 'Traffic'
    return 'Neighbourhood' if max(abs(loc[0]), abs(loc[2])) < 90 else 'Skyline'


def _compose(city, existing):
    # Keep the authored local environment and the offshore controller entry
    # contract. Read the same blocks on subsequent exports, never the old basin.
    zone, depth = city.zone, city.depth
    def section(start, end):
        i = existing.index(start)
        return existing[i:existing.index(end, i + len(start))].strip()

    root = section(f'[node name="Offshore{zone.upper()}"', '[node name="WorldEnvironment"')
    shell = section('[node name="WorldEnvironment"', '[node name="Water"')
    # This block originally contained the camera and lights only. Earlier v002
    # exports also put Detail here. Exclude it when rebuilding from a live map.
    shell = shell.split('[node name="Detail"')[0].rstrip()
    if 'environment = ExtResource("water_environment")' not in shell:
        raise ValueError(f'{zone} must use the shared underwater environment')
    root = re.sub(r'^metadata/review = .*$', '', root, flags=re.M).strip()
    if f'map_id = "dive_offshore_{zone}"' not in root or not city.instances:
        raise ValueError(f'Invalid offshore scene or empty layout: {zone}')
    review = dict(depth=depth, route=city.route, pois=city.pois, views=city.views)
    root += '\nmetadata/review = ' + json.dumps(review, ensure_ascii=False, allow_nan=False)
    keys = sorted({key for key, _, _ in city.instances})
    refs = [
        '[ext_resource type="Environment" path="res://assets/materials/underwater_environment.tres" id="water_environment"]',
        '[ext_resource type="Script" path="res://src/diving/submerged_city_lod.gd" id="5_lod"]',
        '[ext_resource type="Script" path="res://src/diving/submerged_city_region.gd" id="1_map"]',
        '[ext_resource type="Script" path="res://src/diving/submerged_city_life.gd" id="2_life"]',
        f'[ext_resource type="Material" path="{MATERIALS}/sand.tres" id="3_sand"]',
        f'[ext_resource type="Material" path="{MATERIALS}/water.tres" id="4_water"]',
    ]
    refs += [f'[ext_resource type="PackedScene" path="{PREFABS}/{key}.tscn" id="p_{key}"]'
             for key in keys]
    parts = [
        f'[gd_scene load_steps={len(refs)+4} format=3]', '\n'.join(refs),
        '[sub_resource type="PlaneMesh" id="Sea"]\nmaterial = ExtResource("4_water")\nsize = Vector2(1280, 1280)',
        '[sub_resource type="BoxMesh" id="Bed"]\nmaterial = ExtResource("3_sand")\nsize = Vector3(620, 12, 620)',
        '[sub_resource type="BoxShape3D" id="Base"]\nsize = Vector3(620, 12, 620)',
        root, shell,
        '[node name="Detail" type="Node" parent="."]\nscript = ExtResource("5_lod")',
        '[node name="Water" type="MeshInstance3D" parent="."]\nmesh = SubResource("Sea")\ncast_shadow = 0',
        '[node name="Floor" type="StaticBody3D" parent="."]\n'
        f'position = Vector3(0, {-depth-6}, 0)\ncollision_layer = 1',
        '[node name="Mesh" type="MeshInstance3D" parent="Floor"]\nmesh = SubResource("Bed")',
        '[node name="Collision" type="CollisionShape3D" parent="Floor"]\nshape = SubResource("Base")',
        '[node name="Life" type="Node3D" parent="."]\nscript = ExtResource("2_life")',
    ]
    for label, (x, y, z) in zip(('ReviewEye', 'ReviewTarget'), city.views[0]):
        parts.append(f'[node name="{label}" type="Marker3D" parent="."]\n'
                     f'position = Vector3({_numbers((x, y-depth, z))})')
    groups = defaultdict(list)
    counters = defaultdict(int)
    for key, loc, rot in city.instances:
        group = _group(key, loc, zone)
        counters[key] += 1
        name = f'{key}_{counters[key]:03d}'
        groups[group].append(f'[node name="{name}" parent="{group}" instance=ExtResource("p_{key}")]\n'
                             f'transform = {_pose(loc, rot, depth)}')
    for group, nodes in groups.items():
        parts.append(f'[node name="{group}" type="Node3D" parent="."]')
        parts.extend(nodes)
    return '\n\n'.join(parts) + '\n'


def assemble(city):
    if city.zone not in ('w1', 's1', 'e1', 'n1'):
        raise ValueError(city.zone)
    path = GODOT / 'scenes' / 'underwater' / 'offshore' / f'{city.zone}.tscn'
    source = path.read_text(encoding='utf-8')
    result = _compose(city, source)
    if result != source:
        path.write_text(result, encoding='utf-8')
    return path
