"""Read-only v004 source check. Visual grouping and external props need in-game review."""
import json
import re
import sys
from collections import Counter
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[4]
SOURCE = ROOT / "art_source/scenes/submerged_city/v004"
sys.path.insert(0, str(SOURCE))
import settlement

STRUCTURE = {"north", "south", "girder", "seat0", "seat1"}


def measure(parts):
    # Credit each structural role once. Any additional solid uses the debris budget.
    remaining = STRUCTURE.copy()
    debris = []
    for part in parts:
        if part.paint:
            continue
        if part.name in remaining:
            remaining.remove(part.name)
        else:
            debris.append(part.poly)
    if remaining:
        raise ValueError(f"缺少主结构或支座 {sorted(remaining)}")
    if len(debris) > 3:
        raise ValueError(f"额外残块 {len(debris)} 块，超过 3 块")
    # In [-1,1] across the road, find the uninterrupted band containing
    # the centreline. The two clear margins need not be symmetric.
    left, right = -1., 1.
    for poly in debris:
        us = [u for u, _ in poly]
        if max(us) < 0:
            left = max(left, max(us))
        elif min(us) > 0:
            right = min(right, min(us))
        else:
            raise ValueError("额外残块覆盖中心线")
    clear = (right - left) / 2
    if clear < .20 - 1e-10:
        raise ValueError(f"路心连续留白仅 {clear:.2%}，不足 20%")
    ratio = sum(abs(settlement.area(p)) for p in debris) / settlement.area(settlement.BED)
    if ratio > .20 + 1e-10:
        raise ValueError(f"残块投影合计占浅底 {ratio:.2%}，超过 20%")
    return len(debris), ratio, clear


def main():
    sites = json.loads((SOURCE / "production_plan.json").read_text())["sites"]
    maps = json.loads((SOURCE / "component_instances.json").read_text())
    for zone in ("w1", "s1", "e1", "n1"):
        scene = (ROOT / f"godot/scenes/underwater/offshore/{zone}.tscn").read_text()
        placed = re.findall(r'^\[node name="([^"]+)" .*instance=ExtResource\("p_([^"]+)"\)', scene, re.M)
        roads = [(name, key) for name, key in placed if key in sites]
        expected = [(r["name"], r["key"]) for r in maps[zone]["instances"]]
        if not roads or Counter(roads) != Counter(expected):
            raise ValueError(f"{zone} 道路实例与 v004 清单不一致，请核对当前版本")
        counts, ratios, gaps = Counter(), [], []
        for name, key in roads:
            for index, row in enumerate(sites[key], 1):
                _, z, width, length, y, drop, lateral, kind, _, _ = row
                site = SimpleNamespace(z=z, width=width, length=length, y=y,
                                       drop=drop, lateral=lateral, kind=kind)
                for lod in range(3):
                    try:
                        count, ratio, clear = measure(settlement.layout(site, lod))
                    except ValueError as exc:
                        raise ValueError(f"{zone}/{name} 断口 {index} LOD{lod} {exc}") from exc
                    if lod == 0:
                        counts[count] += 1
                    ratios.append(ratio)
                    gaps.append(clear)
        if sum(counts.values()) != len(maps[zone]["probes"]):
            raise ValueError(f"{zone} 断口数与测点不一致")
        print(f"{zone.upper()} {sum(counts.values())} 处，近景块数分布 {dict(counts)}，"
              f"三档占地 {min(ratios):.2%}–{max(ratios):.2%}，路心最小留白 {min(gaps):.2%}")


if __name__ == "__main__":
    main()
