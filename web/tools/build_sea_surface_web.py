#!/usr/bin/env python3
"""Package a rendered SEA-WORLD survey into an offline HTML map."""

import argparse
import base64
import json
import math
from pathlib import Path
import struct
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / 'docs/features/world/sea-surface-plan/v03'
DIVE_ART = ROOT / 'docs/features/dive/atlas/v01'
TEMPLATE = Path(__file__).with_name('sea-surface-grid.template.html')
OUTPUT = ROOT / 'web/sea-surface-grid.html'
MARKER = '__SEA_SNAPSHOT__'
PNG_PREFIX = 'data:image/png;base64,'


def cell(x, z, step):
    def axis(value, positive, negative):
        index = math.floor(value / step)
        return f'{positive if index >= 0 else negative}{abs(index):02d}'

    return f'{axis(x, "E", "W")}·{axis(z, "S", "N")}'


def validate_map(meta, scopes, kinds):
    if meta['projection'] != 'orthographic_down_negative_y' or meta['scope'] not in scopes:
        raise ValueError('unexpected orthographic snapshot scope')
    x1, z1, x2, z2 = meta['bounds_xz_m']
    step = meta['grid_m']
    if step != 50 or x1 >= x2 or z1 >= z2 or any(n % step for n in (x1, z1, x2, z2)):
        raise ValueError('expected bounds aligned to the 50 m world grid')
    rows = meta['landmarks']
    if not rows or len({r['id'] for r in rows}) != len(rows):
        raise ValueError('landmark IDs must exist and be unique')
    for r in rows:
        x, z = r['x'], r['z']
        if not (x1 <= x < x2 and z1 <= z < z2 and r['cell'] == cell(x, z, step)):
            raise ValueError(f'landmark cell or bounds mismatch: {r["id"]}')
        if r['status'] not in kinds:
            raise ValueError(f'unsupported status: {r["status"]}')
    return x2 - x1, z2 - z1


def validate_aspect(dimensions, w, h):
    dx, dz = dimensions
    if not w or not h or w * dz != h * dx:
        raise ValueError('photo aspect ratio does not match the survey bounds')


def surface_sheet(svg_file, json_file):
    meta = json.loads(json_file.read_text(encoding='utf-8'))
    if json_file.resolve() == ART / 'sea-surface-grid.json':
        meta.setdefault('capture_date', '2026-12-03')
    dimensions = validate_map(meta, {'default'}, {'open', 'blocked', 'scenery'})
    layer, = ET.parse(svg_file).getroot().iter('{http://www.w3.org/2000/svg}image')
    image = layer.get('{http://www.w3.org/1999/xlink}href') or layer.get('href', '')
    if not image.startswith(PNG_PREFIX):
        raise ValueError('SVG must include an embedded PNG orthographic photo')
    png = base64.b64decode(image[len(PNG_PREFIX):], validate=True)
    if png[:16] != b'\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR':
        raise ValueError('embedded photo is not a PNG')
    w, h = struct.unpack('>II', png[16:24])
    validate_aspect(dimensions, w, h)
    return {'meta': meta, 'image': image}


def jpeg_size(image):
    if image[:2] != b'\xff\xd8':
        raise ValueError('expected JPEG photo')
    pos = 2
    while pos + 8 < len(image) and image[pos] == 0xff:
        marker = image[pos + 1]
        length, = struct.unpack_from('>H', image, pos + 2)
        if marker in (0xc0, 0xc1, 0xc2):
            h, w = struct.unpack_from('>HH', image, pos + 5)
            return w, h
        if length < 2:
            break
        pos += 2 + length
    raise ValueError('cannot read JPEG dimensions')


def dive_sheets(directory):
    index = json.loads((directory / 'index.json').read_text(encoding='utf-8'))
    maps = index['maps']
    if not maps or maps[0]['id'] != 'home_seabed' or len({r['id'] for r in maps}) != len(maps):
        raise ValueError('expected a unique map list, with home seabed first')
    for meta in maps:
        sheet_id = meta['id']
        if not sheet_id.replace('_', '').isalnum():
            raise ValueError('invalid map ID')
        dimensions = validate_map(meta, {'default_source', 'catalog_only'}, {'entry', 'chest', 'scenery'})
        jpeg = (directory / f'{sheet_id}.jpg').read_bytes()
        validate_aspect(dimensions, *jpeg_size(jpeg))
        meta['capture_date'] = index['capture_date']
        yield {'meta': meta, 'image': 'data:image/jpeg;base64,' + base64.b64encode(jpeg).decode('ascii')}


def package(surface, dive):
    # JSON goes inside a non-executable script; keep source strings from closing it.
    payload = json.dumps({'surface': surface, 'dive': dive}, ensure_ascii=False, separators=(',', ':')).replace('<', r'\u003c')
    template = TEMPLATE.read_text(encoding='utf-8')
    if template.count(MARKER) != 1:
        raise ValueError('HTML must contain exactly one snapshot insertion point')
    return template.replace(MARKER, payload)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--art', type=Path, default=ART, help='directory containing the matching survey SVG and JSON')
    parser.add_argument('--dive-art', type=Path, default=DIVE_ART, help='directory containing the dive index and JPEGs')
    parser.add_argument('--surface-only', action='store_true', help='build without the dive atlas')
    parser.add_argument('--output', type=Path, default=OUTPUT, help='offline HTML output path')
    args = parser.parse_args()
    surface = surface_sheet(args.art / 'sea-surface-grid.svg', args.art / 'sea-surface-grid.json')
    dive = [] if args.surface_only else list(dive_sheets(args.dive_art))
    if dive:
        surface['meta']['dive_grid'] = json.loads((args.dive_art / 'index.json').read_text(encoding='utf-8')).get('dive_grid')
    html = package(surface, dive)
    args.output.write_text(html, encoding='utf-8')
    print(args.output.resolve())


if __name__ == '__main__':
    main()
