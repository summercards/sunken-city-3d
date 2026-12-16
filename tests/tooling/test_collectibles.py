"""收藏品总控的只读、键冲突和候选隔离回归。"""
from contextlib import redirect_stderr, redirect_stdout
import importlib.util
import io
from html.parser import HTMLParser
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location('collectibles', ROOT / 'scripts/collectibles.py')
cli = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(cli)


def mug():
    return {'id': 'keepsake_mug', 'model': 'mug', 'asset_id': 'SEA-ITEM-KEEPSAKE-MUG',
            'label': '双耳杯', 'family': '器皿', 'brief': '双耳造型', 'icon': '杯',
            'prefab': 'res://scenes/components/items/keepsakes/v001/mug.tscn', 'color': '#abcdef',
            'sell': 24, 'mass': .42, 'stack': 1, 'capabilities': {'mount': 'right_hand', 'throw': True},
            'electronic': False}


class CollectibleTests(unittest.TestCase):
    def test_default_help_never_loads_data(self):
        with patch.object(cli, 'load_tables', side_effect=AssertionError), redirect_stdout(io.StringIO()) as out:
            self.assertEqual(cli.main([]), 0)
        self.assertIn('report', out.getvalue())

    def test_lookup_rejects_cross_field_collisions(self):
        row = mug()
        for key in ('keepsake_mug', 'mug', 'sea-item-keepsake-mug'):
            self.assertIs(cli.lookup([row], key), row)
        with self.assertRaisesRegex(cli.Error, '冲突'):
            cli.lookup([row, {'id': 'mug'}], 'MUG')

    def test_optional_actions_and_dive_are_validated(self):
        row = mug()
        maps = {'dive_home_seabed'}
        self.assertEqual(cli.row_errors(row, maps), [])
        row['capabilities'] = {'throw': True, 'room_use': {'id': 'read_clock', 'label': '看时间',
                                                          'conditions': ['broken', 'broken']}}
        row['dive'] = {'rank': True, 'weights': {'dive_home_seabed': -1, 'dive_typo': 2}, 'home_span_m': .1}
        errors = '\n'.join(cli.row_errors(row, maps))
        for fragment in ('依赖 mount', '依赖 place_room', 'read_clock 不支持 broken', 'conditions', 'rank', 'dive_typo', '正权重'):
            self.assertIn(fragment, errors)

    def test_official_actions_need_registration_but_drafts_can_plan_them(self):
        caps = {'place_room': True, 'room_use': {'id': 'planned_lamp', 'label': '点灯', 'conditions': ['worn']}}
        self.assertEqual(cli.action_errors(caps), [])
        self.assertIn('未登记可执行动作 planned_lamp', ' '.join(cli.action_errors(caps, cli.registered_actions())))
        self.assertIn('read_clock', cli.registered_actions())

    def test_official_glb_geometry_and_candidate_import_settings(self):
        paths = cli.paths('mug', 'v001')
        geometry = cli.glb_contract(ROOT / paths['runtime_path'], 'mug')
        self.assertEqual(geometry['triangles'], 1084)
        self.assertLessEqual(geometry['triangles'], cli.TRIANGLE_BUDGET)
        target = cli.paths('mug', 'v002')['runtime_path']
        import_text = cli.import_settings(target)
        self.assertIn(f'source_file="{cli.res(target)}"', import_text)
        self.assertIn(f'import_script/path="{cli.IMPORT_SCRIPT}"', import_text)

    def test_dimensions_are_local_xyz_and_home_is_uniform(self):
        bounds = [[-.15, 0.0, -.09], [.15, .18, .09]]
        row = mug()
        self.assertEqual(cli.item_dimensions(row, bounds, set()), {
            'model_size_m': [.30, .18, .18], 'home_size_m': None,
        })
        # 家园独立定点可没有自然池，仍按正式的最小展示最长边放大。
        marker = {row['id']}
        home = cli.item_dimensions(row, bounds, marker)['home_size_m']
        for actual, expected in zip(home, [1.70, 1.02, 1.02]):
            self.assertAlmostEqual(actual, expected)
        row['dive'] = {'rank': 80, 'weights': {cli.HOME_POOL: 9}, 'home_span_m': 1.73}
        home = cli.item_dimensions(row, bounds, set())['home_size_m']
        for actual, expected in zip(home, [1.73, 1.038, 1.038]):
            self.assertAlmostEqual(actual, expected)
        row['dive']['weights'][cli.HOME_POOL] = 0
        self.assertIsNone(cli.item_dimensions(row, bounds, set())['home_size_m'])

    def test_stale_manifest_bounds_fail_instead_of_showing_stale_dimensions(self):
        row = mug()
        _, assets = cli.load_tables()
        manifest_path = ROOT / cli.paths('mug', 'v001')['manifest']
        read = cli.read_object

        def with_stale_bounds(path):
            data = read(path)
            if path == manifest_path:
                data['godot_bounds'][1][1] += .02
            return data

        with patch.object(cli, 'read_object', side_effect=with_stale_bounds):
            with self.assertRaisesRegex(cli.Error, 'manifest.godot_bounds 与正式 GLB'):
                cli.join(row, assets)

    def test_list_dimensions_covers_catalog_and_is_opt_in(self):
        rows, _ = cli.load_tables()
        with redirect_stdout(io.StringIO()) as out:
            self.assertEqual(cli.main(['list', '--dimensions']), 0)
        fields = [line.split('\t') for line in out.getvalue().splitlines()]
        self.assertEqual([line[0] for line in fields], [row['id'] for row in rows])
        self.assertTrue(all(len(line) == 7 and line[5].endswith(' cm') for line in fields))
        mug_line = next(line for line in fields if line[0] == 'keepsake_mug')
        self.assertEqual(mug_line[-2:], ['31.7 × 18.0 × 18.7 cm', '1.73 × 0.98 × 1.02 m'])
        with redirect_stdout(io.StringIO()) as out:
            self.assertEqual(cli.main(['list']), 0)
        self.assertTrue(all(len(line.split('\t')) == 5 for line in out.getvalue().splitlines()))

    def test_repaired_only_from_valid_recipe(self):
        recipe = {'inspect': '检查', 'reply': '修好', 'worn': {'wood': 1}, 'broken': {'parts': 2}}
        self.assertEqual(cli.row_errors(dict(mug(), repair=recipe), set()), [])
        for bad in [{}, {'parts': True}, {'parts': -1}, {'glass': 1.2}, {'coins': 1}, {'unknown': 1}]:
            self.assertTrue(cli.repair_errors(dict(recipe, broken=bad)))
        self.assertTrue(cli.repair_errors(dict(recipe, reply='')))
        self.assertTrue(cli.repair_errors(dict(recipe, bonus={})))
        prices = {p['id']: p['price'] for p in cli.collectible_prices(mug())}
        self.assertEqual(prices['keepsake_mug_repaired'], prices['keepsake_mug'])
        with patch.object(cli, 'ordinary_ids', return_value=['keepsake_mug_repaired']):
            self.assertIn('键冲突 keepsake_mug_repaired', '\n'.join(cli.check([mug()], [])))

    def test_variant_collision_and_duplicate_rank(self):
        row = mug()
        row['dive'] = {'rank': 80, 'weights': {'dive_home_seabed': 9}, 'home_span_m': 1.73}
        other = {**row, 'id': 'keepsake_new', 'model': 'new', 'asset_id': 'SEA-ITEM-KEEPSAKE-NEW'}
        with patch.object(cli, 'ordinary_ids', return_value=['keepsake_mug_worn']):
            errors = '\n'.join(cli.check([row, other], []))
        self.assertIn('键冲突 keepsake_mug_worn', errors)
        self.assertIn('dive.rank 80', errors)

    def test_existing_prepare_copies_source_and_palette_to_unique_candidates(self):
        assets = cli.objects(cli.read_object(ROOT / cli.LEDGER), 'assets')
        order = cli.make_plan('mug', 'v999', [mug()], assets)
        size = order['base']['dimensions']['model_size_m']
        self.assertEqual([round(axis * 100, 1) for axis in size], [31.7, 18.0, 18.7])
        with tempfile.TemporaryDirectory() as work, patch.dict(cli.os.environ, {'SEA_WORK_ROOT': work}):
            first = cli.prepare(order.copy())
            second = cli.prepare(order.copy())
            self.assertNotEqual(first, second)
            _, _, proposed, source, palette = cli.read_candidate(str(first))
            original = ROOT / order['base']['source']
            self.assertFalse(source.samefile(original))
            self.assertEqual(cli.digest(source), cli.digest(original))
            self.assertEqual(cli.digest(palette), cli.digest(ROOT / order['source_palette']))
            self.assertFalse((first / proposed['runtime_path']).exists())
            source.unlink()
            source.symlink_to(original)
            with self.assertRaisesRegex(cli.Error, '符号链接'):
                cli.read_candidate(str(first))

    def test_prepare_unknown_requires_both_draft_fields(self):
        with patch.object(cli, 'load_tables', return_value=([mug()], [])), redirect_stderr(io.StringIO()) as err:
            self.assertEqual(cli.main(['prepare', 'new_mug', '--version', 'v001']), 1)
        self.assertIn('--name 与 --family', err.getvalue())

    def test_draft_creates_only_work_order_and_palette(self):
        with tempfile.TemporaryDirectory() as work, patch.dict(cli.os.environ, {'SEA_WORK_ROOT': work}):
            with patch.object(cli, 'ordinary_ids', return_value=[]):
                order = cli.make_plan('new_mug', 'v001', [mug()], [], name='草稿杯', family='器皿', draft=True)
            candidate = cli.prepare(order)
            self.assertFalse(order['registered'])
            self.assertEqual(order['capabilities'], {})
            self.assertIsNone(order['hold_position_m'])
            self.assertTrue((candidate / 'work_order.json').is_file())
            self.assertTrue((candidate / order['source_palette']).is_file())
            self.assertFalse((candidate / order['official_paths']['source']).exists())
            with self.assertRaisesRegex(cli.Error, '填写造型 brief'):
                cli.read_candidate(str(candidate))
            order['brief'] = '手持试样'
            order['capabilities']['mount'] = 'right_hand'
            cli.write_object(candidate / 'work_order.json', order)
            with self.assertRaisesRegex(cli.Error, 'hold_position_m'):
                cli.read_candidate(str(candidate))

    def test_dashboard_links_resolve_to_authoritative_files_and_sections(self):
        spec = importlib.util.spec_from_file_location('collectible_dashboard', ROOT / 'scripts/collectible_dashboard.py')
        dashboard = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(dashboard)

        class LinkParser(HTMLParser):
            def __init__(self):
                super().__init__()
                self.links = []

            def handle_starttag(self, tag, attrs):
                if tag == 'a':
                    self.links.append(dict(attrs).get('href', ''))

        rows, assets = cli.load_tables()
        joined = [cli.join(row, assets) for row in rows]
        with tempfile.TemporaryDirectory() as work:
            output = Path(work) / '资料网页.html'
            dashboard.write_dashboard(ROOT, joined, output)
            html = output.read_text(encoding='utf-8')
            parser = LinkParser()
            parser.feed(html)
            for title, relative, anchor in dashboard.REFERENCES:
                target = ROOT / relative
                self.assertTrue(target.is_file(), title)
                self.assertIn(target.as_uri() + ('#' + anchor if anchor else ''), parser.links)
                if anchor:
                    self.assertIn(f'id="{anchor}"', target.read_text(encoding='utf-8'))
            self.assertIn('supports_place', html)
            self.assertIn('独立旋转网格', html)
            self.assertNotIn('@@DASHBOARD_', html)
        with tempfile.TemporaryDirectory() as work:
            with self.assertRaises(FileNotFoundError):
                dashboard.reference_links(Path(work))

    def test_workspace_inside_repository_is_rejected(self):
        with patch.dict(cli.os.environ, {'SEA_WORK_ROOT': str(ROOT / 'outputs')}):
            with self.assertRaisesRegex(cli.Error, '必须在仓库外'):
                cli.output_root()


if __name__ == '__main__':
    unittest.main()
