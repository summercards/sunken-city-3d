# 近海四区 · 草带和珊瑚分片复查

[制作流程](../standards/海底场景制作流程.md) · [留白规范](../standards/植被视效制作规范.md#reef-spacing) · [潜水](../features/dive/ledger.md#reef-spacing) · [资产](../features/asset/ledger.md#reef-spacing)

原来的 Reef、OuterReef 中已有混栽，HomeReef 又在同一处补种。四区只筛减旧装配中的 kelp、meadow、garden 装饰，保留同类团簇。`submerged_city_gardens.gd` 为矮草带和珊瑚分别选址。阳光房资产、鱼路、水体特效和主场景未改。旧 v002 生成器未重烘，重装配时须在副本中保留这版疏开的实例，并复查实际成活点。

| 海区 | 旧装饰调整前 → 后 | 草与礁群估算最小净距 | 水下观察点 |
|---|---:|---:|---|
| W1 石刻滩 | 718 → 404 | 1.385 m | 石页两侧花坛分别留草和珊瑚 |
| S1 钟楼街 | 742 → 441 | 1.261 m | 钟楼前保留可见台面 |
| E1 双音礁 | 729 → 389 | 1.340 m | 巨藻后移，露出礁管和车道 |
| N1 浮箱湾 | 706 → 394 | 1.489 m | 码头分段种植，留出岸线 |

表中装饰数量只统计静态装配。`check_city_gardens.gd` 额外合查 E1 礁体、实际生长的草叶根点与批量实例。按当前预制件单位比例的三档外接半径、草叶宽度和最大摆幅做水平估算，排除高度错开超过 0.3 米的组合。四区沿用本次选定的 1 米检查下限，另做动态目检。墙苔不计入此项。初查 E1 报出 8 对过近，移开两片巨藻后四区均为零。

## 复验

- `20261229-204334-garden-prev-4180db` 保存调整前实拍。`20261229-210216-garden-motion-0c5303` 导入及 submerged-city、visual-submerged-city、offshore-grid、dive-maps、sunroom-underwater、sunroom-ambience 均退出 0。四区逻辑 52,047 项，实窗 59,519 项，失败 0。S1 横移时雨棚遮挡镜头，调整检查机位后 `20261229-210856-garden-retake-9d348d` 重跑 S1 逻辑和实窗通过。
- `20261229-210715-coast-main-roundtrip-89eede` 主场景四区下潜、短游、返船 4/4。未覆盖采集结算。dive-maps 和返船检查退出时分别报告 1 和 20 个 ObjectDB 实例未释放，返船另有导航精度警告。
- 工作区 `sea-work/garden-spacing-20261229/` 下的 `gardens.mp4` 为上下同机位对比，按 W1、S1、E1、N1 每区 6 秒。`sweep.mp4` 同时显示四区侧游。两段均为脚本控制相机的无声实拍，24 fps，各 576 帧，已完整解码并抽帧检查。各区前后顶视与斜视见 `old` 和 `motion` 的区名子目录。
