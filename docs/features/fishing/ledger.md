# SEA-FISHING · 钓鱼 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-fishing) · [功能文档](spec.md)

## 登记头

以下为本功能状态的唯一编辑源；主文档状态摘要与机器索引由工具读取本页汇总。`partial` 不代表失败，`planned` 不代表已有实现。

```json
{
  "feature_id": "SEA-FISHING",
  "status": "partial",
  "owner": "FishingService / FishCatalog / FishingRig / FishingAction",
  "code_paths": [
    "godot/src/fishing",
    "godot/src/player/animation/fishing_action.gd",
    "godot/shaders/fish_catch.gdshader",
    "godot/shaders/fish_silhouette.gdshader",
    "godot/src/pickups/fish_school_visual.gd",
    "godot/assets/data/fish.json",
    "godot/assets/models/items/fishing_rod/v002",
    "godot/src/ui/fish_symbol.gd",
    "godot/src/ui/icon_tile.gd",
    "godot/src/ui/notebook.gd",
    "godot/src/ui/notebook_data.gd",
    "godot/src/ui/ac_icon.gd",
    "godot/src/economy/economy.gd",
    "godot/src/save/save_schema.gd",
    "godot/src/bootstrap/main.gd"
  ],
  "verification": [
    "fishing",
    "parity",
    "visual-fishing-poses",
    "visual-fishing-scene",
    "visual-fish-codex",
    "visual-fish-schools"
  ]
}
```

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-FISHING-R01 | v002 加长加粗（竿尖沿握点 1.86 → 2.44 m，含握把下端整竿 2.60 m、竿身半径约 ×1.75，握点位置不动以保手臂 IK），按 PaletteUV 共享色板管线导入 `fishing_rod.glb`，挂右手；rig 不吃非共享材质 | `godot/assets/models/items/fishing_rod/v002`；已登记 `assets/registry/ledgers/items.json` 与 `current_source_index.json`；`fishing` 162/0 断言竿尖沿握点 > 2.2 m、左手握点仍 0.28 m |
| SEA-FISHING-R02 | 九段姿势（收竿待机 / 蓄力 / 满弓 / 甩出 / 压竿 / 持竿等口 / 咬钩 / 提竿出水 / 举鱼）× 三朝向零穿模；抛竿由三段改五段（新增满弓「憋住」与压竿「甩过头」），`CAST_RELEASE` 0.46→0.52；竿不擦头靠 `_clear_head` 自动净空求解器 | `visual-fishing-poses` 68/0，`arm_shirt=0 arm_head=0 deepest=0.000`；`visual-fishing-scene` 11/0 逐帧目检抛竿四帧 |
| SEA-FISHING-R03 | 阶段流转由 `FishingService` 独占（`idle/casting/waiting/biting/landing/hold/done`，r5 起 `waiting` 与 `landing` 内部再按鱼情细分）；动作层经 `state_query: Callable` 只读，不 import 玩法模块 | `fishing` 319/0；`check_architecture.py` 25 services / 0 issues |
| SEA-FISHING-R04 | 窗口基准 2.4s（实际按这一竿的力气缩短，硬下限 1.2s）；跑鱼与提前收竿均不给物、不扣体力。r5 起等待时长改由 R22 的五段鱼情 + 30 秒硬上限决定，旧的「2.7–8.25s 随机」已作废 | `fishing` 319/0 覆盖 early / escaped / 正常提竿三条路径，并断言 `BITE_WINDOW >= 2.0`、窗口硬下限 1.2s |
| SEA-FISHING-R05 | 结算走 `receive_all` 原子入账；体力只在成功那条路上扣；背包满与体力见底都不入账 | `fishing` 162/0 覆盖 full / tired / 抛竿前预检 |
| SEA-FISHING-R06 | 鱼种表 `fish.json` 是唯一来源；`daily_shipping.accepts_id` 与存档校验都由 `FishCatalog.shippable_ids()` 派生；`assets/registry/content_index.json` 登记 `items` 与 `fish` 两张表 | `fishing` 162/0 逐条核对鱼种在物品表里有定义、全部可出货 |
| SEA-FISHING-R07 | 三个入口（Alt 环 / E 键 / 点击）都进真钓鱼；钓鱼期间 E 归 `_fishing_press()`，方向键与再抛被挡 | `fishing` 162/0；`test_quick_tools.gd` 的旧链路断言已失效待重写（见遗留） |
| SEA-FISHING-R08 | 落水点按「身前 3.4 m / 左侧 1.6 m」算，四方向探测开阔水面，全落陆地才拒绝 | `fishing` 162/0 断言落水点在开阔水面 |
| SEA-FISHING-R09 | `deplete_school` 只移除鱼群、不入账、不发 `fish_collected`；失败一竿鱼群留在水里 | `fishing` 162/0 覆盖成功钓走与跑鱼保留两条 |
| SEA-FISHING-R10 | 船开动 / 人不在船上 / 潜水 / 输入被占用四条强制收竿；取消、读档、睡觉也收竿，幂等 | `fishing` 162/0 覆盖船开动与重复收竿幂等 |
| SEA-FISHING-R11 | 举鱼停留 6 秒或按 E 提前收；头顶只弹一条收获浮层；文案带鱼种、稀有度与克数 | `fishing` 162/0 断言 `rewards.size() <= 1` 与钓鱼文案；`visual-fishing-scene` 量渔获真实世界包围盒（0.30–1.0 m）、鱼嘴在竿梢下方、离人物 < 2.5 m |
| SEA-FISHING-R12 | 可选模块 `economy.fishing`（version 2 + rng + records），不进 `required`，根存档仍 v4；进行中的一竿不跨存档；旧档（version 1）按空图鉴起步 | `fishing` 162/0 覆盖 to_dict / from_dict / 缺字段容忍 / 脏记录容忍；`parity` 422/0 |
| SEA-FISHING-R13 | 海岛笔记加「鱼类」分类，按栖息地分三段列出全部 80 种；已钓到的给条数 / 最大体长 / 最大克数 / 介绍与彩色图标，未钓到的显示「？？？」、只给出没季节与时段、图标走单色剪影；5 个分类按钮宽度现算（各 192 px）不挤出面板 | `visual-fish-codex` 91/0：80 条全列出、14 页、每格图标非空、剪影标志逐格核对、79 种未钓到不剧透体长、详情页字段齐全 |
| SEA-FISHING-R14 | 钓线（`LINE_THICKNESS` 0.010→0.026）、水花、鱼影一律 `TRANSPARENCY_DISABLED` 不透明普通材质 + `SHADING_MODE_UNSHADED`；根因是水面 shader 读屏幕/深度纹理做折射与吸收，而透明物体不写深度，会被整片抹掉 | `fishing` 162/0 断言钓线材质不透明；`visual-fishing-scene` 目检白线、水花、鱼影在真水里可见 |
| SEA-FISHING-R15 | 落水 / 咬钩 / 出水三处各发一次水花（8 水滴抛物线 + 2 扩散环）并配 `water.emit_ripple`；等待期水下有摆尾游近的鱼影（直线游来 → 绕漂越转越近 → 咬钩顶在漂下）；屏幕文字提示全部删除，`interact_prompt` 加 `badge_only` 模式只留一个 E 徽标 | `fishing` 162/0 断言 splash / shadow 已装配、收竿后两者都收掉、一竿实跑中 `saw_shadow` 与 `saw_splash`；`visual-fishing-scene` 目检 05-splash / 07-waiting-shadow / 09-emerge 三帧 |
| SEA-FISHING-R16 | 80 种全部可出货：37 种照动森海鱼 / 河口鱼 / 栈桥鱼原样收（保留 `acnh_no` 与 `acnh_price`），43 种按真实海鱼补足；售价 2–60 瓶盖（动森行按 `acnh_price` 150–15000 对数压缩，其余按稀有度分档，6 条既有 legacy 鱼沿用项目原价不动既有经济） | `fishing` 162/0 断言 80 种都在物品表有定义、全部可出货、两表售价逐条一致 |
| SEA-FISHING-R17 | 三个条件同时生效：`habitat_at` 沿「背离船」方向单侧探测（栈桥边 < 4 m / 近岸水道 4–14 m / 开阔海面 ≥ 14 m，步长 1 m、最远 24 m），月份与时段由 `WorldClock.query()` 给；跨零点按「起 > 止」判 | `fishing` 162/0 覆盖三档边界（3 m / 4 m / 7 m / 13 m / 15 m / 探不到 / 四望无岸 / 方向为零 / Callable 无效）与「三个栖息地 × 12 月 × 24 时都有鱼可钓」 |
| SEA-FISHING-R18 | 体长按范围 roll（两次均匀取平均 = 三角分布，峰值在中段），克数 `W = weight_a × L^weight_b`；鱼种与体长在**进入等待期**就锁定（影子在等待期一开始就要出现），鱼影与渔获模型都按这一竿的体长对数缩放 | `fishing` 162/0 断言等待期已锁定鱼种与体长、到咬钩期不变；`visual-fishing-scene` 目检影子大小与渔获对得上 |
| SEA-FISHING-R19 | 图鉴记录只在 `_settle()` 成功那条路上写；条数 +1，体长与克数各取历史最大（体长更短但更肥也算破纪录）；`from_dict` 跳过脏记录而不是拒绝整档 | `fishing` 162/0 断言 early / escaped / full / tired 四条失败路径 `recorded_count() == 0`，成功那条 `record` 端口只收到一次；图鉴往返与脏记录容忍 |
| SEA-FISHING-R20 | `fish_symbol.gd` 提供独立于控件的 `draw(canvas, ...)` / `draw_silhouette(canvas, ...)`（9 种体型 × 物品表色），`icon_tile.gd`（TextureRect 子类）作图标宿主；背包格子（`ac_icon.gd`）与图鉴格子 / 详情页（`notebook.gd`）共用同一份 | `visual-fish-codex` 91/0 逐格读图标宿主状态（贴图与自绘二选一，80 格全非空）；`visual-fishing-scene` 近景目检渔获模型 |
| SEA-FISHING-R21 | `fish_school_visual.gd` 整体重写：黑影改用海底鱼模型 `FishMeshes.mesh(0)`（`sea_fish.fbx` 近景 LOD，647 面）配 `fish_silhouette.gdshader` 单色剪影，旧的 `Body` / `Tail` 两节点与六色 `COLORS` 全部删除；间距按体长反推（`_layout()`：最小间距 = 体长 + 两条鱼各自的巡游半径 + 0.30 m 余量，群半径 = 间距 × 1.45），取代写死的 1.35 / 1.15 m；沉深 `SUBMERGE_MIN/MAX` 3–5 m 且按条分档（第 i 条落在自己那一档，档内再抖），`pick()` 改成逐条鱼投影取最近 | `fishing` 266/0（新增网格身份、剪影材质不透明、逐条相位、沉深 3–5 m 与跨度 > 1 m、吻端 −Z 朝游动方向、间距 ≥ 体长 + 余量）；`visual-fish-schools` 139 checks：正式机位（38° 俯视 / 29 m）逐钓点量「变暗像素」并**扣掉对照组噪声底**，实测 **17 / 18 个钓点达标**（signal 144–862 像素；唯一为 0 的那个 `blocked=6` 是被建筑整个挡住，属正常场景遮挡），29 m 实拍 `fish-schools-catch-play.png` 肉眼看得到 6 条有头有尾鳍的鱼形剪影、彼此分开、全在水下；一次性探针 `_probe_school_verify.gd` 24/0、`_probe_school_depth.gd` 16 个钓点从浪面到最深鱼底 0 命中 |
| SEA-FISHING-R22 | 规则层在游过之前补 `MOOD_LURK` 潜伏段（`_begin_wait()` 落水即进潜伏，影子与徽标都不出现），鱼情由四段变五段；`tick()` 累计 `_waited`，满 `ARRIVAL_BUDGET = 30.0` 秒不管走到哪一段都直接 `_begin_bite()`；潜伏 / 游过阶段 `strike()` 返回 `"ignored"`（这一竿继续），探饵阶段返回 `"scared"` | `fishing` 319/0：等待期先是潜伏、潜伏期按 E 没反应、潜伏之后进入游过；60 竿实测潜伏最快 ≥ `lurk_min - 0.06`、咬钩最慢 ≤ 30 s；把各段时长拉到 100 秒以上仍到点咬钩；`arrival_budget` / `ARRIVAL_BUDGET` 键写不进 `set_rod`；`visual-fishing-scene` 23/0 目检「落水后先是潜伏，水里没有鱼影」与「潜伏结束：鱼影出现并游向浮漂」 |
| SEA-FISHING-R23 | `fishing_rig.set_catch()` 与 `fishing_shadow.gd` 都改用 `FishMeshes.mesh(0)`（与钓点黑影同一个网格）；鱼影配 `FishMeshes.silhouette_material()`，渔获配新写的 `fish_catch.gdshader`（不透明、`depth_draw_opaque`、不 include `uw_common`、GPU 摆尾）；挂点按 `body_bounds()` 把模型原点挪到鱼嘴（吻端 −Z），`MODEL_FRAME` 右乘半圈把新模型的帧转回旧帧；四色由 `FishingRig.catch_palette()` 派生（体侧 = 物品色，背压暗 0.52、鳍加饱和 1.35 再压暗 0.72、腹提亮 0.50），鳍条频率 70 / 幅度 12% | `fishing` 319/0：渔获与钓点黑影同一个网格、无 `Tail` 节点、着色器不透明且不套水下雾、网格原点 == −(包围盒推算的嘴位)、三档展示尺寸有序；新增配色断言 —— 体侧色就是物品色、背比体侧暗 / 腹比体侧亮、腹部不到顶、**80 种鱼的鳍色都与体侧和背分得开**；一次性探针 `_probe_catch_zones.gd` 实测网格分区（躯干 296 / 鳍 57 / 眼 18 个顶点，UV 全覆盖）；`visual-fishing-scene` 23/0 的 13–15 三张近景（斜后 + 左右正侧面）目检 |
| SEA-FISHING-R24 | `_roll_temper()` 按「稀有度基值 + 体长在物种范围内的位置 × 0.28」算力气，再派生探饵次数（1–6）、探饵下沉幅度（0.20–0.52，恒 < 咬饵的 1.0）、咬钩窗口（基准 × 1.15–0.70，硬下限 1.2 s）、水花（0.70–1.60）、浮漂抖动（0.50–1.00）、出水甩尾（0.45–1.00）；表现层逐项读 `_temper` | `fishing` 319/0：`fish_salmon`(common) vs `fish_whale_shark`(legend) 的 power / nibbles / nibble_depth / bite_window / splash / wag / shake 单调；`nibble_depth < 1.0` 硬约束；窗口 1.2 s 硬下限；`to_dict()` 不含 `rod` / `temper` |
| SEA-FISHING-R25 | 每次探饵轻点各发一下水花（`_emit_mood_events` 按 `nibbles` 计数）；新增 `escape_splash()` —— 鱼逃走或探饵吓跑后由主场景在 `_end_fishing()` **之后**显式调用（水花节点挂在 rig 的**父节点**下，因为 `top_level` 不脱离可见性继承，挂在 rig 下会被收竿一起藏掉）；鱼影入场带涟漪，距离按 `ShadowScript.APPROACH_DISTANCE` 而非写死米数；徽标改用 `_fishing_badge_visible()`（只在探饵 / 咬饵期亮） | `fishing` 319/0：潜伏期无鱼影 / 不亮徽标 / 鱼影在游过阶段出现 / 探饵水花数 == 轻点次数 / 咬饵期亮徽标 / 水花不挂在 rig 下 / 吓跑与跑鱼后水面留水花且鱼群留在水里；`visual-fishing-scene` 23/0 目检 08-nibble / 09-bite 两帧 |
| SEA-FISHING-R26 | 所有可被钓竿改写的数收进 `ROD_BASE`（潜伏 / 游过 / 探饵时长、探饵次数加减、咬钩窗口倍率、探饵是否吓跑、抛竿与提竿时长），规则层内部一律读 `_rod`；`set_rod(profile)` 只覆盖给了的键，未知键与类型不符的键忽略，**数值键允许 int / float 互转**（`nibble_count_bonus` 在表里是 int，从 JSON 读进来是 float，死卡 `typeof` 会让整档被静默忽略），时长类强制保序；`ARRIVAL_BUDGET` 不在表里也写不进去 | `fishing` 319/0：潜伏 / 游过压到 0.05 s 照样走到探饵；`nibble_scare: false` 的「钝口不跑」竿探饵期按 E 不吓跑；类型不对的键被忽略而其余键生效；`set_rod({"nibble_count_bonus": 2.0})` 之后该键是 int 2；各段拉到 100 s 以上仍受 30 s 上限约束 |
| SEA-FISHING-R27 | `FishingRig.surface_height()` 改为 `water.global_position.y + water.sample_surface(...).x` —— `sample_surface().x` 是波高**位移**（0 附近）不是绝对水高，水面节点自己还坐在 `WATER_LEVEL = 1.12 m` 上；改前整只浮漂沉在绝对浪面下 0.75–1.16 m。`surface_height()` 是唯一口径点，落水点（`fishing_action._cast_anchor` / `main._fishing_anchor`）、浮漂站位、水花、水下鱼影、渔获出水轨迹全从它派生 | 一次性探针 `_probe_bobber_height.gd` 实测：`rig.surface_height()` 与绝对浪面差 **0.0000 m**；漂身最低点在浪面下 **0.044 m**（正常吃水）、漂尾最高点高出浪面 **0.371 m**；相对水面网格底板最低点 +0.016 m / 最高点 +0.430 m；咬钩 `sink = 1` 时漂尾最高点仍在浪面上 **+0.210 m**。`visual-fishing-scene` 23/0 目检 06-lurk（浮漂站在浪面上、旁边是涟漪）与 09-bite（咬钩半沉、漂尾仍可见）两帧 |

