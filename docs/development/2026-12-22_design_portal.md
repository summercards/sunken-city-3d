# 2026-12-22 · 设计中心主页（web/home.html）

[主文档](../../GDD_V1.0.md#feature-control) · [文档入口](../README.md) · [网页说明](../../web/README.md) · [设计中心主页](../../web/home.html)

把总游戏框架文档与现有网页端整合成统一入口：新增 `web/home.html`，把 GDD 的框架摘要和章节导航、系统设定导读、50 个 FeatureID 的功能卡片、设计规范与专题、全部仓库文档阅读器，以及 Three.js 原型、主线任务卡、海面/潜水图册三张网页卡片放在同一个主页下。

## 入口与内容

| 区域 | 内容 | 能做什么 |
|---|---|---|
| 顶部与速览 | 主文档定位、50 个功能、文档/系统/规范数量、状态分布、三条长期成长线 | 一键打开 GDD、跳到功能索引或直接进入世界图册 |
| 01 现有网页端 | `index.html` Three.js 原型、`story.html` 第九幅画任务卡、`sea-surface-grid.html` 海面与潜水图册 | 相对链接直达；原型的 `/index.html` 入口与路由保持原样；后两页页眉增加返回设计中心的链接 |
| 02 系统设定入口 | 7 篇系统导读：三大系统总览、家园、建造、从第一畦生菜到一扇窗、潜水、四季、海上乐园 | 卡片上的小节按钮直接打开原文并滚到对应标题；带 FeatureID 标签 |
| 03 功能索引 | 主文档功能导航表的 50 个 FeatureID，显示状态、所属系统、摘要、前置与所有者 | 按状态/分组/关键词筛选；每张卡片打开设计条款、实施账本或 GDD 对应行 |
| 04 框架总览 | GDD 1.1 核心幻想、1.2 产品定位、1.3 三条长期成长线、2.1 核心玩法闭环、2.3 三个设计原则；12 章导航与最近 10 条阶段记录 | 章节按钮直达 GDD 原文对应章节；最近记录点进对应开发文档或系统页 |
| 05 规范与专题 | 5 份设计规范与架构约定、12 篇专题档案（主线剧情、人物、远海、海域分区、整备、鱼类行为、家园资产、摆位台账等） | 直接打开阅读器 |
| 06 全部设计文档 | 主文档、项目与网页说明、功能文档与账本、规范、架构、开发记录、归档、资产与清单等全部仓库 Markdown | 搜索标题或路径、按分类筛选、分页展开；阅读器内目录、原文内部链接跳转、返回上一份、功能条款/账本切换、复制路径、深链接 `#doc=...&a=...` |

## 实现方式

- `web/tools/build_portal.py`：读取 `GDD_V1.0.md`、`docs/generated/feature_index.json` 与仓库中的 Markdown，生成 `web/portal/manifest.js`（主页清单，约 174 KB）和 `web/portal/docs-data.js`（文档正文与映射，约 7 MB，首次打开阅读器时按需载入），并把手写文档里的本地图片压成 `web/portal/images/` 预览（8 张，约 1.1 MB）。
- `web/home.html` / `web/home.css` / `web/home.js`：主页与轻量 Markdown 阅读器，无外部依赖，无 CDN；支持 `python3 -m http.server 8765` 静态访问与直接双击离线打开。
- 文档权威不变：网页只是阅读层，生成器不改写 `GDD_V1.0.md`、`spec.md` 或 `ledger.md`。网页上显示的功能状态、摘要、条款和账本内容全部来自产物快照；源文档更新后重新运行 `python3 -B web/tools/build_portal.py` 即可同步。
- 原有网页端只做最小接入：`story.html` 与海面/潜水图册页眉加了 `./home.html` 返回链接；图册的模板 `web/tools/sea-surface-grid.template.html` 同步后重跑 `web/tools/build_sea_surface_web.py`。`web/index.html` 未修改，测试与 Godot 烘焙工具继续按 `/index.html` 读取。
- 文档中指向仓库内非 Markdown 资源（源码、场景、美术源、技能说明等）的链接在阅读器里显示为带路径提示的文本；未打包的仓库外相对链接显示为不可点击的已划线文本，不影响源文档里的链接。

## 改动文件

- 新增：`web/home.html`、`web/home.css`、`web/home.js`、`web/tools/build_portal.py`、`web/tests/portal.cjs`、`web/portal/`（生成产物）、本记录。
- 修改：`web/story.html`、`web/story.css`（页眉返回设计中心）；`web/tools/sea-surface-grid.template.html` 与重新生成的 `web/sea-surface-grid.html`（页眉返回设计中心）；`README.md`、`web/README.md`、`docs/README.md`、`GDD_V1.0.md`（入口与同步命令说明）。

## 验证

- `python3 -B web/tools/build_portal.py`：生成 50 个功能、7 篇系统、5 份规范、12 篇专题、8 张本地图片预览与全部 607+ 篇仓库文档（含本记录）。
- `node web/tests/portal.cjs`：静态检查通过；核对 50 个 FeatureID 唯一、每个功能的 `spec.md` / `ledger.md` 都在快照中、每个都进了分类索引、三张现有网页卡片与返回链接、8 张图片预览均存在、12 章框架与最近记录存在。
- `node web/tests/story-cards.cjs`：通过；`web/sea-surface-grid.html` 由原模板重新打包，原有地图数据和交互脚本未改。
- `python3 scripts/check_placed_positions.py`：52 处摆位通过，0 警告。
- `python3 scripts/check_feature_contracts.py --sync` 与只读检查：除 4 项既有 `SEA-UI-QUICKTOOLS-*` 源哈希漂移与仓库外证据备注外，无新增问题；未批量刷新哈希。
- 浏览器实测（本机 Chrome 158，CDP 自动化，1440×1000 与 390×844）：首页渲染 50 张功能卡、7 张系统卡、5 份规范、12 篇专题、607 份文档分页；搜索「潜水」→ 1 / 50，筛选「规划中」→ 2 / 50；GDD 阅读器渲染 112 个二级标题、6 张表、3 段代码、162 个目录项；全部 607 份文档逐份打开无空白，0 条未捕获脚本错误，所有站内文档链接指向已打包文件，8 张本地图片均加载；手机宽度下首页与阅读器无横向溢出；`file://` 直接打开可正常加载文档与交互。
- 验收录像：已录制并回看（见下方验收视频）。

## 验收视频

[design-portal.mp4](../../sea-work/portal-acceptance-20261222/design-portal.mp4)（工程外 `sea-work/portal-acceptance-20261222/`，1280×800、H.264 / yuv420p、25 fps、静音、约 44 秒，FFmpeg 完整解码无错误，无音频轨）。

按真实点击与滚动顺序录制：主页顶部与速览 → 网页端三张卡片 → 7 张系统设定卡片 → 50 个功能索引（搜索「潜水」→ 1 个、筛选「规划中」→ 2 个后再清空）→ 打开 GDD（阅读器、目录、功能导航表）→ 点进 SEA-DIVE 设计条款 → 切换 SEA-DIVE 实施账本 → 返回并关闭 → 从系统卡片小节直达《家园建造》「现行规则速查」→ 框架总览与章节/最近记录 → 全部文档搜索 → 打开《第九幅画》任务卡并滚动 → 返回设计中心 → 打开海面与潜水图册 → 返回设计中心。录制过程中 0 条未捕获脚本错误；帧以 CDP 连续截屏生成，步进切换用真实页面导航与点击，不改页面内容。
