#!/usr/bin/env python3
"""检查测试与工具是否还引用 main.gd 里已退役的接口。

背景：`36f9803c` 把「目标点航线 / 步行推进」整条管线换成原生导航，从 main.gd
删掉 36 个成员，但 42 个测试/工具文件仍在调用。它们不会在编译期报错，而是运行时
`Nonexistent function` 崩掉、再跑满超时才算失败——套件变红、原因却看不见。

本检查做两件事：
1. 退役且仍无定义的成员，调用方必须与 `tests/tooling/retired_main_api.json`
   记录一致；出现新的调用方即失败（防止债务继续扩大）。
2. 记录里的调用方消失后也失败，提示更新清单（债务还清就要销账，记录不能过期）。

某个成员若已在 main.gd 里重新实现（如只做委托的 `_is_open_water`），自动跳过，
不再计为债务。
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEDGER = ROOT / 'tests' / 'tooling' / 'retired_main_api.json'
MAIN = ROOT / 'godot' / 'src' / 'bootstrap' / 'main.gd'


def defined_members() -> set:
    text = MAIN.read_text(encoding='utf-8')
    names = set(re.findall(r'^\s*(?:static\s+)?func\s+([A-Za-z_]\w*)', text, re.M))
    names |= set(re.findall(r'^\s*(?:@onready\s+)?var\s+([A-Za-z_]\w*)', text, re.M))
    names |= set(re.findall(r'^\s*const\s+([A-Za-z_]\w*)', text, re.M))
    names |= set(re.findall(r'^\s*signal\s+([A-Za-z_]\w*)', text, re.M))
    return names


def scan(name: str) -> set:
    pattern = re.compile(r'\bmain\.' + re.escape(name) + r'\b')
    hits = set()
    for base in ('godot/tests', 'godot/tools'):
        for path in (ROOT / base).rglob('*.gd'):
            if pattern.search(path.read_text(encoding='utf-8')):
                hits.add(str(path.relative_to(ROOT)))
    return hits


def main() -> int:
    if not LEDGER.is_file():
        print('FAIL: missing ' + str(LEDGER.relative_to(ROOT)))
        return 1
    data = json.loads(LEDGER.read_text(encoding='utf-8'))
    available = defined_members()
    problems = []
    restored = []
    debt = 0
    for name, entry in sorted(data['retired'].items()):
        recorded = set(entry.get('callers', []))
        if name in available:
            restored.append(name)
            if recorded:
                problems.append('%s: 已在 main.gd 重新实现，请从清单删除（记录里还有 %d 个调用方）'
                                % (name, len(recorded)))
            continue
        actual = scan(name)
        debt += len(actual)
        for path in sorted(actual - recorded):
            problems.append('%s: 新调用方 %s（退役于 %s）' % (name, path, data['removed_in']))
        for path in sorted(recorded - actual):
            problems.append('%s: 记录里的调用方 %s 已不再引用，请销账' % (name, path))

    for line in problems:
        print('FAIL:', line)
    documented = len(data.get('restored', {}))
    print('%s: %d retired members, %d still referenced by tests/tools, %d restored earlier, %d problems'
          % ('FAIL' if problems else 'PASS', len(data['retired']), debt, documented, len(problems)))
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