## 资源与调用入口

- [godot/src/fishing](../../../godot/src/fishing)
- [godot/src/player/animation/fishing_action.gd](../../../godot/src/player/animation/fishing_action.gd)
- [godot/assets/data/fish.json](../../../godot/assets/data/fish.json)
- [godot/assets/models/items/fishing_rod/v002](../../../godot/assets/models/items/fishing_rod/v002)
- [godot/src/ui/fish_symbol.gd](../../../godot/src/ui/fish_symbol.gd) · [godot/src/ui/icon_tile.gd](../../../godot/src/ui/icon_tile.gd)

资产记录见 [资产总入口](../../../assets/registry/README.md)。共用资产按 AssetID 引用；
未取得生产 AssetID 的旧运行资源通过路径定位并标注补登，不自动认定正式资产验收完成。

## 当前接口清单

`FishingService`：`cast_reason` / `cast` / `strike` / `tick` / `progress` / `remaining` / `bob_depth` /
`hooked` / `hooked_spec` / `result` / `is_recorded` / `record_of` / `recorded_count` / `cancel` / `reset` /
`is_busy` / `is_active` / `to_dict` / `from_dict` / `validate_snapshot`；信号 `changed` / `resolved(result)`；
可注入 `spot_context`；快照 `fishing.{version,rng,records}`。

