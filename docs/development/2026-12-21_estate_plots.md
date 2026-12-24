# 潮汐小筑委托选址

[原屋升级](../features/home_expansion/spec.md) · [自建规则](../features/building/spec.md) · [实施账本](../features/building/ledger.md)

木头叔的职业面板保留原屋扩建和自建手册两条入口。原屋由 ConstructionService 在 home_cabin 原址升级，已开放至三级，四、五级仍按原规划。自建由 BuildingService 负责。K 打开手册可直接用组件，或在取得完整旧屋图纸后打开潮汐小筑委托。新旅程沿用营养泥带回或阁楼赠图两条收集路径，不重复消耗图纸。

选址图按制造区起始台表示相对方位，每块海面长 35 米、宽 25 米，两侧区块较东湾南北偏移 25 米。三个位置使用同一套户型，平移整栋房子、农田、楼梯、家具和屋顶。桥从起始台接入。东湾首期 180 木材，东北湾 280，东南湾 260。实测东南湾有既有建筑，系统拦截。是否可用始终按现场判断。区块可重选至首期成交，进度和地块共同存档。同一存档仍是一份潮汐小筑工程，不能同时在三块地重复委托。

## 隔离验证

工作区相邻 sea-work/verification 保留各批日志及报告。验证器沿用项目脚本，隔离用户目录和工程，APFS 克隆副本。主场景 SHA-1 保持不变。

- 20261221-151124-bays-ui-28a5fd，逻辑测试 building-ui-unified 99、keyboard-building 52、building-save-compat 39、npc-careers 87，退出码均为 0。
- 20261221-151230-bays-check-b82bbd，逻辑测试 building-estate 190、home-upgrade 152、building-integration 48，退出码均为 0。
- 20261221-151300-bays-film-a-87f8dc，visual-estate 真实渲染 169 项，退出码 0。工作区 sea-work/Plots/build.mp4 和 home.mp4 分别 1,166、1,544 帧，全片解码无丢帧。演示在隔离档预先解锁、补充物料和体力并加速作物成熟。镜头间重定位，手册点选、确认与施工均走游戏逻辑。展示东北湾完整施工，东南湾仅演示冲突，未移动既有建筑。
- 全局契约检查退出 1，四张 QUICKTOOLS 图标的源哈希已在本次登记前失配。全量同步拒绝写出，单独使用检查器的主文档解析和账本投影生成建造条目，保留其他功能与图标记录。
