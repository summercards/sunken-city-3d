"""Generate art_source/scenes/coffehouse/v001/export/v001/runtime_export_manifest.json.

Mirrors the rooftop_arcade manifest shape. Every hash is computed from the file
on disk at run time -- nothing is typed in by hand, so a stale manifest cannot
silently claim a hash the file no longer has.

Usage:  python3 tools/blender/coffehouse/make_runtime_manifest.py
"""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
FOLDER = ROOT / 'art_source/scenes/coffehouse/v001'
EXPORT = FOLDER / 'export/v001'
OUT = EXPORT / 'runtime_export_manifest.json'
REPORT = ROOT.parent / 'sea-work/coffehouse_v001/package_report.json'


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def rel(path: Path) -> str:
    return path.relative_to(ROOT).as_posix()


def main() -> None:
    report = json.loads(REPORT.read_text(encoding='utf-8'))
    plan = json.loads((FOLDER / 'component_plan.json').read_text(encoding='utf-8'))
    manifest = json.loads((FOLDER / 'asset_manifest.json').read_text(encoding='utf-8'))

    # ---- sources: the blend, the palette, the plan, every component blend ----
    sources = []
    for entry in [report['source'], report['palette'], report['plan'], report['catalog'],
                  report['component_instances']]:
        path = ROOT / entry['path']
        assert digest(path) == entry['sha256'], entry['path']
        sources.append({'path': entry['path'], 'sha256': entry['sha256'], 'bytes': path.stat().st_size})

    # ---- components: one row per component, runtime paths + glb hashes from disk ----
    components = []
    for c in sorted(report['components'], key=lambda r: r['asset_key']):
        key = c['asset_key']
        glb = ROOT / 'godot/assets/models/facilities/coffehouse' / key / (key + '.glb')
        prefab = ROOT / 'godot/scenes/components/facilities/coffehouse' / (key + '.tscn')
        assert glb.is_file(), glb
        assert prefab.is_file(), prefab
        staging = ROOT / c['staging_glb']['path'] if isinstance(c.get('staging_glb'), dict) else None
        components.append({
            'asset_id': c['asset_id'],
            'asset_key': key,
            'version': report['version'],
            # coffehouse was authored as one clean mesh per component (no per-object merge pass),
            # so before/after are the same counts read straight from the package report.
            'objects_before': c['objects'],
            'objects_after': c['objects'],
            'triangles_before': c['triangles'],
            'triangles_after': c['triangles'],
            'reduction_ratio': 0.0,
            'budget': None,
            'position_uv_role_sha256': c['geometry_sha256'],
            'glb_sha256': digest(glb),
            'glb_triangles': c['triangles'],
            'runtime_path': rel(glb),
            'prefab': rel(prefab),
        })
        if staging is not None and staging.is_file():
            components[-1]['staging_glb_sha256'] = digest(staging)

    # ---- the shipped runtime scene itself ----
    runtime = ROOT / 'godot/scenes/facilities/coffehouse.tscn'
    assert runtime.is_file(), runtime

    optimized = report['optimized_blend']
    opt_path = ROOT / optimized['path']
    assert digest(opt_path) == optimized['sha256'], optimized['path']

    out = {
        'sources': sources,
        'components': components,
        'optimization': [
            'evaluated mesh triangles',
            'component authored as one mesh per material role; no post-hoc object merge',
            'remove exact same-material face duplicates and zero-area faces; omit unused vertices',
            'retain enclosed faces and silhouette detail when impact is not proven',
        ],
        'optimized_blend': {
            'path': optimized['path'],
            'sha256': optimized['sha256'],
            'bytes': opt_path.stat().st_size,
        },
        'role': 'optimized',
        'source_unchanged_after_export': bool(report['source_unchanged']),
        'source_unchanged_after_assembly': bool(report['source_unchanged']),
        'runtime_scene': {
            'path': rel(runtime),
            'sha256': digest(runtime),
            'bytes': runtime.stat().st_size,
            'component_count': manifest['assembly']['static_instance_count'] and len(components),
            'instance_count': manifest['assembly']['static_instance_count'],
        },
    }
    # fidelity_psnr_db: only carry it through if the report actually measured it.
    fidelity = optimized.get('visual_comparison')
    if isinstance(fidelity, dict) and fidelity:
        out['fidelity_psnr_db'] = fidelity

    text = json.dumps(out, ensure_ascii=False, indent=2) + '\n'
    OUT.write_text(text, encoding='utf-8')
    print('wrote', rel(OUT), 'sources=%d components=%d' % (len(sources), len(components)))


if __name__ == '__main__':
    main()