`FishCatalog`（静态）：`all` / `ids` / `has` / `entry` / `shippable_ids` / `rarity_label` / `habitat_label` /
`shadow_of` / `habitat_at` / `is_available` / `available_ids` / `roll_length_cm` / `weight_grams` /
`roll_specimen` / `weight_text` / `length_text` / `roll(rng, context)` / `reload`。

`FishingRig`：`grip_target_right/left` / `tip_position` / `surface_height` / `set_bend` / `launch_bobber` /
`hide_bobber` / `bobber_float_position` / `sync_geometry` / `set_catch` / `catch_item` / `place_catch` /
`hide_catch` / `catch_position` / `crank` / `clear_effects` / `set_held` / `set_stow` / `is_held` /
`set_catch_wag` / `escape_splash`；静态 `catch_palette(color)` / `_display_span(length_cm)`。

`FishingService`（r5 新增）：`mood` / `temper` / `rod` / `set_rod(profile)` / `nibbles_left` / `last_strike` /
`lock_catch(id, length_cm)` / `keep` / `release`；常量 `ARRIVAL_BUDGET` / `ROD_BASE` / `RARITY_POWER` /
`SIZE_POWER_SWING` / `MOOD_LURK`。

`FishingAction`：`sample(character, delta)` / `retire()` / `resume()`；宿主注入 `rig` 与 `state_query`。

