# SEA-ENERGY · 体力与疲劳 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-energy) · [功能文档](spec.md)

```json
{
  "feature_id": "SEA-ENERGY",
  "status": "implemented",
  "owner": "EnergyModel",
  "code_paths": [
    "godot/src/energy/energy_service.gd",
    "godot/src/ui/stamina_bar.gd",
    "godot/src/ui/corner_hud.gd",
    "godot/src/economy/economy.gd",
    "godot/src/time/sleep_cycle.gd"
  ],
  "verification": [
    "energy",
    "visual-energy",
    "sleep-cycle",
    "building-base-neighbors"
  ]
}
```

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ENERGY-R01 | 已实现；100 上限、每日回满、`economy.energy` 进存档且不进 required，旧档读成满体力 | [本轮交付](../../development/2026-11-01_energy_fishery_and_join.md) |
| SEA-ENERGY-R02 | 已实现；播种2/浇水1/收获1/建造4/拆回3/搬移3/采集3/打捞3，均扣在结算成功之后 | 同上（`energy` 39 项） |
| SEA-ENERGY-R03 | 已实现；低于 25% 提一次，同日不重复，次日重置 | 同上 |
| SEA-ENERGY-R04 | 已实现；台词「啊，太累了，今天需要休息了。」→ 黑幕过场，期间输入锁定、重复触发只执行一次 | 同上（含真实渲染图） |
| SEA-ENERGY-R05 | 已实现；强制休息的次日上限 50 并补满，正常入睡恢复 100；`pending_half` 单独存档，读档不叠加 | 同上 |
| SEA-ENERGY-R06 | 已实现；右下角体力条在圆按钮上方，青绿/琥珀/珊瑚三段配色，面板打开与航行时同样可见 | 同上（`energy-half-day.png`） |
| SEA-ENERGY-R07 | 已实现；`farm`/`building`/`gather` 只认可选端口，端口未接照常运行；`farming` 与 `building` 全套仍 0 失败 | [回归批次](#回归批次) |
| SEA-ENERGY-R08 | 已实现；`building-kit`/`building-simulate` 在夹具里回满体力，`energy` 用正式命令撞到 0 并走完强制休息 | 同上 |

## 回归批次

2026-11-01 本轮实跑（统一 runner，隔离存档）：`energy` 39 项 0 失败、`visual-energy` 通过、`building-base-neighbors` 28 项 0 失败、`sleep-cycle` 与 `visual-sleep-cycle` 通过；受影响的既有套件复跑后 `building`、`building-join`、`building-kit`、`building-simulate`、`building-open-rules`、`building-space`、`building-approach`、`walk-on-planters`、`farming`、`modules`、`minimum-loop`、`initial-planters`、`save-seed`、`save-protection`、`framework-integration`、`dock-seed`、`harvest-receive`、`close-hint`、`progress-bars` 均通过。

非本轮引入、复现于改动前的失败：`management` 4 项（仓库门槛与种植床解锁文案）、`building-ocean` 2 项（远海独立地基与船上接近）、`sea-supply` 6 项（`main.tscn` 里未提交的浮店缩放/位移导致甲板高度与泊位断言不符）。三处都在基线（暂存本轮源码改动后）复跑同样失败，未在本轮处理。

## 未做

体力对移动速度/距离的影响、食物回复、上限成长、提醒文案轮换；均未登记为本轮目标。

## 2026-11-13 B1 归零事务与恢复续接

承接 R01/R04/R05：Main 将疲劳台词前置纳入统一 busy，capture/write/restore拒绝半事务；Energy新增瞬态generation，恢复/回满/扣费使旧等待失效。全量恢复后的 Main 续接 current=0 的强制休息，不在 from_dict 发业务 exhausted；旧timer需同时匹配会话与体力代次，不污染新现场。原energy字段、根v4及SaveGame/schema未由本子批修改。

`energy`40/0、sleep42/0、framework52/0，均exit0；外部b1-lifecycle109/0含正式零体力snapshot恢复→台词→强制睡眠→次日50/50，以及等待中复位到100后旧timer不启动睡眠。首轮与最终日志都保留，不宣称跨进程恢复或真实渲染，本次均headless。报告/未验见[开发记录](../../development/2026-11-13_engine_deep_audit.md#b1-交互生命周期子批实际实施)。

## 2026-12-05 `verified` 评估（未通过）

承接 R01–R08。`energy` 当前 40 项 4 失败、`building-base-neighbors` 24 项 14 失败，`sleep-cycle` 9 项 4 失败。
4 条失败全部来自「木板接不上平台」：初始平台已改为 2×2 `platform_5x5`，而 `Catalog.BASE`
仍是旧单块矩形，网格原点漂移（探针 `godot/tools/probe_deck_join.gd` 量得接触长度 0.000）。
另 `energy` 原先写死建板格 `(1,-1)`，已改为在平台四周扫描第一个合法格，断言不变。
体力规则本身（扣费、提醒、强制休息、上限减半、存档）在本轮 40 项断言中均通过。
登记头保持 `implemented`。[分诊](../../development/2026-12-05_verified_readiness.md)

<a id="fleet"></a>
## 2026-12-20 · 船上用餐

[本轮实现与验证](../../development/2026-12-20_fleet.md)

| 条款 | 实施与核对 |
|---|---|
| SEA-ENERGY-R09 | ShipService 检查舱内数量并扣除一件，EnergyService.have_meal 计算实际恢复量。回到疲劳线以上后可再次提醒。 |

## 2026-12-21 · 返航与外海救援

| 条款 | 内容 |
|---|---|
| SEA-ENERGY-R10 | 返航按到泊位的直线距离每 50 米 1 点向上取整，距离缩短分段扣除，跳过只扣余量。距家园中心超过 300 米的海面船上体力归零时，船老大驾驶救援艇靠近，强制过夜，人船回家，次日体力上限减半。 [验收](../../development/2026-12-21_homeward.md) |
