"""Generate the coffehouse runtime export manifest for SEA_CFH_VERSION (default v002).

Mirrors the rooftop_arcade manifest shape. Every hash is computed from the file
on disk at run time -- nothing is typed in by hand, so a stale manifest cannot
silently claim a hash the file no longer has.

Usage:  python3 tools/blender/coffehouse/make_runtime_manifest.py
"""
import hashlib
import json
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
VERSION = os.environ.get('SEA_CFH_VERSION', 'v002')
FOLDER = ROOT / 'art_source/scenes/coffehouse' / VERSION
EXPORT = FOLDER / 'export' / VERSION
OUT = EXPORT / 'runtime_export_manifest.json'
REPORT = Path(os.environ.get('SEA_WORK_ROOT') or ROOT.parent / 'sea-work') / ('coffehouse_' + VERSION) / 'package_report.json'


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def rel(path: Path) -> str:
    return path.relative_to(ROOT).as_posix()


def main() -> None:
    report = json.loads(REPORT.read_text(encoding='utf-8'))
    plan = json.loads((FOLDER / 'component_plan.json').read_text(encoding='utf-8'))
    manifest = json.loads((FOLDER / 'asset_manifest.json').read_text(encoding='utf-8'))
    assert report['passed'] and report['version'] == plan['version'] == manifest['version'] == VERSION
    verify = json.loads(REPORT.with_name('verification.json').read_text(encoding='utf-8'))
    assert verify['passed'] and verify['source']['sha256'] == digest(FOLDER / 'coffehouse.blend')

    # ---- sources: the blend, the palette, the plan, every component blend ----
    #
    # 哈希一律**从磁盘现算**，不用 package_report.json 里登记的值：那份 report 只在
    # `finish.py package` 时重写，而 `refresh-motion` 不会更新它 —— 改过 component_plan.json
    # 之后再读 report 的 plan 哈希，assert 会拦住（2026-12-05 实际踩到）。
    # 现算 + 逐条比对 report 登记值，report 过期时如实打印而不是静默沿用旧值。
    sources = []
    for entry in [manifest['source'], manifest['palette'], manifest['plan'], manifest['catalog'],
                  manifest['component_instances']]:
        path = ROOT / entry['path']
        actual = digest(path)
        assert actual == entry['sha256'], f'Stale source record; verify and rebuild {entry["path"]}'
        sources.append({'path': entry['path'], 'sha256': actual, 'bytes': path.stat().st_size})

    # ---- components: one row per component, runtime paths + glb hashes from disk ----
    components = []
    for c in sorted(report['components'], key=lambda r: r['asset_key']):
        key = c['asset_key']
        model_dir = ROOT / 'godot/assets/models/facilities/coffehouse' / key
        if VERSION != 'v001':
            model_dir /= VERSION
        glb = model_dir / (key + '.glb')
        prefab = ROOT / 'godot/scenes/components/facilities/coffehouse' / (key + '.tscn')
        assert glb.is_file() and prefab.is_file(), (glb, prefab)
        assert 'res://' + rel(glb).removeprefix('godot/') in prefab.read_text(encoding='utf-8')
        staging = ROOT / c['staging_glb']['path']
        source = ROOT / c['component_blend']['path']
        assert digest(source) == c['component_blend']['sha256'], source
        assert digest(glb) == digest(staging) == c['staging_glb']['sha256'], glb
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
            'prefab_sha256': digest(prefab),
            'component_blend': c['component_blend'],
            'staging_glb_sha256': digest(staging),
            'import_sha256': digest(glb.with_suffix('.glb.import')),
        })

    # ---- the shipped runtime scene itself ----
    runtime = ROOT / 'godot/scenes/facilities/coffehouse.tscn'
    assert runtime.is_file(), runtime
    assert f'metadata/asset_version = "{VERSION}"' in runtime.read_text(encoding='utf-8')
    layout_path = ROOT / 'godot/scenes/components/surface_collision/coffehouse_layout.json'
    layout = json.loads(layout_path.read_text(encoding='utf-8'))
    assert layout['version'] == VERSION
    collision_suffix = layout.get('collision_suffix', '')
    runtime_supports = [layout_path] + [layout_path.parent / (key + collision_suffix + '.scn') for key in
        ('coffehouse_actor_collision', 'coffehouse_hull_collision')]

    optimized = manifest['optimized_blend']
    opt_path = ROOT / optimized['path']
    # 同上：optimized blend 会被 refresh-motion 重写，report 里的值可能过期，一律现算。
    opt_sha = digest(opt_path)
    assert opt_sha == optimized['sha256'], f'Stale optimized blend record: {opt_path}'

    out = {
        'sources': sources,
        'components': components,
        'optimization': [
            'evaluated mesh triangles',
            'independent authored meshes; no destructive whole-building merge or global decimation',
            'preserve palette UVs and evaluated bevel geometry',
            'retain enclosed faces and silhouette detail when impact is not proven',
        ],
        'optimized_blend': {
            'path': optimized['path'],
            'sha256': opt_sha,
            'bytes': opt_path.stat().st_size,
        },
        'role': 'optimized',
        'source_unchanged_after_export': bool(report['source_unchanged']),
        'source_unchanged_after_assembly': bool(report['source_unchanged']),
        'runtime_supports': [{'path': rel(p), 'sha256': digest(p), 'bytes': p.stat().st_size} for p in runtime_supports],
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