`FishingSplash`：`burst(at, strength)` / `clear()` / `is_bursting()`。

`FishingShadow`：`sync(delta, anchor, surface_y, phase, progress, away, length_cm)` / `hide_shadow()` / `is_active()`。

`FishSymbol`（静态）：`draw(canvas, id, p, scale)` / `draw_silhouette(canvas, id, p, scale)` / `handles(id)`。

`IconTile`：`set_kind(value, as_silhouette)`；属性 `kind` / `silhouette`。

`SeaProps.deplete_school(school)`：钓走鱼群，不入账、不发信号。

## 验证记录

当前入口：`python3 scripts/run_verification.py fishing parity visual-fishing-poses visual-fishing-scene visual-fish-codex`。

2026-12-10 本轮实测（引擎 4.7.2.stable，证据 `sea-work/verification/20261210-003441-fish80f-e201ae` 与 `20261210-005151-fish80g-a613cc`）：

- `fishing` **162 checks, 0 failures**，exit 0。
- `parity`（`tests/test_core.gd`）**422 checks, 0 failures**，exit 0 —— 既有契约未被破坏。
- `visual-fishing-poses`（`tools/capture_fishing_poses.gd`，真实渲染）**68 checks, 0 failures**，
  九姿势 × 三朝向 `arm_shirt=0 arm_head=0 deepest=0.000`。
