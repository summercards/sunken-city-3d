#!/usr/bin/env python3
"""重登记运行时资源库存的哈希，并为每条漂移附上提交依据。

`assets/registry/runtime_resource_inventory.json` 登记了运行文件的 sha256。
代码/场景/资产正常演进后这些哈希会漂移；按 AGENTS 第 9 条，不能批量刷新
来掩盖未知变更。本工具的做法是：

  1. 只处理「实际哈希 != 登记哈希」且 `git log` 能追到提交的文件；
  2. 追不到提交（未跟踪/未提交）的一律跳过并单列，留待提交后再登记；
  3. 默认 dry-run，只有显式 --apply 才写回库存；
  4. 输出每条漂移的「旧哈希 -> 新哈希 + 最后提交 + 提交说明」，可审计。

用法：
  python3 scripts/refresh_runtime_inventory.py                # 只报告
  python3 scripts/refresh_runtime_inventory.py --apply        # 写回
  python3 scripts/refresh_runtime_inventory.py --report out.json
"""
import argparse
import hashlib
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
INVENTORY = ROOT / 'assets' / 'registry' / 'runtime_resource_inventory.json'


def sha256_of(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def last_commit(rel_path: str):
    """返回 (短哈希, 提交说明)；未跟踪或无提交记录时返回 None。"""
    result = subprocess.run(
        ['git', 'log', '-1', '--format=%h%x00%s', '--', rel_path],
        cwd=str(ROOT), capture_output=True, text=True)
    out = result.stdout.strip()
    if not out:
        return None
    parts = out.split('\x00', 1)
    return parts[0], (parts[1] if len(parts) > 1 else '')


def uncommitted(rel_path: str) -> bool:
    """工作区内容与该路径最后一次提交的字节是否不同。

    有未提交改动时不能登记：登记的哈希必须对应仓库里的字节，否则等于把
    未审阅的工作副本固化成“已验证”。2026-12-04 发现 `tools/apply_water_layer.py`
    被并行编辑时正是这种情形。
    """
    result = subprocess.run(['git', 'diff', '--quiet', 'HEAD', '--', rel_path],
                            cwd=str(ROOT))
    if result.returncode != 0:
        return True
    # 新文件尚未被跟踪时 diff 不报差异，单独判一次。
    tracked = subprocess.run(['git', 'ls-files', '--error-unmatch', rel_path],
                             cwd=str(ROOT), capture_output=True)
    return tracked.returncode != 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument('--apply', action='store_true', help='写回库存（默认只报告）')
    parser.add_argument('--report', default='', help='把明细写成 JSON 报告')
    parser.add_argument('--quiet', action='store_true', help='只打印汇总')
    args = parser.parse_args()

    if not INVENTORY.is_file():
        print('FAIL: missing ' + str(INVENTORY), file=sys.stderr)
        return 1
    data = json.loads(INVENTORY.read_text(encoding='utf-8'))
    resources = data['resources']

    drift, untracked, missing = [], [], []
    for row in resources:
        rel = row['path']
        path = ROOT / rel
        if not path.is_file():
            missing.append(rel)
            continue
        actual = sha256_of(path)
        if actual == row.get('sha256'):
            continue
        if uncommitted(rel):
            untracked.append(rel)
            continue
        commit = last_commit(rel)
        if commit is None:
            untracked.append(rel)
            continue
        drift.append({'path': rel, 'old': row.get('sha256', ''), 'new': actual,
                      'commit': commit[0], 'subject': commit[1]})

    print('runtime resources: %d | drift: %d | untracked/uncommitted: %d | missing: %d'
          % (len(resources), len(drift), len(untracked), len(missing)))

    if not args.quiet:
        for item in drift:
            print('  %s\n    %s -> %s\n    %s %s'
                  % (item['path'], item['old'][:12], item['new'][:12],
                     item['commit'], item['subject'][:72]))
        for rel in untracked:
            print('  SKIP (uncommitted or no commit) %s' % rel)
        for rel in missing:
            print('  MISSING %s' % rel)

    if args.report:
        Path(args.report).write_text(json.dumps({
            'drift': drift, 'skipped_uncommitted': untracked, 'missing': missing,
        }, ensure_ascii=False, indent=1), encoding='utf-8')
        print('report -> ' + args.report)

    if not args.apply:
        print('dry-run: pass --apply to re-register %d hash(es)' % len(drift))
        return 0

    by_path = {row['path']: row for row in resources}
    for item in drift:
        by_path[item['path']]['sha256'] = item['new']
    INVENTORY.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n',
                         encoding='utf-8')
    print('applied: %d hash(es) re-registered; %d skipped (uncommitted), %d missing'
          % (len(drift), len(untracked), len(missing)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
