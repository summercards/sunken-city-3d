# 2026-12-20 · 海上的四季

[玩法与活动日历](../systems/four_seasons.md) · [实机验收视频](../../sea-work/FourSeasons.mp4) · [条款入口](../features/time/spec.md)

沿用居民生日的四周一季，每年 112 天。世界时钟保留累计日和秒，年、季和季内日均由同一读数推导。日历、信件、睡眠、居民、图鉴、阳光房与光照共用，天气仍独立。鱼种兼容原月份数据。存档 v4 新增可缺省的 festivals 模块，节庆没有引入新货币、背包物或进度门槛。

居民的节庆约定由 SeasonFestivals 持有，SeasonGathering 连接钟表、笔记与屋顶。沿用 GroveStory、居民对白与同一套选择控制。桌边九位住户是临时演出形象，保留原有站点和交互。夏夜两处水母由海面采样驱动。未重写主场景、屋顶根节点或码头坐标。

## 隔离验收

均经 scripts/run_verification.py 在工程外 sea-work/verification 隔离运行。下列报告各专项均为 PASS，退出码 0。

| 批次 | 环境与结果 |
|---|---|
| 20261220-021609-year-hud-475ac3 | 真实渲染 visual-corner-notebook，102 项。 |
| 20261220-021934-year-full-be6d32 | 无窗口 14 专项共 3212 项。season-festivals、canopy、save-reset、tide-post、npc-clock、npc-rules、npc-visits、fishing、framework-modules、sunroom-runtime、sleep-cycle、ranch-life、npc-careers、sunroom-repair。 |
| 20261220-022519-season-final-06c059 | season-festivals 更新至 109 项。补验室内隐藏动作、忙后再提醒、避免重复提醒、夏夜地点和下一场日期。含跨年、旧档、错误日期、取消、二次赴约、相机归还和读档。 |
| 20261220-022541-season-reunion-bc1e8b | Godot 4.7.2，Metal Forward+，Apple M6。visual-four-seasons 41 项。1600×900 原始帧，导出 1280×720 H.264，24 fps，1959 帧，81.63 秒。整片解码完成，抽帧回看。 |

录像按春 1 日、夏 12 日、夏 18 日、秋 15 日、冬 24 日、次年春 1 日分段。脚本指定日期、晴天和展示机位，打开生活页并通过实际按钮、键盘进入对白和选择，录下题字、回灯、节后水母、留种罐、浮球雪人名牌、第二年回忆。视频无音轨。没有连续游玩 112 天，没有在其他显卡上做负载评估。渲染日志留有导航半径取整和界面锚点警告。

早期的 year-home 批次遇到并行远海场景尚未落盘，旧源码混合比较也未通过，均未计入验收。上表后三批均使用完整项目，不叠加旧源码。运行器登记只验证本轮调用的入口，其他并行内容不由本轮验收。

## 静态核对

同步并重新检查功能契约时，共 50 个功能、1359 项源资产和 3514 份运行资源记录，0 项错误。51 条仓库外历史证据链接未逐项核实。架构检查覆盖 29 项独立规则或存储服务，位置台账检查 52 处结构，均通过。主场景未改动。