- `visual-fishing-scene`（`tools/capture_fishing_scene.gd`，真实主场景 + 真水）**11 checks, 0 failures**，
  逐阶段 12 张截图 + 近景机位；量到渔获真实世界包围盒（实测 0.43–0.65 m）、鱼嘴在竿梢下 1.83 m、离人物 1.65 m。
- `visual-fish-codex`（`tools/capture_fish_codex.gd`，真实主场景）**91 checks, 0 failures**，
  14 页图鉴截图 + 详情页；80 条全列出、每格图标非空、剪影标志逐格核对、79 种未钓到不剧透体长。
- `check_architecture.py`：**PASS**，25 services / 0 issues。
- `check_test_api.py`：**PASS**，35 retired / 0 problems。

r2（十项修改）修掉的真实缺陷：

1. **鱼线与海水 shader 冲突看不见**：`water.gdshader` 是 `blend_mix` + `depth_draw_never` 并读屏幕/深度纹理做折射与吸收，
   透明物体不写深度 → 水面把它当「水下空白」整片抹掉。改 `TRANSPARENCY_DISABLED` 后实机可见。
2. **举鱼阶段鱼飘在天上**：`SHOW_DROP := 0.85` 是给 v001（竿长 1.70 m）调的；v002 竿长 2.44 m 后竿梢高出握点约 1.95 m，
   再挂 0.85 m 鱼就停在 2.3 m 高处，俯视机位下投影到船外很远。改成按目标高度（髋↔肩 0.80）反算线长。
