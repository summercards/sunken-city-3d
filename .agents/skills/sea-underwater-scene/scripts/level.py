"""Create a district work card from this checkout, or audit measured damage by instance."""
import argparse
import csv
from decimal import Decimal, InvalidOperation
from fractions import Fraction
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[4]
FEATURE = ROOT / "docs/features/dive"
FIELDS = ["建筑实例", "原结构m2", "结构破损m2", "原玻璃m2", "玻璃破损m2", "主切面与落点", "无玻璃依据", "证据文件"]
# Seed the register from known building prefabs, not every "structure" (also cars, signs).
CITY_BUILDINGS = set("""
flats office shop condo block w1_gallery w1_bays w1_slip
s1_library s1_station s1_books s1_corner s1_stop s1_link s1_clock
e1_lab e1_parking e1_link n1_hangar n1_terminal n1_bridge
""".split())


def rows(name, zone):
    for line in (FEATURE / name).read_text(encoding="utf-8").splitlines():
        if line.startswith("|"):
            cells = [v.strip() for v in line.strip("|").split("|")]
            if cells[0].split(" ")[0] == zone:
                yield cells


def candidates(scene):
    pattern = r'^\[node name="([^"]+)" [^\n]*?parent="([^"]+)" [^\n]*?instance=ExtResource\("p_([^"]+)"\)'
    return [f"{parent}/{node}" for node, parent, key in re.findall(pattern, scene, re.M)
            if parent == "Neighbourhood" or key in CITY_BUILDINGS]


def prepare(zone, dest):
    chart = next(rows("ocean_regions.md", zone), None)
    if not chart or len(chart) < 6:
        raise ValueError(f"分区表未找到 {zone}，核对海图编号")
    home = zone == "H"
    name = "sunroom_region" if home else "offshore/" + zone.lower()
    scene = Path("godot/scenes/underwater") / (name + ".tscn")
    source = "home_seabed" if home else "offshore_" + zone.lower()
    text = (ROOT / scene).read_text(encoding="utf-8")
    if not home and f'map_id = "dive_{source}"' not in text:
        raise ValueError(f"{scene} 的 map_id 与海图区号不符")
    ref = next(rows("whitebox_routes.md", zone), None)
    if not home and (not ref or len(ref) < 7):
        raise ValueError("找不到海面站位与本地入口，请对照现行入口表")
    location = "家园半径 300 m 内，保留世界 X/Z" if home else (
        f"参考船位 X/Z ({ref[3]})，本地入水 ({ref[5]})。实际入口以 DiveGrid.resolve 为准")
    fish = list(rows("fish_behaviors.md", zone))
    animals = "\n".join("- " + " · ".join(r[1:]) for r in fish) or "查本图现有行为与登记，补齐观察、潜捕和手取范围。"
    ids = candidates(text)
    if len(set(ids)) != len(ids):
        raise ValueError("重复实例路径，先检查场景")
    template = (Path(__file__).resolve().parents[1] / "assets/level.md").read_text(encoding="utf-8")
    card = template.format(title=chart[0], bearing=chart[1], radius=chart[2], depth=chart[3],
                           species=chart[4], landmark=chart[5], location=location,
                           source=source, scene=scene.as_posix(), animals=animals, count=len(ids))
    dest.mkdir(parents=True, exist_ok=False)
    (dest / "level.md").write_text(card, encoding="utf-8")
    (dest / "buildings.txt").write_text("".join(key + "\n" for key in ids), encoding="utf-8")
    with (dest / "damage.csv").open("w", encoding="utf-8-sig", newline="") as out:
        table = csv.writer(out)
        table.writerow(FIELDS)
        for key in ids:
            table.writerow([key] + [""] * (len(FIELDS) - 1))
    print(f"{chart[0]} → {dest}，预列 {len(ids)} 个建筑候选。请核对漏项与分栋，空表不代表通过。")


def area(value):
    try:
        number = Decimal(value)
    except InvalidOperation:
        raise ValueError("需填写有效面积") from None
    if not number.is_finite() or number < 0:
        raise ValueError("面积应为有限非负数")
    return Fraction(number)


def ratio(kind, base, damage, low, high):
    if base <= 0 or damage > base:
        raise ValueError(f"{kind}基准须为正，破损面积不能超过原面积")
    pct = damage * 100 / base
    if not low <= pct <= high:
        limit = f"低于 {low}%" if pct < low else f"高于 {high}%"
        raise ValueError(f"{kind}破坏率{limit}（未舍入，破损 {damage} / 原面积 {base}）")
    return pct


def audit(folder):
    register = (folder / "buildings.txt").read_text(encoding="utf-8-sig").splitlines()
    expected = [s.strip() for s in register if s.strip()]
    if not expected or len(set(expected)) != len(expected):
        raise ValueError("逐栋清单为空或有重复路径")
    seen, rates, errors = set(), [], []
    with (folder / "damage.csv").open(encoding="utf-8-sig", newline="") as src:
        table = csv.reader(src, strict=True)
        if next(table, None) != FIELDS:
            raise ValueError("damage.csv 表头不符")
        for i, row in enumerate(table, 2):
            if len(row) != len(FIELDS):
                errors.append(f"第 {i} 行列数不符")
                continue
            key, st, loss, panes, broken, cut, reason, proof = [s.strip() for s in row]
            if not key or key in seen:
                errors.append(f"第 {i} 行路径为空或重复 {key}")
                continue
            seen.add(key)
            try:
                ratio("结构", area(st), area(loss), 15, 30)
                glass, missing = area(panes), area(broken)
                if glass:
                    rates.append(ratio("玻璃", glass, missing, 30, 80))
                    if reason:
                        raise ValueError("有玻璃时请清空无玻璃依据")
                elif missing or not reason:
                    raise ValueError("原本无玻璃须填写 0、0 和母版依据")
                if not cut:
                    raise ValueError("缺主切面与落点说明")
                file = folder / proof
                if not proof or not file.is_file() or not file.stat().st_size:
                    raise ValueError("证据文件为空或不存在")
            except ValueError as exc:
                errors.append(f"{key} {exc}")
    for key in sorted(set(expected) - seen):
        errors.append(f"漏填 {key}")
    for key in sorted(seen - set(expected)):
        errors.append(f"清单外实例 {key}")
    if errors:
        print("\n".join(errors[:10]), file=sys.stderr)
        raise ValueError(f"{len(errors)} 项问题，清单 {len(expected)} 栋")
    if len(rates) > 1 and len(set(rates)) == 1:
        print("提醒：仅见一种玻璃破损率，复查同街重复及各立面分布。")
    print(f"清单与面积检查通过，共 {len(expected)} 栋。仍须核对母版、证据内容、结构美感、碰撞及实机。")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    tasks = parser.add_subparsers(dest="action", required=True)
    init = tasks.add_parser("init", help="读取区号，写入一个新目录")
    init.add_argument("zone", type=str.upper)
    init.add_argument("folder", type=Path)
    tasks.add_parser("check", help="核对清单、测量值和证据文件").add_argument("folder", type=Path)
    args = parser.parse_args()
    try:
        if args.action == "init":
            prepare(args.zone, args.folder)
        else:
            audit(args.folder)
    except (ValueError, csv.Error, OSError) as exc:
        parser.exit(1, f"未通过：{exc}\n")


if __name__ == "__main__":
    main()
