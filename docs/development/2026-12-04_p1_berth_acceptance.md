# 靠泊降级登记与手摆为准（2026-12-04）

[主文档](../../GDD_V1.0.md#feature-control) · [P1 分诊](2026-12-04_p1_verification_triage.md) · [摆放台账](../features/world/placed_positions.md)

## 用户决定

2026-12-04：**主场景里所有建筑位置都是有意手动调整的，以手动调整为准。**
因此不把任何建筑抬回水线来迁就旧断言，也不把"能不能靠泊"当成改摆位的理由。

## 由此产生的真实后果

用 `godot/tools/probe_facility_berths.gd` 实测（`Boat.WATER_LEVEL = 1.12`）：

| 结构 | 缩放 | 泊位高出水面 | 停船位高出水面 | 停船位在触发盒内 |
|---|---|---|---|---|
| `tunnel_floor_01`（对照） | 1.200 | **+0.360** | 0.000 | 是 |
| `tunnel_floor_03` | 1.191 | **−5.079** | −5.437 | 是 |
| `water_building_005` | 1.204 | **+0.451** | +0.264 | 是 |
| `rooftop_arcade` | 2.630 | **−10.420** | −11.209 | **否** |
| `neon_garden_quarter` | 1.000 | **−8.482** | −8.482 | 是 |

船永远浮在 `y = 1.12`（`Boat.place_at()` 强制）。泊位在水面下 5–10 m 的结构无法与船交接；
`water_building_005` 的泊位高出水面 0.451 m、停船位高出 0.264 m，按水面停放的船会与放大后的
码头结构相交，`check_park_clearance` 拒绝交接；`rooftop_arcade` 的停船位离落点 12.62 m，
已落在停船触发盒之外。

这与 SEA-WORLD-R22 已记录的先例一致：街区实测沉入水下时，"街口泊位与上岸不可用"是已接受现状，
不把街区抬回参考位。

## 做法：登记表 + 双向断言

新增 `godot/tests/fixtures/berth_acceptance.json`（数据）与 `berth_acceptance.gd`（读取）。
每个条目记录：站点路径、泊位高出水面、停船位高出水面、停船位是否在触发盒内、原因、用户决定、
日期与交付记录链接。

测试改成两向断言：

- **未登记的泊位**：仍按规范要求可用（泊位高出水面 0.30 m、能交接），与以前一致。
- **已登记的泊位**：
  1. 断言实测高度与登记值相差 ≤ 0.10 m；
  2. 断言交接**确实仍然不可用**。

第 2 条是关键：如果哪天有人把建筑挪回水面或修好泊位几何，这两条会立刻失败并提示把该条移出登记表，
不允许一条记录悄悄过期。所以这不是"把失败改成通过"，而是把**已知且已接受的降级**锁成可复核的事实。

## 各套件改动与现状

| 套件 | 改动 | 现状 |
|---|---|---|
| `town-tunnel-03` | 删除「03 位于 01 以东」「1:1 缩放」「原点贴合水线」「与渲染水线一致」「东西轴分离」五条与手摆冲突的断言；改为「两栋包围盒不重叠」与「缩放均匀」。泊位高度改按登记核对；靠泊不可用时跳过船体净空。**修正一处测试自身缺陷**：`dock.position += Vector3.RIGHT` 的世界位移应按父级 basis 换算，原来在带旋转/缩放的父级下必然失败 | **35 checks / 0 failures**（原 39/8） |
| `water-building-005-access` | 泊位/停船位高度按登记核对；靠泊不可用时不要求 E 上岸、不评船体净空；改为把角色放到首层室内合法站立面，继续验证室内行走面与楼层遮挡 | **25 checks / 0 failures**（原 35/4） |
| `formal-facility-berths` | 已登记泊位改核对「高度一致且仍不可用」 | **97 checks / 0 failures**（原 97/2） |

`water-building-005-access` 从 35 降到 25 项，少的是**下水与外梯物理行走**那一段：
靠泊不可用时没有合法的下水起点，这一段无法执行。没有用伪造通过代替，日志会打印
`[005] docking accepted-unavailable ... 跳过下水与外梯物理行走`。室内行走面、楼层遮挡、
WalkArea 双向连通与楼梯物理支撑仍在断言范围内。

## 待修（不属于本轮）

`water_building_005` 的泊位几何：落点局部 `y=2.0`、停船位局部 `y=1.845`，1.204 倍后相差 0.187 m，
而规范要 0.30 m。要同时满足「泊位高出水面 0.30」与「停船位贴水面」，必须改 dock 组件的局部相对高度
（约 0.249 局部），只抬整栋满足不了。改资产会重导 GLB 并影响正式场景，需单独一轮处理。

## 复现

```bash
python3 scripts/run_verification.py town-tunnel-03
python3 scripts/run_verification.py water-building-005-access
python3 scripts/run_verification.py formal-facility-berths
# 量取当前实测值
Godot --headless --path <隔离工程> --script res://tools/probe_facility_berths.gd
```

证据：`sea-work/verification/20261204-*/p1c-tunnel03`、`p1h-wb005`、`p1c-berths`。