3. **`capture_fishing_scene.gd` 的两条工具陷阱**：`main.gd` 读档在 `_ready` 里是异步 `await`，
   工具的布置跑在它前面会被存档覆盖 → 必须传 `--nosave`；不能自己调 `_resume_after_avatar_or_title()`，
   它会用 `world_clock` 重刷光照，把时钟暂停在上午的工具刷成夜间 → 必须传 `--skip-title`。

r3（鱼类图鉴）修掉的真实缺陷：

1. **月份过滤整张表失效**：`fish.json` 的 `months` 是 JSON 数字数组，GDScript 一律解析成 float，
   `Array.has(int)` 因类型不同必然失配 → 每条鱼看起来都不出没 → 整池被过滤空，主场景一竿也 roll 不出鱼。
   改成逐个 `int(value)` 再比。
2. **鱼影档位被 `str()` 成 `"5.0"`**：表现层按字符串比档位，新增 `FishCatalog.shadow_of(id)` 归一。
3. **`HABITAT_SEA_MIN` 声明了却没用上**：探到 20 m 外的岸也返回近岸水道，与文档「≥ 14 m 开阔海面」不符。
4. **栖息地探测步长 2 m 过粗**：离岸 2–4 m 的落水点被报成近岸水道，贴着栈桥停船时栈桥鱼永远钓不到。改成 1 m 步长。
5. **图鉴页 80 种鱼是空白图标**：程序化绘制原本绑在 `ac_icon.gd`（Button 子类）里，
   图鉴格子与详情页的宿主是 TextureRect 拿不到 —— 断言全绿但页面是空白。
   抽出独立的 `fish_symbol.gd`（`static func draw(canvas, ...)`）+ 新建 `icon_tile.gd` 作宿主。
6. **未钓到的条目画出了具体体型与花色**：正文写着「具体长什么样、多大多重，钓上来才知道了」，
   图标却给彩色蟹形 / 带刺圆球，自相矛盾。改成单色剪影（体型保留、花色去掉）。
7. **举鱼目检的尺寸量错**：探针读 `global_basis.z.length()`，那是节点缩放系数（`place_catch` 用 `basis.scaled(catch.scale)`），
   不是鱼的米数。改成遍历子 MeshInstance3D 合并 `global_transform * get_aabb()` 量真实世界包围盒。

