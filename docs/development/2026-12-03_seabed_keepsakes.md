# 2026-12-03 · 海底纪念品交付与验证记录

[主文档中控](../../GDD_V1.0.md#sea-keepsake) · [设计契约](../features/keepsakes/spec.md) · [功能账本](../features/keepsakes/ledger.md)

## 1. 交付内容与操作

- **20 件原创低模：** 黄色问号盒、地球仪、花瓶、小猪储钱罐、MP3 播放器、老式收音机、搪瓷茶壶、双耳杯、软木塞玻璃瓶、黄铜罗盘、木玩具船、黄色小鸭、胶片相机、指针闹钟、提灯、贝壳相框、饼干铁盒、航海笔记、线轴、小浇水壶。
- **操作：** 水下靠近星光物件按 `G` 拾取；回到岸上或房间，用 `B` / `Tab` 打开背包并选「拿在手上」；站稳按 `T` 丢出，室内还可按 `V` 朝面前的空地或可承托表面摆放，之后按 `E` 拾回。潜水中已有选中物时也可 `T` 短投；无安全落点会拒绝，不扣库存。
- **归属：** 场景包装只交付视觉、握点和碰撞形状；`godot/src/keepsakes/` 持有世界落物和当日耗损，背包继续由 Inventory 结算。保留既有海域选图及角色判阻，不改主场景或潜水 TSCN 的人工摆放。设计、逐条验收和物品主记录分别见 GDD、SEA-KEEPSAKE 与 items 分账本。

## 2. 已交付的资产与组件证据

| 交付 | 位置 / 已有证据 |
|---|---|
| Blender | `art_source/items/seabed_keepsakes/v001`：1 份母版及 20 份独立源。工程外 `../sea-work/outputs/keepsakes_v001/source_validation.json` 记录母版和 20 件独立源重开、20 件 GLB 校验。汇总按 20 件各一实例计 **34,108 个三角面**，并非正式场景的整帧三角数。 |
| Godot | 20 个 GLB 位于 `godot/assets/models/items/keepsakes/v001`，20 个包装位于 `godot/scenes/components/items/keepsakes/v001`。工程外 `../sea-work/outputs/keepsakes_v001/godot_asset_validation.json` 记录独立组件真实渲染 **323 项、0 失败**；验证了组件结构、隔离落地测试与模拟握点，不等于正式角色绑骨或玩法联调。 |
| 资产登记 | `assets/registry/ledgers/items.json` 是资产记录入口；本功能账本不复制资产条目或哈希。源目录及组件实拍分别见工程外 `seabed_keepsakes_catalog.png`、`godot_keepsakes_runtime.png`，制作过程汇总见同目录 `verification_report.md`。 |

资产侧历史联调 `../sea-work/verification/20261203-221544-keepsakes-v001-integration-38475e/report.json` 对应当时快照：导入退出 0，但 runner 因业务脚本未编译退出 1，潜水测试未执行。这不是当前正式玩法结果，不作为通过证据，也不据此判断后续快照。

## 3. 正式运行验收

均通过 `scripts/run_verification.py` 在隔离工程和 `user://` 下执行（Godot 4.7.2）。报告保留代码快照、完成标记、退出码、日志及逐项错误分类。没有读写正式玩家槽位。

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot python3 scripts/run_verification.py keepsakes visual-keepsakes dive-maps dive-transition room pocket-drag-buy save-protection framework-integration --import-assets --label keepsakes-v001-signoff --timeout 150
GODOT=/Applications/Godot.app/Contents/MacOS/Godot python3 scripts/run_verification.py save-protection --label keepsakes-save-protection --timeout 120
```

| 检查 | 实际结果 | 覆盖 |
|---|---|---|
| GLB 隔离导入 | 退出 0，无非预期错误 | 公共色板重绑定、20 个正式包装可加载。 |
| `keepsakes` | 603 项、0 失败，退出 0 | 20 个包装、60 个变体、单独占格；十图各 32 日种子抽样与七个正式格入口；家园和旧 `zone1` 实际出物，满包保物，岸上 `T`、房内 `V`／`E`、水下 `G`／`T` 命令、v4 读写。 |
| `visual-keepsakes` | 606 项、0 失败，退出 0 | Metal 实窗出三张图并目检：`keepsakes-hand.png` 岸上真右手骨持杯、`keepsakes-room.png` 地球仪摆放和星光、`keepsakes-dive.png` 水下玻璃瓶和拾取文案。水下图为夹具近拍，不是默认相机距离或逐路线人工验收。 |
| 潜水回归 | `dive-maps` 917/0，`dive-transition` 507/0，均退出 0 | 原路径、上浮事务、同 Main 往返，既有本地 HUD 及暂停关系。 |
| 其他回归 | `room` 761/0，`pocket-drag-buy` 44/0，`framework-integration` 52/0，`save-seed` 通过，均退出 0 | 原房间、口袋与保存主链。 |
| 存档保护复验 | `save-corrupt-seed` 与 `save-protection` 退出 0 | 修正夹具过早读取 `_save_protected`：等待原本的两帧启动读档门槛再观察。未来档原字节保留，隔离另存成功。未修改启动保护逻辑。 |

- **实测干湿差别：** 同款双耳杯、同高 3 米落下；第 22 个物理帧，陆地竖直速度为 −3.458 m/s，水下为 −0.636 m/s，两边均得到真实支撑碰撞并静止。另在正式甲板验证真实刚体确实撞地并稳定。
- **写盘验收：** 旧图水下丢出物获得实际速度，上浮把它交回道具服务。隔离磁盘档写入后清空运行数据、重新读档并进入同海域，仍能找到原成色的独立丢出物，已拾自然槽不再出现。室内外落物和恢复收起手持同样核验。不把同进程磁盘复读称为跨进程冷启动。
- **报告：** `../sea-work/verification/20261203-234114-keepsakes-v001-signoff-a7f220/report.json`；存档保护单跑 `../sea-work/verification/20261203-234834-keepsakes-save-protection-f4104d/report.json`。有效入口均匹配完成标记、无 runner 分类的非预期错误。首轮编译失败、旧 HUD 顺序探索失败与主批首次 `save-protection` 退出 1 保留为历史；修正后入口不以失败批代替。
- **未签范围：** 道具专项逻辑／实窗结束时各报 5 个 ObjectDB 实例退出警告；`dive-maps`／`dive-transition` 分别报 1／9，未签退出零警告。未做低端设备、跨进程冷启、全海域逐路线、逐件全体型持握或连续性能。未新增售价 UI、市场、真实浮力／水流及不同成色网格。

## 4. 契约登记门禁

GDD、功能账本、20 个物品资产主记录、内容索引和定点资源登记已更新。独立核对 20 个源／GLB／场景及 61 条运行文件哈希、10 条设计承接、本功能派生索引均通过；`check_architecture.py` 退出 0。

按顺序执行 `python3 scripts/check_feature_contracts.py --sync` 和 `python3 scripts/check_feature_contracts.py`，两者均退出 1，各报 661 条；与资产阶段留存诊断对比无新增，包含历史路径、其他资产版本及旧条款不一致。全仓门禁因此未完成自动同步；本次功能条目已定向更新并与登记头一致。对已核对前身的主场景接线、物品目录、存档和 HUD 做定点登记；不批量接受未审阅的漂移。完整静态日志为工程外 `outputs/keepsakes_v001/feature-contracts-{sync,check}.log`。
