# P1 · `verified` 签署分诊：为什么 0/47（2026-12-05）

[主文档](../../GDD_V1.0.md#feature-control) · [P1 机械项](2026-12-04_p1_verification_triage.md) · [靠泊降级](2026-12-04_p1_berth_acceptance.md)

## 结论先说

本轮目标是给 `implemented` 的功能签 `verified`，实跑之后**一个都没有签**。
原因不是功能坏了，而是**验证设施本身坏了**：一次重构删掉了 `main.gd` 的 36 个成员，
42 个测试/工具文件仍在调用，多个套件在跑到断言之前就崩掉、再跑满超时才算失败。
在这种状态下把状态改成 `verified`，等于给一份跑不起来的证据签名。

## 47 个功能的现状

| 状态 | 数量 |
|---|---|
| `partial` | 30 |
| `implemented` | 14 |
| `planned` | 3 |
| **`verified`** | **0** |

## 根因：`36f9803c` 的退役接口没有跟着改测试

`36f9803c`（feat(world): deliver rooftop ranch…）把「目标点航线 / 步行推进」
整条管线换成原生导航，从 `godot/src/bootstrap/main.gd` 删除了 36 个成员。
这些是 `_` 前缀内部函数，GDScript 不会在编译期报未定义调用，所以：

- 测试照常启动、照常跑一段；
- 碰到退役接口时抛 `Nonexistent function`，协程中断；
- 进程不退出 → 跑满 `--timeout` 才判失败；
- 日志里只有一行 SCRIPT ERROR，看不出是「接口没了」还是「功能坏了」。

实测：`minimum-loop`、`sleep-cycle`、`building-base-neighbors`、`dock-seed`
四个套件都会卡满超时（单轮 32 分钟里 3 个是超时）。

退役 36 个成员中 **18 个仍有调用方，涉及 42 个文件、65 处引用**。

## 本轮实际做了什么

### 1. 恢复唯一该恢复的那个

`_is_open_water(x, z)` 原本只有一行：

```gdscript
func _is_open_water(x: float, z: float) -> bool:
	return navigation.is_open_water(x,z)
```

纯查询、无管线语义，被 12 个测试与探针依赖，属重构时误删。原样恢复并注明原因。
`plan_route_to` **没有**恢复：它依赖的 `SailNavLib` 已随同一次重构整体删除，
恢复它等于凭空造一个假实现。

### 2. 把技术债变成门禁

新增 `scripts/check_test_api.py` 与 `tests/tooling/retired_main_api.json`：

- 退役名单来自 `git show 36f9803c^:main.gd` 与 `36f9803c:main.gd` 的函数差集，可复核；
- 记录每个退役成员当前的调用方；
- **出现新的调用方 → 失败**（债务不许扩大）；
- **记录的调用方消失 → 也失败**（还清就要销账，记录不能过期）；
- 成员若已在 `main.gd` 重新实现，自动跳过（`_is_open_water` 即此类）。

当前：`PASS: 35 retired members, 65 still referenced by tests/tools, 1 restored earlier, 0 problems`。

### 3. 三个套件的连带缺陷

| 套件 | 现象 | 处理 |
|---|---|---|
| `sleep-cycle` | 床点不到（`reach 请走近后互动`），随后 `buttons[0]` 越界、崩到超时 | 加空数组判空并立即 `quit(1)`，失败信息带出拾取节点与可达原因；不再跑满 10 分钟 |
| `building-base-neighbors` | 「初始无板」前提失效 | 新局会自动铺 6 张初始种植床，`empty_snapshot()` 不再等于空布局；改用显式 `starter_planters=true/packed=true` 的夹具 |
| `energy` | 写死 `(1,-1)` 建板 | 改为在平台四周扫描第一个合法格，断言本身不变（贴平台能建、扣 4 点） |

### 4. 契约检查不再整体崩掉

新增资产 `SEA-SCENE-CFH` 的清单缺 `asset_ledger` 字段时，`check_feature_contracts.py`
在 `manifest['asset_ledger']` 抛 `KeyError`，**一次崩溃把其余上百条结果全藏掉**。
改为字段缺失报成一条可读失败。改完立刻暴露出：55 条问题里有 51 条是该批资产的源哈希漂移
（用户正在并行制作 coffehouse），2 条运行哈希、1 条清单链接、1 条缺字段——全部可归因。

## 三个候选功能的实跑结果

| 功能 | 套件 | 结果 |
|---|---|---|
| SEA-WEATHER | `framework-modules`、`framework-integration`、`daylight`、`visual-weather`、`lighting-params` | 全通过 |
| SEA-WEATHER | `dock-seed`（R08 固定晴天与旧档迁移的唯一证据） | 崩在 `_update_walk` |
| SEA-WEATHER | `lighting-panel` | 66 项 1 失败（状态栏写回文本不像资源文本） |
| SEA-ENERGY | `energy` | 40 项 4 失败（木板接不上平台，见下） |
| SEA-ENERGY | `building-base-neighbors` | 24 项 14 失败，同上 |
| SEA-SLEEP | `sleep-cycle` | 9 项 4 失败（门口与床都点不到，`请走近后互动`） |
| SEA-SLEEP | `minimum-loop` | 崩在 `plan_route_to` / `_start_walk` / `_update_walk`（已退役） |
| SEA-TOOL | `test-tools` | 23 项 0 失败；但 R07 要求版面由 `visual-*` 核对，账本自述「未做」 |

## 另一处真实偏差：`Catalog.BASE` 与初始平台对不上

`energy` 与 `building-base-neighbors` 的失败不是断言过期，是**网格原点漂移**。
`godot/tools/probe_deck_join.gd` 量得：

```
ORIGIN=(22.0, 1.48, 16.0)  BASE=[P: (-3.225, -2.575), S: (6.45, 5.15)]  TILE=(2.15, 2.575)
fixed supports=5
  @starter/DeckNW platform_5x5 rect=[P: (-1.775, 2.425), S: (5.0, 5.0)]
  @starter/DeckNE platform_5x5 rect=[P: (3.225, 2.425), S: (5.0, 5.0)]
  @starter/DeckSW platform_5x5 rect=[P: (-1.775, 7.425), S: (5.0, 5.0)]
  @starter/DeckSE platform_5x5 rect=[P: (3.225, 7.425), S: (5.0, 5.0)]
  @starter/Dock    workshop_dock rect=[P: (-1.775, 12.425), S: (5.0, 2.5)]
```

初始台已改成 **2×2 的五米平台 + 一个码头**（`scenes/buildables/workshop_starter.tscn`），
而 `Catalog.BASE` 仍是旧的单块 6.45×5.15，两者错开 (+1.45, +5.0) 且尺寸不同。
`Catalog.rect_for(cell)` / `cell_at()` 都以 `BASE.position` 为网格原点，于是：

- 按旧常量算出的环格，与真实平台接触长度 `0.000` → 报「木板要接在同层平台边」；
- 真实平台覆盖的格，报「同一楼层的平台不能重叠」。

**没有擅自改 `BASE`**：它是存档里 `x/z` 格号的坐标系，改原点会让所有已存木板被重新解释。
这需要先定迁移方案（改 `BASE` 并写迁移，或让网格原点从 `starter_rows()` 推导并迁移），
属下一轮决策项。

## 要签 `verified` 的前置条件

1. 清零退役接口债务（或把相关套件改写到新接口）：`python3 scripts/check_test_api.py` 归零；
2. `sleep-cycle` 的门口/床拾取恢复（`restore_world_state` 后的站位与可达判定）；
3. 木板网格原点对齐（`Catalog.BASE` 迁移方案定稿）；
4. `lighting-panel` 那条写回失败修掉；
5. 再按「套件 / 退出码 / 时间 / commit」四要素重跑一遍。

四项做完，SEA-WEATHER、SEA-ENERGY、SEA-SLEEP 才有资格进入 `verified`。

## 证据

| 套件组 | 目录 | 结果 |
|---|---|---|
| 首轮 8 套件 | `sea-work/verification/20261205-011651-p1-verified-headless-874008` | test-tools / framework-modules / framework-integration / daylight / save-seed 通过；energy 4 失败；sleep-cycle / building-base-neighbors / minimum-loop 超时 |
| 修复后 4 套件 | `sea-work/verification/20261205-014911-p1-verified-fix1-aac7e2` | base-neighbors 24/14、energy 40/4、sleep-cycle 9/4、minimum-loop 仍崩 |
| 天气 4 套件 | `sea-work/verification/20261205-015829-p1-weather-f496a7` | visual-weather exit 0、lighting-params 227/0、lighting-panel 66/1、dock-seed 崩在 `_update_walk` |

以上均为本机 2026-12-05 01:16–01:58（GMT+8）实测，隔离用户目录，未触碰玩家存档。
代码基线为 `d18ad498` 之后的工作区（含本轮修改）。
