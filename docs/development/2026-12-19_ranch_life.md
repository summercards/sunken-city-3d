# 家园牧场 · 从修复屋顶到下一茬收成

[设计总览](../systems/ranch.md) · [经营规则](../features/ranch/spec.md) · [实施账本](../features/ranch/ledger.md) · [验收视频](../../sea-work/RanchLife.mp4)

## 核对与调整

- 阅读 GDD 的家园目标和各项功能范围，按首日种植、登顶、修复、生产、领取与读档核对正式 Main。原本场景只记本次施工，重开后复原。新增 SEA-RANCH，沿用正式 v014、既有交互点与手摆位置。修复不收费，长期成本放在每天选料和运输上。
- 原渔场建造命令会检查阿海权限，但木牌仍可见。现在木牌和气泡也随问候开放。灯伯开放牧场、首修小任务和笔记，测试页沿用全开。总目录显示待浇和可收地格数，生活页显示已建渔场存量。
- 经营服务通过注入端口操作背包和查询时钟。独立控制器连接动画、笔记和面板。库存、地格、渔场与日历继续各自维护数据。存档 v4 可选 ranch v1，拒绝坏数据后才应用，施工中拒绝快照。
- 原 initial-planters、walk-on-planters、fishery、building-integration 使用旧六格或已移除接口。迁移到制造区动态地格、现行主线和交互入口，保留作物迁移、真实点击、胶囊行走、落水返船、放置及存读断言。
- 初次接入后，隐藏 UI 在绑定查询前就轮询，首次专项虽引擎退出 0，验证器因脚本报错退出 1。改为面板打开期间才刷新。随后修复新铺面读档站位偏移。先前几何已归位但碰撞延迟一帧，ranch-life 退出 1。现在同步实体变换再恢复角色，原位读档复验通过。

## 隔离验证

使用 Godot 4.7.2 和 scripts/run_verification.py。报告在工程外 sea-work/verification 下，按下列批次定位。无预期故障。导航烘焙仍有 agent_radius 体素取整警告。

| 批次 | 类型和覆盖 | 结果 |
|---|---|---|
| 20261219-180039-ranch-release-f75c0a | 无窗口。ranch-life 78、fishery 32、journey 75、farm-day-change 23、fishery-production 33、rooftop-ranch 2219、rooftop-ranch-safety 659、save-reset 217、building-save-compat 39、initial-planters 248、walk-on-planters 53、building-integration 48、workshop-dock 85 | 13 项共 3809 条断言，全部退出 0 |
| 20261219-180124-ranch-delivery-99106b | 缩短笔记文案后重跑 ranch-life 78 和 visual-ranch-life-video 40。Metal Forward+ 实机，project/outputs/ranch-life-video 内 946 帧 | 两项退出 0，重复的 78 条不另计 |
| RanchLife.mp4 | 24 fps，约 39.4 秒。分段调机位、移动角色到各交互点、预置原料，调用问候和换日命令。实际运行施工、存盘、读盘、笔记、鼠标选料及领取。后期加章节字幕，无音轨 | FFmpeg 完整解码退出 0，已回看关键帧 |

复验可运行 `python3 scripts/run_verification.py ranch-life visual-ranch-life-video --timeout 240`。视频不覆盖从开局连续手动航行。未做多周经济平衡、所有设备性能、实机旧版本玩家档抽样或全仓全部专项。动物饲养和投苗未制作。
