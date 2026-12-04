# 2026-12-04 · 玩家卧室装饰

[主设计](../../GDD_V1.0.md#sea-room) · [功能规范](../features/room/spec.md#2026-12-04--卧室装饰与存档) · [功能账本](../features/room/ledger.md) · [模块端口](../architecture/module_contracts.md#2026-12-04-卧室装饰)

## 交付范围

- 正式卧室右下角「装饰」与「出门」并列；快捷键 `I`。列表只列随身背包已有的纪念品，使用三列方形物品图标，不在物品格左侧重复绘制名称，件数保留在图标角标；无物品则提示潜水拾取。不在背包里造道具，也不引入装饰货币。
- 左键或 `Enter` 确认放置，`R` 旋转 45°，方向键微调，`U` 切换地面／矮柜，`Esc` 取消。可继续右键环视和滚轮缩放。地板与矮柜无书区来自正式房间；支持轮廓完整性、门道、家具、角色和其它摆件的检查。地毯只影响陈设贴地高度，不改人物走面。预览颜色、轮廓及文字都反馈有效性。
- `Main` 装配上下文和输入，`RoomDecorationController` 只管理临时预览、已摆物选中和装饰模式收回，`RoomScene` 负责承托面，`KeepsakeService` 与 `Inventory.exchange` 使用原落物路径。确认才转移一件；已摆物必须在装饰模式中点击并明确按「收回这件摆件」，满包保留实体。关闭装饰后普通摆件不注册 `PickupTrigger`，走近或按 `E` 不会拾取；物品数据可选声明 `room_function` / `room_verb`，由 `KeepsakeRoomUse` 接入 Main 的使用端口，当前纪念品没有声明功能。幕前离房、失焦、睡眠和成功读档清理临时预览。
- 已摆陈设按 `keepsakes.land` 保存准确品相、UID 和房间局部位姿。根 v4、现有 `room` / `keepsakes` 结构、F5 和自动保存的规则不变。未确认候选不写入，不迁移旧陈设，不新增布局文件。不移动既有床、柜、房间根或 `scenes/main.tscn` 的用户摆位；`bedroom.tscn` 的变更只登记柜面并对齐原碰撞面。

## 运行证据

所有用例使用 `scripts/run_verification.py` 在 Autoload 前隔离 `user://`，不读写玩家原档。首轮装饰证据目录保留在 `/Users/zyq/work/sea-work/verification/20261204-014857-bedroom-decoration-signoff-5b49e1/`；本次交互修订的最终证据目录为 `/Users/zyq/work/sea-work/verification/20261204-173718-room-decoration-icons-reclaim-final-e4247d/`，报告 `report.json`。最终实现、测试与资源登记按工作树指纹复核一致。终验命令：

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot SEA_WORK_ROOT=/Users/zyq/work/sea-work python3 scripts/run_verification.py room-decoration room-decoration-restart visual-room-decoration room b2-bedside sleep-cycle keepsakes pocket-drag-buy save-protection framework-integration --label bedroom-decoration-signoff --timeout 155
```

| 入口 | 实跑结果 | 覆盖 |
|---|---|---|
| `room-decoration` | 95 项 / 0 失败，exit 0 | 三列方形物品图标、空背包、模态隔离、柜面与地板、无效位置、按键、重复点击、F5、重复读档、装饰模式内收回、满包保留、关闭后 E 不拾取。 |
| `visual-room-decoration` | 99 项 / 0 失败，exit 0 | 实窗生成 `01-list`、`02-valid-preview`、`03-restored-room` 三图；目录图标无文字条目、均为方形物品格，均已目检。 |
| `room-decoration-restart` | 9 项 / 0 失败，exit 0 | 前一进程实按 F5，下一进程只由原 Main 启动读档，恢复两件已摆物的位置、角度、成色、UID 和正确背包。 |
| `room` | 761 项 / 0 失败，exit 0 | 既有进出、机位、睡眠、床布局与存档断言。 |
| `keepsakes` / `pocket-drag-buy` / `framework-integration` | 603/0、44/0、52/0，均 exit 0 | 原纪念品与潜水落物、口袋交换、存档框架集成；`save-seed` 同样通过。 |
| `save-corrupt-seed` / `save-protection` | 均 exit 0 | 坏主档保护及分开槽位落盘。 |
| `b2-bedside` | exit 124，未完成 | 历史夹具调用已退役的 `ActorController.approach` / `walk_target`；测试和对应角色脚本与 HEAD 同字节。 |
| `sleep-cycle` | exit 124，未完成 | 旧鼠标点门／点床夹具拿不到操作气泡。用改动前的 Main、HUD、房间及物品脚本在隔离工程复验，得到相同三条失败和空数组错误（`20261204-015918-bedroom-decoration-sleep-baseline-94f9c9/`）；当前 `room` 内的床上入睡与醒来断言通过。 |

首次导入已修类型推断错误；随后原型批次导入 exit 0、三图产出，但测试日志格式化错误未通过 runner 门禁。再一轮在准备隔离资源副本时遇到 `File exists`，未启动 Godot；本轮没有增改导入型美术资源，终验复用只读导入缓存。导航半径量化等引擎警告另列在报告；`keepsakes` 仍记录潜水用例退出时的 5 个 ObjectDB 对象警告，不签零警告。旧档保护的拒绝、过场中写盘拒绝都是预期拒绝。历史合批的两项旧夹具仍按原记录为 exit 124；本次 `room-decoration` 95/0、`visual-room-decoration` 99/0、`room-decoration-restart` 9/0 均 exit 0、有完成标记且无非预期脚本错误。

## 契约核验与边界

`check_architecture.py` 退出 0；卧室规范和账本条款、派生索引与中控投影、房间装饰实现/测试/功能端口的定点资源登记、`git diff --check` 均通过。全仓 `check_feature_contracts.py --sync` 因旧诊断退出 1，未写派生索引；仅按同一投影更新 SEA-ROOM 条目后复跑正式检查，仍为 661 项既有诊断、退出 1，无新增诊断。保留旧床与剖切脚本此前已有的哈希漂移，没有批量重签。日志为 `sea-work/outputs/bedroom_decoration/contracts-*.log`。

未执行：不同平台、触控与手柄、20 类所有朝向的柜面摆放穷举；当前没有具体带功能的纪念品，因此只验证了 `room_function` 的注入端口和普通摆件静态行为，未虚构某种物品功能。未新增床和固定家具的交互搬动、自由墙饰、道具堆叠或任意物体作为承托。