## 遗留与下一步

- **`shadow_of()` 目前只有测试在用**：表现层（`fishing_shadow.gd`）按这一竿的体长缩放影子，
  还没接动森式的鱼影档位（`1`–`6` / `thin` / `fin`）。要接时必须走这个归一函数，不能直接读 `shadow` 字段。
- **渔获展示尺寸按体长归一，不是按真实体长**：`CATCH_SPAN_MIN/MAX` 0.30–0.92 m 是对数映射后的可读尺寸，
  `_display_span` 按 body hull 归一，完整网格（含尾鳍）比 hull 长，实测世界尺寸会超过标称值
  （如鲱鱼标称 0.47 m、实测 0.65 m）。当前 `longest <= 1.0` 仍通过；以后若加更大的鱼要重新校准上限。
- **`MIN_WAIT := 0.9` 是死常量**（`fishing_service.gd:41`，全项目零消费者）：注释写「刚抛出去就收竿没意思」，
  但 `strike()` 在 `waiting` 阶段直接提前收竿、没有任何最小等待检查，行为上刚抛出去就能收。
  R04 只承诺「咬钩前乱按 = 提前收竿」，所以不算违约；要么删掉常量、要么真加上最小等待。
- **成功 toast 仍带鱼种 / 稀有度 / 克数**：r2 只删了跑鱼与提前收竿的教学性文案。
  是否按「不需要提示」把成功 toast 与头顶「+1」收获浮层也去掉，待用户确认。
- **`test_quick_tools.gd` 的 `fishing_case()` / `no_fish_case()` 待重写**：它们断言旧「排航线→1.6s 采集」链路，
  并引用了 HEAD 与工作树都不存在的 `main.PICK_PHASE_SAILING`（既有基线红，非本轮引入）。
  `tools/check_progress_bars.gd`、`tests/test_ocean_pickups.gd` 等同样引用不存在的 `_begin_pick_sail`。
- **资产总账已登记**：`assets/registry/ledgers/items.json` 的 `SEA-ITEM-FISHING-ROD` 已升到 v002，
  `current_source_index.json` 用 `refresh_asset_source_hashes.py::sync_source_index` 重建（1341 条 sources）。
  本轮补登 `assets/registry/content_index.json`：`items` 表 ids 31 → 103，新增 `fish` 表 80 条。
- **状态保守维持 `partial`**：全局登记门禁仍被范围外的 hash drift 阻断
  （`UI-NOTEBOOK-001` 源哈希与 25 条 runtime 哈希待提交后重登），以及上面的遗留项。

## 变更记录

- 2026-12-09：新建本功能 spec 与账本；鱼竿资产、程序化动画、规则服务、rig、主场景三入口接线、
  强制收竿、举鱼反馈、存档模块与专项测试一并落地；替换旧「停船 1.6 秒捞一条鱼」，浮木打捞不动。
- 2026-12-09（r2，十项修改）：甩竿补满弓与压竿两格、鱼竿重建 v002 加长加粗、钓线/水花/鱼影改不透明普通材质、
  新建 `fishing_splash.gd` 与 `fishing_shadow.gd`、拉钩动画时间轴统一到 `LANDING_EMERGE/RISE`、
  提示条加 `badge_only` 只留 E 徽标、节奏常量整体放慢约 50%、举鱼线长改按目标高度反算。
- 2026-12-10（r3，鱼类图鉴）：80 种鱼种表（37 动森 + 43 真实海鱼）与定价、出没条件（月份 + 时段 + 栖息地）、
- 2026-12-10（r4，钓点黑影）：按用户「换成海底的做的那个鱼的模型」「不要凑这么挤」「往下挪一些，至少 3-5 米」重写
  `fish_school_visual.gd` —— 换海底鱼模型 + 单色剪影着色器（改用 `instance uniform phase / rate`，全群共用一份材质）、
  间距按体长反推、沉深 3–5 m 按条分档；修正 `sample_surface().x` 是波高位移不是绝对水高的口径
  （旧版隐含依赖「水面节点 y == 鱼群 root y」）；`sea_props.pick()` 由只判群中心改为逐条鱼投影取最近。
  `capture_fish_schools.gd` 的旧断言（`COLORS` / `ripple` / 0.25–0.9 m 浅沉深 / 原尺寸倍率）随之改写。
  体长 roll 与克数推算、图鉴记录与存档 version 2、海岛笔记「鱼类」分类（含未钓到剪影）、
  `fish_symbol.gd` + `icon_tile.gd` 程序化鱼图标、`fishing` 套件 106 → 162 断言；
  三支抓图工具登记进 `run_verification.py`（`visual-fishing-poses` / `visual-fishing-scene` / `visual-fish-codex`）。
