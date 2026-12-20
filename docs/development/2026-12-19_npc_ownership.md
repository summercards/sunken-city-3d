# NPC 独立于建筑

承接 [SEA-RESIDENT-R45](../features/resident/spec.md#npc-ownership-20261219) 和 [SEA-INTERACT-R41](../features/interact/spec.md#npc-ownership-20261219)。

## 排查与修改

- 扫描正式脚本、场景、目录与 Main 运行树。船老大、豆豆、阿海、灯伯、木头叔、小花、阿店均由 `NpcWorldPresenter` 创建。浮店给阿店的支撑位移保留，避免甲板升降时脚底悬空。
- 阿汐原先由 `CoffehouseGameplay` 创建，人物与交谈热区都在 `BaristaStand` 下。之前的倒数补偿只能校正人物初始尺度，按局部坐标行走仍会放大步速。
- 现在 `Main/NpcWorldPresenter` 持有八人，统一按 `actor(id)` 查询。居民日程表和关系存档仍为七人。岗位入场只把站位、工作点和朝向换算到世界空间，阿汐按 0.56 m/s 实际扫掠，交谈热区挂随本人。岗位离树后演员隐藏并留在 NPC 系统，重入时复用。静态吧台工作点在站点入场时采样，运行中编辑站点不会拖拽人物。
- 主世界仍拥有 NPC 系统。这里验证设施与角色分离，没有新增跨整个 Main 销毁重建的常驻单例。未改角色资源、建筑手摆、存档格式或咖啡屋原有四个座位。

## 验证

以下目录相对工程外的 `sea-work/verification/`，使用 Godot 4.7.2 和 `scripts/run_verification.py` 隔离执行。

| 批次 | 结果与退出码 |
|---|---|
| 20261219-210654-npc8-before-14429b | 改动前咖啡屋 167/0，居民集成 958/0，均 exit 0 |
| 20261219-211002-npc8-detached-266773 | 人物脱离设施后的中间版本，咖啡屋 179/0，exit 0 |
| 20261219-211141-npc8-ownership-6eeaa7 | coffehouse-gameplay 181/0，npc-world 135/0，npc-shop-site 405/0，garden-npc 26/0，均 exit 0。npc-clock 303 项中 1 项失败，exit 1 |
| 20261219-211424-npc8-clock-312d6d | npc-clock 305/0，npc-performance 61/0，均 exit 0 |
| 20261219-211234-npc8-integration-eaee13 | npc-integration 958/0，npc-save 781/0，npc-relocation 1065/0，均 exit 0 |
| 20261219-211248-npc8-visual-ca9bd7 | visual-coffehouse 81/0，exit 0。实窗 17 图和 570 帧，输出在 project/outputs/coffehouse |
| 20261219-211454-npc8-garden-de1ad6、20261219-211544-npc8-garden2-d13cca | 豆豆首拍被爬藤遮挡，调整相机两次，各 57/0，exit 0。成片采用第二次补拍 |

前五批为无窗口逻辑测试。咖啡屋专项枚举全树人物，检查人数、唯一归属、本人及胶囊尺度，再改变站点变换、解绑和重新入树，检查阿汐身份与交谈热区。实际走三班工作、障碍、四席交谈、存读档与返船。故意读取缺失存档是回退用例。

时钟首轮失败源于标题流程调用 cancel_blank 额外发出 idle。测试改为单独核对该事件，再核对入睡至醒来原五阶段。增加暂停菜单下店员停止处理、读档前后八人位置对照。未改游戏时钟和睡眠逻辑。

录像通过 `SEA_NPC_CLIP=1` 配合 visual-coffehouse --visual 拍摄，单人可用 `SEA_NPC_CLIP=npc_mu_he`。视频 `sea-work/npc-independence/npc-world.mp4` 为 1280×720、30 fps、19 秒。镜头按人物取景，座位片段先将玩家置于已验证支撑点，用 E 入座及交谈。后期添加姓名和场地，完整解码退出 0，已抽帧回看。未执行全游戏、跨平台及低端设备性能验收。

## 共用文件复核

建造功能同期修改了共用 Main。以 20261219-211840-npc8-final-dfb454 再测，npc-clock 305/0、garden-npc 26/0、实窗 visual-coffehouse 54/0（17 图），均 exit 0。登记的七个运行文件均与该副本逐字节比对，验收范围仅限 NPC。test_npc_clock.gd 的哈希另列于该组证据中。

架构、测试 API、52 个实摆结构检查分别 exit 0。check_feature_contracts.py --sync 及无参检查均 exit 1，余七处并行改动的哈希差异，涉及验证脚本、建造控制器和两处建造界面、存档结构、牧场控制器与服务。本轮未覆盖这些条目。
