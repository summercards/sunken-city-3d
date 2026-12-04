# 2026-11-24 海上建筑与设施交互统一规范

[统一规范](../standards/海上建筑与设施交互规范.md) · [世界功能账本](../features/world/ledger.md) · [交互功能](../features/interact/spec.md)

归 SEA-WORLD-R63。将阳光房、家园建造和顶层牧场已经使用的组件装配、实体通行、泊位、独立物件热区、分区修复和落装要求收成项目规范。补录交互账本已有的 SEA-INTERACT-R32–R34，明确正式流程使用手动划船与安全交接。

场景组件制作、Blender 通用入口、Godot 导入及 WorkBuddy 的 sea Blender 专项入口均指向项目规范。分别更新项目内和本机已有副本。

本轮为文档更新。运行行为依据既有交付和现行实现核对，Blender 和 Godot 运行专项沿用所链接的历史证据。

## 验证

- 全库契约同步退出 1，报告 620 项既有问题，生成索引未写入。只读检查退出 1，从基线的 622 项降为 621 项。逐条对比只消除了 SEA-INTERACT 的条款覆盖差异。
- 完整日志为工程外 `sea-work/verification/20261124-building-standard-{before,sync,after}.log`。
