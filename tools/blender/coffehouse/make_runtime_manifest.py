"""Generate the coffehouse runtime export manifest for SEA_CFH_VERSION (default v002).

Mirrors the rooftop_arcade manifest shape. Every hash is computed from the file
on disk at run time -- nothing is typed in by hand, so a stale manifest cannot
silently claim a hash the file no longer has.

Usage:  python3 tools/blender/coffehouse/make_runtime_manifest.py
"""
from __future__ import annotations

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
VIEWS = ('hero', 'front', 'right', 'back', 'top', 'bar', 'cabin', 'plan', 'dollhouse', 'roof')
MOTION_PATHS = ('godot/src/ambient/coffehouse_breeze.gd', 'godot/shaders/coffehouse_breeze.gdshader')


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def rel(path: Path) -> str:
    return path.relative_to(ROOT).as_posix()


def read(path: Path) -> dict:
    return json.loads(path.read_text(encoding='utf-8'))


def file_record(path: Path) -> dict:
    return {'path': rel(path), 'sha256': digest(path), 'bytes': path.stat().st_size}


def runtime_removed(plan: dict) -> list[str]:
    return list(plan.get('runtime_revision', {}).get('removed_instances', []))


def check_incremental_evidence(work: Path, manifest: dict, verify: dict, palette_check: dict, removed: list[str]) -> None:
    source = FOLDER / 'coffehouse.blend'
    assert verify['passed'] and verify['source'] == manifest['source'] == file_record(source), source
    assert manifest['source_sha256'] == verify['source']['sha256']
    assert verify['palette'] == manifest['palette'] == file_record(ROOT / manifest['palette']['path'])
    assert palette_check['passed'] and Path(palette_check['blend']).resolve() == source, work / 'validate.json'
    # validate.json 和渲染图不含源 SHA；至少拒绝早于母版的证据。
    source_mtime = source.stat().st_mtime_ns
    assert (work / 'validate.json').stat().st_mtime_ns >= source_mtime, 'PaletteUV 检查早于当前母版'
    packages = verify['deliverables']
    reopened = packages['inspected_packages']
    assert packages['status'] == 'inspected' and packages['optimized_reopened']
    assert len(reopened) == len(manifest['components']) == 50
    assert {c['asset_key'] for c in reopened if c['passed']} == {c['asset_key'] for c in manifest['components']}
    # 运行修订（从正式总成移除实例）沿用同一 v003 母版和验收，不重建几何。
    if removed:
        assert 'pergola_canopy_018' in removed, removed
    for name in VIEWS:
        path = work / (name + '.png')
        if removed and not path.is_file():
            continue
        assert path.stat().st_mtime_ns >= source_mtime, f'渲染图早于当前母版：{path}'
        with path.open('rb') as image:
            assert image.read(8) == b'\x89PNG\r\n\x1a\n' and path.stat().st_size > 8, path


def base_runtime(plan: dict) -> dict:
    base = plan['base_version']
    assert base != VERSION and FOLDER.with_name(base).is_dir(), base
    return read(FOLDER.with_name(base) / 'export' / base / OUT.name)


def runtime_files(plan: dict, base: dict | None) -> tuple[dict, list, list]:
    runtime = ROOT / 'godot/scenes/facilities/coffehouse.tscn'
    scene = runtime.read_text(encoding='utf-8')
    assert f'metadata/asset_version = "{VERSION}"' in scene, runtime
    layout_version = plan['runtime_revision']['layout_version'] if base is not None else VERSION
    layout_path = ROOT / 'godot/scenes/components/surface_collision/coffehouse_layout.json'
    layout = read(layout_path)
    assert layout['version'] == layout_version, layout_path
    suffix = layout.get('collision_suffix', '')
    collisions = [layout_path.with_name(f'coffehouse_{role}_collision{suffix}.scn') for role in ('actor', 'hull')]
    supports = [file_record(p) for p in [layout_path, *collisions]]
    motion = []
    if base is not None:
        assert f'metadata/layout_version = "{layout_version}"' in scene, runtime
        # 运行清单只增不减；若只因运行修订移除了实例，布局新增了记录字段，
        # 仍要求碰撞 SCN 与底版一致，并以场景/布局声明的实例数一致收口。
        assert finalised_runtime_instances(layout, plan) == runtime_instance_count(scene), runtime
        for old_support, new_support in zip(base['runtime_supports'], supports):
            if old_support != new_support:
                assert old_support['path'].endswith('coffehouse_layout.json') and plan.get('runtime_revision', {}).get('removed_instances'), old_support
        assert all('res://' + rel(p).removeprefix('godot/') in scene for p in collisions), runtime
        script, shader = ('res://' + p.removeprefix('godot/') for p in MOTION_PATHS)
        assert script in scene and (shader in scene or shader in (ROOT / MOTION_PATHS[0]).read_text(encoding='utf-8')), runtime
        motion = [file_record(ROOT / p) for p in MOTION_PATHS]
    return file_record(runtime), supports, motion


def runtime_file_text() -> str:
    return (ROOT / 'godot/scenes/facilities/coffehouse.tscn').read_text(encoding='utf-8')