- 2026-12-10（r4 补，黑影像素差判据修法）：`capture_fish_schools.gd` 的 `shadow_pixels()` 原先把 18 个钓点全部量成 0，
  而同机位 on/off 两张图里鱼形剪影清清楚楚 —— 修了三处：
  ① `sea_props` 是 Main 的**子节点**，`main.set_process(false)` 拦不住它的 `_process`，鱼在两帧之间还在游，
  事后 unproject 拿到的是漂走后的坐标（必须 `main.props.set_process(false)`）；
  ② 坐标换算的分母用了 `root.get_texture().get_size()`（实测 1024×576），必须用相机视口的
  `get_visible_rect().size`（1600×900），否则取样窗口整体错位；
  ③ 判据新增**对照组噪声底**（鱼一直可见时连拍两帧量同样的差值），实测窗口里仍有 9–227 个像素在变
  （水体着色器 TIME、植被风），只认绝对数会把噪声当信号。
  另加**可见性自检守卫**：`World/Gameplay` 被读档（人在屋里）隐藏时鱼群一条都不渲染，而投影坐标照样落在屏幕内，
  工具必须自己红而不是给出空断言；`capture_sea_style.gd` 的字面 `/r/n` 与不存在的 `main.ribbon` 一并修掉
  （后者曾让工具挂死跑满超时）—— 修好后它第一次真的跑起来，随即暴露一条**从未执行过的过时断言**
  `schools.size() == 7`：`ocean_enabled = true`（HEAD 就有）之后钓点走 `sync_population()` 流式生成，
  数量随船所在格变化（实测 18），已改为「不少于声明的 `school_count`」。`visual-sea-style` 现 PASS。
- 2026-12-11（r6，浮漂站在浪面上）：`surface_height()` 补上 `water.global_position.y`（详见 R27 行）。同一轮修掉两处测试缺陷：① 单条与全扫的鳍色断言阈值不一致（0.04 vs 0.02，`fish_snapper` 差值 0.024 夹在中间，钓上它随机 → 表现为偶发红），统一为 0.02；② `advance_to` / `advance_to_mood` 的 `limit` 原写死 `400 × 0.05 = 20 秒`，而 r5 把来鱼上限放到 `ARRIVAL_BUDGET = 30 秒`（潜伏 3–9 + 游过 3.5–7 + 探饵 0.9–1.7 × 1–6 次最长 26 秒，加抛竿共 31.35 秒）—— 鱼来得慢的那一竿夹具超时，咬饵没走到，图鉴 / 存档断言连带红。改为从 `CAST_TIME + ARRIVAL_BUDGET + LAND_TIME + 2.0` 自动推导上限，规则层改上限时夹具自动跟上；L1043 / L1063 / L1186 三处显式 `limit` 一并去掉。`fishing` 连跑 10 轮 **319 checks, 0 failures**。
- 2026-12-15（R02 一体身体适配）：待机与甩出的持竿参考位沿身前移 25 / 35 mm，竿上握点、IK 和规则不变。右掌碰衣的 6 项失败修复后，`visual-fishing-poses` 七时刻三方向 68/0、`fishing` 319/0，退出 0；未覆盖全部体型组合。[记录](../../development/2026-12-15_avatar_unified.md)。

<a id="expedition-kit"></a>
## 2026-12-20 · 远航与随身装备（规划）

[整备与成长设计](../dive/expedition_loadout.md) · [设计核对](../../development/2026-12-20_expedition_kit.md)

| 条款 | 实施状态与后续核对 |
|---|---|
| SEA-FISHING-R28 | 规划，尚未接入。后续按[整备反例](../dive/expedition_loadout.md#ownership)核验本条，设计页不作为实机证据。 |

## 2026-12-20 · 海上的四季

| 规则 | 实施与验证 |
|---|---|
| SEA-FISHING-R29 | 已实现。FishCatalog、NotebookData 和海面钓点，fishing 与 visual-corner-notebook。[四季验收](../../development/2026-12-20_four_seasons.md) |
