# 2026-12-20 · 家园设计、资产与冬季引航复核

[家园总览](../systems/ranch.md) · [资产规范](../../assets/registry/HOME.md) · [逐件索引](../generated/home_assets.md) · [本版实机录像](../../sea-work/HomeSeasons.mp4)

## 变更

删去春莲灯、夏贝壳、秋帆船的海面模型与邀约，以及宴期通用的海上流程。冬 11–12 日预告，冬 13–14 日 19:00 至 23:00 前独立引航。通过同一海岛笔记和居民对白参与。夏季水母、楼顶的四种桌席、家园七档装饰及年度记忆保留。未修改存档格式或手摆位置。

18 条独立程序源进入 scenes、characters 和 ui。保留已有作物、套件、渔场和楼体编号。复核鸟屋包装与导出记录，v004 的独立 Blender 源、优化源及 GLB 指纹均匹配，补资产回链。修复渔场场景和作物引用。三种花共享绘制、木屋根和外观共享实例表，单文件允许多条有据可查的引用。功能账本和历史交付记录保留。

## 本次验证

全部由 scripts/run_verification.py 在工作区相邻的 sea-work/verification 隔离运行。以下五批共 17 个入口、6426 项检查，均 exit 0，无预期失败。

| 批次 | 入口和检查数 | 验收类型 |
|---|---|---|
| 20261220-110709-home-year-81b5e4 | season-festivals 853 | 逻辑。全年逐日、次年边界、过期命令、两个存档、七档覆盖、四季宴会 |
| 20261220-110741-home-living-fb2821 | canopy 436、ranch-life 88、home-projects 58、grove-season 193、grove-deck 94、rooftop-ranch 2221、save-reset 217、visual-corner-notebook 102 | 前七项逻辑，末项真实窗口验证笔记 |
| 20261220-110937-home-sources-76a31f | crops 96、flower-crops 1233、farm-day-change 23、workshop-dock 85、building-5m-rules 446、fishery-production 33 | 逻辑与场景契约 |
| 20261220-111248-home-worm-8e81d6 | seabed-materials 185 | 采集逻辑。海虫近景参考[原实录](2026-12-20_xiaoman.md) |
| 20261220-110740-home-reunion-a0f059 | SEA_LIGHTS=1 visual-four-seasons 63 | Godot Metal Forward+ 真实主场景。原帧在该批 project/outputs/four-seasons |

初次 home-watch 测试有两条切档断言失败。测试在第二年引航结束后把日期调回当年引航夜，触发未来日期校验。修正为按年顺序复验，没有放宽存档规则。

成片为 2790 帧，24 fps，1280 × 720，116.25 秒，无声。已完整解码和抽帧复核。先准备材料、通过修缮与寄件换日取得快照，同一冬夜对照七档家园，再演示年饭、夏夜、换种、引航和圣诞。录像固定晴天，使用测试全开、分段日期和演示机位。未做全年连续游玩、风暴、低端设备或全部旧档人工走查。运行日志保留导航体素取整、控件锚点、空 2D 视口 MSAA 等提醒，海底采集专项退出有 28 个 ObjectDB 实例未释放的警告。

## 登记与静态检查

家园专项覆盖 137 条主记录和 260 个不同运行路径。全仓功能契约覆盖 50 项功能、1377 个源资产和 3546 条运行哈希，0 项问题，51 条既有外部证据未验证。架构检查与 52 处位置检查通过，主场景未修改。未完成授权核实的资产仍待审。