def runtime_instance_count(scene: str) -> int:
    for line in scene.splitlines():
        if line.startswith('metadata/instance_count = '):
            return int(line.split('=', 1)[1].strip())
    raise AssertionError('运行场景缺 metadata/instance_count')


def finalised_runtime_instances(layout: dict, plan: dict) -> int:
    return len(layout['instances'])


def build_manifest() -> dict:
    report = read(REPORT)
    plan = read(FOLDER / 'component_plan.json')
    manifest = read(FOLDER / 'asset_manifest.json')
    assert report['passed'] and report['version'] == plan['version'] == manifest['version'] == VERSION
    verify = read(REPORT.with_name('verification.json'))
    assert verify['passed'] and verify['source']['sha256'] == digest(FOLDER / 'coffehouse.blend')
    base = None
    if 'runtime_revision' in plan or VERSION == 'v003':
        removed = runtime_removed(plan)
        check_incremental_evidence(REPORT.parent, manifest, verify, read(REPORT.with_name('validate.json')), removed)
        base = base_runtime(plan)
        base_components = {c['asset_key']: c for c in base['components']}
        revised = plan['palette_revision']['component']
        assert revised in base_components and len(base['components']) == len(base_components) == 50
        assert report['source_unchanged'] and report['source'] == manifest['source']
        assert report['components'] == manifest['components']
        assert {c['asset_key'] for c in report['components']} == set(base_components)
        assert len({c['asset_id'] for c in report['components']}) == 50
        assert manifest['assembly']['static_instance_count'] == base['runtime_scene']['instance_count']

    # refresh-motion 不更新 package_report；总成文件用最新 asset_manifest 核对。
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
        package_version = c.get('package_version', VERSION)
        if base is not None:
            expected = VERSION if key == revised else plan['base_version']
            assert c['package_version'] == expected, key
            package_folder = FOLDER.with_name(package_version)
            assert c['component_blend']['path'] == rel(package_folder / 'components' / (key + '.blend')), key
            assert c['staging_glb']['path'] == rel(package_folder / 'export' / package_version / (key + '.glb')), key
        model_dir = ROOT / 'godot/assets/models/facilities/coffehouse' / key
        if package_version != 'v001':
            model_dir /= package_version
        glb = model_dir / (key + '.glb')
        prefab = ROOT / 'godot/scenes/components/facilities/coffehouse' / (key + '.tscn')
        assert glb.is_file() and prefab.is_file(), (glb, prefab)
        assert 'res://' + rel(glb).removeprefix('godot/') in prefab.read_text(encoding='utf-8')
        staging = ROOT / c['staging_glb']['path']
        source = ROOT / c['component_blend']['path']
        glb_sha, staging_sha = digest(glb), digest(staging)
        assert digest(source) == c['component_blend']['sha256'], source
        assert glb_sha == staging_sha == c['staging_glb']['sha256'], glb
        row = {
            'asset_id': c['asset_id'],
            'asset_key': key,
            'version': package_version,
            # coffehouse was authored as one clean mesh per component (no per-object merge pass),
            # so before/after are the same counts read straight from the package report.
            'objects_before': c['objects'],
            'objects_after': c['objects'],
            'triangles_before': c['triangles'],
            'triangles_after': c['triangles'],
            'reduction_ratio': 0.0,
            'budget': None,
            'position_uv_role_sha256': c['geometry_sha256'],
            'glb_sha256': glb_sha,
            'glb_triangles': c['triangles'],
            'runtime_path': rel(glb),
            'prefab': rel(prefab),
            'prefab_sha256': digest(prefab),
            'component_blend': c['component_blend'],
            'staging_glb_sha256': staging_sha,
            'import_sha256': digest(glb.with_suffix('.glb.import')),
        }
        if base is not None:
            row['staging_path'] = rel(staging)
            if key != revised:
                for field, value in base_components[key].items():
                    assert row[field] == value, f'继承组件 {key} 与底版运行清单的 {field} 不一致'
        components.append(row)

    runtime, supports, motion = runtime_files(plan, base)
    assert runtime == file_record(ROOT / 'godot/scenes/facilities/coffehouse.tscn')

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
        'runtime_supports': supports,
        'runtime_scene': {
            **runtime,
            'component_count': manifest['assembly']['static_instance_count'] and len(components),
            'instance_count': runtime_instance_count(runtime_file_text()),
        },
    }
    if base is not None:
        out.update(asset_version=VERSION, layout_version=plan['runtime_revision']['layout_version'],
                   base_version=plan['base_version'], runtime_motion=motion)
        removed = runtime_removed(plan)
        if removed:
            out['runtime_removed_instances'] = removed
            out['source_instance_count'] = base['runtime_scene']['instance_count']
    # fidelity_psnr_db: only carry it through if the report actually measured it.
    fidelity = optimized.get('visual_comparison')
    if isinstance(fidelity, dict) and fidelity:
        out['fidelity_psnr_db'] = fidelity

    return out


def main() -> None:
    out = build_manifest()
    text = json.dumps(out, ensure_ascii=False, indent=2) + '\n'
    OUT.write_text(text, encoding='utf-8')
    print('wrote', rel(OUT), 'sources=%d components=%d' % (len(out['sources']), len(out['components'])))


if __name__ == '__main__':
    main()
