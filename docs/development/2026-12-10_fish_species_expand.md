# 家园海底鱼种与规模扩充

交付日期：2026-12-10（同日第二轮，接在[三件套](2026-12-10_sunroom_ambience.md)之后）。范围：只动家园海底的鱼群 —— 鱼种、色彩、体型、规模与布置密度。

功能契约：[SEA-DIVE-R107–R113](../features/dive/spec.md#dive-sunroom-ambience-20261210)。实施承接：[SEA-DIVE 账本](../features/dive/ledger.md#dive-fish-species-expand-ledger-20261210)。

## 需求

用户要求（逐字）：

> 鱼群的种类需要多一些，主要是色彩和大小。还有范围大小。可以在海底多布置一些。

拆成四项：鱼种更多（**色彩**与**大小**两个维度）、**范围大小**更多样、在海底**多布置一些**，审美与开发由助手自主决定。

## 交付内容

### 鱼种 6 → 17

`godot/src/diving/fish_species.gd` 整体重写。三个维度是刻意拉开的：

| 维度 | 扩充前 | 扩充后 |
|---|---|---|
| 鱼种数 | 6 | **17** |
| 体长跨度 | 0.24–0.42 m（1.75 倍） | **0.13–1.16 m（8.9 倍）** |
| 体型档位 | 无（全部共用一份网格、只等比缩放） | **12 种**（修长 0.5–0.7 / 标准 1.0 / 高身 1.3 / 圆胖 1.1） |
| 色相 | 橙 / 蓝 / 绿 / 青 / 银 | 黄 / 橙 / 红 / 玫红 / 紫 / 蓝 / 青 / 绿 / 银白 / 深蓝黑 |

17 个鱼种一览：

| id | 名称 | 体长 | 游动 | glow | 体型（侧/背腹/长） |
|---|---|---|---|---|---|
| `lemon_tetra` | 柠檬灯鱼 | 0.13 | dart | 0.85 | 0.80 / 0.85 / 1.0 |
| `rose_sprite` | 玫红小鲷 | 0.15 | idle | 0.80 | 0.85 / 1.0 / 1.0 |
| `azure_goby` | 蓝纹虾虎 | 0.16 | idle | 0 | 1.05 / 0.90 / 1.0 |
| `sunset_butterfly` | 落日蝶鱼 | 0.20 | idle | 0.85 | 0.55 / **1.28** / 1.0 |
| `gold_anthias` | 金花鮨 | 0.22 | cruise | 0.85 | 0.90 / 0.95 / 1.0 |
| `mint_chromis` | 薄荷光鳃鱼 | 0.24 | idle | 0 | 标准 |
| `clown_reef` | 小丑鱼 | 0.26 | idle | 0.90 | 标准 |
| `violet_anthias` | 紫花鮨 | 0.30 | cruise | 0.55 | 标准 |
| `amber_damselfish` | 琥珀雀鲷 | 0.34 | cruise | 0.80 | 标准 |
| `ocean_angelfish` | 蓝纹神仙鱼 | 0.36 | cruise | 0 | 0.55 / **1.30** / 1.0 |
| `silver_fusilier` | 银梅鲷 | 0.38 | dart | 0 | 标准 |
| `emerald_wrasse` | 翠绿隆头鱼 | 0.40 | cruise | 0 | 1.0 / 0.95 / 1.0 |
| `blue_tang` | 蓝吊 | 0.42 | cruise | 0 | 标准 |
| `crimson_snapper` | 深红笛鲷 | 0.46 | cruise | 0.90 | **1.12 / 1.10** / 1.0 |
| `jade_trevally` | 翠玉鲹 | 0.68 | dart | 0 | 0.70 / 0.68 / 1.0 |
| `midnight_barracuda` | 午夜梭鱼 | 0.82 | dart | 0 | **0.52 / 0.50** / 1.0 |
| `silver_kingfish` | 银鲹王 | 1.16 | cruise | 0 | 0.62 / 0.62 / 1.0 |

### 为什么必须加「体型」维度

全部鱼共用**同一份网格**（体长归一 1 m），实测体侧 0.268 × 背腹 0.424 —— 已经是偏高的雀鲷体型。若只靠等比缩放，1.16 m 的大鱼会有 **0.49 m 高**，读成一张大圆盘而不是一条鱼。

所以加 `shape: Vector3`（体侧 / 背腹 / 体长的非等比缩放），**z 恒为 1.0** —— 体长轴不参与体型，间距判据与体长断言才有唯一口径。

三处必须跟着改，漏一处就错：

1. **实例变换必须局部缩放**。`_agent_transform()` 用 `look * Basis.from_scale(_shape * scale)`，不是 `look.scaled(...)` —— `Basis.scaled` 是全局缩放（缩放行 = 按父空间轴向），非等比时会把鱼身扭成斜的；只有右乘对角阵才是「沿鱼自己的体侧 / 背腹 / 体长轴」缩放。
2. **间距判据的半长与中心都要乘体型**。高身鱼（蝶鱼 shape.y 1.28）的背腹半长是标准鱼的 1.28 倍，按等比算会把它们判成「不穿插」而实际叠在一起。发射器 `_school_offset()` 与独立探针 `_probe_fish_overlap.gd` 两处都改了。
3. **体长断言改取 z 轴**。`test_sunroom_ambience.gd` 与 `test_sunroom_underwater_region.gd` 原先取 `get_scale().length() / sqrt(3)` 或 x 轴 —— 非等比下均方根不等于体长（梭鱼会被算成 0.71 倍），x 轴是「体型.x × 体长」（梭鱼只有 0.52 倍），都会误判。

### 游走与摆尾按体长缩放

| 改动 | 原因 |
|---|---|
| `DRIFT_REACH` 改为随体长缩放（`_drift_scale()`） | 固定米数下，0.13 m 的小鱼晃 ±43% 体长（群散成一团），1.16 m 的大鱼只晃 ±14%（像冻住）。按体长同比缩放后两者都是「晃自己约 15% 体长」。 |
| 摆尾频率按 `pow(0.34 / length, 0.6)` 下降（`swim_rate()`） | 1.16 m 的鱼按 2 Hz 摆尾显得很慌张；真实鱼类的摆尾频率大致随体长的 -0.6 次方下降。**只改 `swim_period`**，着色器与 FBX 用的仍是同一条解析曲线，不需要在 Blender 里为每个体长档多出一套动画。 |

### 路线 8 → 20 条、鱼 170 → 421 条

`godot/tools/build_fish_paths.gd` 与 `scenes/underwater/sunroom_region/fish_paths.tscn`。

**范围分四档**（不是每条都同一个规模）：

| 档位 | 条数 / 半径 | 用途 |
|---|---|---|
| 迷你群 | 5–7 条 / 0.48–0.7 m | 柠檬灯鱼、玫红小鲷这类 0.13–0.15 m 的小鱼，群小而紧，读成「一小撮」 |
| 小群 | 8–12 条 / 0.8–1.1 m | 街区窄巷里的原配 |
| 中群 | 14–20 条 / 1.3–1.7 m | 开阔水域的主力 |
| 大群 | 28–40 条 / 2.2–2.6 m | 银梅鲷 / 银鲹王这种结大群的鱼，在开阔水层拉成一条长鱼流 |

大鱼的 `school_radius` 必须跟着体长放大：0.82 m 的梭鱼若沿用 0.9 m 半径，间距约束放不下 9 条，采样会报 `school_overlaps > 0`。

| 路线 | 鱼种 | 条数 | 群规模 | 半径 | 长度 | 来源 |
|---|---|---|---|---|---|---|
| EntryRing | amber_damselfish | 22 | 11 | 1.1 | 88.5 | 原 |
| ShallowDrift | silver_fusilier | 30 | 10 | 1.4 | 251.3 | 原 |
| MidwaterSway | blue_tang | 28 | 10 | 1.5 | 264.8 | 原 |
| DeepColumn | midnight_barracuda | 12 | 4 | 2.0 | 257.1 | 原（求解器） |
| MainStreet | ocean_angelfish | 22 | 11 | 0.9 | 116.7 | 原（求解器） |
| LowerStreet | clown_reef | 14 | 7 | 0.9 | 80.6 | 原 |
| CrossStreet | mint_chromis | 16 | 8 | 0.8 | 40.7 | 原（求解器） |
| NorthLoop | violet_anthias | 18 | 9 | 0.9 | 136.5 | 原（求解器） |
| SunsetShoal | sunset_butterfly | 36 | 18 | 1.25 | 223.8 | 新·手摆 |
| RoseCloud | rose_sprite | 30 | 5 | 0.5 | 196.5 | 新·手摆 |
| CrimsonPass | crimson_snapper | 14 | 7 | 1.5 | 116.2 | 新·手摆 |
| KingfishTide | silver_kingfish | 12 | 6 | 2.6 | 259.6 | 新·手摆 |
| JadeRing | jade_trevally | 32 | 8 | 1.9 | 362.5 | 新·求解器 |
| EmeraldCanopy | emerald_wrasse | 24 | 12 | 1.4 | 385.2 | 新·求解器 |
| KingfishBroad | silver_kingfish | 5 | 5 | 2.2 | 78.4 | 新·求解器 |
| TetraLane | azure_goby | 28 | 7 | 0.6 | 56.4 | 新·求解器 |
| AngelfishCourt | ocean_angelfish | 9 | 9 | 0.9 | 51.0 | 新·求解器（重解过） |
| GobyShallows | azure_goby | 15 | 5 | 0.5 | 30.8 | 新·求解器（重解过） |
| GoldReef | gold_anthias | 24 | 12 | 1.0 | 118.3 | 新·手摆 |
| LemonDart | lemon_tetra | 30 | 6 | 0.48 | 147.8 | 新·手摆 |

构建器新增两个可选字段 `school_spacing` / `size_jitter`：旧的 8 条没写就走发射器默认值（1.3 / 0.15），新路线显式控制「大鱼群更松散」和「迷你鱼体型更整齐」。

## 实拍抓到的两个真问题

两条都是**结构断言全绿时**才暴露的，与上一轮的四条同源 —— 鱼是「看得见才算过」的资产。

### 1. 暖色鱼被水色洗掉

68 checks 全绿时看实拍：深红笛鲷读成**暗红褐**、琥珀雀鲷读成**暗橙褐**、落日蝶鱼读成**芥末黄**；冷色（银鲹王、玫红小鲷）读得清楚。

根因：水下太阳光偏青、红通道本来就少，暖色只靠 `ALBEDO × 引擎光照` 拿不到足够的红。

修法：`fish_swim.gdshader` 加 `color_preserve` 逐鱼种固有色保持（`EMISSION += base * color_preserve`），鱼种表加 `glow` 字段 —— 暖色给 0.55–0.90、冷色给 0。冷色本来就读得清，再加会变成不受环境影响的发光体、失去体积感。这是卡通口径（与「身体色往高饱和推、腹部留白」同向），不是物理写实。

**第一版 0.30–0.45 不够**，实测主色饱和度只保住三到六成；上调到 0.55–0.90 后保住 58%–80%。`glow` 超过 1 鱼就成了发光体，逆光面也亮 —— 别再往上抬。

### 2. 我违反了自己写的规则：暖色鱼放进了深水层

色彩探针抓到：柠檬灯鱼放 y=-17 时**色相漂移 120.4°**（黄读成青）、金花鮨放 y=-8 时**饱和度只剩 5%**（读成灰）。

根因：我把 `lemon_tetra` 分配给了 TetraLane（y=-17）、把 `gold_anthias` 分配给了 MainStreet（y=-8），违反了鱼种表里自己写的「暖色鱼放 y > 50」。

修法：MainStreet 改 `ocean_angelfish`、TetraLane 改 `azure_goby`，另加两条浅层路线 GoldReef / LemonDart 安置这两个暖色鱼种。

## 色彩探针：口径改了一版才对

新建 `godot/tools/_probe_fish_color.gd`（注册进 runner 的 `visual-sunroom-fish-color`）。同一机位开 / 关鱼群拍两张，像素差里的鱼身像素就是「这条鱼在屏上长什么样」。

**第一版量错了东西**：量整条鱼的平均色，于是金花鮨（黄身紫鳍，实拍里读得非常清楚）被判成 32% 保持率而红。根因是鱼身是「背色 + 白腹 + 鳍色 + 条纹 + 黑眼」的拼合，**白腹占掉将近一半面积**，平均下来饱和度天然被稀释一半。

这与「成群度不能只量平均最近邻」是同一个坑：**平均值抹掉了分布**。

改成只量**主色像素**（色相离固有色 ≤ 45°、且饱和度不低于固有色的 0.35 倍 —— 排除白腹 / 灰鳍 / 黑眼），另加一条「主色占鱼身 ≥ 20%」的判据防「只剩一小块颜色也算过」。统计前还要做一次 4 邻域腐蚀去掉抗锯齿边缘（0.13–0.20 m 的小鱼在 4 m 处只有 35–48 px，边缘像素能占三分之一以上）。

改对之后：

```
EntryRing        amber_damselfish   固有色 h= 31 s=0.90 | 主色 h= 33 s=0.68 保持 76% 漂移  1.9° | 主色占 74%
LowerStreet      clown_reef         固有色 h= 23 s=0.92 | 主色 h= 30 s=0.74 保持 80% 漂移  6.9° | 主色占 75%
NorthLoop        violet_anthias     固有色 h=291 s=0.60 | 主色 h=294 s=0.46 保持 76% 漂移  3.4° | 主色占 67%
SunsetShoal      sunset_butterfly   固有色 h= 42 s=0.92 | 主色 h= 39 s=0.64 保持 69% 漂移  2.7° | 主色占 71%
RoseCloud        rose_sprite        固有色 h=339 s=0.80 | 主色 h=338 s=0.62 保持 78% 漂移  1.2° | 主色占 52%
CrimsonPass      crimson_snapper    固有色 h=357 s=0.89 | 主色 h= 23 s=0.67 保持 76% 漂移 25.6° | 主色占 36%
GoldReef         gold_anthias       固有色 h= 46 s=0.84 | 主色 h= 50 s=0.49 保持 58% 漂移  4.1° | 主色占 50%
LemonDart        lemon_tetra        固有色 h= 55 s=0.90 | 主色 h= 53 s=0.52 保持 58% 漂移  1.9° | 主色占 46%
```

## 又一次验证：路线必须在真实碰撞体上验

AngelfishCourt / GobyShallows 第一版是照着旧路线（MainStreet / LowerStreet）的形状**手摆**的，没跑求解器。`_probe_fish_sweep.gd` 立刻扫出 **48 / 81 处被挡**。

修法：加进 `_probe_fish_solve_routes.gd` 的 `SPECS` 用栅格 A* 重解 → 51.0 m / 30.8 m，被挡 0 处。竖向 ±14 m 无净空，只能水平绕。

另外两个布置错误也是探针抓的：TetraLane 第一版航点 `(10,-46)→(10,30)` 与 MainStreet 几乎重合、KingfishBroad 的 z=44 与 NorthLoop 同层重叠 —— 两条鱼群会叠在一起游。改用净空图打出的开阔地（y=-4 南侧 z 30..46、y=-17 南侧 z 34..46）。

一次性探针 `godot/tools/_probe_fish_space.gd`（打印各水层 ASCII 净空图）用完已删。

## 验证

| 验证 | 结果 |
|---|---|
| `sunroom-ambience` | **231 checks, 0 failures**（原 133） |
| `visual-sunroom-fish-schools` | **74 checks, 0 failures**（原 36）；20 条路线近景与群像各出图 20/20、像素差证明 20/20 真被渲染（346–11630 像素） |
| `visual-sunroom-fish-color` | **17 checks, 0 failures** |
| `_probe_fish_sweep.gd` | 20 条路线全部全程通畅 |
| `_probe_fish_overlap.gd` | 同群交叠 **0 对**；跨群最多 1 对；采样未满足约束 0 条 |
| `_probe_fish_schools_density.gd` | 最差群内最近邻 2.7 体长（判据 < 3）、穿模 **0 / 421** |
| `sunroom-underwater` | 80 checks 1 failure = HEAD `be00d554` 基线红（已用 git worktree 对照证实，与本轮无关） |

证据：`/Users/zyq/work/sea-work/verification/20261210-231809-fish-expand-final-6c0253`。

人工看实拍确认新鱼种在屏上读得出来：午夜梭鱼修长深蓝黑、翠绿隆头鱼绿身黄鳍、柠檬灯鱼黄得发亮、银鲹王 13 m 外仍清晰。

### 门禁

`python3 scripts/check_feature_contracts.py` 报 **32 issues**，与上一轮同数。按 AGENTS 第 9 条**没有做批量刷新来掩盖**。

| 类别 | 条数 | 归因 |
|---|---|---|
| `source hash drift: SEA-SCENE-SUNROOM-UNDERWATER-REGION` | 1 | 上一轮已归因：账本登记 `2cd77b6a…`、HEAD 登记 `f499e533…`、工作树实际是第三个数，三处都不一致。本轮未改场景文件，仍是同一条。 |
| `source hash drift: UI-NOTEBOOK-001` | 1 | 早于本功能，与鱼群无关。 |
| `runtime hash drift` | 29 | 抽查 `test_sunroom_underwater_region.gd` / `run_verification.py` / `sunroom_region.tscn` 三个文件，LF 归一后与 `git show HEAD:` 仍不同 —— 是**真内容漂移**（本轮确实改了、未提交），不是 CRLF 幻影。`refresh_runtime_inventory.py` 按 AGENTS 第 9 条刻意 SKIP。 |
| `derived feature index stale` | 1 | `--sync` 只在 `not issues` 时才写 `docs/generated/feature_index.json`，要先提交工作树才能同步。 |

**本轮新增的 6 个探针文件（`_probe_fish_color.gd` 等）不在 `runtime_resource_inventory.json` 里** —— 清单不是自动扫描的，而是每轮交付时逐条登记的。已把 6 个工具路径写进账本 `code_paths`、把两个实拍验证名写进 `verification`；运行清单按第 9 条标 pending，不批量更新哈希。

## 遗留

- **跨群鱼偶发擦身而过**：ShallowDrift 在 t=4 有 1 对跨群交叠（发卡弯两条腿贴近时迎面穿过），当前只约束了同群间距。
- **没有性能实测数据**：421 条鱼三档各 1 个 draw call，帧率未测。
- 鱼群仍不参与捕鱼 / 图鉴 / 存档，纯观赏（承 R05）；只覆盖家园海底，未接旧九图。
- `RoseCloud` / `LemonDart` 的鱼身像素样本小（115 / 65 像素）—— 0.13–0.15 m 的小鱼在 4 m 处只有几十像素，量化结果置信度低。
