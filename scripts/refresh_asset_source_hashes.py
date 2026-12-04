#!/usr/bin/env python3
"""重登记资产账本的 source_sha256，并为每条漂移附上提交依据。

与 `refresh_runtime_inventory.py` 同一原则（AGENTS 第 9 条）：
只更新「源文件实际哈希 != 登记哈希」且 `git log` 能追到提交的记录；
追不到提交的跳过并单列；默认 dry-run。

只动 `source_sha256`，不改 asset_id / stage / license / 分类等语义字段。
scenes 域的建筑视图只存 asset_ids、不含哈希，因此本工具不改视图。

用法：
  python3 scripts/refresh_asset_source_hashes.py
  python3 scripts/refresh_asset_source_hashes.py --apply
"""
import argparse
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
INDEX = ROOT / 'assets' / 'registry' / 'ledger_index.json'


def sha256_of(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def last_commit(rel_path: str):
    result = subprocess.run(
        ['git', 'log', '-1', '--format=%h%x00%s', '--', rel_path],
        cwd=str(ROOT), capture_output=True, text=True)
    out = result.stdout.strip()
    if not out:
        return None
    parts = out.split('\x00', 1)
    return parts[0], (parts[1] if len(parts) > 1 else '')


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument('--apply', action='store_true', help='写回账本（默认只报告）')
    parser.add_argument('--quiet', action='store_true')
    args = parser.parse_args()

    index = json.loads(INDEX.read_text(encoding='utf-8'))
    drift, untracked, missing = [], [], []
    books = []  # (path, data, asset_key)

    for domain, route in index['domains'].items():
        book_path = ROOT / route['ledger']
        data = json.loads(book_path.read_text(encoding='utf-8'))
        assets = data[route['asset_key']]
        books.append((book_path, data, route['asset_key']))
        for asset in assets:
            recorded = asset.get('source_sha256')
            source = asset.get('source')
            if not recorded or not source:
                continue
            path = ROOT / source
            if not path.is_file():
                missing.append((asset['asset_id'], source))
                continue
            actual = sha256_of(path)
            if actual == recorded:
                continue
            commit = last_commit(source)
            if commit is None:
                untracked.append((asset['asset_id'], source))
                continue
            drift.append({'asset_id': asset['asset_id'], 'domain': domain,
                          'source': source, 'old': recorded, 'new': actual,
                          'commit': commit[0], 'subject': commit[1]})

    print('asset ledgers: %d | source hash drift: %d | uncommitted: %d | missing: %d'
          % (len(books), len(drift), len(untracked), len(missing)))
    if not args.quiet:
        for item in drift:
            print('  %-38s %s\n    %s -> %s\n    %s %s'
                  % (item['asset_id'], item['source'],
                     item['old'][:12], item['new'][:12],
                     item['commit'], item['subject'][:64]))
        for aid, src in untracked:
            print('  SKIP (no commit) %s %s' % (aid, src))
        for aid, src in missing:
            print('  MISSING %s %s' % (aid, src))

    if not args.apply:
        print('dry-run: pass --apply to re-register %d source hash(es)' % len(drift))
        return 0

    by_id = {item['asset_id']: item['new'] for item in drift}
    touched = 0
    for book_path, data, key in books:
        if patch_book(book_path, by_id):
            touched += 1
            print('updated ' + str(book_path.relative_to(ROOT)))

    # current_source_index.json 是九个分账本的只读投影（见 assets/registry/README.md），
    # 账本一变就必须重建，否则契约检查报 source index differs from asset ledger。
    if sync_source_index(index):
        print('rebuilt assets/registry/current_source_index.json')
    print('applied: %d source hash(es) in %d ledger(s); %d skipped, %d missing'
          % (len(drift), touched, len(untracked), len(missing)))
    return 0


def patch_book(book_path: Path, updates) -> bool:
    """只替换目标 AssetID 块内的 source_sha256 值，保留文件其余排版。

    用 json.dumps 重写会把原本紧凑的数组展开成多行，制造无意义的 diff
    （2026-12-04 首次执行时 ui.json 因此多出 20 行格式噪音）。
    """
    text = book_path.read_text(encoding='utf-8')
    original = text
    for asset_id, new_hash in updates.items():
        marker = '"asset_id": "%s"' % asset_id
        start = text.find(marker)
        if start < 0:
            continue
        nxt = text.find('"asset_id":', start + len(marker))
        end = nxt if nxt > 0 else len(text)
        block = text[start:end]
        match = re.search(r'("source_sha256":\s*")([0-9a-f]{64})(")', block)
        if not match or match.group(2) == new_hash:
            continue
        block = block[:match.start(2)] + new_hash + block[match.end(2):]
        text = text[:start] + block + text[end:]
    if text == original:
        return False
    book_path.write_text(text, encoding='utf-8')
    return True


def sync_source_index(index) -> bool:
    """按 domains 顺序 + 账本内顺序重建源索引，返回是否与磁盘现状不同。"""
    rows = []
    for domain, route in index['domains'].items():
        data = json.loads((ROOT / route['ledger']).read_text(encoding='utf-8'))
        for asset in data[route['asset_key']]:
            rows.append({k: asset[k] for k in
                         ['asset_id', 'source', 'source_sha256', 'manifest']})
    target = ROOT / 'assets' / 'registry' / 'current_source_index.json'
    current = target.read_text(encoding='utf-8') if target.is_file() else ''
    try:
        if json.loads(current).get('sources') == rows:
            return False
    except json.JSONDecodeError:
        pass
    target.write_text(json.dumps({'sources': rows}, ensure_ascii=False, indent=2) + '\n',
                      encoding='utf-8')
    return True


if __name__ == '__main__':
    sys.exit(main())
